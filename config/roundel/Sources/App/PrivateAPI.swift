import ApplicationServices
import Darwin
import Foundation

/// Every macOS call Roundel cannot make the public way, in one place (decision 5; S4, 2026-12-12).
///
/// PRIVATE: Apple does not document these, and any macOS update may change or remove them. None is linked: each is
/// looked up by name (dlsym) when first needed, so Roundel still starts when one is gone. A missing one is logged once
/// and Roundel goes on with less:
///   - the SkyLight front calls: WindowFocus activates the app the public way;
///   - the desktop lookups: the merge counts every window-server window as ordered in and on a desktop, and one on
///     screen as on the desktop in use;
///   - the two system-hotkey calls: macOS's own switcher stays on and answers ⌘Tab, so the wheel never opens;
///   - `_AXUIElementGetWindow` has no public way at all: AX's windows have no ids and are skipped, so the list keeps
///     only the windows on other desktops, and the recent order holds only the windows Roundel itself switched to,
///     since the Switcher touches each window it focuses (S4 review L4, 2026-12-12; S4 re-check LOW-2, the same day
///     ← "the recent order stays empty");
///   - `_AXUIElementCreateWithRemoteToken`: for a window on another desktop that Roundel has not seen on screen yet,
///     WindowFocus activates its app, and W, M and F do nothing.
///
/// All eleven were found by name on macOS 27.0.1 (2026-12-12). Their arguments are the ones open-source window managers
/// rely on (yabai, MIT); the code here is written fresh (AltTab, which makes the same calls, is GPL-3).
/// `SLSWindowIsOrderedIn`'s were read by the S4 review's probe: 1 for every real window, 0 for the hidden overlays.
@MainActor
enum PrivateAPI {
    // MARK: - A window's id from its AX element, and an element by its number
    // (Both on any thread: AXWindowReader asks several apps at the same moment.)

    /// The window server's id of an AX window: the id the window server's list and SkyLight use.
    nonisolated static func windowID(of window: AXUIElement) -> CGWindowID? {
        guard let getWindow else { return nil }
        var windowID: CGWindowID = 0
        guard getWindow(window, &windowID) == .success, windowID != 0 else { return nil }
        return windowID
    }

    /// The app's AX element with this number, also when the app has no such element: the first question to it then
    /// fails. This way a window on another desktop can be reached, which AX does not list. The element is named by 20
    /// bytes: the app's pid, a zero, "coco", and the number (the layout yabai uses).
    nonisolated static func element(number: UInt64, in pid: pid_t) -> AXUIElement? {
        guard let createWithRemoteToken else { return nil }
        var token = Data()
        for field in [pid, 0, 0x636F_636F] { withUnsafeBytes(of: field) { token.append(contentsOf: $0) } }
        withUnsafeBytes(of: number) { token.append(contentsOf: $0) }
        return createWithRemoteToken(token as CFData)?.takeRetainedValue()
    }

    // MARK: - Whether the window server shows a window, and on which desktop

    /// Whether the window server shows the window (it is ordered in), on whichever desktop. An app may keep a window
    /// ordered out that still has a desktop (S4 review H1, measured: Chrome's 1350 × 258 overlay on Desktop 2), and ⌘H
    /// orders all of an app's windows out (UNCONFIRMED, not measured yet: decision 33's known limit, which the S4 live
    /// gate's ⌘H line settles). Unknown (the call is missing or fails) counts as yes, as below.
    static func isOrderedIn(_ windowID: CGWindowID) -> Bool {
        guard let mainConnectionID, let windowIsOrderedIn else { return true }
        var orderedIn: UInt8 = 0
        guard windowIsOrderedIn(mainConnectionID(), windowID, &orderedIn) == success else { return true }
        return orderedIn != 0
    }

    /// Whether the window is on some desktop (a Space). A window closed to the menu bar is ordered out: the window
    /// server still lists it, on no desktop. Unknown (the call is missing or fails) counts as yes, so a window on
    /// another desktop is never lost; the price is that a closed window may show.
    static func isOnADesktop(_ windowID: CGWindowID) -> Bool {
        desktops(of: windowID).map { !$0.isEmpty } ?? true
    }

    /// The desktops the window is on, by macOS's numbers for them; nil when the call is missing or fails, or its answer
    /// cannot be read.
    static func desktops(of windowID: CGWindowID) -> Set<Int>? {
        guard let mainConnectionID, let copySpacesForWindows,
              let spaces = copySpacesForWindows(mainConnectionID(), allSpaces, [NSNumber(value: windowID)] as CFArray)
        else { return nil }
        return (spaces.takeRetainedValue() as? [Int]).map { Set($0) }
    }

    /// The desktop in use on each screen; nil when the call is missing or fails, empty when its answer cannot be read.
    /// While macOS slides to another desktop the old one stays in use until the slide ends, about 0.4 s after the
    /// switch (measured 2026-12-12, decision 68; the lookup above has an option for "current" desktops only, but during
    /// a slide it counts both).
    static func desktopsInUse() -> Set<Int>? {
        guard let mainConnectionID, let copyManagedDisplaySpaces,
              let screens = copyManagedDisplaySpaces(mainConnectionID())?.takeRetainedValue() as? [[String: Any]]
        else { return nil }
        return Set(screens.compactMap { ($0["Current Space"] as? [String: Any])?["ManagedSpaceID"] as? Int })
    }

    // MARK: - Bringing one window to the front, on whichever desktop

    /// Makes the window's app the front app, with this window in front and key. macOS stays on the desktop on screen:
    /// it goes to the window's desktop only when the window is raised too (WindowFocus, decision 62). False when a
    /// call is missing or fails; the caller then activates the app the public way.
    static func bringToFront(windowID: CGWindowID, of pid: pid_t) -> Bool {
        guard let getProcessForPID, let setFrontProcess, let postEventRecord else { return false }
        var process = ProcessSerialNumber()
        guard getProcessForPID(pid, &process) == noErr,
              setFrontProcess(&process, windowID, userGenerated) == success
        else { return false }

        // The app makes the window key on a pair of event records, posted in this order.
        for phase: UInt8 in [1, 2] {
            var record = makeKeyWindowRecord(windowID, phase: phase)
            guard postEventRecord(&process, &record) == success else { return false }
        }
        return true
    }

    /// The event record that tells an app to make one of its windows key: 0xF8 bytes; its length at 0x04, the phase
    /// at 0x08 (1, then 2), ones in 0x20–0x2F, 0x10 at 0x3A, the window id at 0x3C. What each byte means beyond that
    /// is not known; this is the layout the window managers above post.
    private static func makeKeyWindowRecord(_ windowID: CGWindowID, phase: UInt8) -> [UInt8] {
        var record = [UInt8](repeating: 0, count: 0xF8)
        record[0x04] = 0xF8
        record[0x08] = phase
        record.replaceSubrange(0x20..<0x30, with: repeatElement(0xFF, count: 0x10))
        record[0x3A] = 0x10
        withUnsafeBytes(of: windowID.littleEndian) { record.replaceSubrange(0x3C..<0x40, with: $0) }
        return record
    }

    // MARK: - macOS's own ⌘Tab switcher

    /// Turns macOS's own ⌘Tab and ⌘⇧Tab on or off (decision 58). They stay as set after the process that set them ends.
    static func turnSystemSwitcher(on isOn: Bool) {
        guard let systemHotkeyIsOn, let setSystemHotkey else { return }
        // Already so: nothing to do and nothing to log, as this is asked whenever any app quits.
        guard systemSwitcherHotkeys.contains(where: { systemHotkeyIsOn($0) != isOn }) else { return }

        let statuses = systemSwitcherHotkeys.map { setSystemHotkey($0, isOn) }
        log("macOS's own ⌘Tab switcher: turned \(isOn ? "on" : "off") (statuses \(statuses))")
    }

    /// macOS's numbers for its own ⌘Tab and ⌘⇧Tab (read on 27.0.1, 2026-12-12: the Tab key with ⌘, and with ⌘⇧).
    private static let systemSwitcherHotkeys: [Int32] = [1, 2]

    // MARK: - The calls, looked up by name

    private typealias GetWindow = @convention(c) (AXUIElement, UnsafeMutablePointer<CGWindowID>) -> AXError
    private typealias CreateWithRemoteToken = @convention(c) (CFData) -> Unmanaged<AXUIElement>?
    private typealias MainConnectionID = @convention(c) () -> Int32
    private typealias WindowIsOrderedIn = @convention(c) (Int32, CGWindowID, UnsafeMutablePointer<UInt8>) -> Int32
    private typealias CopySpacesForWindows = @convention(c) (Int32, Int32, CFArray) -> Unmanaged<CFArray>?
    private typealias CopyManagedDisplaySpaces = @convention(c) (Int32) -> Unmanaged<CFArray>?
    /// Public, but deprecated since macOS 10.9 and so not callable from Swift: looked up by name like the rest.
    private typealias GetProcessForPID = @convention(c) (pid_t, UnsafeMutablePointer<ProcessSerialNumber>) -> OSStatus
    private typealias SetFrontProcess = @convention(c) (
        UnsafeMutablePointer<ProcessSerialNumber>, CGWindowID, UInt32
    ) -> Int32
    private typealias PostEventRecord = @convention(c) (
        UnsafeMutablePointer<ProcessSerialNumber>, UnsafeMutablePointer<UInt8>
    ) -> Int32
    private typealias SystemHotkeyIsOn = @convention(c) (Int32) -> Bool
    private typealias SetSystemHotkey = @convention(c) (Int32, Bool) -> Int32

    nonisolated(unsafe) private static let hiServices = dlopen(
        "/System/Library/Frameworks/ApplicationServices.framework/Frameworks/HIServices.framework/HIServices", RTLD_LAZY
    )
    private static let skyLight = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY)

    nonisolated private static let getWindow = function(
        "_AXUIElementGetWindow", in: hiServices, as: GetWindow.self
    )
    nonisolated private static let createWithRemoteToken = function(
        "_AXUIElementCreateWithRemoteToken", in: hiServices, as: CreateWithRemoteToken.self
    )
    private static let getProcessForPID = function("GetProcessForPID", in: hiServices, as: GetProcessForPID.self)
    private static let mainConnectionID = function("SLSMainConnectionID", in: skyLight, as: MainConnectionID.self)
    private static let windowIsOrderedIn = function(
        "SLSWindowIsOrderedIn", in: skyLight, as: WindowIsOrderedIn.self
    )
    private static let copySpacesForWindows = function(
        "SLSCopySpacesForWindows", in: skyLight, as: CopySpacesForWindows.self
    )
    private static let copyManagedDisplaySpaces = function(
        "SLSCopyManagedDisplaySpaces", in: skyLight, as: CopyManagedDisplaySpaces.self
    )
    private static let setFrontProcess = function(
        "_SLPSSetFrontProcessWithOptions", in: skyLight, as: SetFrontProcess.self
    )
    private static let postEventRecord = function("SLPSPostEventRecordTo", in: skyLight, as: PostEventRecord.self)
    private static let systemHotkeyIsOn = function(
        "SLSIsSymbolicHotKeyEnabled", in: skyLight, as: SystemHotkeyIsOn.self
    )
    private static let setSystemHotkey = function(
        "SLSSetSymbolicHotKeyEnabled", in: skyLight, as: SetSystemHotkey.self
    )

    nonisolated private static func function<Function>(
        _ name: String, in library: UnsafeMutableRawPointer?, as type: Function.Type
    ) -> Function? {
        guard let library, let symbol = dlsym(library, name) else {
            log("private call \(name): not found on this macOS, so Roundel does without it")
            return nil
        }
        return unsafeBitCast(symbol, to: type)
    }

    /// The options the window managers pass: the switch counts as one the user made (kCPSUserGenerated).
    private static let userGenerated: UInt32 = 0x200
    /// Every desktop, the one on screen and the others (current, others and user Spaces).
    private static let allSpaces: Int32 = 0x7
    private static let success: Int32 = 0
}
