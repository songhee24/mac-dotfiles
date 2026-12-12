import AppKit
import Carbon.HIToolbox

/// The app's half of a switch: it holds the switcher's state, decides what ⌘Tab does, gives each event to Core's
/// `reduce`, runs the effects, and keeps the key tap on from the hotkey until the wheel closes; a quick ⌘Tab turns it
/// on and off inside the hotkey (decision 3; S3 re-check F2, 2026-12-12).
///
/// S4 (2026-12-12): the list is the real one (WindowCatalog in FocusTracker's recent order) and `focus` switches
/// (WindowFocus). S5 (2026-12-12): `show` / `redraw` / `hide` put the wheel on screen (WheelPanel), whose mouse moves
/// and clicks come back here as events. S7 (2026-12-12): `run` hands the action key to WindowActions, and macOS's
/// answer comes back as `listChanged`, which reads the list again (decision 47). (← S5: "`run` stays a log line until
/// S7".)
/// (← S4: `show` / `redraw` / `hide` were log lines only:
/// `git show dd3607a:config/roundel/Sources/App/Switcher.swift`.)
/// (← S3: every effect was only a log line, and the list came from a closure that main.swift filled with placeholder
/// windows: `git show bdd1911:config/roundel/Sources/App/Switcher.swift`.)
///
/// The file reads in the order of one ⌘Tab: the hotkey (Accessibility, an open wheel, the tap) · the list · reduce ·
/// the effects.
@MainActor
final class Switcher {
    private var state: SwitcherState = .closed
    private let keyTap: KeyTap
    private let catalog: WindowCatalog
    private let focusTracker: FocusTracker
    private let windowFocus: WindowFocus
    private let wheelPanel: WheelPanel
    private let windowActions: WindowActions

    /// The list is built while the key tap holds the session's keyboard (decision 32); a build longer than this is
    /// marked in the log. 0.1 s is about where a pause stops feeling instant.
    private static let listBuildBudgetMs = 100.0

    init(
        keyTap: KeyTap, catalog: WindowCatalog, focusTracker: FocusTracker, windowFocus: WindowFocus,
        wheelPanel: WheelPanel, windowActions: WindowActions
    ) {
        self.keyTap = keyTap
        self.catalog = catalog
        self.focusTracker = focusTracker
        self.windowFocus = windowFocus
        self.wheelPanel = wheelPanel
        self.windowActions = windowActions
    }

    /// ⌘Tab, from the Carbon hotkey. `pressedAt`: the press's time on Carbon's event clock (seconds since startup).
    func hotkeyPressed(at pressedAt: TimeInterval) {
        // 1. Accessibility, checked first at every press (S3 review L5): the wheel needs the key tap to hear ⌘
        //    released, and the tap needs Accessibility. When macOS has taken it away, an open wheel closes, as its
        //    tap hears nothing any more.
        guard Permission.accessibility.isGranted else {
            log(state.isOpen ? "hotkey: Accessibility is gone, the open wheel closes"
                : "hotkey: ignored, Accessibility is missing")
            if state.isOpen { send(.escape) }
            return
        }

        // 2. An open wheel: a Tab its key tap did not hear, so it counts as one (decision 59). While a password field
        //    is focused, macOS hides key presses from every tap, and Tab works only this way.
        //    ← 2026-12-12: it was dropped until the live check settled decision 28's table (row i: the tap heard all
        //    26 Tabs, and Carbon reported none of them). One press can step twice only after a tap timeout.
        guard !state.isOpen else {
            log("hotkey: on an open wheel, so it is a Tab; "
                + Self.describe(pressedAt: pressedAt, handledAt: GetCurrentEventTime(), tapOnSince: keyTap.onSince))
            // 2026-12-12 (S3 re-check F3b): a tap whose port macOS has made invalid does not hear ⌘ released either,
            // so the open wheel closes without switching.
            if !keyTap.portIsValid { log("hotkey: the key tap is gone, so the open wheel closes") }
            send(keyTap.portIsValid ? .tab : .escape)
            return
        }

        // 3. A closed wheel opens: the tap goes on first, then ⌘ is read, then the list is made (S3 review M1).
        //    Keys pressed meanwhile, such as a fast second Tab, wait in the tap and arrive in order. On a quick ⌘Tab
        //    too: keys typed during the build then reach the window switched to (decision 32). The keyboard waits
        //    for the `list:` time, and on a quick ⌘Tab for the `focus:` time after it (decision 38).
        //    2026-12-12 ← the list was made and the reducer had opened the wheel before the tap went on, so a fast
        //    second Tab became a second hotkey and was dropped
        //    (`git show 6283eff:config/roundel/Sources/App/Switcher.swift`).
        let holdKeyIsDown = keyTap.turnOn()
        send(.hotkey(windows: windowsInRecentOrder(), holdKeyIsDown: holdKeyIsDown, mouse: NSEvent.mouseLocation))
        // A quick ⌘Tab (⌘ already up, or a tap that cannot run) switches at once and never opens the wheel.
        if !state.isOpen { keyTap.turnOff() }
    }

    /// The times of a hotkey on an open wheel, all on Carbon's event clock: pressed, handled (now) and the tap's on
    /// time (decision 28). The press-to-tap gap alone cannot tell a Tab the tap missed from one heard twice, since Carbon
    /// may stamp a queued press on arrival: the press was heard twice only when the tap's `tab` line is next to it
    /// (rows ii and iii; S3 re-check F1, 2026-12-12).
    private static func describe(
        pressedAt: TimeInterval, handledAt: TimeInterval, tapOnSince: TimeInterval?
    ) -> String {
        let times = String(format: "pressed at %.3f s, handled at %.3f s", pressedAt, handledAt)
        guard let tapOnSince else { return times + ", the tap has no on time" }
        let gap = Int(((pressedAt - tapOnSince) * 1000).rounded())
        return times + String(format: ", tap on since %.3f s", tapOnSince)
            + " (press minus tap on: \(gap >= 0 ? "+" : "")\(gap) ms)"
    }

    /// The windows for a wheel that opens, in recent order (decision 5), timed: it is built while the key tap holds
    /// the session's keyboard, so its time is logged on every ⌘Tab, the quick ones too (decision 32).
    private func windowsInRecentOrder(within wait: DispatchTimeInterval = AXWindowReader.openingWait) -> [WindowEntry] {
        let started = DispatchTime.now()
        let windows = focusTracker.order.ordered(catalog.windows(within: wait))
        let builtInMs = Self.milliseconds(since: started)

        let overBudget = builtInMs > Self.listBuildBudgetMs ? ", OVER the \(Int(Self.listBuildBudgetMs)) ms budget" : ""
        let windowsText = windows.map(\.logText).joined(separator: ", ")
        log("list: \(windows.count) windows in \(String(format: "%.1f", builtInMs)) ms\(overBudget): \(windowsText)")
        return windows
    }

    /// Any app quit, hid or came back, or a window W or M acted on changed: an open wheel reads its list again (D47).
    func listChanged() {
        guard state.isOpen else { return }
        send(.listRefreshed(windowsInRecentOrder(within: AXWindowReader.rereadingWait)))
    }

    func send(_ event: SwitcherEvent) {
        let wasOpen = state.isOpen
        let (newState, effects) = reduce(state, event)
        state = newState
        // 2026-12-12 (S5): a mouse move that changes no pick is not written; the mouse sends dozens a second.
        if !(event.isMouseMove && effects.isEmpty) {
            let done = effects.isEmpty ? "nothing" : effects.map(\.logText).joined(separator: ", ")
            log("\(event.logText) → \(done) · \(state.logText)")
        }
        for effect in effects { run(effect) }

        // The wheel has closed (a commit, Esc): its tap goes off. Only a closing step does that; a stray event on a
        // closed wheel leaves the tap alone, as it may just have gone on for a wheel about to open.
        if wasOpen && !state.isOpen { keyTap.turnOff() }
    }

    private func run(_ effect: SwitcherEffect) {
        switch effect {
        case .focus(let entry):
            let started = DispatchTime.now()
            windowFocus.focus(entry)
            // At once, not only when the system's focus event comes (D22, S2 review): a second quick ⌘Tab right after
            // this one must go back, not focus this window again.
            focusTracker.touched(entry)
            // The key tap is still on, so this step holds the keyboard too (S4 review L5, decision 38).
            log("focus: done in \(String(format: "%.1f", Self.milliseconds(since: started))) ms")
        case .show:
            guard let wheel = state.openWheel else { return }
            let started = DispatchTime.now()
            let picture = WheelPicture(of: wheel)
            wheelPanel.show(picture, over: wheel.windows)
            // The key tap is on, so the keyboard waits for this step too, as for the focus step (S5 review LOW-1).
            // A new wheel looks up one icon per app on its page.
            log("show: drawn in \(String(format: "%.1f", Self.milliseconds(since: started))) ms "
                + "(\(Set(picture.slices.map(\.pid)).count) icons)")
        case .redraw:
            if let wheel = state.openWheel { wheelPanel.redraw(WheelPicture(of: wheel), over: wheel.windows) }
        case .hide:
            wheelPanel.hide()
            windowActions.wheelClosed()
        case .run(let action, let entry):
            // The wheel stays open; macOS's answer comes back as `listChanged` (← S5: a log line only).
            windowActions.run(action, on: entry)
        }
    }

    /// Milliseconds since `start`, on the clock that never jumps.
    private static func milliseconds(since start: DispatchTime) -> Double {
        Double(DispatchTime.now().uptimeNanoseconds - start.uptimeNanoseconds) / 1_000_000
    }
}

private extension SwitcherState {
    var isOpen: Bool {
        openWheel != nil
    }

    /// The wheel on screen; nil when closed. A `show` or `redraw` effect comes with an open state (reduce).
    var openWheel: OpenWheel? {
        if case .open(let wheel) = self { return wheel }
        return nil
    }
}

private extension SwitcherEvent {
    var isMouseMove: Bool {
        if case .mouseAt = self { return true }
        return false
    }
}
