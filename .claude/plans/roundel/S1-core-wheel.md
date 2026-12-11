# S1 core-wheel
- **Goal:** the pure maths of the wheel, and a test gate that really runs on this Mac.
- **Probe first:** a one-test file with `import Testing`, built and run with `xcrun swiftc` against
  `/Library/Developer/CommandLineTools/Library/Developer/Frameworks`; write the result as a new decision-log line. If it
  fails: `Tests/Check.swift` (`check(_ name:, _ condition:)` counting failures) + `Tests/main.swift` exiting with the count.
- **Create:** `config/roundel/Sources/Core/WheelGeometry.swift` (`sliceIndex(at:centre:sliceCount:deadZone:) -> Int?`,
  nil inside the dead zone; `sliceAngles(index:sliceCount:)`; slice 0 centred at the top, then clockwise) ·
  `Sources/Core/WheelPaging.swift` (12 per page: `pageCount`, `page(of:)`, `items(onPage:)`,
  `index(forDigit:onPage:count:)`, `step(from:by:count:)` wrapping over all windows) · `Sources/Core/Settings.swift`
  (12 per page, dead zone 46, radii 112 / 236, size 500) · `Tests/…` one file per Core file · `config/roundel/test.sh`
  (compiles Core + Tests into `$(mktemp -d)` and runs it; fails if any `Sources/Core` file imports AppKit).
- **Tests first** (expected values are hand-worked literals): 8 slices: up → 0, right → 2, 22.4° → 0, 22.6° → 1; inside
  46 pt → nil; 1 slice → 0; 0 slices → nil; 13 windows → 2 pages, page 2 has 1; digit 9 on a 5-item page → nil; digit 1
  on page 2 → 12; step +1 from the last → 0, step −1 from 0 → the last.
- **Gate:** `bash /Users/aza/Projects/personal/mac-dotfiles/config/roundel/test.sh` (exit code).
- **Done when:** the gate exits 0, the probe result is in the decision log, nothing outside `config/roundel/` and the plan changed.

## Shared rules (every slice)
- Never run rm or any delete command; leave temp files in place; use `git -C` and absolute paths.
- Do not touch the running AltTab, clip-bridge or any LaunchAgent (S8 touches only Roundel's own).
- Build with `xcrun swiftc` (the bare `swiftc` fails on this Mac).
- Each file stays under about 400 lines and each type under about 150; split by meaning.
- Dated why-comments; code laid out in the order things happen.
- The repo is public: no ids, no personal paths beyond `$HOME`.
- Tests first, one test then one piece of code. Gate by exit code, never by eyeballing output.
- Plan: `.claude/plans/roundel-mac-2026-12-12.md` (decision log is binding; add a dated line for any deviation).
