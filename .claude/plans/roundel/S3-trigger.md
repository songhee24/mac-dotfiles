# S3 trigger
- **Goal:** prove the keys on this Mac, with AltTab running, before any UI exists. The app only logs.
- **Create:** `config/roundel/Info.plist` (`com.mac-dotfiles.roundel`, `LSUIElement` true) · `config/roundel/build.sh <out.app>`
  (compiles Core + App, lays out the bundle, signs with "Roundel Local Signing" when
  `security find-identity -p codesigning` lists that name (NO `-v`: the cert is self-signed, macOS calls it
  CSSMERR_TP_NOT_TRUSTED and `-v` hides it), else ad-hoc; writes the source hash into `Contents/Resources`) · `Sources/App/main.swift` (wiring,
  in order) · `Sources/App/Log.swift` (stderr lines; never window titles) · `Sources/App/Permissions.swift` (Accessibility +
  Screen Recording state without polling; the status item only while one is missing) · `Sources/App/HotkeyTrigger.swift`
  (Carbon hotkey ⌥Tab; the tap enabled on open, disabled on close; key codes → `SwitcherEvent`; re-enable after
  "disabled by timeout").
- **Tests first:** Core `KeyMap.swift` table: Tab, ⇧Tab, digits 1–9 by key code, Esc, W M Q H F, ← →, Space. `test.sh` also
  runs `build.sh` into a temp folder and checks the bundle id and a signature (`codesign -dv`).
- **Gate:** test.sh, then live from the temp bundle, the log showing open / tab / digit / esc / commit for real presses:
  ⌥Tab reaches Roundel; ⌘Tab still opens AltTab; ⌥1…9 while open do not leak to the front app; `ps -o %cpu=` 0.0 after
  60 s idle; behaviour with secure keyboard entry on (a password field) written down.
- **From the S2 review (2026-12-12, binding):**
  - ONE source reports Tab while the wheel is open: measure whether the Carbon hotkey and the tap both fire on one ⌥Tab;
    then either the hotkey callback returns early when the state is `.open`, or the tap passes Tab through. Live gate line:
    "one physical Tab while open = one `tab` log line" (symptom to watch: ⌥⇧Tab steps once but ⌥Tab steps twice).
  - Do not build the window list for a hotkey that arrives on an open wheel (the reducer drops that payload).
  - Missed ⌥ release: right after enabling the tap, re-read the modifier flags and send `optionReleased` if ⌥ is up.
- **Done when:** those live facts are in the plan with their log lines; failures go to **Blocked on me**.
- **Note:** the Accessibility click is Akara's; until he clicks, the live check waits. Never trigger prompts in a loop.

## Shared rules (every slice)
- Never run rm or any delete command; leave temp files in place; use `git -C` and absolute paths.
- Do not touch the running AltTab, clip-bridge or any LaunchAgent (S8 touches only Roundel's own).
- Build with `xcrun swiftc` (the bare `swiftc` fails on this Mac).
- Each file stays under about 400 lines and each type under about 150; split by meaning.
- Dated why-comments; code laid out in the order things happen.
- The repo is public: no ids, no personal paths beyond `$HOME`.
- Tests first, one test then one piece of code. Gate by exit code, never by eyeballing output.
- Plan: `.claude/plans/roundel-mac-2026-12-12.md` (decision log is binding; add a dated line for any deviation).
