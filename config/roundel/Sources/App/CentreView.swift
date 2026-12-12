import AppKit

/// The wheel's centre: a dark disc with the chosen window's app name and title, the slot with the window's picture, and
/// one dot per page, the page on screen lit (S5, 2026-12-12). The look spec is `wheelA2()`'s last block.
///
/// S6 (2026-12-12): the slot shows the prototype's card, a still of the chosen window (WindowPreview). With no picture
/// (no Screen Recording, a minimized window, none back yet, a blank still) it shows the app's icon, as S5 did for every
/// window (decision 10). An empty wheel shows the bare disc.
@MainActor
final class CentreView: NSView {
    /// The disc's radius: 4 pt inside the ring (`r1 - 4`).
    private static let radius = Settings.innerRadius - 4
    /// The prototype's preview card, 124 × 78 (`previewCard(w, c - 62, c - 24, 124, 78)`): WindowPreview takes each
    /// still to fit it.
    static let pictureSlotSize = CGSize(width: 124, height: 78)

    private var centre: WheelPicture.Centre?
    private var pageDots: [Bool] = []
    private var icon: NSImage?
    /// What the picture slot shows; it comes from WindowPreview, on its own time (a still is taken after the pick).
    private var picture: PreviewSlot<CGImage> = .icon

    init() {
        // The disc and its 1 pt edge.
        let side = 2 * Self.radius + 2
        super.init(frame: NSRect(x: 0, y: 0, width: side, height: side))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func show(_ centre: WheelPicture.Centre?, pageDots: [Bool], icon: NSImage?) {
        guard centre != self.centre || pageDots != self.pageDots || icon !== self.icon else { return }
        (self.centre, self.pageDots, self.icon) = (centre, pageDots, icon)
        needsDisplay = true
    }

    /// A new picture, or the icon. The same still again draws nothing (stills compare by identity).
    func showPicture(_ picture: PreviewSlot<CGImage>) {
        guard picture != self.picture else { return }
        self.picture = picture
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        // The prototype's centre is (c, c); its y grows downward, so its "c - 50" is "+ 50" here.
        let middle = CGPoint(x: bounds.midX, y: bounds.midY)
        drawDisc(around: middle)

        if let centre {
            drawText(
                centre.appName, font: Look.appNameFont, colour: Look.appNameColour, centreX: middle.x,
                baseline: middle.y + 50, maxWidth: Self.textWidth(atHeight: 50)
            )
            drawText(
                centre.title, font: Look.titleFont, colour: Look.titleColour, centreX: middle.x,
                baseline: middle.y + 34, maxWidth: Self.textWidth(atHeight: 34)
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

    /// The prototype's 124 × 78 preview card (`c - 62, c - 24`): the window's still, or with none the app's icon in the
    /// slot's middle.
    private func drawPictureSlot(around middle: CGPoint) {
        let slot = CGRect(origin: CGPoint(x: middle.x - 62, y: middle.y - 54), size: Self.pictureSlotSize)
        guard case .picture(let still) = picture else {
            let side = Look.slotIconSide
            icon?.draw(in: CGRect(x: slot.midX - side / 2, y: slot.midY - side / 2, width: side, height: side))
            return
        }
        drawCard(still, in: slot)
    }

    /// The prototype's card (`previewCard`), with the still for its stand-in window: round corners (`rx 8`), at .95,
    /// and the app's icon 26 pt in the slot's bottom right corner at .85. The still keeps its window's shape, centred in
    /// the slot; the icon stays at the slot's corner, so it does not move while Tab cycles.
    /// 2026-12-12 (S6): a picture kept until the chosen window's comes back is drawn as it is, not dimmed: a still
    /// comes back within frames, and a dim and back on every Tab would blink. UNCONFIRMED until his look check.
    private func drawCard(_ still: CGImage, in slot: CGRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        let size = WheelGeometry.fitted(CGSize(width: still.width, height: still.height), into: slot.size)
        let card = CGRect(x: slot.midX - size.width / 2, y: slot.midY - size.height / 2, width: size.width,
                          height: size.height)
        // CGPath refuses corners wider than half a side, which a very narrow window's card has.
        let radius = min(Look.cardCornerRadius, card.width / 2, card.height / 2)

        context.saveGState()
        context.addPath(CGPath(roundedRect: card, cornerWidth: radius, cornerHeight: radius, transform: nil))
        context.clip()
        context.setAlpha(Look.cardOpacity)
        context.interpolationQuality = .high
        context.draw(still, in: card)
        context.restoreGState()

        let iconSide = Look.cardIconSide
        icon?.draw(
            in: CGRect(x: slot.maxX - Look.cardIconInset - iconSide, y: slot.minY + Look.cardIconInset,
                       width: iconSide, height: iconSide),
            from: .zero, operation: .sourceOver, fraction: Look.cardIconOpacity
        )
    }

    /// `cx = c - (pages - 1) * 7 + p * 14`, `cy = c + 70`, `r = 3.5`; none for a single page.
    private func drawPageDots(around middle: CGPoint) {
        for (page, isLit) in pageDots.enumerated() {
            let x = middle.x - CGFloat(pageDots.count - 1) * 7 + CGFloat(page) * 14
            let dotCentre = CGPoint(x: x, y: middle.y - 70)
            (isLit ? Look.litDot : Look.dot).setFill()
            NSBezierPath(ovalIn: CGRect(x: dotCentre.x - 3.5, y: dotCentre.y - 3.5, width: 7, height: 7)).fill()
        }
    }

    /// How wide a line of text may be at `height` above the centre and stay inside the disc, with 8 pt to spare.
    private static func textWidth(atHeight height: CGFloat) -> CGFloat {
        2 * (radius * radius - height * height).squareRoot() - 16
    }

    /// The look spec's colours and fonts for the centre (`wheelA2()`).
    @MainActor
    private enum Look {
        static let discFill = NSColor(rgb: 0x0E131C)
        static let discEdge = NSColor(rgb: 0xFFFFFF, alpha: 0.10)
        static let appNameFont = NSFont.systemFont(ofSize: 14, weight: .semibold)
        static let appNameColour = NSColor(rgb: 0xEEF2F8)
        static let titleFont = NSFont.systemFont(ofSize: 11)
        static let titleColour = NSColor(rgb: 0x9AA6BA)
        /// 2026-12-12 (S5): a look choice, UNCONFIRMED until his look check (decision 40). The prototype's card is a
        /// stand-in for the picture, with a 26 pt icon in its corner; without a picture the icon nearly fills the
        /// slot's height.
        static let slotIconSide: CGFloat = 64
        /// The card (S6): `rx="8"`, `opacity=".95"`; its icon `width="26"` at `x + w - 34, y + h - 34`,
        /// `opacity=".85"`.
        static let cardCornerRadius: CGFloat = 8
        static let cardOpacity: CGFloat = 0.95
        static let cardIconSide: CGFloat = 26
        static let cardIconInset: CGFloat = 8
        static let cardIconOpacity: CGFloat = 0.85
        static let dot = NSColor(rgb: 0x3A4456)
        static let litDot = NSColor(rgb: 0x9CC3FF)
    }
}
