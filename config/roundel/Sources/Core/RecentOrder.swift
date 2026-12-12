import CoreGraphics

/// Which windows were used most recently, kept by focus events only (decision 6: no timers, no clock).
///
/// The app feeds it: `touched` when a window gets the focus, `removed` when a window is destroyed.
/// Each call returns a new order; the old one stays as it was.
struct RecentOrder: Equatable {
    /// Window ids, the most recently focused first; each id once.
    private let recentWindowIDs: [CGWindowID]

    init() {
        recentWindowIDs = []
    }

    private init(recentWindowIDs: [CGWindowID]) {
        self.recentWindowIDs = recentWindowIDs
    }

    /// The window got the focus: it is the most recent one now.
    func touched(_ windowID: CGWindowID) -> RecentOrder {
        RecentOrder(recentWindowIDs: [windowID] + recentWindowIDs.filter { $0 != windowID })
    }

    /// The window is gone. Its id may be given to a new window later, which then counts as never seen.
    func removed(_ windowID: CGWindowID) -> RecentOrder {
        RecentOrder(recentWindowIDs: recentWindowIDs.filter { $0 != windowID })
    }

    /// The wheel's list (decision 5): windows that had the focus, the most recent first; then windows never
    /// seen with the focus, in their input order; then apps without windows, in their input order.
    func ordered(_ entries: [WindowEntry]) -> [WindowEntry] {
        let entryByWindowID = Dictionary(
            entries.compactMap { entry in entry.windowID.map { ($0, entry) } },
            uniquingKeysWith: { first, _ in first }
        )
        let seenWindowIDs = Set(recentWindowIDs)

        let seen = recentWindowIDs.compactMap { entryByWindowID[$0] }
        let neverSeen = entries.filter { entry in
            entry.windowID.map { !seenWindowIDs.contains($0) } ?? false
        }
        let appsWithoutWindows = entries.filter(\.isAppWithoutWindows)

        return seen + neverSeen + appsWithoutWindows
    }
}
