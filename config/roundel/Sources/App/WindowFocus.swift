import AppKit
import ApplicationServices

/// Switches to one window, the Switcher's `focus` effect (decisions 5 and 34): brings it back when it is minimized or
/// its app hidden, then brings it to the front on whichever desktop it is, then in front of its app's other windows.
///
/// 2026-12-12 (S4, decision 34): every window comes to the front through the private SkyLight pair
/// (PrivateAPI.bringToFront), on this desktop too. The brief had "AX raise + activate" for this desktop and SkyLight
/// only for the other one, but since macOS 14 a background app's request to activate another app may be refused
/// (cooperative activation), and a quick ⌘Tab must not hang on that. Without the private calls it falls back to that
/// public way: activate the app (macOS moves to a desktop that holds its windows), then AX raise.
/// 2026-12-12 (decision 62, Akara: "it doesnt switch to google window"): the SkyLight pair alone never changes the
/// desktop (measured: 0 of 5 times; with the AX raise after it 6 of 6). So a window on another desktop is raised too,
/// through an element AX does not list (AXWindowReader). (← such a window had no element here, so no raise.)
@MainActor
final class WindowFocus {
    private let catalog: WindowCatalog

    init(catalog: WindowCatalog) {
        self.catalog = catalog
    }

    func focus(_ entry: WindowEntry) {
        guard let app = NSRunningApplication(processIdentifier: entry.pid) else {
            log("focus: \(entry.logText) is gone, its app has quit")
            return
        }
        // An app without windows (S7 lists them): the app itself, as a click on its Dock icon brings it.
        guard let windowID = entry.windowID else {
            open(app)
            return
        }
        let axWindow = catalog.axElement(of: windowID, in: entry.pid)

        // 1. Back from the Dock, and its app shown again.
        if entry.isMinimized, let axWindow {
            let status = AXUIElementSetAttributeValue(axWindow, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
            report(status, "unminimize")
        }
        if entry.isAppHidden { app.unhide() }

        // Nothing to raise on the other desktop: only activating the app takes macOS to a desktop with its windows,
        // and only while the app is not in front yet, so step 2 is left out (measured: 6 of 6 times, after it 1 of 6).
        if axWindow == nil, entry.isOnAnotherDesktop {
            log("focus: no AX element for \(entry.logText), so its app is activated")
            activate(app)
            return
        }

        // 2. Its app to the front with this window key.
        if !PrivateAPI.bringToFront(windowID: windowID, of: entry.pid) {
            log("focus: the private SkyLight calls did not work, so \(entry.appName) is activated the public way")
            activate(app)
        }

        // 3. In front of the app's other windows. The raise also brings the window's desktop on screen.
        if let axWindow {
            report(AXUIElementSetAttributeValue(axWindow, kAXMainAttribute as CFString, kCFBooleanTrue), "make main")
            report(AXUIElementPerformAction(axWindow, kAXRaiseAction as CFString), "raise")
        }
    }

    private func activate(_ app: NSRunningApplication) {
        if !app.activate() {
            log("focus: macOS did not activate \(app.localizedName ?? "pid \(app.processIdentifier)")")
        }
    }

    /// An app without windows, the way AltTab brings one (its source, 2026-12-12; decision 48): LaunchServices opens
    /// the running app at its bundle, as a click on its Dock icon does, so it is activated and gets the reopen event,
    /// on which most apps show a window. Without an app bundle, or when the open fails, it is only activated.
    /// (← S4 and the S7 brief: `activate(app)` alone, which shows no window, and which macOS 14 and later may refuse
    /// a background app such as Roundel: decision 34.)
    /// 2026-12-12 (S7 review LOW-1): a pick in the wheel is not an open he made, so it adds no Recent Items entry and
    /// shows no LaunchServices dialog (Gatekeeper's still shows when needed). Only an `.app` bundle is opened this way
    /// (← any bundle URL; decision 51).
    private func open(_ app: NSRunningApplication) {
        guard let bundleURL = app.bundleURL, bundleURL.pathExtension == "app" else {
            activate(app)
            return
        }
        let pid = app.processIdentifier
        let appName = app.localizedName ?? "pid \(pid)"
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.addsToRecentItems = false
        configuration.promptsUserIfNeeded = false
        NSWorkspace.shared.openApplication(at: bundleURL, configuration: configuration) { [weak self] _, error in
            guard let error else { return }
            let reason = "\((error as NSError).domain) \((error as NSError).code)"
            Task { @MainActor in
                log("focus: macOS did not open \(appName) at its bundle (\(reason)), so it is activated")
                if let app = NSRunningApplication(processIdentifier: pid) { self?.activate(app) }
            }
        }
    }

    private func report(_ status: AXError, _ step: String) {
        if status != .success { log("focus: AX \(step) failed (AXError \(status.rawValue))") }
    }
}
