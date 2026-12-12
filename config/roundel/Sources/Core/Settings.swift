import CoreGraphics

/// Roundel's fixed numbers, all in one place (decision 8: no settings window in v1).
/// They are the numbers of the look spec: prototype/roundel-prototype.html, variant A2.
enum Settings {
    /// A page of the wheel holds at most this many windows; more windows make more pages.
    static let slicesPerPage = 12

    /// Within this distance of the wheel's centre the mouse picks nothing,
    /// so a shaky hand near the centre keeps the chosen slice.
    static let deadZone: CGFloat = 46

    /// The ring of slices lies between these two radii.
    static let innerRadius: CGFloat = 112
    static let outerRadius: CGFloat = 236

    /// Width and height of the square that holds the wheel.
    static let wheelSize: CGFloat = 500

    /// The box a window's picture is fitted into, in its slice (decision 66; look 1 of prototype/slice-pictures.html, in
    /// the shape of a window that fills his screen): as large as the ring has room for with this many slices on it.
    /// The chosen one is a tenth larger and still clear of its neighbours.
    static func slicePictureBox(sliceCount: Int, isChosen: Bool) -> CGSize {
        let resting = sliceCount <= 8 ? CGSize(width: 98, height: 62) : CGSize(width: 74, height: 46)
        return isChosen ? CGSize(width: resting.width * 1.1, height: resting.height * 1.1) : resting
    }

    /// The centre shows at most this many characters of the chosen window's title; a longer one is cut to one less
    /// and "…" (S5, 2026-12-12; the prototype's `title.length > 30 ? title.slice(0, 29) + "…"`).
    static let centreTitleLength = 30
}
