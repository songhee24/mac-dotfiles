import AppKit

// Draws the wheel Roundel shows into a PNG, from his sample windows, without starting Roundel or opening a window:
// the look check of S5 (2026-12-12) against the prototype (prototype/roundel-prototype.html, variant A2). The wheel's
// views draw in `draw(_:)`, so `cacheDisplay` captures what the screen shows. Built and run by tools/render-wheel.sh.
//
// Arguments: <out.png> <chosen index> <window count> <icon | picture>. With `picture` the windows have stills drawn here,
// never taken from the screen (S6, 2026-12-12; since decision 66 in every slice): nothing here calls ScreenCaptureKit.
// The last window has none, so its slice shows the icon. The file reads in the order of one render: the windows · the
// wheel ⌘Tab opens over them · their pictures · the screen under it · the PNG.

// MARK: - 1. His sample windows

/// The prototype's APPS0: his apps (icons from their bundles), made-up titles, recent first. The 13th window, Terminal,
/// is there only to show a second page (window count 13).
let sampleApps: [(name: String, bundle: String, titles: [String])] = [
    ("Ghostty", "/Applications/Ghostty.app", ["mac-dotfiles — zsh", "notes — claude"]),
    ("Google Chrome", "/Applications/Google Chrome.app",
     ["Inbox", "Weather — Google Search", "Wheel app switchers for Mac"]),
    ("Telegram", "/Applications/Telegram.app", ["Telegram"]),
    ("Zed", "/Applications/Zed.app", ["mac-dotfiles — clip-bridge.swift"]),
    ("Finder", "/System/Library/CoreServices/Finder.app", ["Screenshots", "Downloads"]),
    ("WhatsApp", "/Applications/WhatsApp.app", ["WhatsApp"]),
    ("Notes", "/System/Applications/Notes.app", ["Notes"]),
    ("Calendar", "/System/Applications/Calendar.app", ["Calendar"]),
    ("Terminal", "/System/Applications/Utilities/Terminal.app", ["~ — zsh"]),
]

let arguments = CommandLine.arguments
guard arguments.count == 5, let chosen = Int(arguments[2]), let windowCount = Int(arguments[3]),
      ["icon", "picture"].contains(arguments[4])
else {
    FileHandle.standardError.write(
        Data("usage: render-wheel <out.png> <chosen index> <window count> <icon | picture>\n".utf8)
    )
    exit(2)
}

/// Made-up pids, one per app; window ids rising in list order, so the badges count as the prototype's `nth` does.
func pid(ofApp appIndex: Int) -> pid_t { pid_t(1000 + appIndex) }

let allWindows = sampleApps.enumerated()
    .flatMap { appIndex, app in app.titles.map { title in (appIndex: appIndex, name: app.name, title: title) } }
    .enumerated()
    .map { place, window in
        WindowEntry(
            windowID: CGWindowID(place + 1), pid: pid(ofApp: window.appIndex), appName: window.name,
            title: window.title, isMinimized: false, isAppHidden: false, isOnAnotherDesktop: false
        )
    }
guard (1...allWindows.count).contains(windowCount), (0..<windowCount).contains(chosen) else {
    FileHandle.standardError.write(Data("render-wheel: 1…\(allWindows.count) windows, chosen inside them\n".utf8))
    exit(2)
}
let iconsByPid = Dictionary(uniqueKeysWithValues: sampleApps.enumerated().map { appIndex, app in
    (pid(ofApp: appIndex), NSWorkspace.shared.icon(forFile: app.bundle))
})

// MARK: - 2. The wheel ⌘Tab opens over them

let windows = Array(allWindows.prefix(windowCount))
let wheel = OpenWheel(windows: windows, chosenIndex: chosen, restingMouse: nil)

// MARK: - 3. Their pictures

/// A made-up still of a window, in the size and pixel layout WindowPreviews takes one at: the window's shape fitted into
/// the centre's slot, ×2, in ScreenCaptureKit's BGRA. A window with its title bar and three buttons, a sidebar and some
/// lines of text, over a soft gradient (S6, 2026-12-12); `page` and `pageEnd` are the gradient's colours (decision 66: a
/// colour and a shape per window, so the slices tell apart).
@MainActor
func sampleStill(of window: CGSize, page: UInt32, pageEnd: UInt32) -> CGImage? {
    let points = WheelGeometry.fitted(window, into: CentreView.pictureSlotSize)
    let (width, height) = (Int((points.width * 2).rounded()), Int((points.height * 2).rounded()))
    guard let sRGB = CGColorSpace(name: CGColorSpace.sRGB),
          let context = CGContext(
              data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: sRGB,
              bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
          ),
          let body = CGGradient(
              colorsSpace: sRGB, colors: [NSColor(rgb: page), NSColor(rgb: pageEnd)].map(\.cgColor) as CFArray,
              locations: [0, 1]
          )
    else { return nil }
    let titleBarTop = CGFloat(height)
    let titleBarHeight: CGFloat = 22
    // y grows upward: the title bar is at the top.
    context.drawLinearGradient(
        body, start: CGPoint(x: 0, y: height), end: CGPoint(x: width, y: 0), options: [.drawsAfterEndLocation]
    )
    context.setFillColor(NSColor(rgb: 0xE9ECF2).cgColor)
    context.fill(CGRect(x: 0, y: 0, width: 64, height: titleBarTop - titleBarHeight))
    context.setFillColor(NSColor(rgb: 0xDDE1E8).cgColor)
    context.fill(CGRect(x: 0, y: titleBarTop - titleBarHeight, width: CGFloat(width), height: titleBarHeight))
    for (place, colour) in ([0xFF5F57, 0xFEBC2E, 0x28C840] as [UInt32]).enumerated() {
        context.setFillColor(NSColor(rgb: colour).cgColor)
        context.fillEllipse(in: CGRect(x: 9 + CGFloat(place) * 15, y: titleBarTop - 16, width: 10, height: 10))
    }
    // Lines of text: the sidebar's short ones, the page's long ones.
    context.setFillColor(NSColor(rgb: 0x8C96A8).cgColor)
    for line in 0..<6 {
        let y = titleBarTop - titleBarHeight - 18 - CGFloat(line) * 18
        context.fill(CGRect(x: 10, y: y, width: 40, height: 6))
        context.fill(CGRect(x: 78, y: y, width: line.isMultiple(of: 2) ? 150 : 118, height: 6))
    }
    return context.makeImage()
}

/// A full-screen window, a wide and low one, a tall one, then again, in six colours.
let shapes = [CGSize(width: 1710, height: 1073), CGSize(width: 1240, height: 600), CGSize(width: 600, height: 780)]
let pages: [(UInt32, UInt32)] = [
    (0x1E2430, 0x0F141D), (0xF7F8FB, 0xDCE6F5), (0xD4EBC6, 0xA9D3A0), (0xFFFFFF, 0xF4EBD3), (0xE9F1FF, 0x9CC3FF),
    (0xFFF6D6, 0xFFE08A),
]
// The same rules as in the app: each window on the list is asked for, and each answer is that window's picture.
let opened = WindowPictures<CGImage>().opened(on: windows, screenRecordingIsGranted: arguments[4] == "picture")
let pictures = opened.take.dropLast().enumerated().reduce(opened.state) { pictures, next in
    let (shape, page) = (shapes[next.offset % shapes.count], pages[next.offset % pages.count])
    return pictures.answered(next.element, with: sampleStill(of: shape, page: page.0, pageEnd: page.1))
}

// MARK: - 4. The screen under it

/// The prototype page's background, `linear-gradient(135deg, #1d2b44 0%, #3a2b4f 45%, #6b3b45 100%)`: from the top left
/// corner to the bottom right one (y grows upward here).
final class PrototypeBackground: NSView {
    override func draw(_ dirtyRect: NSRect) {
        let colours = [NSColor(rgb: 0x1D2B44), NSColor(rgb: 0x3A2B4F), NSColor(rgb: 0x6B3B45)].map(\.cgColor) as CFArray
        guard let context = NSGraphicsContext.current?.cgContext,
              let gradient = CGGradient(
                  colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colours, locations: [0, 0.45, 1]
              )
        else { return }
        context.drawLinearGradient(
            gradient, start: CGPoint(x: bounds.minX, y: bounds.maxY), end: CGPoint(x: bounds.maxX, y: bounds.minY),
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        )
    }
}

// The wheel with 70 pt of screen around it.
let screenSide = Settings.wheelSize + 140
let screen = PrototypeBackground(frame: NSRect(x: 0, y: 0, width: screenSide, height: screenSide))
let wheelView = WheelView(iconOfApp: { iconsByPid[$0] })
let overlay = WheelOverlay(wheelView: wheelView)
overlay.frame = screen.bounds
screen.addSubview(overlay)
wheelView.show(WheelPicture(of: wheel))
wheelView.showWindowPictures(pictures)

// MARK: - 5. The PNG, at 2x as on a Retina screen

let scale = 2
// sRGB, as the colours are written and as the browser draws the prototype, so the two renders compare.
guard let bitmap = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: Int(screen.bounds.width) * scale, pixelsHigh: Int(screen.bounds.height) * scale,
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
    bytesPerRow: 0, bitsPerPixel: 0
)?.retagging(with: .sRGB) else {
    FileHandle.standardError.write(Data("render-wheel: no bitmap\n".utf8))
    exit(1)
}
bitmap.size = screen.bounds.size
screen.cacheDisplay(in: screen.bounds, to: bitmap)

do {
    guard let png = bitmap.representation(using: .png, properties: [:]) else { throw CocoaError(.fileWriteUnknown) }
    try png.write(to: URL(fileURLWithPath: arguments[1]))
    print("rendered: \(arguments[1]) (\(windowCount) windows, window \(chosen + 1) chosen, \(arguments[4]))")
} catch {
    FileHandle.standardError.write(Data("render-wheel: could not write \(arguments[1]): \(error)\n".utf8))
    exit(1)
}
