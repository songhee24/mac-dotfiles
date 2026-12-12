import Carbon.HIToolbox
import CoreGraphics

/// The key held while the wheel is open: ⌘Tab opens the wheel, and letting go of ⌘ switches (decision 58).
///
/// One place, because the hotkey that opens the wheel and the key tap that hears the release must mean the same key.
///
/// ← Until 2026-12-12 it was ⌥ (`optionKey`, `.maskAlternate`, "⌥"). Back to it: those three values, and HotkeyTrigger
/// leaves macOS's own ⌘Tab switcher alone.
enum HoldKey {
    /// For the Carbon hotkey (HotkeyTrigger).
    static let carbonModifier = UInt32(cmdKey)
    /// For the key tap (KeyTap).
    static let eventFlag = CGEventFlags.maskCommand
    /// For the log.
    static let symbol = "⌘"
}
