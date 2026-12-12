import AppKit

/// What a slice shows when its window has a picture (decision 66, his pick of 2026-12-12): the picture as a small card,
/// with the app's icon over the card's lower edge and the slice's number on its top left corner. The look is look 4 of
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
        drawIcon(icon, over: card, isChosen: isChosen, in: context)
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
    private static func drawIcon(_ icon: NSImage?, over card: CGRect, isChosen: Bool, in context: CGContext) {
        let side = isChosen ? chosenIconSide : iconSide
        let box = CGRect(x: card.midX - side / 2, y: card.minY - side * 0.42, width: side, height: side)
        guard let icon else { return }
        if let iconShadow {
            let room = shadowRoom * side / iconSide
            context.draw(iconShadow, in: box.insetBy(dx: -room, dy: -room))
        }
        icon.draw(in: box)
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
    private static let lift: CGFloat = 6
    private static let cornerRadius: CGFloat = 5
    /// Card and icon of a slice that is not chosen.
    private static let restingOpacity: CGFloat = 0.86
    private static let edgeColour = NSColor(rgb: 0xFFFFFF, alpha: 0.22)
    private static let chosenEdgeColour = NSColor(rgb: 0x9CC3FF)
    private static let iconSide: CGFloat = 30
    private static let chosenIconSide: CGFloat = 34
    /// The shadow of an app's icon, `feDropShadow dy="1" stdDeviation="2" flood-opacity=".7"`, as one image for every icon
    /// (← an NSShadow at each icon: blurring them anew took longer than all the rest of the wheel; measured 2026-12-12,
    /// decision 69). Every app's icon is macOS's rounded square, 824 of its 1024 units wide with corners of 185, so one
    /// shadow fits them all. `shadowRoom` is how far the image reaches past the icon's box on each side.
    private static let iconShadow: CGImage? = {
        let scale: CGFloat = 2
        let side = iconSide + 2 * shadowRoom
        guard let context = CGContext(
            data: nil, width: Int(side * scale), height: Int(side * scale), bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        let inset = (shadowRoom + iconSide * 100 / 1024) * scale
        let square = CGRect(x: 0, y: 0, width: side * scale, height: side * scale).insetBy(dx: inset, dy: inset)
        let corner = iconSide * 185 / 1024 * scale
        // The square itself lies one image's width to the left, outside, so the image holds only its shadow. The blur is
        // twice the deviation.
        context.setShadow(
            offset: CGSize(width: side * scale, height: -1 * scale), blur: 4 * scale,
            color: NSColor(rgb: 0x000000, alpha: 0.7).cgColor
        )
        context.addPath(CGPath(
            roundedRect: square.offsetBy(dx: -side * scale, dy: 0), cornerWidth: corner, cornerHeight: corner,
            transform: nil
        ))
        context.fillPath()
        return context.makeImage()
    }()
    private static let shadowRoom: CGFloat = 8
    private static let numberFont = NSFont.systemFont(ofSize: 10, weight: .semibold)
    private static let numberFill = NSColor(rgb: 0x0C1018, alpha: 0.85)
    private static let numberInk = NSColor(rgb: 0xDBE6F7)
}
