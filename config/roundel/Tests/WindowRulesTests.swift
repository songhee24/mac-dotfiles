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
private let finder = RunningApp(
    pid: 800, name: "Finder", bundleID: "com.apple.finder", isRegular: true, isHidden: false
)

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

/// The merge. Two sets stand in for the private lookups: `onADesktop` names the windows that are on some desktop,
/// `orderedOut` the windows the window server does not show (every other window is ordered in, as real ones are).
/// `late`: the apps that have not answered AX yet.
private func merged(
    _ apps: [RunningApp], ax: [AXWindowInfo] = [], late: [RunningApp] = [], server: [ServerWindowInfo] = [],
    onADesktop: Set<CGWindowID> = [], orderedOut: Set<CGWindowID> = []
) -> [WindowEntry] {
    WindowRules.merge(
        apps: apps, axWindows: ax, lateApps: Set(late.map(\.pid)), serverWindows: server,
        isOrderedIn: { !orderedOut.contains($0) }, isOnADesktop: { onADesktop.contains($0) }
    )
}

/// An app that has not answered AX yet may have a window on screen that it never told of (decision 63). Left out, it
/// would be the very window in use, and a quick ⌘Tab would then go to the wrong one.
@Suite struct MergingWhileAnAppIsLate {
    @Test func itsWindowOnScreenIsListedUnderTheAppsName() {
        let list = merged([chrome], late: [chrome], server: [serverWindow(11, of: chrome, onScreen: true)])

        #expect(list == [window(11, app: "Google Chrome", pid: 500, title: "Google Chrome")])
    }

    @Test func onceItHasAnsweredAWindowItDidNotTellOfIsAnOverlay() {
        let list = merged([chrome], server: [serverWindow(11, of: chrome, onScreen: true)])

        #expect(list == [])
    }

    @Test func itsTooltipsAndItsThinOrInvisibleWindowsAreNotListed() {
        let list = merged([chrome], late: [chrome], server: [
            serverWindow(12, of: chrome, onScreen: true, layer: 3),
            serverWindow(13, of: chrome, onScreen: true, size: CGSize(width: 400, height: 24)),
            serverWindow(14, of: chrome, onScreen: true, alpha: 0),
        ])

        #expect(list == [])
    }

    @Test func aWindowItToldOfBeforeAsNoRealWindowStaysOut() {
        let palette = axWindow(15, of: chrome, subrole: kAXFloatingWindowSubrole)
        let list = merged([chrome], ax: [palette], late: [chrome], server: [
            serverWindow(15, of: chrome, onScreen: true),
        ])

        #expect(list == [])
    }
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

    @Test func aWindowThinInOneDirectionIsLeftOut() {
        // A strip as wide as a window but 1 point high (or the other way round) is a helper, not a window.
        let list = merged(
            [chrome],
            server: [
                serverWindow(41, of: chrome, size: CGSize(width: 800, height: 1)),
                serverWindow(42, of: chrome, size: CGSize(width: 1, height: 600)),
            ],
            onADesktop: [41, 42]
        )

        #expect(list.isEmpty)
    }

    @Test func anOrderedOutWindowThatKeepsADesktopIsLeftOut() {
        // S4 review H1, measured: Chrome keeps a 1350 × 258 overlay on Desktop 2 that the window server does not show
        // (ordered out). It would be a ghost slice in the wheel.
        let list = merged(
            [chrome],
            server: [serverWindow(43, of: chrome, size: CGSize(width: 1350, height: 258))],
            onADesktop: [43],
            orderedOut: [43]
        )

        #expect(list.isEmpty)
    }
}

@Suite struct HiddenAppsAndThePrivateLookups {
    @Test func aHiddenAppsOrderedOutWindowOnAnotherDesktopIsListed() {
        // Hiding an app (⌘H) orders its windows out and they keep their desktop (both UNCONFIRMED: decision 33's known
        // limit, settled by the S4 live gate's ⌘H line); such windows stay in the list (decision 5).
        let hiddenTelegram = RunningApp(pid: 600, name: "Telegram", isRegular: true, isHidden: true)

        let list = merged(
            [hiddenTelegram],
            server: [serverWindow(24, of: hiddenTelegram, name: "Work chat")],
            onADesktop: [24],
            orderedOut: [24]
        )

        #expect(list == [
            window(24, app: "Telegram", pid: 600, title: "Work chat", appHidden: true, onAnotherDesktop: true),
        ])
    }

    @Test func aHiddenAppsWindowOnNoDesktopIsLeftOut() {
        // 2026-12-12 (S4 re-check LOW-1): a hidden app skips check (2), the ordered-in lookup, but never check (3).
        // Telegram closed to the menu bar, then hidden: its window is ordered out and on no desktop, so it is no
        // window on another desktop. Before this test, dropping the desktop check for hidden apps passed every test.
        let hiddenTelegram = RunningApp(pid: 600, name: "Telegram", isRegular: true, isHidden: true)

        let list = merged(
            [hiddenTelegram],
            server: [serverWindow(25, of: hiddenTelegram, name: "Telegram")],
            onADesktop: [],
            orderedOut: [25]
        )

        #expect(list.isEmpty)
    }

    @Test func theDesktopLookupIsAskedOnlyForCandidates() {
        // Each lookup is a call into the window server, so only a window that could be on another desktop is asked
        // about: not one AX knows, one on screen, one above the window layer, a tiny one, or one ordered out.
        var askedAbout: [CGWindowID] = []

        _ = WindowRules.merge(
            apps: [chrome],
            axWindows: [axWindow(51, of: chrome)],
            lateApps: [],
            serverWindows: [
                serverWindow(51, of: chrome),
                serverWindow(52, of: chrome, onScreen: true),
                serverWindow(53, of: chrome, layer: 3),
                serverWindow(54, of: chrome, size: CGSize(width: 1, height: 1)),
                serverWindow(55, of: chrome),
                serverWindow(56, of: chrome),
            ],
            isOrderedIn: { $0 != 55 },
            isOnADesktop: { windowID in
                askedAbout.append(windowID)
                return true
            }
        )

        #expect(askedAbout == [56])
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
        // The catalog reads the server first (S4 review L1), so a window opened between the two reads is in AX's list
        // only: a real window, kept, after the server's.
        let list = merged(
            [chrome],
            ax: [axWindow(19, of: chrome), axWindow(11, of: chrome)],
            server: [serverWindow(11, of: chrome, onScreen: true)]
        )

        #expect(ids(list) == [11, 19])
    }
}

// MARK: - The apps without windows (S7, 2026-12-12)

// AltTab's default (decision 5): a running app with no window shows too, after every window. The catalog puts these
// entries after the merged windows; RecentOrder keeps them last.

@Suite struct AppsWithoutWindows {
    @Test func aRegularAppWithNoWindowInTheListIsAnAppWithoutWindows() {
        let list = WindowRules.appsWithoutWindows(
            [chrome, telegram], listed: [window(11, app: "Google Chrome", pid: 500)]
        )

        #expect(list == [appWithoutWindows("Telegram", pid: 600)])
    }

    @Test func aMenuBarAppIsNeverAnAppWithoutWindows() {
        // It has no Dock icon, so it never has a slice; Roundel itself is such an app.
        #expect(WindowRules.appsWithoutWindows([menuBarApp], listed: []).isEmpty)
    }

    @Test func anAppWhoseOnlyWindowTheRulesLeaveOutIsAnAppWithoutWindows() {
        // Chrome has only a palette, which the wheel does not show, so Chrome shows as an app without windows.
        let windows = merged(
            [chrome], ax: [axWindow(14, of: chrome, subrole: kAXFloatingWindowSubrole)],
            server: [serverWindow(14, of: chrome)], onADesktop: [14]
        )

        let list = WindowRules.appsWithoutWindows([chrome], listed: windows)

        #expect(list == [appWithoutWindows("Google Chrome", pid: 500)])
    }

    @Test func aTerminatedAppIsNeverAnAppWithoutWindows() {
        // Q's list is read on the app's terminate notification, when NSWorkspace may still list it (decision 51).
        let quitTelegram = RunningApp(pid: 600, name: "Telegram", isRegular: true, isHidden: false, isTerminated: true)

        #expect(WindowRules.appsWithoutWindows([quitTelegram], listed: []).isEmpty)
    }

    @Test func aHiddenAppWithoutWindowsIsMarkedHidden() {
        let hiddenTelegram = RunningApp(pid: 600, name: "Telegram", isRegular: true, isHidden: true)

        let list = WindowRules.appsWithoutWindows([hiddenTelegram], listed: [])

        #expect(list == [appWithoutWindows("Telegram", pid: 600, appHidden: true)])
    }

    @Test func theAppsComeInTheirOwnOrderEachOnce() {
        let notes = RunningApp(pid: 900, name: "Notes", isRegular: true, isHidden: false)

        let list = WindowRules.appsWithoutWindows(
            [telegram, chrome, notes, telegram], listed: [window(11, app: "Google Chrome", pid: 500)]
        )

        #expect(list.map(\.pid) == [600, 900])
    }

    @Test func finderWithNoWindowIsNotAnAppWithoutWindows() {
        // Finder always runs, for the desktop. His AltTab's default blacklist hides it then (decision 50).
        #expect(WindowRules.appsWithoutWindows([finder], listed: []).isEmpty)
    }

    @Test func finderWithAWindowStillShows() {
        let windows = merged([finder], ax: [axWindow(21, of: finder)], server: [serverWindow(21, of: finder)])

        // The catalog's whole list: the window, and no app without windows after it.
        let list = windows + WindowRules.appsWithoutWindows([finder], listed: windows)

        #expect(list.map(\.windowID) == [21])
    }
}
