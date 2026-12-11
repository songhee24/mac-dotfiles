import CoreGraphics
import Testing

// One switch, event by event, through `reduce(state, event)`. The behaviour spec is the prototype
// (prototype/roundel-prototype.html, variant A2: openWheel / choose / commit / cancel) plus the plan's
// decisions 4 (⌥ already up), 7 (keys) and 9 (mouse).
//
// The wheel's centre is (500, 500) in every test; AppKit's y grows upward, so (500, 700) is straight up.

private let centre = CGPoint(x: 500, y: 500)
private let mouseAtOpen = CGPoint(x: 520, y: 520)

/// The wheel right after ⌥Tab with ⌥ still held.
private func opened(_ list: [WindowEntry]) -> SwitcherState {
    reduce(.closed, .hotkey(windows: list, optionIsDown: true, mouse: mouseAtOpen)).state
}

/// The state after `events`, one after another.
private func after(_ events: [SwitcherEvent], from start: SwitcherState) -> SwitcherState {
    events.reduce(start) { state, event in reduce(state, event).state }
}

private func chosenIndex(_ state: SwitcherState) -> Int? {
    guard case .open(let wheel) = state else { return nil }
    return wheel.chosenIndex
}

@Suite struct OpeningTheWheel {
    @Test func theHotkeyShowsTheWheelWithThePreviousWindowChosen() {
        let (state, effects) = reduce(.closed, .hotkey(windows: windows(5), optionIsDown: true, mouse: mouseAtOpen))

        #expect(chosenIndex(state) == 1)
        #expect(effects == [.show])
    }

    @Test func withOneWindowThatWindowIsChosen() {
        #expect(chosenIndex(opened(windows(1))) == 0)
    }

    @Test func withNoWindowsTheWheelOpensEmptyAndCommittingFocusesNothing() {
        let empty = opened([])
        #expect(empty == .open(OpenWheel(windows: [], chosenIndex: nil, restingMouse: mouseAtOpen)))

        let (state, effects) = reduce(empty, .optionReleased)

        #expect(state == .closed)
        #expect(effects == [.hide])
    }

    @Test func aHotkeyWithOptionAlreadyUpFocusesThePreviousWindowAtOnceAndNeverShows() {
        let list = windows(5)

        let (state, effects) = reduce(.closed, .hotkey(windows: list, optionIsDown: false, mouse: mouseAtOpen))

        #expect(state == .closed)
        #expect(effects == [.focus(list[1])])
    }

    @Test func aHotkeyWithOptionAlreadyUpAndNoWindowsDoesNothing() {
        let (state, effects) = reduce(.closed, .hotkey(windows: [], optionIsDown: false, mouse: mouseAtOpen))

        #expect(state == .closed)
        #expect(effects.isEmpty)
    }

    @Test func keysAndTheMouseDoNothingWhileTheWheelIsClosed() {
        let events: [SwitcherEvent] = [
            .tab, .shiftTab, .digit(1), .arrow(.right), .mouseAt(CGPoint(x: 700, y: 500), wheelCentre: centre),
            .click, .space, .optionReleased, .escape, .actionKey(.close), .listRefreshed(windows(3)),
        ]

        for event in events {
            let (state, effects) = reduce(.closed, event)
            #expect(state == .closed)
            #expect(effects.isEmpty)
        }
    }
}

@Suite struct ChoosingWithTheKeys {
    @Test func tabChoosesTheNextWindowAndRedraws() {
        let (state, effects) = reduce(opened(windows(5)), .tab)

        #expect(chosenIndex(state) == 2)
        #expect(effects == [.redraw])
    }

    @Test func shiftTabChoosesThePreviousWindow() {
        #expect(chosenIndex(after([.shiftTab], from: opened(windows(5)))) == 0)
    }

    @Test func tabPastTheLastWindowWrapsToTheFirstAndShiftTabBack() {
        let atLast = after([.tab, .tab, .tab], from: opened(windows(5)))
        #expect(chosenIndex(atLast) == 4)

        let wrapped = after([.tab], from: atLast)
        #expect(chosenIndex(wrapped) == 0)
        #expect(chosenIndex(after([.shiftTab], from: wrapped)) == 4)
    }

    @Test func tabPastTheLastSliceOfPageOneGoesToPageTwo() throws {
        // 13 windows: page 0 holds the indexes 0…11, page 1 the index 12. Open = index 1, ten Tabs = index 11.
        let atPageEnd = after(Array(repeating: .tab, count: 10), from: opened(windows(13)))
        #expect(chosenIndex(atPageEnd) == 11)

        let state = after([.tab], from: atPageEnd)

        guard case .open(let wheel) = state else { throw NotOpen() }
        #expect(wheel.chosenIndex == 12)
        #expect(wheel.page == 1)
    }

    @Test func theArrowsStepLikeTabAndShiftTab() {
        let start = opened(windows(5))

        #expect(chosenIndex(after([.arrow(.right)], from: start)) == 2)
        #expect(chosenIndex(after([.arrow(.left)], from: start)) == 0)
    }

    @Test func theHotkeyAgainWhileOpenStepsLikeTab() {
        // The prototype: ⌥Tab on an open wheel is choose(sel + 1).
        let again = SwitcherEvent.hotkey(windows: [], optionIsDown: true, mouse: mouseAtOpen)

        #expect(chosenIndex(after([again], from: opened(windows(5)))) == 2)
    }

    @Test func aDigitChoosesThatSliceOfThePageOnScreen() {
        // Page 1 of 15 windows starts at index 12, so its digit 2 is index 13.
        let onPageTwo = after(Array(repeating: .tab, count: 11), from: opened(windows(15)))
        #expect(chosenIndex(onPageTwo) == 12)

        #expect(chosenIndex(after([.digit(2)], from: onPageTwo)) == 13)
        #expect(chosenIndex(after([.digit(5)], from: opened(windows(15)))) == 4)
    }

    @Test func aDigitWithNoSliceOnThePageOnScreenKeepsThePickAndDoesNotRedraw() {
        // Page 1 of 15 windows has three slices: digit 4 is nothing there, though window 4 exists on page 0.
        let onPageTwo = after(Array(repeating: .tab, count: 11), from: opened(windows(15)))

        let (state, effects) = reduce(onPageTwo, .digit(4))

        #expect(chosenIndex(state) == 12)
        #expect(effects.isEmpty)
    }

    @Test func aStepThatLandsOnTheSameWindowDoesNotRedraw() {
        let (state, effects) = reduce(opened(windows(1)), .tab)

        #expect(chosenIndex(state) == 0)
        #expect(effects.isEmpty)
    }

    @Test func stepsOnAnEmptyWheelDoNothing() {
        let (state, effects) = reduce(opened([]), .tab)

        #expect(chosenIndex(state) == nil)
        #expect(effects.isEmpty)
    }
}

@Suite struct ChoosingWithTheMouse {
    // Four windows = four slices of 90°: slice 0 up, 1 right, 2 down, 3 left.
    private let right = CGPoint(x: 700, y: 500)
    private let down = CGPoint(x: 500, y: 300)

    @Test func theMouseChoosesTheSliceItPointsAt() {
        let (state, effects) = reduce(opened(windows(4)), .mouseAt(down, wheelCentre: centre))

        #expect(chosenIndex(state) == 2)
        #expect(effects == [.redraw])
    }

    @Test func theMouseDoesNotChooseBeforeItHasMovedSinceTheWheelOpened() {
        // The wheel opens under a resting mouse that points at slice 2; the pick stays the previous window.
        let start = reduce(.closed, .hotkey(windows: windows(4), optionIsDown: true, mouse: down)).state

        let (state, effects) = reduce(start, .mouseAt(down, wheelCentre: centre))

        #expect(chosenIndex(state) == 1)
        #expect(effects.isEmpty)
    }

    @Test func onceMovedTheMouseChoosesEvenBackAtThePlaceWhereItRested() {
        // 2026-12-12 (review M2): the first move points at slice 1, which is already chosen, so it changes
        // no pick. It still counts as "moved": back at the resting place the mouse now picks slice 2.
        let start = reduce(.closed, .hotkey(windows: windows(4), optionIsDown: true, mouse: down)).state
        #expect(chosenIndex(start) == 1)

        let state = after([.mouseAt(right, wheelCentre: centre), .mouseAt(down, wheelCentre: centre)], from: start)

        #expect(chosenIndex(state) == 2)
    }

    @Test func theMouseInsideTheDeadZoneKeepsThePick() {
        // 45 points below the centre is inside the 46-point dead zone; 47 points is outside it.
        let (state, effects) = reduce(opened(windows(4)), .mouseAt(CGPoint(x: 500, y: 455), wheelCentre: centre))
        #expect(chosenIndex(state) == 1)
        #expect(effects.isEmpty)

        #expect(chosenIndex(after([.mouseAt(CGPoint(x: 500, y: 453), wheelCentre: centre)], from: opened(windows(4)))) == 2)
    }

    @Test func theMouseMovingWithinTheChosenSliceDoesNotRedraw() {
        let pointing = after([.mouseAt(down, wheelCentre: centre)], from: opened(windows(4)))

        let (state, effects) = reduce(pointing, .mouseAt(CGPoint(x: 510, y: 310), wheelCentre: centre))

        #expect(chosenIndex(state) == 2)
        #expect(effects.isEmpty)
    }

    @Test func theMouseChoosesAmongTheSlicesOfThePageOnScreen() {
        // Page 1 of 14 windows shows two slices (indexes 12 and 13): slice 0 is the upper half, slice 1 the lower.
        let onPageTwo = after(Array(repeating: .tab, count: 11), from: opened(windows(14)))
        #expect(chosenIndex(onPageTwo) == 12)

        #expect(chosenIndex(after([.mouseAt(down, wheelCentre: centre)], from: onPageTwo)) == 13)
    }

    @Test func theMouseOnAnEmptyWheelChoosesNothing() {
        let (state, effects) = reduce(opened([]), .mouseAt(down, wheelCentre: centre))

        #expect(chosenIndex(state) == nil)
        #expect(effects.isEmpty)
    }
}

@Suite struct EndingTheSwitch {
    @Test func releasingOptionFocusesTheChosenWindowThenHides() {
        let list = windows(5)

        let (state, effects) = reduce(after([.tab], from: opened(list)), .optionReleased)

        #expect(state == .closed)
        #expect(effects == [.focus(list[2]), .hide])
    }

    @Test func aClickAndSpaceCommitLikeReleasingOption() {
        let list = windows(5)

        #expect(reduce(opened(list), .click).effects == [.focus(list[1]), .hide])
        #expect(reduce(opened(list), .space).effects == [.focus(list[1]), .hide])
        #expect(reduce(opened(list), .click).state == .closed)
    }

    @Test func escapeHidesTheWheelAndFocusesNothing() {
        let (state, effects) = reduce(after([.tab], from: opened(windows(5))), .escape)

        #expect(state == .closed)
        #expect(effects == [.hide])
    }

    @Test func anAppWithoutWindowsIsFocusedLikeAWindow() {
        let music = appWithoutWindows("Music", pid: 7)

        let effects = reduce(opened([window(1), music]), .optionReleased).effects

        #expect(effects == [.focus(music), .hide])
    }
}

@Suite struct ActingOnTheChosenWindow {
    @Test func wAsksToCloseTheChosenWindowAndTheWheelStaysOpen() {
        let list = windows(5)
        let start = opened(list)

        let (state, effects) = reduce(start, .actionKey(.close))

        #expect(effects == [.run(.close, on: list[1])])
        #expect(state == start)
    }

    @Test func everyActionKeyRunsOnTheChosenWindowAndKeepsTheWheelOpen() {
        let list = windows(3)
        let actions: [WindowAction] = [.close, .toggleMinimized, .toggleFullScreen, .quitApp, .toggleAppHidden]

        for action in actions {
            let (state, effects) = reduce(opened(list), .actionKey(action))
            #expect(effects == [.run(action, on: list[1])])
            #expect(state == opened(list))
        }
    }

    @Test func anActionKeyOnAnEmptyWheelDoesNothing() {
        let (state, effects) = reduce(opened([]), .actionKey(.close))

        #expect(state == opened([]))
        #expect(effects.isEmpty)
    }

    @Test func aShorterRefreshedListClampsThePickToItsLastWindow() {
        let atLast = after([.shiftTab, .shiftTab], from: opened(windows(5)))
        #expect(chosenIndex(atLast) == 4)

        let (state, effects) = reduce(atLast, .listRefreshed(windows(3)))

        #expect(chosenIndex(state) == 2)
        #expect(effects == [.redraw])
    }

    @Test func afterClosingTheChosenWindowThePickStaysOnItsPlace() {
        // W on index 1 of 1, 2, 3, 4: the refreshed list is 1, 3, 4 and index 1 now holds window 3.
        let list = windows(4)
        let refreshed = [list[0], list[2], list[3]]

        let state = after([.actionKey(.close), .listRefreshed(refreshed)], from: opened(list))

        guard case .open(let wheel) = state else { Issue.record("the wheel closed"); return }
        #expect(wheel.chosen == list[2])
    }

    @Test func whenTheChosenWindowAndAnEarlierOneGoThePickLandsOnTheNextWindowLeft() {
        // 2026-12-12 (review M1). The list is A, C1, B, C2, D, E and C2 is chosen; Q quits Chrome, so C1 and
        // C2 both go: A, B, D, E. The window that followed C2 was D, so D is chosen (not E, which holds C2's old index).
        let a = window(1, pid: 1), c1 = window(2, app: "Google Chrome", pid: 9), b = window(3, pid: 3)
        let c2 = window(4, app: "Google Chrome", pid: 9), d = window(5, pid: 5), e = window(6, pid: 6)
        let onC2 = after([.tab, .tab], from: opened([a, c1, b, c2, d, e]))
        #expect(chosenIndex(onC2) == 3)

        let state = after([.actionKey(.quitApp), .listRefreshed([a, b, d, e])], from: onC2)

        guard case .open(let wheel) = state else { Issue.record("the wheel closed"); return }
        #expect(wheel.chosen == d)
    }

    @Test func aWindowAppearingBeforeThePickLeavesTheSameWindowChosen() {
        // 2026-12-12 (review M1): window 3 is chosen at index 2; a new window lands in front of it.
        let list = windows(4)
        let onWindowThree = after([.tab], from: opened(list))
        #expect(chosenIndex(onWindowThree) == 2)

        let refreshed = after([.listRefreshed([window(99, pid: 999)] + list)], from: onWindowThree)

        #expect(chosenIndex(refreshed) == 3)
        #expect(reduce(refreshed, .optionReleased).effects == [.focus(list[2]), .hide])
    }

    @Test func aChosenWindowWhoseTitleChangedIsStillTheSameWindow() {
        let list = [window(1, pid: 1), window(2, pid: 2, title: "Loadex"), window(3, pid: 3)]
        let retitled = window(2, pid: 2, title: "DAT One")

        let state = after([.listRefreshed([retitled, list[0], list[2]])], from: opened(list))

        guard case .open(let wheel) = state else { Issue.record("the wheel closed"); return }
        #expect(wheel.chosen == retitled)
    }

    @Test func aChosenAppWithoutWindowsIsFollowedByItsPid() {
        let music = appWithoutWindows("Music", pid: 7), mail = appWithoutWindows("Mail", pid: 8)
        let onMusic = after([.tab], from: opened([window(1), window(2), music, mail]))
        #expect(chosenIndex(onMusic) == 2)

        // Window 2 closed elsewhere: Music moves up to index 1, and index 2 now holds Mail.
        let state = after([.listRefreshed([window(1), music, mail])], from: onMusic)

        guard case .open(let wheel) = state else { Issue.record("the wheel closed"); return }
        #expect(wheel.chosen == music)
    }

    @Test func aListRefreshedToNothingLeavesAnEmptyWheelOpen() {
        let (state, effects) = reduce(opened(windows(2)), .listRefreshed([]))

        #expect(chosenIndex(state) == nil)
        #expect(state != .closed)
        #expect(effects == [.redraw])
    }

    @Test func anEmptyWheelThatGetsWindowsChoosesLikeAFreshOpen() {
        #expect(chosenIndex(after([.listRefreshed(windows(3))], from: opened([]))) == 1)
    }

    @Test func aRefreshWithTheSameListDoesNotRedraw() {
        let (state, effects) = reduce(opened(windows(3)), .listRefreshed(windows(3)))

        #expect(state == opened(windows(3)))
        #expect(effects.isEmpty)
    }

    @Test func aRefreshDoesNotLetAStillMousePick() {
        // The mouse rests on slice 2 of 4; the refresh must not turn that rest into a pick.
        let down = CGPoint(x: 500, y: 300)
        let start = reduce(.closed, .hotkey(windows: windows(4), optionIsDown: true, mouse: down)).state

        let state = after([.listRefreshed(windows(3)), .mouseAt(down, wheelCentre: centre)], from: start)

        #expect(chosenIndex(state) == 1)
    }
}

private struct NotOpen: Error {}
