import AppKit
import ApplicationServices

/// A permission Roundel needs from macOS, given in System Settings > Privacy & Security.
enum Permission {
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
}

/// Watches Accessibility without polling, and shows a menu-bar item only while it is missing (decision 12).
///
/// It checks at launch, when macOS says the Accessibility list changed, and when the item is clicked; a click opens
/// the Accessibility pane.
///
/// 2026-12-12 (S3 review L4): until S6 the item counts Accessibility only. The wheel works without Screen Recording
/// (decision 10: the centre shows the app icon instead), so a declined Screen Recording must not keep an item in the
/// menu bar for good; S6 decides what it does. Until then its state is only logged at launch.
/// ← The item showed while either was missing, and its click asked for Screen Recording:
/// `git show 6283eff:config/roundel/Sources/App/Permissions.swift`.
@MainActor
final class Permissions: NSObject {
    private var accessibilityIsGranted = false
    private var statusItem: NSStatusItem?
    private var accessibilityListObserver: NSObjectProtocol?

    // Posted by macOS whenever an app is added to or taken off the Accessibility list. Not documented, and
    // AXIsProcessTrusted() may still give the old answer right after it, hence the check a moment later
    // (2026-12-12: the usual practice, UNCONFIRMED on macOS 27).
    private static let accessibilityListChanged = Notification.Name("com.apple.accessibility.api")
    private static let accessibilityCheckDelay: TimeInterval = 1
    // UNCONFIRMED on macOS 27, where this pane is titled "Device Control and Data Access"; the live check opens it.
    private static let accessibilityPane =
        URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!

    func start() {
        // Asked once per launch: macOS's own dialog puts Roundel in the list and offers to open the pane. Never asked
        // again in this run (S3 brief: never a prompt in a loop).
        accessibilityIsGranted = Permission.accessibility.isGranted
        if !accessibilityIsGranted {
            log("permissions: Accessibility is missing, asking macOS once")
            // The key spelled out: Swift 6 refuses kAXTrustedCheckOptionPrompt (a C global var), whose value this
            // is (checked 2026-12-12).
            _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        }
        // 2026-12-12 (S4): this line is also the one-time note that, without Screen Recording, a window on another
        // desktop is listed under its app's name (macOS gives no window names then; WindowRules).
        log("permissions: Accessibility \(accessibilityIsGranted ? "granted" : "missing"), Screen Recording "
            + (Permission.screenRecording.isGranted ? "granted"
                : "not granted (the wheel works without it; windows on another desktop show their app's name)"))

        accessibilityListObserver = DistributedNotificationCenter.default().addObserver(
            forName: Self.accessibilityListChanged, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkSoon() }
        }
        showStatusItemWhileMissing()
    }

    /// A burst of list changes makes one check, a moment after the last of them.
    private func checkSoon() {
        NSObject.cancelPreviousPerformRequests(withTarget: self, selector: #selector(checkNow), object: nil)
        perform(#selector(checkNow), with: nil, afterDelay: Self.accessibilityCheckDelay)
    }

    @objc private func checkNow() {
        check()
    }

    private func check() {
        let grantedNow = Permission.accessibility.isGranted
        guard grantedNow != accessibilityIsGranted else { return }

        accessibilityIsGranted = grantedNow
        log("permissions: Accessibility \(grantedNow ? "granted" : "taken away")")
        showStatusItemWhileMissing()
    }

    // MARK: - The menu-bar item

    private func showStatusItemWhileMissing() {
        guard !accessibilityIsGranted else {
            if let statusItem { NSStatusBar.system.removeStatusItem(statusItem) }
            statusItem = nil
            return
        }
        statusItem = statusItem ?? makeStatusItem()
    }

    private func makeStatusItem() -> NSStatusItem {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(
            systemSymbolName: "exclamationmark.triangle", accessibilityDescription: "Roundel needs Accessibility"
        )
        item.button?.toolTip = "Roundel needs Accessibility. Click to open System Settings."
        item.button?.target = self
        item.button?.action = #selector(statusItemClicked)
        return item
    }

    @objc private func statusItemClicked() {
        check()
        guard !accessibilityIsGranted else { return }

        log("permissions: opening the Accessibility pane")
        NSWorkspace.shared.open(Self.accessibilityPane)
    }
}
