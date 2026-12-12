import AppKit
import ApplicationServices

/// The recent order of the windows (decisions 6 and 35), kept from the system's own events, no timers:
///   - NSWorkspace: an app was activated (its focused window is the one in use now), launched (it is watched), or
///     terminated (it is no longer watched and its windows leave the order);
///   - one AXObserver per regular app: its focused window changed (⌘` between two Chrome windows), or a window that
///     was in use was destroyed.
/// The Switcher also calls `touched` the moment it focuses a window (D22, S2 review): a second quick ⌘Tab must not
/// wait for these events, or it would focus the same window again.
///
/// The file reads in the order of its life: started (and seeded) · the events · the Switcher's touch.
@MainActor
final class FocusTracker {
    private(set) var order = RecentOrder()
    private var observers: [pid_t: AXObserver] = [:]
    /// The windows that have been in use, by AX element: the destroyed notification names the element, and a
    /// destroyed window's element can no longer tell its id.
    private var windowsInUse: [AXUIElement: (windowID: CGWindowID, pid: pid_t)] = [:]
    private var workspaceObservers: [NSObjectProtocol] = []

    // MARK: - Started

    func start() {
        workspaceObservers = [
            observeWorkspace(NSWorkspace.didActivateApplicationNotification) { $0.appActivated($1) },
            observeWorkspace(NSWorkspace.didLaunchApplicationNotification) { $0.watch($1) },
            observeWorkspace(NSWorkspace.didTerminateApplicationNotification) { $0.appTerminated($1) },
        ]
        NSWorkspace.shared.runningApplications.forEach(watch)
        // Seeded with the window in use now, so a quick ⌘Tab right after launch goes to the right window
        // (S2 review L1).
        if let frontApp = NSWorkspace.shared.frontmostApplication {
            touchFocusedWindow(of: frontApp.processIdentifier)
        }
    }

    private func observeWorkspace(
        _ name: Notification.Name, _ handle: @escaping @MainActor (FocusTracker, NSRunningApplication) -> Void
    ) -> NSObjectProtocol {
        let center = NSWorkspace.shared.notificationCenter
        return center.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
            guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
            MainActor.assumeIsolated {
                guard let self else { return }
                handle(self, app)
            }
        }
    }

    /// One AXObserver for a regular app, hearing its focused window change. An app that cannot be watched yet (just
    /// launched, or Accessibility not granted yet) is tried again each time it is activated.
    private func watch(_ app: NSRunningApplication) {
        let pid = app.processIdentifier
        guard observers[pid] == nil, WindowRules.listsWindows(of: RunningApp(app)) else { return }

        var created: AXObserver?
        let callback: AXObserverCallback = { _, element, notification, refcon in
            // The observer's run-loop source is on the main run loop, so this runs on the main thread.
            guard let refcon else { return }
            let tracker = Unmanaged<FocusTracker>.fromOpaque(refcon).takeUnretainedValue()
            let name = notification as String
            MainActor.assumeIsolated { tracker.heard(name, about: element) }
        }
        guard AXObserverCreate(pid, callback, &created) == .success, let observer = created,
              AXObserverAddNotification(
                  observer, AXUIElementCreateApplication(pid), kAXFocusedWindowChangedNotification as CFString,
                  Unmanaged.passUnretained(self).toOpaque()
              ) == .success
        else { return }
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
        observers[pid] = observer
    }

    // MARK: - The events

    private func appActivated(_ app: NSRunningApplication) {
        watch(app)
        touchFocusedWindow(of: app.processIdentifier)
    }

    private func heard(_ notification: String, about element: AXUIElement) {
        switch notification {
        case kAXFocusedWindowChangedNotification:
            // Only the front app's: a window a background app focuses for itself (a window it opened) is not in use.
            guard Self.pid(of: element) == NSWorkspace.shared.frontmostApplication?.processIdentifier else { return }
            touch(element)
        case kAXUIElementDestroyedNotification:
            guard let window = windowsInUse.removeValue(forKey: element) else { return }
            order = order.removed(window.windowID)
        default:
            break
        }
    }

    private func appTerminated(_ app: NSRunningApplication) {
        let pid = app.processIdentifier
        if let observer = observers.removeValue(forKey: pid) {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
        }
        let windowsOfTheApp = windowsInUse.filter { $0.value.pid == pid }
        order = windowsOfTheApp.values.reduce(order) { order, window in order.removed(window.windowID) }
        windowsInUse = windowsInUse.filter { $0.value.pid != pid }
    }

    private func touchFocusedWindow(of pid: pid_t) {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(
                  AXUIElementCreateApplication(pid), kAXFocusedWindowAttribute as CFString, &value
              ) == .success,
              let value, CFGetTypeID(value) == AXUIElementGetTypeID()
        else { return }
        touch(unsafeDowncast(value, to: AXUIElement.self))
    }

    /// The window is in use now: it moves to the front of the order, and its destruction will be heard.
    private func touch(_ window: AXUIElement) {
        guard let windowID = PrivateAPI.windowID(of: window) else { return }
        order = order.touched(windowID)

        let pid = Self.pid(of: window)
        guard windowsInUse[window] == nil, let observer = observers[pid] else { return }
        windowsInUse[window] = (windowID, pid)
        AXObserverAddNotification(
            observer, window, kAXUIElementDestroyedNotification as CFString, Unmanaged.passUnretained(self).toOpaque()
        )
    }

    private static func pid(of element: AXUIElement) -> pid_t {
        var pid: pid_t = 0
        AXUIElementGetPid(element, &pid)
        return pid
    }

    // MARK: - The Switcher's touch

    /// The Switcher has just focused this window: it is the one in use, before the system's events say so (D22).
    func touched(_ entry: WindowEntry) {
        guard let windowID = entry.windowID else { return }
        order = order.touched(windowID)
    }
}
