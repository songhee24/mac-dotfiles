import AppKit

// Draws the wheel Roundel shows into a PNG, from his sample windows, without starting Roundel or opening a window:
// the look check of S5 (2026-12-12) against the prototype (prototype/roundel-prototype.html, variant A2). The wheel's
// views draw in `draw(_:)`, so `cacheDisplay` captures what the screen shows. Built and run by tools/render-wheel.sh.
//
// Arguments: <out.png> <chosen index> <window count>. The file reads in the order of one render: the windows · the
// wheel ⌥Tab opens over them · the screen under it · the PNG.

// MARK: - 1. His sample windows

/// The prototype's APPS0: his apps (icons from their bundles), made-up titles, recent first. The 13th window, Terminal,
/// is there only to show a second page (window count 13).
let sampleApps: [(name: String, bundle: String, titles: [String])] = [
    ("Ghostty", "/Applications/Ghostty.app", ["mac-dotfiles — zsh", "fleetx — claude"]),
    ("Google Chrome", "/Applications/Google Chrome.app",
     ["Loadex", "DAT One — Search Loads", "Wheel app switchers for Mac"]),
    ("Telegram", "/Applications/Telegram.app", ["Telegram"]),
    ("Zed", "/Applications/Zed.app", ["mac-dotfiles — clip-bridge.swift"]),
    ("Finder", "/System/Library/CoreServices/Finder.app", ["Screenshots", "Downloads"]),
    ("WhatsApp", "/Applications/WhatsApp.app", ["WhatsApp"]),
    ("Notes", "/System/Applications/Notes.app", ["Notes"]),
    ("Calendar", "/System/Applications/Calendar.app", ["Calendar"]),
    ("Terminal", "/System/Applications/Utilities/Terminal.app", ["~ — zsh"]),
]

let arguments = CommandLine.arguments
guard arguments.count == 4, let chosen = Int(arguments[2]), let windowCount = Int(arguments[3]) else {
    FileHandle.standardError.write(Data("usage: render-wheel <out.png> <chosen index> <window count>\n".utf8))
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

// MARK: - 2. The wheel ⌥Tab opens over them

let wheel = OpenWheel(windows: Array(allWindows.prefix(windowCount)), chosenIndex: chosen, restingMouse: nil)

// MARK: - 3. The screen under it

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

// 640 pt square, as the prototype's render: the 500 pt wheel with some screen around it.
let screen = PrototypeBackground(frame: NSRect(x: 0, y: 0, width: 640, height: 640))
let wheelView = WheelView(iconOfApp: { iconsByPid[$0] })
let overlay = WheelOverlay(wheelView: wheelView)
overlay.frame = screen.bounds
screen.addSubview(overlay)
wheelView.show(WheelPicture(of: wheel))

// MARK: - 4. The PNG, at 2x as on a Retina screen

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
    print("rendered: \(arguments[1]) (\(windowCount) windows, window \(chosen + 1) chosen)")
} catch {
    FileHandle.standardError.write(Data("render-wheel: could not write \(arguments[1]): \(error)\n".utf8))
    exit(1)
}
