import Testing

// Who answers ⌘Tab (decision 58). macOS's own switcher takes ⌘Tab before any app's hotkey, so Roundel must turn it off
// to be heard, and must turn it on again whenever Roundel cannot open the wheel: ⌘Tab is never dead.

@Suite struct WhoAnswersCommandTab {
    @Test func roundelAnswersWhenItHoldsTheHotkeyAndHasAccessibility() {
        #expect(CommandTabOwner(roundelHoldsHotkey: true, accessibilityIsGranted: true) == .roundel)
    }

    @Test func macOSAnswersWhileRoundelHasNoAccessibility() {
        // Without Accessibility the key tap cannot run, so the wheel could not hear ⌘ released.
        #expect(CommandTabOwner(roundelHoldsHotkey: true, accessibilityIsGranted: false) == .macOS)
    }

    @Test(arguments: [true, false])
    func anotherAppThatHoldsCommandTabKeepsIt(accessibilityIsGranted: Bool) {
        // AltTab holding ⌘Tab has turned macOS's switcher off for itself; Roundel must not turn it on under it.
        #expect(
            CommandTabOwner(roundelHoldsHotkey: false, accessibilityIsGranted: accessibilityIsGranted) == .anotherApp
        )
    }
}
