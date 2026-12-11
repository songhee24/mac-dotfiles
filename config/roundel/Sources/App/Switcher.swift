import AppKit

/// The app's half of a switch: it holds the switcher's state, gives each event to Core's `reduce`, and keeps the
/// key tap on exactly while the wheel is open (decision 3).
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

    /// ⌥Tab on a closed wheel; the hotkey is dropped on an open one, so the list is made only for a new wheel.
    func hotkeyPressed(optionIsDown: Bool) {
        send(.hotkey(windows: windowsInRecentOrder(), optionIsDown: optionIsDown, mouse: NSEvent.mouseLocation))
    }

    func send(_ event: SwitcherEvent) {
        let wasOpen = state.isOpen
        let (newState, effects) = reduce(state, event)
        state = newState
        let done = effects.isEmpty ? "nothing" : effects.map(\.logText).joined(separator: ", ")
        log("\(event.logText) → \(done) · \(state.logText)")

        // The key tap follows the wheel: on once it opens, off once it closes.
        switch (wasOpen, state.isOpen) {
        case (false, true):
            if !keyTap.turnOn() {
                log("⌥ was up before the key tap was on: taken as released")
                send(.optionReleased)
            }
        case (true, false):
            keyTap.turnOff()
        default:
            break
        }
    }
}

private extension SwitcherState {
    var isOpen: Bool {
        if case .open = self { return true }
        return false
    }
}
