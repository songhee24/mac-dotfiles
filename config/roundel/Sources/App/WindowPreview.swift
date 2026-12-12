import AppKit
import ScreenCaptureKit

/// The picture in the wheel's centre (S6, 2026-12-12; decision 10, his answer "still picture"): one still of the chosen
/// window, taken with ScreenCaptureKit when it is chosen, never a video. Core's PreviewRequests decides which still to
/// take and what the centre shows meanwhile; this class takes the stills (WindowStills, below) and hands each new slot
/// to the centre. WheelPanel tells it when a wheel opens, what its centre shows, and when it closes.
///
/// Swift 6 (2026-12-12): everything here runs on the main actor. ScreenCaptureKit's async calls are made from it and
/// resume on it, so its objects never cross threads in Roundel's code; the compiler's data-race pass accepts this
/// (checked with `-emit-sil`, which `-typecheck` alone does not run).
///
/// Pictures are never written to disk and never logged: a still's log line has the window id and the time.
///
/// The file reads in the order of one open wheel: opened · a pick · its still taken · the answer · the list read
/// again after an action key (S7) · closed.
@MainActor
final class WindowPreview {
    /// How long the centre waits for a still (S6 review MEDIUM-1, 2026-12-12). Core takes one still at a time, so one
    /// that never came back would hold the queue for the rest of the wheel: every later pick would take nothing, and
    /// the card would keep an old window's picture under the new name. At the deadline the still counts as failed
    /// (the icon, and the window chosen by then is taken); its real answer, if it comes, is the second for its request,
    /// which Core ignores. 1 s is UNCONFIRMED until the live `preview:` times. A capture macOS never answers still
    /// holds its wheel's window list (WindowStills) until it does.
    private static let stillDeadline = Duration.seconds(1)

    /// What the centre's picture slot shows now; WheelPanel hands it to the centre.
    var onSlot: @MainActor (PreviewSlot<CGImage>) -> Void = { _ in }
    /// Screen Recording as each wheel found it on opening (S6 review LOW-1, 2026-12-12): Permissions' menu-bar item
    /// follows it, as no notification tells of a grant or a revoke.
    var onScreenRecordingChecked: @MainActor (Bool) -> Void = { _ in }

    private var requests = PreviewRequests<CGImage>()
    /// ScreenCaptureKit's side of the open wheel; nil while closed, and without Screen Recording.
    private var stills: WindowStills?

    // MARK: - A wheel opens

    func wheelOpened() {
        // CGPreflightScreenCaptureAccess, which asks for nothing. Without the permission no ScreenCaptureKit call is
        // made, as one could raise macOS's prompt; the centre shows the app's icon (decision 10).
        let screenRecordingIsGranted = Permission.screenRecording.isGranted
        onScreenRecordingChecked(screenRecordingIsGranted)
        requests = requests.opened(screenRecordingIsGranted: screenRecordingIsGranted)
        stills = screenRecordingIsGranted ? WindowStills() : nil
        onSlot(requests.slot)
    }

    // MARK: - A pick

    /// The wheel shows `centre`, on opening or on a redraw. The same window as before changes nothing.
    func show(_ centre: WheelPicture.Centre?) {
        run(requests.picked(windowID: centre?.windowID, isMinimized: centre?.isMinimized ?? false))
    }

    private func run(_ step: PreviewRequests<CGImage>.Step) {
        requests = step.state
        if let request = step.take { take(request) }
        onSlot(requests.slot)
    }

    // MARK: - Its still taken, the answer

    /// A Task, because ScreenCaptureKit is async and the wheel's calls are not. It runs on the main actor, after the
    /// step that started it, so the keyboard the key tap holds never waits for a still. A second Task answers it with
    /// no picture at the deadline. Both answers go through Core, which takes whichever comes first and ignores the
    /// other, as it ignores any answer after the wheel has closed: an ignored answer changes nothing.
    private func take(_ request: PreviewRequest) {
        guard let stills else { return }
        let started = DispatchTime.now()
        Task {
            let still = await stills.still(of: request.windowID)
            let step = requests.answered(request, with: still.picture)
            // Ignored by Core: the deadline came first, or the wheel has closed.
            let tooLate = step.state == requests ? ", too late" : ""
            log("preview: window \(request.windowID), \(still.logText) in \(Self.milliseconds(since: started)) ms"
                + tooLate)
            run(step)
        }
        Task {
            try? await Task.sleep(for: Self.stillDeadline)
            let step = requests.answered(request, with: nil)
            // The still came back in time, or the wheel has closed: the deadline does not apply.
            guard step.state != requests else { return }
            log("preview: window \(request.windowID), no answer within \(Self.stillDeadline)")
            run(step)
        }
    }

    // MARK: - The list read again after an action key (S7)

    /// A list read again after W, M, Q or H may bring a window that ScreenCaptureKit's list, read once per wheel,
    /// lacks: its still would say `not in ScreenCaptureKit's list` and show the icon. So that list is read again on the
    /// next still (S6 review, decision 45; S7, 2026-12-12).
    func listRefreshed(windowIDs: [CGWindowID]) {
        stills?.forgetList(ifItLacksAnyOf: windowIDs)
    }

    // MARK: - The wheel closes

    /// The stills are let go with the wheel: they hold his windows' contents.
    func wheelClosed() {
        requests = requests.closed()
        stills = nil
        onSlot(requests.slot)
    }

    /// Milliseconds since `start`, one decimal, on the clock that never jumps.
    fileprivate static func milliseconds(since start: DispatchTime) -> String {
        String(format: "%.1f", Double(DispatchTime.now().uptimeNanoseconds - start.uptimeNanoseconds) / 1_000_000)
    }
}

/// ScreenCaptureKit's part of one open wheel (S6, 2026-12-12): the windows it can take a still of, read once, on the
/// wheel's first still (`SCShareableContent`), and one still per request (`SCScreenshotManager`) at the centre slot's
/// size ×2, with the cursor left out. S7 (2026-12-12): read again after an action key whose list brings a window it
/// lacks (← read once per wheel, always).
///
/// Each wheel has its own, so a still that is still being taken when the wheel closes finishes on the old one and can
/// never put an old window list into the next wheel. Core takes one still at a time, so two stills never read the list
/// at once.
@MainActor
private final class WindowStills {
    /// The centre is drawn on a Retina screen: twice the slot's points is as sharp as it gets there, and far less than
    /// a window's full size (the S6 brief's "×2").
    private static let pixelsPerPoint: CGFloat = 2

    private var shareableWindows: [CGWindowID: SCWindow]?

    func still(of windowID: CGWindowID) async -> Still {
        guard let window = await shareableWindow(windowID) else { return .noPicture("not in ScreenCaptureKit's list") }
        // Taken at the window's own shape fitted into the slot, so the card is the window, with no bars beside it.
        let size = WheelGeometry.fitted(window.frame.size, into: CentreView.pictureSlotSize)
        guard size.width >= 1, size.height >= 1 else { return .noPicture("the window has no size") }

        let configuration = SCStreamConfiguration()
        configuration.width = Int((size.width * Self.pixelsPerPoint).rounded())
        configuration.height = Int((size.height * Self.pixelsPerPoint).rounded())
        // Scaled up too, so a window smaller than the slot still fills the still's size.
        configuration.scalesToFit = true
        configuration.showsCursor = false
        // The window alone, not the shadow around it.
        configuration.ignoreShadowsSingleWindow = true
        do {
            let image = try await SCScreenshotManager.captureImage(
                contentFilter: SCContentFilter(desktopIndependentWindow: window), configuration: configuration
            )
            return StillCheck.isBlank(image) ? .noPicture("blank") : .picture(image)
        } catch {
            return .noPicture("ScreenCaptureKit: \(Self.describe(error))")
        }
    }

    private func shareableWindow(_ windowID: CGWindowID) async -> SCWindow? {
        if shareableWindows == nil { shareableWindows = await Self.readShareableWindows() }
        return shareableWindows?[windowID]
    }

    /// The list is read again on the next still when it lacks one of `windowIDs` (S7, 2026-12-12). A first list that
    /// is still being read is left as it is: a window that came within those milliseconds then shows its app's icon.
    func forgetList(ifItLacksAnyOf windowIDs: [CGWindowID]) {
        guard let listed = shareableWindows, windowIDs.contains(where: { listed[$0] == nil }) else { return }
        shareableWindows = nil
        log("preview: the wheel's new list has a window ScreenCaptureKit's list lacks, so that list is read again")
    }

    /// Every window on every desktop, on screen or not, as the wheel lists them (decision 5); without the desktop's
    /// own windows (its picture and icons).
    private static func readShareableWindows() async -> [CGWindowID: SCWindow] {
        let started = DispatchTime.now()
        do {
            let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: false)
            log("preview: ScreenCaptureKit listed \(content.windows.count) windows in "
                + "\(WindowPreview.milliseconds(since: started)) ms")
            return Dictionary(content.windows.map { ($0.windowID, $0) }, uniquingKeysWith: { first, _ in first })
        } catch {
            log("preview: ScreenCaptureKit listed no windows (\(describe(error))), so this wheel shows icons")
            return [:]
        }
    }

    /// An error's domain and code only: its text is macOS's, and nothing here may carry a window's title.
    private static func describe(_ error: Error) -> String {
        let error = error as NSError
        return "\(error.domain) \(error.code)"
    }
}

/// What one still came to: a picture, or none and why (for the log line).
private enum Still {
    case picture(CGImage)
    case noPicture(String)

    var picture: CGImage? {
        if case .picture(let image) = self { return image }
        return nil
    }

    var logText: String {
        switch self {
        case .picture: "a still"
        case .noPicture(let why): "no picture (\(why))"
        }
    }
}
