# S4 switch
- **Goal:** ⌥Tab really switches windows from both desktops, recent first, with no wheel yet (a "blind" switcher).
- **Create:** `Sources/App/WindowCatalog.swift` (on open: regular apps from NSWorkspace; each app's AX windows — standard
  windows and dialogs, minimized included — titles, ids via `_AXUIElementGetWindow`; plus windows on the other desktop from
  `CGWindowListCopyWindowInfo(.optionAll)` layer 0, merged by id → `[WindowEntry]`) · `Sources/App/FocusTracker.swift`
  (NSWorkspace activate/launch/terminate + one AXObserver per app: focused-window-changed, window-destroyed →
  `RecentOrder`) · `Sources/App/WindowFocus.swift` (unminimize if needed; same desktop: AX raise + activate; other desktop:
  SkyLight `_SLPSSetFrontProcessWithOptions` + `SLPSPostEventRecordTo`, written fresh — AltTab is GPL-3; fallback:
  activate the app so macOS switches desktops, then AX raise).
- **Tests first:** Core `WindowRules.swift` `shows(role:subrole:isRegularApp:)`: a standard window, a dialog, a tooltip or
  popover (hidden), an accessory app (hidden); the merge of AX + CGWindowList entries by id (no duplicates; other-desktop
  windows flagged).
- **Gate:** test.sh, then live: two Chrome windows = two entries; a quick ⌥Tab toggles the last two windows; a window on
  Desktop 2 gets focus and macOS moves to Desktop 2; a minimized window comes back; idle CPU 0.0.
- **Done when:** the live facts are in the plan; if the private focus calls fail on macOS 27, the fallback is used and noted.

## Shared rules (every slice)
- Never run rm or any delete command; leave temp files in place; use `git -C` and absolute paths.
- Do not touch the running AltTab, clip-bridge or any LaunchAgent (S8 touches only Roundel's own).
- Build with `xcrun swiftc` (the bare `swiftc` fails on this Mac).
- Each file stays under about 400 lines and each type under about 150; split by meaning.
- Dated why-comments; code laid out in the order things happen.
- The repo is public: no ids, no personal paths beyond `$HOME`.
- Tests first, one test then one piece of code. Gate by exit code, never by eyeballing output.
- Plan: `.claude/plans/roundel-mac-2026-12-12.md` (decision log is binding; add a dated line for any deviation).
