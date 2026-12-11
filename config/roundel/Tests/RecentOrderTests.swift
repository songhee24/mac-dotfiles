import CoreGraphics
import Testing

// The list is "recent first" (decision 5), kept by focus events only (decision 6).
// Windows here are known by id; the input order stands for the order the system lists them in.

@Suite struct RecentFirstOrder {
    @Test func touchingBThenAPutsAFirstThenBThenTheRest() {
        let listed = [window(1), window(2), window(3), window(4)]   // A = 3, B = 4

        let order = RecentOrder().touched(4).touched(3)

        #expect(ids(order.ordered(listed)) == [3, 4, 1, 2])
    }

    @Test func aWindowTouchedAgainMovesToTheFrontOnce() {
        let order = RecentOrder().touched(1).touched(2).touched(1)

        #expect(ids(order.ordered([window(2), window(1)])) == [1, 2])
    }

    @Test func neverSeenWindowsFollowTheSeenOnesInTheirInputOrder() {
        let order = RecentOrder().touched(5)

        #expect(ids(order.ordered([window(9), window(7), window(5), window(8)])) == [5, 9, 7, 8])
    }

    @Test func aRemovedWindowDropsOutOfTheOrder() {
        let order = RecentOrder().touched(1).touched(2).touched(3).removed(3)

        // Window 3 is listed again (its id reused by a new window): it is a never-seen window now.
        #expect(ids(order.ordered([window(3), window(1), window(2)])) == [2, 1, 3])
    }

    @Test func removingAWindowNeverSeenChangesNothing() {
        let order = RecentOrder().touched(1).removed(42)

        #expect(order == RecentOrder().touched(1))
    }

    @Test func appsWithoutWindowsComeLastInTheirInputOrder() {
        let listed = [appWithoutWindows("Music", pid: 7), window(1), appWithoutWindows("Mail", pid: 8), window(2)]

        let order = RecentOrder().touched(2)

        let ordered = order.ordered(listed)
        #expect(ids(ordered) == [2, 1, nil, nil])
        #expect(ordered.suffix(2).map(\.appName) == ["Music", "Mail"])
    }

    @Test func aTouchedWindowThatIsNoLongerListedIsNotInvented() {
        let order = RecentOrder().touched(1).touched(99)

        #expect(ids(order.ordered([window(1)])) == [1])
    }

    @Test func theWindowSwitchedToBecomesTheFirstOfTheNextWheel() {
        // The prototype's commit(): "the chosen window goes first". Here that is the focus event after the switch.
        let listed = windows(4)
        let before = RecentOrder().touched(4).touched(3).touched(2).touched(1)   // 1, 2, 3, 4

        let after = before.touched(3)

        #expect(ids(after.ordered(listed)) == [3, 1, 2, 4])
    }

    @Test func touchingReturnsANewOrderAndLeavesTheOldOne() {
        let old = RecentOrder().touched(1)

        _ = old.touched(2)

        #expect(ids(old.ordered([window(2), window(1)])) == [1, 2])
    }
}

@Suite struct AWindowEntry {
    @Test func anEntryWithoutAWindowIdIsAnAppWithoutWindows() {
        #expect(appWithoutWindows("Music", pid: 7).isAppWithoutWindows)
        #expect(!window(1).isAppWithoutWindows)
    }
}
