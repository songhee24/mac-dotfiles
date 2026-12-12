# S2 core-switcher
- **Goal:** all switching behaviour as pure values: key events in, new state + effects out.
- **Create:** `Sources/Core/WindowEntry.swift` (window id, pid, app name, title, minimized, app hidden, on another
  desktop, app without windows) · `Sources/Core/RecentOrder.swift` (`touched(id)`, `removed(id)`, `ordered(_:)`;
  never-seen after seen, input order kept; windowless apps last) · `Sources/Core/WindowBadges.swift` ("n/m" per app) ·
  `Sources/Core/SwitcherState.swift` (`enum SwitcherEvent`: hotkey with ⌥ down/up, tab, shift-tab, digit, arrow, mouse at,
  click, ⌥ released, escape, action key, list refreshed; `enum SwitcherEffect`: show, redraw, hide, focus window, run
  action; `func reduce(state, event) -> (state, [effect])`).
- **Tests first:** open preselects index 1 (one window → 0; none → empty wheel, commit does nothing); hotkey with ⌥ up
  → focus index 1 at once, never shown; Tab past page 1's last → page 2; a digit picks on the current page only; mouse in
  the dead zone keeps the pick; the mouse does not pick before it has moved since open; Esc → hide, no focus; ⌥ released
  → focus then hide; W → a close effect and stays open; a shorter refreshed list clamps the pick; recent order: touch B
  then A → A, B, rest; removed drops out; two Chrome windows get 1/2 and 2/2, a lone Telegram window no badge.
- **Gate:** `bash …/config/roundel/test.sh`. **Done when:** green and `SwitcherState.swift` reads in the order a switch happens.

## Shared rules (every slice)
- Never run rm or any delete command; leave temp files in place; use `git -C` and absolute paths.
- Do not touch the running AltTab, clip-bridge or any LaunchAgent (S8 touches only Roundel's own).
- Build with `xcrun swiftc` (the bare `swiftc` fails on this Mac).
- Each file stays under about 400 lines and each type under about 150; split by meaning.
- Dated why-comments; code laid out in the order things happen.
- The repo is public: no ids, no personal paths beyond `$HOME`.
- Tests first, one test then one piece of code. Gate by exit code, never by eyeballing output.
- Plan: `.claude/plans/roundel-mac-2026-12-12.md` (decision log is binding; add a dated line for any deviation).
