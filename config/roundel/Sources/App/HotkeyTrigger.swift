import AppKit
import Carbon.HIToolbox

/// ⌘Tab: the Carbon hotkey that opens the wheel (decision 3; ⌘ since decision 58). It only reports each press, with the
/// press's time; Switcher.hotkeyPressed decides what a press does, since that depends on whether the wheel is open.
///
/// macOS's own switcher takes ⌘Tab before any app's hotkey. So Roundel turns it off while it can open the wheel, as
/// AltTab does, and on again when it cannot (CommandTabOwner): ⌘Tab always opens one of the two.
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

    /// nil while another app holds ⌘Tab for itself alone.
    private var hotkey: EventHotKeyRef?
    private var appQuitObserver: NSObjectProtocol?
    private var terminationSignal: DispatchSourceSignal?

    /// "RNDL": marks Roundel's hotkey among the app's Carbon events.
    private static let hotkeySignature: OSType = 0x524E_444C

    func start() {
        hearPresses()
        claimCommandTab()
        // Any app that quits may be a switcher that turned macOS's own one on again as it left (AltTab does), or that
        // held ⌘Tab for itself alone, so ⌘Tab is claimed again then.
        appQuitObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.claimCommandTab() }
        }
        giveCommandTabBackWhenEnded()
    }

    // MARK: - ⌘Tab claimed

    /// Makes ⌘Tab open the wheel if Roundel can answer it now, and leaves it to macOS's own switcher if it cannot.
    /// Called at launch, when Accessibility changes and when an app quits; a call that finds all in place does nothing.
    func claimCommandTab() {
        if hotkey == nil { register() }
        let owner = CommandTabOwner(
            roundelHoldsHotkey: hotkey != nil, accessibilityIsGranted: Permission.accessibility.isGranted
        )
        switch owner {
        case .roundel: PrivateAPI.turnSystemSwitcher(on: false)
        case .macOS: PrivateAPI.turnSystemSwitcher(on: true)
        case .anotherApp: break
        }
    }

    private func register() {
        // Exclusive (S3 review L3): only Roundel hears ⌘Tab then, also while an app that shares the key runs, as
        // AltTab does (CarbonEvents.h: a shared key is silent while another app holds it exclusively). If another app
        // already holds it exclusively, macOS says so now (-9878).
        let status = RegisterEventHotKey(
            UInt32(kVK_Tab), HoldKey.carbonModifier, EventHotKeyID(signature: Self.hotkeySignature, id: 1),
            GetApplicationEventTarget(), UInt32(kEventHotKeyExclusive), &hotkey
        )
        log("hotkey \(HoldKey.symbol)Tab: " + Self.describe(status))
    }

    private static func describe(_ registerStatus: OSStatus) -> String {
        switch registerStatus {
        case noErr: "registered"
        case OSStatus(eventHotKeyExistsErr): "NOT registered (-9878): another app holds it"
        default: "NOT registered (status \(registerStatus))"
        }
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
            // A password field is focused: macOS may hide the keys from the tap (the S3 live check measures it).
            log("hotkey: secure keyboard entry is on")
        }
        onPress(pressedAt)
    }

    // MARK: - ⌘Tab given back

    /// macOS's switcher stays off after the process that turned it off has ended (checked on macOS 27.0.1, 2026-12-12),
    /// so it goes on again before Roundel ends: `launchctl bootout` (install.sh, restore.sh, README > Roundel) sends
    /// SIGTERM. After a crash launchd starts Roundel again at once, and that one claims ⌘Tab.
    private func giveCommandTabBackWhenEnded() {
        signal(SIGTERM, SIG_IGN) // or the signal would end the process before the source below hears it
        let source = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        source.setEventHandler { [weak self] in
            MainActor.assumeIsolated {
                if self?.hotkey != nil { PrivateAPI.turnSystemSwitcher(on: true) }
            }
            log("end: macOS asked Roundel to stop")
            exit(0)
        }
        source.resume()
        terminationSignal = source
    }
}
