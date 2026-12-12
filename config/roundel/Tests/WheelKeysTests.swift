import Carbon.HIToolbox
import CoreGraphics
import Testing

// The keys of the open wheel (decisions 3 and 7). Every key is given by Apple's own virtual key code
// (Carbon's kVK_… constants, HIToolbox/Events.h), so these tests check WheelKeys' numbers against the header
// instead of repeating them. A key code names a key's place on the keyboard, not its letter: on the Russian
// layout the W key types "ц" and still sends kVK_ANSI_W, so the wheel works the same there.

private func pressed(_ keyCode: Int, shift: Bool = false, held: Bool = false) -> SwitcherEvent? {
    WheelKeys.event(forKeyCode: CGKeyCode(keyCode), shift: shift, isRepeat: held)
}

@Suite struct KeysOfTheOpenWheel {
    @Test func tabStepsForwardAndShiftTabBack() {
        #expect(pressed(kVK_Tab) == .tab)
        #expect(pressed(kVK_Tab, shift: true) == .shiftTab)
    }

    // The top row's codes are not in order (5 and 6 are swapped, 7, 8 and 9 are scattered), so each digit is
    // checked on its own key.
    @Test(arguments: zip(
        [kVK_ANSI_1, kVK_ANSI_2, kVK_ANSI_3, kVK_ANSI_4, kVK_ANSI_5, kVK_ANSI_6, kVK_ANSI_7, kVK_ANSI_8, kVK_ANSI_9],
        1...9
    ))
    func eachDigitKeyPicksItsSlice(keyCode: Int, digit: Int) {
        #expect(pressed(keyCode) == .digit(digit))
    }

    @Test func zeroPicksNothingBecauseTheSlicesAreNumberedOneToNine() {
        #expect(pressed(kVK_ANSI_0) == nil)
    }

    @Test func escapeCancelsAndSpaceCommits() {
        #expect(pressed(kVK_Escape) == .escape)
        #expect(pressed(kVK_Space) == .space)
    }

    @Test func theLeftAndRightArrowsStep() {
        #expect(pressed(kVK_LeftArrow) == .arrow(.left))
        #expect(pressed(kVK_RightArrow) == .arrow(.right))
    }

    // As in AltTab (decision 7). Matched by the key's place: on the Russian layout these keys type
    // "ц", "ь", "й", "р" and "а", and they act the same.
    @Test func wMQHAndFActOnTheChosenWindowWhateverTheLayout() {
        #expect(pressed(kVK_ANSI_W) == .actionKey(.close))
        #expect(pressed(kVK_ANSI_M) == .actionKey(.toggleMinimized))
        #expect(pressed(kVK_ANSI_Q) == .actionKey(.quitApp))
        #expect(pressed(kVK_ANSI_H) == .actionKey(.toggleAppHidden))
        #expect(pressed(kVK_ANSI_F) == .actionKey(.toggleFullScreen))
    }

    @Test func aKeyTheWheelDoesNotUseGivesNoEvent() {
        #expect(pressed(kVK_ANSI_A) == nil)
        #expect(pressed(kVK_Return) == nil)
        #expect(pressed(kVK_UpArrow) == nil)
    }

    @Test func shiftChangesOnlyTab() {
        #expect(pressed(kVK_ANSI_W, shift: true) == .actionKey(.close))
        #expect(pressed(kVK_ANSI_1, shift: true) == .digit(1))
        #expect(pressed(kVK_LeftArrow, shift: true) == .arrow(.left))
        #expect(pressed(kVK_Escape, shift: true) == .escape)
    }
}

// A held key sends the same press again and again (the keyboard's auto-repeat).
@Suite struct HeldKeys {
    @Test func aHeldTabOrArrowKeepsSteppingLikeCommandTab() {
        #expect(pressed(kVK_Tab, held: true) == .tab)
        #expect(pressed(kVK_Tab, shift: true, held: true) == .shiftTab)
        #expect(pressed(kVK_LeftArrow, held: true) == .arrow(.left))
        #expect(pressed(kVK_RightArrow, held: true) == .arrow(.right))
    }

    // A held W must not close one window after another. A held digit would pick the same slice again; Esc and
    // Space have already closed the wheel by their first press.
    @Test func everyOtherHeldKeyActsOnlyOnItsFirstPress() {
        let keysThatActOnce = [
            kVK_ANSI_W, kVK_ANSI_M, kVK_ANSI_Q, kVK_ANSI_H, kVK_ANSI_F, kVK_ANSI_1, kVK_ANSI_9, kVK_Escape, kVK_Space,
        ]

        for keyCode in keysThatActOnce {
            #expect(pressed(keyCode, held: true) == nil)
            #expect(pressed(keyCode) != nil)
        }
    }
}
