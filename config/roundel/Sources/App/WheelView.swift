import AppKit

/// The wheel: a dark glass ring with one slice per window of the page, the chosen slice lit by a blue wedge and a
/// glowing rim, each slice's content (SliceView) and the centre (CentreView) on top (S5, 2026-12-12). It draws one
/// WheelPicture, with the pictures of its windows (decision 66), and keeps its views from one picture to the next, so a
/// redraw changes only what changed, in place: cycling never flickers, and the slices move only when their count
/// changes.
///
/// The look spec is prototype/roundel-prototype.html, variant A2 (`wheelA2()`), in the size of look 4 of
/// prototype/slice-pictures.html: a 620 pt square, the ring between the radii 126 and 300 (Settings, decision 69). The
/// prototypes' y grows downward, this view's upward (AppKit, WheelGeometry).
///
/// The file reads in the order of a redraw: the picture comes in (this view) · the ring, its dividers, the chosen
/// slice's wedge and rim (RingDrawing, below) · then AppKit draws the slices and the centre on top.
@MainActor
final class WheelView: NSView {
    private var picture: WheelPicture?
    private var windowPictures = WindowPictures<CGImage>()
    private var sliceViews: [SliceView] = []
    private let centreView = CentreView()
    private let iconOfApp: (pid_t) -> NSImage?
    /// The icons of the open wheel, by app. `NSRunningApplication.icon` hands out a new image on every call, and a
    /// slice redraws when its image changes; kept for the whole open wheel, the images stay the same, so a Tab redraws
    /// only the two slices whose chosen look changes. Measured 2026-12-12: about 0.9 ms to look up and draw an icon
    /// afresh, about 8 ms for an app's first icon in the process (UNCONFIRMED on the first open after login,
    /// decision 40).
    private var iconsWhileOpen: [pid_t: NSImage] = [:]

    /// `iconOfApp`: the app's icon by pid (the app: NSRunningApplication; tools/render-wheel: the app bundles).
    init(iconOfApp: @escaping (pid_t) -> NSImage?) {
        self.iconOfApp = iconOfApp
        super.init(frame: NSRect(x: 0, y: 0, width: Settings.wheelSize, height: Settings.wheelSize))
        centreView.setFrameOrigin(NSPoint(
            x: ((bounds.width - centreView.frame.width) / 2).rounded(),
            y: ((bounds.height - centreView.frame.height) / 2).rounded()
        ))
        addSubview(centreView)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    // MARK: - The picture comes in

    /// A new wheel opens: its icons are looked up again, since a pid may belong to another app by now.
    func forgetIcons() {
        iconsWhileOpen = [:]
    }

    func show(_ picture: WheelPicture) {
        if picture.slices.count != self.picture?.slices.count { placeSliceViews(for: picture.slices) }
        self.picture = picture
        showWindows()
        needsDisplay = true
    }

    /// The windows' pictures changed (decision 66; WindowPreviews): only a slice and a centre whose own picture changed
    /// redraw.
    func showWindowPictures(_ windowPictures: WindowPictures<CGImage>) {
        self.windowPictures = windowPictures
        showWindows()
    }

    private func showWindows() {
        guard let picture else { return }
        for (place, slice) in picture.slices.enumerated() {
            let isChosen = place == picture.chosenSlice
            sliceViews[place].show(
                slice, isChosen: isChosen, icon: icon(of: slice.pid), still: windowPictures.picture(of: slice.windowID),
                pictureBox: Settings.slicePictureBox(sliceCount: picture.slices.count, isChosen: isChosen)
            )
        }
        centreView.show(
            picture.centre, pageDots: picture.pageDots, icon: picture.centre.flatMap { icon(of: $0.pid) },
            still: windowPictures.picture(of: picture.centre?.windowID)
        )
    }

    /// One box per slice, on the slice's point in the middle of the ring; boxes left over are hidden. Their places
    /// depend only on the slice count, so they change only with it.
    private func placeSliceViews(for slices: [WheelPicture.Slice]) {
        while sliceViews.count < slices.count {
            let sliceView = SliceView()
            addSubview(sliceView, positioned: .below, relativeTo: centreView)
            sliceViews.append(sliceView)
        }

        let middle = CGPoint(x: bounds.midX, y: bounds.midY)
        for (place, sliceView) in sliceViews.enumerated() {
            sliceView.isHidden = place >= slices.count
            guard place < slices.count else { continue }
            let point = WheelGeometry.point(
                atDegrees: slices[place].angles.centre, radius: RingDrawing.iconRadius, centre: middle
            )
            // Whole points keep each icon on the pixel grid, so it stays sharp.
            sliceView.setFrameOrigin(NSPoint(
                x: (point.x - SliceView.side / 2).rounded(), y: (point.y - SliceView.side / 2).rounded()
            ))
        }
    }

    private func icon(of pid: pid_t) -> NSImage? {
        if let icon = iconsWhileOpen[pid] { return icon }
        let icon = iconOfApp(pid)
        iconsWhileOpen[pid] = icon
        return icon
    }

    // MARK: - Drawing

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        let middle = CGPoint(x: bounds.midX, y: bounds.midY)

        RingDrawing.drawRing(in: context, around: middle)
        guard let picture else { return }
        RingDrawing.drawDividers(at: picture.dividers, in: context, around: middle)
        if let chosen = picture.chosenSlice, picture.slices.indices.contains(chosen) {
            RingDrawing.drawWedge(over: picture.slices[chosen].angles, in: context, around: middle)
            RingDrawing.drawRim(over: picture.slices[chosen].angles, in: context, around: middle)
        }
    }
}

/// The ring's drawing, in the order WheelView calls it, with the look spec's numbers and colours (`wheelA2()`).
///
/// Angles are WheelGeometry's degrees clockwise from the top. Core Graphics measures an arc's angle from the x axis,
/// growing counter-clockwise, so `arcAngle` is `90 − degrees` and a slice is drawn clockwise (WheelGeometry's note).
@MainActor
private enum RingDrawing {
    /// The icons sit in the middle of the ring: `(r1 + r2) / 2`.
    static let iconRadius = (Settings.innerRadius + Settings.outerRadius) / 2

    /// The dark glass disc out to the outer radius (`ga2`) and its faint edge. The centre's disc covers its middle.
    static func drawRing(in context: CGContext, around middle: CGPoint) {
        let radius = Settings.outerRadius
        let disc = CGPath(
            ellipseIn: CGRect(x: middle.x - radius, y: middle.y - radius, width: 2 * radius, height: 2 * radius),
            transform: nil
        )
        context.saveGState()
        context.addPath(disc)
        context.clip()
        context.drawRadialGradient(
            glass, startCenter: middle, startRadius: 0, endCenter: middle, endRadius: radius, options: []
        )
        context.restoreGState()

        context.addPath(disc)
        context.setStrokeColor(ringEdge.cgColor)
        context.setLineWidth(1)
        context.strokePath()
    }

    /// A thin line across the ring at each of WheelPicture's divider angles.
    static func drawDividers(at angles: [CGFloat], in context: CGContext, around middle: CGPoint) {
        for degrees in angles {
            context.move(to: WheelGeometry.point(atDegrees: degrees, radius: Settings.innerRadius, centre: middle))
            context.addLine(to: WheelGeometry.point(atDegrees: degrees, radius: Settings.outerRadius, centre: middle))
        }
        context.setStrokeColor(divider.cgColor)
        context.setLineWidth(1)
        context.strokePath()
    }

    /// The chosen slice's blue wedge (`hi2`). Its gradient spans the wedge's own box, as SVG's default
    /// objectBoundingBox does: a circle stretched over the box, faint blue out to 45 %, brighter towards the box's
    /// edge, so the wedge glows along its outer edge and its sides.
    static func drawWedge(over angles: SliceAngles, in context: CGContext, around middle: CGPoint) {
        let wedge = ringSector(from: angles.start, to: angles.end, around: middle)
        let box = wedge.boundingBoxOfPath

        context.saveGState()
        context.addPath(wedge)
        context.clip()
        context.translateBy(x: box.midX, y: box.midY)
        context.scaleBy(x: box.width / 2, y: box.height / 2)
        context.drawRadialGradient(
            wedgeLight, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 1,
            options: .drawsAfterEndLocation
        )
        context.restoreGState()
    }

    /// The chosen slice's glowing rim: an arc 3 pt inside the outer edge, 2° in from each side, of which the prototype
    /// shows only the blur. Core Graphics has no blur, so the glow is nested round-capped strokes, widest and faintest
    /// first, that add up to the blur's profile (`glowLayers`).
    static func drawRim(over angles: SliceAngles, in context: CGContext, around middle: CGPoint) {
        let radius = Settings.outerRadius - 3
        let rim = CGMutablePath()
        if angles.end - angles.start >= 360 {
            // 2026-12-12 (S5 review MEDIUM-1): a lone slice is the whole ring, so its rim is a closed circle. ← it was
            // the arc below, 356° with its 4° gap at the bottom: a notch where nothing ends.
            rim.addEllipse(in: CGRect(origin: middle, size: .zero).insetBy(dx: -radius, dy: -radius))
        } else {
            rim.addArc(
                center: middle, radius: radius,
                startAngle: arcAngle(angles.start + 2), endAngle: arcAngle(angles.end - 2), clockwise: true
            )
        }

        context.saveGState()
        context.setLineCap(.round)
        for layer in glowLayers {
            context.addPath(rim)
            context.setStrokeColor(rimColour.withAlphaComponent(layer.alpha).cgColor)
            context.setLineWidth(layer.width)
            context.strokePath()
        }
        context.restoreGState()
    }

    /// The ring between the two radii from `start` to `end` degrees: the outer arc clockwise, then the inner one back.
    private static func ringSector(from start: CGFloat, to end: CGFloat, around middle: CGPoint) -> CGPath {
        let sector = CGMutablePath()
        sector.addArc(
            center: middle, radius: Settings.outerRadius,
            startAngle: arcAngle(start), endAngle: arcAngle(end), clockwise: true
        )
        sector.addArc(
            center: middle, radius: Settings.innerRadius,
            startAngle: arcAngle(end), endAngle: arcAngle(start), clockwise: false
        )
        sector.closeSubpath()
        return sector
    }

    /// WheelGeometry's degrees (clockwise from the top) as Core Graphics' arc angle, in radians.
    private static func arcAngle(_ degrees: CGFloat) -> CGFloat {
        (90 - degrees) * .pi / 180
    }

    // MARK: - The look spec's colours

    /// `ga2`: #151b26 at .92 out to 60 % of the radius, then towards #0c1018 at .96 at the edge.
    private static let glass = gradient([
        (0, NSColor(rgb: 0x151B26, alpha: 0.92)), (0.6, NSColor(rgb: 0x151B26, alpha: 0.92)),
        (1, NSColor(rgb: 0x0C1018, alpha: 0.96)),
    ])
    private static let ringEdge = NSColor(rgb: 0xFFFFFF, alpha: 0.12)
    private static let divider = NSColor(rgb: 0xFFFFFF, alpha: 0.08)
    /// `hi2`: #5b9dff at .05 out to 45 %, then towards #8ab8ff at .55 at 100 % and beyond.
    private static let wedgeLight = gradient([
        (0, NSColor(rgb: 0x5B9DFF, alpha: 0.05)), (0.45, NSColor(rgb: 0x5B9DFF, alpha: 0.05)),
        (1, NSColor(rgb: 0x8AB8FF, alpha: 0.55)),
    ])
    private static let rimColour = NSColor(rgb: 0x9CC3FF)

    /// The rim's blur, as strokes. The prototype blurs a w = 3 pt stroke with σ = 3 (`feGaussianBlur
    /// stdDeviation="3"`); at a distance x from the arc that blur's alpha is
    /// ½[erf((x + w/2)/(σ√2)) − erf((x − w/2)/(σ√2))]: 0.38 on the arc, 0.14 at 4.5 pt, under 0.01 at 9 pt. A stroke
    /// of half-width h covers every distance up to h, so with one stroke per 1 pt band out to 9 pt, each stroke's alpha
    /// is what takes the wider strokes under it to the profile in the middle of its band (strokes of one colour add up
    /// as 1 − (1 − a)(1 − b)).
    private static let glowLayers: [(width: CGFloat, alpha: CGFloat)] = {
        let strokeWidth = 3.0, sigma = 3.0
        func blurred(atDistance x: Double) -> Double {
            let spread = sigma * 2.0.squareRoot()
            return (erf((x + strokeWidth / 2) / spread) - erf((x - strokeWidth / 2) / spread)) / 2
        }
        let halfWidths = (1...9).map(Double.init)
        let profile = halfWidths.map { blurred(atDistance: $0 - 0.5) }
        // Widest first: the stroke drawn before band k's is band k + 1's, whose profile value is already under it.
        return halfWidths.indices.reversed().map { band in
            let alreadyUnder = band + 1 < profile.count ? profile[band + 1] : 0
            return (width: CGFloat(2 * halfWidths[band]), alpha: CGFloat(1 - (1 - profile[band]) / (1 - alreadyUnder)))
        }
    }()

    private static func gradient(_ stops: [(location: CGFloat, colour: NSColor)]) -> CGGradient {
        let colours = stops.map(\.colour.cgColor) as CFArray
        // The colours are sRGB (NSColor(rgb:)), and so is the space they are blended in, as in a browser.
        return CGGradient(
            colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colours, locations: stops.map(\.location)
        )!
    }
}
