#!/usr/bin/env bash
# mac-dotfiles installer (2026-10-07): OmniWM (tiling) + AltTab (window switcher) + Stats (system monitor), from the
# official Homebrew casks. Raycast was part of it, off for now (see APPS). Idempotent.
#   - First run only: saves a snapshot of the Mac as it was (~/.mac-dotfiles-snapshot/) for restore.sh.
#   - Then installs the apps, copies the saved settings from config/ (if any), adds the OmniWM scratchpad helper
#     (LaunchAgent, 2026-10-08), clip-bridge (LaunchAgent, 2026-11-28) and Roundel (the Option+Tab wheel, LaunchAgent,
#     2026-12-12), and starts AltTab and Stats. OmniWM is installed but not started (2026-12-12, see "Start").
# Undo everything: bash restore.sh      Save your tuned settings into this repo: bash save.sh
set -euo pipefail
REPO=$(cd "$(dirname "$0")" && pwd)
SNAP="$HOME/.mac-dotfiles-snapshot"
# 2026-10-07 ← was: (omniwm alt-tab stats raycast). Raycast is off for now (Akara: "seems raycast for now we can turn
# off"). Bring it back: add raycast here and Raycast to the "Start" loop below.
APPS=(omniwm alt-tab stats)
eval "$(/opt/homebrew/bin/brew shellenv)"
say() { printf '\033[36m==> %s\033[0m\n' "$*"; }
# 2026-11-28: `launchctl bootout` returns before the agent is really gone, and a `bootstrap` in that moment fails
# ("Bootstrap failed: 5"). Wait until launchd no longer knows the label, 3 s at most.
wait_until_agent_is_gone() {
  local tries=0
  while launchctl print "gui/$(id -u)/$1" > /dev/null 2>&1 && [ $tries -lt 10 ]; do sleep 0.3; tries=$((tries + 1)); done
}

if [ ! -d "$SNAP" ]; then
  say "Snapshot of the Mac before the first install -> $SNAP (restore.sh puts this back)"
  mkdir -p "$SNAP"
  # Dock, Spaces/Mission Control, and the keyboard-shortcut table: the macOS settings these apps can touch.
  for domain in com.apple.dock com.apple.spaces com.apple.symbolichotkeys; do
    defaults export "$domain" "$SNAP/$domain.plist" 2>/dev/null || true
  done
  osascript -e 'tell application "System Events" to get autohide menu bar of dock preferences' > "$SNAP/menubar-autohide.txt" 2>/dev/null || true
  ls /Applications > "$SNAP/applications-before.txt"
  date '+%F %T' > "$SNAP/taken-at.txt"
else
  say "Snapshot already exists ($(cat "$SNAP/taken-at.txt" 2>/dev/null)) - kept, never overwritten"
fi

say "Apps: ${APPS[*]}"
brew install --cask "${APPS[@]}"

say "Settings from this repo (only what save.sh stored earlier)"
if [ -f "$REPO/config/omniwm/settings.toml" ]; then
  mkdir -p "$HOME/.config/omniwm"
  [ -f "$HOME/.config/omniwm/settings.toml" ] && cp -p "$HOME/.config/omniwm/settings.toml" "$HOME/.config/omniwm/settings.toml.before-install"
  cp "$REPO/config/omniwm/settings.toml" "$HOME/.config/omniwm/settings.toml" && echo "   OmniWM settings.toml"
fi
for pair in "alt-tab.plist:com.lwouis.alt-tab-macos" "stats.plist:eu.exelban.Stats"; do
  file=${pair%%:*} domain=${pair#*:}
  [ -f "$REPO/config/$file" ] && defaults import "$domain" "$REPO/config/$file" && echo "   $domain"
done

# 2026-10-08: the shortcut cheat sheet (OmniWM scratchpad 3, Option+A) and the helper that puts it - and Telegram, slot 1 -
# back into the scratchpads after a login or an OmniWM restart (OmniWM forgets scratchpad members when it quits).
mkdir -p "$HOME/.config/omniwm"
for file in shortcuts.txt restore-scratchpads.sh; do
  [ -f "$REPO/config/omniwm/$file" ] && cp "$REPO/config/omniwm/$file" "$HOME/.config/omniwm/$file" && echo "   OmniWM $file"
done

say "Scratchpad helper: a LaunchAgent that refills OmniWM's scratchpads after a login or an OmniWM restart"
AGENT_LABEL=com.mac-dotfiles.omniwm-scratchpads
AGENT="$HOME/Library/LaunchAgents/$AGENT_LABEL.plist"
mkdir -p "$HOME/Library/LaunchAgents" "$HOME/Library/Logs"
# `watch --reconnect` survives OmniWM restarts; at login it exits while OmniWM is not up yet, and KeepAlive starts it again.
cat > "$AGENT" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$AGENT_LABEL</string>
  <key>ProgramArguments</key>
  <array>
    <string>/opt/homebrew/bin/omniwmctl</string><string>watch</string><string>display-changed</string>
    <string>--reconnect</string><string>--exec</string>
    <string>/bin/bash</string><string>$HOME/.config/omniwm/restore-scratchpads.sh</string>
  </array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>ThrottleInterval</key><integer>20</integer>
  <key>StandardOutPath</key><string>$HOME/Library/Logs/omniwm-scratchpads.log</string>
  <key>StandardErrorPath</key><string>$HOME/Library/Logs/omniwm-scratchpads.log</string>
</dict>
</plist>
EOF
launchctl bootout "gui/$(id -u)/$AGENT_LABEL" 2> /dev/null || true
wait_until_agent_is_gone "$AGENT_LABEL"
launchctl bootstrap "gui/$(id -u)" "$AGENT" && echo "   $AGENT_LABEL (log: ~/Library/Logs/omniwm-scratchpads.log)"

# 2026-11-28: clip-bridge - every copied picture and every new screenshot pastes with Cmd+V, also into a terminal
# (config/clip-bridge/clip-bridge.swift says how). Built here, so the repo holds no binary.
say "clip-bridge: copied pictures and new screenshots paste with Cmd+V everywhere (LaunchAgent)"
CLIP_LABEL=com.mac-dotfiles.clip-bridge
CLIP_AGENT="$HOME/Library/LaunchAgents/$CLIP_LABEL.plist"
CLIP_BIN="$HOME/.local/bin/clip-bridge"
mkdir -p "$HOME/.local/bin"
# `xcrun swiftc`, not the compiler by its path: xcrun passes the macOS SDK, and without it the Command Line Tools'
# swiftc stops with "unable to load standard library" (seen on macOS 27.0.1).
# Built beside the old program and moved over it only when the build worked: a failed build leaves the old one running.
if xcrun swiftc -O "$REPO/config/clip-bridge/clip-bridge.swift" -o "$CLIP_BIN.new" && mv -f "$CLIP_BIN.new" "$CLIP_BIN"; then
  cat > "$CLIP_AGENT" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$CLIP_LABEL</string>
  <key>ProgramArguments</key>
  <array>
    <string>$CLIP_BIN</string>
  </array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>ThrottleInterval</key><integer>20</integer>
  <key>StandardOutPath</key><string>$HOME/Library/Logs/clip-bridge.log</string>
  <key>StandardErrorPath</key><string>$HOME/Library/Logs/clip-bridge.log</string>
</dict>
</plist>
EOF
  launchctl bootout "gui/$(id -u)/$CLIP_LABEL" 2> /dev/null || true
  wait_until_agent_is_gone "$CLIP_LABEL"
  if launchctl bootstrap "gui/$(id -u)" "$CLIP_AGENT"; then
    echo "   $CLIP_LABEL (log: ~/Library/Logs/clip-bridge.log)"
  else
    echo "   clip-bridge did NOT start (launchctl bootstrap failed) - run install.sh again"
  fi
else
  echo "   clip-bridge did not compile (needs the Xcode Command Line Tools: xcode-select --install) - skipped"
fi
# 2026-11-28: no floating preview after a screenshot. Every screenshot then saves to its folder at once, so clip-bridge
# sees it immediately, and nothing gets dragged out: dragging the preview MOVES the file away (12 screenshots were
# stranded in a temp folder that way). restore.sh turns the preview back on.
defaults write com.apple.screencapture show-thumbnail -bool false
killall SystemUIServer 2> /dev/null || true

# 2026-12-12: Roundel - hold Option and press Tab: every window as a wheel (config/roundel; the plan with every
# decision: .claude/plans/roundel-mac-2026-12-12.md). Built here into ~/Applications, so the repo holds no binary.
say "Roundel: Option+Tab shows every window as a wheel (LaunchAgent)"
ROUNDEL_LABEL=com.mac-dotfiles.roundel
ROUNDEL_APP="$HOME/Applications/Roundel.app"
ROUNDEL_AGENT="$HOME/Library/LaunchAgents/$ROUNDEL_LABEL.plist"
ROUNDEL_BUILD="$REPO/config/roundel/build.sh"
mkdir -p "$HOME/Applications"
# Builds Roundel.app.new and puts it where the old bundle was. A failed step returns before the old bundle is touched,
# so the old one keeps running. `mv` cannot put a folder over a folder (it moves it inside, and says nothing), so the
# old bundle first goes into a temp folder, which macOS empties by itself: nothing is deleted here. (Called after ||,
# where set -e is off, hence the return after each step.)
install_new_roundel() {
  bash "$ROUNDEL_BUILD" "$ROUNDEL_APP.new" || return 1
  if [ -e "$ROUNDEL_APP" ]; then
    local replaced
    replaced="$(mktemp -d "${TMPDIR:-/tmp}/roundel-replaced.XXXXXX")" || return 1
    mv "$ROUNDEL_APP" "$replaced/" || return 1
    echo "   the old Roundel.app is now in $replaced"
  fi
  mv "$ROUNDEL_APP.new" "$ROUNDEL_APP" || return 1
  echo "   moved into place: ~/Applications/Roundel.app"
  # An ad-hoc signature names this one build, so macOS takes every rebuild for a new app (decision 17 of the plan).
  local signature
  signature=$(codesign -dvv "$ROUNDEL_APP" 2>&1) # read whole before grep (pipefail and SIGPIPE, as in build.sh)
  if grep -qxF "Signature=adhoc" <<< "$signature"; then
    echo "   Signed ad-hoc (no \"Roundel Local Signing\" certificate): macOS takes this build for a new app, so give it"
    echo "   Device Control and Data Access and Screen & System Audio Recording (again) - README > Roundel"
  fi
}
# Rebuilt only when its sources changed: `build.sh --check` compares the hash sealed in the bundle. An unchanged bundle
# keeps the permissions macOS gave it, and the signing key is not asked for. Every run restarts the agent.
if bash "$ROUNDEL_BUILD" --check "$ROUNDEL_APP" || install_new_roundel; then
  # ProcessType Interactive: without it launchd throttles an agent's CPU and I/O (man launchd.plist), and Roundel
  # holds the keyboard while it reads the window list (a 100 ms budget, decision 32 of the plan).
  cat > "$ROUNDEL_AGENT" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$ROUNDEL_LABEL</string>
  <key>ProgramArguments</key>
  <array>
    <string>$ROUNDEL_APP/Contents/MacOS/Roundel</string>
  </array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>ThrottleInterval</key><integer>20</integer>
  <key>ProcessType</key><string>Interactive</string>
  <key>StandardOutPath</key><string>$HOME/Library/Logs/roundel.log</string>
  <key>StandardErrorPath</key><string>$HOME/Library/Logs/roundel.log</string>
</dict>
</plist>
EOF
  launchctl bootout "gui/$(id -u)/$ROUNDEL_LABEL" 2> /dev/null || true
  wait_until_agent_is_gone "$ROUNDEL_LABEL"
  if launchctl bootstrap "gui/$(id -u)" "$ROUNDEL_AGENT"; then
    echo "   $ROUNDEL_LABEL (log: ~/Library/Logs/roundel.log)"
  else
    echo "   Roundel did NOT start (launchctl bootstrap failed) - run install.sh again"
  fi
else
  echo "   Roundel was not installed (the lines above say why; a build needs the Xcode Command Line Tools:"
  echo "   xcode-select --install) - skipped, and a Roundel already running keeps running"
fi

say "Start"
# By path: right after brew moves an app in, LaunchServices may not know its name yet ("Unable to find application").
# 2026-12-12 ← was: for app in OmniWM AltTab Stats. OmniWM is off since 2026-10-08, and its saved settings bind
# Option+Tab and Option+1..9, Roundel's keys (decision 15 of the Roundel plan): starting it here took those keys, and
# tiled every window, on each run. It stays installed. Bring it back: add OmniWM to this loop (README > Roundel says
# what clashes then).
for app in AltTab Stats; do open "/Applications/$app.app" || echo "   could not open $app"; done
cat <<'EOF'
Done. Allow the permissions macOS asks for (System Settings > Privacy & Security):
  OmniWM  - Device Control and Data Access + Input Monitoring (Screen Recording optional: Overview thumbnails)
  AltTab  - Device Control and Data Access + Screen Recording (window previews); then AltTab > Controls:
            Shortcut 1 hold key -> Command (free), delete Shortcut 2 (Pro-only, and its Option-` clashes with OmniWM)
  clip-bridge - if macOS asks to let it paste from other apps, allow it (it reads a copied picture to save it as a file)
  Roundel - Device Control and Data Access (it asks once) + Screen & System Audio Recording (window pictures; it never
            asks: add ~/Applications/Roundel.app with +). A menu-bar triangle shows while one is missing; click it.
            The first build signed by the "Roundel Local Signing" certificate may ask for the keychain: Always Allow.
            Without that certificate it is signed ad-hoc, and each rebuild needs both permissions again
            (README > Roundel: make the certificate once).
Trackpad: System Settings > Trackpad > More Gestures - turn off "Swipe between full-screen applications", "Mission
  Control" and "App Expose", or macOS takes OmniWM's 3- and 4-finger swipes first.
EOF
