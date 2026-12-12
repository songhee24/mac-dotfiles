import CoreGraphics
import Testing

// The wheel never waits long for a slow app (decision 63): an app whose answer is late is listed by what it said of its
// windows before. The story is one ⌘Tab after another, each a new read that asks every app.

// Two apps; their pids are made up.
private let chrome: pid_t = 500
private let terminal: pid_t = 900

/// A window as its app describes it.
private func told(
    _ id: CGWindowID, by pid: pid_t, title: String = "", minimized: Bool = false
) -> AXWindowInfo {
    AXWindowInfo(
        windowID: id, pid: pid, role: "AXWindow", subrole: "AXStandardWindow", title: title, isMinimized: minimized
    )
}

/// The first ⌘Tab, answered by both apps: one window each, both on screen.
private let bothAnswered = AppAnswers().asking([chrome, terminal], openWindowIDs: [11, 21])
    .adding([told(11, by: chrome, title: "Inbox")], from: chrome, toRead: 1)
    .adding([told(21, by: terminal, title: "build")], from: terminal, toRead: 1)

private extension AppAnswers {
    /// A ⌘Tab with both windows still open, unless said otherwise.
    func askingAgain(_ pids: [pid_t] = [chrome, terminal], open: Set<CGWindowID> = [11, 21]) -> AppAnswers {
        asking(pids, openWindowIDs: open)
    }

    /// The titles the wheel gets when these windows are on screen.
    func titles(onScreen: Set<CGWindowID> = [11, 21]) -> [String] {
        windows(isOnScreen: onScreen.contains).map(\.title)
    }
}

@Suite struct AppsThatAnswerLate {
    @Test func anAppThatAnsweredIsListedByItsNewAnswer() {
        let answers = bothAnswered.askingAgain()
            .adding([told(11, by: chrome, title: "Docs")], from: chrome, toRead: 2)
            .adding([told(21, by: terminal, title: "done")], from: terminal, toRead: 2)

        #expect(answers.titles() == ["Docs", "done"])
        #expect(answers.late == [])
    }

    @Test func aLateAppIsListedByItsLastAnswer() {
        let answers = bothAnswered.askingAgain()
            .adding([told(11, by: chrome, title: "Docs")], from: chrome, toRead: 2)

        #expect(answers.titles() == ["Docs", "build"])
        #expect(answers.late == [terminal])
    }

    /// Found live, 2026-12-12: Chrome was late each time its desktop had just come on screen. Its answer before that,
    /// from the other desktop, named no window, so the window he was in was missing from the wheel.
    @Test func aLateAppsWindowIsKnownAgainWhenItsDesktopComesBack() {
        let onTheOtherDesktop = bothAnswered.askingAgain().adding([], from: chrome, toRead: 2)
        let backAgain = onTheOtherDesktop.askingAgain()

        #expect(onTheOtherDesktop.titles(onScreen: [21]) == ["build"])
        #expect(backAgain.titles(onScreen: [11]) == ["Inbox"])
    }

    @Test func aLateAppsWindowOnAnotherDesktopIsLeftToTheWindowServer() {
        // AX lists no such window, and the merge adds it from the window server's list, as on another desktop.
        #expect(bothAnswered.askingAgain().titles(onScreen: [11]) == ["Inbox"])
    }

    @Test func aLateAppsMinimizedWindowIsListed() {
        let answers = AppAnswers().askingAgain()
            .adding([told(21, by: terminal, title: "build", minimized: true)], from: terminal, toRead: 1)
            .askingAgain()

        #expect(answers.titles(onScreen: []) == ["build"])
    }

    @Test func aLateAppThatNeverAnsweredListsNothing() {
        let answers = AppAnswers().askingAgain()
            .adding([told(11, by: chrome, title: "Inbox")], from: chrome, toRead: 1)

        #expect(answers.titles() == ["Inbox"])
        #expect(answers.late == [terminal])
    }

    @Test func aWindowClosedSinceItsAppAnsweredIsForgotten() {
        // Terminal's minimized window 21 is closed before the next ⌘Tab, and Terminal is late.
        let answers = AppAnswers().askingAgain()
            .adding([told(21, by: terminal, minimized: true)], from: terminal, toRead: 1)
            .askingAgain(open: [11])

        #expect(answers.titles(onScreen: [11]) == [])
    }

    @Test func aWindowOpenedWhileTheAppsWereAskedIsListed() {
        // The window server was read first, so it does not list window 12 yet. Chrome has just told of it.
        let answers = bothAnswered.askingAgain([chrome])
            .adding([told(11, by: chrome, title: "Inbox"), told(12, by: chrome, title: "New")], from: chrome, toRead: 2)

        #expect(answers.titles(onScreen: [11]) == ["Inbox", "New"])
    }

    @Test func aLateAnswerIsThereForTheNextRead() {
        // Terminal answers the second read only after its wheel has opened; at the third it is late again.
        let answers = bothAnswered.askingAgain()
            .adding([told(21, by: terminal, title: "done")], from: terminal, toRead: 2)
            .askingAgain()

        #expect(answers.titles() == ["Inbox", "done"])
        #expect(answers.late == [chrome, terminal])
    }

    @Test func anAnswerToAnOlderReadIsUsedButLeavesTheAppLate() {
        // Terminal's answer to the second read comes in while the third read waits for its own.
        let answers = bothAnswered.askingAgain().askingAgain()
            .adding([told(21, by: terminal, title: "done")], from: terminal, toRead: 2)

        #expect(answers.titles() == ["Inbox", "done"])
        #expect(answers.late == [chrome, terminal])
    }

    @Test func anOlderAnswerNeverReplacesANewerOne() {
        // The answer to the second read comes in after the one to the third.
        let answers = bothAnswered.askingAgain([terminal]).askingAgain([terminal])
            .adding([told(21, by: terminal, title: "third")], from: terminal, toRead: 3)
            .adding([told(21, by: terminal, title: "second")], from: terminal, toRead: 2)

        #expect(answers.titles() == ["third"])
        #expect(answers.late == [])
    }

    @Test func anAppThatHasQuitIsForgotten() {
        // Terminal has quit, so the second read does not ask it. A new app then gets its pid and is late.
        #expect(bothAnswered.askingAgain([chrome]).askingAgain().titles() == ["Inbox"])
    }
}
