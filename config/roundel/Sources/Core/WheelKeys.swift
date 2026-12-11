import CoreGraphics

/// The keys of the open wheel: a key press becomes the wheel's event (decisions 3 and 7).
///
/// Keys are matched by their virtual key code, which names the key's place on the keyboard, not its letter,
/// so the Russian layout works the same (its "ц" is the W key). The codes are Apple's kVK_… values
/// (Carbon, HIToolbox/Events.h); Core keeps its own copy so it needs no Carbon, and Tests/WheelKeysTests.swift
/// checks every one against the header.
///
/// 2026-12-12 (S3): named WheelKeys, not the brief's KeyMap: Carbon already has a type KeyMap (the bit array
/// GetKeys fills), and the App imports Carbon.
enum WheelKeys {
    /// The wheel's event for a key pressed while the wheel is open; nil for a key the wheel does not use.
    /// `isRepeat`: the key is held and this press is the keyboard's auto-repeat.
    static func event(forKeyCode keyCode: CGKeyCode, shift: Bool, isRepeat: Bool) -> SwitcherEvent? {
        guard let event = firstPressEvent(forKeyCode: keyCode, shift: shift) else { return nil }

        // 2026-12-12: only the stepping keys repeat, so a held Tab keeps cycling as ⌘Tab does, while a held W
        // closes one window, not one after another. (A held digit would pick the same slice again; Esc and Space
        // have closed the wheel by their first press.)
        guard isRepeat else { return event }
        return steps(event) ? event : nil
    }

    private static func firstPressEvent(forKeyCode keyCode: CGKeyCode, shift: Bool) -> SwitcherEvent? {
        if let digit = digitKeys.firstIndex(of: keyCode).map({ $0 + 1 }) {
            return .digit(digit)
        }
        switch keyCode {
        case tab: return shift ? .shiftTab : .tab
        case leftArrow: return .arrow(.left)
        case rightArrow: return .arrow(.right)
        case escape: return .escape
        case space: return .space
        case w: return .actionKey(.close)
        case m: return .actionKey(.toggleMinimized)
        case q: return .actionKey(.quitApp)
        case h: return .actionKey(.toggleAppHidden)
        case f: return .actionKey(.toggleFullScreen)
        default: return nil
        }
    }

    private static func steps(_ event: SwitcherEvent) -> Bool {
        switch event {
        case .tab, .shiftTab, .arrow: true
        default: false
        }
    }

    private static let tab: CGKeyCode = 0x30
    private static let leftArrow: CGKeyCode = 0x7B
    private static let rightArrow: CGKeyCode = 0x7C
    private static let escape: CGKeyCode = 0x35
    private static let space: CGKeyCode = 0x31
    private static let w: CGKeyCode = 0x0D
    private static let m: CGKeyCode = 0x2E
    private static let q: CGKeyCode = 0x0C
    private static let h: CGKeyCode = 0x04
    private static let f: CGKeyCode = 0x03

    /// The top row's keys 1…9, in that order. The codes are not in order on the keyboard (5 and 6 are swapped).
    private static let digitKeys: [CGKeyCode] = [0x12, 0x13, 0x14, 0x15, 0x17, 0x16, 0x1A, 0x1C, 0x19]
}
