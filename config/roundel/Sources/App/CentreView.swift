import AppKit

/// The wheel's centre: a dark disc with the chosen window's app name and title, the slot with the window's picture, and
/// one dot per page, the page on screen lit (S5, 2026-12-12). The look spec is `wheelA2()`'s last block, in the size of
/// look 4 of prototype/slice-pictures.html (decision 69).
///
/// S6 (2026-12-12): the slot shows the prototype's card, a still of the chosen window. With no picture (no Screen
/// Recording, none taken yet) it shows the app's icon, as S5 did for every window (decision 10). An empty wheel shows
/// the bare disc. Decision 66: the still is the one the window's slice shows (WindowPictures), larger.
/// (← S6: the slot had its own still, and kept the last window's until the chosen one's came back:
/// `git show 15bcd19:config/roundel/Sources/App/CentreView.swift`.)
@MainActor
final class CentreView: NSView {
    /// The disc's radius: 4 pt inside the ring (`r1 - 4`).
    private static let radius = Settings.innerRadius - 4
    /// The box of the window's picture (look 4's `centre: 156`): WindowPreviews takes each still to fit it, so a slice's
    /// smaller card has more than enough of it.
    static let pictureSlotSize = CGSize(width: 156, height: 98)

    private var centre: WheelPicture.Centre?
    private var pageDots: [Bool] = []
    private var icon: NSImage?
    private var still: CGImage?

    init() {
        // The disc and its 1 pt edge.
        let side = 2 * Self.radius + 2
        super.init(frame: NSRect(x: 0, y: 0, width: side, height: side))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func show(_ centre: WheelPicture.Centre?, pageDots: [Bool], icon: NSImage?, still: CGImage?) {
        guard centre != self.centre || pageDots != self.pageDots || icon !== self.icon || still !== self.still
        else { return }
        (self.centre, self.pageDots, self.icon, self.still) = (centre, pageDots, icon, still)
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        // The prototype's centre is (c, c); its y grows downward, so its "c - 57" is "+ 57" here.
        let middle = CGPoint(x: bounds.midX, y: bounds.midY)
        drawDisc(around: middle)

        if let centre {
            drawText(
                centre.appName, font: Look.appNameFont, colour: Look.appNameColour, centreX: middle.x,
                baseline: middle.y + 57, maxWidth: Self.textWidth(atHeight: 57)
            )
            drawText(
                centre.title, font: Look.titleFont, colour: Look.titleColour, centreX: middle.x,
                baseline: middle.y + 38, maxWidth: Self.textWidth(atHeight: 38)
            )
            drawPictureSlot(around: middle)
        }
        drawPageDots(around: middle)
    }

    private func drawDisc(around middle: CGPoint) {
        let disc = NSBezierPath(ovalIn: CGRect(
            x: middle.x - Self.radius, y: middle.y - Self.radius, width: 2 * Self.radius, height: 2 * Self.radius
        ))
        Look.discFill.setFill()
        disc.fill()
        Look.discEdge.setStroke()
        disc.lineWidth = 1
        disc.stroke()
    }

    /// The slot's top edge is 24 pt above the centre: the window's still, or with none the app's icon in the slot's
    /// middle.
    private func drawPictureSlot(around middle: CGPoint) {
        let slot = CGRect(origin: CGPoint(x: middle.x - 78, y: middle.y - 74), size: Self.pictureSlotSize)
        guard let still else {
            let side = Look.slotIconSide
            icon?.draw(in: CGRect(x: slot.midX - side / 2, y: slot.midY - side / 2, width: side, height: side))
            return
        }
        drawCard(still, in: slot)
    }

    /// The prototype's card (`previewCard`), with the still for its stand-in window: round corners (`rx 8`), at .95,
    /// and the app's icon in the slot's bottom right corner at .85. The still keeps its window's shape, centred in
    /// the slot; the icon stays at the slot's corner, so it does not move while Tab cycles.
    private func drawCard(_ still: CGImage, in slot: CGRect) {
        drawStill(
            still, in: cardRect(for: still, in: slot), cornerRadius: Look.cardCornerRadius, opacity: Look.cardOpacity
        )

        let iconSide = Look.cardIconSide
        icon?.draw(
            in: CGRect(x: slot.maxX - Look.cardIconInset - iconSide, y: slot.minY + Look.cardIconInset,
                       width: iconSide, height: iconSide),
            from: .zero, operation: .sourceOver, fraction: Look.cardIconOpacity
        )
    }

    /// `cx = c - (pages - 1) * 7 + p * 14`, `r = 3.5`, 16 pt under the slot; none for a single page.
    private func drawPageDots(around middle: CGPoint) {
        for (page, isLit) in pageDots.enumerated() {
            let x = middle.x - CGFloat(pageDots.count - 1) * 7 + CGFloat(page) * 14
            let dotCentre = CGPoint(x: x, y: middle.y - 90)
            (isLit ? Look.litDot : Look.dot).setFill()
            NSBezierPath(ovalIn: CGRect(x: dotCentre.x - 3.5, y: dotCentre.y - 3.5, width: 7, height: 7)).fill()
        }
    }

    /// How wide a line of text may be at `height` above the centre and stay inside the disc, with 8 pt to spare.
    private static func textWidth(atHeight height: CGFloat) -> CGFloat {
        2 * (radius * radius - height * height).squareRoot() - 16
    }

    /// The look spec's colours and fonts for the centre: `wheelA2()`'s, with the font sizes of look 4.
    @MainActor
    private enum Look {
        static let discFill = NSColor(rgb: 0x0E131C)
        static let discEdge = NSColor(rgb: 0xFFFFFF, alpha: 0.10)
        static let appNameFont = NSFont.systemFont(ofSize: 16, weight: .semibold)
        static let appNameColour = NSColor(rgb: 0xEEF2F8)
        static let titleFont = NSFont.systemFont(ofSize: 12.5)
        static let titleColour = NSColor(rgb: 0x9AA6BA)
        /// 2026-12-12 (S5): a look choice, UNCONFIRMED until his look check (decision 40). The prototype's card is a
        /// stand-in for the picture, with a small icon in its corner; without a picture the icon nearly fills the
        /// slot's height.
        static let slotIconSide: CGFloat = 80
        /// The card (S6): `rx="8"`, `opacity=".95"`; its icon 8 pt in from the slot's corner, `opacity=".85"`, and
        /// `width="26"` on the 500 pt wheel.
        static let cardCornerRadius: CGFloat = 8
        static let cardOpacity: CGFloat = 0.95
        static let cardIconSide: CGFloat = 32
        static let cardIconInset: CGFloat = 8
        static let cardIconOpacity: CGFloat = 0.85
        static let dot = NSColor(rgb: 0x3A4456)
        static let litDot = NSColor(rgb: 0x9CC3FF)
    }
}
