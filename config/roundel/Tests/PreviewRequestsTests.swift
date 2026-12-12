import CoreGraphics
import Testing

// The picture in the wheel's centre (S6; decision 10, his answer "still picture"): which still the app takes and what
// the centre shows meanwhile. Pictures here are strings; the app's are CGImages.

/// A wheel opened with Screen Recording granted (or not).
private func openedWheel(screenRecording: Bool = true) -> PreviewRequests<String> {
    PreviewRequests<String>().opened(screenRecordingIsGranted: screenRecording)
}

/// A wheel whose centre shows the still of `windowID`, which came back as "window <id>".
private func wheelShowing(_ windowID: CGWindowID) throws -> PreviewRequests<String> {
    let picked = openedWheel().picked(windowID: windowID, isMinimized: false)
    return picked.state.answered(try #require(picked.take), with: "window \(windowID)").state
}

@Suite struct TakingAStill {
    @Test func aPickTakesAStillOfTheChosenWindow() {
        let step = openedWheel().picked(windowID: 10, isMinimized: false)

        #expect(step.take?.windowID == 10)
        // Nothing has come back yet, and there was no picture before: the icon.
        #expect(step.state.slot == .icon)
    }

    @Test func theStillShowsWhenItComesBack() throws {
        let picked = openedWheel().picked(windowID: 10, isMinimized: false)

        let answered = picked.state.answered(try #require(picked.take), with: "window 10")

        #expect(answered.state.slot == .picture("window 10"))
        #expect(answered.take == nil)
    }
}

@Suite struct NoFlicker {
    @Test func theLastPictureStaysUntilTheNewOneComesBack() throws {
        let picked = try wheelShowing(10).picked(windowID: 20, isMinimized: false)
        let request = try #require(picked.take)

        // Between the pick and its still: window 10's picture, never the icon for a moment.
        #expect(picked.state.slot == .picture("window 10"))
        #expect(picked.state.answered(request, with: "window 20").state.slot == .picture("window 20"))
    }

    @Test func twoPicksFastKeepTheOldPictureBetweenTheAnswersAndTheLastAnswerWins() throws {
        let first = try wheelShowing(10).picked(windowID: 20, isMinimized: false)
        let second = first.state.picked(windowID: 30, isMinimized: false)
        // One still at a time: window 30's waits for window 20's.
        #expect(second.take == nil)
        #expect(second.state.slot == .picture("window 10"))

        // Window 20's still comes back after the pick moved on: it is not shown, and window 30's is taken now.
        let firstAnswer = second.state.answered(try #require(first.take), with: "window 20")
        #expect(firstAnswer.state.slot == .picture("window 10"))
        let lastRequest = try #require(firstAnswer.take)
        #expect(lastRequest.windowID == 30)

        let lastAnswer = firstAnswer.state.answered(lastRequest, with: "window 30")
        #expect(lastAnswer.state.slot == .picture("window 30"))
    }
}

/// Tab cycling fast takes no still per slice it passes: one still is out at a time, and when it comes back only the
/// window chosen by then is taken (S6, 2026-12-12: the debounce, with no timer).
@Suite struct OneStillAtATime {
    @Test func slicesPassedWhileAStillIsOutAreNotTakenOnlyTheLastPick() throws {
        let first = try wheelShowing(10).picked(windowID: 20, isMinimized: false)
        let passing = first.state.picked(windowID: 30, isMinimized: false).state
            .picked(windowID: 40, isMinimized: false).state
            .picked(windowID: 50, isMinimized: false)
        #expect(passing.take == nil)

        let answered = passing.state.answered(try #require(first.take), with: "window 20")

        #expect(answered.take?.windowID == 50)
    }

    @Test func pickingBackTheWindowWhoseStillIsOutTakesNoOther() throws {
        let first = try wheelShowing(10).picked(windowID: 20, isMinimized: false)
        let back = first.state.picked(windowID: 30, isMinimized: false).state.picked(windowID: 20, isMinimized: false)
        #expect(back.take == nil)

        let answered = back.state.answered(try #require(first.take), with: "window 20")

        #expect(answered.state.slot == .picture("window 20"))
        // Window 30 was passed over: nothing more to take.
        #expect(answered.take == nil)
    }
}

@Suite struct LateAnswers {
    @Test func anAnswerAfterTheWheelClosedIsIgnored() throws {
        let picked = openedWheel().picked(windowID: 10, isMinimized: false)
        let closed = picked.state.closed()

        let late = closed.answered(try #require(picked.take), with: "window 10")

        #expect(late.state.slot == .icon)
        #expect(late.take == nil)
    }

    @Test func anOlderAnswerFromAnEarlierWheelIsIgnoredAndTheNewOneWins() throws {
        let firstWheel = openedWheel().picked(windowID: 10, isMinimized: false)
        let secondWheel = firstWheel.state.closed().opened(screenRecordingIsGranted: true)
            .picked(windowID: 20, isMinimized: false)
        let older = try #require(firstWheel.take)
        let newer = try #require(secondWheel.take)
        // Every still has its own id, over every wheel.
        #expect(older.id != newer.id)

        let lateOlder = secondWheel.state.answered(older, with: "window 10")
        #expect(lateOlder.state.slot == .icon)
        #expect(lateOlder.take == nil)

        #expect(lateOlder.state.answered(newer, with: "window 20").state.slot == .picture("window 20"))
    }

    @Test func aNewWheelStartsWithTheIconAndTakesItsStillsAfresh() throws {
        // The windows may have changed since: a still lives as long as its wheel.
        let reopened = try wheelShowing(10).closed().opened(screenRecordingIsGranted: true)
        #expect(reopened.slot == .icon)

        #expect(reopened.picked(windowID: 10, isMinimized: false).take?.windowID == 10)
    }

    @Test func aStillAnsweredAfterItsDeadlineIsIgnored() throws {
        // S6 review MEDIUM-1 (2026-12-12): the app answers a still that has not come back in time with no picture
        // (WindowPreview's deadline), so the wheel goes on. The real answer, if it comes, is the second for its
        // request.
        let picked = openedWheel().picked(windowID: 20, isMinimized: false)
        let stillOf20 = try #require(picked.take)
        let waiting = picked.state.picked(windowID: 30, isMinimized: false)
        #expect(waiting.take == nil)

        let deadline = waiting.state.answered(stillOf20, with: nil)
        #expect(deadline.take?.windowID == 30)

        let late = deadline.state.answered(stillOf20, with: "window 20")
        #expect(late.state == deadline.state)
        // The next wanted still was taken once: the late answer takes no second one.
        #expect(late.take == nil)
    }
}

@Suite struct TheOpenWheelKeepsItsStills {
    @Test func aWindowPickedAgainShowsItsStillAtOnceAndTakesNoOther() throws {
        let picked = try wheelShowing(10).picked(windowID: 20, isMinimized: false)
        let backAtTwenty = picked.state.answered(try #require(picked.take), with: "window 20").state

        let step = backAtTwenty.picked(windowID: 10, isMinimized: false)

        #expect(step.take == nil)
        #expect(step.state.slot == .picture("window 10"))
    }

    @Test func aStillThatCameBackAfterThePickMovedOnShowsWhenItsWindowIsPickedAgain() throws {
        // Window 20's still came back while window 30 was chosen: not shown then, kept for the open wheel.
        let first = try wheelShowing(10).picked(windowID: 20, isMinimized: false)
        let second = first.state.picked(windowID: 30, isMinimized: false)
        let late = second.state.answered(try #require(first.take), with: "window 20")

        let step = late.state.picked(windowID: 20, isMinimized: false)

        #expect(step.state.slot == .picture("window 20"))
        // Window 30's still is out (taken when window 20's came back); window 20 needs none.
        #expect(step.take == nil)
    }

    @Test func aWindowWhoseStillCameBackBlankShowsTheIconAgainAndIsNotTakenTwice() throws {
        let picked = try wheelShowing(10).picked(windowID: 20, isMinimized: false)
        let blank = picked.state.answered(try #require(picked.take), with: nil).state

        let step = blank.picked(windowID: 10, isMinimized: false).state.picked(windowID: 20, isMinimized: false)

        #expect(step.take == nil)
        #expect(step.state.slot == .icon)
    }
}

@Suite struct NoPictureAtAll {
    @Test func withoutScreenRecordingAPickShowsTheIconAndTakesNoStill() {
        // Decision 10. And no ScreenCaptureKit call at all: one could raise macOS's permission prompt.
        let step = openedWheel(screenRecording: false).picked(windowID: 10, isMinimized: false)

        #expect(step.take == nil)
        #expect(step.state.slot == .icon)
    }

    @Test func aMinimizedWindowShowsTheIconAndTakesNoStill() {
        // Decision 10: a window in the Dock has no picture to take.
        let step = openedWheel().picked(windowID: 10, isMinimized: true)

        #expect(step.take == nil)
        #expect(step.state.slot == .icon)
    }

    @Test func choosingAMinimizedWindowAfterAPictureShowsTheIconAtOnce() throws {
        // Its picture never comes, so window 10's would stay under the minimized window's name for good.
        let step = try wheelShowing(10).picked(windowID: 20, isMinimized: true)

        #expect(step.take == nil)
        #expect(step.state.slot == .icon)
    }

    @Test func choosingAnAppWithoutWindowsAfterAPictureShowsTheIconAtOnce() throws {
        let step = try wheelShowing(10).picked(windowID: nil, isMinimized: false)

        #expect(step.take == nil)
        #expect(step.state.slot == .icon)
    }

    @Test func aBlankOrFailedStillShowsTheIcon() throws {
        // A window on another desktop or of a hidden app may come back blank, or not at all (the live gate says
        // which): the icon then, not window 10's picture under window 20's name.
        let picked = try wheelShowing(10).picked(windowID: 20, isMinimized: false)

        let answered = picked.state.answered(try #require(picked.take), with: nil)

        #expect(answered.state.slot == .icon)
        #expect(answered.take == nil)
    }
}
