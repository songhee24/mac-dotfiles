import CoreGraphics

// Windows for the tests. Only what a test is about is passed; the rest is a plain, visible window.

/// One window. `id` is its window id; windows of one app share the `pid`.
func window(
    _ id: CGWindowID,
    app: String = "App",
    pid: pid_t = 100,
    title: String = "",
    minimized: Bool = false,
    appHidden: Bool = false,
    onAnotherDesktop: Bool = false
) -> WindowEntry {
    WindowEntry(
        windowID: id, pid: pid, appName: app, title: title,
        isMinimized: minimized, isAppHidden: appHidden, isOnAnotherDesktop: onAnotherDesktop
    )
}

/// A running app that has no window (decision 5: such apps sit at the end of the list).
func appWithoutWindows(_ app: String, pid: pid_t) -> WindowEntry {
    WindowEntry(
        windowID: nil, pid: pid, appName: app, title: "",
        isMinimized: false, isAppHidden: false, isOnAnotherDesktop: false
    )
}

/// `count` windows with the ids 1…count, each of its own app, in list order.
func windows(_ count: Int) -> [WindowEntry] {
    (0..<count).map { window(CGWindowID($0 + 1), app: "App \($0 + 1)", pid: pid_t(100 + $0)) }
}

/// The window ids of a list, to compare an order in one line (nil = an app without windows).
func ids(_ entries: [WindowEntry]) -> [CGWindowID?] {
    entries.map(\.windowID)
}
