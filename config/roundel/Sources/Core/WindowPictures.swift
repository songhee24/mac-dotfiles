import CoreGraphics

// The picture of each window on the wheel (decision 66; his pick of 2026-12-12: a small picture in every slice), as
// pure values: which stills the app must take, and which picture a window shows meanwhile. Nothing here takes a
// picture: the app does, with ScreenCaptureKit (WindowPreviews), and its views draw them (SliceView, CentreView).
// (← S6: one picture, the chosen window's, taken at its pick and let go when the wheel closed:
// `git show 15bcd19:config/roundel/Sources/Core/PreviewRequests.swift`.)

/// One still the app must take, of `windowID`; the app hands this same request back with the answer.
struct StillRequest: Equatable {
    /// Counts up over every wheel, so of two stills of one window the newer is known.
    let id: Int
    let windowID: CGWindowID
}

/// The rules:
///   1. A wheel that opens takes one still of every window on its list, all at once. A list read again takes the
///      windows this wheel has not taken yet. A minimized window has none to take, nor has an app without windows.
///   2. A still that comes back is its window's picture, unless a newer one is there already. A blank or failed one
///      changes nothing.
///   3. Pictures are kept from wheel to wheel, so the next wheel shows the last ones at once and its own stills replace
///      them in place (the global no-flicker rule). A window without one shows its app's icon.
///   4. A wheel that opens lets go the pictures of windows that are gone (an app may keep a closed one, hidden), and
///      every picture when Screen Recording is not granted. Without it no still is taken either: a ScreenCaptureKit
///      call could raise macOS's prompt (decision 10).
///      (← Let go when its window was off the wheel's list, so one list without it cost a window its picture.)
///
/// Each call returns a new value; the old one stays as it was.
struct WindowPictures<Picture> {
    /// What a call gives back: the new value, and the stills the app must take now.
    typealias Step = (state: WindowPictures, take: [StillRequest])

    private struct Kept {
        let requestID: Int
        let picture: Picture
    }

    private let kept: [CGWindowID: Kept]
    /// Whether the last wheel takes stills: Screen Recording was granted when it opened.
    private let canTakeStills: Bool
    /// The windows the last wheel has taken a still of, or is taking one of.
    private let taken: Set<CGWindowID>
    /// The last request's id, kept from wheel to wheel.
    private let lastID: Int

    /// Before the first wheel: no pictures.
    init() {
        self.init(kept: [:], canTakeStills: false, taken: [], lastID: 0)
    }

    private init(kept: [CGWindowID: Kept], canTakeStills: Bool, taken: Set<CGWindowID>, lastID: Int) {
        self.kept = kept
        self.canTakeStills = canTakeStills
        self.taken = taken
        self.lastID = lastID
    }

    /// The window's picture; nil when its app's icon must stand in for it. `windowID` is nil for an app without windows.
    func picture(of windowID: CGWindowID?) -> Picture? {
        windowID.flatMap { kept[$0]?.picture }
    }

    /// A wheel opens over `windows`, the whole list: the second page's windows too, so flipping to it finds its
    /// pictures.
    func opened(on windows: [WindowEntry], screenRecordingIsGranted: Bool) -> Step {
        WindowPictures(
            kept: screenRecordingIsGranted ? kept : [:], canTakeStills: screenRecordingIsGranted, taken: [], lastID: lastID
        ).refreshed(with: windows)
    }

    /// The open wheel's list was read again (after an action key), or is its first.
    func refreshed(with windows: [WindowEntry]) -> Step {
        let toTake = canTakeStills
            ? windows.filter { !$0.isMinimized }.compactMap(\.windowID).filter { !taken.contains($0) }
            : []
        let requests = toTake.enumerated().map { StillRequest(id: lastID + 1 + $0.offset, windowID: $0.element) }
        return (
            WindowPictures(
                kept: kept, canTakeStills: canTakeStills, taken: taken.union(toTake), lastID: lastID + requests.count
            ),
            requests
        )
    }

    /// These windows are open now, on the wheel's list or not: the pictures of all others are let go.
    func keepingPictures(ofOpen windowIDs: Set<CGWindowID>) -> WindowPictures {
        WindowPictures(
            kept: kept.filter { windowIDs.contains($0.key) }, canTakeStills: canTakeStills, taken: taken, lastID: lastID
        )
    }

    /// A still came back, in its own wheel or after it closed: `picture` is nil when it failed or showed nothing
    /// (StillCheck).
    func answered(_ request: StillRequest, with picture: Picture?) -> WindowPictures {
        guard canTakeStills, let picture, request.id > kept[request.windowID]?.requestID ?? 0 else { return self }
        let answer = Kept(requestID: request.id, picture: picture)
        return WindowPictures(
            kept: kept.merging([request.windowID: answer]) { _, new in new }, canTakeStills: canTakeStills,
            taken: taken, lastID: lastID
        )
    }
}
