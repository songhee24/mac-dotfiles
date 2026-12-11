import AppKit
import Carbon.HIToolbox

/// The app's half of a switch: it holds the switcher's state, decides what ⌥Tab does, gives each event to Core's
/// `reduce`, and keeps the key tap on from the hotkey until the wheel closes; a quick ⌥Tab turns it on and off inside
/// the hotkey (decision 3; S3 re-check F2, 2026-12-12).
///
/// S3 (2026-12-12): every effect is only a log line. S4 runs `focus`, S5 `show` / `redraw` / `hide`, S7 `run`.
@MainActor
final class Switcher {
    private var state: SwitcherState = .closed
    private let keyTap: KeyTap
    /// The windows for a wheel that opens, in recent order (decision 5).
    private let windowsInRecentOrder: () -> [WindowEntry]

    init(keyTap: KeyTap, windowsInRecentOrder: @escaping () -> [WindowEntry]) {
        self.keyTap = keyTap
        self.windowsInRecentOrder = windowsInRecentOrder
    }

    /// ⌥Tab, from the Carbon hotkey. `pressedAt`: the press's time on Carbon's event clock (seconds since startup).
    func hotkeyPressed(at pressedAt: TimeInterval) {
        // 1. Accessibility, checked first at every press (S3 review L5): the wheel needs the key tap to hear ⌥
        //    released, and the tap needs Accessibility. When macOS has taken it away, an open wheel closes, as its
        //    tap hears nothing any more.
        guard Permission.accessibility.isGranted else {
            log(state.isOpen ? "hotkey: Accessibility is gone, the open wheel closes"
                : "hotkey: ignored, Accessibility is missing")
            if state.isOpen { send(.escape) }
            return
        }

        // 2. An open wheel: its key tap is the one source of keys, so the hotkey is dropped, before any window list
        //    is made. Decision 28's table says when this becomes a `.tab`; the times let the live check decide.
        guard !state.isOpen else {
            log("hotkey: dropped on an open wheel; "
                + Self.describe(pressedAt: pressedAt, handledAt: GetCurrentEventTime(), tapOnSince: keyTap.onSince))
            // 2026-12-12 (S3 re-check F3b): a tap whose port macOS has made invalid hears nothing, so the open wheel
            // would stay open and drop every ⌥Tab from now on. It closes without switching instead.
            if !keyTap.portIsValid {
                log("hotkey: the key tap is gone, so the open wheel closes")
                send(.escape)
            }
            return
        }

        // 3. A closed wheel opens: the tap goes on first, then ⌥ is read, then the list is made (S3 review M1).
        //    Keys pressed meanwhile, such as a fast second Tab, wait in the tap and arrive in order.
        //    2026-12-12 ← the list was made and the reducer had opened the wheel before the tap went on, so a fast
        //    second Tab became a second hotkey and was dropped
        //    (`git show 6283eff:config/roundel/Sources/App/Switcher.swift`).
        let optionIsDown = keyTap.turnOn()
        send(.hotkey(windows: windowsInRecentOrder(), optionIsDown: optionIsDown, mouse: NSEvent.mouseLocation))
        // A quick ⌥Tab (⌥ already up, or a tap that cannot run) switches at once and never opens the wheel.
        if !state.isOpen { keyTap.turnOff() }
    }

    func send(_ event: SwitcherEvent) {
        let wasOpen = state.isOpen
        let (newState, effects) = reduce(state, event)
        state = newState
        let done = effects.isEmpty ? "nothing" : effects.map(\.logText).joined(separator: ", ")
        log("\(event.logText) → \(done) · \(state.logText)")

        // The wheel has closed (a commit, Esc): its tap goes off. Only a closing step does that; a stray event on a
        // closed wheel leaves the tap alone, as it may just have gone on for a wheel about to open.
        if wasOpen && !state.isOpen { keyTap.turnOff() }
    }

    /// The times of a dropped hotkey, all on Carbon's event clock: pressed, handled (now) and the tap's on time
    /// (decision 28). The press-to-tap gap alone cannot tell a Tab the tap missed from one heard twice, since Carbon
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
}

private extension SwitcherState {
    var isOpen: Bool {
        if case .open = self { return true }
        return false
    }
}
