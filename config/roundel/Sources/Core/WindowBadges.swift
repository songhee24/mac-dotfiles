import CoreGraphics

/// The small "n/m" mark that tells the windows of one app apart: two Chrome windows get "1/2" and "2/2".
/// The look spec is prototype/roundel-prototype.html, variant A2 (`w.nth` and `w.of` in `wheelA2()`).
enum WindowBadges {
    /// One badge per entry, in the entries' order; nil when the app has one window, or none.
    ///
    /// 2026-12-12: n follows the window id, not the place in the list. The system hands out rising ids, so
    /// an older window has the lower number, and a window keeps its number when the recent order changes
    /// (in the prototype `nth` is likewise fixed per window). Windows of one app = the same pid.
    static func badges(for entries: [WindowEntry]) -> [String?] {
        var windowIDsByApp: [pid_t: [CGWindowID]] = [:]
        for entry in entries {
            guard let windowID = entry.windowID else { continue }
            windowIDsByApp[entry.pid, default: []].append(windowID)
        }
        let sortedWindowIDsByApp = windowIDsByApp.mapValues { $0.sorted() }

        return entries.map { entry in
            guard let windowID = entry.windowID,
                  let appWindowIDs = sortedWindowIDsByApp[entry.pid], appWindowIDs.count > 1,
                  let place = appWindowIDs.firstIndex(of: windowID)
            else { return nil }

            return "\(place + 1)/\(appWindowIDs.count)"
        }
    }
}
