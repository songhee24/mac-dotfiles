import CoreGraphics
import Testing

// Pins the wheel's numbers to the look specs: `PER_PAGE = 12` and `DEAD = 46` in prototype/roundel-prototype.html
// (variant A2), the sizes in look 4 of prototype/slice-pictures.html: `size: 620, r1: 126, r2: 300` and
// `card: n => n <= 8 ? 128 : 94`.
// A change to one of them is a look change and belongs in the plan's decision log.

@Suite struct SettingsMatchTheLookSpec {
    @Test func aPageHoldsTwelveSlices() {
        #expect(Settings.slicesPerPage == 12)
    }

    @Test func theDeadZoneIsFortySixPoints() {
        #expect(Settings.deadZone == 46)
    }

    @Test func theRingRunsFromRadius126To300InsideA620PointSquare() {
        // Decision 69 (← 112 to 236 in a 500-point square).
        #expect(Settings.innerRadius == 126)
        #expect(Settings.outerRadius == 300)
        #expect(Settings.wheelSize == 620)
    }

    @Test func aPictureIsLargeWithUpToEightSlicesOnTheRingAndSmallerWithMore() {
        // Decision 69 (← 98 × 62 and 74 × 46).
        #expect(Settings.slicePictureBox(sliceCount: 8, isChosen: false) == CGSize(width: 128, height: 80))
        #expect(Settings.slicePictureBox(sliceCount: 9, isChosen: false) == CGSize(width: 94, height: 58))
    }

    @Test func theCentreShowsAtMostThirtyCharactersOfATitle() {
        // wheelA2(): `w.title.length > 30 ? w.title.slice(0, 29) + "…" : w.title` (S5, 2026-12-12).
        #expect(Settings.centreTitleLength == 30)
    }

    @Test func theRingFitsInsideItsSquare() {
        #expect(Settings.outerRadius * 2 <= Settings.wheelSize)
        #expect(Settings.deadZone < Settings.innerRadius)
    }
}
