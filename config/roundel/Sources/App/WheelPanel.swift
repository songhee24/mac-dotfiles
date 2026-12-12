import AppKit

/// The wheel on screen (decision 13; S5, 2026-12-12): a borderless panel over the whole screen that holds the mouse,
/// dimming it lightly, with the wheel in its middle. It never takes the focus: it does not activate Roundel and never
/// becomes the key window, so the front app keeps its key window, and the wheel's keys come from the key tap. The
/// mouse reaches it all the same: its moves and a click become the switcher's events (decision 9).
///
/// The wheel shows a picture of each window (decision 66; ← S6: of the chosen one, in the centre). The panel tells
/// WindowPreviews which windows the wheel is over, when it opens and on every redraw, and hands the pictures it gets
/// back to the wheel's views; the Switcher knows nothing of them.
///
/// The file reads in the order of one wheel: made once, hidden · the first pictures · shown on the mouse's screen ·
/// redrawn · hidden · the mouse (WheelOverlay).
@MainActor
final class WheelPanel {
    /// The mouse moved (with the wheel's centre) or clicked, as the switcher's event.
    var onMouse: @MainActor (SwitcherEvent) -> Void = { _ in }
    /// Screen Recording as the wheel found it on opening (S6 review LOW-1, 2026-12-12); main.swift hands it to
    /// Permissions.
    var onScreenRecordingChecked: @MainActor (Bool) -> Void = { _ in }

    private let wheelView = WheelView(iconOfApp: { NSRunningApplication(processIdentifier: $0)?.icon })
    private let previews = WindowPreviews()
    private let overlay: WheelOverlay
    private let panel: NeverKeyPanel

    init() {
        overlay = WheelOverlay(wheelView: wheelView)
        panel = NeverKeyPanel(
            contentRect: NSScreen.main?.frame ?? .zero, styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: true
        )
        // Above every window, the menu bar and the Dock, on whichever desktop is on screen, full-screen ones too.
        panel.level = .screenSaver
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        // See-through: only the dim and the wheel show.
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        // It comes and goes at once (no fade), and stays when another app is activated under it.
        panel.animationBehavior = .none
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.contentView = overlay
        overlay.onMouse = { [weak self] event in self?.onMouse(event) }
        previews.onChange = { [wheelView] pictures in wheelView.showWindowPictures(pictures) }
        previews.onScreenRecordingChecked = { [weak self] isGranted in self?.onScreenRecordingChecked(isGranted) }
    }

    // MARK: - Shown, redrawn, hidden

    /// Roundel has started: these windows' pictures are taken now, so the first wheel shows them at once (decision 68).
    func takeFirstPictures(of windows: [WindowEntry]) {
        previews.wheelOpened(over: windows)
    }

    /// A wheel opens over `windows`: it is drawn first, then the panel covers the screen that holds the mouse.
    func show(_ picture: WheelPicture, over windows: [WindowEntry]) {
        wheelView.forgetIcons()
        wheelView.show(picture)
        // Each window starts with the picture it had on the last wheel; the new ones come after this step.
        previews.wheelOpened(over: windows)
        if let screen = Self.screenHoldingTheMouse() { panel.setFrame(screen.frame, display: false) }
        // Drawn and handed to the window server before the panel is ordered in, so its first frame on screen is this
        // wheel, never the last one (UNCONFIRMED until the live check; 2026-12-12).
        panel.displayIfNeeded()
        CATransaction.flush()
        panel.orderFrontRegardless()
    }

    /// The open wheel changed: the views redraw in place (WheelView). `windows` is its list, which an action key may
    /// have changed (S7, decision 47): a window it brought gets its picture too.
    func redraw(_ picture: WheelPicture, over windows: [WindowEntry]) {
        wheelView.show(picture)
        previews.wheelShows(windows)
    }

    func hide() {
        panel.orderOut(nil)
    }

    /// The screen under the pointer; the main screen when no screen's frame holds it (on an edge between two).
    private static func screenHoldingTheMouse() -> NSScreen? {
        let mouse = NSEvent.mouseLocation
        return NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
    }
}

/// A panel that never becomes the key or the main window, so neither showing it nor clicking it moves the focus.
private final class NeverKeyPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// The panel's content: the light dim over the whole screen, the wheel in its middle, and the mouse. Every mouse event
/// on the panel is its own: the wheel's views only draw.
///
/// tools/render-wheel draws this view too, so the look check shows the dim as the screen does.
@MainActor
final class WheelOverlay: NSView {
    var onMouse: @MainActor (SwitcherEvent) -> Void = { _ in }

    private let wheelView: WheelView

    init(wheelView: WheelView) {
        self.wheelView = wheelView
        super.init(frame: wheelView.frame)
        addSubview(wheelView)
        // A panel that is never key gets no mouse-moved events from AppKit; a tracking area that is always active
        // does (2026-12-12; UNCONFIRMED until the S5 live check). `.inVisibleRect` keeps it as large as the view.
        addTrackingArea(NSTrackingArea(
            rect: .zero, options: [.mouseMoved, .activeAlways, .inVisibleRect], owner: self, userInfo: nil
        ))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    /// The wheel stays in the middle of the screen; whole points keep it sharp.
    override func resizeSubviews(withOldSize oldSize: NSSize) {
        wheelView.setFrameOrigin(NSPoint(
            x: ((bounds.width - wheelView.frame.width) / 2).rounded(),
            y: ((bounds.height - wheelView.frame.height) / 2).rounded()
        ))
    }

    /// 2026-12-12 (S5): the brief's "dims the screen lightly", in variant A's colour. The prototype's A2 has no dim
    /// (its overlay's class `a2` matches no CSS rule); UNCONFIRMED which one he wants until his look check
    /// (decision 40).
    static let dim = NSColor(rgb: 0x05080E, alpha: 0.35)

    override func draw(_ dirtyRect: NSRect) {
        Self.dim.setFill()
        // Over what lies under it (`fill()` alone would copy the dim in, replacing it).
        dirtyRect.fill(using: .sourceOver)
    }

    // MARK: - The mouse

    override func hitTest(_ point: NSPoint) -> NSView? {
        super.hitTest(point) == nil ? nil : self
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    /// Where the pointer is, read as the hotkey read it when the wheel opened (`NSEvent.mouseLocation`): a mouse that
    /// has not moved gives the same point, so it picks nothing (decision 9, in Core).
    override func mouseMoved(with event: NSEvent) {
        reportMouse()
    }

    /// Moving with the button down picks too; the release then commits on the slice under it.
    override func mouseDragged(with event: NSEvent) {
        reportMouse()
    }

    /// Taken here, so nothing under the panel sees it; the click commits on the release.
    override func mouseDown(with event: NSEvent) {}

    /// A click commits (the prototype's click on the overlay), on the release: the window switched to then never gets
    /// a lone mouse-up.
    override func mouseUp(with event: NSEvent) {
        onMouse(.click)
    }

    private func reportMouse() {
        guard let window else { return }
        let wheelOnScreen = window.convertToScreen(convert(wheelView.frame, to: nil))
        onMouse(.mouseAt(NSEvent.mouseLocation, wheelCentre: CGPoint(x: wheelOnScreen.midX, y: wheelOnScreen.midY)))
    }
}
