import CoreGraphics
import Testing

// What the open wheel shows (WheelPicture), worked by hand from the look spec (prototype/roundel-prototype.html,
// variant A2, `wheelA2()`): the page of the chosen window with one slice per window on it, the numbers counted over the
// whole list, a badge when the app has more than one window, the centre's title cut at 30 characters, a dot per page.

/// The open wheel over `list` with the window at `chosen` chosen.
private func wheel(_ list: [WindowEntry], chosen: Int?) -> OpenWheel {
    OpenWheel(windows: list, chosenIndex: chosen, restingMouse: nil)
}

@Suite struct ThePageOnTheWheel {
    @Test func thirteenWindowsWithTheThirteenthChosenShowPageTwoWithOneSliceAndTheSecondDotLit() {
        let picture = WheelPicture(of: wheel(windows(13), chosen: 12))

        #expect(picture.slices.count == 1)
        #expect(picture.chosenSlice == 0)
        #expect(picture.pageDots == [false, true])
    }

    @Test func twelveWindowsFitOnOnePageWhichShowsNoDots() {
        let picture = WheelPicture(of: wheel(windows(12), chosen: 1))

        #expect(picture.slices.map(\.number) == Array(1...12))
        #expect(picture.chosenSlice == 1)
        #expect(picture.pageDots.isEmpty)
    }

    @Test func anEmptyWheelShowsNoSlicesNoCentreAndNoDots() {
        // The view then draws the bare ring.
        let picture = WheelPicture(of: wheel([], chosen: nil))

        #expect(picture.slices.isEmpty)
        #expect(picture.chosenSlice == nil)
        #expect(picture.centre == nil)
        #expect(picture.pageDots.isEmpty)
    }

    @Test func numbersGoOnAcrossPagesSoTheSecondPageStartsAtThirteen() {
        let picture = WheelPicture(of: wheel(windows(14), chosen: 13))

        #expect(picture.slices.map(\.number) == [13, 14])
    }

    @Test func fourSlicesAreQuartersFromTheTopClockwise() {
        let picture = WheelPicture(of: wheel(windows(4), chosen: 1))

        #expect(picture.slices.map(\.angles) == [
            SliceAngles(start: -45, centre: 0, end: 45),
            SliceAngles(start: 45, centre: 90, end: 135),
            SliceAngles(start: 135, centre: 180, end: 225),
            SliceAngles(start: 225, centre: 270, end: 315),
        ])
    }

    @Test func theOneSliceOfAPageIsTheWholeRing() {
        // The slice count follows the page's windows, not the whole list (WheelGeometry's note).
        let picture = WheelPicture(of: wheel(windows(13), chosen: 12))

        #expect(picture.slices.map(\.angles) == [SliceAngles(start: -180, centre: 0, end: 180)])
    }

    @Test func fourSlicesHaveADividerAfterEachSlice() {
        let picture = WheelPicture(of: wheel(windows(4), chosen: 1))

        #expect(picture.dividers == [45, 135, 225, 315])
    }

    @Test func theOneSliceOfAPageHasNoDivider() {
        // 2026-12-12 (S5 review MEDIUM-1): a lone slice has no neighbour, so a line at its end would split nothing.
        let picture = WheelPicture(of: wheel(windows(13), chosen: 12))

        #expect(picture.dividers.isEmpty)
    }
}

/// Each slice and the centre show the picture of their own window (decision 66).
@Suite struct TheWindowOfAPicture {
    @Test func eachSliceCarriesItsOwnWindow() {
        // Page 2 of 14 windows: the 13th and the 14th, not the first two.
        let picture = WheelPicture(of: wheel(windows(14), chosen: 13))

        #expect(picture.slices.map(\.windowID) == [13, 14])
        #expect(picture.centre?.windowID == 14)
    }

    @Test func anAppWithoutWindowsHasNoneInItsSlice() {
        let picture = WheelPicture(of: wheel([window(10), appWithoutWindows("Notes", pid: 900)], chosen: 0))

        #expect(picture.slices.map(\.windowID) == [10, nil])
    }
}

@Suite struct TheSlicesBadges {
    @Test func aSliceHasABadgeOnlyWhenItsAppHasMoreThanOneWindow() {
        let list = [
            window(10, app: "Google Chrome", pid: 500),
            window(20, app: "Telegram", pid: 600),
            window(11, app: "Google Chrome", pid: 500),
        ]

        let picture = WheelPicture(of: wheel(list, chosen: 1))

        #expect(picture.slices.map(\.badge) == ["1/2", nil, "2/2"])
    }

    @Test func aBadgeCountsTheAppsWindowsOnEveryPage() {
        // Chrome's first window is on page 1 and its second alone on page 2: page 2 still shows "2/2".
        let others = (2...12).map { window(CGWindowID($0), app: "App \($0)", pid: pid_t(100 + $0)) }
        let list = [window(1, app: "Google Chrome", pid: 500)] + others + [window(13, app: "Google Chrome", pid: 500)]

        let picture = WheelPicture(of: wheel(list, chosen: 12))

        #expect(picture.slices.map(\.badge) == ["2/2"])
    }
}

@Suite struct TheCentre {
    @Test func theCentreShowsTheChosenWindowsAppAndTitle() {
        let list = [
            window(10, app: "Ghostty", pid: 700, title: "mac-dotfiles — zsh"),
            window(11, app: "Ghostty", pid: 700, title: "notes — claude"),
        ]

        let picture = WheelPicture(of: wheel(list, chosen: 1))

        #expect(picture.centre == WheelPicture.Centre(
            pid: 700, appName: "Ghostty", title: "notes — claude", windowID: 11
        ))
    }

    @Test func anAppWithoutWindowsInTheCentreHasNoWindowToPicture() {
        let picture = WheelPicture(of: wheel([appWithoutWindows("Notes", pid: 900)], chosen: 0))

        #expect(picture.centre?.pid == 900)
        #expect(picture.centre?.windowID == nil)
    }

    @Test func aThirtyOneCharacterTitleIsCutToTwentyNineAndAnEllipsis() {
        let title = "abcdefghijklmnopqrstuvwxyz12345"
        #expect(title.count == 31)

        let picture = WheelPicture(of: wheel([window(1, title: title)], chosen: 0))

        #expect(picture.centre?.title == "abcdefghijklmnopqrstuvwxyz123…")
    }

    @Test func aThirtyCharacterTitleStaysWhole() {
        let title = "abcdefghijklmnopqrstuvwxyz1234"

        let picture = WheelPicture(of: wheel([window(1, title: title)], chosen: 0))

        #expect(picture.centre?.title == title)
    }

    @Test func theCutCountsCharactersAsAReaderSeesThem() {
        // A flag is one character but four UTF-16 units: counted the prototype's way it would be cut in half.
        let flag = "🇰🇬"
        let thirty = String(repeating: "a", count: 28) + flag + "b"
        let thirtyOne = String(repeating: "a", count: 28) + flag + "bb"

        let whole = WheelPicture(of: wheel([window(1, title: thirty)], chosen: 0))
        let cut = WheelPicture(of: wheel([window(1, title: thirtyOne)], chosen: 0))

        #expect(whole.centre?.title == thirty)
        #expect(cut.centre?.title == String(repeating: "a", count: 28) + flag + "…")
    }
}
