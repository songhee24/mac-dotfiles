import AppKit
import ApplicationServices

/// A permission Roundel needs from macOS, given in System Settings > Privacy & Security.
enum Permission: CaseIterable {
    /// The key tap (S3); reading and focusing windows (S4).
    case accessibility
    /// The window pictures in the wheel's centre (S6).
    case screenRecording

    /// Whether macOS grants it now. Neither check asks for it or shows anything.
    var isGranted: Bool {
        switch self {
        case .accessibility: AXIsProcessTrusted()
        case .screenRecording: CGPreflightScreenCaptureAccess()
        }
    }

    var name: String {
        switch self {
        case .accessibility: "Accessibility"
        case .screenRecording: "Screen Recording"
        }
    }

    /// Its pane in System Settings. (2026-12-12: UNCONFIRMED on macOS 27, where the Accessibility pane is titled
    /// "Device Control and Data Access"; the S3 live check opens both.)
    var settingsPane: URL {
        switch self {
        case .accessibility:
            URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
        case .screenRecording:
            URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!
        }
    }
}

/// Knows which permissions are missing, without polling, and shows a menu-bar item only while one is (decision 12).
///
/// It checks at launch, when macOS says the Accessibility list changed, and when the item is clicked. Screen
/// Recording sends no such news: macOS asks to quit and reopen Roundel after it is granted, and the next launch
/// sees it. A click on the item opens the pane of the first missing permission.
@MainActor
final class Permissions: NSObject {
    /// What the last check found missing, in the order the item names them.
    private var missing: [Permission] = []
    private var statusItem: NSStatusItem?
    private var accessibilityListObserver: NSObjectProtocol?

    // Posted by macOS whenever an app is added to or taken off the Accessibility list. Not documented, and
    // AXIsProcessTrusted() may still give the old answer right after it, hence the check a moment later
    // (2026-12-12: the usual practice, UNCONFIRMED on macOS 27).
    private static let accessibilityListChanged = Notification.Name("com.apple.accessibility.api")
    private static let accessibilityCheckDelay: TimeInterval = 1

    func start() {
        // Asked once per launch, and only for Accessibility, which the key tap needs: macOS's own dialog puts
        // Roundel in the list and offers to open the pane. Never asked again in this run (S3 brief: never a prompt
        // in a loop). Screen Recording is asked for when the item is clicked.
        if !Permission.accessibility.isGranted {
            log("permissions: Accessibility is missing, asking macOS once")
            // The key spelled out: Swift 6 refuses kAXTrustedCheckOptionPrompt (a C global var), whose value this
            // is (checked 2026-12-12).
            _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        }
        accessibilityListObserver = DistributedNotificationCenter.default().addObserver(
            forName: Self.accessibilityListChanged, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkSoon() }
        }
        check(force: true)
    }

    /// A burst of list changes makes one check, a moment after the last of them.
    private func checkSoon() {
        NSObject.cancelPreviousPerformRequests(withTarget: self, selector: #selector(checkNow), object: nil)
        perform(#selector(checkNow), with: nil, afterDelay: Self.accessibilityCheckDelay)
    }

    @objc private func checkNow() {
        check(force: false)
    }

    private func check(force: Bool) {
        let missingNow = Permission.allCases.filter { !$0.isGranted }
        guard force || missingNow != missing else { return }

        missing = missingNow
        log("permissions: " + (missing.isEmpty ? "all granted" : "missing " + names(missing)))
        showStatusItemWhileMissing()
    }

    // MARK: - The menu-bar item

    private func showStatusItemWhileMissing() {
        guard !missing.isEmpty else {
            if let statusItem { NSStatusBar.system.removeStatusItem(statusItem) }
            statusItem = nil
            return
        }
        let item = statusItem ?? makeStatusItem()
        item.button?.toolTip = "Roundel needs \(names(missing)). Click to open System Settings."
        statusItem = item
    }

    private func makeStatusItem() -> NSStatusItem {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(
            systemSymbolName: "exclamationmark.triangle", accessibilityDescription: "Roundel needs a permission"
        )
        item.button?.target = self
        item.button?.action = #selector(statusItemClicked)
        return item
    }

    @objc private func statusItemClicked() {
        check(force: false)
        guard let first = missing.first else { return }

        if first == .screenRecording {
            // Puts Roundel in the Screen Recording list, so the pane has a switch for it. macOS shows its own
            // dialog only the first time; one click asks once.
            _ = CGRequestScreenCaptureAccess()
        }
        log("permissions: opening the \(first.name) pane")
        NSWorkspace.shared.open(first.settingsPane)
    }

    private func names(_ permissions: [Permission]) -> String {
        permissions.map(\.name).joined(separator: " and ")
    }
}
