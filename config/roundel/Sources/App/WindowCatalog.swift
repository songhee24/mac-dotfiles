import AppKit
import ApplicationServices

/// The windows for a wheel that opens, read fresh on every ⌘Tab (decision 5): every window of every regular app, on
/// every desktop and screen, minimized ones and hidden apps' too. This file only reads the two sources; Core's
/// WindowRules decides which windows show and merges the two lists by window id.
/// S7 (2026-12-12): then, last, every regular app that has no window, and read again for an open wheel once macOS has
/// answered an action key (Switcher.listChanged).
///
/// It runs while the key tap holds the keyboard (decisions 28 and 32), so AX's part waits only briefly for a slow app
/// (AXWindowReader, decision 63), and the Switcher logs how long each list took.
@MainActor
final class WindowCatalog {
    private let axReader = AXWindowReader()

    /// The wheel's windows in the window server's front-to-back order; RecentOrder puts them in recent order. An app that
    /// does not answer within `wait` is listed by what it said before.
    func windows(within wait: DispatchTimeInterval = AXWindowReader.openingWait) -> [WindowEntry] {
        // 1. Every window the window server has, on every desktop. Read first (S4 review L1, decision 38): a window
        //    AX then lists that the server did not was opened in between, a real window, so the merge keeps it.
        let serverWindows = readServerWindows()
        let desktopsInUseBefore = PrivateAPI.desktopsInUse()
        // 2. The running apps. AX is asked only for those whose windows the wheel lists: the regular apps that have
        //    not quit (Core's `listsWindows(of:)`).
        //    (← 2026-12-12, S7 review LOW-2: this line left out the apps that had quit itself, with
        //    `.filter { !$0.isTerminated }`; Core decides that now.)
        let apps = NSWorkspace.shared.runningApplications.map { RunningApp($0) }
        // 3. Their windows from AX: the ones on the desktop on screen, and the minimized ones.
        let (axWindows, lateApps) = axReader.windows(
            of: apps.filter(WindowRules.listsWindows(of:)), serverWindows: serverWindows, within: wait
        )
        // 4. Merged by id. The private lookups tell a window on another desktop from one on the desktop in use, and
        //    from one the window server does not show (an app's overlay, a window closed to the menu bar).
        //    A slide to another desktop may end while the apps answer, so a desktop counts as in use only when it was
        //    so before and after (decision 68).
        let desktopsInUseAfter = PrivateAPI.desktopsInUse()
        let windows = WindowRules.merge(
            apps: apps, axWindows: axWindows, lateApps: lateApps, serverWindows: serverWindows,
            isOnTheDesktopInUse: { windowID in
                // Unknown counts as yes: what is on screen then counts as on this desktop.
                guard let desktopsInUseBefore, let desktopsInUseAfter, let desktops = PrivateAPI.desktops(of: windowID)
                else { return true }
                return !desktops.isDisjoint(with: desktopsInUseBefore.intersection(desktopsInUseAfter))
            },
            isOrderedIn: { PrivateAPI.isOrderedIn($0) }, isOnADesktop: { PrivateAPI.isOnADesktop($0) }
        )
        // 5. Last, every regular app with no window here (S7, decision 5).
        return windows + WindowRules.appsWithoutWindows(apps, listed: windows)
    }

    /// The window's AX element, on any desktop (decision 62): WindowFocus raises and unminimizes through it, and
    /// WindowActions closes, minimizes and makes full screen. Nil when there is none.
    func axElement(of windowID: CGWindowID, in pid: pid_t) -> AXUIElement? {
        axReader.element(of: windowID, in: pid)
    }

    // MARK: - The window server, every desktop at once

    private func readServerWindows() -> [ServerWindowInfo] {
        let descriptions = CGWindowListCopyWindowInfo([.optionAll, .excludeDesktopElements], kCGNullWindowID)
        return (descriptions as? [[String: Any]] ?? []).compactMap { ServerWindowInfo(serverDescription: $0) }
    }
}

extension RunningApp {
    init(_ app: NSRunningApplication) {
        self.init(
            pid: app.processIdentifier, name: app.localizedName ?? "pid \(app.processIdentifier)",
            bundleID: app.bundleIdentifier, isRegular: app.activationPolicy == .regular, isHidden: app.isHidden,
            isTerminated: app.isTerminated
        )
    }
}

private extension ServerWindowInfo {
    /// One entry of the window server's list; nil when it lacks an id, an owner or a layer.
    init?(serverDescription description: [String: Any]) {
        guard let windowID = description[kCGWindowNumber as String] as? CGWindowID,
              let pid = description[kCGWindowOwnerPID as String] as? pid_t,
              let layer = description[kCGWindowLayer as String] as? Int
        else { return nil }
        let bounds = (description[kCGWindowBounds as String] as? NSDictionary)
            .flatMap { CGRect(dictionaryRepresentation: $0) } ?? .zero
        self.init(
            windowID: windowID, pid: pid, layer: layer,
            isOnScreen: description[kCGWindowIsOnscreen as String] as? Bool ?? false,
            alpha: description[kCGWindowAlpha as String] as? Double ?? 1, size: bounds.size,
            name: description[kCGWindowName as String] as? String
        )
    }
}
