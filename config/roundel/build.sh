#!/bin/bash
# Builds Roundel.app from config/roundel (2026-12-12, S3). Usage:
#   bash config/roundel/build.sh <out.app>           builds <out.app>, unless it is current (below)
#   bash config/roundel/build.sh --check <app>       builds nothing; says whether <app> is current (2026-12-12, S8)
#   - Sources/Core + Sources/App become Contents/MacOS/Roundel; Info.plist becomes Contents/Info.plist.
#   - Signs with the keychain identity "Roundel Local Signing" when `security find-identity -p codesigning` lists it,
#     else ad-hoc (decision 11). Not with -v: the identity is self-signed, so macOS calls it not trusted
#     (CSSMERR_TP_NOT_TRUSTED) and -v hides it; codesign signs with it all the same (D17).
#   - Builds only when something changed. Contents/Resources/source-hash holds the hash of the sources, Info.plist,
#     this script and the signer; a bundle with the same hash and a valid signature is left as it is and the script
#     says "unchanged", so an install that changed nothing keeps the permissions macOS gave the bundle.
#   - --check answers that same question and stops: exit 0 and "unchanged: <app>", or exit 1 and "needs a build:
#     <app>". install-app.sh (install.sh's Roundel step) asks it about ~/Applications/Roundel.app and builds into
#     Roundel.app.new only on a no, so a failed build never touches the installed bundle (2026-12-12, S8).
# Nothing is deleted: the compiler writes into a temp folder, which macOS empties by itself.
set -euo pipefail

ROUNDEL_DIR="$(cd "$(dirname "$0")" && pwd)"
CLT=/Library/Developer/CommandLineTools
# ROUNDEL_SIGNING_IDENTITY is for test.sh only: a name that is not in the keychain makes it check the ad-hoc path.
SIGNING_IDENTITY="${ROUNDEL_SIGNING_IDENTITY:-Roundel Local Signing}"
CHECK_ONLY=no
if [ "${1:-}" = --check ]; then
    CHECK_ONLY=yes
    shift
fi
APP="${1:?usage: bash build.sh [--check] <out.app>}"

# Read whole before grep looks at it: `security … | grep -q` fails under pipefail whenever grep stops reading early
# and security dies of SIGPIPE (2026-12-12, S3 review L1).
IDENTITIES="$(security find-identity -p codesigning)"
if grep -qF "\"$SIGNING_IDENTITY\"" <<< "$IDENTITIES"; then
    SIGNER="$SIGNING_IDENTITY"
else
    SIGNER="-" # codesign's name for ad-hoc
fi

# The hash of everything the bundle is made from. The signer is part of it: a bundle signed ad-hoc is rebuilt once
# the keychain identity exists. A glob is sorted, so the same files always give the same hash.
source_hash() {
    {
        echo "signer: $SIGNER"
        local file
        for file in "$ROUNDEL_DIR/build.sh" "$ROUNDEL_DIR/Info.plist" \
            "$ROUNDEL_DIR"/Sources/Core/*.swift "$ROUNDEL_DIR"/Sources/App/*.swift; do
            echo "${file#"$ROUNDEL_DIR"/} $(shasum -a 256 < "$file")"
        done
    } | shasum -a 256 | cut -d' ' -f1
}
HASH="$(source_hash)"
HASH_FILE="$APP/Contents/Resources/source-hash"

if [ "$(cat "$HASH_FILE" 2> /dev/null)" = "$HASH" ] && codesign --verify --strict "$APP" 2> /dev/null; then
    echo "unchanged: $APP"
    exit 0
fi
if [ "$CHECK_ONLY" = yes ]; then
    echo "needs a build: $APP"
    exit 1
fi

WORK="$(mktemp -d "${TMPDIR:-/tmp}/roundel-build.XXXXXX")"
# DEVELOPER_DIR pins the compiler to the Command Line Tools, as test.sh does. Swift 6 language mode: the compiler
# checks that AppKit, the Carbon hotkey and the key tap are all used from the main thread.
DEVELOPER_DIR="$CLT" xcrun swiftc -O -swift-version 6 \
    -o "$WORK/Roundel" \
    "$ROUNDEL_DIR"/Sources/Core/*.swift "$ROUNDEL_DIR"/Sources/App/*.swift

mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$ROUNDEL_DIR/Info.plist" "$APP/Contents/Info.plist"
# A move, not a copy: a running Roundel keeps its own file, and the bundle gets a new one.
mv -f "$WORK/Roundel" "$APP/Contents/MacOS/Roundel"
# Written before signing: the hash file is sealed into the signature like every file in the bundle.
echo "$HASH" > "$HASH_FILE"
# codesign says "replacing existing signature": the linker signs every arm64 program ad-hoc, and this replaces it.
codesign --force --sign "$SIGNER" --timestamp=none "$APP"

if [ "$SIGNER" = "-" ]; then
    echo "built: $APP (signed ad-hoc: there is no \"$SIGNING_IDENTITY\" in the keychain," \
        "so macOS asks for the permissions again after every build)"
else
    echo "built: $APP (signed by \"$SIGNING_IDENTITY\")"
fi
