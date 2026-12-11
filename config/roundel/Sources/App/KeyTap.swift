import AppKit

/// The key tap of the open wheel (decision 3). It is on only while the wheel is open; then it reports the wheel's
/// keys (WheelKeys) and ⌥ released, and swallows every key, so nothing typed leaks to the front app.
/// Off, it costs nothing: macOS does not call a tap that is off, so an idle Roundel gets no callbacks.
///
/// It needs Accessibility (an active tap may swallow keys). The file reads in the order of its life: made (off) ·
/// turned on as the wheel opens · one event at a time · turned off as the wheel closes.
///
/// 2026-12-12 (S3): its own type, split out of HotkeyTrigger, which had grown past ~150 lines.
@MainActor
final class KeyTap {
    /// A key of the open wheel, or ⌥ released.
    var onWheelKey: @MainActor (SwitcherEvent) -> Void = { _ in }

    private var tap: CFMachPort?
    /// On exactly while the wheel is open: the Switcher turns it on and off with the wheel.
    private(set) var isOn = false

    /// Whether ⌥ is held now, as the login session sees it: the same state the tap's events carry.
    static func optionIsDown() -> Bool {
        CGEventSource.flagsState(.combinedSessionState).contains(.maskAlternate)
    }

    // MARK: - Made, off

    /// Makes the tap once Accessibility allows it; true when the tap exists. A new tap starts off.
    func makeIfAllowed() -> Bool {
        if tap != nil { return true }
        // Checked first: making an active tap without Accessibility could put up macOS's dialog again.
        guard Permission.accessibility.isGranted else { return false }

        let keyEvents: [CGEventType] = [.keyDown, .keyUp, .flagsChanged]
        let mask = keyEvents.reduce(CGEventMask(0)) { $0 | CGEventMask(1) << $1.rawValue }
        guard let newTap = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: mask,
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
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, newTap, 0), .commonModes)
        tap = newTap
        return true
    }

    // MARK: - On while the wheel is open

    /// Turns the tap on as the wheel opens. Returns false when the wheel cannot go on: ⌥ is up already (its release
    /// came before the tap was on and was missed; S2 review), or there is no tap to hear it. The caller then takes
    /// ⌥ as released.
    func turnOn() -> Bool {
        guard let tap else { return false }
        CGEvent.tapEnable(tap: tap, enable: true)
        isOn = true
        // Read after the tap is on: a release from now on reaches the tap, an earlier one shows here.
        return Self.optionIsDown()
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
            // ⌥ up in any event is ⌥ released. A key press with ⌥ up means the release itself was missed; that
            // press goes on to the front app, since the wheel has closed.
            guard event.flags.contains(.maskAlternate) else {
                onWheelKey(.optionReleased)
                return false
            }
            // Modifier changes always pass, so the front app's idea of the held modifiers stays right.
            if type == .flagsChanged { return false }
            if type == .keyDown { reportKeyPress(event) }
            // Every key belongs to the open wheel, also one it does not use: nothing leaks to the front app.
            return true
        default:
            return false
        }
    }

    private func reportKeyPress(_ event: CGEvent) {
        let wheelEvent = WheelKeys.event(
            forKeyCode: CGKeyCode(event.getIntegerValueField(.keyboardEventKeycode)),
            shift: event.flags.contains(.maskShift),
            isRepeat: event.getIntegerValueField(.keyboardEventAutorepeat) != 0
        )
        if let wheelEvent { onWheelKey(wheelEvent) }
    }

    /// macOS turns a tap off when its callback was too slow, or on user input. An open wheel still needs it.
    private func turnBackOn(after reason: CGEventType) {
        log("key tap: turned off by macOS (\(reason == .tapDisabledByTimeout ? "timeout" : "user input"))")
        guard isOn, let tap else { return }
        CGEvent.tapEnable(tap: tap, enable: true)
        log("key tap: on again")
        // While it was off, ⌥ may have been released unheard.
        if !Self.optionIsDown() { onWheelKey(.optionReleased) }
    }

    // MARK: - Off once the wheel has closed

    func turnOff() {
        guard let tap else { return }
        CGEvent.tapEnable(tap: tap, enable: false)
        isOn = false
    }
}
