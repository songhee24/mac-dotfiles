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
- **From the S2 review (2026-12-12, binding):** the code that runs a `.focus` effect calls `RecentOrder.touched(id)` at once
  (D22 amendment), not only on the AX focus event — otherwise a second quick ⌥Tab can focus the same window again. Seed
  `RecentOrder` with the focused window at start, so a quick ⌥Tab right after launch goes to the right window (L1).
  `WindowEntry.bundleID`: use it (icons, rules) or remove it here — no field without a consumer (L2).
- **From the S3 review (2026-12-12, binding):** never build the AX window list between the hotkey and the tap turning on —
  the tap goes on FIRST (S3 does this), then the list is built; a fast second Tab must still step. Live gate line, repeated
  with the real list: "from closed, hold ⌥ and press Tab twice as fast as possible → the wheel opens and steps once more,
  no `hotkey: dropped`". Time the list build in the log (ms) and say how long it takes with his usual windows open.
- **First steps, from the S3 re-check (2026-12-12; small, do them before the window list):**
  - F1: the drop line also logs the handled-at time (`GetCurrentEventTime()`); reword the comment at `Switcher.swift`
    ~61-62 to "heard twice only when the tap's `tab` line is next to it" (plan D28 rows i–iii).
  - F2: the tap is on for the whole hotkey handler (a quick ⌥Tab too) — reword the docs at `KeyTap.swift` ~4/19 and
    `Switcher.swift` ~3-4 to "on from the hotkey until the wheel closes; a quick ⌥Tab turns it on and off inside the
    hotkey". The AX list build is therefore a session-wide keyboard pause on EVERY ⌥Tab: give it a budget, log its ms on
    quick ⌥Tabs too; if it is too long, `if !optionIsDown { keyTap.turnOff() }` before the build (typed keys then go to
    the old window) — write the choice as a decision line.
  - F3a: a valid tap that macOS will not turn on is never re-made → on enable failure `CFMachPortInvalidate(tap)`,
    `makeIfAllowed()`, try once more. F3b: in the drop branch, `send(.escape)` when the tap's port is no longer valid
    (an open wheel would otherwise stay open and drop every ⌥Tab).
  - Keep `KeyTap.swift` under ~150 lines for its type (it is ~134): put new tap code in a new file if needed.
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
