import AppKit
import ApplicationServices

/// A permission Roundel needs from macOS, given in System Settings > Privacy & Security.
enum Permission {
    /// The key tap (S3); reading and focusing windows (S4).
    case accessibility
    /// The window pictures on the wheel (S6, decision 66).
    case screenRecording

    /// Whether macOS grants it now. Neither check asks for it or shows anything.
    var isGranted: Bool {
        switch self {
        case .accessibility: AXIsProcessTrusted()
        case .screenRecording: CGPreflightScreenCaptureAccess()
        }
    }

    /// Its pane's name in System Settings (S6, 2026-12-12: the menu-bar item names what is missing). 2026-12-12 (S6
    /// review): Screen Recording's pane is "Screen & System Audio Recording" since macOS 15 (UNCONFIRMED on 27; ← it
    /// said "Screen Recording").
    var name: String {
        switch self {
        case .accessibility: "Accessibility"
        case .screenRecording: "Screen & System Audio Recording"
        }
    }
}

/// Watches the two permissions without polling, and shows a menu-bar item only while one is missing (decision 12).
///
/// It checks at launch, when macOS says the Accessibility list changed, and when the item is clicked; a click opens
/// the pane of the first one missing, Accessibility first (without it there is no wheel at all).
///
/// 2026-12-12 (S6, as its brief asks): the item shows while Screen Recording is missing too, and names what is missing;
/// the wheel works without it (decision 10: it shows the apps' icons). Screen Recording is asked for only by a
/// click on the item (decision 65), else only checked (CGPreflightScreenCaptureAccess). No notification tells of a
/// change to it, and macOS asks to quit and reopen an app after granting it (UNCONFIRMED on macOS 27), so launch and a
/// click are its checks, besides the Accessibility list's and, since the S6 review (LOW-1), each wheel's own as it
/// opens.
/// ← S3 review L4: the item counted Accessibility only and Screen Recording was only logged at launch, so that a
/// declined Screen Recording would not keep an item in the menu bar for good:
/// `git show 790da7b:config/roundel/Sources/App/Permissions.swift`.
/// ← (S3) The item showed while either was missing, and its click asked for Screen Recording:
/// `git show 6283eff:config/roundel/Sources/App/Permissions.swift`.
@MainActor
final class Permissions: NSObject {
    /// Accessibility was checked: it may have been granted or taken away, and ⌘Tab then changes hands (decision 58).
    /// Every check says so, not only one that finds a change: a press may have found the change first
    /// (HotkeyTrigger.pressed), and the claim does nothing when all is in place.
    var onAccessibilityCheck: @MainActor () -> Void = {}

    private var accessibilityIsGranted = false
    private var screenRecordingIsGranted = false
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
    // It opens on macOS 27 (2026-12-12).
    private static let screenRecordingPane =
        URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!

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
        screenRecordingIsGranted = Permission.screenRecording.isGranted
        // 2026-12-12 (S4): this line is also the one-time note that, without Screen Recording, a window on another
        // desktop is listed under its app's name (macOS gives no window names then; WindowRules). S6: and that the
        // wheel shows the apps' icons instead of the windows' pictures.
        log("permissions: Accessibility \(accessibilityIsGranted ? "granted" : "missing"), Screen Recording "
            + (screenRecordingIsGranted ? "granted"
                : "not granted (the wheel works without it: it shows the apps' icons, and windows on another "
                + "desktop show their app's name)"))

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
        update(accessibility: Permission.accessibility.isGranted, screenRecording: Permission.screenRecording.isGranted)
        onAccessibilityCheck()
    }

    /// Screen Recording as a wheel found it on opening (S6 review LOW-1, 2026-12-12; WindowPreviews): its own check,
    /// so a grant (with "Later", Roundel not restarted) takes the item away at the next ⌘Tab, and a revoke brings it
    /// back. ← Only launch, the Accessibility list's changes and a click checked it, so the item stayed after a grant.
    func screenRecordingChecked(isGranted: Bool) {
        update(accessibility: accessibilityIsGranted, screenRecording: isGranted)
    }

    private func update(accessibility accessibilityNow: Bool, screenRecording screenRecordingNow: Bool) {
        guard accessibilityNow != accessibilityIsGranted || screenRecordingNow != screenRecordingIsGranted else {
            return
        }

        if accessibilityNow != accessibilityIsGranted {
            log("permissions: Accessibility \(accessibilityNow ? "granted" : "taken away")")
        }
        if screenRecordingNow != screenRecordingIsGranted {
            log("permissions: Screen Recording \(screenRecordingNow ? "granted" : "taken away")")
        }
        (accessibilityIsGranted, screenRecordingIsGranted) = (accessibilityNow, screenRecordingNow)
        showStatusItemWhileMissing()
    }

    /// The permissions missing now, Accessibility first.
    private var missing: [Permission] {
        (accessibilityIsGranted ? [] : [.accessibility]) + (screenRecordingIsGranted ? [] : [.screenRecording])
    }

    // MARK: - The menu-bar item

    private func showStatusItemWhileMissing() {
        let missing = missing
        guard !missing.isEmpty else {
            if let statusItem { NSStatusBar.system.removeStatusItem(statusItem) }
            statusItem = nil
            return
        }
        let item = statusItem ?? makeStatusItem()
        // Named on every check: what is missing may change while the item stays.
        let needs = "Roundel needs " + missing.map(\.name).joined(separator: " and ")
        item.button?.image = NSImage(systemSymbolName: "exclamationmark.triangle", accessibilityDescription: needs)
        item.button?.toolTip = needs + ". Click to open System Settings."
        statusItem = item
    }

    private func makeStatusItem() -> NSStatusItem {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.target = self
        item.button?.action = #selector(statusItemClicked)
        return item
    }

    @objc private func statusItemClicked() {
        check()
        guard let first = missing.first else { return }

        log("permissions: opening the \(first.name) pane")
        if first == .screenRecording { askForScreenRecording() }
        NSWorkspace.shared.open(first == .accessibility ? Self.accessibilityPane : Self.screenRecordingPane)
    }

    /// macOS puts an app in this pane's list only once it has asked; then a switch is all that is left to turn on
    /// (decision 65; ← never asked for, so Roundel had to be added with "+").
    ///
    /// A second Roundel that does only this (main.swift) asks, not this one (decision 67): a process that has asked gets
    /// that first answer again until it ends, so this one would not see the grant, and the call may last as long as
    /// macOS's dialog is open.
    private func askForScreenRecording() {
        guard let roundel = Bundle.main.executableURL else { return }
        do {
            try Process.run(roundel, arguments: [Self.askForScreenRecordingArgument])
        } catch {
            log("permissions: could not ask macOS for Screen Recording (\(error.localizedDescription))")
        }
    }

    nonisolated static let askForScreenRecordingArgument = "--ask-for-screen-recording"
}
