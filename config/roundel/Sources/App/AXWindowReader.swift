import ApplicationServices
import os

/// AX's part of the window list (decisions 62 and 63; 2026-12-12): what each app says of its own windows, and the AX
/// element of a window, which the switch to it and the keys W, M and F need.
///
/// An app answers AX when it gets to it. While the Mac is busy an app in the background takes 100 to 250 ms (measured
/// during a build), and asked one after another they held the wheel back by 250 to 620 ms. So every app is asked at
/// the same moment, each on a thread of its own, and the wheel waits a moment at most (`openingWait`). A late app is
/// listed by what it said of its windows before (Core's AppAnswers).
/// ← WindowCatalog asked them in turn, on the main thread:
/// `git show 9052553:config/roundel/Sources/App/WindowCatalog.swift`.
///
/// The file reads in the order of one ⌘Tab: every app is asked · one app answers · the chosen window's element.
final class AXWindowReader: Sendable {
    /// How long one AX call waits for an app's answer; macOS's default is 6 s. main.swift sets it for the whole
    /// process, so FocusTracker's and WindowFocus's calls are bounded too (decision 32).
    static let answerTimeout: Float = 0.25
    /// How long a wheel that opens waits for the apps' answers. On a quiet Mac they all come within 10 ms; on a busy one
    /// a list now and then has a late app.
    static let openingWait = DispatchTimeInterval.milliseconds(30)
    /// How long an open wheel waits when it reads its list again, after an action key (decision 67). After M only the
    /// app can say that its window is in the Dock now: listed by what it said before, the window would be gone from the
    /// wheel, and the next key would act on another one.
    static let rereadingWait = DispatchTimeInterval.milliseconds(250)

    private struct State {
        var answers = AppAnswers()
        /// The element of every window an app has told of, for as long as the window server lists the window: it stays
        /// good when the window's desktop goes off screen, where AX lists the window no more.
        var elements: [CGWindowID: AXUIElement] = [:]
    }
    /// Locked, since the answers come in on the apps' threads.
    private let state = OSAllocatedUnfairLock(uncheckedState: State())

    // MARK: - Every app is asked

    /// The windows AX lists for these apps (the ones on the desktop on screen, and the minimized ones), and the apps
    /// that have not answered within `wait`. `serverWindows`: every window the window server listed just before.
    func windows(
        of apps: [RunningApp], serverWindows: [ServerWindowInfo], within wait: DispatchTimeInterval
    ) -> (windows: [AXWindowInfo], lateApps: Set<pid_t>) {
        let openWindowIDs = Set(serverWindows.map(\.windowID))
        let read = state.withLockUnchecked { state in
            state.answers = state.answers.asking(apps.map(\.pid), openWindowIDs: openWindowIDs)
            state.elements = state.elements.filter { openWindowIDs.contains($0.key) }
            return state.answers.read
        }

        let asked = DispatchGroup()
        for app in apps {
            DispatchQueue.global(qos: .userInteractive).async(group: asked) { [state] in
                guard let windows = Self.ask(app) else { return }
                state.withLockUnchecked { state in
                    state.answers = state.answers.adding(windows.map(\.info), from: app.pid, toRead: read)
                    for window in windows { state.elements[window.info.windowID] = window.element }
                }
            }
        }
        _ = asked.wait(timeout: .now() + wait)

        let answers = state.withLockUnchecked { $0.answers }
        let lateApps = Set(answers.late)
        if !lateApps.isEmpty {
            let names = apps.filter { lateApps.contains($0.pid) }.map(\.name).joined(separator: ", ")
            log("list: late with their answer, so listed by what they said before: \(names)")
        }
        let windowIDsOnScreen = Set(serverWindows.filter(\.isOnScreen).map(\.windowID))
        return (answers.windows(isOnScreen: windowIDsOnScreen.contains), lateApps)
    }

    // MARK: - One app answers

    /// The app's windows, each with its element. Nil when the app stopped answering: what it said before then stays,
    /// and no further question to it is made, as each would take `answerTimeout` again (S4 review L2, decision 38).
    private static func ask(_ app: RunningApp) -> [(info: AXWindowInfo, element: AXUIElement)]? {
        var value: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(
            AXUIElementCreateApplication(app.pid), kAXWindowsAttribute as CFString, &value
        )
        guard status != .cannotComplete else { return nil }

        var windows: [(info: AXWindowInfo, element: AXUIElement)] = []
        for element in value as? [AXUIElement] ?? [] {
            guard let attributes = readAttributes(of: element) else { return nil }
            // A window without an id can be neither focused nor told apart from the server's copy of it.
            guard let windowID = PrivateAPI.windowID(of: element) else { continue }
            let info = AXWindowInfo(
                windowID: windowID, pid: app.pid, role: attributes.role, subrole: attributes.subrole,
                title: attributes.title, isMinimized: attributes.isMinimized
            )
            windows.append((info, element))
        }
        return windows
    }

    /// Role, subrole, title and minimized, in one AX request; nil when the app did not answer in time. An attribute
    /// the window lacks reads as nil (AX puts an error value in its place).
    private static func readAttributes(
        of window: AXUIElement
    ) -> (role: String?, subrole: String?, title: String, isMinimized: Bool)? {
        let names = [kAXRoleAttribute, kAXSubroleAttribute, kAXTitleAttribute, kAXMinimizedAttribute]
        var values: CFArray?
        let status = AXUIElementCopyMultipleAttributeValues(
            window, names as CFArray, AXCopyMultipleAttributeOptions(rawValue: 0), &values
        )
        guard status != .cannotComplete else { return nil }
        let read = values as? [Any] ?? []
        func value<Value>(_ index: Int) -> Value? {
            read.indices.contains(index) ? read[index] as? Value : nil
        }
        return (role: value(0), subrole: value(1), title: value(2) ?? "", isMinimized: value(3) ?? false)
    }

    // MARK: - The chosen window's element

    /// The window's AX element, on whichever desktop the window is. AX lists no window of another desktop, so the
    /// element is the one its app gave while the window was on screen, or, when Roundel has not seen it there yet,
    /// the one found by its number. Nil when there is none, or the app did not answer in time.
    func element(of windowID: CGWindowID, in pid: pid_t) -> AXUIElement? {
        if let known = state.withLockUnchecked({ $0.elements[windowID] }) { return known }
        guard let found = Self.elementByNumber(of: windowID, in: pid) else { return nil }
        state.withLockUnchecked { $0.elements[windowID] = found }
        return found
    }

    /// An app numbers its AX elements, and any number can be asked for, so they are tried in order until one is the
    /// window. Measured 2026-12-12: the windows of his six apps had the numbers 42 to 59, found within 25 ms.
    private static func elementByNumber(of windowID: CGWindowID, in pid: pid_t) -> AXUIElement? {
        let deadline = DispatchTime.now() + longestSearch
        for number: UInt64 in 0..<1000 where DispatchTime.now() < deadline {
            // The parts of a window carry its id too; only the window itself has the window role.
            guard let element = PrivateAPI.element(number: number, in: pid),
                  PrivateAPI.windowID(of: element) == windowID,
                  readAttributes(of: element)?.role == kAXWindowRole
            else { continue }
            return element
        }
        return nil
    }

    /// The keyboard waits for the search (decision 38), so no question is asked after this long; the last one may wait
    /// for `answerTimeout`.
    private static let longestSearch = DispatchTimeInterval.milliseconds(100)
}
