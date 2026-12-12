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
private func listDuringTheSlide(
    late: Set<pid_t> = [], orderedOut: Set<CGWindowID> = [], onNoDesktop: Set<CGWindowID> = []
) -> [WindowEntry] {
    WindowRules.merge(
        apps: [chrome, terminal],
        axWindows: [AXWindowInfo(
            windowID: terminalsWindow, pid: terminal.pid, role: "AXWindow", subrole: "AXStandardWindow", title: "build",
            isMinimized: false
        )],
        lateApps: late,
        serverWindows: [onScreen(chromesWindow, of: chrome), onScreen(terminalsWindow, of: terminal)],
        isOnTheDesktopInUse: { $0 == terminalsWindow }, isOrderedIn: { !orderedOut.contains($0) },
        isOnADesktop: { !onNoDesktop.contains($0) }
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

    @Test func stillLeavesOutAWindowOnNoDesktop() {
        #expect(listDuringTheSlide(onNoDesktop: [chromesWindow]).map(\.windowID) == [terminalsWindow])
    }
}

/// `before` and `after` are the desktops in use as the app reads them before and after the apps answer.
@Suite struct WhetherAWindowIsOnTheDesktopInUse {
    private func isInUse(_ desktops: Set<Int>?, before: Set<Int>?, after: Set<Int>?) -> Bool {
        WindowRules.isOnTheDesktopInUse(desktops, before: before, after: after)
    }

    @Test func itIsOnTheOneThatStaysInUse() {
        #expect(isInUse([1], before: [1], after: [1]))
        #expect(!isInUse([2], before: [1], after: [1]))
    }

    @Test func noWindowIsWhenTheSlideEndsWhileTheAppsAnswer() {
        // So no window of either desktop is taken for an overlay.
        #expect(!isInUse([1], before: [1], after: [2]))
        #expect(!isInUse([2], before: [1], after: [2]))
    }

    @Test func eachScreenHasItsOwn() {
        // The second screen stays on desktop 7 while the first one slides from 1 to 2.
        #expect(isInUse([7], before: [1, 7], after: [2, 7]))
    }

    @Test func itIsWhenMacOSDoesNotSay() {
        // What is on screen then counts as on this desktop, as before decision 68, so no overlay becomes a slice.
        #expect(isInUse(nil, before: [1], after: [1]))
        for unknown in [nil, []] as [Set<Int>?] {
            #expect(isInUse([1], before: unknown, after: [1]), "before: \(String(describing: unknown))")
            #expect(isInUse([1], before: [1], after: unknown), "after: \(String(describing: unknown))")
        }
    }
}
