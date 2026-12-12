import CoreGraphics
import Testing

// A still that shows nothing (S6, 2026-12-12): every pixel one colour, as ScreenCaptureKit may hand back for a window
// it cannot see. Its window then keeps the picture it had, or its app's icon (WindowPictures: a blank still counts as none).

/// How a still lays out its pixels: RGBA, or BGRA as ScreenCaptureKit's stills are (SCScreenshotManager.h).
private enum PixelLayout {
    case rgba
    case bgra

    var bitmapInfo: UInt32 {
        switch self {
        case .rgba: CGImageAlphaInfo.premultipliedLast.rawValue
        case .bgra: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        }
    }
}

/// The 40 × 25 sheet a test still is drawn on, all clear.
private let sheet = CGRect(x: 0, y: 0, width: 40, height: 25)

private func canvas(_ layout: PixelLayout = .rgba) throws -> CGContext {
    let sRGB = try #require(CGColorSpace(name: CGColorSpace.sRGB))
    return try #require(CGContext(
        data: nil, width: Int(sheet.width), height: Int(sheet.height), bitsPerComponent: 8, bytesPerRow: 0,
        space: sRGB, bitmapInfo: layout.bitmapInfo
    ))
}

/// A still filled with `fill`, and `spot` (when given) painted white.
private func still(fill: CGColor, spot: CGRect? = nil, layout: PixelLayout = .rgba) throws -> CGImage {
    let context = try canvas(layout)
    context.setFillColor(fill)
    context.fill(sheet)
    if let spot {
        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fill(spot)
    }
    return try #require(context.makeImage())
}

/// A still of a window's shape: `fill` inside round corners, clear outside them, with soft edges.
private func windowShape(fill: CGColor) throws -> CGImage {
    let context = try canvas()
    context.setFillColor(fill)
    context.addPath(CGPath(roundedRect: sheet, cornerWidth: 6, cornerHeight: 6, transform: nil))
    context.fillPath()
    return try #require(context.makeImage())
}

private let clear = CGColor(red: 0, green: 0, blue: 0, alpha: 0)
private let black = CGColor(red: 0, green: 0, blue: 0, alpha: 1)

@Suite struct BlankStills {
    @Test func aClearStillIsBlank() throws {
        #expect(StillCheck.isBlank(try still(fill: clear)))
    }

    @Test func anAllBlackStillIsBlank() throws {
        #expect(StillCheck.isBlank(try still(fill: black)))
    }

    @Test func aStillWithATitleBarIsNotBlank() throws {
        let titleBar = CGRect(x: 0, y: 20, width: 40, height: 5)

        #expect(!StillCheck.isBlank(try still(fill: black, spot: titleBar)))
    }

    @Test func oneDifferentPixelIsEnoughToShowSomething() throws {
        // Every pixel is read: a still of a dark window with one line of text is a picture.
        #expect(!StillCheck.isBlank(try still(fill: black, spot: CGRect(x: 17, y: 9, width: 1, height: 1))))
    }

    @Test func aBlackWindowShapeWithClearCornersIsBlank() throws {
        // S6 review (2026-12-12): ScreenCaptureKit may hand back a window it cannot see as its shape in black, the
        // round corners clear (UNCONFIRMED; the live gate says). Clear and black count as one colour.
        #expect(StillCheck.isBlank(try windowShape(fill: black)))
    }

    @Test func aTranslucentWindowWithOneColourOfTextIsNotBlank() throws {
        // A terminal with a see-through background (at .82 here): only its text is opaque. Read by its opaque pixels
        // alone it would be one colour, a blank still (S6 review, 2026-12-12: why the alpha is left out instead).
        let background = CGColor(red: 0.12, green: 0.12, blue: 0.18, alpha: 0.82)
        let lineOfText = CGRect(x: 4, y: 10, width: 20, height: 2)

        #expect(!StillCheck.isBlank(try still(fill: background, spot: lineOfText)))
    }

    @Test func aStillLaidOutAsScreenCaptureKitsIsReadTheSame() throws {
        let spot = CGRect(x: 3, y: 3, width: 2, height: 2)

        #expect(StillCheck.isBlank(try still(fill: clear, layout: .bgra)))
        #expect(!StillCheck.isBlank(try still(fill: black, spot: spot, layout: .bgra)))
    }
}
