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

/// Whether two points are the same up to rounding (sin and cos of whole quarter turns are not exact in binary).
private func isClose(_ a: CGPoint, _ b: CGPoint) -> Bool {
    abs(a.x - b.x) < 1e-9 && abs(a.y - b.y) < 1e-9
}

@Suite struct PointsOnTheRing {
    @Test func zeroDegreesIsStraightUpAndTheDegreesGoClockwise() {
        // y grows upward (AppKit), so up is a larger y.
        let wheelCentre = CGPoint(x: 250, y: 250)

        #expect(isClose(WheelGeometry.point(atDegrees: 0, radius: 100, centre: wheelCentre), CGPoint(x: 250, y: 350)))
        #expect(isClose(WheelGeometry.point(atDegrees: 90, radius: 100, centre: wheelCentre), CGPoint(x: 350, y: 250)))
        #expect(isClose(WheelGeometry.point(atDegrees: 180, radius: 100, centre: wheelCentre), CGPoint(x: 250, y: 150)))
        #expect(isClose(WheelGeometry.point(atDegrees: 270, radius: 100, centre: wheelCentre), CGPoint(x: 150, y: 250)))
    }

    @Test func theMousePicksTheSliceWhoseIconPointItIsOn() throws {
        // Drawing and picking agree: the point where a slice's icon is drawn (mid-ring) lies in that very slice.
        for sliceCount in [1, 2, 4, 12] {
            for index in 0..<sliceCount {
                let angles = try #require(WheelGeometry.sliceAngles(index: index, sliceCount: sliceCount))
                let iconPoint = WheelGeometry.point(atDegrees: angles.centre, radius: 213, centre: centre)

                let picked = WheelGeometry.sliceIndex(
                    at: iconPoint, centre: centre, sliceCount: sliceCount, deadZone: 46
                )
                #expect(picked == index, "slice \(index) of \(sliceCount)")
            }
        }
    }
}

/// The centre's picture keeps its window's shape inside the slot (S6, 2026-12-12): the still is taken at that size, and
/// the card is drawn at it.
@Suite struct APictureInTheCentreSlot {
    private let slot = CGSize(width: 156, height: 98)

    @Test func aWideWindowFillsTheSlotsWidth() {
        #expect(WheelGeometry.fitted(CGSize(width: 1600, height: 800), into: slot) == CGSize(width: 156, height: 78))
    }

    @Test func aTallWindowFillsTheSlotsHeight() {
        #expect(WheelGeometry.fitted(CGSize(width: 400, height: 800), into: slot) == CGSize(width: 49, height: 98))
    }

    @Test func aWindowShapedLikeTheSlotFillsIt() {
        #expect(WheelGeometry.fitted(CGSize(width: 1560, height: 980), into: slot) == slot)
    }

    @Test func aWindowWithNoSizeFitsAsNothing() {
        #expect(WheelGeometry.fitted(CGSize(width: 0, height: 600), into: slot) == .zero)
    }
}

/// The window pictures on the ring (decision 66).
@Suite struct PicturesOnTheRing {
    @Test func theChosenPictureIsLargerAndNeverTouchesItsNeighbours() throws {
        // Worked from the ring alone: each box around its slice's point in the middle of the ring (radius 213). The chosen
        // one is between two resting ones, whatever the number of slices on the page.
        for sliceCount in 2...Settings.slicesPerPage {
            let chosen = Settings.slicePictureBox(sliceCount: sliceCount, isChosen: true)
            let resting = Settings.slicePictureBox(sliceCount: sliceCount, isChosen: false)
            #expect(chosen.width > resting.width)

            for index in 0..<sliceCount {
                let neighbour = (index + 1) % sliceCount
                let boxes = try [(index, chosen), (neighbour, resting)].map { place, size in
                    let angles = try #require(WheelGeometry.sliceAngles(index: place, sliceCount: sliceCount))
                    let middle = WheelGeometry.point(atDegrees: angles.centre, radius: 213, centre: centre)
                    return CGRect(
                        x: middle.x - size.width / 2, y: middle.y - size.height / 2, width: size.width, height: size.height
                    )
                }
                #expect(!boxes[0].intersects(boxes[1]), "slices \(index) and \(neighbour) of \(sliceCount)")
            }
        }
    }

    @Test func theChosenPictureStaysOnTheRingAndItsNumberOffTheCentre() throws {
        // As SliceCard draws them: the card 6 pt above its slice's point, its number in a dot of radius 8 whose centre is
        // 3 pt in from the card's top left corner. The centre's disc has the radius 122, the ring's edge 300. Before
        // decision 69 the disc cut the number of the third of six slices.
        // The number may stand over the ring's edge: by 1 to 3 pt for the last of 5 to 8 slices (decision 71).
        for sliceCount in 2...Settings.slicesPerPage {
            let size = Settings.slicePictureBox(sliceCount: sliceCount, isChosen: true)
            for index in 0..<sliceCount {
                let angles = try #require(WheelGeometry.sliceAngles(index: index, sliceCount: sliceCount))
                let point = WheelGeometry.point(atDegrees: angles.centre, radius: 213, centre: centre)
                let (left, right) = (point.x - size.width / 2, point.x + size.width / 2)
                let (bottom, top) = (point.y + 6 - size.height / 2, point.y + 6 + size.height / 2)

                let nearest = hypot(max(left, -right, 0), max(bottom, -top, 0))
                let farthest = hypot(max(abs(left), abs(right)), max(abs(bottom), abs(top)))
                let numberNearest = hypot(left + 3, top - 3) - 8
                #expect(nearest > 122 && numberNearest > 122, "slice \(index) of \(sliceCount): over the centre")
                #expect(farthest < 300, "slice \(index) of \(sliceCount): past the ring")
            }
        }
    }
}
