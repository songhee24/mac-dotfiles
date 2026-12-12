import CoreGraphics
import Testing

// S7 (2026-12-12): the action keys on the open wheel, through `reduce` (decision 7: AltTab's W close, M minimize,
// F full screen, Q quit, H hide). `reduce` only asks the app to run the action; the app sends the list read again
// (`listRefreshed`) once macOS reports what changed, so these tests play that list. The brief's tests:
// .claude/plans/roundel/S7-actions.md.
//
// A file of its own: SwitcherStateTests.swift is past the ~400 lines a file may have, and its split waits for his OK
// (decision 49). Its mouse point and two helpers (`opened`, `after`) are repeated below for the same reason.

private let mouseAtOpen = CGPoint(x: 520, y: 520)

/// The wheel right after ⌘Tab with ⌘ still held: the second entry is chosen.
private func opened(_ list: [WindowEntry]) -> SwitcherState {
    reduce(.closed, .hotkey(windows: list, holdKeyIsDown: true, mouse: mouseAtOpen)).state
}

/// The state after `events`, one after another.
private func after(_ events: [SwitcherEvent], from start: SwitcherState) -> SwitcherState {
    events.reduce(start) { state, event in reduce(state, event).state }
}

private func openWheel(_ state: SwitcherState) -> OpenWheel? {
    guard case .open(let wheel) = state else { return nil }
    return wheel
}

@Suite struct ActionKeysOnAnAppWithoutWindows {
    // Music is running with no window; it is chosen (the second entry).
    private let music = appWithoutWindows("Music", pid: 7)
    private var onMusic: SwitcherState { opened([window(1, pid: 1), music]) }

    @Test func wMAndFDoNothingThere() {
        // They act on a window, and there is none (AltTab beeps there).
        for action: WindowAction in [.close, .toggleMinimized, .toggleFullScreen] {
            let (state, effects) = reduce(onMusic, .actionKey(action))

            #expect(effects.isEmpty, "\(action)")
            #expect(state == onMusic, "\(action)")
        }
    }

    @Test func qAndHRunOnTheApp() {
        // They act on the app, which is there: a rule that blocked every key on such a slice fails here.
        for action: WindowAction in [.quitApp, .toggleAppHidden] {
            #expect(reduce(onMusic, .actionKey(action)).effects == [.run(action, on: music)], "\(action)")
        }
    }
}

@Suite struct WhatAnActionLeavesOnTheWheel {
    @Test func wOnTheLastWindowLeavesAnEmptyWheelAndCommittingFocusesNothing() {
        // Calculator quits with its last window, so the list read after W is empty.
        let only = window(1, app: "Calculator", pid: 3)
        let start = opened([only])

        let (afterW, effects) = reduce(start, .actionKey(.close))
        #expect(effects == [.run(.close, on: only)])
        // The wheel waits for macOS's answer: a "Save changes?" sheet would keep the window.
        #expect(afterW == start)

        let (empty, redraw) = reduce(afterW, .listRefreshed([]))
        #expect(openWheel(empty)?.chosen == nil)
        #expect(redraw == [.redraw])

        let (state, commit) = reduce(empty, .holdKeyReleased)
        #expect(state == .closed)
        #expect(commit == [.hide])
    }

    @Test func wOnTheOnlyWindowOfAnAppThatKeepsRunningLeavesTheAppChosen() {
        // TextEdit keeps running with no window, so it comes back last, as an app without windows (decision 5), and
        // the pick lands on it: nothing followed the closed window (decision 25). Releasing ⌘ switches to the app.
        let document = window(1, app: "TextEdit", pid: 4)
        let onDocument = opened([document])

        let refreshed = after(
            [.actionKey(.close), .listRefreshed([appWithoutWindows("TextEdit", pid: 4)])], from: onDocument
        )

        #expect(openWheel(refreshed)?.chosen == appWithoutWindows("TextEdit", pid: 4))
        #expect(reduce(refreshed, .holdKeyReleased).effects == [.focus(appWithoutWindows("TextEdit", pid: 4)), .hide])
    }

    @Test func qRemovesEverySliceOfTheAppOnceTheListIsReadAgain() {
        // TextEdit has two windows; the first is chosen. Q quits TextEdit, so both slices go.
        let a = window(1, pid: 1), t1 = window(2, app: "TextEdit", pid: 9)
        let b = window(3, pid: 3), t2 = window(4, app: "TextEdit", pid: 9)
        let onT1 = opened([a, t1, b, t2])

        let (afterQ, effects) = reduce(onT1, .actionKey(.quitApp))
        #expect(effects == [.run(.quitApp, on: t1)])
        // Nothing goes before macOS answers: TextEdit may ask to save, or refuse to quit.
        #expect(afterQ == onT1)

        let refreshed = after([.listRefreshed([a, b])], from: afterQ)

        #expect(openWheel(refreshed)?.windows.contains { $0.pid == 9 } == false)
        // The first window after the chosen one that is still there takes the pick (decision 25).
        #expect(openWheel(refreshed)?.chosen == b)
    }

    @Test func hKeepsTheSlicesOfTheAppMarkedHidden() {
        let a = window(1, pid: 1), t1 = window(2, app: "TextEdit", pid: 9)
        let b = window(3, pid: 3), t2 = window(4, app: "TextEdit", pid: 9)
        let onT1 = opened([a, t1, b, t2])
        let hiddenT1 = window(2, app: "TextEdit", pid: 9, appHidden: true)
        let hiddenT2 = window(4, app: "TextEdit", pid: 9, appHidden: true)

        #expect(reduce(onT1, .actionKey(.toggleAppHidden)).effects == [.run(.toggleAppHidden, on: t1)])
        let refreshed = after([.actionKey(.toggleAppHidden), .listRefreshed([a, hiddenT1, b, hiddenT2])], from: onT1)

        #expect(openWheel(refreshed)?.windows == [a, hiddenT1, b, hiddenT2])
        #expect(openWheel(refreshed)?.chosen == hiddenT1)
    }
}
