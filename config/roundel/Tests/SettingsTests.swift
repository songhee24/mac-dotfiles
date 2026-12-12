import Testing

// Pins the wheel's numbers to the look spec (prototype/roundel-prototype.html, variant A2):
// `PER_PAGE = 12`, `DEAD = 46`, and in wheelA2() `S = 500`, `r1 = 112`, `r2 = 236`.
// A change to one of them is a look change and belongs in the plan's decision log.

@Suite struct SettingsMatchTheLookSpec {
    @Test func aPageHoldsTwelveSlices() {
        #expect(Settings.slicesPerPage == 12)
    }

    @Test func theDeadZoneIsFortySixPoints() {
        #expect(Settings.deadZone == 46)
    }

    @Test func theRingRunsFromRadius112To236InsideA500PointSquare() {
        #expect(Settings.innerRadius == 112)
        #expect(Settings.outerRadius == 236)
        #expect(Settings.wheelSize == 500)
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
