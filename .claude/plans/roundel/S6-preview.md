# S6 preview
- **Goal:** the centre shows a picture of the chosen window.
- **Create:** `Sources/App/WindowPreview.swift` (shareable windows once per open; one still per chosen window id; a small
  cache for the open wheel; answers for a no-longer-chosen slice dropped); `CentreView.swift` gets the picture slot.
- **Tests first:** Core `PreviewRequests.swift`: a request id per pick; an older answer is ignored; the last picture stays
  until the new one arrives; no Screen Recording → `.icon`; minimized → `.icon`.
- **Gate:** test.sh, then live: with Screen Recording the real window shows; without it the icon + the status item naming
  the permission; cycling fast twice keeps the old picture between answers and the last wins; idle CPU 0.0.
- **Done when:** both permission states are checked live and written in the plan.

## Shared rules (every slice)
- Never run rm or any delete command; leave temp files in place; use `git -C` and absolute paths.
- Do not touch the running AltTab, clip-bridge or any LaunchAgent (S8 touches only Roundel's own).
- Build with `xcrun swiftc` (the bare `swiftc` fails on this Mac).
- Each file stays under about 400 lines and each type under about 150; split by meaning.
- Dated why-comments; code laid out in the order things happen.
- The repo is public: no ids, no personal paths beyond `$HOME`.
- Tests first, one test then one piece of code. Gate by exit code, never by eyeballing output.
- Plan: `.claude/plans/roundel-mac-2026-12-12.md` (decision log is binding; add a dated line for any deviation).

## Notes from the coordinator (2026-12-12, before S6)
- His answer: a STILL picture, not live video (decision log, his answers). One still per pick, at the centre slot's size
  (2×, not full resolution), cursor off. Pictures are never written to disk and never logged.
- ScreenCaptureKit (`SCShareableContent` once per open, `SCScreenshotManager` per still; `CGWindowListCreateImage` is
  deprecated/obsoleted on current SDKs — check the SDK, mark UNCONFIRMED what you can't).
- Global rule (no flicker): the last picture stays, dimmed or not, until the new one arrives; answers that come back
  out of order are dropped by request id; consider a short debounce while Tab cycles fast. Pin it with a test: two picks
  fast, the old picture stays between the answers, the last answer wins.
- Permission: check with `CGPreflightScreenCaptureAccess()` only; never call `CGRequestScreenCaptureAccess()` where a
  build or test could run it. Without Screen Recording the centre keeps the app icon (as S5) and the status item names
  the missing permission (D12; Permissions counts only Accessibility until this slice).
- Windows on the other desktop, minimized or hidden: if the still comes back blank or fails, show the icon (a test in
  Core for the rule; the live gate says which case gives what).
- The Switcher class is ~139 of ~150 lines: wire the preview through WheelPanel / CentreView / WindowPreview, not the
  Switcher. If the Switcher must grow past ~150, stop and report (growth rule; S7 adds `WindowActions` for the same reason).
- Live-gate lines to add: (a) macOS's screen-recording indicator or a periodic "continue to allow" prompt (macOS 15+
  shows one for screen capture apps; UNCONFIRMED on 27); (b) a window on Desktop 2, a minimized one, a hidden app's
  window: picture or icon; (c) the time per still in the log (`preview: X ms`), and idle CPU 0.0 after closing.
