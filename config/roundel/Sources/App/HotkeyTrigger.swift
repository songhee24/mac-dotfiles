import AppKit
import Carbon.HIToolbox

/// ⌘Tab: the Carbon hotkey that opens the wheel (decision 3; ⌘ since decision 58). It only reports each press, with the
/// press's time; Switcher.hotkeyPressed decides what a press does, since that depends on whether the wheel is open.
///
/// While macOS's own switcher is on, it alone hears ⌘Tab. So Roundel turns it off while the wheel can open, as AltTab
/// does, and on again when the wheel cannot: one of the two always answers ⌘Tab.
///
/// The file reads in the order of its life: ⌘Tab claimed · a press · ⌘Tab given back.
///
/// 2026-12-12 (decision 58) ← ⌥Tab, which macOS does not use, so its own switcher stayed on:
/// `git show f6a3aae:config/roundel/Sources/App/HotkeyTrigger.swift`.
/// 2026-12-12 (S3 review M1): the drop on an open wheel and the Accessibility check moved from here to the Switcher,
/// which now turns the key tap on before it makes the window list. The old code:
/// `git show 6283eff:config/roundel/Sources/App/HotkeyTrigger.swift`.
@MainActor
final class HotkeyTrigger {
    /// ⌘Tab was pressed. `pressedAt`: the hotkey event's time on Carbon's event clock (seconds since startup),
    /// the clock KeyTap.onSince uses too.
    var onPress: @MainActor (_ pressedAt: TimeInterval) -> Void = { _ in }

    private var hotkey: EventHotKeyRef?
    private var runningAppsObservation: NSKeyValueObservation?
    private var endObserver: NSObjectProtocol?
    private var stopSignal: DispatchSourceSignal?

    /// "RNDL": marks Roundel's hotkey among the app's Carbon events.
    private static let hotkeySignature: OSType = 0x524E_444C

    func start() {
        hearPresses()
        giveCommandTabBackAtTheEnd()
        register()
        claimCommandTab()
        // AltTab turns macOS's own switcher on again as it quits, so ⌘Tab is claimed again whenever an app has ended.
        // The list of running apps is watched, because AltTab is an agent app (no Dock icon) and macOS does not send
        // didTerminateApplicationNotification for those (measured 2026-12-12).
        runningAppsObservation = NSWorkspace.shared.observe(\.runningApplications) { [weak self] _, change in
            guard change.kind == .removal else { return }
            MainActor.assumeIsolated { self?.claimCommandTab() }
        }
    }

    // MARK: - ⌘Tab claimed

    /// Turns macOS's own switcher off if the wheel can answer ⌘Tab now, and on if it cannot: the wheel needs the
    /// hotkey, and Accessibility for the key tap that hears ⌘ released. Does nothing when all is in place already.
    func claimCommandTab() {
        let wheelCanOpen = hotkey != nil && Permission.accessibility.isGranted
        PrivateAPI.turnSystemSwitcher(on: !wheelCanOpen)
    }

    private func register() {
        // Shared, not exclusive: macOS keeps ⌘Tab reserved for its own switcher, also while that is off, and refuses an
        // exclusive hotkey (-9878, measured on macOS 27.0.1, 2026-12-12). So another app that shares the key hears
        // it too: with AltTab running, both open (README > Roundel).
        // ← ⌥Tab was exclusive (S3 review L3).
        let status = RegisterEventHotKey(
            UInt32(kVK_Tab), HoldKey.carbonModifier, EventHotKeyID(signature: Self.hotkeySignature, id: 1),
            GetApplicationEventTarget(), UInt32(kEventHotKeyNoOptions), &hotkey
        )
        log("hotkey \(HoldKey.symbol)Tab: " + (status == noErr ? "registered" : "NOT registered (status \(status))"))
    }

    // MARK: - A press

    private func hearPresses() {
        var pressedEvent = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed)
        )
        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, userData in
                // Carbon calls this on the main thread, for Roundel's one hotkey.
                guard let event, let userData else { return OSStatus(eventNotHandledErr) }
                let trigger = Unmanaged<HotkeyTrigger>.fromOpaque(userData).takeUnretainedValue()
                let pressedAt = GetEventTime(event)
                MainActor.assumeIsolated { trigger.pressed(at: pressedAt) }
                return noErr
            },
            1, &pressedEvent, Unmanaged.passUnretained(self).toOpaque(), nil
        )
        log("hotkey: handler status \(status)")
    }

    private func pressed(at pressedAt: TimeInterval) {
        if IsSecureEventInputEnabled() {
            // A password field is focused: macOS hides key presses from the tap (decision 59).
            log("hotkey: secure keyboard entry is on")
        }
        // Accessibility can go without a word from macOS. The next ⌘Tab is then its own switcher's.
        if !Permission.accessibility.isGranted { claimCommandTab() }

        let heardAt = GetCurrentEventTime()
        onPress(pressedAt)
        // The wheel is on screen now, or a quick ⌘Tab has switched: the whole wait, as he feels it (decision 63).
        let heardAfter = (heardAt - pressedAt) * 1000
        let answeredAfter = (GetCurrentEventTime() - pressedAt) * 1000
        log(String(format: "hotkey: answered %.0f ms after the press (heard after %.0f ms)", answeredAfter, heardAfter))
    }

    // MARK: - ⌘Tab given back

    /// macOS's switcher stays off after the process that turned it off has ended (measured on macOS 27.0.1,
    /// 2026-12-12), so it goes on again as Roundel quits. `launchctl bootout` (install.sh, restore.sh, README >
    /// Roundel) ends Roundel with SIGTERM, which becomes a normal quit here. After a crash launchd starts Roundel
    /// again, and that one claims ⌘Tab.
    private func giveCommandTabBackAtTheEnd() {
        // No queue: the block then runs inside the quit, not after it.
        endObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification, object: nil, queue: nil
        ) { _ in
            MainActor.assumeIsolated { PrivateAPI.turnSystemSwitcher(on: true) }
            log("end: Roundel quits")
        }
        signal(SIGTERM, SIG_IGN) // or the signal would end the process before the source below hears it
        let source = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        source.setEventHandler { MainActor.assumeIsolated { NSApp.terminate(nil) } }
        source.resume()
        stopSignal = source
    }
}
