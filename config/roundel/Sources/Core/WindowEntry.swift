import CoreGraphics

/// One slice of the wheel: a window, or a running app that has no window.
///
/// It carries what the later slices of the plan need and nothing else (2026-12-12):
/// - `windowID` + `pid`: focusing and the window actions (S4, S7), the still picture (S6);
/// - `appName`, `bundleID`, `title`: the centre's text and the app icon (S5);
/// - the three flags: how to bring the window back (unminimize, unhide, go to the other desktop; S4)
///   and when the picture falls back to the icon (S6).
struct WindowEntry: Equatable {
    /// The system's id of the window; nil for an app without windows (decision 5: those sit at the end).
    let windowID: CGWindowID?
    let pid: pid_t
    let appName: String
    /// Nil for a process that has no bundle.
    let bundleID: String?
    /// Empty for an app without windows.
    let title: String
    let isMinimized: Bool
    let isAppHidden: Bool
    /// The window is on a desktop other than the one on screen (decision 5: it is listed all the same).
    let isOnAnotherDesktop: Bool

    var isAppWithoutWindows: Bool { windowID == nil }

    /// Whether `other` is this same slice at another moment: the same window id, or for apps without
    /// windows the same pid. The title and the flags may differ (2026-12-12, review M1: the open wheel
    /// follows its chosen window through a refreshed list).
    func isSameSlice(as other: WindowEntry) -> Bool {
        if let windowID, let otherWindowID = other.windowID {
            return windowID == otherWindowID
        }
        return isAppWithoutWindows && other.isAppWithoutWindows && pid == other.pid
    }
}
