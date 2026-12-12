# mac-dotfiles

Useful-first Mac setup (macOS 27, Apple Silicon) — the Mac counterpart of [dotfiles](https://github.com/songhee24/dotfiles) (Hyprland).
Terminal look (Ghostty + Starship) lives in [mac-terminal-glass](https://github.com/songhee24/mac-terminal-glass).

| App | What it does | Source |
|---|---|---|
| [OmniWM](https://omniwm.app) | Tiling: Niri-style scrolling or Hyprland-style dwindle, workspaces, Overview, Quake terminal | `brew install --cask omniwm` |
| [AltTab](https://alt-tab.app) | Window switcher; installed but not started, as Roundel has ⌘Tab since 2026-12-12 | `brew install --cask alt-tab` |
| [Stats](https://github.com/exelban/stats) | CPU / RAM / network in the menu bar | `brew install --cask stats` |
| ~~[Raycast](https://raycast.com)~~ | Off for now (2026-10-07). Launcher, clipboard history, snippets; free plan, Pro $8–10/mo | `brew install --cask raycast` |

Prices: OmniWM and Stats are fully free (open source). AltTab's core is free (switcher, previews, Shortcut 1 = ⌘Tab);
AltTab Pro (search, styles, auto-size, Shortcut 2+) is paid with a 14-day trial that simply ends — not needed here.

## Install · restore · save
```sh
bash install.sh   # first run saves a snapshot of the Mac, then installs + starts the apps (OmniWM and AltTab: installed only, see Roundel)
bash restore.sh   # back to exactly before: apps + their data + permissions removed, Dock/Spaces/shortcuts restored
bash save.sh      # copy your tuned OmniWM / AltTab / Stats settings into config/ (commit them)
```
The snapshot lives in `~/.mac-dotfiles-snapshot/` (taken once, never overwritten).
`install.sh` also adds a LaunchAgent (`com.mac-dotfiles.omniwm-scratchpads`, 2026-10-08): OmniWM forgets which windows
sit in its scratchpads when it quits, so after a login or an OmniWM restart the helper puts the cheat sheet (slot 3) and
Telegram (slot 1, if it has a window within a minute) back. It needs `ipcEnabled = true` in OmniWM's settings.
Log: `~/Library/Logs/omniwm-scratchpads.log`.

## clip-bridge — pictures paste with ⌘V everywhere (2026-11-28)
Ghostty's ⌘V pastes text only, so a copied picture or a screenshot pasted nothing into a terminal. `install.sh` builds
[`config/clip-bridge/clip-bridge.swift`](config/clip-bridge/clip-bridge.swift) into `~/.local/bin/clip-bridge` and
starts it as a LaunchAgent (`com.mac-dotfiles.clip-bridge`). It does two things:
- **A copied picture gets a file and a path.** A picture-only copy (Telegram, a browser's "Copy Image") is saved as a
  PNG in `~/Library/Caches/clip-bridge/` (`clip-01.png` … `clip-20.png`, overwritten in turn), and that path is added
  to the clipboard as text. Picture apps still paste the picture; a terminal pastes the path, which Claude Code turns
  into an image. In a plain text box ⌘V pastes the path.
- **A new screenshot goes on the clipboard** as a picture, and then gets its path the same way. The screenshot file
  stays in its folder. `install.sh` also turns the floating screenshot preview off, so the file is saved at once
  (dragging that preview moves the file out of the folder).

Left alone: text copies, file copies from Finder, password-manager copies, picture + plain text copies, copies from
another device (Universal Clipboard).
The screenshot folder is read when clip-bridge starts, and a screenshot is a file named `Screenshot….png`: after
moving the folder restart the agent (`bash install.sh`); localized or custom screenshot names are not matched.
`restore.sh` removes the agent and leaves `~/.local/bin/clip-bridge`, the cache ring and the log in place.
Log: `~/Library/Logs/clip-bridge.log`. Tests (they use a private pasteboard, never the real clipboard):
`bash config/clip-bridge/test.sh`. If macOS asks to let clip-bridge paste from other apps, allow it.

## Roundel — ⌘Tab shows every window as a wheel (2026-12-12)
Hold ⌘ and press Tab: every window is one slice of a wheel, the most recent first. Two Chrome windows are two slices;
windows on other desktops, minimized windows and those of hidden apps are there too, and apps with no open window
come last (Finder only when it has a window). Each slice shows a small picture of its window, taken as the wheel
opens, and the middle shows the chosen one larger. Let go of ⌘ to switch to it. A quick ⌘Tab (⌘ already up when the
wheel would show) switches to the previous window at once. macOS's own ⌘Tab switcher is off while Roundel runs, and
comes back when Roundel is stopped or has no Device Control permission.
`install.sh` builds [`config/roundel/`](config/roundel/) into `~/Applications/Roundel.app` and starts it as
a LaunchAgent (`com.mac-dotfiles.roundel`). Between ⌘Tabs it only waits for macOS's events; nothing polls.
Every decision: [`.claude/plans/roundel-mac-2026-12-12.md`](.claude/plans/roundel-mac-2026-12-12.md).

| While ⌘ is held | |
|---|---|
| Tab or → · ⇧Tab or ← | next · previous window (after the 12th, the next page) |
| 1…9 | choose that slice of the page |
| the mouse | once it moves, its direction from the middle chooses; a click switches |
| let go of ⌘ · Space | switch to the chosen window |
| Esc | close the wheel and switch nowhere |
| W · M · F | the chosen window: close · minimize or bring back · full screen on or off |
| Q · H | its app: quit · hide or show |

After W, M, F, Q or H the wheel stays open, so you can go on. Keys count by their place on the keyboard, so the
Russian layout works the same. ⇧Tab needs an open wheel: ⌘⇧Tab alone does nothing, as with AltTab.

While a password field is focused, macOS hides the other keys from Roundel: only ⌘Tab (once more for the next window),
the mouse and letting go of ⌘ work there. W and Q then reach the app in front, as ⌘W and ⌘Q always do.

**Permissions** (System Settings › Privacy & Security), both for `~/Applications/Roundel.app`:
- **Device Control and Data Access** (Accessibility on older macOS) — the keys and the windows. While it is missing,
  Roundel asks for it once each time it starts.
- **Screen & System Audio Recording** — the window pictures. Click Roundel's triangle in the menu bar, then turn
  Roundel on in the list. Without it the wheel shows the apps' icons. The pictures stay in Roundel's memory, for the
  next wheel; the first wheel after a window was closed lets its picture go. They are never written to disk.

While one is missing, a warning triangle shows in the menu bar; a click opens the list of the first one missing. When
macOS then offers to quit and reopen Roundel, both answers are fine. If the pictures still do not show, restart Roundel:
`launchctl kickstart -k gui/$(id -u)/com.mac-dotfiles.roundel`.

**The certificate.** `build.sh` signs Roundel with the keychain identity "Roundel Local Signing" when there is one, so
a rebuild keeps both permissions. The first build signed with it may show a keychain dialog for `codesign`: type the
login password and click **Always Allow**, once. Without the certificate (a new Mac) Roundel is signed ad-hoc: macOS
then takes every rebuild for a new app, and both permissions must be given again (in each list remove Roundel with
**−** and add it with **+**). To make the certificate, once: Keychain Access › Certificate Assistant › Create a
Certificate…, name `Roundel Local Signing`, Identity Type *Self-Signed Root*, Certificate Type *Code Signing*, tick
*Let me override defaults*, Continue, Validity Period `3650` days (the default is 365), then Continue through the
other pages as they are, and Create. Then `bash install.sh` builds once more, signed with it, and the permissions are
given once more; after that they stay. When it expires, delete it in Keychain Access and make a new one the same way
(`codesign` stops when two certificates carry that name); the first build signed with the new one needs both
permissions once more.

`install.sh` (its step [`config/roundel/install-app.sh`](config/roundel/install-app.sh)) rebuilds Roundel only when
its sources changed (`build.sh --check` compares the hash sealed in the bundle), so a run that changed nothing keeps
the bundle and its permissions; every run restarts it. A rebuild goes into `Roundel.app.new` first, and the old
bundle moves to a temp folder only when the new one is ready.
Log: `~/Library/Logs/roundel.log` (each ⌘Tab, key and switch, with times; never a window title).
Quit until the next login: `launchctl bootout gui/$(id -u)/com.mac-dotfiles.roundel` (`bash install.sh` starts it
again; opening the app yourself does nothing, as only its LaunchAgent runs it). `restore.sh` removes the LaunchAgent
and clears both permissions (when it says they were not cleared, remove Roundel with **−** in both lists);
`~/Applications/Roundel.app`, the log and the certificate stay: move the app to the Trash and delete the certificate in
Keychain Access yourself.
Tests: `bash config/roundel/test.sh` (it never starts the app).

**AltTab** answers ⌘Tab too, so run only one of the two: with both running, both open. `install.sh` installs AltTab
without starting it (2026-12-12). If AltTab runs, first turn off *Start at login* in its settings, then quit it. To go
back to AltTab, quit Roundel (above), open AltTab, and move `~/Library/LaunchAgents/com.mac-dotfiles.roundel.plist` out
of that folder, or Roundel starts again at the next login (`bash install.sh` writes the file again).

**OmniWM** is off since 2026-10-08, and `install.sh` no longer starts it (2026-12-12).

## Shortcuts (⌥ = Option)
Every OmniWM key is in [`config/omniwm/shortcuts.txt`](config/omniwm/shortcuts.txt) — ⌥ A shows it as a pop-up.
OmniWM is off since 2026-10-08: its rows (every one below but ⌘Tab) work only while it runs.

| Keys | Action |
|---|---|
| ⌘Tab | Roundel: every window as a wheel — hold ⌘ to choose, let go to switch (see Roundel above) |
| ⌥ A · ⌥⇧ A | show / hide the cheat sheet (scratchpad 3) · put a window there |
| ⌥ ← / → · 3 fingers ← / → | next window — the row slides sideways and loops |
| ⌥ 1…9 · ⌥⇧ 1…9 · 3 fingers ↑ / ↓ | go to workspace · send the window there · next / previous workspace |
| ⌥⇧ ← / → | stack the window into the next column (that is how tiles are built) · pull it out again |
| ⌃⌥⇧ ← / → | move the whole column |
| ⌥ . · ⌥⇧ F · ⌥⇧ B | column width ⅓ → ½ → ⅔ · full width · equal sizes |
| ⌥ S / ⌥ D · ⌥⇧ S / ⌥⇧ D | show / hide scratchpad 1 / 2 (Telegram lives in 1) · put a window there |
| ⌥⇧ O · 4 fingers ↑ | Overview of all windows |
| ⌥ Return · ⌥ Tab | fullscreen (OmniWM) · previous window (OmniWM) |
| ⌥⇧ L | switch this workspace between Niri and Dwindle (Hyprland-style splits) |
| ⌃⌥ Space | OmniWM command palette |
| ⌥ ` | Quake drop-down terminal — OmniWM's default; the ` key is missing on this Russian/ISO keyboard |

Layout (2026-10-08): **Niri** on every workspace — one long row of columns, two per screen, looping. Tiles are windows
stacked inside a column. Changing workspace always slides up/down (hard-coded in OmniWM 0.7.5), so the sideways slide is
the row. In Ghostty open terminals as windows (⌘N): tabs stay inside one window and do not tile.
← 2026-10-07 to 10-08 it was Dwindle everywhere, with ⌥ / flip split, ⌥ = / ⌥ − resize and the Quake terminal on ⌥ Esc;
dropped for the sideways row. Any workspace goes back to Dwindle with ⌥⇧ L.

Rules: never run a second window manager next to OmniWM (Rectangle, AeroSpace, Raycast's own window commands).
OmniWM needs "Displays have separate Spaces" on (macOS default) and one macOS desktop per display — a window on a
second desktop pulls you over there.
Trackpad: turn off macOS's 3- and 4-finger swipes (System Settings › Trackpad › More Gestures: Swipe between full-screen
applications, Mission Control, App Exposé), or macOS takes them before OmniWM.
OmniWM drops the whole `settings.toml` when one value is invalid (it runs its defaults, without a message), so check
that an edit took effect.

`archive/aerospace-sketchybar-2026-10-06/` — the first attempt (AeroSpace + SketchyBar + JankyBorders), removed: the bar was decoration.
