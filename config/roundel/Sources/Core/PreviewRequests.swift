import CoreGraphics

// The picture in the wheel's centre (S6, 2026-12-12; decision 10, his answer "still picture"), as pure values: which
// still of which window the app must take, and what the centre shows meanwhile. Nothing here reads a clock or takes a
// picture: the app takes the stills with ScreenCaptureKit (WindowPreview) and draws the slot (CentreView).
//
// The file reads in the order of one open wheel: what the slot shows · a request · the state · opened · a pick (and
// the still it takes) · an answer · closed.

/// What the picture slot in the wheel's centre shows.
enum PreviewSlot<Picture: Equatable>: Equatable {
    /// The chosen app's icon: the window can have no picture, none has come back yet, or its still showed nothing.
    case icon
    /// A still of a window: the chosen one's, or, until that one comes back, the one shown before it (no flicker).
    case picture(Picture)
}

/// One still the app must take, of `windowID`; the app hands this same request back with the answer.
struct PreviewRequest: Equatable {
    /// Counts up over every wheel, so an answer from an earlier wheel never passes for one of this wheel's.
    let id: Int
    let windowID: CGWindowID
}

/// The rules, in the order they apply to a pick:
///   1. No picture at all → the app's icon at once, and no still: Screen Recording was not granted when the wheel
///      opened (no ScreenCaptureKit call then, as one could raise macOS's prompt), the window is minimized, or the app
///      has no windows (decision 10).
///   2. A still of the window came back earlier in this open wheel → it shows at once; none is taken again.
///   3. Else a still is taken, one at a time: a pick made while one is out waits for it, and when it comes back only
///      the window chosen by then is taken. So Tab cycling fast takes no still per slice it passes: the debounce, with
///      no timer (S6, 2026-12-12).
///   Meanwhile the last picture stays (the global no-flicker rule); with none yet, the icon.
/// An answer counts only when it is for the still that is out; a late one from an earlier wheel is ignored. It is kept
/// for its window for the rest of the wheel and shows when that window is the one wanted; one that came back after the
/// pick moved on is not shown (← the brief: "answers for a slice no longer chosen dropped"; kept, they spare a second
/// still when the pick comes back to that window). A blank or failed still is no picture: the icon.
///
/// Each call returns a new value; the old one stays as it was.
struct PreviewRequests<Picture: Equatable>: Equatable {
    /// What a call gives back: the new value, and the still the app must take now, if any.
    typealias Step = (state: PreviewRequests, take: PreviewRequest?)

    /// What the centre shows now.
    let slot: PreviewSlot<Picture>
    /// Whether this wheel takes stills: Screen Recording was granted when it opened.
    private let canTakeStills: Bool
    /// The window whose picture the slot is for; nil when the chosen window can have none (the icon).
    private let wanted: CGWindowID?
    /// The still being taken; one at a time.
    private let out: PreviewRequest?
    /// What came back in this wheel, per window: its picture, or the icon for a blank or failed still.
    private let answers: [CGWindowID: PreviewSlot<Picture>]
    /// The last request's id, kept from wheel to wheel.
    private let lastID: Int

    /// Before the first wheel: nothing taken, the icon.
    init() {
        self.init(slot: .icon, canTakeStills: false, wanted: nil, out: nil, answers: [:], lastID: 0)
    }

    private init(
        slot: PreviewSlot<Picture>, canTakeStills: Bool, wanted: CGWindowID?, out: PreviewRequest?,
        answers: [CGWindowID: PreviewSlot<Picture>], lastID: Int
    ) {
        self.slot = slot
        self.canTakeStills = canTakeStills
        self.wanted = wanted
        self.out = out
        self.answers = answers
        self.lastID = lastID
    }

    // MARK: - A wheel opens

    /// Nothing taken yet, so the icon until a still comes back: a still lives only as long as its wheel, since the
    /// windows change between two ⌘Tabs. The ids go on from the last wheel's.
    func opened(screenRecordingIsGranted: Bool) -> PreviewRequests {
        PreviewRequests(
            slot: .icon, canTakeStills: screenRecordingIsGranted, wanted: nil, out: nil, answers: [:], lastID: lastID
        )
    }

    // MARK: - A pick

    /// The chosen window changed (or the wheel opened on it). `windowID` is nil for an app without windows.
    func picked(windowID: CGWindowID?, isMinimized: Bool) -> Step {
        // Rule 1. A still already out stays out: its answer is still kept for its window.
        guard canTakeStills, !isMinimized, let windowID else {
            return (
                PreviewRequests(
                    slot: .icon, canTakeStills: canTakeStills, wanted: nil, out: out, answers: answers, lastID: lastID
                ),
                nil
            )
        }
        // Rule 2, else rule 3 with the last picture kept.
        return PreviewRequests(
            slot: answers[windowID] ?? slot, canTakeStills: canTakeStills, wanted: windowID, out: out,
            answers: answers, lastID: lastID
        ).takingWanted()
    }

    /// Rule 3: takes the wanted window's still when none is out and none has come back for it.
    private func takingWanted() -> Step {
        guard let wanted, out == nil, answers[wanted] == nil else { return (self, nil) }
        let request = PreviewRequest(id: lastID + 1, windowID: wanted)
        return (
            PreviewRequests(
                slot: slot, canTakeStills: canTakeStills, wanted: wanted, out: request, answers: answers,
                lastID: request.id
            ),
            request
        )
    }

    // MARK: - An answer

    /// A still came back: `picture` is nil when it failed or showed nothing (StillCheck). Then the window chosen
    /// meanwhile, if any, is taken.
    func answered(_ request: PreviewRequest, with picture: Picture?) -> Step {
        guard request == out else { return (self, nil) }
        let answer = picture.map(PreviewSlot.picture) ?? .icon
        return PreviewRequests(
            slot: request.windowID == wanted ? answer : slot, canTakeStills: canTakeStills, wanted: wanted, out: nil,
            answers: answers.merging([request.windowID: answer]) { _, new in new }, lastID: lastID
        ).takingWanted()
    }

    // MARK: - The wheel closes

    /// Its stills are let go (they hold his windows' contents), and an answer still out will be ignored.
    func closed() -> PreviewRequests {
        opened(screenRecordingIsGranted: false)
    }
}
