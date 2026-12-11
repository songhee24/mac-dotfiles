import AppKit

// Roundel: hold ⌥ and press Tab to see the windows as a wheel. This file wires the parts, in the order they start.
// S3 (2026-12-12): the keys only. Every effect of a switch is a log line; S4 switches windows, S5 draws the wheel.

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

// S3 only: five placeholder windows, so the log shows the pick moving on Tab and the digits.
// S4 puts the real windows here, in recent order.
let placeholderWindows = (1...5).map { number in
    WindowEntry(
        windowID: CGWindowID(number), pid: 0, appName: "placeholder", bundleID: nil, title: "",
        isMinimized: false, isAppHidden: false, isOnAnotherDesktop: false
    )
}

// ⌥Tab reaches the switcher; while the wheel is open the key tap hears its keys; the switcher turns the tap on
// and off. The tap is made now, so the first ⌥Tab is quick; without Accessibility the first ⌥Tab after it is
// granted makes it.
let keyTap = KeyTap()
keyTap.makeIfAllowed()
let hotkey = HotkeyTrigger()
let switcher = Switcher(keyTap: keyTap, windowsInRecentOrder: { placeholderWindows })
hotkey.onPress = { pressedAt in switcher.hotkeyPressed(at: pressedAt) }
keyTap.onWheelKey = { event in switcher.send(event) }
hotkey.start()

app.run()
