/// Who answers ⌘Tab now (decision 58).
///
/// macOS's own switcher takes ⌘Tab before any app's hotkey, so one of the two must always be ready: Roundel with
/// macOS's switcher turned off, or macOS's switcher turned on. The app turns it on or off to match (HotkeyTrigger).
enum CommandTabOwner: Equatable {
    /// macOS's switcher is off and the wheel opens.
    case roundel
    /// Roundel cannot open the wheel, so macOS's switcher is on.
    case macOS
    /// Another switcher (AltTab) holds the hotkey. How it deals with macOS's switcher is its own affair.
    case anotherApp

    init(roundelHoldsHotkey: Bool, accessibilityIsGranted: Bool) {
        guard roundelHoldsHotkey else {
            self = .anotherApp
            return
        }
        self = accessibilityIsGranted ? .roundel : .macOS
    }
}
