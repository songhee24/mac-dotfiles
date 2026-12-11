import AppKit
import Carbon.HIToolbox

/// ⌥Tab: the Carbon hotkey that opens the wheel (decision 3).
///
/// While the wheel is closed this hotkey is all Roundel listens to; the key tap is off. While the wheel is open the
/// key tap reports every key, Tab included, so a hotkey arriving then is dropped: one physical Tab = one tab
/// (S2 review). The file reads in that order: start · a press.
@MainActor
final class HotkeyTrigger {
    /// ⌥Tab on a closed wheel. `optionIsDown`: whether ⌥ is still held at this moment (decision 4).
    var onHotkey: @MainActor (_ optionIsDown: Bool) -> Void = { _ in }

    private let keyTap: KeyTap
    private var hotkey: EventHotKeyRef?

    /// "RNDL": marks Roundel's hotkey among the app's Carbon events.
    private static let hotkeySignature: OSType = 0x524E_444C

    init(keyTap: KeyTap) {
        self.keyTap = keyTap
    }

    // MARK: - Start

    /// Registers ⌥Tab, and makes the key tap (off) when Accessibility allows it; else the next ⌥Tab tries again.
    func start() {
        registerHotkey()
        if keyTap.makeIfAllowed() {
            log("key tap: ready, off until the wheel opens")
        }
    }

    private func registerHotkey() {
        var pressedEvent = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let handlerStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, _, userData in
                // Carbon calls this on the main thread, for Roundel's one hotkey.
                guard let userData else { return OSStatus(eventNotHandledErr) }
                let trigger = Unmanaged<HotkeyTrigger>.fromOpaque(userData).takeUnretainedValue()
                MainActor.assumeIsolated { trigger.pressed() }
                return noErr
            },
            1, &pressedEvent, Unmanaged.passUnretained(self).toOpaque(), nil
        )
        // 2026-12-12: macOS 15 refused hotkeys whose only modifier is ⌥; a probe on macOS 27.0.1 got noErr for ⌥Tab.
        // Both statuses are logged, so a refusal shows in the log at once (0 = noErr).
        let registerStatus = RegisterEventHotKey(
            UInt32(kVK_Tab), UInt32(optionKey), EventHotKeyID(signature: Self.hotkeySignature, id: 1),
            GetApplicationEventTarget(), 0, &hotkey
        )
        log("hotkey ⌥Tab: handler status \(handlerStatus), register status \(registerStatus)")
    }

    // MARK: - A press

    private func pressed() {
        // One source of keys while the wheel is open: the tap reports every press then, Tab included, so this
        // hotkey would step a second time. It is dropped before anything else, before any window list is made.
        guard !keyTap.isOn else {
            log("hotkey: dropped, the wheel is open and its key tap reports Tab")
            return
        }
        // The wheel needs the tap to hear ⌥ released, and the tap needs Accessibility. Checked at every press:
        // macOS may have granted it, or taken it away, since the last one.
        guard Permission.accessibility.isGranted, keyTap.makeIfAllowed() else {
            log("hotkey: ignored, Accessibility is missing, so the key tap cannot run")
            return
        }
        if IsSecureEventInputEnabled() {
            // A password field is focused: macOS may hide the keys from the tap (the S3 live check measures it).
            log("hotkey: secure keyboard entry is on")
        }
        onHotkey(KeyTap.optionIsDown())
    }
}
