import AppKit
import Carbon.HIToolbox

/// The key tap of the open wheel (decision 3). It is on from the hotkey until the wheel closes; a quick ⌘Tab turns
/// it on and off inside the hotkey (S3 re-check F2, 2026-12-12). While on, it reports the wheel's keys (WheelKeys)
/// and ⌘ released, and swallows every key pressed on the wheel, so nothing typed leaks to the front app.
/// Off, it costs nothing: macOS does not call a tap that is off, so an idle Roundel gets no callbacks.
///
/// It needs Accessibility (an active tap may swallow keys). The file reads in the order of its life: made (off) ·
/// turned on as ⌘Tab comes in · one event at a time · turned off as the wheel closes.
///
/// 2026-12-12 (S3): its own type, split out of HotkeyTrigger, which had grown past ~150 lines.
@MainActor
final class KeyTap {
    /// A key of the open wheel, ⌘ released, or Esc when the tap cannot keep running under an open wheel.
    var onWheelKey: @MainActor (SwitcherEvent) -> Void = { _ in }

    private var tap: CFMachPort?
    private var tapSource: CFRunLoopSource?
    /// On from the hotkey until the wheel closes (a quick ⌘Tab: on and off inside the hotkey); the Switcher does both.
    private(set) var isOn = false
    /// When the tap last went on, on Carbon's event clock (seconds since startup), the clock of the hotkey's event
    /// time too: a hotkey on an open wheel is logged against it (decision 28).
    private(set) var onSince: TimeInterval?
    /// Whether macOS still has the tap: a tap whose port it has made invalid hears nothing (S3 re-check F3b).
    var portIsValid: Bool { tap.map { CFMachPortIsValid($0) } ?? false }

    /// Whether ⌘ is held now on the keyboard itself, the same events the tap hears (decision 59): a release before the
    /// tap was on shows here, a later one reaches the tap.
    /// ← 2026-12-12: `.combinedSessionState`, which also counts a ⌘ held over remote control. The tap never hears that
    /// one released, so the wheel would stay open; now a remote ⌘Tab switches to the previous window at once.
    static func holdKeyIsDown() -> Bool {
        CGEventSource.flagsState(.hidSystemState).contains(HoldKey.eventFlag)
    }

    // MARK: - Made, off

    /// Makes the tap once Accessibility allows it; true when a working tap exists. A new tap starts off.
    @discardableResult
    func makeIfAllowed() -> Bool {
        // A tap whose port macOS has made invalid is made again (S3 review L5).
        if let tap, CFMachPortIsValid(tap) { return true }
        // Checked first: making an active tap without Accessibility could put up macOS's dialog again.
        guard Permission.accessibility.isGranted else { return false }

        let keyEvents: [CGEventType] = [.keyDown, .keyUp, .flagsChanged]
        let mask = keyEvents.reduce(CGEventMask(0)) { $0 | CGEventMask(1) << $1.rawValue }
        // Where the keyboard's events enter macOS, before its own shortcuts (decision 59): ⌘Esc (the Game Overlay),
        // ⌘Space (Spotlight) and ⌘M are macOS's, and all three are keys of the wheel.
        // ← 2026-12-12: `.cgSessionEventTap`, which came early enough while the held key was ⌥.
        guard let newTap = CGEvent.tapCreate(
            tap: .cghidEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: mask,
            callback: { _, type, event, userInfo in
                // The tap's run-loop source is on the main run loop, so this runs on the main thread.
                guard let userInfo else { return Unmanaged.passUnretained(event) }
                let keyTap = Unmanaged<KeyTap>.fromOpaque(userInfo).takeUnretainedValue()
                let swallow = MainActor.assumeIsolated { keyTap.handle(type, event) }
                return swallow ? nil : Unmanaged.passUnretained(event)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            log("key tap: macOS did not make it")
            return false
        }
        CGEvent.tapEnable(tap: newTap, enable: false)
        if let tapSource { CFRunLoopRemoveSource(CFRunLoopGetMain(), tapSource, .commonModes) }
        let newSource = CFMachPortCreateRunLoopSource(nil, newTap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), newSource, .commonModes)
        (tap, tapSource) = (newTap, newSource)
        log("key tap: made, off until ⌘Tab")
        return true
    }

    // MARK: - On while the wheel is open

    /// Turns the tap on as ⌘Tab comes in, then reads ⌘. Returns false when the wheel cannot go on: ⌘ is up already
    /// (its release came before the tap was on), or the tap cannot run, so nothing would hear the release. The
    /// caller then takes ⌘ as up, and the switch ends at once.
    func turnOn() -> Bool {
        guard makeIfAllowed(), let tap else { return false }
        guard enable(tap) || remadeAndEnabled(replacing: tap) else {
            log("key tap: macOS would not turn it on")
            return false
        }
        isOn = true
        onSince = GetCurrentEventTime()
        // Read after the tap is on: a release from now on reaches the tap, an earlier one shows here.
        return Self.holdKeyIsDown()
    }

    /// Turns the tap on; true when macOS really has it on, which it may refuse (S3 review L5).
    private func enable(_ tap: CFMachPort) -> Bool {
        CGEvent.tapEnable(tap: tap, enable: true)
        return CGEvent.tapIsEnabled(tap: tap)
    }

    /// 2026-12-12 (S3 re-check F3a): a tap macOS will not turn on is made once more. Its port is still valid, so
    /// makeIfAllowed alone would keep the refused tap for good.
    private func remadeAndEnabled(replacing refused: CFMachPort) -> Bool {
        CFMachPortInvalidate(refused)
        guard makeIfAllowed(), let tap else { return false }
        return enable(tap)
    }

    /// One event from the tap; true swallows it, so the front app never sees it.
    private func handle(_ type: CGEventType, _ event: CGEvent) -> Bool {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            turnBackOn(after: type)
            return false
        case .flagsChanged, .keyDown, .keyUp:
            // A late event from just before the wheel closed is not the wheel's.
            guard isOn else { return false }
            // ⌘ up in any event is ⌘ released. A key press with ⌘ up means the release itself was missed; that
            // press goes on to the front app, since the wheel has closed.
            guard event.flags.contains(HoldKey.eventFlag) else {
                onWheelKey(.holdKeyReleased)
                return false
            }
            // Modifier changes always pass, so the front app's idea of the held modifiers stays right.
            if type == .flagsChanged { return false }
            // A key macOS saw go down, above all the Tab that opened the wheel, is released for macOS too. Swallowed,
            // it stayed held for macOS, and the next ⌘Tab was a repeat, no hotkey (2026-12-12, decision 64).
            if type == .keyUp, CGEventSource.keyState(.hidSystemState, key: event.keyCode) { return false }
            if type == .keyDown { reportKeyPress(event) }
            // Every key pressed on the open wheel is its own, also one it does not use: nothing leaks to the front app.
            return true
        default:
            return false
        }
    }

    private func reportKeyPress(_ event: CGEvent) {
        let wheelEvent = WheelKeys.event(
            forKeyCode: event.keyCode,
            shift: event.flags.contains(.maskShift),
            isRepeat: event.getIntegerValueField(.keyboardEventAutorepeat) != 0
        )
        if let wheelEvent { onWheelKey(wheelEvent) }
    }

    /// macOS turns a tap off when its callback was too slow, or on user input. An open wheel still needs it.
    private func turnBackOn(after reason: CGEventType) {
        // Roundel's own turnOff is reported here too, a moment later (seen live, 2026-12-12; ← the log called each one
        // macOS's). The wheel has closed by then, or its tap is on again for the next one.
        guard isOn, let tap, !CGEvent.tapIsEnabled(tap: tap) else { return }
        log("key tap: turned off by macOS (\(reason == .tapDisabledByTimeout ? "timeout" : "user input"))")
        guard CFMachPortIsValid(tap), enable(tap) else {
            // 2026-12-12 (S3 review L5): an open wheel that cannot hear its keys closes without switching; Esc
            // switches to nothing, while a guessed ⌘ release would switch to a window that was never picked.
            log("key tap: would not come back on, so the open wheel closes")
            onWheelKey(.escape)
            return
        }
        onSince = GetCurrentEventTime()
        log("key tap: on again")
        // While it was off, ⌘ may have been released unheard.
        if !Self.holdKeyIsDown() { onWheelKey(.holdKeyReleased) }
    }

    // MARK: - Off once the wheel has closed

    func turnOff() {
        isOn = false
        guard let tap, CFMachPortIsValid(tap) else { return }
        CGEvent.tapEnable(tap: tap, enable: false)
    }
}

private extension CGEvent {
    var keyCode: CGKeyCode {
        CGKeyCode(getIntegerValueField(.keyboardEventKeycode))
    }
}
