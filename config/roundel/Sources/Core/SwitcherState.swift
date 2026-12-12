import CoreGraphics

// One switch as pure values: an event comes in, `reduce` gives the new state and what the app must do.
// Nothing here reads a clock, a key or a window; the app (S3–S7) turns keys into events and runs the effects.
//
// The file reads in the order a switch happens:
//   1. the events and the effects
//   2. the state: closed, or an open wheel
//   3. reduce: closed → the hotkey opens the wheel
//   4.         open   → choosing (keys, mouse) · acting on the chosen window · ending (commit, cancel)
//
// The behaviour spec is prototype/roundel-prototype.html, variant A2 (openWheel, choose, commit, cancel)
// and the plan's decisions 4, 7 and 9 (.claude/plans/roundel-mac-2026-12-12.md).

// MARK: - 1. Events and effects

/// What happened, as the app saw it.
enum SwitcherEvent: Equatable {
    /// ⌘Tab. `windows` is the list in recent order, `holdKeyIsDown` whether ⌘ is still held at this moment,
    /// `mouse` where the pointer is (the same coordinates as `mouseAt`).
    case hotkey(windows: [WindowEntry], holdKeyIsDown: Bool, mouse: CGPoint)
    case tab
    case shiftTab
    case arrow(Arrow)
    /// A digit key, 1…9.
    case digit(Int)
    /// The pointer's place and the centre of the wheel, both in AppKit's coordinates (y grows upward).
    case mouseAt(CGPoint, wheelCentre: CGPoint)
    case click
    case space
    case holdKeyReleased
    case escape
    /// W, M, F, Q or H (decision 7).
    case actionKey(WindowAction)
    /// The window list changed while the wheel is open, for example after W closed a window.
    case listRefreshed([WindowEntry])
}

enum Arrow: Equatable {
    case left
    case right
}

/// What an action key does to the chosen window, as in AltTab (decision 7).
enum WindowAction: Equatable {
    /// W
    case close
    /// M: minimize, or bring back a minimized window.
    case toggleMinimized
    /// F
    case toggleFullScreen
    /// Q
    case quitApp
    /// H: hide the app, or show a hidden one.
    case toggleAppHidden

    /// W, M and F act on a window; Q and H act on its app, so only they work on an app without windows (S7 brief,
    /// 2026-12-12; AltTab beeps at the other three there).
    var needsAWindow: Bool {
        switch self {
        case .close, .toggleMinimized, .toggleFullScreen: true
        case .quitApp, .toggleAppHidden: false
        }
    }
}

/// What the app must do now, in this order.
enum SwitcherEffect: Equatable {
    /// Put the wheel on screen; what it shows is the new state.
    case show
    /// The wheel is on screen and what it shows has changed.
    case redraw
    case hide
    /// Switch to this window (for an app without windows: to the app).
    case focus(WindowEntry)
    case run(WindowAction, on: WindowEntry)
}

// MARK: - 2. The state

enum SwitcherState: Equatable {
    case closed
    case open(OpenWheel)
}

/// The wheel while it is on screen.
struct OpenWheel: Equatable {
    /// Every window, in recent order; the wheel shows one page of them.
    let windows: [WindowEntry]
    /// The index of the chosen window in `windows`; nil only when there are no windows.
    let chosenIndex: Int?
    /// Where the pointer was when the wheel opened, until it moves. A resting mouse picks nothing
    /// (decision 9), so the wheel can open under the pointer and still show the previous window chosen.
    let restingMouse: CGPoint?

    var chosen: WindowEntry? {
        chosenIndex.map { windows[$0] }
    }

    /// The page on screen: the page of the chosen window (the prototype's `page = floor(sel / PER_PAGE)`).
    var page: Int {
        WheelPaging.page(of: chosenIndex ?? 0)
    }

    func choosing(_ index: Int) -> OpenWheel {
        OpenWheel(windows: windows, chosenIndex: index, restingMouse: restingMouse)
    }

    func withMouseMoved() -> OpenWheel {
        OpenWheel(windows: windows, chosenIndex: chosenIndex, restingMouse: nil)
    }
}

// MARK: - 3. Closed: the hotkey opens the wheel

typealias SwitcherStep = (state: SwitcherState, effects: [SwitcherEffect])

func reduce(_ state: SwitcherState, _ event: SwitcherEvent) -> SwitcherStep {
    switch state {
    case .closed:
        return reduceClosed(event)
    case .open(let wheel):
        return reduceOpen(wheel, event)
    }
}

private func reduceClosed(_ event: SwitcherEvent) -> SwitcherStep {
    // A closed wheel hears only the hotkey; the app's key tap is off then (decision 3).
    guard case .hotkey(let windows, let holdKeyIsDown, let mouse) = event else {
        return (.closed, [])
    }
    let previousWindow = indexChosenOnOpen(windowCount: windows.count)

    // Decision 4: a quick ⌘Tab, with ⌘ already up, switches to the previous window at once, as Alt+Tab does.
    // The wheel is never shown, so nothing has to hide it.
    guard holdKeyIsDown else {
        return (.closed, previousWindow.map { [.focus(windows[$0])] } ?? [])
    }

    let wheel = OpenWheel(windows: windows, chosenIndex: previousWindow, restingMouse: mouse)
    return (.open(wheel), [.show])
}

/// The window chosen when the wheel opens: the previous one. The list is recent first, so index 0 is the
/// window in use and index 1 the one before it (the prototype's `sel = 1`). One window: that one. None: nil.
private func indexChosenOnOpen(windowCount: Int) -> Int? {
    guard windowCount > 0 else { return nil }
    return min(1, windowCount - 1)
}

// MARK: - 4. Open: choosing, acting, ending

private func reduceOpen(_ wheel: OpenWheel, _ event: SwitcherEvent) -> SwitcherStep {
    switch event {
    // Choosing with the keys. ⌘Tab on an open wheel is one more Tab (the prototype's keydown handler).
    case .hotkey, .tab, .arrow(.right):
        return choose(stepped(wheel, by: 1), in: wheel)
    case .shiftTab, .arrow(.left):
        return choose(stepped(wheel, by: -1), in: wheel)
    case .digit(let digit):
        let index = WheelPaging.index(forDigit: digit, onPage: wheel.page, count: wheel.windows.count)
        return choose(index, in: wheel)

    // Choosing with the mouse.
    case .mouseAt(let point, let wheelCentre):
        return reduceMouse(wheel, at: point, wheelCentre: wheelCentre)

    // Acting on the chosen window. The wheel stays open; the app sends `listRefreshed` when the list changed.
    // 2026-12-12 (S7): W, M and F on an app without windows do nothing (← every key ran on any chosen slice).
    case .actionKey(let action):
        guard let chosen = wheel.chosen, !(action.needsAWindow && chosen.isAppWithoutWindows) else {
            return (.open(wheel), [])
        }
        return (.open(wheel), [.run(action, on: chosen)])
    case .listRefreshed(let windows):
        return refresh(wheel, with: windows)

    // Ending.
    case .holdKeyReleased, .click, .space:
        return commit(wheel)
    case .escape:
        return (.closed, [.hide])
    }
}

/// The window `offset` steps from the chosen one, wrapping over the whole list, so a step past the page's
/// last slice lands on the next page. Nil on an empty wheel.
private func stepped(_ wheel: OpenWheel, by offset: Int) -> Int? {
    guard let chosenIndex = wheel.chosenIndex else { return nil }
    return WheelPaging.step(from: chosenIndex, by: offset, count: wheel.windows.count)
}

/// Makes `index` the chosen window. Nil (a key or a point that picks nothing) and the window already
/// chosen change nothing and draw nothing: a mouse moving inside one slice costs no redraw.
private func choose(_ index: Int?, in wheel: OpenWheel) -> SwitcherStep {
    guard let index, index != wheel.chosenIndex else { return (.open(wheel), []) }
    return (.open(wheel.choosing(index)), [.redraw])
}

/// Decision 9: the direction from the wheel's centre picks a slice of the page on screen; inside the dead
/// zone the pick stays; and the mouse picks only after it has moved since the wheel opened.
private func reduceMouse(_ wheel: OpenWheel, at point: CGPoint, wheelCentre: CGPoint) -> SwitcherStep {
    guard point != wheel.restingMouse else { return (.open(wheel), []) }
    let wheel = wheel.withMouseMoved()

    let slicesOnPage = WheelPaging.items(onPage: wheel.page, count: wheel.windows.count)
    let slice = WheelGeometry.sliceIndex(
        at: point, centre: wheelCentre, sliceCount: slicesOnPage.count, deadZone: Settings.deadZone
    )
    return choose(slice.map { slicesOnPage.lowerBound + $0 }, in: wheel)
}

/// The list changed under the open wheel.
///
/// 2026-12-12 (review M1) ← the pick kept its index, clamped to the last window. That chose a wrong
/// window whenever the list changed in front of the pick: a new window there, or Q taking an earlier
/// window of the same app along. Now the pick follows its window.
private func refresh(_ wheel: OpenWheel, with windows: [WindowEntry]) -> SwitcherStep {
    guard windows != wheel.windows else { return (.open(wheel), []) }

    let refreshed = OpenWheel(
        windows: windows,
        chosenIndex: indexChosenAfterRefresh(wheel, windows: windows),
        restingMouse: wheel.restingMouse
    )
    return (.open(refreshed), [.redraw])
}

/// Where the pick lands in the refreshed list (decision 25).
private func indexChosenAfterRefresh(_ wheel: OpenWheel, windows: [WindowEntry]) -> Int? {
    // The wheel was empty, or is empty now: choose as on opening.
    guard let oldIndex = wheel.chosenIndex, !windows.isEmpty else {
        return indexChosenOnOpen(windowCount: windows.count)
    }
    let oldChosen = wheel.windows[oldIndex]

    // The chosen window is still there: it stays chosen, wherever it sits now.
    if let newIndex = windows.firstIndex(where: { $0.isSameSlice(as: oldChosen) }) {
        return newIndex
    }

    // The chosen app had no windows and now has one: its window takes the pick. One way only: a chosen window
    // whose app is now listed without windows (W on the app's last window) is gone, as below.
    if oldChosen.isAppWithoutWindows, let appWindow = windows.firstIndex(where: { $0.pid == oldChosen.pid }) {
        return appWindow
    }

    // The chosen window is gone (W closed it, Q quit its app): the first window after it in the old list
    // that is still there takes the pick, wherever it sits now. Nothing after it is left: the last window.
    //
    // 2026-12-12 (S2 re-check) ← that window's index was the count of the earlier windows still there,
    // clamped to the last window. The count is wrong when a new window comes in front in the same refresh
    // (F, A, B, C with B chosen → N, F, A, C chose A, not C). The old code:
    // `git show 76a6214:config/roundel/Sources/Core/SwitcherState.swift`.
    for follower in wheel.windows[(oldIndex + 1)...] {
        if let newIndex = windows.firstIndex(where: { $0.isSameSlice(as: follower) }) {
            return newIndex
        }
    }
    return windows.count - 1
}

/// The switch itself: focus the chosen window, then take the wheel away. An empty wheel only hides.
/// The window moves to the front of the recent order by the focus event that follows (decision 6,
/// `RecentOrder.touched`), not here.
/// 2026-12-12 (S4, decision 35): the app's Switcher also touches it the moment it runs `focus`
/// (FocusTracker.touched), so a second quick ⌘Tab never waits for that event (D22's S2-review amendment).
private func commit(_ wheel: OpenWheel) -> SwitcherStep {
    guard let chosen = wheel.chosen else { return (.closed, [.hide]) }
    return (.closed, [.focus(chosen), .hide])
}
