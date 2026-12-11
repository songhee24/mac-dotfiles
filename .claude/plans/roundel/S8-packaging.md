# S8 packaging
- **Goal:** install, start at login, restore and docs, in the clip-bridge house style.
- **Change:** `install.sh` — a Roundel block after clip-bridge: `config/roundel/build.sh` into
  `~/Applications/Roundel.app.new` only when the source hash differs, then `mv` over; LaunchAgent
  `com.mac-dotfiles.roundel` (the bundle's binary, RunAtLoad, KeepAlive, ThrottleInterval 20, log
  `~/Library/Logs/roundel.log`) with `wait_until_agent_is_gone`; permission lines in the closing text; after an ad-hoc
  rebuild print that the two permissions must be clicked again · `restore.sh` — bootout, remove the plist,
  `tccutil reset All com.mac-dotfiles.roundel`; app, log and certificate stay · `README.md` — a Roundel section, the
  Shortcuts row, and the note that OmniWM (off since 2026-10-08) binds ⌥Tab and ⌥1…9 in its saved config, so turning it on
  again clashes.
- **Tests first:** `test.sh` packaging case: `build.sh` twice into a temp folder → the second run reports "unchanged" and
  the binary hash is equal.
- **Gate:** test.sh; `bash -n install.sh restore.sh`; then live: `bash install.sh` twice (agent restarts both times,
  permissions survive the second run); `ps -o %cpu=` 0.0 after 60 s; ⌘Tab AltTab and clip-bridge unchanged.
- **Done when:** the plan's finish line holds and its status is flipped. Merge (unless marathon) and the permission clicks are Akara's.

## Shared rules (every slice)
- Never run rm or any delete command; leave temp files in place; use `git -C` and absolute paths.
- Do not touch the running AltTab, clip-bridge or any LaunchAgent (S8 touches only Roundel's own).
- Build with `xcrun swiftc` (the bare `swiftc` fails on this Mac).
- Each file stays under about 400 lines and each type under about 150; split by meaning.
- Dated why-comments; code laid out in the order things happen.
- The repo is public: no ids, no personal paths beyond `$HOME`.
- Tests first, one test then one piece of code. Gate by exit code, never by eyeballing output.
- Plan: `.claude/plans/roundel-mac-2026-12-12.md` (decision log is binding; add a dated line for any deviation).
