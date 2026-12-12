import AppKit

/// One slice of the wheel. With a picture of its window it shows that, as a card (SliceCard; decision 66, 2026-12-12).
/// Without one, as every slice did before: its app's icon, its number under the icon and, for an app with more than one
/// window, the "n/m" badge at the icon's top right (S5, 2026-12-12). The look spec of that is `wheelA2()`'s
/// `items.forEach` loop, drawn for a 500 pt wheel: its numbers are times 1.24 here, on whole points (decision 69).
///
/// The view is a fixed box centred on the slice's point in the middle of the ring, and draws around that point; the
/// chosen slice's card or icon is larger. WheelView places the box; a redraw that changes nothing here draws nothing.
@MainActor
final class SliceView: NSView {
    /// Big enough for the chosen card, 141 × 88 pt, with its number and its icon over its edges. Two neighbours' boxes
    /// overlap; what they draw does not.
    static let side: CGFloat = 156

    private var slice: WheelPicture.Slice?
    private var isChosen = false
    private var icon: NSImage?
    private var still: CGImage?
    private var pictureBox = CGSize.zero

    init() {
        super.init(frame: NSRect(x: 0, y: 0, width: Self.side, height: Self.side))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    /// `still` is the window's picture, nil without one; `pictureBox` is what its card is fitted into.
    func show(_ slice: WheelPicture.Slice, isChosen: Bool, icon: NSImage?, still: CGImage?, pictureBox: CGSize) {
        guard slice != self.slice || isChosen != self.isChosen || icon !== self.icon || still !== self.still
            || pictureBox != self.pictureBox
        else { return }
        (self.slice, self.isChosen, self.icon) = (slice, isChosen, icon)
        (self.still, self.pictureBox) = (still, pictureBox)
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let slice else { return }
        // The slice's point on the ring; the prototype's (x, y). Its y grows downward, so its "- 6" is up here.
        let point = CGPoint(x: bounds.midX, y: bounds.midY)
        if let still {
            SliceCard.draw(
                still, icon: icon, number: slice.number, isChosen: isChosen, pictureBox: pictureBox, around: point
            )
            return
        }
        let iconSide = isChosen ? Look.chosenIconSide : Look.iconSide

        let iconBox = CGRect(
            x: point.x - iconSide / 2, y: point.y - iconSide / 2 + Look.iconLift, width: iconSide, height: iconSide
        )
        icon?.draw(in: iconBox)

        drawText(
            "\(slice.number)", font: Look.numberFont, colour: Look.numberColour,
            centreX: point.x, baseline: point.y - iconSide / 2 - Look.numberDrop
        )

        if let badge = slice.badge {
            drawBadge(badge, at: CGPoint(x: point.x + iconSide / 2 - 2, y: point.y + iconSide / 2 + 5))
        }
    }

    /// The prototype's badge: a dark dot with the "n/m" text 4 pt below its centre (its baseline).
    private func drawBadge(_ badge: String, at centre: CGPoint) {
        let radius = Look.badgeRadius
        Look.badgeFill.setFill()
        NSBezierPath(ovalIn: CGRect(x: centre.x - radius, y: centre.y - radius, width: 2 * radius, height: 2 * radius))
            .fill()
        drawText(badge, font: Look.badgeFont, colour: Look.badgeInk, centreX: centre.x, baseline: centre.y - 4)
    }

    /// The look spec's numbers for a slice (`wheelA2()`), times 1.24.
    @MainActor
    private enum Look {
        /// `k = i === j ? 42 : 34`
        static let iconSide: CGFloat = 42
        static let chosenIconSide: CGFloat = 52
        /// The icon sits a little above the slice's point: `y - k / 2 - 6`.
        static let iconLift: CGFloat = 7
        /// The number's baseline is this far below the icon's unlifted bottom edge: `y + k / 2 + 8`.
        static let numberDrop: CGFloat = 10
        static let numberFont = NSFont.systemFont(ofSize: 12)
        static let numberColour = NSColor(rgb: 0x7D8798)
        /// `r="9"` and `font-size="9.5"`.
        static let badgeRadius: CGFloat = 11
        static let badgeFill = NSColor(rgb: 0x2B3444)
        static let badgeFont = NSFont.systemFont(ofSize: 11.5, weight: .bold)
        static let badgeInk = NSColor(rgb: 0xCFE0FF)
    }
}
