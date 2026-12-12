import CoreGraphics
import Foundation

/// Where one slice sits on the ring, in degrees clockwise from straight up.
/// Slice 0 starts below zero (it is centred at the top), so `start` can be negative.
///
/// Drawing (2026-12-12, review L2): AppKit and CoreGraphics measure arc angles from the x axis, growing
/// counter-clockwise. So an arc angle is `90 - degrees`, and the slice is drawn clockwise from `start` to `end`.
struct SliceAngles: Equatable {
    let start: CGFloat
    let centre: CGFloat
    let end: CGFloat
}

/// The wheel's maths: which slice a point is in, and where a slice is drawn.
///
/// Slice 0 is centred at the top and the others follow clockwise; each is `360 / sliceCount` degrees wide.
/// Points are in AppKit's coordinates, where y grows upward. A caller with y growing downward
/// (a flipped view) flips y before asking.
/// The look spec is prototype/roundel-prototype.html, variant A2 (its mouse handler and `wheelA2()`).
///
/// `sliceCount` is the number of slices on the page on screen (`WheelPaging.items(onPage:count:).count`),
/// not the number of windows, and the indexes here count within that page. The caller adds
/// `page * Settings.slicesPerPage` to get the window, as the prototype's mousemove handler does
/// (2026-12-12, review L2).
enum WheelGeometry {
    /// The slice under `point`, or nil when the point picks nothing:
    /// it is closer to `centre` than `deadZone`, or there are no slices.
    static func sliceIndex(at point: CGPoint, centre: CGPoint, sliceCount: Int, deadZone: CGFloat) -> Int? {
        guard sliceCount > 0 else { return nil }

        let dx = point.x - centre.x
        let dy = point.y - centre.y
        guard hypot(dx, dy) >= deadZone else { return nil }

        // atan2(dx, dy), in this argument order, is the angle from straight up, growing clockwise.
        let degreesFromTop = atan2(dx, dy) * 180 / .pi
        let clockwiseDegrees = (degreesFromTop + 360).truncatingRemainder(dividingBy: 360)

        // Slice 0 reaches half a slice to each side of the top, so shift by half a slice before dividing.
        // The last half slice before the top then lands on `sliceCount`, which wraps back to slice 0.
        let sliceWidth = 360 / CGFloat(sliceCount)
        return Int((clockwiseDegrees + sliceWidth / 2) / sliceWidth) % sliceCount
    }

    /// The angles of slice `index` on a ring of `sliceCount` slices, or nil when there is no such slice.
    static func sliceAngles(index: Int, sliceCount: Int) -> SliceAngles? {
        guard sliceCount > 0, (0..<sliceCount).contains(index) else { return nil }

        let sliceWidth = 360 / CGFloat(sliceCount)
        let centre = CGFloat(index) * sliceWidth
        return SliceAngles(start: centre - sliceWidth / 2, centre: centre, end: centre + sliceWidth / 2)
    }

    /// The point `radius` away from `centre` at `degrees` clockwise from straight up, y growing upward: where the
    /// wheel draws an icon or a divider (S5, 2026-12-12). The inverse of `sliceIndex(at:)`'s direction, so a slice's
    /// icon point lies in that slice.
    static func point(atDegrees degrees: CGFloat, radius: CGFloat, centre: CGPoint) -> CGPoint {
        let radians = degrees * .pi / 180
        return CGPoint(x: centre.x + radius * sin(radians), y: centre.y + radius * cos(radians))
    }

    /// `size` made as large as fits inside `box`, keeping its shape: a window's picture in the centre's slot (S6,
    /// 2026-12-12) and in its slice (decision 66), and the size its still is taken at. Zero when `size` has no area.
    static func fitted(_ size: CGSize, into box: CGSize) -> CGSize {
        guard size.width > 0, size.height > 0 else { return .zero }
        // Wider than the box, shape for shape: its width fills the box's. Worked as products, so a box-shaped size
        // fills the box exactly.
        if size.width * box.height >= size.height * box.width {
            return CGSize(width: box.width, height: box.width * size.height / size.width)
        }
        return CGSize(width: box.height * size.width / size.height, height: box.height)
    }
}
