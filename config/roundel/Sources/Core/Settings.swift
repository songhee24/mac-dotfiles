import CoreGraphics

/// Roundel's fixed numbers, all in one place (decision 8: no settings window in v1).
/// They are the numbers of the look specs: prototype/roundel-prototype.html, variant A2, and for the wheel's size look 4
/// of prototype/slice-pictures.html (decision 69, 2026-12-12; ← A2's radii 112 and 236 in a 500 pt square).
enum Settings {
    /// A page of the wheel holds at most this many windows; more windows make more pages.
    static let slicesPerPage = 12

    /// Within this distance of the wheel's centre the mouse picks nothing,
    /// so a shaky hand near the centre keeps the chosen slice.
    static let deadZone: CGFloat = 46

    /// The ring of slices lies between these two radii.
    static let innerRadius: CGFloat = 126
    static let outerRadius: CGFloat = 300

    /// Width and height of the square that holds the wheel.
    static let wheelSize: CGFloat = 620

    /// The box a window's picture is fitted into, in its slice (decision 66), in the shape of a window that fills his
    /// screen: as large as the ring has room for with this many slices on it. The chosen one is a tenth larger, and its
    /// picture still clear of its neighbours, the centre and the ring's edge.
    /// (← 98 × 62 and 74 × 46 on the smaller wheel.)
    static func slicePictureBox(sliceCount: Int, isChosen: Bool) -> CGSize {
        let resting = sliceCount <= 8 ? CGSize(width: 128, height: 80) : CGSize(width: 94, height: 58)
        return isChosen ? CGSize(width: resting.width * 1.1, height: resting.height * 1.1) : resting
    }

    /// The centre shows at most this many characters of the chosen window's title; a longer one is cut to one less
    /// and "…" (S5, 2026-12-12; the prototype's `title.length > 30 ? title.slice(0, 29) + "…"`).
    static let centreTitleLength = 30
}
