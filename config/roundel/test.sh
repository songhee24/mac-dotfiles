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

# Core is the pure part (decision 1): it must build and be tested without AppKit.
if grep -En '^[[:space:]]*(@testable[[:space:]]+)?import[[:space:]]+(AppKit|Cocoa)' "$ROUNDEL_DIR"/Sources/Core/*.swift; then
    echo "FAIL: Sources/Core must not import AppKit (the lines above)" >&2
    exit 1
fi

# The build stays in the temp folder: nothing lands in the repo, and nothing is deleted here.
BUILD_DIR="$(mktemp -d "${TMPDIR:-/tmp}/roundel-test.XXXXXX")"

xcrun swiftc \
    -F "$TESTING_FRAMEWORKS" -I "$TESTING_LIBS" -L "$TESTING_LIBS" \
    -Xlinker -rpath -Xlinker "$TESTING_FRAMEWORKS" -Xlinker -rpath -Xlinker "$TESTING_LIBS" \
    -plugin-path "$TESTING_MACROS" \
    -o "$BUILD_DIR/roundel-tests" \
    "$ROUNDEL_DIR"/Sources/Core/*.swift "$ROUNDEL_DIR"/Tests/*.swift

"$BUILD_DIR/roundel-tests"
