import AppKit
import ApplicationServices

/// Switches to one window, the Switcher's `focus` effect (decisions 5 and 34): brings it back when it is minimized or
/// its app hidden, then brings it to the front on whichever desktop it is, then in front of its app's other windows.
///
/// 2026-12-12 (S4, decision 34): every window comes to the front through the private SkyLight pair
/// (PrivateAPI.bringToFront), on this desktop too. The brief had "AX raise + activate" for this desktop and SkyLight
/// only for the other one, but since macOS 14 a background app's request to activate another app may be refused
/// (cooperative activation), and a quick ⌥Tab must not hang on that. Without the private calls it falls back to that
/// public way: activate the app (macOS moves to a desktop that holds its windows), then AX raise.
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
        // An app without windows (S7 lists them): the app itself.
        guard let windowID = entry.windowID else {
            activate(app)
            return
        }
        // AX knows the window when it is on this desktop or minimized; one on another desktop has no element.
        let axWindow = catalog.axElement(of: windowID)

        // 1. Back from the Dock, and its app shown again.
        if entry.isMinimized, let axWindow {
            let status = AXUIElementSetAttributeValue(axWindow, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
            report(status, "unminimize")
        }
        if entry.isAppHidden { app.unhide() }

        // 2. Its app to the front with this window key, on the window's desktop.
        if !PrivateAPI.bringToFront(windowID: windowID, of: entry.pid) {
            log("focus: the private SkyLight calls did not work, so \(entry.appName) is activated the public way")
            activate(app)
        }

        // 3. In front of the app's other windows.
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

    private func report(_ status: AXError, _ step: String) {
        if status != .success { log("focus: AX \(step) failed (AXError \(status.rawValue))") }
    }
}
