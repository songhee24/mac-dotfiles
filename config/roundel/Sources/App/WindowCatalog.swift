import AppKit
import ApplicationServices

/// The windows for a wheel that opens, read fresh on every ⌘Tab (decision 5): every window of every regular app, on
/// every desktop and screen, minimized ones and hidden apps' too. This file only reads the two sources; Core's
/// WindowRules decides which windows show and merges the two lists by window id.
/// S7 (2026-12-12): then, last, every regular app that has no window, and read again for an open wheel once macOS has
/// answered an action key (Switcher.listChanged).
///
/// It runs while the key tap holds the keyboard (decisions 28 and 32), so every AX call waits at most
/// `axAnswerTimeout`, and the Switcher logs how long each list took.
@MainActor
final class WindowCatalog {
    /// How long one AX call waits for an app's answer; macOS's default is 6 s. main.swift sets it for the whole
    /// process, so FocusTracker's and WindowFocus's calls are bounded too (decision 32).
    static let axAnswerTimeout: Float = 0.25

    /// The AX element of each window AX listed in the last list: WindowFocus raises and unminimizes through it.
    /// A window on another desktop has none, since AX lists no such window.
    private var axElementsByWindowID: [CGWindowID: AXUIElement] = [:]

    /// The wheel's windows in the window server's front-to-back order; RecentOrder puts them in recent order.
    func windows() -> [WindowEntry] {
        // 1. Every window the window server has, on every desktop. Read first (S4 review L1, decision 38): a window
        //    AX then lists that the server did not was opened in between, a real window, so the merge keeps it.
        let serverWindows = readServerWindows()
        // 2. The running apps. AX is asked only for those whose windows the wheel lists: the regular apps that have
        //    not quit (Core's `listsWindows(of:)`).
        //    (← 2026-12-12, S7 review LOW-2: this line left out the apps that had quit itself, with
        //    `.filter { !$0.isTerminated }`; Core decides that now.)
        let apps = NSWorkspace.shared.runningApplications.map { RunningApp($0) }
        // 3. Their windows from AX: the ones on the desktop on screen, and the minimized ones.
        let axWindows = readAXWindows(of: apps.filter(WindowRules.listsWindows(of:)))
        // 4. Merged by id. The two private lookups tell a window on another desktop from one the window server does
        //    not show (an app's overlay, a window closed to the menu bar).
        let windows = WindowRules.merge(
            apps: apps, axWindows: axWindows, serverWindows: serverWindows,
            isOrderedIn: { PrivateAPI.isOrderedIn($0) }, isOnADesktop: { PrivateAPI.isOnADesktop($0) }
        )
        // 5. Last, every regular app with no window here (S7, decision 5).
        return windows + WindowRules.appsWithoutWindows(apps, listed: windows)
    }

    func axElement(of windowID: CGWindowID) -> AXUIElement? {
        axElementsByWindowID[windowID]
    }

    // MARK: - The window server, every desktop at once

    private func readServerWindows() -> [ServerWindowInfo] {
        let descriptions = CGWindowListCopyWindowInfo([.optionAll, .excludeDesktopElements], kCGNullWindowID)
        return (descriptions as? [[String: Any]] ?? []).compactMap { ServerWindowInfo(serverDescription: $0) }
    }

    // MARK: - AX, app by app

    private func readAXWindows(of apps: [RunningApp]) -> [AXWindowInfo] {
        var windows: [AXWindowInfo] = []
        var elements: [CGWindowID: AXUIElement] = [:]
        for app in apps {
            for element in axWindowElements(of: app) {
                // An app that stops answering costs `axAnswerTimeout` per request while the keyboard waits, so the rest
                // of its windows are skipped (S4 review L2, decision 38).
                guard let attributes = readAttributes(of: element) else {
                    logNoAnswer(from: app)
                    break
                }
                // A window without an id can be neither focused nor told apart from the server's copy of it.
                guard let windowID = PrivateAPI.windowID(of: element) else { continue }
                elements[windowID] = element
                windows.append(AXWindowInfo(
                    windowID: windowID, pid: app.pid, role: attributes.role, subrole: attributes.subrole,
                    title: attributes.title, isMinimized: attributes.isMinimized
                ))
            }
        }
        axElementsByWindowID = elements
        return windows
    }

    /// The app's windows; none when it has none or did not answer in time.
    private func axWindowElements(of app: RunningApp) -> [AXUIElement] {
        var value: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(
            AXUIElementCreateApplication(app.pid), kAXWindowsAttribute as CFString, &value
        )
        if status == .cannotComplete { logNoAnswer(from: app) }
        guard status == .success else { return [] }
        return value as? [AXUIElement] ?? []
    }

    /// Role, subrole, title and minimized, in one AX request; nil when the app did not answer in time. An attribute
    /// the window lacks reads as nil (AX puts an error value in its place).
    private func readAttributes(
        of window: AXUIElement
    ) -> (role: String?, subrole: String?, title: String, isMinimized: Bool)? {
        let names = [kAXRoleAttribute, kAXSubroleAttribute, kAXTitleAttribute, kAXMinimizedAttribute]
        var values: CFArray?
        let status = AXUIElementCopyMultipleAttributeValues(
            window, names as CFArray, AXCopyMultipleAttributeOptions(rawValue: 0), &values
        )
        guard status != .cannotComplete else { return nil }
        let read = values as? [Any] ?? []
        func value<Value>(_ index: Int) -> Value? {
            read.indices.contains(index) ? read[index] as? Value : nil
        }
        return (role: value(0), subrole: value(1), title: value(2) ?? "", isMinimized: value(3) ?? false)
    }

    /// Said once per app and list: the late answer held the keyboard for `axAnswerTimeout`.
    private func logNoAnswer(from app: RunningApp) {
        // 2026-12-12 (S4 re-check LOW-3) ← "its other windows here are left out", which read as if the windows already
        // listed were dropped too; only the ones not read yet are.
        log("list: \(app.name) did not answer AX within \(Self.axAnswerTimeout) s; "
            + "the rest of its windows here are left out")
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
