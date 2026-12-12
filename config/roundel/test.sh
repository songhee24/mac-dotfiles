#!/bin/bash
# Roundel's test gate: builds Sources/Core + Tests into one program and runs it, then builds Roundel.app with
# build.sh and checks the bundle (2026-12-12, S3). The app is never started here. Since S5's review (2026-12-12) it
# also typechecks the look-check renderer, tools/render-wheel. Since S8 (2026-12-12) it also runs install-app.sh,
# the step install.sh builds and swaps Roundel.app with, in its temp folder; install.sh itself is never run here.
# The exit code is the result (0 = every test and check passed). Usage: bash config/roundel/test.sh
#
# 2026-12-12: the tests use Swift Testing. The Command Line Tools ship it (XCTest they do not), but outside
# Xcode and SwiftPM nothing finds it by itself, hence the framework, library and macro-plugin paths below.
set -euo pipefail

ROUNDEL_DIR="$(cd "$(dirname "$0")" && pwd)"
CLT=/Library/Developer/CommandLineTools
TESTING_FRAMEWORKS="$CLT/Library/Developer/Frameworks"
TESTING_LIBS="$CLT/Library/Developer/usr/lib"
TESTING_MACROS="$CLT/usr/lib/swift/host/plugins/testing"

if [ ! -d "$TESTING_FRAMEWORKS/Testing.framework" ]; then
    echo "FAIL: Swift Testing is not in the Command Line Tools ($TESTING_FRAMEWORKS/Testing.framework)." >&2
    echo "      Install or update them: xcode-select --install" >&2
    exit 1
fi

# Core is the pure part (decision 1): it must build and be tested without AppKit.
# 2026-12-12 (review M1) <- the guard was `^\s*(@testable\s+)?import\s+(AppKit|Cocoa)`: it missed attributes
# (`@preconcurrency import AppKit`), access levels (`public import AppKit`) and `import class AppKit.NSView`.
# Now: any attributes, an access level, `import`, an optional kind (`class`, `struct` …), then the module name.
APPKIT_IMPORT='^[[:space:]]*(@[A-Za-z_]+(\([^)]*\))?[[:space:]]+)*((public|package|internal|fileprivate|private)[[:space:]]+)?import[[:space:]]+((typealias|struct|class|enum|protocol|let|var|func)[[:space:]]+)?(AppKit|Cocoa)([.[:space:]]|$)'

# First the guard itself is checked against Tests/guard-fixtures.txt (verdict, TAB, a Swift line).
guard_is_right=1
while IFS=$'\t' read -r verdict swift_line; do
    case "$verdict" in ''|'#'*) continue ;; esac
    if printf '%s\n' "$swift_line" | grep -Eq "$APPKIT_IMPORT"; then caught=forbidden; else caught=allowed; fi
    if [ "$caught" != "$verdict" ]; then
        echo "FAIL: the AppKit guard reads this $verdict line as $caught: $swift_line" >&2
        guard_is_right=0
    fi
done < "$ROUNDEL_DIR/Tests/guard-fixtures.txt"
if [ "$guard_is_right" -ne 1 ]; then
    echo "FAIL: the AppKit guard does not match Tests/guard-fixtures.txt (the lines above)" >&2
    exit 1
fi

if grep -En "$APPKIT_IMPORT" "$ROUNDEL_DIR"/Sources/Core/*.swift; then
    echo "FAIL: Sources/Core must not import AppKit (the lines above)" >&2
    exit 1
fi

# The build stays in the temp folder: nothing lands in the repo, and nothing is deleted here.
BUILD_DIR="$(mktemp -d "${TMPDIR:-/tmp}/roundel-test.XXXXXX")"

# 2026-12-12 (review L3): DEVELOPER_DIR pins the compiler to the Command Line Tools, so it always matches
# their Testing module, also on a Mac where xcode-select points at an Xcode.
DEVELOPER_DIR="$CLT" xcrun swiftc \
    -F "$TESTING_FRAMEWORKS" -I "$TESTING_LIBS" -L "$TESTING_LIBS" \
    -Xlinker -rpath -Xlinker "$TESTING_FRAMEWORKS" -Xlinker -rpath -Xlinker "$TESTING_LIBS" \
    -plugin-path "$TESTING_MACROS" \
    -o "$BUILD_DIR/roundel-tests" \
    "$ROUNDEL_DIR"/Sources/Core/*.swift "$ROUNDEL_DIR"/Tests/*.swift

"$BUILD_DIR/roundel-tests"

# --- tools/render-wheel (2026-12-12, S5 review LOW-2) -------------------------------------------------------------
# The look-check renderer builds the wheel's views outside the app, from its own file list. It is only typechecked
# here, never run, so a later slice that changes those views cannot break it unnoticed.
bash "$ROUNDEL_DIR/tools/render-wheel.sh" --typecheck
echo "  ok    tools/render-wheel.sh typechecks"

# --- Roundel.app (2026-12-12, S3) ---------------------------------------------------------------------------------
# build.sh builds the bundle into the temp folder; the checks read it the way macOS does. Decision 11: the bundle
# id is what macOS files the permissions under, and a bundle signed by the keychain identity keeps them across
# rebuilds, because its designated requirement names the certificate instead of this build's hash.
APP="$BUILD_DIR/Roundel.app"
SIGNING_IDENTITY="Roundel Local Signing"
bundle_failures=0
bundle_check() { # bundle_check "<name>" <command...>: the command's exit code decides
    local name=$1
    shift
    if "$@"; then
        echo "  ok    $name"
    else
        echo "  FAIL  $name"
        bundle_failures=$((bundle_failures + 1))
    fi
}

plist_value() { /usr/libexec/PlistBuddy -c "Print :$1" "$APP/Contents/Info.plist" 2> /dev/null; }
# codesign's answer is read whole before grep looks at it: `codesign … | grep -q` fails under pipefail whenever grep
# stops reading early and codesign dies of SIGPIPE. `codesign -dv` leaves out the Authority lines; -dvv has them.
signature_says() {
    local details
    details=$(codesign -dvv "$APP" 2>&1)
    grep -qxF "$1" <<< "$details"
}
requirement_names_the_certificate() {
    local requirement
    requirement=$(codesign -d -r- "$APP" 2>&1)
    grep -q 'certificate leaf = H"' <<< "$requirement"
}
# 2026-12-12 (S8): takes the bundle, so install.sh's steps below check their moved bundle the same way (← it read $APP).
second_build_is_unchanged() { # second_build_is_unchanged <app>
    local app=$1 binary_before binary_after report
    binary_before=$(shasum -a 256 < "$app/Contents/MacOS/Roundel")
    report=$(bash "$ROUNDEL_DIR/build.sh" "$app")
    binary_after=$(shasum -a 256 < "$app/Contents/MacOS/Roundel")
    [[ $report == unchanged* ]] && [ "$binary_before" = "$binary_after" ]
}

echo "Roundel.app (build.sh into $APP)"
bundle_check "build.sh builds the bundle" bash "$ROUNDEL_DIR/build.sh" "$APP"
bundle_check "the bundle id is com.mac-dotfiles.roundel" [ "$(plist_value CFBundleIdentifier)" = com.mac-dotfiles.roundel ]
# A Roundel that was not started as the LaunchAgent of this name ends at once (main.swift, decision 67).
bundle_check "install.sh's LaunchAgent has the bundle id as its label" \
    grep -qxF "ROUNDEL_LABEL=$(plist_value CFBundleIdentifier)" "$ROUNDEL_DIR/../../install.sh"
bundle_check "it is an agent app: no Dock icon, no menu bar (LSUIElement)" [ "$(plist_value LSUIElement)" = true ]
bundle_check "the program is in the bundle" [ -x "$APP/Contents/MacOS/Roundel" ]
bundle_check "the signature is valid (codesign --verify)" codesign --verify --strict "$APP"
bundle_check "the signature carries the bundle id" signature_says "Identifier=com.mac-dotfiles.roundel"
IDENTITIES="$(security find-identity -p codesigning)" # read whole, as codesign's answer above (S3 review L1)
if grep -qF "\"$SIGNING_IDENTITY\"" <<< "$IDENTITIES"; then
    bundle_check "signed by \"$SIGNING_IDENTITY\"" signature_says "Authority=$SIGNING_IDENTITY"
    bundle_check "the designated requirement names the certificate (permissions survive a rebuild)" \
        requirement_names_the_certificate
else
    bundle_check "no \"$SIGNING_IDENTITY\" in the keychain: signed ad-hoc" signature_says "Signature=adhoc"
fi
bundle_check "the source hash is in the bundle" [ -s "$APP/Contents/Resources/source-hash" ]
bundle_check "a second build.sh says unchanged and leaves the program as it was" second_build_is_unchanged "$APP"

# The ad-hoc path, which a Mac without the identity takes (a fresh one): ROUNDEL_SIGNING_IDENTITY, for test.sh only,
# names an identity that is not in the keychain.
ADHOC_APP="$BUILD_DIR/Roundel-adhoc.app"
build_without_the_identity_is_signed_adhoc() {
    local details
    ROUNDEL_SIGNING_IDENTITY="No such identity (roundel test.sh)" bash "$ROUNDEL_DIR/build.sh" "$ADHOC_APP" > /dev/null ||
        return 1
    codesign --verify --strict "$ADHOC_APP" || return 1
    details=$(codesign -dvv "$ADHOC_APP" 2>&1)
    grep -qxF "Signature=adhoc" <<< "$details"
}
bundle_check "with no signing identity in the keychain, build.sh signs ad-hoc" build_without_the_identity_is_signed_adhoc

# --- install-app.sh, install.sh's Roundel step (2026-12-12, S8; its own script since the S8 review) ---------------
# install.sh runs install-app.sh on ~/Applications/Roundel.app: `build.sh --check`, a build into Roundel.app.new only
# when the answer is no, the old bundle into a roundel-replaced temp folder, the new one into its place. These checks
# run it on a folder that stands for ~/Applications, its temp folders in $INSTALL_TMP, along every path: a first
# install, an unchanged second one, a failed build and a replace. A second install must find the bundle current and
# leave it, and its permissions, alone. (← 2026-12-12, S8 review: they took install.sh's steps by hand, build.sh into
# Roundel.app.new and a mv, while install.sh held those steps in a function.)
INSTALLED_APP="$BUILD_DIR/Applications/Roundel.app"
INSTALL_TMP="$BUILD_DIR/install-tmp"
mkdir -p "$BUILD_DIR/Applications" "$INSTALL_TMP" # install.sh makes ~/Applications first
answers() { # answers <exit code> <answer> <app>: `build.sh --check <app>` exits so and its line starts "<answer>: "
    local report status=0
    report=$(bash "$ROUNDEL_DIR/build.sh" --check "$3") || status=$?
    [ "$status" -eq "$1" ] && [[ $report == "$2: "* ]]
}
install_app() { # install_app [<build script>]: install-app.sh on $INSTALLED_APP, with build.sh or a stand-in
    ROUNDEL_BUILD_SCRIPT="${1:-$ROUNDEL_DIR/build.sh}" TMPDIR="$INSTALL_TMP" \
        bash "$ROUNDEL_DIR/install-app.sh" "$INSTALLED_APP"
}
second_install_is_unchanged() { # install-app.sh once more: it says unchanged and leaves the program as it was
    local binary_before binary_after report
    binary_before=$(shasum -a 256 < "$INSTALLED_APP/Contents/MacOS/Roundel")
    report=$(install_app)
    binary_after=$(shasum -a 256 < "$INSTALLED_APP/Contents/MacOS/Roundel")
    [[ $report == "unchanged: "* ]] && [ "$binary_before" = "$binary_after" ]
}
# A stand-in for build.sh: it answers --check as build.sh does, and every build fails.
FAILING_BUILD="$BUILD_DIR/failing-build.sh"
cat > "$FAILING_BUILD" << EOF
#!/bin/bash
if [ "\$1" = --check ]; then exec bash "$ROUNDEL_DIR/build.sh" "\$@"; fi
echo "the stand-in build failed (test.sh)"
exit 1
EOF
bundle_files() { find "$1" -type f -exec shasum -a 256 {} + | sort; } # every file of a bundle, with its hash
failed_build_leaves_the_bundle() { # install-app.sh with the stand-in: it runs the stand-in's build, exits non-zero,
    local files_before report status=0 # and every file of the installed bundle is as it was
    files_before=$(bundle_files "$INSTALLED_APP")
    report=$(install_app "$FAILING_BUILD" 2>&1) || status=$?
    [ "$status" -ne 0 ] && grep -qxF "the stand-in build failed (test.sh)" <<< "$report" &&
        [ "$(bundle_files "$INSTALLED_APP")" = "$files_before" ]
}
old_bundle_is_in_a_replaced_folder() { # the bundle a replace moved aside: the outdated one, in roundel-replaced.*
    local old
    old=$(find "$INSTALL_TMP" -maxdepth 2 -path '*/roundel-replaced.*/Roundel.app' -type d)
    [ -n "$old" ] && [ "$(cat "$old/Contents/Resources/source-hash")" = outdated ]
}

echo "install-app.sh (into $BUILD_DIR/Applications, which stands for ~/Applications)"
bundle_check "--check on a missing bundle: it needs a build" answers 1 "needs a build" "$INSTALLED_APP"
bundle_check "--check builds nothing" [ ! -e "$INSTALLED_APP" ]
bundle_check "a first install builds Roundel.app and puts it in place" install_app
bundle_check "it is current: --check says unchanged" answers 0 unchanged "$INSTALLED_APP"
bundle_check "then a second build.sh says unchanged and leaves the program as it was" \
    second_build_is_unchanged "$INSTALLED_APP"
bundle_check "and a second install says unchanged and leaves the program as it was" second_install_is_unchanged
# A broken seal with the right hash: a file added after signing, the hash file untouched.
echo "not in the seal" > "$INSTALLED_APP/Contents/Resources/added-after-signing.txt"
bundle_check "--check on a bundle with the right hash but a broken seal: it needs a build" \
    answers 1 "needs a build" "$INSTALLED_APP"
# What a change to the sources looks like to --check: the hash sealed in the bundle is not the sources' hash.
echo outdated > "$INSTALLED_APP/Contents/Resources/source-hash"
bundle_check "--check on an outdated bundle: it needs a build" answers 1 "needs a build" "$INSTALLED_APP"
bundle_check "--check leaves an outdated bundle as it was" \
    [ "$(cat "$INSTALLED_APP/Contents/Resources/source-hash")" = outdated ]
bundle_check "a failed build: install-app.sh exits with an error and leaves the installed bundle as it was" \
    failed_build_leaves_the_bundle
# What a build stopped at the keychain's password window leaves behind: <app>.new with codesign's half-written file
# (seen 2026-12-12). Built over, codesign seals that file and then removes it, so the new bundle's seal is broken.
mkdir -p "$INSTALLED_APP.new/Contents/MacOS"
cp "$INSTALLED_APP/Contents/MacOS/Roundel" "$INSTALLED_APP.new/Contents/MacOS/Roundel.cstemp"
bundle_check "a replace after an interrupted build builds a new bundle and puts it in place" install_app
bundle_check "the new bundle is current: --check says unchanged" answers 0 unchanged "$INSTALLED_APP"
bundle_check "it is not inside the old one" [ ! -e "$INSTALLED_APP/Roundel.app.new" ]
bundle_check "the old bundle went into a roundel-replaced temp folder" old_bundle_is_in_a_replaced_folder

if [ "$bundle_failures" -ne 0 ]; then
    echo "FAIL: $bundle_failures bundle check(s), bundle: $APP" >&2
    exit 1
fi
echo "PASS: the bundle"
