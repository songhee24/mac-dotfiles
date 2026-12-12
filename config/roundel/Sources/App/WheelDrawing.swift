import AppKit
import CoreText

// What the wheel's views share for drawing (S5, 2026-12-12): colours written as the look spec writes them, and a line
// of text placed as SVG places it. Every view of the wheel draws in `draw(_:)` with Core Graphics, y growing upward,
// so the offscreen renderer (tools/render-wheel) captures exactly what the screen shows.

extension NSColor {
    /// A colour as CSS writes it: `NSColor(rgb: 0x151b26, alpha: 0.92)` is the prototype's #151b26 at .92 (sRGB).
    convenience init(rgb: UInt32, alpha: CGFloat = 1) {
        self.init(
            srgbRed: CGFloat((rgb >> 16) & 0xFF) / 255, green: CGFloat((rgb >> 8) & 0xFF) / 255,
            blue: CGFloat(rgb & 0xFF) / 255, alpha: alpha
        )
    }
}

/// Draws `text` on one line centred on `centreX` with its baseline at `baseline`, as SVG's `text-anchor="middle"` at
/// `y` does. A line wider than `maxWidth` is cut at its end with "…", so it never runs out of its circle.
@MainActor
func drawText(
    _ text: String, font: NSFont, colour: NSColor, centreX: CGFloat, baseline: CGFloat,
    maxWidth: CGFloat = .greatestFiniteMagnitude
) {
    guard !text.isEmpty, let context = NSGraphicsContext.current?.cgContext else { return }

    // The colour comes from the context's fill colour, so the attributes need no colour of their own.
    let attributes: [NSAttributedString.Key: Any] = [
        .font: font, NSAttributedString.Key(kCTForegroundColorFromContextAttributeName as String): true,
    ]
    let fullLine = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
    let ellipsis = CTLineCreateWithAttributedString(NSAttributedString(string: "…", attributes: attributes))
    let line = CTLineGetTypographicBounds(fullLine, nil, nil, nil) > maxWidth
        ? CTLineCreateTruncatedLine(fullLine, maxWidth, .end, ellipsis) ?? ellipsis
        : fullLine
    let width = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))

    context.saveGState()
    context.setFillColor(colour.cgColor)
    context.textMatrix = .identity
    context.textPosition = CGPoint(x: centreX - width / 2, y: baseline)
    CTLineDraw(line, context)
    context.restoreGState()
}
