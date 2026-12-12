import CoreGraphics

/// Whether a still shows anything (S6, 2026-12-12). ScreenCaptureKit may hand back a still with nothing in it for a
/// window it cannot see: one on another desktop, or of a hidden app (UNCONFIRMED which, if any; the live gate says).
/// The centre then shows the app's icon, as for a failed still (PreviewRequests).
enum StillCheck {
    /// True when every pixel has the same colour: all clear, all black, or any one colour. Every pixel is read (a still
    /// is the centre slot's size, about 250 × 160 pixels), so one line of text on a dark window counts as a picture.
    static func isBlank(_ still: CGImage) -> Bool {
        let width = still.width
        let height = still.height
        // A still's own pixel layout varies (ScreenCaptureKit's is BGRA), so it is drawn into plain RGBA first. The
        // buffer is `var` only because the drawing fills it.
        var pixels = [UInt32](repeating: 0, count: width * height)
        let isDrawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let sRGB = CGColorSpace(name: CGColorSpace.sRGB),
                  let context = CGContext(
                      data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                      bytesPerRow: width * 4, space: sRGB, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                  )
            else { return false }
            context.draw(still, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        // A still that cannot even be read counts as showing nothing: the icon, never a picture nobody checked.
        guard isDrawn, let first = pixels.first else { return true }
        return pixels.allSatisfy { $0 == first }
    }
}
