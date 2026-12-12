import CoreGraphics
import Testing

// A still that shows nothing (S6, 2026-12-12): every pixel one colour, as ScreenCaptureKit may hand back for a window
// it cannot see. The centre then shows the app's icon (PreviewRequests: a blank still counts as no picture).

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

/// A 40 × 25 still filled with `fill`, and `spot` (when given) painted white.
private func still(fill: CGColor, spot: CGRect? = nil, layout: PixelLayout = .rgba) throws -> CGImage {
    let sRGB = try #require(CGColorSpace(name: CGColorSpace.sRGB))
    let context = try #require(CGContext(
        data: nil, width: 40, height: 25, bitsPerComponent: 8, bytesPerRow: 0, space: sRGB,
        bitmapInfo: layout.bitmapInfo
    ))
    context.setFillColor(fill)
    context.fill(CGRect(x: 0, y: 0, width: 40, height: 25))
    if let spot {
        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fill(spot)
    }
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

    @Test func aStillLaidOutAsScreenCaptureKitsIsReadTheSame() throws {
        let spot = CGRect(x: 3, y: 3, width: 2, height: 2)

        #expect(StillCheck.isBlank(try still(fill: clear, layout: .bgra)))
        #expect(!StillCheck.isBlank(try still(fill: black, spot: spot, layout: .bgra)))
    }
}
