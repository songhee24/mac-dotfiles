import ApplicationServices
import CoreGraphics
import Testing

// Which windows the wheel lists, and how its two sources merge (decision 5, S4). AltTab's defaults: windows from
// every desktop and screen, minimized ones and hidden apps' included, but only standard windows and dialogs, and
// only of regular apps (those with a Dock icon). The AX names are Apple's own constants (HIServices,
// AXRoleConstants.h), as WheelKeysTests checks the key codes against Carbon's.

@Suite struct WhichWindowsShow {
    @Test func aStandardWindowShows() {
        #expect(WindowRules.shows(role: kAXWindowRole, subrole: kAXStandardWindowSubrole))
    }

    @Test func aDialogShows() {
        #expect(WindowRules.shows(role: kAXWindowRole, subrole: kAXDialogSubrole))
    }

    @Test func aTooltipAndAPopoverDoNotShow() {
        #expect(!WindowRules.shows(role: kAXHelpTagRole, subrole: nil))
        #expect(!WindowRules.shows(role: kAXPopoverRole, subrole: nil))
    }

    @Test func aPaletteASheetAndAWindowOfUnknownKindDoNotShow() {
        #expect(!WindowRules.shows(role: kAXWindowRole, subrole: kAXFloatingWindowSubrole))
        #expect(!WindowRules.shows(role: kAXSheetRole, subrole: nil))
        #expect(!WindowRules.shows(role: kAXWindowRole, subrole: kAXUnknownSubrole))
        #expect(!WindowRules.shows(role: kAXWindowRole, subrole: nil))
    }
}

// MARK: - The merge of the two lists

// The apps of the merge tests; their pids are made up.
private let chrome = RunningApp(pid: 500, name: "Google Chrome", isRegular: true, isHidden: false)
private let telegram = RunningApp(pid: 600, name: "Telegram", isRegular: true, isHidden: false)
private let menuBarApp = RunningApp(pid: 700, name: "Menu Bar App", isRegular: false, isHidden: false)

/// A window AX lists for `app`: a standard window unless said otherwise.
private func axWindow(
    _ id: CGWindowID, of app: RunningApp, title: String = "", subrole: String = kAXStandardWindowSubrole,
    minimized: Bool = false
) -> AXWindowInfo {
    AXWindowInfo(
        windowID: id, pid: app.pid, role: kAXWindowRole, subrole: subrole, title: title, isMinimized: minimized
    )
}

/// A window the window server lists for `app`: an ordinary window (layer 0, opaque, 800 × 600) that is not on
/// screen, unless said otherwise.
private func serverWindow(
    _ id: CGWindowID, of app: RunningApp, onScreen: Bool = false, layer: Int = 0, alpha: Double = 1,
    size: CGSize = CGSize(width: 800, height: 600), name: String? = nil
) -> ServerWindowInfo {
    ServerWindowInfo(
        windowID: id, pid: app.pid, layer: layer, isOnScreen: onScreen, alpha: alpha, size: size, name: name
    )
}

/// The merge; `onADesktop` stands in for the private desktop lookup: the windows it names are on some desktop.
private func merged(
    _ apps: [RunningApp], ax: [AXWindowInfo] = [], server: [ServerWindowInfo] = [], onADesktop: Set<CGWindowID> = []
) -> [WindowEntry] {
    WindowRules.merge(apps: apps, axWindows: ax, serverWindows: server, isOnADesktop: { onADesktop.contains($0) })
}

@Suite struct MergingAXWithTheWindowServer {
    @Test func twoChromeWindowsAreTwoEntries() {
        let list = merged(
            [chrome],
            ax: [axWindow(11, of: chrome, title: "Inbox"), axWindow(12, of: chrome, title: "Docs")],
            server: [serverWindow(11, of: chrome, onScreen: true), serverWindow(12, of: chrome, onScreen: true)]
        )

        #expect(list == [
            window(11, app: "Google Chrome", pid: 500, title: "Inbox"),
            window(12, app: "Google Chrome", pid: 500, title: "Docs"),
        ])
    }

    @Test func aWindowBothListsHoldIsOneEntryWithAXsTitle() {
        // The server's copy looks just like a window on another desktop (not on screen, on a desktop), but AX knows
        // the window, so it is AX's entry, once.
        let list = merged(
            [telegram],
            ax: [axWindow(21, of: telegram, title: "Saved Messages")],
            server: [serverWindow(21, of: telegram, name: "Saved Messages (server)")],
            onADesktop: [21]
        )

        #expect(list == [window(21, app: "Telegram", pid: 600, title: "Saved Messages")])
    }

    @Test func aWindowOnlyTheServerListsIsFlaggedOnAnotherDesktop() {
        let list = merged([telegram], server: [serverWindow(22, of: telegram, name: "Work chat")], onADesktop: [22])

        #expect(list == [window(22, app: "Telegram", pid: 600, title: "Work chat", onAnotherDesktop: true)])
    }

    @Test func withoutScreenRecordingAWindowOnAnotherDesktopIsTitledWithItsAppsName() {
        // macOS gives other apps' window names only under Screen Recording.
        let list = merged([telegram], server: [serverWindow(22, of: telegram, name: nil)], onADesktop: [22])

        #expect(list.map(\.title) == ["Telegram"])
    }

    @Test func aMinimizedWindowIsFlaggedAndCountsAsOnThisDesktop() {
        // A minimized window is on no desktop; AX lists it, and that is enough.
        let list = merged(
            [chrome], ax: [axWindow(13, of: chrome, minimized: true)], server: [serverWindow(13, of: chrome)]
        )

        #expect(list == [window(13, app: "Google Chrome", pid: 500, minimized: true)])
    }

    @Test func theWindowsOfAHiddenAppAreFlaggedHidden() {
        let hiddenTelegram = RunningApp(pid: 600, name: "Telegram", isRegular: true, isHidden: true)

        let list = merged(
            [hiddenTelegram],
            ax: [axWindow(21, of: hiddenTelegram)],
            server: [serverWindow(21, of: hiddenTelegram), serverWindow(22, of: hiddenTelegram)],
            onADesktop: [21, 22]
        )

        #expect(list.map(\.isAppHidden) == [true, true])
        #expect(list.map(\.isOnAnotherDesktop) == [false, true])
    }

    @Test func aWindowASourceListsTwiceIsOneEntry() {
        let list = merged([chrome], ax: [axWindow(11, of: chrome), axWindow(11, of: chrome)])

        #expect(ids(list) == [11])
    }
}

@Suite struct WindowsTheWheelLeavesOut {
    @Test func aMenuBarAppsWindowsAreLeftOut() {
        let list = merged(
            [menuBarApp],
            ax: [axWindow(31, of: menuBarApp)],
            server: [serverWindow(31, of: menuBarApp, onScreen: true), serverWindow(32, of: menuBarApp)],
            onADesktop: [31, 32]
        )

        #expect(list.isEmpty)
        // The catalog asks AX only for the apps this says yes to.
        #expect(!WindowRules.listsWindows(of: menuBarApp))
        #expect(WindowRules.listsWindows(of: chrome))
    }

    @Test func aWindowTheRulesHideIsNotBroughtBackByTheServerList() {
        // A palette AX listed and the rules hid must not come back as "a window on another desktop".
        let list = merged(
            [chrome],
            ax: [axWindow(14, of: chrome, subrole: kAXFloatingWindowSubrole)],
            server: [serverWindow(14, of: chrome)],
            onADesktop: [14]
        )

        #expect(list.isEmpty)
    }

    @Test func aServerWindowOnNoDesktopIsLeftOut() {
        // A window closed to the menu bar (Telegram's main window: ordered out, not destroyed) is still in the
        // window server's list, on no desktop.
        let list = merged([telegram], server: [serverWindow(23, of: telegram, name: "Telegram")], onADesktop: [])

        #expect(list.isEmpty)
    }

    @Test func aServerWindowOnScreenThatAXDidNotListIsLeftOut() {
        // On the desktop on screen AX is the source: it hid the window, or the app did not answer in time.
        let list = merged([chrome], server: [serverWindow(15, of: chrome, onScreen: true)], onADesktop: [15])

        #expect(list.isEmpty)
    }

    @Test func aServerWindowAboveTheLayerOfOrdinaryWindowsIsLeftOut() {
        // Layer 0 holds ordinary windows; floating panels, the menu bar and the Dock sit higher.
        let list = merged([chrome], server: [serverWindow(16, of: chrome, layer: 3)], onADesktop: [16])

        #expect(list.isEmpty)
    }

    @Test func aTinyOrInvisibleServerWindowIsLeftOut() {
        let list = merged(
            [chrome],
            server: [
                serverWindow(17, of: chrome, size: CGSize(width: 1, height: 1)),
                serverWindow(18, of: chrome, alpha: 0),
            ],
            onADesktop: [17, 18]
        )

        #expect(list.isEmpty)
    }
}

@Suite struct TheMergedListsOrder {
    @Test func windowsFollowTheServersFrontToBackOrder() {
        // RecentOrder keeps this order for the windows never seen focused, so right after launch the list is
        // roughly recent first already.
        let list = merged(
            [chrome, telegram],
            ax: [axWindow(11, of: chrome), axWindow(21, of: telegram)],
            server: [
                serverWindow(21, of: telegram, onScreen: true),
                serverWindow(22, of: telegram),
                serverWindow(11, of: chrome, onScreen: true),
            ],
            onADesktop: [22]
        )

        #expect(ids(list) == [21, 22, 11])
    }

    @Test func aWindowAXListsButTheServerDoesNotComesLast() {
        // Opened between the two reads: AX has it, the server's list was made before it.
        let list = merged(
            [chrome],
            ax: [axWindow(19, of: chrome), axWindow(11, of: chrome)],
            server: [serverWindow(11, of: chrome, onScreen: true)]
        )

        #expect(ids(list) == [11, 19])
    }
}
