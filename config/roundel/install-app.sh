#!/bin/bash
# Puts a current Roundel.app at <app>, and builds it only when its sources changed (2026-12-12, S8 review MEDIUM-1:
# install.sh's build-and-swap steps, moved out of install.sh so they run under a set -e of their own). install.sh runs
# it on ~/Applications/Roundel.app; test.sh runs it on temp folders. Usage: bash config/roundel/install-app.sh <app>
#   - `build.sh --check <app>` says "unchanged" (the hash sealed in the bundle matches the sources, and the signature
#     is valid): nothing is built or moved, so the bundle keeps the permissions macOS gave it.
#   - Else build.sh builds <app>.new. Once that worked, the old <app> moves into a new temp folder
#     ($TMPDIR/roundel-replaced.XXXXXX, printed; macOS empties temp folders by itself), then <app>.new into its place.
#     The old bundle moves first because `mv` cannot put a folder over a folder: it moves it inside, says nothing and
#     exits 0 (probed 2026-12-12).
#   - An <app>.new from a build that was stopped (at the keychain's password window, say) moves into a temp folder too,
#     $TMPDIR/roundel-interrupted.XXXXXX: it holds codesign's half-written file, which would break the next bundle's
#     signature (2026-12-12).
#   - A step that fails stops the script with a non-zero exit. A failed build leaves <app> as it was, so a Roundel
#     running from it keeps running. Nothing is deleted.
# Exit 0 = <app> is current. ROUNDEL_BUILD_SCRIPT is for test.sh only: a stand-in for build.sh, one that fails.
set -euo pipefail

ROUNDEL_DIR="$(cd "$(dirname "$0")" && pwd)"
BUILD="${ROUNDEL_BUILD_SCRIPT:-$ROUNDEL_DIR/build.sh}"
APP="${1:?usage: bash install-app.sh <app>}"

if bash "$BUILD" --check "$APP"; then
    exit 0
fi
if [ -e "$APP.new" ]; then
    INTERRUPTED="$(mktemp -d "${TMPDIR:-/tmp}/roundel-interrupted.XXXXXX")"
    mv "$APP.new" "$INTERRUPTED/"
    echo "   an interrupted build is now in $INTERRUPTED"
fi
bash "$BUILD" "$APP.new"
if [ -e "$APP" ]; then
    REPLACED="$(mktemp -d "${TMPDIR:-/tmp}/roundel-replaced.XXXXXX")"
    mv "$APP" "$REPLACED/"
    echo "   the old $(basename "$APP") is now in $REPLACED"
fi
mv "$APP.new" "$APP"
echo "   moved into place: $APP"

# An ad-hoc signature names this one build, so macOS takes every rebuild for a new app (decision 17 of the plan).
# The note only informs: a signature it cannot read must not turn a finished install into a failed one, hence || true.
SIGNATURE=$(codesign -dvv "$APP" 2>&1) || true # read whole before grep (pipefail and SIGPIPE, as in build.sh)
if grep -qxF "Signature=adhoc" <<< "$SIGNATURE"; then
    echo "   Signed ad-hoc (no \"Roundel Local Signing\" certificate): macOS takes this build for a new app, so give it"
    echo "   Device Control and Data Access and Screen & System Audio Recording (again) - README > Roundel"
fi
