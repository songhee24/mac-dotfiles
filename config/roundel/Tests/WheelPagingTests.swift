import Testing

// Windows are numbered 0, 1, 2 … in recent order; a page holds 12 of them (the prototype's PER_PAGE).
// Expected values are worked by hand: 13 windows = indexes 0…11 on page 0 and index 12 alone on page 1.

@Suite struct PagesOfTheWheel {
    @Test func thirteenWindowsMakeTwoPagesAndTheSecondHoldsOne() {
        #expect(WheelPaging.pageCount(count: 13) == 2)
        #expect(WheelPaging.items(onPage: 0, count: 13) == 0..<12)
        #expect(WheelPaging.items(onPage: 1, count: 13) == 12..<13)
    }

    @Test func aFullPageDoesNotOpenAnEmptyNextOne() {
        #expect(WheelPaging.pageCount(count: 12) == 1)
        #expect(WheelPaging.pageCount(count: 24) == 2)
        #expect(WheelPaging.pageCount(count: 25) == 3)
    }

    @Test func noWindowsMakeNoPages() {
        #expect(WheelPaging.pageCount(count: 0) == 0)
        #expect(WheelPaging.items(onPage: 0, count: 0).isEmpty)
    }

    @Test func aPageThatDoesNotExistHoldsNothing() {
        #expect(WheelPaging.items(onPage: 2, count: 13).isEmpty)
        #expect(WheelPaging.items(onPage: -1, count: 13).isEmpty)
    }

    @Test func aWindowSitsOnThePageOfItsDozen() {
        #expect(WheelPaging.page(of: 0) == 0)
        #expect(WheelPaging.page(of: 11) == 0)
        #expect(WheelPaging.page(of: 12) == 1)
        #expect(WheelPaging.page(of: 30) == 2)
    }
}

@Suite struct DigitKeysOnAPage {
    @Test func digitOneOnTheSecondPageIsTheThirteenthWindow() {
        #expect(WheelPaging.index(forDigit: 1, onPage: 1, count: 13) == 12)
    }

    @Test func digitsCountFromTheFirstSliceOfThePage() {
        #expect(WheelPaging.index(forDigit: 1, onPage: 0, count: 5) == 0)
        #expect(WheelPaging.index(forDigit: 5, onPage: 0, count: 5) == 4)
        #expect(WheelPaging.index(forDigit: 9, onPage: 1, count: 30) == 20)
    }

    @Test func aDigitPastThePagesLastSlicePicksNothing() {
        #expect(WheelPaging.index(forDigit: 9, onPage: 0, count: 5) == nil)
        #expect(WheelPaging.index(forDigit: 6, onPage: 0, count: 5) == nil)
        #expect(WheelPaging.index(forDigit: 2, onPage: 1, count: 13) == nil)
    }

    @Test func onlyTheKeysOneToNinePick() {
        #expect(WheelPaging.index(forDigit: 0, onPage: 0, count: 13) == nil)
        #expect(WheelPaging.index(forDigit: 10, onPage: 0, count: 13) == nil)
        #expect(WheelPaging.index(forDigit: 1, onPage: -1, count: 13) == nil)
    }
}

@Suite struct SteppingThroughAllWindows {
    @Test func aStepMovesToTheNeighbour() {
        #expect(WheelPaging.step(from: 3, by: 1, count: 13) == 4)
        #expect(WheelPaging.step(from: 3, by: -1, count: 13) == 2)
    }

    @Test func aStepForwardFromTheLastWrapsToTheFirst() {
        #expect(WheelPaging.step(from: 12, by: 1, count: 13) == 0)
    }

    @Test func aStepBackFromTheFirstWrapsToTheLast() {
        #expect(WheelPaging.step(from: 0, by: -1, count: 13) == 12)
    }

    @Test func aStepCrossesThePageEdge() {
        #expect(WheelPaging.step(from: 11, by: 1, count: 13) == 12)
        #expect(WheelPaging.step(from: 12, by: -1, count: 13) == 11)
    }

    @Test func aStepLongerThanTheListStillWraps() {
        #expect(WheelPaging.step(from: 1, by: 7, count: 5) == 3)
        #expect(WheelPaging.step(from: 1, by: -7, count: 5) == 4)
    }

    @Test func oneWindowStaysChosen() {
        #expect(WheelPaging.step(from: 0, by: 1, count: 1) == 0)
        #expect(WheelPaging.step(from: 0, by: -1, count: 1) == 0)
    }

    @Test func withNoWindowsThereIsNothingToStepTo() {
        #expect(WheelPaging.step(from: 0, by: 1, count: 0) == nil)
    }
}
