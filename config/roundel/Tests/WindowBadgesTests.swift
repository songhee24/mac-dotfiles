import CoreGraphics
import Testing

// The small "n/m" mark on a slice (the prototype's `w.nth + "/" + w.of`): it tells windows of one app apart.

@Suite struct BadgesOfTheSlices {
    @Test func twoChromeWindowsGetOneOfTwoAndTwoOfTwoAndALoneTelegramWindowNone() {
        let listed = [
            window(10, app: "Google Chrome", pid: 500),
            window(20, app: "Telegram", pid: 600),
            window(11, app: "Google Chrome", pid: 500),
        ]

        #expect(WindowBadges.badges(for: listed) == ["1/2", nil, "2/2"])
    }

    @Test func aWindowKeepsItsNumberWhenTheRecentOrderChanges() {
        // The number follows the window id (older window = lower id = lower number), not the place in the list.
        let listed = [
            window(11, app: "Google Chrome", pid: 500),
            window(12, app: "Google Chrome", pid: 500),
            window(10, app: "Google Chrome", pid: 500),
        ]

        #expect(WindowBadges.badges(for: listed) == ["2/3", "3/3", "1/3"])
    }

    @Test func twoAppsWithTheSameNameAreCountedApart() {
        let listed = [window(1, app: "Ghostty", pid: 700), window(2, app: "Ghostty", pid: 701)]

        #expect(WindowBadges.badges(for: listed) == [nil, nil])
    }

    @Test func anAppWithoutWindowsHasNoBadge() {
        let listed = [window(1, pid: 500), window(2, pid: 500), appWithoutWindows("Music", pid: 7)]

        #expect(WindowBadges.badges(for: listed) == ["1/2", "2/2", nil])
    }

    @Test func noWindowsMakeNoBadges() {
        #expect(WindowBadges.badges(for: []).isEmpty)
    }
}
