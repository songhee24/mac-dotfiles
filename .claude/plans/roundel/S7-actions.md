# S7 actions
- **Goal:** AltTab's in-switcher keys, and apps without windows.
- **Create:** `Sources/App/WindowActions.swift` (close = AX close button; minimize/unminimize; full screen toggle = AX
  attribute; quit app; hide/unhide app) · `WindowCatalog.swift` gains apps without windows (regular apps with no entry,
  last; choosing one activates the app).
- **Tests first** (reducer): W on the last window → empty wheel, commit does nothing; Q removes every slice of that app
  after refresh; H keeps the slices, marked hidden; on a windowless-app slice W, M, F do nothing, Q and H work.
- **Gate:** test.sh, then live on throwaway windows only (a new TextEdit or Finder window; never his work windows): each of
  W M Q H F does what the same key does in AltTab.
- **Done when:** the five keys are checked against AltTab live and any difference is written down.
- **Where the actions go (2026-12-12, S5 review; decision 41):** the Switcher class is 139 of the about 150 lines a type
  may have. So the window actions (W/M/Q/H/F) go in a NEW type (e.g. `WindowActions`), and Switcher's `.run` only
  hands the action to it in 1–3 lines. This is additive: no refactor of working code.
- **The centre's picture after an action (2026-12-12, S6 review; decision 45):** S6 reads ScreenCaptureKit's window
  list once per wheel (`WindowStills.shareableWindows`, on the wheel's first still). After W/M/Q/H, S7's list refresh
  may bring a window that list lacks; its still would then come back `not in ScreenCaptureKit's list` (the icon).
  When S7's refresh brings a window the list lacks, reset the list on that refresh, so the next still reads it again.

## Shared rules (every slice)
- Never run rm or any delete command; leave temp files in place; use `git -C` and absolute paths.
- Do not touch the running AltTab, clip-bridge or any LaunchAgent (S8 touches only Roundel's own).
- Build with `xcrun swiftc` (the bare `swiftc` fails on this Mac).
- Each file stays under about 400 lines and each type under about 150; split by meaning.
- Dated why-comments; code laid out in the order things happen.
- The repo is public: no ids, no personal paths beyond `$HOME`.
- Tests first, one test then one piece of code. Gate by exit code, never by eyeballing output.
- Plan: `.claude/plans/roundel-mac-2026-12-12.md` (decision log is binding; add a dated line for any deviation).
