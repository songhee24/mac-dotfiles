import CoreGraphics

/// The key held while the wheel is open: ⌘Tab opens the wheel, and letting go of ⌘ switches (decision 58).
///
/// One place, because two parts must mean the same key: the hotkey that opens the wheel and the key tap that hears the
/// release. Core needs no Carbon, so it keeps its own copy of Carbon's number; Tests/HoldKeyTests.swift checks it.
///
/// ← Until 2026-12-12 it was ⌥ (0x0800, `.maskAlternate`, "⌥"). Back to it: those three values, and HotkeyTrigger
/// leaves macOS's own ⌘Tab switcher alone.
enum HoldKey {
    /// For the Carbon hotkey (HotkeyTrigger).
    static let carbonModifier: UInt32 = 0x0100
    /// For the key tap (KeyTap).
    static let eventFlag: CGEventFlags = .maskCommand
    /// For the log.
    static let symbol = "⌘"
}
