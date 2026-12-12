import AppKit
import ScreenCaptureKit

/// The pictures on the wheel (decision 66): one still of every window, taken with ScreenCaptureKit when the wheel
/// opens, never a video (decision 10, his answer "still picture"). Core's WindowPictures decides which stills to take
/// and which picture a window shows meanwhile; this class takes the stills and hands every change to the wheel's
/// views. WheelPanel tells it when a wheel opens and when its list may have changed.
///
/// All stills are taken at once (measured 2026-12-12 on 7 windows, on a busy Mac: 130 to 250 ms for all of them, 230 to
/// 310 ms one after the other, and about 45 ms for ScreenCaptureKit's window list before the first one). The last
/// pictures stay in memory for the next wheel. They are never written to disk and never logged: a log line has window
/// ids and times.
///
/// Swift 6 (2026-12-12): everything here but the permission check runs on the main actor. ScreenCaptureKit's async calls
/// are made from it and resume on it, so its objects never cross threads in Roundel's code; the compiler's data-race pass
/// accepts this (checked with `-emit-sil`, which `-typecheck` alone does not run).
///
/// (← S6: one still at a time, of the chosen window, with a deadline, because a still that never came back would have
/// held the next one: `git show 15bcd19:config/roundel/Sources/App/WindowPreview.swift`. Now no still waits for another:
/// one that never comes back leaves its window the picture it had, and the next wheel asks again.)
///
/// The file reads in the order of one wheel: opened, or its list read again · the stills taken · the answers ·
/// ScreenCaptureKit (its window list, one still).
@MainActor
final class WindowPreviews {
    /// A window's picture came, went or changed; WheelPanel hands them all to the wheel's views.
    var onChange: @MainActor (WindowPictures<CGImage>) -> Void = { _ in }
    /// Screen Recording as each wheel found it on opening (S6 review LOW-1, 2026-12-12): Permissions' menu-bar item
    /// follows it, as no notification tells of a grant or a revoke.
    var onScreenRecordingChecked: @MainActor (Bool) -> Void = { _ in }

    private var pictures = WindowPictures<CGImage>()

    // MARK: - A wheel opens, or its list is read again

    /// Without Screen Recording no ScreenCaptureKit call is made, as one could raise macOS's prompt; the wheel shows the
    /// apps' icons (decision 10). Roundel calls this once as it starts, too: then the first wheel has its pictures at
    /// once (decision 68).
    func wheelOpened(over windows: [WindowEntry]) {
        Task {
            let screenRecordingIsGranted = await Self.screenRecordingIsGranted()
            onScreenRecordingChecked(screenRecordingIsGranted)
            run(pictures.opened(on: windows, screenRecordingIsGranted: screenRecordingIsGranted))
        }
    }

    /// Asked off the main thread: macOS takes 5 to 19 ms to answer (measured 2026-12-12), and neither the wheel's first
    /// frame nor the keys wait for that. (← S6: asked as the wheel opened, before its first frame.)
    @concurrent private static func screenRecordingIsGranted() async -> Bool {
        Permission.screenRecording.isGranted
    }

    /// The open wheel shows this list now; only a window it has not taken yet is taken.
    func wheelShows(_ windows: [WindowEntry]) {
        run(pictures.refreshed(with: windows))
    }

    private func run(_ step: WindowPictures<CGImage>.Step) {
        pictures = step.state
        onChange(pictures)
        if !step.take.isEmpty { take(step.take) }
    }

    // MARK: - The stills taken, the answers

    /// A Task, because ScreenCaptureKit is async and the wheel's calls are not: the keyboard the key tap holds never
    /// waits for a still.
    private func take(_ requests: [StillRequest]) {
        let started = DispatchTime.now()
        Task {
            let windows = await Self.shareableWindows()
            let listed = Self.milliseconds(since: started)
            // Empty only when the call failed; that says nothing of the windows.
            if !windows.isEmpty { pictures = pictures.keepingPictures(ofOpen: Set(windows.keys)) }
            let stills = requests.map { request in
                Task {
                    let still = await Self.still(of: request.windowID, from: windows)
                    pictures = pictures.answered(request, with: still)
                    onChange(pictures)
                }
            }
            for still in stills { await still.value }
            // A wheel without this line in the log had a still that never came back.
            log("preview: \(requests.count) stills in \(Self.milliseconds(since: started)) ms, \(listed) ms of it "
                + "ScreenCaptureKit's list of \(windows.count) windows")
        }
    }

    // MARK: - ScreenCaptureKit

    /// Every open window on every desktop, on screen or not, minimized and hidden ones too (measured 2026-12-12: the
    /// window server's whole list, 109 of 109); without the desktop's own windows (its picture and icons).
    private static func shareableWindows() async -> [CGWindowID: SCWindow] {
        do {
            let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: false)
            return Dictionary(content.windows.map { ($0.windowID, $0) }, uniquingKeysWith: { first, _ in first })
        } catch {
            log("preview: ScreenCaptureKit listed no windows (\(describe(error)))")
            return [:]
        }
    }

    /// The centre is drawn on a Retina screen: twice its slot's points is as sharp as it gets there, and far less than a
    /// window's full size (the S6 brief's "×2"). A slice's card is smaller than that slot, so one still serves both.
    private static let pixelsPerPoint: CGFloat = 2

    /// A still of the window, or nil with the reason in the log.
    private static func still(of windowID: CGWindowID, from windows: [CGWindowID: SCWindow]) async -> CGImage? {
        func noPicture(_ why: String) -> CGImage? {
            log("preview: window \(windowID), no picture (\(why))")
            return nil
        }

        guard let window = windows[windowID] else { return noPicture("not in ScreenCaptureKit's list") }
        // Taken at the window's own shape fitted into the slot, so the card is the window, with no bars beside it.
        let size = WheelGeometry.fitted(window.frame.size, into: CentreView.pictureSlotSize)
        guard size.width >= 1, size.height >= 1 else { return noPicture("the window has no size") }

        let configuration = SCStreamConfiguration()
        configuration.width = Int((size.width * pixelsPerPoint).rounded())
        configuration.height = Int((size.height * pixelsPerPoint).rounded())
        // Scaled up too, so a window smaller than the slot still fills the still's size.
        configuration.scalesToFit = true
        configuration.showsCursor = false
        // The window alone, not the shadow around it.
        configuration.ignoreShadowsSingleWindow = true
        do {
            let still = try await SCScreenshotManager.captureImage(
                contentFilter: SCContentFilter(desktopIndependentWindow: window), configuration: configuration
            )
            return StillCheck.isBlank(still) ? noPicture("blank") : still
        } catch {
            return noPicture("ScreenCaptureKit: \(describe(error))")
        }
    }

    /// An error's domain and code only: its text is macOS's, and nothing here may carry a window's title.
    private static func describe(_ error: Error) -> String {
        let error = error as NSError
        return "\(error.domain) \(error.code)"
    }

    /// Milliseconds since `start`, one decimal, on the clock that never jumps.
    private static func milliseconds(since start: DispatchTime) -> String {
        String(format: "%.1f", Double(DispatchTime.now().uptimeNanoseconds - start.uptimeNanoseconds) / 1_000_000)
    }
}
