import CoreGraphics

/// What the running apps have said of their windows, so that the wheel never waits long for a slow app (decision 63).
///
/// Every ⌘Tab is a new read: all apps are asked at once, and the wheel takes the answers that came in shortly after.
/// An app that is late is listed by what it said of its windows before; the answer still on its way is there for the
/// next read. Each call returns new answers; the old ones stay as they were.
struct AppAnswers {
    /// What an app said of one window, and the read it said it in.
    private struct Description {
        let window: AXWindowInfo
        let read: Int
    }

    /// The newest read, counted from 1. An answer names the read it answers, as it may come in after a newer one began.
    let read: Int
    /// The apps the newest read asks, in its order.
    private let pids: [pid_t]
    /// The newest read each app has answered.
    private let answeredReads: [pid_t: Int]
    /// The newest description of every open window. Kept by window, not by answer: an app names only the windows of
    /// the desktop on screen, so its last answer may lack a window it described well before (2026-12-12, seen live:
    /// Chrome, late each time its desktop had just come on screen).
    private let descriptions: [CGWindowID: Description]

    init() {
        self.init(read: 0, pids: [], answeredReads: [:], descriptions: [:])
    }

    private init(
        read: Int, pids: [pid_t], answeredReads: [pid_t: Int], descriptions: [CGWindowID: Description]
    ) {
        self.read = read
        self.pids = pids
        self.answeredReads = answeredReads
        self.descriptions = descriptions
    }

    /// A new read asks these apps. Forgotten are the apps it does not ask, which have quit, and the windows that are
    /// not open any more (`openWindowIDs`: every window the window server lists).
    func asking(_ pids: [pid_t], openWindowIDs: Set<CGWindowID>) -> AppAnswers {
        AppAnswers(
            read: read + 1, pids: pids, answeredReads: answeredReads.filter { pids.contains($0.key) },
            descriptions: descriptions.filter { openWindowIDs.contains($0.key) && pids.contains($0.value.window.pid) }
        )
    }

    /// An app's windows, in answer to one read. An older answer never replaces a newer one.
    func adding(_ windows: [AXWindowInfo], from pid: pid_t, toRead answeredRead: Int) -> AppAnswers {
        if let newest = answeredReads[pid], newest > answeredRead { return self }
        let added = windows.map { ($0.windowID, Description(window: $0, read: answeredRead)) }
        return AppAnswers(
            read: read, pids: pids, answeredReads: answeredReads.merging([pid: answeredRead]) { _, new in new },
            descriptions: descriptions.merging(added) { _, new in new }
        )
    }

    /// The apps that have not answered the newest read yet.
    var late: [pid_t] {
        pids.filter { answeredReads[$0] != read }
    }

    /// The windows AX lists now: the ones on the desktop on screen, and the minimized ones. An app that has answered
    /// has just named them. For a late app they are picked from what it said before, and the window server says which
    /// are on screen.
    func windows(isOnScreen: (CGWindowID) -> Bool) -> [AXWindowInfo] {
        let late = Set(late)
        let listed = descriptions.values.filter { description in
            let window = description.window
            return late.contains(window.pid)
                ? isOnScreen(window.windowID) || window.isMinimized
                : description.read == read
        }
        return listed.map(\.window).sorted { $0.windowID < $1.windowID }
    }
}
