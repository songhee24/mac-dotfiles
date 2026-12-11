import CoreGraphics
import Foundation
import Testing

// Expected slices are hand-worked from the look spec (prototype/roundel-prototype.html, variant A2):
// slice 0 is centred at the top, the rest follow clockwise, each 360° / sliceCount wide.

private let centre = CGPoint(x: 0, y: 0)

/// A point `distance` away from `from`, `degrees` clockwise from straight up (y grows upward).
private func point(degrees: Double, distance: Double = 100, from: CGPoint = centre) -> CGPoint {
    let radians = degrees * .pi / 180
    return CGPoint(x: from.x + distance * sin(radians), y: from.y + distance * cos(radians))
}

private func slice(atDegrees degrees: Double, of sliceCount: Int) -> Int? {
    WheelGeometry.sliceIndex(at: point(degrees: degrees), centre: centre, sliceCount: sliceCount, deadZone: 46)
}

@Suite struct SliceUnderThePointer {
    @Test func upIsSliceZeroAndTheRestGoClockwise() {
        #expect(slice(atDegrees: 0, of: 8) == 0)     // up
        #expect(slice(atDegrees: 90, of: 8) == 2)    // right
        #expect(slice(atDegrees: 180, of: 8) == 4)   // down
        #expect(slice(atDegrees: 270, of: 8) == 6)   // left
    }

    @Test func plainUpAndRightPointsNeedNoTrigonometry() {
        let up = WheelGeometry.sliceIndex(at: CGPoint(x: 0, y: 100), centre: centre, sliceCount: 8, deadZone: 46)
        let right = WheelGeometry.sliceIndex(at: CGPoint(x: 100, y: 0), centre: centre, sliceCount: 8, deadZone: 46)
        #expect(up == 0)
        #expect(right == 2)
    }

    @Test func eightSlicesChangeAtTwentyTwoAndAHalfDegrees() {
        #expect(slice(atDegrees: 22.4, of: 8) == 0)
        #expect(slice(atDegrees: 22.6, of: 8) == 1)
    }

    @Test func sliceZeroAlsoCoversTheLastHalfStepBeforeTheTop() {
        #expect(slice(atDegrees: 337.4, of: 8) == 7)
        #expect(slice(atDegrees: 337.6, of: 8) == 0)
    }

    @Test func twelveSlicesChangeAtFifteenDegrees() {
        #expect(slice(atDegrees: 14.9, of: 12) == 0)
        #expect(slice(atDegrees: 15.1, of: 12) == 1)
        #expect(slice(atDegrees: 330, of: 12) == 11)
    }

    @Test func theCentreOfTheWheelCanBeAnywhere() {
        let wheelCentre = CGPoint(x: 800, y: 450)
        let rightOfIt = CGPoint(x: 900, y: 450)
        #expect(WheelGeometry.sliceIndex(at: rightOfIt, centre: wheelCentre, sliceCount: 8, deadZone: 46) == 2)
    }

    @Test func insideTheDeadZoneNothingIsPicked() {
        let near = WheelGeometry.sliceIndex(at: CGPoint(x: 30, y: 30), centre: centre, sliceCount: 8, deadZone: 46)
        let justInside = WheelGeometry.sliceIndex(at: CGPoint(x: 45.9, y: 0), centre: centre, sliceCount: 8, deadZone: 46)
        #expect(near == nil)
        #expect(justInside == nil)
    }

    @Test func theDeadZoneEndsExactlyAtItsRadius() {
        // The prototype skips only `distance < 46`, so 46 itself already picks.
        let onTheEdge = WheelGeometry.sliceIndex(at: CGPoint(x: 46, y: 0), centre: centre, sliceCount: 8, deadZone: 46)
        #expect(onTheEdge == 2)
    }

    @Test func oneSliceIsPickedFromEveryDirection() {
        #expect(slice(atDegrees: 0, of: 1) == 0)
        #expect(slice(atDegrees: 135, of: 1) == 0)
        #expect(slice(atDegrees: 180, of: 1) == 0)
        #expect(slice(atDegrees: 300, of: 1) == 0)
    }

    @Test func noSlicesMeansNothingToPick() {
        #expect(slice(atDegrees: 0, of: 0) == nil)
    }
}

@Suite struct SliceAnglesOnTheRing {
    @Test func sliceZeroOfEightIsCentredAtTheTop() {
        let angles = WheelGeometry.sliceAngles(index: 0, sliceCount: 8)
        #expect(angles == SliceAngles(start: -22.5, centre: 0, end: 22.5))
    }

    @Test func sliceTwoOfEightPointsRight() {
        let angles = WheelGeometry.sliceAngles(index: 2, sliceCount: 8)
        #expect(angles == SliceAngles(start: 67.5, centre: 90, end: 112.5))
    }

    @Test func theLastOfTwelveEndsWhereSliceZeroStarts() {
        let angles = WheelGeometry.sliceAngles(index: 11, sliceCount: 12)
        #expect(angles == SliceAngles(start: 315, centre: 330, end: 345))
    }

    @Test func oneSliceIsTheWholeRing() {
        let angles = WheelGeometry.sliceAngles(index: 0, sliceCount: 1)
        #expect(angles == SliceAngles(start: -180, centre: 0, end: 180))
    }

    @Test func aSliceThatIsNotOnTheRingHasNoAngles() {
        #expect(WheelGeometry.sliceAngles(index: 0, sliceCount: 0) == nil)
        #expect(WheelGeometry.sliceAngles(index: 8, sliceCount: 8) == nil)
        #expect(WheelGeometry.sliceAngles(index: -1, sliceCount: 8) == nil)
    }
}
