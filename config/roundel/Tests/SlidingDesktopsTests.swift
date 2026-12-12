import CoreGraphics
import Testing

// A wheel that opens while macOS slides from one desktop to another (decision 68). Measured live, 2026-12-12: from
// about 0.13 to 0.4 s after a switch the window server has the windows of both desktops on screen, while each app still
// tells AX of the old desktop's only. The wheel then lacked every window of the coming desktop, the one just switched to
// among them.

// Chrome is on the coming desktop, Terminal on the one still in use; their pids are made up.
private let chrome = RunningApp(pid: 500, name: "Google Chrome", isRegular: true, isHidden: false)
private let terminal = RunningApp(pid: 900, name: "Terminal", isRegular: true, isHidden: false)
private let chromesWindow: CGWindowID = 11
private let terminalsWindow: CGWindowID = 21

private func onScreen(_ id: CGWindowID, of app: RunningApp) -> ServerWindowInfo {
    ServerWindowInfo(
        windowID: id, pid: app.pid, layer: 0, isOnScreen: true, alpha: 1, size: CGSize(width: 800, height: 600), name: nil
    )
}

/// The list read during the slide: both windows on screen, and AX names Terminal's only.
private func listDuringTheSlide(late: Set<pid_t> = [], orderedOut: Set<CGWindowID> = []) -> [WindowEntry] {
    WindowRules.merge(
        apps: [chrome, terminal],
        axWindows: [AXWindowInfo(
            windowID: terminalsWindow, pid: terminal.pid, role: "AXWindow", subrole: "AXStandardWindow", title: "build",
            isMinimized: false
        )],
        lateApps: late,
        serverWindows: [onScreen(chromesWindow, of: chrome), onScreen(terminalsWindow, of: terminal)],
        isOnTheDesktopInUse: { $0 == terminalsWindow }, isOrderedIn: { !orderedOut.contains($0) },
        isOnADesktop: { _ in true }
    )
}

@Suite struct AListReadWhileMacOSSlidesToAnotherDesktop {
    @Test func hasTheWindowsOfBothDesktops() {
        #expect(listDuringTheSlide() == [
            window(chromesWindow, app: "Google Chrome", pid: 500, title: "Google Chrome", onAnotherDesktop: true),
            window(terminalsWindow, app: "Terminal", pid: 900, title: "build"),
        ])
    }

    @Test func saysTheSameOfAWindowWhoseAppIsLate() {
        #expect(listDuringTheSlide(late: [chrome.pid]) == listDuringTheSlide())
    }

    @Test func stillLeavesOutAWindowTheServerDoesNotShow() {
        #expect(listDuringTheSlide(orderedOut: [chromesWindow]).map(\.windowID) == [terminalsWindow])
    }
}
