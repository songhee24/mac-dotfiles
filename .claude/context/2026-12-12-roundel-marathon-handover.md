# Roundel for Mac: marathon handover (2026-12-12 09:2x, mac-work)

> Session `mac-app-switcher-setup`. Plan: `.claude/plans/roundel-mac-2026-12-12.md` (decision log D1–D57).
> Slice briefs: `.claude/plans/roundel/S1…S8`. Builders and reviewers: Opus only (his words, D26); every slice had a
> separate reviewer.

## State
All 8 slices are built and reviewed:
- S1–S7 are merged into main (PRs #2–#8; main `033a7c7`).
- S8 (packaging) is PR #9. It is stacked on PR #1 (clip-bridge) and waits for PR #1's merge, which is Akara's call.
- **Roundel.app has never been launched.** Every live gate, S3–S8, is open; each slice line of the plan lists its
  checks.
- While the screen was locked, the gate ran in away mode (D37), and only the 2 certificate checks failed, by design.
  On #9's final tree: 192 tests in 36 suites, 23 of 25 bundle checks, the renderer typecheck, `bash -n` on all scripts,
  and clip-bridge's 40 of 40.

## Blocked on me (Akara)
1. **At the Mac, before anything else:**
   - If the old "codesign wants to use key…" dialog from 04:17 is still on screen, click Deny. Its client is gone.
   - Then run `bash ~/Projects/personal/mac-dotfiles/config/roundel/test.sh` and click **Always Allow** on the
     keychain dialog. Expect exit 0.
2. **Merge PR #1 (clip-bridge).** Then either tell the session "merged" so it merges PR #9, or merge both yourself.
3. **Install and grant the permissions:**
   - Run `bash ~/Projects/personal/mac-dotfiles/install.sh`.
   - Allow Roundel under *Device Control and Data Access* (Accessibility) and under
     *Screen & System Audio Recording*.
   - Go through the live lists in the plan (the S3 … S8 lines). The expected harmless error is launchctl's bootstrap
     error from the OmniWM scratchpad helper, which has been disabled since 2026-10-08.
4. **Decisions** (each one is reversible):
   - Split `Tests/SwitcherStateTests.swift` (477 lines) into two files?
   - Move `WheelOverlay` out of `WheelPanel.swift`, so the renderer stops linking ScreenCaptureKit (S6 LOW-2)?
   - The Switcher class is at its 150-line limit, so its next change needs a split first. Do you agree?
   - If you decline Screen Recording, the menu-bar triangle stays for good (D43). Should it be hidden then?
   - Finder without a window is hidden as in your AltTab (D50). Keep that?
   - install.sh no longer starts OmniWM (D54). Keep that?
   - Look check: the light dim or none (D40), and the centre card (D44). The renders are on branch
     `prototype/roundel-wheel`.
5. **Deletes, optional and yours:** the merged remote branches `feat/roundel-s1…s7`. `feat/roundel-s5-wheel` holds the
   3.3 MB review renders, which never entered main.
6. **Calendar:** the certificate "Roundel Local Signing" expires on **2027-12-11**. The README says how to make a 10-year
   one; a new certificate means granting both permissions once more.

## Next
After the live gates: tick each slice line, flip the plan's status to ✅, and then move the prototype off main
(plan 16b).

## Changed
One ⌥Tab, end to end, as merged on main:
```text
HotkeyTrigger (Carbon ⌥Tab, exclusive)
└─ Switcher.hotkeyPressed
   ├─ Permissions: Accessibility? (Screen Recording only for pictures)
   ├─ KeyTap.turnOn                          # the key tap is on only while the wheel is open
   ├─ WindowCatalog.windows                  # window server first, then AX per app; both desktops
   │  └─ WindowRules.merge                   # no ghosts: SLSWindowIsOrderedIn + desktop check
   ├─ reduce(.hotkey) → .show
   │  └─ WheelPanel.show(WheelPicture)       # A2 ring, never key, on the mouse's screen
   │     └─ WindowPreview → ScreenCaptureKit still (1 s deadline; icon when none)
   ├─ Tab / ⇧Tab / 1…9 / mouse → reduce → .redraw
   ├─ W M F Q H → WindowActions → macOS notifications → listChanged → .listRefreshed
   └─ ⌥ released → .focus → WindowFocus (SkyLight front + make-key, AX raise) + RecentOrder.touched
```
- `config/roundel/Sources/Core/`: pure rules and tests (WheelGeometry, WheelPaging, SwitcherState, RecentOrder,
  WindowRules, WheelPicture, PreviewRequests, StillCheck).
- `config/roundel/Sources/App/`: AppKit, AX, private SkyLight calls through dlsym (PrivateAPI), ScreenCaptureKit
  (WindowPreview), and WindowActions.
- `install.sh` / `restore.sh` / `README.md` and `config/roundel/install-app.sh`: these arrive with PR #9.

## Found
- **04:17 keychain dialog behind the lock screen** (D36, D37): the certificate's private key needs a one-time
  "Always Allow" for codesign. From then on, the gate ran ad-hoc while he was away.
- **Ghost windows** (S4 review H1): a window that macOS has ordered out can keep its desktop, such as Chrome's
  1350 × 258 overlay. It is filtered with the private `SLSWindowIsOrderedIn`. Hidden apps are a known limit until the
  live ⌘H check (D33).
- **Privacy:** sample titles named "fleetx", "Loadex" and "DAT One". They were replaced with neutral ones. The old text
  stays in main's history (the prototype HTML and one test); removing it needs a history rewrite, which is his call.
- **`bash restore.sh` removes more than Roundel:** it also uninstalls OmniWM, AltTab and Stats with their data. To remove
  only Roundel, run its 3 lines by hand.
- **Plan size:** the plan is 835 lines on #9. The slice histories could move to a history file after the run.
- **GitHub pace:** two builder pace slips (15 s and 11 s against the 20 s rule). GitHub gave no warning.
- **claude-sync CHECK lines** for other projects (box-labels, loadex-stats, bileli, wt-telegram): left alone, as they
  belong to other sessions.

## His decisions in this run
- "A" look, then A2: one slice per window, working "fully as current installed alt+tab".
- "Go, marathon (Recommended)"; a local signing certificate, which he created; a still picture rather than live video.
- "in this app use fully opus".

## Where everything lives
| What | Where |
|---|---|
| Code | `config/roundel/` on main |
| Packaging | PR #9 (`feat/roundel-s8-packaging`), after PR #1 |
| Plan and decisions | `.claude/plans/roundel-mac-2026-12-12.md` |
| Slice briefs | `.claude/plans/roundel/` |
| Renders | branch `prototype/roundel-wheel` |
| Clickable prototype | `config/roundel/prototype/roundel-prototype.html` |
| Memory | `roundel-mac-project` |

## How to resume
1. Read this file and the plan's decision log.
2. Run `git -C ~/Projects/personal/mac-dotfiles fetch`.
3. While Akara is away, gate in away mode only:
   `ROUNDEL_SIGNING_IDENTITY="No such identity" bash config/roundel/test.sh`.
4. While he is away, never launch Roundel, never run install.sh or restore.sh, and never call ScreenCaptureKit.
