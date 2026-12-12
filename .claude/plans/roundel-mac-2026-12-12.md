> Status: 🚧 In progress — MARATHON (Akara's go 2026-12-12 ~01:40: "Go, marathon (Recommended)"). S1 to S10 are built
> and merged (S9 and S10: PR #11, main 0cbeded, 2026-12-12 20:41). Open: the live lines below without a ✅. Installed: the
> merged code (build c34200c99e06, 22:55). State: `.claude/context/2026-12-12-roundel-evening-handover.md`

# Roundel for Mac: Alt+Tab as a wheel (2026-12-12)

**Finish line:** after `bash install.sh`, holding ⌘ and pressing Tab opens the A2 wheel with one slice per window
(two Chrome windows = two slices; windows from BOTH desktops), recent first. Tab / ⇧Tab / mouse / 1–9 / click pick,
releasing ⌘ switches, Esc cancels. W M Q H F act on the chosen window as in AltTab. macOS's own ⌘Tab switcher stays
hidden while Roundel runs (← 2026-12-12 afternoon: ⌥Tab, with AltTab on ⌘Tab; decision 58). Roundel
sits at 0.0 % CPU when idle (`ps -o %cpu=` after 60 s). `bash config/roundel/test.sh` exits 0. Each slice has had a
separate review (← 2026-12-12: said "Fable review"; reviewers are Opus agents since D26). `restore.sh` removes it.

**Why (Akara, 2026-12-12):** "A and if i will have two google chome windows need to show them inside that our should
work fully as current installed alt+tab". Look = variant A2 of `config/roundel/prototype/roundel-prototype.html`.
Planned by a Fable planner; coordinator corrections marked "(coord)".

## Decision log (each one reversible)
1. Code lives in `config/roundel/`: `Sources/Core` (pure Swift, no AppKit) and `Sources/App` (AppKit, AX,
   ScreenCaptureKit). Built with plain `xcrun swiftc` over the file lists, like clip-bridge. No SwiftPM, no Xcode.
2. Tests: `bash config/roundel/test.sh` compiles `Sources/Core` + `Tests` into one check program; its exit code is the
   result. S1 first probes Swift Testing (in the Command Line Tools; XCTest is not); if it fails, a tiny `check()` harness.
3. Trigger: a Carbon hotkey for ⌥Tab opens the wheel. One event tap exists but is enabled only while the wheel is open
   (Tab, ⇧Tab, digits, Esc, action keys, ⌥ release). Idle = no callbacks. Keys matched by key code (Russian layout safe).
4. ⌥ already up when the wheel opens (a quick ⌥Tab) = switch to the previous window at once, as Alt+Tab does.
5. (coord) Windows from ALL desktops, all screens, minimized, hidden and full-screen included, apps without windows at the
   end, recent first, tabs not split — AltTab's defaults, read from its source (`src/preferences/Preferences.swift`
   lines 12–65, main 2026-12-12); his AltTab plist overrides none of them. He uses 2 desktops since 2026-12-12.
   Discovery: AX per app + `CGWindowListCopyWindowInfo(.optionAll)` for windows on the other desktop; ids via the private
   `_AXUIElementGetWindow`; focusing a window on the other desktop via the private SkyLight calls AltTab uses
   (`_SLPSSetFrontProcessWithOptions` + `SLPSPostEventRecordTo`) — written fresh (AltTab is GPL-3), proved live in S4.
   As built, with three more private calls and SkyLight for every window: decisions 33–35 (S4, 2026-12-12; the third
   call came with the S4 review, decision 33).
6. Recent order is kept by events only: NSWorkspace app activation plus one AXObserver per app (focused window changed,
   window destroyed). No timers.
7. Keys as in AltTab: W close, M minimize/unminimize, F full screen, Q quit app, H hide/show app, Esc cancel, ← → cycle,
   Space commits. After W/M/Q/H the wheel stays open and refreshes. AltTab's search (S) is left out (a Pro feature).
8. Left out of v1: AltTab's blacklist, search, drag-and-drop, appearance settings, a settings window. Constants sit in
   one `Settings.swift`.
9. Mouse as in the prototype: direction from the wheel's centre picks, 46 pt dead zone, the mouse picks only after it has
   moved since the wheel opened; a click commits.
10. (Since decision 66: a still of every window, taken as the wheel opens.)
    Preview = one fresh still of the chosen window (ScreenCaptureKit) when the slice is chosen; the last picture stays
    until the new one arrives, late answers dropped, no video stream. No Screen Recording or minimized → the app icon.
11. Identity: bundle id `com.mac-dotfiles.roundel`, `~/Applications/Roundel.app`, LaunchAgent label the same. Signed with
    a keychain identity "Roundel Local Signing" when it exists, else ad-hoc; rebuilt only when the sources changed (hash in
    the bundle), so a plain `install.sh` run keeps the permissions.
12. No permanent menu-bar item: a status item only while a permission is missing (click → the right Settings pane).
    Quit = `launchctl bootout`, written in the README.
13. The wheel is a non-activating panel on the screen that holds the mouse; it never takes focus from the front app.
14. Base: S1–S7 touch only `config/roundel/` and branch from `main`; S8 edits install.sh / restore.sh / README and needs
    PR #1 (clip-bridge) merged first, or stacks on `feat/clip-bridge`.
15. (coord) ⌥Tab: free today — OmniWM, whose saved config binds ⌥Tab (focusPrevious) and ⌥1…9 (workspaces), is off since
    2026-10-08 (not running, not a login item). If OmniWM is turned on again, those keys clash; S8 notes it in the README.

16b. (coord) The look prototype stays in the repo (`config/roundel/prototype/`) as S5's spec until S5's look check passes;
    then it moves to a throwaway branch `prototype/roundel-wheel` (prototype rule), with a pointer here.

19. (S1, 2026-12-12) Probe result: Swift Testing WORKS with the Command Line Tools alone (Swift 6.4, Testing Library
    2084), so the tests use `import Testing` and decision 2's `check()` fallback is not built. The probe had one passing
    and one failing test: exit 1 with both, exit 0 with only the passing one. What it needs, all in `test.sh`:
    `xcrun swiftc -F $CLT/Library/Developer/Frameworks -I $CLT/Library/Developer/usr/lib -L <the same>
    -Xlinker -rpath … (both folders) -plugin-path $CLT/usr/lib/swift/host/plugins/testing`, and a `Tests/main.swift`
    that calls `Testing.__swiftPMEntryPoint(passing: nil)` (the entry SwiftPM's runner uses; underscored, so a future
    toolchain may drop it: then the fallback harness). (Numbered 19 because D16–D18 are his answers below.)
20. (S1, 2026-12-12) Core's shapes, where the brief left them open: `WheelGeometry` takes points in AppKit's
    coordinates (y grows upward; the prototype's browser y grows downward, the angles are the same); `sliceAngles`
    returns `SliceAngles(start, centre, end)` in degrees clockwise from the top, nil for a slice not on the ring;
    `WheelPaging.items(onPage:count:)` returns the index range of the page (Core does not know the window type yet);
    `step(from:by:count:)` returns nil for an empty list.
21. (S2, 2026-12-12) No "opened by ⌥" flag in the state. The prototype has one only for its mouse-test button; in the
    app a hotkey with ⌥ up never shows the wheel (decision 4), so every wheel on screen was opened by ⌥ and a ⌥ release
    always commits. A second way to open (a hot corner, a mouse button) would bring the flag back.
22. (S2, 2026-12-12) The reducer does not keep the recent order. Commit emits `focus(window)` then `hide`; the window
    moves to the front through the focus event that follows (decision 6 → `RecentOrder.touched`). The `hotkey` event
    carries the list already ordered, plus the pointer's place: a mouse resting where the wheel opens picks nothing
    until it reports a different place (decision 9). (S4, 2026-12-12: the app's Switcher also touches the window the
    moment it runs `focus`, so a second quick ⌥Tab never waits for that event; decision 35.)
23. (S2, 2026-12-12) Shapes the brief left open: `WindowEntry.windowID` is nil for an app without windows (so "app
    without windows" is not a separate flag), and it carries `bundleID`; `RecentOrder` is keyed by window id only, apps
    without windows keep their input order at the end; a badge's n follows the window id within one pid (an older
    window = a lower number), so a window keeps its number when the recent order changes; `space` is an event of its
    own (decision 7: Space commits); ⌥Tab on an open wheel steps like Tab (the prototype); `mouseAt` carries the point
    and the wheel's centre in AppKit's coordinates.
24. (S2, 2026-12-12) All five action keys keep the wheel open, F included (decision 7 names only W/M/Q/H). UNCONFIRMED
    for F until S7's live check: a full-screen change moves the window to its own desktop under the open wheel.
25. (S2, 2026-12-12; changed the same day by review M1 and by the S2 re-check) A refreshed list FOLLOWS the chosen
    window: when it is still listed (the same window id; for an app without windows the same pid) it stays chosen at
    its new index. A chosen app without windows that now has a window: that window takes the pick (one way only: a
    chosen window whose app is now listed without windows counts as gone). When it is gone, the pick lands on the
    first window after it in the old list that is still listed; when nothing from the pick onward is left, on the
    last window. So after W the next window still slides under the pick, and an equal list still draws nothing.
    Why: by index alone, a new window in front of the pick, or Q taking an earlier window of the same app along
    (A, C1, B, C2, D, E with C2 chosen → A, B, D, E), left a window chosen that he had not picked; ⌥ release would
    have switched to it. (← S2 re-check, 2026-12-12: "When it is gone, the pick lands on the window that followed it:
    its index = the number of earlier windows still listed, clamped to the last window." That count was wrong when a
    new window came in front in the same refresh: F, A, B, C with B chosen → N, F, A, C chose A, not C. And a chosen
    app without windows that got its first window lost the pick to another entry.) (← before M1: "keeps the pick's
    index, clamped to the last window; it does not follow the window that was chosen".)
27. (S3, 2026-12-12) Core's key table is `WheelKeys` (`Sources/Core/WheelKeys.swift`), not the brief's `KeyMap`:
    Carbon already has a type `KeyMap` (the bit array `GetKeys` fills), and the App imports Carbon. Held keys: only
    Tab, ⇧Tab, ← and → repeat; a held W M Q H F, digit, Esc or Space acts once (a held W must not close one window
    after another). ⇧ changes only Tab.
28. (S3, 2026-12-12; changed the same day by S3 review M1) The trigger is three small types: `HotkeyTrigger` (the
    Carbon ⌥Tab; it only reports each press with its event time), `KeyTap` (the tap of the open wheel; split out when
    one type passed ~150 lines) and `Switcher` (holds the state, decides what ⌥Tab does, runs `reduce`, turns the tap
    on and off). On ⌥Tab to a closed wheel the tap goes on FIRST, then ⌥ is read, then the window list is made and
    `reduce` runs, so keys pressed meanwhile (a fast second Tab) wait in the tap and arrive in order. While open, the
    tap swallows every key press (unused ones too), lets modifier changes pass, and takes ⌥ up in any key event as the
    release. A hotkey on an open wheel is dropped for now, before any window list; every drop logs the hotkey's event
    time and the tap-on time, on one clock (Carbon's). The live check settles the table: (i) the tap hears ⌥Tab and
    Carbon does not fire while the tap is on → a hotkey on an open wheel is a Tab the tap missed: send `.tab` instead
    of dropping (still no new list); (ii) both fire for one press (a `tab` line NEXT TO the drop) → keep the drop;
    (iii) (S3 re-check F1, 2026-12-12) a drop with NO `tab` line next to it → Carbon took the key before the tap: send
    `.tab` as in (i). The drop's time gap alone cannot tell (ii) from (iii) — Carbon may stamp a queued press on arrival
    — so the drop line also logs the handled-at time (`GetCurrentEventTime()`, added in S4). (← S3: the tap went on only after
    the list was made and the wheel had opened, so a fast second Tab became a second hotkey and was dropped; the drop
    and the Accessibility check sat in `HotkeyTrigger`.)
29. (S3, 2026-12-12; changed the same day by S3 review L4 and L5) Permissions: a missing Accessibility gets macOS's
    own dialog once per launch (`AXIsProcessTrustedWithOptions`). Until S6 the menu-bar item counts Accessibility
    only (D12: no item for good; D10: the centre can show the icon instead of a picture). S6 decides what a declined
    Screen Recording does; until then its state is only logged at launch. Checks run at launch, on
    `com.apple.accessibility.api` (1 s later, coalesced) and on a click. Every ⌥Tab checks Accessibility first,
    before the drop: when it is gone, an open wheel closes (Esc). No polling. UNCONFIRMED on macOS 27: that
    notification and the Accessibility pane URL. (← S3: the item showed while either permission was missing, and its
    click asked for Screen Recording with `CGRequestScreenCaptureAccess`.) S6 settled the open point (2026-12-12):
    decision 43.
30. (S3, 2026-12-12) Measured on macOS 27.0.1: `RegisterEventHotKey` for ⌥Tab returns noErr (macOS 15 refused
    ⌥-only hotkeys); `codesign -s "Roundel Local Signing"` runs with no keychain prompt; `codesign -dv` prints no
    `Authority=` line (`-dvv` does). build.sh puts the signer into the source hash and says "unchanged" only when the
    signature is valid too; `ROUNDEL_SIGNING_IDENTITY` exists only for test.sh's ad-hoc check. S8's "a second build
    says unchanged" check is already in test.sh, since S3 built that behaviour.
31. (S3 review, 2026-12-12) Smaller rules:
    - build.sh and test.sh read `security find-identity` whole before grep, because of the pipefail/SIGPIPE hazard
      (L1).
    - ⌥Tab is registered with `kEventHotKeyExclusive`; -9878 in the log means another app holds ⌥Tab (L3).
    - `KeyTap` checks `tapIsEnabled` after turning on (off = the switch ends at once, like a quick ⌥Tab) and makes
      the tap again when its port is invalid (L5).
    - A tap that won't come back on after macOS turned it off closes the open wheel with Esc rather than a guessed
      ⌥ release, so nothing gets switched to that wasn't picked.
    - Log lines carry milliseconds (M1).
32. (S4, 2026-12-12; S3 re-check F2) The key tap stays on through the window-list build on a quick ⌥Tab too (decision
    3's "only while the wheel is open" reads "from the hotkey until the wheel closes"). So the build pauses the whole
    session's keyboard on every ⌥Tab: keys typed meanwhile wait in the tap and, after a quick ⌥Tab, reach the window
    switched to (UNCONFIRMED until the live check). Its budget is 100 ms, about where a pause stops feeling instant:
    every ⌥Tab logs `list: N windows in X ms`, and `OVER the 100 ms budget` marks a slow one. Every AX call waits at
    most 0.25 s for an app (`AXUIElementSetMessagingTimeout` on the system-wide element; macOS's default is 6 s); an
    app that does not answer is logged and left out of that list. If his usual lists go over the budget:
    `if !optionIsDown { keyTap.turnOff() }` before the build (typed keys then go to the old window), or a list kept
    warm by FocusTracker's events.
33. (S4, 2026-12-12) Discovery as built. Core `WindowRules` splits the brief's `shows(role:subrole:isRegularApp:)`:
    `listsWindows(of:)` for the app (regular apps only; asked before any AX call, so menu-bar apps cost nothing) and
    `shows(role:subrole:)` (`AXWindow` with a standard-window or dialog subrole). `merge` keeps AX's entry for every
    window AX lists (no duplicates; a window AX hid never comes back from the server's list) and adds a window only the
    server lists as "on another desktop" when it is layer 0, not on screen, visible, at least 50 pt a side, and on some
    desktop. That last check deviates from D5's private calls: `SLSMainConnectionID` + `SLSCopySpacesForWindows`
    (SkyLight), because a window closed to the menu bar (Telegram's main window, ordered out) stays in the server's
    list on no desktop and would show as a phantom; without the two symbols every such window counts as on a desktop,
    as D5 had it. UNCONFIRMED: that a hidden app's window on another desktop is still on that desktop for SkyLight,
    and that AX lists a hidden app's windows here (if not, they show as on another desktop; focusing still works).
    The list comes in the server's front-to-back order (RecentOrder keeps it for windows never seen focused, D23).
    Without Screen Recording a window on another desktop is titled with its app's name; the launch log line says so
    once. `WindowEntry.bundleID` is removed (S2 review L2: no consumer; the icon comes from the pid). Apps without
    windows stay S7's (its brief).
    Amended 2026-12-12 (S4 review H1): an ordered-out window can keep its desktop (measured: Chrome's 1350 × 258
    overlay on Desktop 2, a hidden Keychain panel), so it was listed as on another desktop, a ghost. A window only the
    server lists now shows when (1) it could be on another desktop, (2) the window server shows it
    (`SLSWindowIsOrderedIn`, a third private SkyLight call; missing → yes) or its app is hidden, since ⌘H orders an
    app's windows out (UNCONFIRMED — nobody has read `SLSWindowIsOrderedIn` for a hidden app's windows yet), and (3) it
    is on some desktop. Each private lookup is asked only when the checks before it passed (a test pins it for the
    desktop lookup). Known limit (S4 re-check MEDIUM-1, coord 2026-12-12): for a HIDDEN app check (2) is skipped, so its
    ordered-out overlays (Chrome's 1350 × 258) and inactive native tabs could come back as ghosts. The live gate's ⌘H
    line settles it: if a hidden app's real windows read ordered-in = 1, drop the `app.isHidden ||` exception; if they
    read 0, list for a hidden app only the windows an earlier list saw ordered in. Pin the chosen rule with a test.
34. (S4, 2026-12-12) Focusing as built. Every window comes to the front through the SkyLight pair
    (`_SLPSSetFrontProcessWithOptions` with the window id, then the make-key event record twice via
    `SLPSPostEventRecordTo`), on this desktop too; then AX main + raise when AX knows the window (this desktop, or
    minimized). A minimized window is unminimized through AX first; a hidden app is unhidden. This deviates from the
    brief's "same desktop: AX raise + activate": since macOS 14 a background app's request to activate another app may
    be refused (cooperative activation), and the quick ⌥Tab must not depend on it. Without the private calls:
    `NSRunningApplication.activate()` + AX raise; a window on another desktop then gets only its app activated (macOS
    moves to a desktop that holds the app's windows). Every call that is private or not callable from Swift is looked
    up by name (dlsym) in `Sources/App/PrivateAPI.swift`, never linked: `_AXUIElementGetWindow`, `GetProcessForPID`
    (public, but deprecated in 10.9 and so unavailable in Swift) and the four SkyLight ones. All six were found on
    macOS 27.0.1 (looked up only, nothing called). A missing one is logged once and Roundel takes the public way.
    Amended 2026-12-12 (S4 review L4): seven now, with `SLSWindowIsOrderedIn` (decision 33), found the same way. And
    `_AXUIElementGetWindow` has no public way at all: without it AX's windows have no ids and are skipped, so the list
    keeps only the windows on other desktops, and the recent order holds only the windows Roundel itself switched to
    (the Switcher touches each window it focuses). (← S4 re-check LOW-2, 2026-12-12: said "the recent order stays
    empty".)
35. (S4, 2026-12-12) Recent order as built (D6). FocusTracker watches every regular app with one AXObserver for its
    focused window, and registers the destroyed notification on each window when it is first in use (only those are
    in RecentOrder). A focus change counts only in the front app: a background app focusing a window it opened is not
    in use. An app's activation reads its focused window, and re-tries watching an app that could not be watched yet
    (just launched, or Accessibility granted later). Termination drops the app's observer and its windows. At start
    the front app's focused window seeds the order (S2 review L1); the Switcher touches a focused window at once (D22).
36. (S4, 2026-12-12 04:17) D30's "`codesign -s "Roundel Local Signing"` runs with no keychain prompt" did not hold once:
    during the S4 gate codesign started SecurityAgent and waited 9 minutes on a dialog while Akara was away. The
    session stopped its own codesign and test.sh processes (the dialog's clients), signed nothing more with the
    identity, and ran the gate with `ROUNDEL_SIGNING_IDENTITY` naming no identity (build.sh's test hook: ad-hoc).
    UNCONFIRMED why: the login keychain read as unlocked right after, and the same signing ran without a dialog at
    03:50 and 04:04. His step: one `bash config/roundel/test.sh` at the Mac, and "Always Allow" if the dialog shows.

37. (coord, 2026-12-12 04:3x) Away mode. At 04:17 `codesign --sign "Roundel Local Signing"` (S4's test run) raised a
    keychain dialog while his screen was LOCKED (the keychain itself has no timeout; the key most likely needs a one-time
    "Always Allow" for codesign — UNCONFIRMED; 03:50 and 04:04 signed without a dialog). Nobody can answer a dialog behind
    the lock, so while he is away every builder and reviewer runs the gate as
    `ROUNDEL_SIGNING_IDENTITY="No such identity" bash config/roundel/test.sh`: the two identity checks fail by
    construction and are accepted ONLY in away mode; everything else must pass. Merges continue on that gate, since
    build.sh's signing path is unchanged since S3 (where the full gate passed twice). At the Mac: answer "Always Allow"
    once (or run `security set-key-partition-list -S apple-tool:,apple:,codesign: -s -l "Roundel Local Signing"` and
    type the login password himself), then the full gate runs before the live checks.
38. (S4 review, 2026-12-12) Smaller rules from the review round (H1 is in decision 33, L4 in 22 and 34):
    - L1: the catalog reads the window server first, then AX. So a window only AX lists was opened in between, a real
      window, kept at the end. (← AX was read first, so an AX-only window was one closed in between, a stale entry.)
    - L2: when an app's AX request times out (`.cannotComplete`, for its window list or for one window's attributes),
      that list logs it once and skips the rest of the app's windows, since each further request would hold the
      keyboard another 0.25 s. A window's attributes are read before its id, so a hang shows on the first request.
    - L3: tests pin the thin-window rule (800 × 1 and 1 × 600 are left out) and that the desktop lookup is asked only
      for windows that passed every check before it.
    - L5: the focus step logs its own time, `focus: done in X ms`: it runs with the key tap on, so a quick ⌥Tab holds
      the keyboard for the `list:` time plus this one, and a commit for this one.
39. (S5, 2026-12-12) The wheel as built:
    - Core `WheelPicture` is all the views draw. Its slices carry the pid, the number (the place in the whole list,
      so page 2 starts at 13), the badge (WindowBadges over the whole list) and the angles. The centre carries the
      app name and the title. The page dots are empty for one page. A title longer than `Settings.centreTitleLength`
      (30) is cut to 29 characters and "…". It counts Characters, where the prototype counts UTF-16 units, so an emoji
      is never split. `WheelGeometry.point(atDegrees:radius:centre:)` places icons and dividers; a test pins that
      each slice's icon point picks that slice.
    - The views draw in `draw(_:)` with Core Graphics, so `cacheDisplay` captures them offscreen:
      `WheelPanel` (+ `WheelOverlay`), `WheelView` (+ `RingDrawing`), `SliceView`, `CentreView`. A fifth file,
      `WheelDrawing.swift`, holds what three views share (hex colours, `drawText`). The look's numbers sit in each
      view's `Look` enum. Settings keeps only the numbers Core uses (decision 8).
    - No flicker: the views live as long as the panel, and a redraw updates them in place. The slice boxes move only
      when the slice count changes. A slice or the centre redraws only when its content changes, so the icons are
      kept per open wheel (`NSRunningApplication.icon` returns a new image on every call). The panel is drawn and
      flushed before it is ordered in.
    - The panel: borderless, `.nonactivatingPanel`, never key or main, level `.screenSaver`, on all desktops and over
      full-screen apps, no shadow and no animation. It covers the screen that holds the mouse, with the wheel centred.
    - The mouse: an always-active tracking area on the overlay, which takes every hit. A move or drag sends
      `.mouseAt(NSEvent.mouseLocation, …)`, the reading the hotkey takes for `restingMouse`, so D9's "only after it
      moved" holds. A click commits on the mouse-up; the mouse-down is swallowed, so the app switched to gets no lone
      mouse-up. A mouse move that changes nothing is not logged.
    - `config/roundel/tools/render-wheel.sh` draws the wheel into a PNG from his sample windows without starting
      Roundel. test.sh typechecks it but never runs it (decision 41; ← "test.sh does not run it").
40. (S5, 2026-12-12) Look choices and differences from the prototype, all UNCONFIRMED until his live look check:
    - The dim: the brief asks for a light dim, but the prototype's A2 has none (its overlay class `a2` matches no CSS
      rule). Native uses variant A's rgba(5,8,14,.35). For no dim: `WheelOverlay.dim` at alpha 0.
    - The centre's picture slot shows the app's icon at 64 pt until S6. The prototype draws a light stand-in card with
      a 26 pt icon in its corner.
    - The rim glow: Core Graphics has no blur, so it is 9 nested round-capped strokes whose alphas add up to the σ 3
      blur's profile. It is not cut off: the prototype's filter region (the arc's box + 10 %) cuts the blur on the
      flat side of the top, bottom, left and right slices.
    - A page with one slice (the 13th window): the prototype draws no wedge (the sector's two ends meet, so the arc
      vanishes) and a 4° rim on the wrong side (large-arc flag 0). Native lights the whole ring with a closed rim and
      no divider (render `native-wheel-s5-page2.png`). (← S5 review MEDIUM-1, 2026-12-12: "draws a 356° rim, with its
      gap and the one divider at the bottom", a notch and a line where nothing ends.)
    - Measured on the two renders (sRGB): the ring, centre and wedge are within 1–3 units of the prototype, the glow's
      middle within 7 (85,112,151 against 88,115,158). The background differs only by the dim.
    - Icons cost about 8 ms per app the first time in the process (65 ms in one cold run), so the first ⌥Tab after
      login may show late. If it does, look the icons up once at launch.
    - Mouse-moved events reaching a never-key panel through the tracking area, and no old wheel shown for a frame on
      open, are UNCONFIRMED until the live check.
41. (S5 review, 2026-12-12) The review round (a separate Opus review):
    - MEDIUM-1: Core `WheelPicture.dividers` holds the angles of the lines across the ring, one at the end of each
      slice and none for a lone slice. Tests: `theOneSliceOfAPageHasNoDivider`, `fourSlicesHaveADividerAfterEachSlice`.
      A slice that spans 360° gets a closed rim, and the whole-ring wedge stays.
    - MEDIUM-2: no render goes into the repo, which is public, so PNGs would weigh on every clone. `render-wheel.sh`
      needs the output path (← it defaulted to `config/roundel/prototype/`). The three renders go to the branch
      `prototype/roundel-wheel` with the prototype (16b), which the coordinator makes after the squash merge.
    - Privacy: the sample titles name none of his projects: "notes — claude", "Inbox", "Weather — Google Search"
      (the renderer, the tests and the prototype).
    - LOW-1: the show step is logged like the focus step, `show: drawn in X ms (N icons)`, since the key tap holds the
      keyboard meanwhile. N is the number of apps on the page, one icon each.
    - LOW-2: test.sh typechecks the renderer (`render-wheel.sh --typecheck`, from the renderer's own file list), so a
      later slice that changes the wheel's views cannot break it unnoticed. A failure stops the gate, as a failed
      test build does.
    - The Switcher class is 139 of the about 150 lines a type may have, so S7 puts the window actions in a new type
      (the S7 brief says how).
42. (S6, 2026-12-12) The centre's picture as built (replaced by decision 66: every window has its still now):
    - Core `PreviewRequests` (pure values) decides which still to take and what the centre shows meanwhile. App
      `WindowPreview` takes the stills with ScreenCaptureKit, and `CentreView` draws the slot. `WheelPanel` tells the
      preview when a wheel opens, what its centre shows (on show and on every redraw) and when it closes. The
      Switcher is unchanged: 139 lines.
    - The rules, in order. No Screen Recording when the wheel opened, a minimized window or an app without windows:
      the app's icon at once, and no ScreenCaptureKit call. A still of the window already came back in this wheel: it
      shows at once. Else one still is taken, one at a time: a pick made while one is out waits, and when it comes
      back only the window chosen by then is taken. That is the debounce, with no timer. Meanwhile the last picture
      stays (the no-flicker rule); with none yet, the icon. A test pins two fast picks: the old picture stays between
      the answers and the last answer wins.
    - Request ids count stills, not picks (← the brief: "a request id per pick"): a pick served by the icon rule or
      by a kept still takes no still, so it needs no id. The ids go on from wheel to wheel, so an answer from an
      earlier wheel never passes for one of this wheel's.
    - An answer for a slice no longer chosen is not shown, but it is kept for the open wheel (← the brief: "answers
      for a slice no longer chosen dropped"). When the pick comes back to that window, its still shows at once and
      none is taken again. Every still is let go when the wheel closes.
    - A blank still (every pixel one colour, its alpha left out since decision 45; Core `StillCheck`), a failed one,
      or one with no answer within 1 s (decision 45) shows the icon. It is kept, so that window is not taken again in
      the same wheel.
    - ScreenCaptureKit, from the main actor:
      - Once per wheel, on its first still: `SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly:
        false)`. It gives the windows of every desktop, as decision 5 lists them.
      - Per still: `SCContentFilter(desktopIndependentWindow:)` and an `SCStreamConfiguration`. The configuration
        holds the window's shape fitted into the 124 × 78 slot at 2 pixels per point (`WheelGeometry.fitted`), with
        `scalesToFit`, `showsCursor = false` and `ignoreShadowsSingleWindow`.
      - The still itself: `SCScreenshotManager.captureImage(contentFilter:configuration:)` (macOS 14). Its
        configuration has every option used here, and it hands back a `CGImage`. The macOS 26
        `captureScreenshot(contentFilter:configuration:)` was not needed.
    - Swift 6: `WindowPreview` and its per-wheel `WindowStills` run on the main actor, and ScreenCaptureKit's async
      calls resume there. The compiler's data-race checks run when SIL is made (`-emit-sil` or a build), not under
      `-typecheck`. The app compiles with no errors and no warnings.
    - The log lines, never with a title, never with a picture:
      - `preview: window <id>, a still in X ms`
      - `preview: window <id>, no picture (<why>) in X ms`
      - `preview: ScreenCaptureKit listed N windows in X ms`, once per wheel
      - `preview: window <id>, no answer within 1.0 seconds` (decision 45); a still that comes back after that, or
        after the wheel closed, has `, too late` at the end of its line
      Stills are never written to disk.
    - UNCONFIRMED until the live gate (nothing here ran ScreenCaptureKit):
      - whether it gives a picture of a window on Desktop 2 or of a hidden app (if not: `blank` or an error, and the
        icon);
      - whether macOS 27 shows its capture indicator, or a periodic "continue to allow" prompt, for these stills;
      - the time per still and for the window list;
      - what the permission check at open adds to `show: drawn in X ms`.
43. (S6, 2026-12-12) Permissions; this settles decision 29's open point.
    - The menu-bar item shows while Accessibility or Screen Recording is missing. Its image description and tooltip
      name what is missing: "Roundel needs Screen & System Audio Recording", the pane's name since macOS 15
      (decision 45; ← "Roundel needs Screen Recording").
    - A click checks both again and opens the pane of the first one missing, Accessibility first.
    - Screen Recording is only checked with `CGPreflightScreenCaptureAccess`: at launch, on the Accessibility
      notification, on a click, and when a wheel opens. Since decision 45 the wheel's check reaches the item too. It
      is never asked for: nothing calls `CGRequestScreenCaptureAccess`. (Since decision 65 a click on the item asks.)
    - The launch line says that without it the centre shows the app's icon.
    - UNCONFIRMED on macOS 27:
      - the pane URL `x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture`;
      - whether Roundel is in that list without having asked (it is not: decision 65);
      - whether a grant works without restarting Roundel (macOS used to ask to quit and reopen the app).
44. (S6, 2026-12-12) Look choices, UNCONFIRMED until his live look check (render `native-wheel-s6.png`):
    - The card: the still keeps its window's shape. It is fitted into the prototype's 124 × 78 slot and centred, at
      .95 opacity, with corners 8 (less for a very narrow card).
    - The app's icon is 26 pt at .85, 8 pt in from the slot's bottom right corner. It stays at the slot's corner, so
      it does not move while Tab cycles; for a tall window it stands beside the card.
    - Without a picture, the centre shows decision 40's 64 pt icon.
    - A picture kept until the chosen window's still comes back is not dimmed. A still should come back within
      frames, and dimming it on every Tab would blink. Meanwhile the name and title already show the new window. If
      the wait shows, dim the kept picture in `CentreView.drawCard`.
    - The renderer draws a made-up still and never one from the screen: `render-wheel.sh <out.png> 1 12 picture`.
      Since WheelPanel now holds the preview, the renderer also compiles WindowPreview, Permissions and Log. It never
      makes a WheelPanel, so nothing there calls ScreenCaptureKit or checks a permission.
45. (S6 review, 2026-12-12) The review round (a separate Opus review: merge-ready, 0 HIGH):
    - MEDIUM-1, a still that never comes back:
      - The problem: it kept Core's one-still queue waiting for the rest of the wheel. Later picks took nothing, and
        the card showed an old window under the new name.
      - The fix: a second Task in `WindowPreview` answers each still with no picture after `stillDeadline` (1 s,
        UNCONFIRMED until the live `preview:` times). Core, unchanged, takes whichever answer comes first and ignores
        the other.
      - The log says `no answer within 1.0 seconds` only when the deadline is the answer that counted.
      - Test: `aStillAnsweredAfterItsDeadlineIsIgnored`. A mutant without Core's `request == out` check fails it.
      - A capture macOS never answers still holds its wheel's window list until it does.
    - LOW-1, the wheel's check now reaches the menu-bar item:
      - The path: `WindowPreview` → `WheelPanel.onScreenRecordingChecked` → main.swift →
        `Permissions.screenRecordingChecked(isGranted:)`.
      - That call updates Screen Recording alone: no second preflight, no Accessibility check.
      - A grant with "Later" takes the item away at the next ⌥Tab, and a revoke brings it back.
      - The Switcher is untouched.
    - StillCheck, a black window shape:
      - A window ScreenCaptureKit cannot see may come back as its shape in black, with clear round corners
        (UNCONFIRMED).
      - The pixels are now compared by colour with the alpha left out, so clear and black count as one colour.
      - ← The review asked to compare opaque pixels only. That would read a window with a see-through background (a
        terminal at .82) by its text alone, so an empty shell with one colour of text would show the icon.
      - Tests: `aBlackWindowShapeWithClearCornersIsBlank` and `aTranslucentWindowWithOneColourOfTextIsNotBlank`. A
        mutant with the opaque-only rule fails the second.
      - A shape in another single colour, with clear corners, still counts as a picture.
    - Wording: the item names Screen Recording's pane as macOS 15 does, "Screen & System Audio Recording"
      (UNCONFIRMED on 27).
    - The nit is left: one `milliseconds(since:)` in Log.swift for WindowPreview and the Switcher.
      - The Switcher's helper gives a `Double`, which it also compares with the 100 ms list budget.
      - Sharing one helper would change three Switcher lines and remove its helper, not swap one call, so both
        helpers stay.
    - S7's brief gains a line: reset ScreenCaptureKit's window list when S7's refresh after W/M/Q/H brings a window
      the list lacks.
    - LOW-2 waits for his OK, because it is a file split: move `WheelOverlay` out of `WheelPanel.swift` into its own
      file. The renderer would then stop compiling WindowPreview, Permissions and Log, and stop linking
      ScreenCaptureKit.
46. (S7, 2026-12-12) The action keys as built (`Sources/App/WindowActions.swift`). Each does what AltTab's does, as
    read through summaries of its `src/switcher/state/Window.swift` and `Application.swift` (the verbatim code was not
    seen; written fresh, AltTab is GPL-3):
    - W presses the window's close button (AX), so the app closes it its own way. A "Save changes?" sheet keeps the
      window and its slice.
    - M reads the window's minimized attribute now and turns it the other way. F does the same with `AXFullScreen`.
      No public header declares that name. AppKit exports `NSAccessibilityFullScreenAttribute`, and the exact string
      is in macOS 27's system libraries (both read 2026-12-12). UNCONFIRMED until the live F.
    - W or M on a full-screen window: out of full screen first, then the step 1 s later (AltTab: AX ignores a
      minimize during that animation). The 1 s is UNCONFIRMED on 27.
    - (S7 review LOW-3, 2026-12-12) That 1 s step outlives the wheel: the close or minimize still runs after ⌥ is
      released, as AltTab's does. Its observer is gone by then, so a wheel opened within that second keeps the slice
      until the next ⌥Tab.
    - Q calls `NSRunningApplication.terminate()`, the normal quit: the app may ask to save, or say no. Finder quits
      only when it shows a Quit item (`com.apple.finder QuitMenuItem`). His Mac does not set it, so Q on Finder does
      nothing and the log says why.
    - H calls `hide()` or `unhide()` by the app's state now. Showing the app does not activate it.
    - Three differences from AltTab, on purpose:
      - a second Q never force-quits (AltTab's does; the S7 brief says never force);
      - no beep where AltTab beeps (W, M, F on an app without windows): Roundel does nothing, silently. His call at
        the live gate;
      - W, M and F on a window on another desktop do nothing, and the log says why. Roundel has AX elements only for
        the windows on the desktop on screen and the minimized ones (D33). AltTab reaches the others another way
        (not read).
    - Core: `WindowAction.needsAWindow` (W, M, F). `reduce` runs no action for them on an app without windows. Tests:
      `wMAndFDoNothingThere` failed first, and a mutant that blocks every key there fails `qAndHRunOnTheApp`.
    - The wheel draws no mark for a hidden app or a minimized window (the prototype has none). "H keeps the slices,
      marked hidden" means the entries' `isAppHidden`; the log shows `app hidden`.
47. (S7, 2026-12-12) How the wheel learns an action's result: from macOS's notifications. Nothing polls.
    - `ActionResults` (in `WindowActions.swift`) hears two kinds of answer:
      - Q, H: NSWorkspace's did-terminate, did-hide and did-unhide, for every app, from launch on. A closed wheel
        ignores them.
      - W, M: the window's destroyed, miniaturized and deminiaturized AX notifications, on its own element, from the
        key until the wheel closes (one AXObserver per window; `.hide` ends them).
    - Each answer calls `Switcher.listChanged()`. On an open wheel it reads the list again, with the same timed
      `list:` line as ⌥Tab, gives WheelPanel the new window ids, and sends `listRefreshed`. `reduce` follows the pick
      (D25) and redraws.
    - F refreshes nothing. The window keeps its slice either way, and a list read on its full-screen desktop would
      leave the first desktop's windows without AX elements, so W, M and F on them would do nothing. D7 names W, M,
      Q and H for the refresh.
    - A "Save changes?" sheet after W, or a dialog after Q, sends no answer. The slice stays until its window or app
      goes.
    - Apps that report `isTerminated` are left out. The refresh runs on the terminate notification, when NSWorkspace
      may still list the app (UNCONFIRMED). (S7 review LOW-2, 2026-12-12: Core's `listsWindows(of:)` decides it,
      decision 51; ← WindowCatalog's own filter.)
    - ScreenCaptureKit's list (D45's brief line): `WindowStills.forgetList(ifItLacksAnyOf:)` drops the wheel's list
      when the refreshed list has a window it lacks, and the next still reads it again. Known limits: a first list
      still being read is left as it is, and a window ScreenCaptureKit never lists makes each refresh read the list
      again.
    - The Switcher class is now 150 lines, the limit: `.run` hands over in one line, `.hide` gained one line, and
      `listChanged` is seven. The next change to the Switcher moves something out first, with his OK (the growth
      rule).
    - UNCONFIRMED until the live gate:
      - that AX sends the three window notifications to an observer on the window's element (FocusTracker already
        relies on destroyed, D35);
      - whether the first Q brings an Automation dialog on 27;
      - a W, M, Q or H after F, on the full-screen desktop: the first desktop's windows lose their AX elements until
        the next ⌥Tab.
48. (S7, 2026-12-12) Apps without windows (D5), as built.
    - Core `WindowRules.appsWithoutWindows(_:listed:)` lists each regular app with no window in the merged list, in
      NSWorkspace's order, each once, with the app's hidden state. An app whose only windows the rules leave out (a
      palette) is one too. The catalog puts them after every window, and RecentOrder keeps them last (D23).
      (S7 review, 2026-12-12: never Finder, decision 50, and never an app that has quit, decision 51.)
    - Tests: five in `AppsWithoutWindows`. Three mutants of the rule (no hidden state, no regular-app filter, no
      each-once) each fail exactly one of them.
    - Choosing one: WindowFocus opens the app at its bundle (`NSWorkspace.openApplication(at:configuration:)`), as a
      click on its Dock icon does. The app is activated and gets the reopen event, on which most apps show a window.
      AltTab does the same. On an error, or without a bundle, the app is only activated. This deviates from the S7
      brief's "activates the app": activation alone shows no window, and macOS 14 and later may refuse it from a
      background app (D34). UNCONFIRMED until the live gate. (S7 review LOW-1, 2026-12-12: no Recent Items entry, no
      LaunchServices dialog, and only an `.app` bundle; decision 51.)
    - W, M and F do nothing there (D46); Q and H act on the app.
49. (S7, 2026-12-12) S7's reducer tests are in a new `Tests/ActionKeyTests.swift` (six tests, two suites), not in
    `SwitcherStateTests.swift`. That file is 477 lines, past the ~400 a file may have, and its split into
    `ListRefreshTests.swift` still waits for his OK (the S2 line). The new file repeats its mouse point and two
    helpers (`opened`, `after`), so that file stays untouched; the split can share them from one place.
    Tests: 178 → 189, in 36 suites.
50. (S7 review MEDIUM-1, 2026-12-12; the coordinator's call, from his words "should work fully as current installed
    alt+tab") Finder with no open window does not show.
    - His AltTab 11.11.0's default blacklist hides Finder when it has no open window (`com.apple.finder`,
      `whenNoOpenWindow`). This was read from the app's binary strings; UNCONFIRMED from its source.
    - Only that rule is ported. Decision 8 still leaves the configurable blacklist out.
    - `RunningApp` gains `bundleID`; this rule is its consumer. `appsWithoutWindows` skips `com.apple.finder`, and
      Finder's windows still show.
    - Tests: `finderWithNoWindowIsNotAnAppWithoutWindows` failed first. A mutant that puts the rule into
      `listsWindows(of:)` fails `finderWithAWindowStillShows`.
    - The effect: a quick ⌥Tab with one window open no longer opens a Finder window. Its second entry was then the
      first app without windows, often Finder.
    - Reversible: drop the bundle-id check in `appsWithoutWindows`.
51. (S7 review, 2026-12-12) The rest of the review round (a separate Opus review: merge-ready, 0 HIGH):
    - LOW-1: WindowFocus opens an app without windows with `addsToRecentItems = false` and
      `promptsUserIfNeeded = false` (Gatekeeper's own dialog still shows when needed). It opens only an `.app` bundle
      and activates any other app.
    - LOW-2: the rule for an app that has quit moved into Core. `RunningApp.isTerminated` makes `listsWindows(of:)`
      false, so AX is not asked, the merge drops its windows, FocusTracker does not watch it, and it is no app
      without windows. Test: `aTerminatedAppIsNeverAnAppWithoutWindows` (failed first).
    - LOW-3: a line in decision 46. The 1 s full-screen step outlives the wheel.
    - LOW-5: an app without windows logs `app hidden` when hidden.
    - LOW-S1, wording: WindowActions names three differences from AltTab, the beep included. `listChanged`'s doc
      says it also runs for any app's quit, hide or show while the wheel is open. The Switcher class stays at 150
      lines.
    - LOW-4 stays as built, as decision 45's brief line asked: the reset goes Switcher → WheelPanel →
      WindowPreview → WindowStills. The simpler alternative, for later: WindowStills reads its list again, once per
      window per wheel, when a window is missing from it, with no call through the Switcher or WheelPanel.
    - Tests: 189 → 192, in 36 suites.
52. (S8, 2026-12-12) Install as built (install.sh's Roundel block, after clip-bridge's):
    - First `build.sh --check ~/Applications/Roundel.app`. It gives exit 0 and "unchanged" when the sealed hash matches
      the sources and the signature is valid (the rule a build uses), so nothing is built or signed and no keychain
      dialog can show; else exit 1 and "needs a build". `--check` is build.sh's only change: its build and signing
      lines are as in S3, so decision 37's premise holds.
    - On "needs a build": build.sh into `Roundel.app.new`; then the old bundle moves into a new temp folder
      (`$TMPDIR/roundel-replaced.XXXXXX`, printed; macOS empties temp folders by itself, nothing is deleted); then
      `.new` moves into place. This deviates from the brief's "then mv over": BSD `mv` puts a folder INSIDE an
      existing folder, says nothing and exits 0 (probed 2026-12-12), so `.new` would have landed inside the old bundle.
    - A failed build or move returns before the old bundle is touched: no plist is written, the agent is not
      restarted, and a Roundel already running keeps running (clip-bridge's rule).
    - codesign signs a folder named `Roundel.app.new` as an app bundle, and the signature stays valid after the rename
      (probed ad-hoc, 2026-12-12).
    - Every run then writes the plist and restarts the agent (bootout → `wait_until_agent_is_gone` → bootstrap),
      unchanged or not, as clip-bridge's block does.
    - After a build signed ad-hoc, install.sh says both permissions must be given (again). It reads
      `Signature=adhoc` from the new bundle, not from build.sh's message.
    - Tests: test.sh's "install.sh's steps", 7 checks in its temp folder. `--check` on a missing bundle needs a build
      and builds nothing; build.sh builds `.new`; after the move `--check` says unchanged; a second build.sh says
      unchanged and leaves the program as it was (the brief's case: decision 30's S3 check, now also on the moved
      bundle); `--check` on an outdated bundle needs a build and leaves it as it was. Red first: the three answer
      checks failed before `--check` existed (build.sh took `--check` for its output path and stopped at mkdir).
    - install.sh's own lines run for real only at the live gate. Before that, a sandbox ran them cut out of install.sh
      verbatim (the function and its condition; ad-hoc, a temp Applications folder, no launchctl): a first install,
      an unchanged second run, a replace after a change, and a failed build all did as above.
    - (S8 review MEDIUM-1, 2026-12-12; option b of the review) The build-and-swap steps moved out of install.sh into
      `config/roundel/install-app.sh <app>`, which runs under its own `set -euo pipefail`: `build.sh --check` → a
      build into `<app>.new` → the old bundle into `$TMPDIR/roundel-replaced.XXXXXX` → `.new` into place. It prints
      each step, the ad-hoc note included, and deletes nothing; exit 0 means `<app>` is current. install.sh's block
      calls it: on exit 0 the plist and the restart, else the "not installed" lines. The function
      `install_new_roundel`, its `|| return 1` lines and its "set -e is off" comment went with the move (a function
      called after `||` runs with set -e off; a ← comment in install.sh says so). The note reads the signature with
      `|| true`: it informs, and must not turn a finished install into a failed one. `ROUNDEL_BUILD_SCRIPT`, for
      test.sh only, names a stand-in for build.sh.
    - (S8 review MEDIUM-1, 2026-12-12) test.sh runs install-app.sh itself on its temp folder, TMPDIR pointed inside
      it. The 7 checks of the "Tests" bullet above became 14, along every path:
      - `--check` on a missing bundle needs a build, and builds nothing.
      - A first install puts Roundel.app in place, and `--check` then says unchanged.
      - A second build.sh says unchanged, and so does a second install-app.sh; both leave the program as it was.
      - `--check` on a bundle with the right hash but a broken seal (a file added after signing) needs a build.
      - `--check` on an outdated bundle needs a build, and leaves it as it was.
      - A failed build exits non-zero and leaves every file of the installed bundle as it was. It runs a stand-in
        that answers `--check` as build.sh does and fails every build.
      - A replace puts a current bundle in place, and not inside the old one (`[ ! -e Roundel.app/Roundel.app.new ]`).
        The old bundle, still outdated, is in a `roundel-replaced` temp folder.

      Red first: with no install-app.sh, 8 of them failed. The broken-seal and outdated checks passed already, on
      build.sh's existing rule. The sandbox above is superseded: it cut lines out of install.sh, and those lines are
      gone.
53. (S8, 2026-12-12) The plist adds `ProcessType Interactive` to the brief's keys. `man launchd.plist`: left
    unspecified, launchd "will apply light resource limits to the job, throttling its CPU usage and I/O bandwidth",
    and Roundel holds the keyboard while it reads the window list (decision 32's 100 ms budget). The effect is
    UNCONFIRMED until the live `list:` and `show:` times. Reversible: drop the key.
54. (S8, 2026-12-12) install.sh no longer starts OmniWM: its "Start" loop opens AltTab and Stats, and the old line stays
    as a dated ← comment.
    - Found while building S8: the loop opened OmniWM on every run. So the live gate's own `bash install.sh` would have
      started it, with Option+Tab (focusPrevious) and Option+1…9 bound in its saved `config/omniwm/settings.toml`
      (decision 15), and its tiling across his two desktops.
    - OmniWM stays installed (APPS), its settings are still copied, and install.sh still tries to bootstrap its
      scratchpad agent; S8 does not touch that block. The agent is `launchctl disable`d since 2026-10-08
      (`launchctl print-disabled gui/$(id -u)` lists `"com.mac-dotfiles.omniwm-scratchpads" => disabled`, read
      2026-12-12), so the bootstrap fails and nothing restarts. Every install.sh run prints launchctl's bootstrap
      error there and goes on, because the bootstrap is the first command of an `&&` list, which set -e lets pass.
      Harmless, and not Roundel's. The error's exact text is UNCONFIRMED: nothing was bootstrapped here.
      (← 2026-12-12, S8 review LOW-1: said "not loaded today … after an install it restarts every 20 s (his call)";
      it is disabled, so it never runs.)
    - Reversible: put OmniWM back in the loop.
55. (S8, 2026-12-12) restore.sh: bootout, then `rm -f` the plist exactly as its scratchpad and clip-bridge blocks do
    (the brief's "remove the plist"; the coordinator's "move the plist out … the way the house does" read as that
    removal), then `tccutil reset All com.mac-dotfiles.roundel`. The app, the log and the certificate stay, and the
    README says how to remove them by hand. UNCONFIRMED on 27: that `tccutil reset All` clears both lists for an app
    in ~/Applications.
56. (S8, 2026-12-12) Names in install.sh, restore.sh and the README: the Accessibility list is "Device Control and Data
    Access", as install.sh's AltTab line (2026-10-07) and Permissions.swift's note call it on macOS 27; Screen
    Recording's list is "Screen & System Audio Recording" (decision 45, UNCONFIRMED on 27). The menu-bar item's
    tooltip still says "Roundel needs Accessibility" (`Permission.name`); S8 changes no app code. If the live gate
    shows the list under the new name only, rename it there.
57. (S8 review, 2026-12-12) The review round (a separate Opus review: APPROVE, 0 HIGH):
    - MEDIUM-1: install-app.sh and its checks (decision 52, its last two bullets).
    - LOW-1: decision 54's scratchpad bullet corrected (the agent is disabled, there is no 20 s loop); the live gate
      notes the bootstrap error it prints.
    - LOW-2: his certificate is valid 2026-12-11 → 2027-12-11 (365 days, the Certificate Assistant's default; read
      2026-12-12 with `security find-certificate -c "Roundel Local Signing" -p | openssl x509 -noout -dates`).
      - The README's how-to now ticks "Let me override defaults" for 3650 days. It also says what to do on expiry:
        delete the old certificate, make a new one, and give both permissions once more on the first build signed
        with it.
      - `man codesign`: "If there are multiple matches, the operation fails", hence "delete the old one first".
      - install.sh's "not installed" lines name signing (the keychain's OK, a valid, unexpired certificate) next to
        the Command Line Tools.
      - UNCONFIRMED: whether codesign signs with an expired self-signed identity (a rebuild is expected to stop at
        signing).
      - UNCONFIRMED: whether an expired certificate still counts as a match for the name.
      - UNCONFIRMED: that the installed bundle keeps working past the date. `man codesign`: only a signature made
        with the `expires` flag considers expiration, and build.sh does not set it.
      - UNCONFIRMED on 27: the assistant's pages after the override.
    - LOW-3: restore.sh says when `tccutil reset` did not clear Roundel's permissions ("remove Roundel with − in both
      lists"), and the README says the same.
58. (2026-12-12 ~14:00, Akara at the first live test: "can you change shorcut to command + tab and hide built in tab
    siwtcher ? as altTab app did ?") The wheel opens on ⌘Tab, and macOS's own switcher is off while Roundel can open the
    wheel. Every line above and below that says ⌥ as the held key, or "⌘Tab still opens AltTab", is from before this.
    - macOS's own ⌘Tab and ⌘⇧Tab are its system hotkeys 1 and 2. `SLSSetSymbolicHotKeyEnabled` turns them off and on
      (measured on 27.0.1: status 0, and they stay off after the process that did it has ended).
    - ⌘Tab is never dead: macOS's switcher goes on again when Accessibility is missing, and on SIGTERM (`launchctl
      bootout`: install.sh, restore.sh). After a crash launchd starts Roundel again, and it claims ⌘Tab.
    - One place names the held key (`HoldKey`).
    - Roundel's ⌘Tab is a shared hotkey, as AltTab's is (read in its source, `KeyboardEvents.swift`). macOS refuses an
      exclusive one (-9878), also while its own switcher is off (measured twice, by the review and by the session). So
      with AltTab running both would open: install.sh no longer starts AltTab, and its start at login must go off.
      (← the first build asked for an exclusive one, after a probe on an unused key, where macOS allows it: it would
      never have opened the wheel. The review found it before any install.)
    - Reversible: the three values in `HoldKey.swift`, `claimCommandTab` without the system-hotkey calls, AltTab back in
      install.sh's loop.
59. (2026-12-12 ~14:30, found while checking what else ⌘ changes) Two fixes that the held ⌘ needs:
    - The key tap moved from the session point to the HID point, where the keyboard's events enter macOS. A read of
      macOS's system hotkeys on his Mac shows ⌘Esc (73 and 260), ⌘Space (64, Spotlight) and ⌘M (233) on, and Esc,
      Space and M are keys of the wheel. AltTab's source and its report #5585 say a session tap hears ⌘Esc only after
      the Game Overlay took it, and a HID tap hears it first. For Space and M the order at the session point is
      UNCONFIRMED; at the HID point it no longer matters.
    - A ⌘Tab that Carbon reports on an open wheel counts as Tab. The first live run settled decision 28's table on row
      (i): 26 Tabs gave 26 `tab` lines and no `hotkey: dropped`. Row (iii) is the password field: macOS hides key
      presses from every tap there, but not the change of ⌘ (AltTab's source), so Tab comes by the hotkey, and the
      release by the tap. Known limit, in the README: Esc, digits and the letter keys do nothing to the wheel there.
60. (2026-12-12 ~14:35, found when an install waited at the keychain's password window and was stopped) install-app.sh
    moves an `<app>.new` left by a stopped build into a `roundel-interrupted` temp folder before it builds. The left-over
    holds codesign's half-written `Roundel.cstemp`; built over, codesign exits 0 but seals that file and then removes it,
    so `codesign --verify --strict` fails and every later install builds again. test.sh checks it (red without the fix).
61. (2026-12-12 ~15:00, the review of decisions 58–60: a separate Opus review, "fix first": 2 HIGH, 3 MEDIUM, 4 LOW)
    - HIGH-1: the shared hotkey (decision 58, its fourth point).
    - HIGH-2: an app that has ended is heard from `NSWorkspace.runningApplications` (KVO). macOS sends no
      `didTerminateApplicationNotification` for agent apps, and AltTab, which turns macOS's switcher on again as it
      quits, is one.
    - MEDIUM-1: ⌘ is read from `.hidSystemState`, the keyboard itself, as the tap hears it. `.combinedSessionState` also
      counts a ⌘ held over remote control (a Chrome Remote Desktop host runs on this Mac), whose release the tap never
      hears. A remote ⌘Tab is now a quick switch to the previous window (UNCONFIRMED live).
    - MEDIUM-2, a choice: ⌘⇧Tab with no open wheel does nothing. macOS's own is off with ⌘Tab, and AltTab's ⇧ also works
      only while it is open. A second hotkey that opens the wheel one step back would change that. README says it.
    - MEDIUM-3, a known limit: in a password field Q and W reach the app in front. README says it. AltTab registers
      hotkeys for its keys while it is open; Roundel can do the same if he meets this.
    - LOW: every normal quit gives ⌘Tab back, not only SIGTERM (which is now a normal quit); a press that finds
      Accessibility gone gives it back too; words that were no longer true; `CommandTabOwner` is gone, since with a shared
      hotkey it said one `&&`; `HoldKey` moved from Core to App, the only place that uses it, so it needs no copied
      number and no test.
    - Checked with the real HotkeyTrigger and KeyTap in a small test program on his Mac (Accessibility came from the
      terminal; no key was pressed): the hotkey registers (status 0) and macOS lets a normal program have a tap at the
      HID point; macOS's switcher goes off at the start, off again after an agent app turned it on and quit (a stand-in
      for AltTab), and on at SIGTERM (exit 0); after a hard kill it stays off until the next start, which claims it.
    - Re-check of fb9a581 (the same reviewer): APPROVE, all closed, 4 LOW. Three are texts (README, this plan's S9,
      install.sh). The fourth: every check of Accessibility now claims ⌘Tab again (`onAccessibilityCheck`), not only one
      that finds a change, since a press may have found the change first and given ⌘Tab back.
62. (2026-12-12 ~16:50, Akara at the first live ⌘Tab: "it doesnt switch to google window") A window on another desktop is
    raised through AX too. Decision 34 had the SkyLight pair alone for it, as AX lists no such window. Measured with
    Roundel's own code between his two desktops, from a checked start, in random order:
    | way | its desktop came on screen |
    |---|---|
    | the SkyLight pair alone (as it was) | 0 of 5 |
    | the pair, then the AX raise | 6 of 6, after about 0.4 s |
    | `activate()` alone | 6 of 6, but it cannot name a window |
    | the pair, then `activate()` | 1 of 6 |
    | the new code | 12 of 12, both ways |
    - The element for the raise is the one the app gave while the window was on screen. For a window Roundel has not seen
      there yet, the app's elements are tried by their numbers (a tenth private call, `_AXUIElementCreateWithRemoteToken`;
      the layout yabai uses, MIT). His windows have the numbers 42 to 59, found within 25 ms; after 100 ms
      no further number is tried.
      With no element at all, the app is activated instead.
    - W, M and F now work on a window on another desktop as well: decision 46's difference from AltTab is gone.
    - No unit test can reach this (it needs real windows on two desktops), so the S9 live list has it.
63. (2026-12-12 ~17:00, Akara: the wheel does not show at once) The wheel no longer waits for a slow app. It asked the apps
    one after another, so each busy one added its time: 245 to 620 ms for the list in one run during a build, against 20
    to 25 ms on a quiet Mac. This is the case decision 32 left open.
    - Every app is asked at the same moment (`AXWindowReader`), and the wheel waits 30 ms at most. A late app is listed by
      what it said of its windows before (Core's `AppAnswers`, kept by window, as an app names only the windows of the
      desktop on screen). A window on screen that its late app never told of is listed under the app's name: left out, it
      would be the window in use, and a quick ⌘Tab would go to the wrong one (Chrome did this in the live trials).
    - Measured with a test app that always answers late: 110 ms per list (436 the first time) became 44 to 55 ms. 300 lists
      without a pause: 11 ms on average, always the same 6 windows.
    - The first list is read as Roundel starts, so the first ⌘Tab after a login no longer waits for every app's first
      answer.
    - Each ⌘Tab logs the whole wait: `hotkey: answered N ms after the press (heard after M ms)`.
    - The AX part of WindowCatalog became a file of its own, as it was rewritten.
    - Known limits, each for one wheel, while its app is late: the title may be an old one; a window minimized since the
      app last answered is missing (off screen alone does not say minimized: an inactive tab and a window closed to the
      menu bar look the same); a popup or a palette the app never told of can be a slice.
64. (2026-12-12 ~17:20, Akara: right after a switch the wheel comes only on the second press) The key tap lets macOS hear
    the release of every key it saw go down.
    - The cause: the Tab that opens the wheel goes down before the tap is on, and the tap then swallowed its release. So
      macOS counted Tab as held, and the next ⌘Tab was a repeat, which is no hotkey. Its release passed, as the tap was
      off, and the press after it worked. Read live: `CGEventSource.keyState` said Tab was down 84 s after the wheel
      had closed.
    - The rule asks macOS itself (`keyState` in KeyTap.handle), so there is no list of pressed keys to keep right over an
      auto-repeat, a tap timeout or a wheel that closes with a key held. Keys pressed on the open wheel stay its own.
    - It is older than ⌘Tab: ⌥Tab had it too. No unit test can reach it, so the S9 live list has it.
65. (2026-12-12 ~17:25) A click on the menu-bar triangle asks macOS for Screen Recording (`CGRequestScreenCaptureAccess`),
    then opens the pane. Decision 43 had it never asked for, but macOS lists an app there only once it has asked: Akara
    opened the pane five times, and there was no Roundel to turn on.
66. (2026-12-12 ~17:45, Akara: "А можно внутри каждого wheel показывать скриншот открытого окна ? или live не видео но
    хотя бы понимать что открыто") Every slice shows a still of its window. He chose look 1 of three
    (`config/roundel/prototype/slice-pictures.html`): small pictures, the wheel as big as before. This amends decision 10
    (a still of the chosen window) and replaces decision 42's rules.
    - The card has the window's own shape, fitted into 98 × 62 pt with up to 8 slices on the ring and into 74 × 46 pt with 9
      to 12; the chosen one is a tenth larger. The app's icon is over its lower edge and the number on its corner. A card
      has no "n/m" badge: the pictures tell an app's windows apart. A slice without a picture looks as before, and so does
      the whole wheel without Screen Recording (its render is the same, byte for byte).
    - Core's `WindowPictures` (← `PreviewRequests`): a wheel that opens takes one still of every window on its list, all at
      once, the second page's too. The last pictures stay in memory, so the next wheel shows them at once, and each new
      still replaces its own in place. An older still never replaces a newer one; a blank or failed one changes nothing;
      a minimized window keeps the picture it had. The next wheel after a window is gone lets its picture go (an app may
      keep a closed one, hidden), and all of them when Screen Recording was taken away. The wheel's views keep the still
      they drew last; nothing is ever written to disk.
    - The centre shows the same still, larger. A window without one shows its app's icon there at once (← decision 42: the
      last window's picture stayed, under the new window's name).
    - Measured with a test tool that has the permission, on 7 windows and a busy Mac: 130 to 250 ms for all stills at once,
      230 to 310 ms one after the other, and about 45 ms before them for ScreenCaptureKit's window list. A window on another
      desktop has its picture, which settles that open point of decision 42.
    - The permission check takes 5 to 19 ms. It was made before the wheel's first frame; it is made after it now, off the
      main thread.
    - Decision 45's deadline is gone with the queue it protected: a still that never comes back leaves its window the picture
      it had, and the next wheel asks again.
    - UNCONFIRMED until Screen Recording is granted: the times in Roundel itself, macOS's capture indicator or a periodic
      "continue to allow" prompt, and whether a switch gets slower while the stills are taken.
67. (2026-12-12 ~18:00, the review of decisions 62 to 65: a separate Opus review, "fix first": 1 HIGH, 3 MEDIUM, 7 LOW)
    - HIGH-1: M on a window whose app then answers late took the window out of the open wheel, and the next key acted on
      another one. An open wheel that reads its list again waits up to 250 ms for the apps now (`rereadingWait`); a wheel
      that opens still waits 30 ms.
    - MEDIUM-2: the same for a wheel that opens is a known limit (decision 63): ⌘M on the window in use, then a quick ⌘Tab
      while its app is late, goes one window too far.
    - MEDIUM-3: the rule without a test has one (`anAnswerToAnOlderReadIsUsedButLeavesTheAppLate`).
    - MEDIUM-4 and LOW-9: a process that has asked for Screen Recording gets that first answer again until it ends (the
      review read this in SkyLight), and the call may last as long as macOS's dialog is open. So the click starts a second
      Roundel that only asks (`--ask-for-screen-recording`) and ends. The running one sees the grant at its next ⌘Tab, also
      after "Later".
    - After "Quit & Reopen" both launchd (KeepAlive) and macOS start Roundel, and two would open two wheels on each ⌘Tab.
      Only the one its LaunchAgent started stays (its `XPC_SERVICE_NAME` is the label; macOS's own start has
      `application.com…`, checked with a test app). Any other one ends at once.
    - LOW, accepted: with an app already in front and no element found for its window on the other desktop, the switch does
      nothing; holding Space for half a second after it chose a window may open Spotlight (older; S9's live list).
    - ⏳ His OK: `Tests/WindowRulesTests.swift` has passed 400 lines too; a split is its own step.
68. (2026-12-12 ~18:40, Akara: "sometimes it have oictures or not when open wheel fast") A wheel that opens right after a
    switch to another desktop has all its windows, and each its picture.
    - The cause, measured on 37 switches: macOS slides from one desktop to the other from about 0.13 to 0.4 s after the
      switch. All that time the window server has the windows of both desktops on screen, while each app still tells AX of
      the old desktop's only. "On screen, and AX does not list it" meant an overlay, so the coming desktop's windows fell
      off the list, and Roundel threw their pictures away. The next wheel then started with icons.
    - A window on screen that is not on the desktop in use is on another desktop now (`merge`'s `isOnTheDesktopInUse`).
      The desktop in use is `SLSCopyManagedDisplaySpaces`'s "Current Space", which stays the old one until the slide ends.
      The window lookup's own "current desktops" option counts both during a slide, so it cannot tell them apart.
    - A slide may end while the apps answer, so a desktop counts as in use only when it was before and after that.
    - Checked with a tool that switches desktops as Roundel does and reads the list for 0.8 s each time: 56 of 165 lists
      lacked windows before, 0 of 128 after. The two new lookups take 0.1 and 0.03 ms; a list takes as long as before.
    - A picture is let go when ScreenCaptureKit's list of open windows lacks its window (← when the wheel's list did).
    - Roundel takes the first pictures as it starts, so the first wheel after a login or an install has those of the
      windows open by then. A window opened later gets its picture a moment after that wheel opens.
69. (2026-12-12 ~18:43, Akara: "also can you make wheel bigger but not like the 3A bigger wheel with bigger pictures
    little less than 3") The wheel is 620 pt wide (← 500; look 3 was 660), the ring from 126 to 300 pt. It is look 4 of
    `config/roundel/prototype/slice-pictures.html`. The pictures are fitted into 128 × 80 pt with up to 8 slices and into
    94 × 58 pt with 9 to 12 (← 98 × 62 and 74 × 46), the centre's into 156 × 98 pt (← 124 × 78). Icons and texts grew too.
    - The sizes are the largest at which the chosen picture, its icon and its number touch no neighbour and not the
      centre, for every number of windows. The picture stays inside the ring's edge too; the number does not for the last
      of 5 to 8 windows (decision 71). On the smaller wheel the centre cut the number of the third of six windows by 4 pt.
      Tests hold the picture against all three, the number against the centre, and the sizes themselves.
    - The wheel is drawn faster than before, although it is bigger. The first frame with 6 windows takes 5.4 ms (← 10), with
      12 windows 6.4 ms (← 13), on a busy Mac. Blurring a shadow for every icon at every opening took all that time (the
      review of decision 66 found it); one shadow is blurred once now. On a Retina screen the pixels differ by 10 of 255 at
      most at a resting icon and by 16 at the chosen one; on a 1x screen by up to 40, on white. By eye they look the same.
    - The centre keeps S6's card on purpose, not the mockup's: round corners of 8 pt, .95 opaque, the app's icon in its
      corner.
70. (2026-12-12 ~19:15, the review of decisions 66 and 67: a separate Opus review, "merge-ready": 1 MEDIUM, 7 LOW)
    - MEDIUM-1, the icon's shadow, is in decision 69.
    - LOW-1, 2: a still that comes back after Screen Recording was taken away is not kept, and a test holds that a wheel
      never takes a window twice after its stills came back.
    - LOW-7: `test.sh` checks that the LaunchAgent's label in `install.sh` is the bundle id; a Roundel started under any
      other name ends at once (decision 67).
    - LOW-5: a still that never comes back leaves its wheel without the `preview: N stills` line, and that is the sign.
    - LOW-4, accepted: after M, an app that answers later than 250 ms still loses its slice until the list is read again,
      and one app that hangs holds the wheel's keys for 250 ms at each action key.
71. (2026-12-12 ~20:30, the review of decisions 68 to 70: a separate Opus review, "merge-ready": 1 MEDIUM, 5 LOW)
    - MEDIUM-1: 8 mistakes the review made on purpose in the new rules passed every test. 13 were tried again on copies
      after this round, and each fails a test. "On the desktop in use before and after, unknown counts as yes" was a
      closure in the catalog, where no test reaches; it is `WindowRules.isOnTheDesktopInUse` in Core now.
    - LOW-1: an answer of the two desktop lookups that cannot be read (macOS gives it in another shape one day) counts as
      unknown. It counted as "on no desktop", so every window on another desktop would have left the wheel.
    - LOW-2: decision 69 said the number never passes the ring's edge. It does by 1 to 3 pt, for the last of 5 to 8
      windows. He approved that look at 19:39, so it stays, and the texts are right now.
    - LOW-3, 4, 5: the README says only that the pictures stay in memory and never reach the disk; two numbers from the
      smaller wheel are gone; decision 68 names the windows the first wheel has pictures of.
    - Accepted: a list read just as a slide ends may show an app's overlay as a slice, for that one wheel.
    - Still UNCONFIRMED, in the S10 list: full-screen windows and Split View, and what macOS shows at login now that
      Roundel takes stills as it starts.
72. (2026-12-12 ~20:25, found when the gate waited at a password window behind his lock screen, as at 04:17) Every signed
    build asks for his login password until he clicks "Always Allow" in that window once. He answered 54 of them on
    2026-12-12 by 22:55, each with "Allow", which holds for one signature. The builds of 03:50 and 04:04 asked too;
    decisions 36 and 37 took them for builds without a window, as he answered after 33 and 3 seconds. macOS's log tells
    the two buttons apart: `process == "securityd" AND category == "kcacl"` says "user approved 'allow'" or "user approved
    'always allow'". UNCONFIRMED until he clicks it once: that "Always Allow" ends the windows on this Mac. The README
    names the button. A session signs only while his screen is open; behind a locked one it runs the gate as decision 37
    has it.

## Slices (one PR each, in order; briefs in `.claude/plans/roundel/`)
- S1 core-wheel: slice geometry + paging + the test harness — gate `bash config/roundel/test.sh`
- [x] S2 core-switcher: the ⌥/Tab state machine + recent order + list rules — same gate
  (2026-12-12: built on `feat/roundel-s2-core-switcher`; gate exit 0 twice, 86 tests in 14 suites; decisions 21–25.
  Review round: M1 the refresh follows the chosen window, M2 the mouse test sharpened; 90 tests; re-check round (Opus): the pick lands on the first window left after it, an app's first window
  keeps the pick, 5 more pinned tests; 96 tests. ⏳ his OK: split Tests/SwitcherStateTests.swift (477 lines, past ~400) into
  ListRefreshTests.swift as its own step)
- S3 trigger: Roundel.app skeleton, signing, permissions, hotkey + tap, log only — gate + build + live key check
  (2026-12-12: built, live gate open; the live-check commit ticks this line. On `feat/roundel-s3-trigger`, gate exit
  0 twice: 106 tests in 16 suites + 11 bundle checks. Roundel.app was built but never started (starting it shows the
  permission dialog); its designated requirement is `identifier "com.mac-dotfiles.roundel" and certificate leaf =
  H"a9b0de50…"`, the D17 leaf. Decisions 27–31.) The live gate, each line with its log lines:
  - ⌥Tab reaches Roundel: the log shows open / tab / digit / esc / commit for real presses.
  - One physical Tab while open = one `tab` log line (⌥⇧Tab steps once, and so does ⌥Tab).
  - From closed, hold ⌥ and press Tab twice as fast as possible: the wheel opens and steps once more, with no
    `hotkey: dropped`.
  - ⌘Tab still opens AltTab.
  - ⌥1…9 while open do not leak to the front app.
  - `ps -o %cpu=` shows 0.0 after 60 s idle.
  - Behaviour with secure keyboard entry on (a password field) is written down.
  - The times on every `hotkey: dropped` line settle decision 28's table.
- S4 switch: window list (both desktops), focus tracking, real switching, no wheel yet — gate + live switch check
  (2026-12-12: built, live gate open; the live-check commit ticks this line. On `feat/roundel-s4-switch`, first the S3
  re-check fixes F1–F3, then the slice. Gate, run twice: 125 tests in 20 suites pass; 9 of the 11 bundle checks pass,
  and the two that need the signing identity were not run for real (decision 36: a keychain dialog; ad-hoc instead,
  exit 1 from exactly those two). They passed on this branch at 03:50 and 04:04, and build.sh and test.sh are
  unchanged here. ⏳ His step: one `bash config/roundel/test.sh` at the Mac. Roundel.app was built ad-hoc and never
  started. Decisions 32–36. Review round, the same day: H1 (ghost windows), M1 (the gate lines below), L1–L5;
  decisions 22, 33 and 34 amended, 38 new; the away-mode gate (decision 37), twice: 129 tests in 21 suites and 9 of
  the 11 bundle checks pass, only the two identity checks fail.) The live gate, each line with its log lines:
  - With Chrome windows on both desktops, `list:` holds exactly as many Google Chrome ids as Chrome's Window menu
    lists (no ghost: decision 33).
  - Two quick ⌥Tabs between Chrome's second window and another app alternate exactly those two ids (`focus` lines).
  - A window on Desktop 2 gets the focus and macOS moves to Desktop 2 (its entry says `on another desktop`).
  - On Desktop 2, after ⌥Tab to A (behind B), A is in front, not only key.
  - A minimized window comes back (its entry says `minimized`; no `focus: AX unminimize failed` line), and so does
    one minimized on Desktop 2 when it is picked from Desktop 1.
  - ⌘H Chrome with a window on each desktop: `list:` holds exactly as many Chrome ids as Chrome's Window menu, each
    marked `app hidden`, and no ghost (no 1350 × 258 overlay); log `SLSWindowIsOrderedIn` for one hidden window (it
    decides D33's known limit).
  - A Ghostty or Finder window with 3 tabs is one entry.
  - A full-screen window is listed and switchable.
  - Telegram closed to the menu bar is not in `list:` (if it is: apply the ordered-in check also to AX windows that
    are neither minimized nor of a hidden app).
  - A floating window (Stickies, Float on Top) does not show (if it does: take AX's entry only when the server's
    layer for that id is 0).
  - The `list:` time with his usual apps open: never `OVER the 100 ms budget`, or decision 32's fallback.
  - From closed, hold ⌥ and press Tab twice as fast as possible: the wheel opens and steps once more, no
    `hotkey: dropped` (now with the real list).
  - A quick ⌥Tab, then typing at once: the letters land in the window switched to (decision 32).
  - `ps -o %cpu=` shows 0.0 after 60 s idle.
  - The focus calls work: no `private call … not found` and no `the private SkyLight calls did not work` line; if one
    shows, the fallback is in use, and it is written here (decision 34).
- S5 wheel: the A2 ring, mouse, click, 1–9, pages — gate + live look check against the prototype
  (2026-12-12: merged as PR #6, SQUASHED into main 790da7b so the review renders never entered main's history;
  the renders are on branch `prototype/roundel-wheel` (fad1bf8). Live look check open.
  Built; native render saved. The live-check commit ticks this line. On
  `feat/roundel-s5-wheel`, first the S4 re-check fixes (LOW-1 test, LOW-2 and LOW-3 wording, MEDIUM-1 marks), then the
  slice. The away-mode gate (decision 37), twice: 145 tests in 25 suites pass. 9 of the 11 bundle checks pass; only the
  two identity checks fail. Roundel.app was built ad-hoc and never started. Decisions 39–40. Review round, the same
  day (a separate Opus review): MEDIUM-1 the one-slice page, MEDIUM-2 the renders out of the repo, privacy in the
  sample titles, LOW-1 the show time logged, LOW-2 test.sh typechecks the renderer; decision 41, decisions 39 and 40
  amended; the away-mode gate, twice: 147 tests in 25 suites pass, the renderer typechecks, 9 of the 11 bundle checks
  pass, and only the two identity checks fail. The renders live on the branch `prototype/roundel-wheel`, which the
  coordinator makes after the merge (16b): `native-wheel-s5.png` (his 12 sample windows, the second chosen),
  `prototype-a2-s5.png` (the prototype in headless Chrome, the same state) and `native-wheel-s5-page2.png` (13
  windows, page 2). Draw again with `bash config/roundel/tools/render-wheel.sh <out.png> [chosen index] [window count]`
  into a folder outside the repo.) The live gate:
  - Side by side with `prototype-a2-s5.png`: colours, radii, the wedge and its glowing rim, icon sizes, numbers,
    badges, the centre's name and title, the page dots.
  - The dim: light as built, or none as in the prototype's A2 (decision 40).
  - The slice count follows the window count. With 13 or more windows, Tab past 12 shows page 2 and the dots follow.
  - Mouse: moving picks by direction from the centre, and within 46 pt of the centre the pick stays. A mouse that has
    not moved since ⌥Tab picks nothing (D9). A click switches.
  - No flicker: hold ⌥ and Tab fast round all the slices. On open, no old wheel shows for a frame.
  - It never takes the focus: while it is open the front window stays key, and after Esc typing lands there.
  - It opens on the screen that holds the mouse, centred, and over a full-screen app too.
  - The first ⌥Tab after login opens without a visible delay (icon cost, decision 40); `show: drawn in X ms` says how
    long the keyboard waited.
  - ⌘Tab still opens AltTab. `ps -o %cpu=` shows 0.0 after 60 s idle.
  - (S5 review, 2026-12-12) Mouse moves reach the never-key panel (the pick follows the pointer). If not: while the
    wheel is open, add `.mouseMoved` and `.leftMouseDragged` to the KeyTap's mask and report `NSEvent.mouseLocation`
    from there.
  - (S5 review) No old wheel shows for a frame on open. If one does: order the panel in at `alphaValue` 0 and set it
    to 1 after the first display.
  - (S5 review) D9: with the pointer resting far from the wheel, a 1 px nudge picks the slice it points at. If that
    surprises him, a minimum travel, or picking only inside the ring, is a one-line Core change.
  - (S5 review) Roundel's memory after the first wheel (the screen-sized dim drawn in `draw(_:)`): if it is tens of
    MB, give the overlay a layer background colour instead.
  - (S5 review) Two screens: the pointer on the other screen picks nothing, and its clicks reach the apps there.
- S6 preview: the centre's window picture — gate + live check with and without Screen Recording
  (2026-12-12: built, live gate open; the live-check commit ticks this line. Built on `feat/roundel-s6-preview` with
  decisions 42–44. The away-mode gate (decision 37) ran twice:
  - 175 tests in 33 suites pass, and the renderer typechecks;
  - 9 of the 11 bundle checks pass, and only the two identity checks fail.
  Roundel.app was built ad-hoc and never started; nothing ran ScreenCaptureKit. The render `native-wheel-s6.png` (his
  12 sample windows, the second chosen, a made-up still in the centre) stays outside the repo.
  Review round, the same day (a separate Opus review: merge-ready, 0 HIGH), in decision 45:
  - MEDIUM-1: the still deadline;
  - LOW-1: the wheel's check reaches the menu-bar item;
  - StillCheck compares colour without alpha;
  - the pane's macOS 15 name;
  - the nit left as it was;
  - S7's brief line.
  The away-mode gate ran twice again: 178 tests in 33 suites pass, the renderer typechecks, and 9 of the 11 bundle
  checks pass, with only the two identity checks failing. ⏳ His OK: LOW-2, moving `WheelOverlay` into its own file
  (a file split, decision 45).) The live gate:
  - With Screen Recording: the chosen window's real picture shows in the centre, with
    `preview: window <id>, a still in X ms` lines.
  - Without it: the app's icon, and the menu-bar item naming Screen Recording. Its click opens the Screen Recording
    pane, with Roundel in the list (decision 65).
  - Cycling fast twice keeps the old picture between the answers, and the last one wins, with no flicker. The name
    and title change first (decision 44).
  - (coordinator) macOS's screen-recording indicator, or a periodic "continue to allow" prompt, is written down.
    macOS 15 and later show one for screen capture apps; UNCONFIRMED on 27.
  - (coordinator) A window on Desktop 2, a minimized one and a hidden app's window each show a picture or the icon,
    written down. The `no picture (…)` lines say why: `blank`, `not in ScreenCaptureKit's list` or
    `ScreenCaptureKit: <domain> <code>`.
  - (coordinator) The log has the time per still and the window list's time (`preview: … in X ms`).
    `show: drawn in X ms`, which now includes the permission check, stays as before.
  - After granting Screen Recording: the picture shows at once, or only after Roundel restarts (decision 43).
  - `ps -o %cpu=` shows 0.0 after 60 s idle, after closing the wheel.
  - (S6 review) Every ⌥Tab opens on the 64 pt icon, then the card replaces it. Does that pop read as flicker?
  - (S6 review) While a still is out, the kept card shows window A's picture with the NEW app's corner icon: his look
    check. If that is wrong: the icon of the window the picture belongs to, or decision 44's dim.
  - (S6 review) The first still of each wheel waits for the whole ScreenCaptureKit list. Its time comes from
    `listed N windows in X ms`, then the still's own line.
  - (S6 review) Granting with "Later": the item goes at the next ⌥Tab (decision 45).
  - (S6 review) The item's tooltip names "Screen & System Audio Recording". Check it is the pane's name on 27
    (UNCONFIRMED).
  - (S6 review) If he declines Screen Recording, the triangle stays for good (decision 43). Ask him whether to hide
    it then.
  - (S6 review) A Ghostty window, with its see-through background, shows its picture and not the icon (decision 45).
  - (S6 review) Any `no answer within 1.0 seconds` line: note which window it was, and whether its still came later
    (`, too late`).
- S7 actions: W M Q H F + apps without windows — gate + live check on throwaway windows
  (2026-12-12: built, live gate open; the live-check commit ticks this line. Built on `feat/roundel-s7-actions` with
  decisions 46–49. The away-mode gate (decision 37) ran twice:
  - 189 tests in 36 suites pass, and the renderer typechecks;
  - 9 of the 11 bundle checks pass, and only the two identity checks fail.
  Roundel.app was built ad-hoc and never started. No action ran on any window or app; only the compiler saw the App
  code. ⏳ His OK, as on the S2 line: splitting `SwitcherStateTests.swift` (decision 49).
  Review round, the same day (a separate Opus review: merge-ready, 0 HIGH), in decisions 50–51:
  - MEDIUM-1: Finder with no open window does not show (his AltTab's default blacklist);
  - LOW-1: the open of an app without windows adds no Recent Items entry, and opens only an `.app` bundle;
  - LOW-2: the rule for an app that has quit moved into Core;
  - LOW-3: decision 46's line;
  - LOW-5: the log marks a hidden app without windows;
  - LOW-S1: wording;
  - LOW-4: left as built, with the simpler alternative written down.
  The away-mode gate ran twice again: 192 tests in 36 suites pass, the renderer typechecks, and 9 of the 11 bundle
  checks pass, with only the two identity checks failing.) The live gate uses throwaway windows only: new TextEdit
  documents and Finder windows opened for it, and Q only on a TextEdit that holds nothing else. Each key is checked
  next to AltTab's same key:
  - W closes the chosen window. Its slice goes and the next window slides under the pick (`action: macOS says
    AXUIElementDestroyed`, then a `list:` line).
  - W on TextEdit's last window: TextEdit stays, last, as an app without windows.
  - W on an edited, never-saved document: the "Save changes?" sheet shows, and the slice stays.
  - M minimizes the chosen window, and M again brings it back; its slice stays (`AXWindowMiniaturized`,
    `AXWindowDeminiaturized`).
  - M on a full-screen window: out of full screen, then minimized about a second later (decision 46).
  - F puts the chosen window in full screen, and F again takes it out. Write down where the wheel is meanwhile (D24:
    it stays open, UNCONFIRMED).
  - Q quits TextEdit, and every TextEdit slice goes. With an unsaved document TextEdit asks to save, and the slices
    stay. A second Q does not force-quit.
  - Q on Finder does nothing, and the log says why.
  - H hides the chosen window's app: its slices stay, and the log shows `app hidden`. H again shows it, without
    activating it.
  - An app without windows shows last. W, M and F on it do nothing and make no sound (AltTab beeps: his call).
    Choosing it opens the app as a Dock click does.
  - After each action, the centre shows the chosen window's picture, with no `not in ScreenCaptureKit's list` line
    for a window the refresh brought.
  - Write down any `action:` line that says a step failed (`AX … failed`, `did not take the quit request`,
    `no … for …`), and any dialog the first Q brings (Automation).
  - `ps -o %cpu=` shows 0.0 after 60 s idle, after closing the wheel.
  - (S7 review) Finder with no window open does not show, and a quick ⌥Tab with one window open does not open a
    Finder window (decision 50).
  - (S7 review) After picking an app without windows, the Apple menu's Recent Items has no new entry for it
    (decision 51).
  - (S7 review) M on a full-screen window, then ⌥ released at once: the window still leaves full screen and is
    minimized about a second later. The same with W (decision 46).
- S8 packaging: install.sh, restore.sh, README, LaunchAgent — gate + install twice + idle CPU
  (2026-12-12: built, live gate open; the live-check commit ticks this line. Built on `feat/roundel-s8-packaging`,
  which is `feat/clip-bridge` (PR #1) with main merged in (decision 14); both were merged on 2026-12-12. Decisions
  52–56. The away-mode gate (decision 37) ran twice:
  - 192 tests in 36 suites pass, and the renderer typechecks;
  - 16 of the 18 bundle checks pass (7 new: install.sh's steps), and only the two identity checks fail.
  Also: `bash -n install.sh restore.sh` passes; the plist, rendered from install.sh with sample values, passes
  `plutil -lint`; clip-bridge's own test.sh passes all 40 cases, twice (a private pasteboard and temp folders, no
  agent); the sandbox run of install.sh's own lines passes (decision 52). install.sh and restore.sh were never run, and
  nothing was installed, started, booted out, reset or signed with the identity.)
  (S8 review round, 2026-12-12, decision 57) The same away-mode gate ran twice. 192 tests in 36 suites pass, and the
  renderer typechecks. 23 of the 25 bundle checks pass (14 are install-app.sh's, decision 52), and only the two
  identity checks fail. `bash -n` passes on install.sh, restore.sh, install-app.sh, build.sh and test.sh, under bash
  5.3 and 3.2. Again nothing was run, installed or signed with the identity. The live gate, at the Mac:
  - First the full gate once: `bash config/roundel/test.sh` with no `ROUNDEL_SIGNING_IDENTITY`, and "Always Allow" if
    the keychain dialog shows (decision 37). It exits 0.
  - `bash install.sh` (a first install: no `~/Applications/Roundel.app` yet): "needs a build", built into
    `Roundel.app.new` and moved into place, signed by "Roundel Local Signing"; the agent starts (a `start: Roundel,
    build <hash>` line in `~/Library/Logs/roundel.log`). macOS asks for Device Control and Data Access once; Screen &
    System Audio Recording is added with + (the menu-bar triangle's click opens its list). OmniWM is not started
    (decision 54).
  - The scratchpad block prints launchctl's bootstrap error, on every `bash install.sh`. That agent is disabled since
    OmniWM went off (decision 54); the error is not Roundel's. (2026-12-12, S8 review LOW-1.)
  - `bash install.sh` again: "unchanged: …", the agent restarts (a second `start:` line, the same build hash), and both
    permissions survive: ⌥Tab opens the wheel, the centre shows a picture, and no triangle shows.
  - The replace path and decision 17's open point (that TCC keeps a not-trusted leaf's grants): change one comment in
    a file under `config/roundel/Sources` (not committed), then `bash install.sh`: "needs a build", the old bundle
    moves to the printed `roundel-replaced` temp folder, a new `start:` line with a new build hash, and both
    permissions still hold. Undo the comment and install again (one more rebuild).
  - `ps -o %cpu= -p $(pgrep -x Roundel)` shows 0.0 after 60 s idle.
  - clip-bridge still pastes a copied picture's path into Ghostty. (← "⌘Tab still opens AltTab": ⌘Tab is Roundel's since
    decision 58.)
  - The `list:`, `show:` and `focus:` times under launchd stay within decision 32's 100 ms budget (decision 53).
  - The README's key table matches what the wheel does.
  - Only if he wants: removing Roundel alone means the three lines of restore.sh's Roundel block by hand.
    `bash restore.sh` itself also uninstalls OmniWM, AltTab and Stats with their data (brew --zap), so it is no
    test run for Roundel. After it: no agent, Roundel in neither list, and the app, the log and the certificate still
    there; `bash install.sh` brings it back.
- S9 cmd-tab: the wheel on ⌘Tab, macOS's own switcher hidden (decisions 58, 59) — gate + build + live key check.
  Merged as PR #11, with S10 (2026-12-12). The live gate, each line with its log lines:
  - The start lines: `hotkey ⌘Tab: registered`, `macOS's own ⌘Tab switcher: turned off`, and `key tap: made` (macOS
    lets Roundel have a tap at the HID point). ✅ 2026-12-12 at each start, the last one at 19:19.
  - ⌘Tab opens the wheel, and macOS's own switcher never shows.
  - On the open wheel: Esc closes it and no Game Overlay shows; Space switches and no Spotlight shows; M minimizes the
    chosen window.
  - In a password field: each ⌘Tab gives a `hotkey: on an open wheel, so it is a Tab` line and steps once, and letting
    go of ⌘ switches. Q and W go to the app in front (a throwaway window only).
  - After `launchctl bootout` macOS's own switcher answers ⌘Tab again; after `bash install.sh` the wheel does.
  - Twenty quick ⌘Tabs: each switches, and no wheel stays open (decision 61, MEDIUM-1).
  - AltTab opened beside Roundel and quit again: the log says `macOS's own ⌘Tab switcher: turned off`, and ⌘Tab opens
    the wheel (decision 61, HIGH-2).
  - Accessibility off and on in System Settings: macOS's own switcher answers, then the wheel again.
  - After the next login, with AltTab's Start at login off: the start lines again, and ⌘Tab opens the wheel. (It is
    UNCONFIRMED whether the Dock turns its own ⌘Tab on again as it starts. This can be checked after the merge.)
  - Both permissions hold after this rebuild (decision 17's open point).
    ✅ Both held over the rebuild of 2026-12-12, 19:19, and over the one of 22:55.
  - A window on the other desktop: its desktop comes on screen (decision 62). ✅ 2026-12-12, 17:17 to 19:39: all 52 of his
    switches, each one confirmed in macOS's own log, 376 to 480 ms after the release. The check: `log show --info
    --predicate 'process == "WindowServer" AND category == "packages"'` has "perform space switch for window <its id in
    hex>" and "current space changed <old> -> <new>". Two windows of one app, one on each desktop: each can be chosen.
  - `hotkey: answered N ms after the press` stays under about 100 ms, also while the Mac builds something (decision 63).
    Eight presses on 2026-12-12, 17:17 to 17:19: 30 to 75 ms. With pictures and the bigger wheel, nine at 19:39: 31 to
    67 ms, and 123 ms for the first one after Roundel started.
  - ⌘Tab again right after a switch: the first press opens the wheel (decision 64).
    15 presses on 2026-12-12, 17:47 to 17:53, several within a second of a switch: each opened the wheel, in 21 to 61 ms.
  - A click on the menu-bar triangle puts Roundel in the Screen & System Audio Recording list (decision 65). ⌘Tab works
    while macOS's dialog is open. Turned on there, with "Later" or with "Quit & Reopen": the triangle goes at the next
    ⌘Tab, and `pgrep -lf Roundel.app/Contents/MacOS` prints one line (decision 67).
  - M on a Terminal window while Terminal builds something: its slice stays, and M again brings the window back
    (decision 67).
  - Space held for a second after it chose a window: whether Spotlight opens (decision 67).
- S10 pictures: a still of its window in every slice (decision 66) — gate + build + live check with Screen Recording.
  Merged as PR #11 (2026-12-12). S6's live gate is in it: the centre shows the same stills. The live gate:
  - Each slice shows its window's picture. The next wheel has them all at once, and the new ones come in with no flicker.
    ✅ 2026-12-12 19:39, nine wheels of six windows. His words: "yes seems now all good", to "Is the size right?" and
    "Does every slice have its picture?" (decisions 68 and 69). The log agrees for the eight after the first: each had a
    still of every window from the wheel before. The first one's came from Roundel's start, whose `preview:` line names
    no windows, so there only his eyes saw them.
  - `preview: N stills in X ms` on every wheel, and a `no picture (…)` line for each window without one. Written down: a
    window on Desktop 2, a minimized one, a hidden app's, Ghostty's see-through one.
  - `hotkey: answered N ms` and `focus: done in X ms` stay as they were before the pictures, also on quick ⌘Tabs.
    ✅ 2026-12-12 19:39, nine wheels: answered in 31 to 67 ms (17:17 to 17:19, before the pictures: 30 to 75), focus done
    in 13 to 62 ms (17:47 to 17:53: 10 to 82). The first press after Roundel started took 123 ms and its focus 182 ms.
  - macOS's screen-recording indicator, or a periodic "continue to allow" prompt, is written down; at login too, where
    Roundel takes its first stills (decision 68).
  - ⌘Tab over a full-screen window and in Split View: each window has one slice, and nothing else has one (decision 71).
  - `ps -o %cpu=` shows 0.0 after 60 s idle. ✅ 2026-12-12: 0.0, no CPU time at all in 20 s, 10 MB of memory.
  - Without the permission: the icons, and the triangle in the menu bar.
  - ⌘Tab again within half a second of a switch to the other desktop: the wheel has every window, with its picture
    (decision 68). The first wheel after Roundel starts has the pictures too.
    ✅ 2026-12-12 19:39: the first one, and the eight after it, each opened 0.50 to 0.81 s after a switch, had all six
    windows and all six pictures. None of them fell into the slide itself (0.13 to 0.4 s after a switch); there only the
    test tool has read lists (0 of 128 incomplete).
    At the start of 2026-12-12 22:55 two Chrome windows on the other desktop had no picture (-3811), 24 s after the last
    desktop switch, so not in a slide. The first wheel, a minute later, showed their icons for 0.17 s, then their
    pictures. UNCONFIRMED why the start's stills failed.

## Risks
- Focusing a window on the other desktop needs private SkyLight calls; S4 proves it live (fallback: activate the app and
  let macOS switch desktops, then AX raise).
- An ad-hoc build loses both permissions on every code change; the local certificate (question 2) avoids that.
- Secure keyboard entry (password fields) hides key events from the tap: the wheel could miss the ⌥ release; a click or
  Esc still closes it. S3 measures this.
- macOS 27 may ask again for Screen Recording; the preview then falls back to the icon.

## His answers (2026-12-12, before S1)
- D16 Go and who merges → marathon: the session merges each slice's PR after its gate + a separate review (his pick;
  ← 2026-12-12: said "Fable review"; Opus reviewers since D26).
- D17 Local signing certificate → yes (his pick); creating it in Keychain Access is his 1-minute step — until it exists
  `build.sh` signs ad-hoc and the two permissions need re-clicks after a rebuild.
- D17 done (2026-12-12 ~02:0x): "Roundel Local Signing" exists in his login keychain, self-signed and NOT trusted
  (`security find-identity -p codesigning` → CSSMERR_TP_NOT_TRUSTED; hidden by `-v`). `codesign -s "Roundel Local Signing"`
  works (exit 0); the designated requirement is `identifier … and certificate leaf = H"a9b0de50…"`, so it stays the same
  across rebuilds. UNCONFIRMED until S3: that TCC keeps the grants for a not-trusted leaf.
  (2026-12-12, S8 review LOW-2) It is valid 2026-12-11 → 2027-12-11, 365 days. After that date, delete it and make a
  new one as README > Roundel says; the first build signed with the new one needs both permissions once more
  (decision 57).
- D18 Centre preview → a still picture per chosen window (his pick), as decision 10.

- D26 Models (2026-12-12 ~02:0x, Akara: "in this app use fully opus" · "opus only for this session wheel app because its not too hard") → every builder AND reviewer of this app is an Opus
  agent from S2's re-check on; the reviewer stays a separate agent from the builder (author ≠ reviewer). S1 and S2's first
  rounds ran on Fable before this; S2's review fixes, already running on Fable, finish as they are.

## Open questions for Akara (answered above)
1. Go, and marathon for this run (I merge each slice's PR after its tests + Fable review) or you merge each PR?
2. Create a local signing certificate once in Keychain Access (about a minute), so rebuilds keep the permissions?
   (Recommended: yes. Otherwise two clicks after every code change.)
3. Is a fresh still picture per chosen window enough for the centre preview, or must it move like a video?
   (Recommended: the still.)
