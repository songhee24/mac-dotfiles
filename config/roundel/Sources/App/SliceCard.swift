import AppKit

/// What a slice shows when its window has a picture (decision 66, his pick of 2026-12-12): the picture as a small card,
/// with the app's icon over the card's lower edge and the slice's number on its top left corner. The look is look 1 of
/// prototype/slice-pictures.html (`wheel()`, `card()`, `chip()`), on whole points where it has fractions.
@MainActor
enum SliceCard {
    /// Draws the card around the slice's point on the ring, in SliceView's box. `pictureBox` is what the picture is
    /// fitted into (Settings.slicePictureBox).
    static func draw(
        _ still: CGImage, icon: NSImage?, number: Int, isChosen: Bool, pictureBox: CGSize, around point: CGPoint
    ) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        let card = cardRect(for: still, in: CGRect(
            x: point.x - pictureBox.width / 2, y: point.y + lift - pictureBox.height / 2, width: pictureBox.width,
            height: pictureBox.height
        ))

        context.saveGState()
        context.setAlpha(isChosen ? 1 : restingOpacity)
        // Fainter as one piece, so the card does not show through its icon.
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        drawStill(still, in: card, cornerRadius: cornerRadius)
        drawEdge(around: card, isChosen: isChosen)
        drawIcon(icon, over: card, isChosen: isChosen)
        context.endTransparencyLayer()
        context.restoreGState()

        drawNumber(number, on: card)
    }

    private static func drawEdge(around card: CGRect, isChosen: Bool) {
        let edge = NSBezierPath(roundedRect: card, xRadius: cornerRadius, yRadius: cornerRadius)
        (isChosen ? chosenEdgeColour : edgeColour).setStroke()
        edge.lineWidth = isChosen ? 2.5 : 1
        edge.stroke()
    }

    /// In the middle of the card's lower edge, .42 of it below the card (the mockup's `icon * 0.58` is the part over the
    /// card), with a soft shadow so it stands out from the picture.
    private static func drawIcon(_ icon: NSImage?, over card: CGRect, isChosen: Bool) {
        let side: CGFloat = isChosen ? 28 : 24
        NSGraphicsContext.saveGraphicsState()
        iconShadow.set()
        icon?.draw(in: CGRect(x: card.midX - side / 2, y: card.minY - side * 0.42, width: side, height: side))
        NSGraphicsContext.restoreGraphicsState()
    }

    /// A dark dot of radius 8, 3 pt in from the card's top left corner, with the number's baseline 3.5 pt under its
    /// centre.
    private static func drawNumber(_ number: Int, on card: CGRect) {
        let centre = CGPoint(x: card.minX + 3, y: card.maxY - 3)
        numberFill.setFill()
        NSBezierPath(ovalIn: CGRect(x: centre.x - 8, y: centre.y - 8, width: 16, height: 16)).fill()
        drawText("\(number)", font: numberFont, colour: numberInk, centreX: centre.x, baseline: centre.y - 3.5)
    }

    // MARK: - The look's numbers and colours

    /// The card sits above the slice's point, as its icon hangs below it: `y0 - look.icon * 0.2`.
    private static let lift: CGFloat = 5
    private static let cornerRadius: CGFloat = 5
    /// Card and icon of a slice that is not chosen.
    private static let restingOpacity: CGFloat = 0.86
    private static let edgeColour = NSColor(rgb: 0xFFFFFF, alpha: 0.22)
    private static let chosenEdgeColour = NSColor(rgb: 0x9CC3FF)
    /// `feDropShadow dy="1" stdDeviation="2" flood-opacity=".7"`; AppKit's blur radius is twice the deviation.
    private static let iconShadow: NSShadow = {
        let shadow = NSShadow()
        shadow.shadowOffset = NSSize(width: 0, height: -1)
        shadow.shadowBlurRadius = 4
        shadow.shadowColor = NSColor(rgb: 0x000000, alpha: 0.7)
        return shadow
    }()
    private static let numberFont = NSFont.systemFont(ofSize: 10, weight: .semibold)
    private static let numberFill = NSColor(rgb: 0x0C1018, alpha: 0.85)
    private static let numberInk = NSColor(rgb: 0xDBE6F7)
}
