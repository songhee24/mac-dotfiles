# S5 wheel
- **Goal:** the A2 look from the prototype, drawn natively, with mouse, click, digits and pages.
- **Create:** `Sources/App/WheelPanel.swift` (borderless non-activating panel on the screen holding the mouse; dim layer;
  mouse moved / click → `SwitcherEvent`) · `Sources/App/WheelView.swift` (ring, dividers, blue wedge + rim arc; draws one
  `WheelPicture`) · `Sources/App/SliceView.swift` (icon 34 pt, 42 pt chosen; number; n/m badge) ·
  `Sources/App/CentreView.swift` (app name, title cut at 30 characters, icon where the preview goes, page dots) ·
  `Sources/Core/WheelPicture.swift` (state → what to draw).
- **Tests first:** 13 windows with pick 12 → page 2, 1 slice, 2 dots with the second lit; a 31-character title cut with
  "…"; numbers continue across pages (13 on page 2); a badge only when the app has more than one window.
- **Gate:** test.sh, then live side by side with the prototype at `?variant=A2`: colours, radii 112 / 236, the glow; slice
  count follows the window count; the dead zone holds; no flicker when cycling fast.
- **Done when:** a screenshot of the native wheel sits in `config/roundel/prototype/` next to the prototype for Akara's look check.

## Shared rules (every slice)
- Never run rm or any delete command; leave temp files in place; use `git -C` and absolute paths.
- Do not touch the running AltTab, clip-bridge or any LaunchAgent (S8 touches only Roundel's own).
- Build with `xcrun swiftc` (the bare `swiftc` fails on this Mac).
- Each file stays under about 400 lines and each type under about 150; split by meaning.
- Dated why-comments; code laid out in the order things happen.
- The repo is public: no ids, no personal paths beyond `$HOME`.
- Tests first, one test then one piece of code. Gate by exit code, never by eyeballing output.
- Plan: `.claude/plans/roundel-mac-2026-12-12.md` (decision log is binding; add a dated line for any deviation).

## First steps, from the S4 re-check (2026-12-12; small, do them before the wheel)
- LOW-1: add `aHiddenAppsWindowOnNoDesktopIsLeftOut` to `WindowRulesTests.swift` (hidden Telegram, a server window on no
  desktop, ordered out → the list is empty); it pins check (3) for hidden apps (today a mutation passes all tests).
- LOW-2: `PrivateAPI.swift:12-13` + plan D34: without `_AXUIElementGetWindow` "the recent order holds only the windows
  Roundel itself switched to" (not "stays empty").
- LOW-3: `WindowRules.swift:5-6` header order = "the window server's windows, the running apps, AX's windows";
  `WindowCatalog.swift:105` "the rest of its windows here are left out".
- MEDIUM-1 (docs only): mark "⌘H orders all of an app's windows out" (`PrivateAPI.swift:33-34`, `WindowRules.swift:87`)
  and "they keep their desktop" (`WindowRulesTests.swift:234`) as UNCONFIRMED, pointing to D33's known limit.
