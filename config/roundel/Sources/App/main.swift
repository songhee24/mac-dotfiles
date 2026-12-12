import AppKit
import ApplicationServices

// Roundel: hold ⌘ and press Tab to see the windows as a wheel. This file wires the parts, in the order they start.
// S4 (2026-12-12): the real windows, from every desktop, and real switching. S5 (2026-12-12): the wheel on screen,
// with the mouse. S6 (2026-12-12): the windows' pictures (WheelPanel holds them). S7 (2026-12-12): the action keys
// W M F Q H, and the apps without windows.
// (← S4: showing the wheel was a log line: `git show dd3607a:config/roundel/Sources/App/main.swift`.)
// (← S3: the keys only, on five placeholder windows: `git show bdd1911:config/roundel/Sources/App/main.swift`.)

// A second Roundel, started by the running one's menu-bar item only to ask macOS for Screen Recording (Permissions).
if CommandLine.arguments.contains(Permissions.askForScreenRecordingArgument) {
    CGRequestScreenCaptureAccess()
    exit(0)
}
// Roundel runs only as its LaunchAgent, which keeps it running. macOS opens one more after "Quit & Reopen" in its
// permission dialog, and two would open two wheels on each ⌘Tab, so any other one ends here (decision 67).
guard ProcessInfo.processInfo.environment["XPC_SERVICE_NAME"] == Bundle.main.bundleIdentifier else {
    log("start: not started by its LaunchAgent, which runs a Roundel of its own, so this one ends")
    exit(0)
}

let app = NSApplication.shared
// An agent app: no Dock icon and no menu bar. Info.plist says so too (LSUIElement), but the LaunchAgent (S8)
// starts the program inside the bundle directly, so it is set here as well.
app.setActivationPolicy(.accessory)

// Which build is running: the source hash build.sh wrote into the bundle.
let buildHash = Bundle.main.url(forResource: "source-hash", withExtension: nil)
    .flatMap { try? String(contentsOf: $0, encoding: .utf8) }
log("start: Roundel, build \(buildHash.map { String($0.prefix(12)) } ?? "unknown (not run from its bundle)")")

let permissions = Permissions()
permissions.start()

// Every AX call of this process waits at most this long for an app's answer, not macOS's 6 s: the window list is built
// while the key tap holds the keyboard, so one app that hangs must not hold it for seconds (decision 32).
AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), AXWindowReader.answerTimeout)

// The windows of a wheel that opens; their recent order, seeded now with the window in use; the switch to one; the
// action keys on one (S7), whose answers from macOS it hears from now on.
let catalog = WindowCatalog()
let focusTracker = FocusTracker()
focusTracker.start()
let windowFocus = WindowFocus(catalog: catalog)
let windowActions = WindowActions(catalog: catalog)
// One list is read now, for the first ⌘Tab: an app's first answer takes about 20 ms (measured 2026-12-12), and what it
// says of its windows is there when it is late (decision 63). Its pictures are taken further down.
let windowsAtStart = catalog.windows()

// ⌘Tab reaches the switcher; while the wheel is open the key tap hears its keys and the wheel's panel its mouse; the
// switcher turns the tap on and off and shows and hides the panel. The tap is made now, so the first ⌘Tab is quick;
// without Accessibility the first ⌘Tab after it is granted makes it. The panel is made now too, hidden.
let keyTap = KeyTap()
keyTap.makeIfAllowed()
let wheelPanel = WheelPanel()
let hotkey = HotkeyTrigger()
let switcher = Switcher(
    keyTap: keyTap, catalog: catalog, focusTracker: focusTracker, windowFocus: windowFocus, wheelPanel: wheelPanel,
    windowActions: windowActions
)
hotkey.onPress = { pressedAt in switcher.hotkeyPressed(at: pressedAt) }
// Without Accessibility ⌘Tab goes back to macOS's own switcher, and with it to Roundel again (decision 58).
permissions.onAccessibilityCheck = { hotkey.claimCommandTab() }
keyTap.onWheelKey = { event in switcher.send(event) }
wheelPanel.onMouse = { event in switcher.send(event) }
// macOS has answered an action key (S7, 2026-12-12): an open wheel reads its list again.
windowActions.onResult = { switcher.listChanged() }
// Each wheel checks Screen Recording as it opens (S6 review LOW-1, 2026-12-12): a grant or a revoke since the last
// check shows in the menu-bar item at the next ⌘Tab.
wheelPanel.onScreenRecordingChecked = { isGranted in permissions.screenRecordingChecked(isGranted: isGranted) }
wheelPanel.takeFirstPictures(of: windowsAtStart)
hotkey.start()

app.run()
