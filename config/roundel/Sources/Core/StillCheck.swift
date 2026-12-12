import CoreGraphics

/// Whether a still shows anything (S6, 2026-12-12). ScreenCaptureKit may hand back a still with nothing in it for a
/// window it cannot see: one of a hidden app (UNCONFIRMED; a window on another desktop has its picture, measured
/// 2026-12-12). Its window then keeps its last picture, as for a failed still (WindowPictures).
enum StillCheck {
    /// The colour in a pixel word drawn as `layout` below: everything but its alpha byte.
    private static let colourBits: UInt32 = 0x00FF_FFFF
    /// Alpha first in a 32-bit word read little-endian, as ScreenCaptureKit's own stills are (BGRA in memory).
    private static let layout = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue

    /// True when every pixel has the same colour, its alpha left out: all clear, all black, any one colour, or the
    /// window's shape in black with its round corners clear. Every pixel is read (a still is the centre slot's size,
    /// at most 312 × 196 pixels), so one line of text on a dark window counts as a picture.
    ///
    /// 2026-12-12 (S6 review): the alpha is left out, and the colours are premultiplied, so a clear pixel and a black
    /// one are the same colour, as are a black shape's soft edges. Comparing only the opaque pixels, as the review
    /// suggested, would read a window with a see-through background (a terminal at .82) by its text alone, and an
    /// empty shell with one colour of text would show the icon. ← The alpha counted, so the clear corners around a
    /// black window made it a picture: a black card.
    static func isBlank(_ still: CGImage) -> Bool {
        let width = still.width
        let height = still.height
        // A still's own pixel layout varies, so it is drawn into one known layout first. The buffer is `var` only
        // because the drawing fills it.
        var pixels = [UInt32](repeating: 0, count: width * height)
        let isDrawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let sRGB = CGColorSpace(name: CGColorSpace.sRGB),
                  let context = CGContext(
                      data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                      bytesPerRow: width * 4, space: sRGB, bitmapInfo: layout
                  )
            else { return false }
            context.draw(still, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        // A still that cannot even be read counts as showing nothing: the icon, never a picture nobody checked.
        guard isDrawn, let first = pixels.first.map(colour) else { return true }
        return pixels.allSatisfy { colour($0) == first }
    }

    private static func colour(_ word: UInt32) -> UInt32 {
        UInt32(littleEndian: word) & colourBits
    }
}
