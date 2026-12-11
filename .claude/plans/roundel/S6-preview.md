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
