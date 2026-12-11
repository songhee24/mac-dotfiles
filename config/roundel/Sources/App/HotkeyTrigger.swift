import AppKit
import Carbon.HIToolbox

/// ⌥Tab: the Carbon hotkey that opens the wheel (decision 3). It only reports each press, with the press's time;
/// Switcher.hotkeyPressed decides what a press does, since that depends on whether the wheel is open.
///
/// 2026-12-12 (S3 review M1): the drop on an open wheel and the Accessibility check moved from here to the Switcher,
/// which now turns the key tap on before it makes the window list. The old code:
/// `git show 6283eff:config/roundel/Sources/App/HotkeyTrigger.swift`.
@MainActor
final class HotkeyTrigger {
    /// ⌥Tab was pressed. `pressedAt`: the hotkey event's time on Carbon's event clock (seconds since startup),
    /// the clock KeyTap.onSince uses too.
    var onPress: @MainActor (_ pressedAt: TimeInterval) -> Void = { _ in }

    private var hotkey: EventHotKeyRef?

    /// "RNDL": marks Roundel's hotkey among the app's Carbon events.
    private static let hotkeySignature: OSType = 0x524E_444C

    func start() {
        var pressedEvent = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let handlerStatus = InstallEventHandler(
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
        // Exclusive (S3 review L3): if another app already holds ⌥Tab exclusively, macOS says so now (-9878) instead
        // of both apps hearing it. 2026-12-12: macOS 15 refused hotkeys whose only modifier is ⌥; a probe on
        // macOS 27.0.1 got noErr for ⌥Tab.
        let registerStatus = RegisterEventHotKey(
            UInt32(kVK_Tab), UInt32(optionKey), EventHotKeyID(signature: Self.hotkeySignature, id: 1),
            GetApplicationEventTarget(), UInt32(kEventHotKeyExclusive), &hotkey
        )
        log("hotkey ⌥Tab: handler status \(handlerStatus), " + Self.describe(registerStatus))
    }

    private static func describe(_ registerStatus: OSStatus) -> String {
        switch registerStatus {
        case noErr: "registered"
        case OSStatus(eventHotKeyExistsErr): "NOT registered (-9878): another app holds ⌥Tab"
        default: "NOT registered (status \(registerStatus))"
        }
    }

    private func pressed(at pressedAt: TimeInterval) {
        if IsSecureEventInputEnabled() {
            // A password field is focused: macOS may hide the keys from the tap (the S3 live check measures it).
            log("hotkey: secure keyboard entry is on")
        }
        onPress(pressedAt)
    }
}
