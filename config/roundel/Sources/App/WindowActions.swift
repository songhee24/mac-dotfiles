import AppKit
import ApplicationServices

/// The wheel's action keys (S7, 2026-12-12; decision 7): W closes the chosen window, M minimizes it or brings it back,
/// F puts it in full screen or takes it out, Q quits its app, H hides its app or shows it again. The wheel stays open.
/// What an action changed comes back through `onResult` once macOS reports it (ActionResults, below), and the Switcher
/// then reads its list again.
///
/// Each key does what AltTab's does (its source, read 2026-12-12: src/switcher/state/Window.swift and
/// Application.swift; written fresh, as AltTab is GPL-3):
///   - W presses the window's close button (AX), so the app closes it its own way: a "Save changes?" sheet keeps it.
///   - M sets the window's minimized attribute, F its full-screen one. Each is read first and turned the other way:
///     read now, since the wheel's list may be older than the window.
///   - A full-screen window leaves full screen first, and W or M follows a second later: AX ignores a minimize during
///     the animation out of full screen (AltTab's comment).
///   - Q asks the app to quit, the normal way: it may ask to save, or say no. Finder only when it shows a Quit item.
///   - H hides the app, or shows a hidden one, by its state now. Showing it does not activate it.
/// Three differences from AltTab, all on purpose (decision 46; ← "Two", S7 review LOW-S1, 2026-12-12):
///   - a second Q never force-quits (AltTab's does; the S7 brief: never force, his apps hold unsaved work);
///   - W, M and F need the window's AX element, which a window on another desktop lacks (AX lists a window only on its
///     own desktop), so they do nothing there and say so in the log. AltTab finds such elements another way;
///   - no beep: W, M and F on an app without windows do nothing, silently, where AltTab beeps. They never come here
///     (Core: `WindowAction.needsAWindow`).
///
/// The file reads in the order of one action: the key runs it (WindowActions) · macOS answers (ActionResults).
@MainActor
final class WindowActions {
    /// macOS has reported what an action changed: main.swift hands this to the Switcher, which reads its list again.
    var onResult: @MainActor () -> Void = {}

    private let catalog: WindowCatalog
    private let results = ActionResults()

    /// AltTab's wait between taking a window out of full screen and the minimize or close that follows (UNCONFIRMED
    /// on macOS 27: the live gate's M on a full-screen window).
    private static let fullScreenExitWait = Duration.seconds(1)
    /// The window's full-screen attribute. No public header declares it (AXAttributeConstants.h has only the button),
    /// but AppKit exports `NSAccessibilityFullScreenAttribute`, and this exact string is in macOS 27's system
    /// libraries (both read 2026-12-12). AltTab sets a full-screen attribute the same way. UNCONFIRMED until the
    /// live F.
    private static let fullScreen = "AXFullScreen"
    private static let finder = "com.apple.finder"

    init(catalog: WindowCatalog) {
        self.catalog = catalog
        results.onChange = { [weak self] in self?.onResult() }
    }

    func run(_ action: WindowAction, on entry: WindowEntry) {
        switch action {
        case .close: close(entry)
        case .toggleMinimized: toggleMinimized(entry)
        case .toggleFullScreen: toggleFullScreen(entry)
        case .quitApp: quitApp(of: entry)
        case .toggleAppHidden: toggleAppHidden(of: entry)
        }
    }

    /// The wheel has closed: the windows it acted on are no longer watched.
    func wheelClosed() {
        results.wheelClosed()
    }

    // MARK: - W, M, F: the window, through AX

    private func close(_ entry: WindowEntry) {
        guard let window = axWindow(of: entry, for: "close") else { return }
        // Watched before the press, so its answer cannot come first.
        results.watch(window, of: entry)
        afterLeavingFullScreen(window) { [weak self] in
            guard let button = window.element(kAXCloseButtonAttribute) else {
                log("action: \(entry.logText) has no close button")
                return
            }
            self?.report(AXUIElementPerformAction(button, kAXPressAction as CFString), "close")
        }
    }

    private func toggleMinimized(_ entry: WindowEntry) {
        guard let window = axWindow(of: entry, for: "minimize") else { return }
        results.watch(window, of: entry)
        if window.bool(kAXMinimizedAttribute) == true {
            report(window.set(kAXMinimizedAttribute, to: false), "unminimize")
            return
        }
        afterLeavingFullScreen(window) { [weak self] in
            self?.report(window.set(kAXMinimizedAttribute, to: true), "minimize")
        }
    }

    /// Not watched: the window keeps its slice either way, and a list read on its full-screen desktop would leave the
    /// windows of the desktop it came from without AX elements, so W, M and F on them would stop working. Decision 7
    /// names W, M, Q and H for the refresh.
    private func toggleFullScreen(_ entry: WindowEntry) {
        guard let window = axWindow(of: entry, for: "full screen") else { return }
        let isFullScreen = window.bool(Self.fullScreen) == true
        report(window.set(Self.fullScreen, to: !isFullScreen), isFullScreen ? "leave full screen" : "full screen")
    }

    /// The window's AX element from the wheel's last list; nil, said in the log, for a window on another desktop.
    private func axWindow(of entry: WindowEntry, for step: String) -> AXUIElement? {
        guard let windowID = entry.windowID, let window = catalog.axElement(of: windowID) else {
            log("action: no \(step) for \(entry.logText): AX lists it only on its own desktop")
            return nil
        }
        return window
    }

    /// AltTab's order for W and M on a full-screen window: out of full screen, then the step a second later. Any other
    /// window: the step at once.
    /// The step runs even when ⌘ was released meanwhile, as AltTab's does. The wheel's watch on the window has then
    /// ended, so a wheel opened within that second keeps the slice until the next ⌘Tab (S7 review LOW-3; D46).
    private func afterLeavingFullScreen(_ window: AXUIElement, then step: @escaping @MainActor () -> Void) {
        guard window.bool(Self.fullScreen) == true else {
            step()
            return
        }
        report(window.set(Self.fullScreen, to: false), "leave full screen")
        Task {
            try? await Task.sleep(for: Self.fullScreenExitWait)
            step()
        }
    }

    private func report(_ status: AXError, _ step: String) {
        if status != .success { log("action: AX \(step) failed (AXError \(status.rawValue))") }
    }

    // MARK: - Q, H: the app

    private func quitApp(of entry: WindowEntry) {
        guard let app = runningApp(of: entry) else { return }
        guard app.bundleIdentifier != Self.finder || Self.finderShowsQuit else {
            log("action: Finder is not quit: it shows no Quit item (AltTab's rule)")
            return
        }
        if !app.terminate() { log("action: \(entry.appName) did not take the quit request") }
    }

    private func toggleAppHidden(of entry: WindowEntry) {
        guard let app = runningApp(of: entry) else { return }
        let wasHidden = app.isHidden
        if !(wasHidden ? app.unhide() : app.hide()) {
            log("action: \(entry.appName) did not \(wasHidden ? "show" : "hide")")
        }
    }

    private func runningApp(of entry: WindowEntry) -> NSRunningApplication? {
        guard let app = NSRunningApplication(processIdentifier: entry.pid), !app.isTerminated else {
            log("action: \(entry.logText) is gone, its app has quit")
            return nil
        }
        return app
    }

    /// Finder shows a Quit item only when it was turned on (`defaults write com.apple.finder QuitMenuItem -bool true`).
    private static var finderShowsQuit: Bool {
        UserDefaults(suiteName: finder)?.bool(forKey: "QuitMenuItem") ?? false
    }
}

/// macOS's answers to the action keys (S7, 2026-12-12; decision 47). Each one may have changed the wheel's list, so
/// `onChange` has it read again; a closed wheel ignores that. Nothing is polled:
///   - Q, H: an app quit, hidden or shown again (NSWorkspace), heard for every app and always. Few apps do that while
///     the wheel is open, and each such change is one the wheel should show.
///   - W, M: the window was destroyed, minimized or brought back (AX, on its own element). Each window the open wheel
///     acted on has an AXObserver of its own until the wheel closes.
/// A "Save changes?" sheet after W, or a dialog after Q, is no answer: the slice stays as long as its window or app.
@MainActor
private final class ActionResults {
    var onChange: @MainActor () -> Void = {}

    private var workspaceObservers: [NSObjectProtocol] = []
    /// One per window W or M acted on in the open wheel, by window id.
    private var windowObservers: [CGWindowID: AXObserver] = [:]

    private static let appChanges = [
        NSWorkspace.didTerminateApplicationNotification, NSWorkspace.didHideApplicationNotification,
        NSWorkspace.didUnhideApplicationNotification,
    ]
    private static let windowChanges = [
        kAXUIElementDestroyedNotification, kAXWindowMiniaturizedNotification, kAXWindowDeminiaturizedNotification,
    ]

    init() {
        let center = NSWorkspace.shared.notificationCenter
        workspaceObservers = Self.appChanges.map { name in
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.onChange() }
            }
        }
    }

    /// Hears the window's end, and its trip to the Dock and back, until the wheel closes.
    func watch(_ window: AXUIElement, of entry: WindowEntry) {
        guard let windowID = entry.windowID, windowObservers[windowID] == nil else { return }
        var created: AXObserver?
        let callback: AXObserverCallback = { _, _, notification, refcon in
            // The observer's run-loop source is on the main run loop, so this runs on the main thread.
            guard let refcon else { return }
            let results = Unmanaged<ActionResults>.fromOpaque(refcon).takeUnretainedValue()
            let name = notification as String
            MainActor.assumeIsolated { results.heard(name) }
        }
        guard AXObserverCreate(entry.pid, callback, &created) == .success, let observer = created else {
            log("action: \(entry.logText) cannot be watched, so the wheel shows its change at the next ⌘Tab")
            return
        }
        // WindowActions keeps this object for the whole run, so the observer may hold it unretained.
        let refcon = Unmanaged.passUnretained(self).toOpaque()
        for name in Self.windowChanges {
            let status = AXObserverAddNotification(observer, window, name as CFString, refcon)
            if status != .success { log("action: AX watch \(name) failed (AXError \(status.rawValue))") }
        }
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
        windowObservers[windowID] = observer
    }

    private func heard(_ notification: String) {
        log("action: macOS says \(notification)")
        onChange()
    }

    func wheelClosed() {
        for observer in windowObservers.values {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
        }
        windowObservers = [:]
    }
}

/// The AX reads and writes the window keys make, on a window's element.
private extension AXUIElement {
    /// A yes/no attribute; nil when the element lacks it or its app did not answer.
    func bool(_ attribute: String) -> Bool? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(self, attribute as CFString, &value) == .success else { return nil }
        return value as? Bool
    }

    func set(_ attribute: String, to value: Bool) -> AXError {
        AXUIElementSetAttributeValue(self, attribute as CFString, value ? kCFBooleanTrue : kCFBooleanFalse)
    }

    /// An attribute that holds another element, such as the close button.
    func element(_ attribute: String) -> AXUIElement? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(self, attribute as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXUIElementGetTypeID()
        else { return nil }
        return unsafeDowncast(value, to: AXUIElement.self)
    }
}
