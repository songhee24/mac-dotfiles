import CoreGraphics

// Which windows the wheel lists, from two sources merged by window id (decision 5: AltTab's defaults; S4).
//
// The file reads in the order a list is made:
//   1. what the catalog read: the window server's windows, the running apps, AX's windows
//   2. the rules: which apps, which AX windows, which window-server windows, and which of these are on the desktop in
//      use
//   3. the merge
//   4. the apps without windows, after every window (S7, 2026-12-12)
// (2026-12-12, S4 re-check LOW-3 ← point 1 named the running apps first; the catalog reads the window server first
// since S4 review L1, so its type now comes first too.)
//
// Why two sources: AX describes a window well (role, title, minimized) but lists only the windows on the desktop on
// screen and the minimized ones. The window server lists every window on every desktop, front to back, but cannot
// tell a document window from a tooltip, and names windows only under Screen Recording. So AX gives the windows here,
// and the window server adds the ones on other desktops.

// MARK: - 1. What the catalog read

/// A window as the window server lists it (`CGWindowListCopyWindowInfo` with `.optionAll`).
struct ServerWindowInfo: Equatable {
    let windowID: CGWindowID
    let pid: pid_t
    /// 0 is the layer of ordinary windows; floating panels, the menu bar and the Dock sit higher.
    let layer: Int
    let isOnScreen: Bool
    let alpha: Double
    let size: CGSize
    /// Nil without Screen Recording: macOS hides other apps' window names then.
    let name: String?
}

/// A running app, as NSWorkspace lists it.
struct RunningApp: Equatable {
    let pid: pid_t
    let name: String
    /// Its bundle id; nil for a program without a bundle. One rule reads it: Finder (decision 50).
    let bundleID: String?
    /// Its activation policy is `.regular`: it has a Dock icon. Menu-bar apps, Roundel too, are `.accessory`.
    let isRegular: Bool
    let isHidden: Bool
    /// It has quit. NSWorkspace may still list it then, as on its terminate notification, when Q's list is read.
    let isTerminated: Bool

    /// 2026-12-12 (S7 review): `bundleID` came with the Finder rule and `isTerminated` with LOW-2. They default to nil
    /// and false, as only their own rules' tests need them.
    init(
        pid: pid_t, name: String, bundleID: String? = nil, isRegular: Bool, isHidden: Bool, isTerminated: Bool = false
    ) {
        self.pid = pid
        self.name = name
        self.bundleID = bundleID
        self.isRegular = isRegular
        self.isHidden = isHidden
        self.isTerminated = isTerminated
    }
}

/// A window as AX describes it: one on the desktop on screen, or a minimized one.
struct AXWindowInfo: Equatable {
    let windowID: CGWindowID
    let pid: pid_t
    let role: String?
    let subrole: String?
    let title: String
    let isMinimized: Bool
}

enum WindowRules {
    // MARK: - 2. The rules

    /// Whether the wheel lists any window of this app: only a regular app's, while it runs. The catalog asks AX only
    /// where this says yes, so the many menu-bar apps cost nothing on a ⌘Tab.
    ///
    /// 2026-12-12 (S4): the brief's `shows(role:subrole:isRegularApp:)` became this and `shows(role:subrole:)`: the
    /// app is checked once, before any AX call, not with each window.
    /// 2026-12-12 (S7 review LOW-2): never an app that has quit, so a list read on its terminate notification shows
    /// none of its windows and no app without windows for it. (← `app.isRegular` alone: the catalog left them out.)
    static func listsWindows(of app: RunningApp) -> Bool {
        app.isRegular && !app.isTerminated
    }

    /// Whether a window AX describes shows: a standard window or a dialog. Not a tooltip, a popover, a sheet (it is
    /// part of its window), a palette, or a window of unknown kind.
    ///
    /// The names are AX's (HIServices, AXRoleConstants.h); Core keeps its own copies so it needs no AX, and
    /// Tests/WindowRulesTests.swift checks them against the header.
    static func shows(role: String?, subrole: String?) -> Bool {
        guard role == windowRole, let subrole else { return false }
        return shownSubroles.contains(subrole)
    }

    /// Whether a window only the window server lists can be a real one: an ordinary window (layer 0), visible and not
    /// tiny. Where it is, and the three private lookups, come after this, in `merge`.
    /// (← `couldBeOnAnotherDesktop`, which asked for a window off screen too: decision 63.)
    private static func couldBeAWindow(_ window: ServerWindowInfo) -> Bool {
        window.layer == ordinaryWindowLayer && window.alpha > 0
            && window.size.width >= smallestWindowSide && window.size.height >= smallestWindowSide
    }

    /// Whether a window on `desktops` is on the desktop in use, one on each screen. `before` and `after` are the
    /// desktops in use read before and after the apps answered: a slide to another desktop may end in between, so only
    /// one that was in use both times counts (decision 68).
    ///
    /// Unknown counts as yes, as everything on screen did before decision 68: nil, when a call is missing or fails, and
    /// no desktop in use at all, when its answer cannot be read.
    static func isOnTheDesktopInUse(_ desktops: Set<Int>?, before: Set<Int>?, after: Set<Int>?) -> Bool {
        guard let desktops, let before, let after, !before.isEmpty, !after.isEmpty else { return true }
        return !desktops.isDisjoint(with: before.intersection(after))
    }

    // MARK: - 3. The merge

    /// The wheel's windows, each once, in the window server's front-to-back order; windows AX lists that the server
    /// does not come last. The catalog reads the server first, so those were opened after its list was made: real
    /// windows (S4 review L1). RecentOrder keeps this order for windows never seen focused, so right after launch the
    /// list is roughly recent first already.
    ///
    /// - A window AX lists takes AX's entry: its title, minimized or not, on this desktop.
    /// - A window only the server lists, off screen, is on another desktop when (1) it could be one, (2) the server
    ///   shows it (`isOrderedIn`), or its app is hidden, since ⌘H orders an app's windows out (UNCONFIRMED: decision
    ///   33's known limit, settled by the S4 live gate's ⌘H line), and (3) it is on some desktop (`isOnADesktop`). Its
    ///   title is its name, or its app's name without Screen Recording.
    /// - So is one on screen that is not on the desktop in use (`isOnTheDesktopInUse`): for 0.3 s of each switch macOS
    ///   slides from one desktop to the other, with the windows of both on screen (decision 68).
    /// - Any other window only the server lists is an overlay, since AX would list a real one. But an app in `lateApps`
    ///   has not answered AX yet, so there it counts as a window (decision 63).
    /// - The app passes the three private lookups; each is asked only when the checks before it have passed.
    ///
    /// 2026-12-12 (S4 review H1) ← step (2) was not there: an ordered-out window that keeps its desktop (measured:
    /// Chrome's 1350 × 258 overlay on Desktop 2, a hidden Keychain panel) was listed as on another desktop, a ghost.
    static func merge(
        apps: [RunningApp], axWindows: [AXWindowInfo], lateApps: Set<pid_t>, serverWindows: [ServerWindowInfo],
        isOnTheDesktopInUse: (CGWindowID) -> Bool, isOrderedIn: (CGWindowID) -> Bool,
        isOnADesktop: (CGWindowID) -> Bool
    ) -> [WindowEntry] {
        let listedApps = Dictionary(
            apps.filter(listsWindows(of:)).map { ($0.pid, $0) }, uniquingKeysWith: { first, _ in first }
        )

        // AX's windows that show; every window AX listed is known to it, shown or not.
        let axEntries = axWindows.compactMap { window -> (windowID: CGWindowID, entry: WindowEntry)? in
            guard let app = listedApps[window.pid], shows(role: window.role, subrole: window.subrole)
            else { return nil }
            return (window.windowID, entry(window, of: app))
        }
        let axEntryByID = Dictionary(
            axEntries.map { ($0.windowID, $0.entry) }, uniquingKeysWith: { first, _ in first }
        )
        let windowIDsAXKnows = Set(axWindows.map(\.windowID))

        // The server's list, front to back: AX's entry where AX knows the window, else maybe a window on another
        // desktop, or one its late app has not told of yet.
        let inServerOrder = serverWindows.compactMap { window -> WindowEntry? in
            if let axEntry = axEntryByID[window.windowID] { return axEntry }
            guard !windowIDsAXKnows.contains(window.windowID), let app = listedApps[window.pid],
                  couldBeAWindow(window)
            else { return nil }
            if window.isOnScreen, isOnTheDesktopInUse(window.windowID) {
                return lateApps.contains(app.pid) ? entry(window, of: app, onAnotherDesktop: false) : nil
            }
            guard app.isHidden || isOrderedIn(window.windowID), isOnADesktop(window.windowID) else { return nil }
            return entry(window, of: app, onAnotherDesktop: true)
        }
        let windowIDsTheServerLists = Set(serverWindows.map(\.windowID))
        let onlyInAX = axEntries.filter { !windowIDsTheServerLists.contains($0.windowID) }.map { $0.entry }

        return eachWindowOnce(inServerOrder + onlyInAX)
    }

    private static func entry(_ window: AXWindowInfo, of app: RunningApp) -> WindowEntry {
        WindowEntry(
            windowID: window.windowID, pid: app.pid, appName: app.name, title: window.title,
            isMinimized: window.isMinimized, isAppHidden: app.isHidden, isOnAnotherDesktop: false
        )
    }

    private static func entry(
        _ window: ServerWindowInfo, of app: RunningApp, onAnotherDesktop: Bool
    ) -> WindowEntry {
        let name = window.name.flatMap { $0.isEmpty ? nil : $0 }
        return WindowEntry(
            windowID: window.windowID, pid: app.pid, appName: app.name, title: name ?? app.name,
            isMinimized: false, isAppHidden: app.isHidden, isOnAnotherDesktop: onAnotherDesktop
        )
    }

    /// The first entry of each window id; a source may list a window twice. An entry without a window id (S7's apps
    /// without windows) always stays: one nil must not stand for another app's.
    private static func eachWindowOnce(_ entries: [WindowEntry]) -> [WindowEntry] {
        var seen = Set<CGWindowID>()
        return entries.filter { entry in entry.windowID.map { seen.insert($0).inserted } ?? true }
    }

    // MARK: - 4. The apps without windows

    /// Every app whose windows the wheel lists (a regular app) that has no window in `windows`, as an entry without a
    /// window (decision 5, AltTab's default; S7, 2026-12-12). The catalog puts them after every window. They come in
    /// the order of `apps` (NSWorkspace's), each once, and keep the app's hidden state, which H changes.
    ///
    /// Choosing one switches to the app (WindowFocus); W, M and F do nothing there (SwitcherState).
    ///
    /// 2026-12-12 (S7 review MEDIUM-1): never Finder. It always runs, for the desktop, and his AltTab's default
    /// blacklist hides it when it has no open window (decision 50). Its windows still show.
    static func appsWithoutWindows(_ apps: [RunningApp], listed windows: [WindowEntry]) -> [WindowEntry] {
        // The apps that already have a slice; each app taken below joins them, so an app listed twice comes once.
        var pidsWithASlice = Set(windows.map(\.pid))
        return apps.filter { listsWindows(of: $0) && $0.bundleID != finderBundleID }.compactMap { app in
            guard pidsWithASlice.insert(app.pid).inserted else { return nil }
            return WindowEntry(
                windowID: nil, pid: app.pid, appName: app.name, title: "",
                isMinimized: false, isAppHidden: app.isHidden, isOnAnotherDesktop: false
            )
        }
    }

    private static let finderBundleID = "com.apple.finder"
    private static let windowRole = "AXWindow"
    private static let shownSubroles: Set<String> = ["AXStandardWindow", "AXDialog"]
    private static let ordinaryWindowLayer = 0
    /// Smaller than any real window, larger than the 1-point helper windows some apps keep (2026-12-12).
    private static let smallestWindowSide: CGFloat = 50
}
