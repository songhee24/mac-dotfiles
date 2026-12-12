# Roundel for Mac: evening handover (2026-12-12 20:42, updated 22:58, mac-work)

> Session `mac-app-switcher-setup`. Plan: `.claude/plans/roundel-mac-2026-12-12.md` (decision log D1–D72). The morning's
> handover, `2026-12-12-roundel-marathon-handover.md`, has the S1–S8 story. Builders and reviewers: Opus only (his
> words, D26); every change had a separate reviewer.

## State
- Roundel runs on ⌘Tab and macOS's own switcher is off while it runs. It shows a picture of every window in its slice,
  and the wheel is 620 pt wide. Akara tried it at 19:39: "yes seems now all good".
- Branch `feat/roundel-cmd-tab` (D58–D72) is PR #11 and was merged into main as 0cbeded (20:41). Its reviewer, a separate
  Opus agent, approved the last commit with code in it (f728693) and found four wrong sentences, corrected in fe9a6be.
- Installed: the merged code (`start: Roundel, build c34200c99e06`, 22:55), both permissions granted, one copy running.
  His first wheels on it answered in 72 and 48 ms. (← 20:42: 420e1f2 was installed, the build he tried at 19:39.)
- The full gate on the merged code: exit 0, 220 tests in 40 suites, 27 checks (22:54). (← 20:42: 25 checks; the
  certificate's 2 waited for his password.)
- Live, from the log and macOS's own log: all 52 of his switches to the other desktop (17:17 to 19:39) changed the
  desktop, 376 to 480 ms after the release; nine wheels at 19:39: the first answered in 123 ms, the others in 31 to 67;
  Roundel at rest: 0 % CPU and 10 MB.

## Blocked on me (Akara)
1. **Optional: "Always Allow".** Every signed build (the full gate, an install) asks for your login password. You
   answered all 54 windows of 2026-12-12 with **Allow**, which holds for one signature. **Always Allow**, clicked once,
   should end them (UNCONFIRMED until clicked); it lets any program on this Mac that runs `codesign` use this one key.
   Your choice: nothing waits for it.
2. **Live checks that need your hands** (each is a line in the plan's S9 and S10 lists; read the log after it):
   - With ⌘ held on the open wheel: Esc closes it, Space switches (no Spotlight, also when held a second), M minimizes.
   - ⌘Tab inside a password field; twenty quick ⌘Tabs in a row.
   - Accessibility off and on in System Settings: macOS's own ⌘Tab answers, then the wheel again.
   - After your next login: the wheel still owns ⌘Tab (the Dock might turn macOS's own back on as it starts:
     UNCONFIRMED).
   - Whether macOS shows a screen-recording indicator or asks again later ("continue to allow"), also at login.
   - ⌘Tab over a full-screen window and in Split View: one slice for each window, nothing else.
3. **Look, optional.** The light dim behind the wheel (D40) and the centre card (D44) stay as they are unless you want a
   change.
4. **Splits, each its own step, only with your OK:** `Tests/SwitcherStateTests.swift` (477 lines),
   `Tests/WindowRulesTests.swift` (429), `WheelOverlay` out of `WheelPanel.swift`, the `Switcher` class (~150 lines),
   `KeyTap` (a bit over 150).
5. **Deletes, optional and yours:** the merged remote branches `feat/roundel-s1…s8`, `feat/roundel-cmd-tab` and
   `feat/clip-bridge`. Old app bundles in `/var/folders/…/T/roundel-replaced.*` and `roundel-interrupted.*` (macOS
   clears them in time).
6. **Calendar:** the certificate "Roundel Local Signing" expires on **2027-12-11**. A new one means granting
   Accessibility and Screen Recording once more.
7. **Undo, if ever needed:** AltTab's start at login is off (`launchctl enable gui/$(id -u)/com.lwouis.alt-tab-macos`
   turns it on again). If ⌘Tab ever does nothing at all: `launchctl kickstart -k gui/$(id -u)/com.mac-dotfiles.roundel`.

## Next
After the live checks: tick each line in the plan, flip its status to
✅, and move the prototypes off main (plan 16b).

## Changed
One ⌘Tab now, as merged:
```text
⌘Tab (a shared Carbon hotkey; macOS's own switcher off)
└─ Switcher.hotkeyPressed
   ├─ WindowCatalog.windows
   │  ├─ the window server's list                    # every desktop
   │  ├─ AXWindowReader: every app at once           # waits 30 ms at most; a late app by its last answer (AppAnswers)
   │  └─ WindowRules.merge
   │     └─ isOnTheDesktopInUse                      # during a desktop's 0.4 s slide both desktops are on screen
   ├─ WheelPanel.show                                # the last pictures at once, 620 pt wheel
   │  └─ WindowPreviews: one still of every window   # each replaces its old one in place
   └─ ⌘ released → WindowFocus
      ├─ SkyLight: front process + key window
      └─ AX raise                                    # brings the window's desktop on screen
```
- `HoldKey`, `HotkeyTrigger`, `KeyTap` (App): ⌘Tab, macOS's own switcher off and on, the tap at the HID point, and every
  key's release reaches macOS — so the first ⌘Tab after a switch opens the wheel.
- `AppAnswers`, `WindowPictures` (Core): what a late app last said; which stills to take and which picture shows.
- `SliceCard`, `Settings` (App, Core): the picture card in every slice; the bigger sizes, held by a test.
- `Permissions` (App): the menu-bar triangle asks macOS for Screen Recording through a second, short-lived Roundel.

## Found
- **A desktop slides for about 0.4 s.** Then the window server shows both desktops' windows, the apps tell
  Accessibility only of the old one's, and a still fails (-3811). Before D68, 56 of 165 lists in that time lacked windows;
  after it, 0 of 128.
- **macOS's own log is the witness for a desktop switch:** WindowServer's "perform space switch for window <id in hex>"
  and "current space changed A -> B". A window that the next wheel lists "on another desktop" was his own swipe back, not
  a failed switch (checked on all six such cases).
- **The icons' blurred shadow** cost more than the rest of the first frame; one shared pre-blurred image halved it
  (6 windows: 10 → 5.4 ms).
- **At the 22:55 start two Chrome windows on the other desktop had no picture** (-3811), 24 s after the last desktop
  switch, so not in a slide. His first wheel, a minute later, showed their icons for 0.17 s, then their pictures.
  UNCONFIRMED why the start's stills failed.
- **Wrong statements of this session, corrected:** "installed, no password asked" at 19:20 (the install and its gate
  asked him four times), "signing asks for no password" in the memory note, and "macOS asked 28 times today" at 20:28
  (it was 51). The first two were never checked; the third counted from 13:27 only.
- **Things this session changed on the Mac that it did not create:** his desktops were switched by test tools while he
  was idle (18:44 to 18:53); an invisible test panel came and went 19:07 to 19:17; the installed Roundel.app was
  replaced several times (old bundles in temp folders).

## His decisions in this run
- "can you change shorcut to command + tab and hide built in tab siwtcher ? as altTab app did ?" → D58.
- AltTab's start at login off: "ys".
- Pictures in every slice, look 1 → D66. "also can you make wheel bigger … little less than 3" → D69 (620 pt; look 3
  was 660).
- "yes seems now all good" (19:39).

## Where everything lives
| What | Where |
|---|---|
| Code | `config/roundel/` on main |
| Plan, decisions, live lists | `.claude/plans/roundel-mac-2026-12-12.md` |
| The three looks for the pictures | `config/roundel/prototype/slice-pictures.html` |
| The app | `~/Applications/Roundel.app`, LaunchAgent `com.mac-dotfiles.roundel` |
| Its log | `~/Library/Logs/roundel.log` (UTC) |
| Memory | `roundel-mac-project` |
| This session's tools | `~/claude-backup/history/2026-12-12-mac-work-roundel-handover/` |

## How to resume
1. Read this file and the plan's decision log from D58 on.
2. `git -C ~/Projects/personal/mac-dotfiles fetch`.
3. Install only Roundel: `bash config/roundel/install-app.sh "$HOME/Applications/Roundel.app"`, then
   `launchctl kickstart -k gui/$(id -u)/com.mac-dotfiles.roundel`. The gate: `bash config/roundel/test.sh`.
4. While his screen is locked (`ioreg -n Root -d1 | grep CGSSessionScreenIsLocked` says Yes): no install, no signed gate,
   no desktop switches, no ScreenCaptureKit call. The gate then is
   `ROUNDEL_SIGNING_IDENTITY="No such identity" bash config/roundel/test.sh` (exactly 2 certificate checks fail).
