#!/bin/bash
# Roundel's test gate: builds Sources/Core + Tests into one program and runs it.
# The exit code is the result (0 = every test passed). Usage: bash config/roundel/test.sh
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
