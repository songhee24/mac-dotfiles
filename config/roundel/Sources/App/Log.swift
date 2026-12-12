import Foundation

// Roundel's log: one line per thing that happened, on stderr. The LaunchAgent (S8) sends stderr to
// ~/Library/Logs/roundel.log.
//
// 2026-12-12 (S3): never a window title. Titles carry document names, mail subjects and web pages; a window is
// written as its id and its app's name. And never a key outside the wheel: the key tap reports only the wheel's
// own keys, and only while the wheel is open. So the switcher's values are written by the `logText`s below,
// never by Swift's default description, which would print every field of a WindowEntry, the title too.

/// 2026-12-12 (S3 review M1): with milliseconds, so the live check can see how fast keys came in a row
/// (← `Date.now.formatted(.iso8601)`, whole seconds).
private let lineTime = Date.ISO8601FormatStyle(includingFractionalSeconds: true)

func log(_ message: String) {
    let line = "\(Date.now.formatted(lineTime)) \(message)\n"
    FileHandle.standardError.write(Data(line.utf8))
}

extension WindowEntry {
    /// The window's id, its app's name, and how it must be brought back (S4); never its title.
    /// 2026-12-12 (S7 review LOW-5): an app without windows says `app hidden` too, so H on it shows in the log
    /// (← `(no windows)` only).
    var logText: String {
        guard let windowID else { return "\(appName) (no windows\(isAppHidden ? ", app hidden" : ""))" }
        let flags = [
            isMinimized ? "minimized" : nil, isAppHidden ? "app hidden" : nil,
            isOnAnotherDesktop ? "on another desktop" : nil,
        ].compactMap { $0 }
        return "window \(windowID) of \(appName)" + (flags.isEmpty ? "" : " (\(flags.joined(separator: ", ")))")
    }
}

extension SwitcherEvent {
    var logText: String {
        switch self {
        case .hotkey(let windows, let holdKeyIsDown, _):
            return "hotkey (\(HoldKey.symbol) \(holdKeyIsDown ? "held" : "already up"), \(windows.count) windows)"
        case .tab: return "tab"
        case .shiftTab: return "shift-tab"
        case .arrow(let arrow): return "arrow \(arrow)"
        case .digit(let digit): return "digit \(digit)"
        case .mouseAt(let point, _): return "mouse at (\(Int(point.x)), \(Int(point.y)))"
        case .click: return "click"
        case .space: return "space"
        case .holdKeyReleased: return "\(HoldKey.symbol) released"
        case .escape: return "escape"
        case .actionKey(let action): return "action key \(action)"
        case .listRefreshed(let windows): return "list refreshed (\(windows.count) windows)"
        }
    }
}

extension SwitcherEffect {
    var logText: String {
        switch self {
        case .show: return "show"
        case .redraw: return "redraw"
        case .hide: return "hide"
        case .focus(let entry): return "focus \(entry.logText)"
        case .run(let action, let entry): return "\(action) \(entry.logText)"
        }
    }
}

extension SwitcherState {
    var logText: String {
        guard case .open(let wheel) = self else { return "closed" }
        guard let chosenIndex = wheel.chosenIndex else { return "open, empty" }
        return "open, chosen \(chosenIndex + 1) of \(wheel.windows.count) (page \(wheel.page + 1))"
    }
}
