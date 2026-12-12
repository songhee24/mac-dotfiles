import Carbon.HIToolbox
import CoreGraphics
import Testing

// ⌘ is the key held while the wheel is open (decision 58). The hotkey that opens the wheel and the key tap that hears
// the release name that key in two different ways, so both are checked here against Apple's own constants: if they
// named two keys, the wheel would close the moment it opened, or never.

@Suite struct TheKeyHeldWhileTheWheelIsOpen {
    @Test func theHotkeyOpensTheWheelOnCommand() {
        #expect(HoldKey.carbonModifier == UInt32(cmdKey))
    }

    @Test func theKeyTapHearsCommandReleased() {
        #expect(HoldKey.eventFlag == .maskCommand)
    }
}
