#!/bin/bash
# Draws the native wheel into a PNG without starting Roundel or opening a window (2026-12-12, S5): the look check
# against the prototype. tools/render-wheel/main.swift builds his sample windows as in the prototype and has the app's
# own wheel views (Sources/App: WheelPanel's overlay, WheelView, SliceView, CentreView) draw them offscreen.
# Usage: bash config/roundel/tools/render-wheel.sh <out.png> [chosen index] [window count]
#   defaults: the second window chosen, his 12 sample windows (the prototype's opening).
#   bash config/roundel/tools/render-wheel.sh <out.png> 12 13 draws the second page.
#   (2026-12-12, S5 review MEDIUM-2 ← <out.png> was optional and defaulted into the repo; the renders stay out of it.)
# bash config/roundel/tools/render-wheel.sh --typecheck only checks that the renderer compiles: test.sh runs it, so a
# later slice that changes the wheel's views cannot break the renderer unnoticed (S5 review LOW-2).
# Nothing is deleted: the compiler writes into a temp folder, which macOS empties by itself.
set -euo pipefail

ROUNDEL_DIR="$(cd "$(dirname "$0")/.." && pwd)"
CLT=/Library/Developer/CommandLineTools
# The same compiler and language mode as build.sh; the App files are only the wheel's views (no main.swift).
SOURCES=(
    "$ROUNDEL_DIR"/Sources/Core/*.swift
    "$ROUNDEL_DIR/Sources/App/WheelDrawing.swift" "$ROUNDEL_DIR/Sources/App/WheelPanel.swift"
    "$ROUNDEL_DIR/Sources/App/WheelView.swift" "$ROUNDEL_DIR/Sources/App/SliceView.swift"
    "$ROUNDEL_DIR/Sources/App/CentreView.swift"
    "$ROUNDEL_DIR/tools/render-wheel/main.swift"
)

if [ "${1:-}" = "--typecheck" ]; then
    DEVELOPER_DIR="$CLT" xcrun swiftc -swift-version 6 -typecheck "${SOURCES[@]}"
    exit 0
fi
if [ $# -lt 1 ]; then
    echo "usage: bash config/roundel/tools/render-wheel.sh <out.png> [chosen index] [window count]" >&2
    exit 2
fi

WORK="$(mktemp -d "${TMPDIR:-/tmp}/roundel-render.XXXXXX")"
DEVELOPER_DIR="$CLT" xcrun swiftc -swift-version 6 -o "$WORK/render-wheel" "${SOURCES[@]}"
"$WORK/render-wheel" "$1" "${2:-1}" "${3:-12}"
