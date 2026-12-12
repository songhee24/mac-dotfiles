import CoreGraphics
import Testing

// The picture of each window on the wheel (decision 66; his pick of 2026-12-12: a small picture in every slice): which
// stills the app takes, and which picture a window shows meanwhile. Pictures here are strings; the app's are CGImages.
// (← S6: one picture, the chosen window's, in the centre: `git show 15bcd19:config/roundel/Tests/PreviewRequestsTests.swift`.)

private typealias Pictures = WindowPictures<String>

/// A wheel that opens over `windows`, after the wheels `pictures` comes from.
private func open(
    _ windows: [WindowEntry], after pictures: Pictures = Pictures(), screenRecording: Bool = true
) -> Pictures.Step {
    pictures.opened(on: windows, screenRecordingIsGranted: screenRecording)
}

/// A wheel over `windows` whose stills have all come back, each as "<name> of <window id>".
private func openWithPictures(_ windows: [WindowEntry], named name: String = "picture") -> Pictures {
    let opened = open(windows)
    return opened.take.reduce(opened.state) { pictures, request in
        pictures.answered(request, with: "\(name) of \(request.windowID)")
    }
}

@Suite struct TheStillsAWheelTakes {
    @Test func aWheelThatOpensTakesOneStillOfEveryWindowAtOnce() {
        // 13 windows: the second page's too, so flipping to it finds its pictures.
        #expect(open(windows(13)).take.map(\.windowID) == Array(1...13))
    }

    @Test func aMinimizedWindowAndAnAppWithoutWindowsHaveNoStillToTake() {
        let list = [window(10), window(11, minimized: true), appWithoutWindows("Notes", pid: 900)]

        #expect(open(list).take.map(\.windowID) == [10])
    }

    @Test func withoutScreenRecordingNoStillIsTaken() {
        // Decision 10. And no ScreenCaptureKit call at all: one could raise macOS's permission prompt.
        let opened = open(windows(3), screenRecording: false)

        #expect(opened.take.isEmpty)
        #expect(opened.state.refreshed(with: windows(4)).take.isEmpty)
    }
}

@Suite struct TheListReadAgain {
    @Test func onlyAWindowTheWheelHasNotTakenYetIsTaken() {
        // After W, M, Q or H the list may bring a window: its still is taken, no other one again.
        let opened = open([window(10), window(11)])

        #expect(opened.state.refreshed(with: [window(10), window(11), window(12)]).take.map(\.windowID) == [12])
    }

    @Test func aWindowBackFromTheDockIsTaken() {
        let opened = open([window(10), window(11, minimized: true)])

        #expect(opened.state.refreshed(with: [window(10), window(11)]).take.map(\.windowID) == [11])
    }

    @Test func aWindowTakenAfterTheListWasReadAgainIsNotTakenTwice() {
        let refreshed = open([window(10)]).state.refreshed(with: [window(10), window(11)])

        #expect(refreshed.state.refreshed(with: [window(10), window(11)]).take.isEmpty)
    }

    @Test func theSameHoldsAfterTheStillsHaveComeBack() {
        let answered = openWithPictures(windows(3))

        #expect(answered.refreshed(with: windows(3)).take.isEmpty)
        #expect(answered.refreshed(with: windows(4)).take.map(\.windowID) == [4])
    }
}

@Suite struct ThePictureAWindowShows {
    @Test func aWindowHasNoPictureUntilItsStillComesBack() throws {
        let opened = open([window(10), window(11)])
        #expect(opened.state.picture(of: 10) == nil)

        let answered = opened.state.answered(try #require(opened.take.first), with: "picture of 10")

        #expect(answered.picture(of: 10) == "picture of 10")
        #expect(answered.picture(of: 11) == nil)
    }

    @Test func anAppWithoutWindowsHasNoPicture() {
        #expect(openWithPictures(windows(2)).picture(of: nil) == nil)
    }

    @Test func theNextWheelShowsTheLastPicturesAtOnceAndTakesNewOnes() throws {
        // No flicker: the last picture stays until the new one is here, and is replaced in place.
        let next = open([window(10)], after: openWithPictures([window(10)], named: "old picture"))
        #expect(next.state.picture(of: 10) == "old picture of 10")

        let answered = next.state.answered(try #require(next.take.first), with: "new picture of 10")

        #expect(answered.picture(of: 10) == "new picture of 10")
    }

    @Test func aBlankOrFailedStillKeepsTheLastPicture() throws {
        let next = open([window(10)], after: openWithPictures([window(10)]))

        let failed = next.state.answered(try #require(next.take.first), with: nil)

        #expect(failed.picture(of: 10) == "picture of 10")
    }

    @Test func aMinimizedWindowShowsThePictureItHadBefore() {
        let next = open([window(10, minimized: true)], after: openWithPictures([window(10)]))

        #expect(next.state.picture(of: 10) == "picture of 10")
    }

    @Test func anOlderStillThatComesBackLastNeverReplacesTheNewerOne() throws {
        // Two wheels in a row, and the first one's still is the slow one.
        let first = open([window(10)])
        let second = open([window(10)], after: first.state)
        let older = try #require(first.take.first)
        let newer = try #require(second.take.first)

        let newerThenOlder = second.state.answered(newer, with: "newer").answered(older, with: "older")

        #expect(newerThenOlder.picture(of: 10) == "newer")
    }

    @Test func aStillOfTheLastWheelShowsUntilTheNewWheelsOwnComesBack() throws {
        // A quick Command+Tab closes its wheel before its stills are back: they are not lost.
        let first = open([window(10)])
        let second = open([window(10)], after: first.state)

        let late = second.state.answered(try #require(first.take.first), with: "of the first wheel")
        #expect(late.picture(of: 10) == "of the first wheel")

        let own = late.answered(try #require(second.take.first), with: "of the second wheel")
        #expect(own.picture(of: 10) == "of the second wheel")
    }
}

@Suite struct PicturesLetGo {
    @Test func aClosedWindowsPictureIsLetGo() {
        let windowTenClosed = openWithPictures([window(10), window(11)]).keepingPictures(ofOpen: [11, 12])

        #expect(windowTenClosed.picture(of: 10) == nil)
        #expect(windowTenClosed.picture(of: 11) == "picture of 11")
    }

    @Test func lettingPicturesGoLeavesTheWheelsOwnStillsAlone() throws {
        // The app does it while the wheel's stills are still out (WindowPreviews.take).
        let opened = open([window(10)])
        let letGo = opened.state.keepingPictures(ofOpen: [10])

        #expect(letGo.answered(try #require(opened.take.first), with: "picture of 10").picture(of: 10) == "picture of 10")
        #expect(letGo.refreshed(with: [window(10), window(11)]).take == [StillRequest(id: 2, windowID: 11)])
    }

    @Test func aWindowThatOneListLackedKeepsItsPicture() {
        // Found live, 2026-12-12 (decision 68): a list read while macOS slid to another desktop lacked four windows, and
        // the next wheel opened without their pictures.
        let shown = openWithPictures([window(10), window(11)])
        let listLackedIt = open([window(11)], after: shown).state

        #expect(open([window(10), window(11)], after: listLackedIt).state.picture(of: 10) == "picture of 10")
    }

    @Test func takingScreenRecordingAwayLetsEveryPictureGo() {
        let shown = openWithPictures(windows(2))

        let revoked = open(windows(2), after: shown, screenRecording: false)

        #expect(revoked.state.picture(of: 1) == nil)
        #expect(revoked.state.picture(of: 2) == nil)
    }

    @Test func aStillThatComesBackAfterScreenRecordingWasTakenAwayIsNotKept() throws {
        let opened = open([window(10)])
        let revoked = open([window(10)], after: opened.state, screenRecording: false)

        let late = revoked.state.answered(try #require(opened.take.first), with: "picture of 10")

        #expect(late.picture(of: 10) == nil)
    }
}
