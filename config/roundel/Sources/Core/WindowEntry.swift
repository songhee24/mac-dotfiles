import CoreGraphics

/// One slice of the wheel: a window, or a running app that has no window.
///
/// It carries what the later slices of the plan need and nothing else (2026-12-12):
/// - `windowID` + `pid`: focusing and the window actions (S4, S7), the still picture (S6), the app icon (S5,
///   `NSRunningApplication(processIdentifier:).icon`);
/// - `appName`, `title`: the centre's text (S5);
/// - the three flags: how to bring the window back (unminimize, unhide, go to the other desktop; S4)
///   and when the picture falls back to the icon (S6).
///
/// 2026-12-12 (S4, S2 review L2) ← a `bundleID: String?` field sat after `appName` "for the app icon". No slice
/// reads it: the icon comes from the pid. Restore: `git show bdd1911:config/roundel/Sources/Core/WindowEntry.swift`.
struct WindowEntry: Equatable {
    /// The system's id of the window; nil for an app without windows (decision 5: those sit at the end).
    let windowID: CGWindowID?
    let pid: pid_t
    let appName: String
    /// Empty for an app without windows. The app's name for a window on another desktop read without Screen Recording
    /// (S4: macOS gives no window names without it), and for one its late app never told of (decision 63).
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
