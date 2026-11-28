#!/usr/bin/env bash
# Tests for clip-bridge (2026-11-28). The exit code is the result: 0 = every case passed.
#   bash config/clip-bridge/test.sh
# The real clipboard is never read or written: clip-bridge and the helper below both work on a private named
# pasteboard (CLIP_BRIDGE_PASTEBOARD), unique per run, with a temp cache and a temp screenshot folder.
# Nothing is deleted at the end: the temp folder sits under $TMPDIR, which macOS empties by itself.
set -uo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
WORK=$(mktemp -d "${TMPDIR:-/tmp}/clip-bridge-test.XXXXXX")
CACHE="$WORK/cache"
SHOTS="$WORK/screenshots"
PASTEBOARD="clip-bridge-test-$$-$(date +%s)"
BRIDGE="$WORK/clip-bridge"
PB="$WORK/pb"
BRIDGE_PID=""
FAILED=0
mkdir -p "$SHOTS"

pass() { printf '  ok    %s\n' "$1"; }
fail() { printf '  FAIL  %s\n' "$1"; FAILED=$((FAILED + 1)); }
check() { # check "<name>" <command...>: the command's exit code decides
  local name=$1; shift
  if "$@"; then pass "$name"; else fail "$name"; fi
}

start_bridge() {
  local starts=$(( $(grep -c ' start: ' "$WORK/clip-bridge.log" 2> /dev/null) + 1 ))
  CLIP_BRIDGE_PASTEBOARD="$PASTEBOARD" CLIP_BRIDGE_CACHE="$CACHE" CLIP_BRIDGE_SCREENSHOTS="$SHOTS" CLIP_BRIDGE_RING=3 \
    "$BRIDGE" >> "$WORK/clip-bridge.log" 2>&1 &
  BRIDGE_PID=$!
  # Ready = its "start:" line is in the log (written after it has read the starting changeCount). Capped at 3 s.
  local tries=0
  while [ "$(grep -c ' start: ' "$WORK/clip-bridge.log" 2> /dev/null)" != "$starts" ] && [ $tries -lt 30 ]; do
    sleep 0.1; tries=$((tries + 1))
  done
}
stop_bridge() { [ -n "$BRIDGE_PID" ] && kill "$BRIDGE_PID" 2> /dev/null; wait "$BRIDGE_PID" 2> /dev/null; BRIDGE_PID=""; }
finish() { stop_bridge; [ -x "$PB" ] && "$PB" release "$PASTEBOARD"; }
trap finish EXIT

# --- The helper: sets and reads the private pasteboard -----------------------------------------------------------
cat > "$WORK/pb.swift" <<'EOF'
import AppKit

// pb put <pasteboard> <type>=<kind>:<value> ...   kinds: tiff:<side px>, png:<side px>, jpeg:<side px>, str:<text>,
//                                                  none: (the type is declared, but its data never comes; pb then
//                                                  stays alive for 3 s, because a promise dies with its program)
// pb types|string|count|release <pasteboard>      pb data <pasteboard> <type> <out file>
func picture(side: Int, as fileType: NSBitmapImageRep.FileType) -> Data {
  let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8,
                             samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                             bytesPerRow: 0, bitsPerPixel: 0)!
  memset(rep.bitmapData!, 0x80, rep.bytesPerRow * side)
  return rep.representation(using: fileType, properties: [:])!
}

/// Promises a type and never delivers: what a reader sees when an app's lazy data does not arrive.
final class NoData: NSObject, NSPasteboardItemDataProvider {
  func pasteboard(_ pasteboard: NSPasteboard?, item: NSPasteboardItem, provideDataForType type: NSPasteboard.PasteboardType) {}
}
let noData = NoData()

let arguments = CommandLine.arguments
let pasteboard = NSPasteboard(name: NSPasteboard.Name(arguments[2]))
switch arguments[1] {
case "put":
  let item = NSPasteboardItem()
  for spec in arguments.dropFirst(3) {
    let type = NSPasteboard.PasteboardType(String(spec.prefix(while: { $0 != "=" })))
    let source = spec.drop(while: { $0 != "=" }).dropFirst()
    let value = String(source.drop(while: { $0 != ":" }).dropFirst())
    switch source.prefix(while: { $0 != ":" }) {
    case "tiff": item.setData(picture(side: Int(value)!, as: .tiff), forType: type)
    case "png": item.setData(picture(side: Int(value)!, as: .png), forType: type)
    case "jpeg": item.setData(picture(side: Int(value)!, as: .jpeg), forType: type)
    case "none": item.setDataProvider(noData, forTypes: [type])
    case "str": item.setData(Data(value.utf8), forType: type)
    default: fatalError("unknown kind in \(spec)")
    }
  }
  pasteboard.clearContents()
  guard pasteboard.writeObjects([item]) else { fatalError("could not write the pasteboard") }
  if arguments.contains(where: { $0.contains("=none:") }) { RunLoop.main.run(until: Date(timeIntervalSinceNow: 3)) }
case "types": print((pasteboard.types ?? []).map(\.rawValue).joined(separator: "\n"))
case "string": print(pasteboard.string(forType: .string) ?? "")
case "count": print(pasteboard.changeCount)
case "data":
  guard let data = pasteboard.data(forType: NSPasteboard.PasteboardType(arguments[3])) else { exit(1) }
  try! data.write(to: URL(fileURLWithPath: arguments[4]))
case "release": pasteboard.releaseGlobally()
default: fatalError("unknown command \(arguments[1])")
}
EOF

# --- Assertions --------------------------------------------------------------------------------------------------
has_type() { "$PB" types "$PASTEBOARD" | grep -qxF "$1"; }
is_png() { [ "$(head -c 8 "$1" | xxd -p)" = "89504e470d0a1a0a" ]; }
ring_files() { find "$CACHE" -name 'clip-*.png' 2> /dev/null | wc -l | tr -d ' '; }
path_text_is() { # waits up to 2 s for the clipboard text to become this path
  local tries=0
  while [ $tries -lt 20 ]; do
    [ "$("$PB" string "$PASTEBOARD")" = "$1" ] && return 0
    sleep 0.1; tries=$((tries + 1))
  done
  return 1
}
stays_untouched() { # 1 s = three clipboard polls: no new write to the clipboard and no new ring file
  local count files
  count=$("$PB" count "$PASTEBOARD"); files=$(ring_files)
  sleep 1
  [ "$("$PB" count "$PASTEBOARD")" = "$count" ] && [ "$(ring_files)" = "$files" ]
}

# --- Build -------------------------------------------------------------------------------------------------------
echo "Build (into $WORK)"
xcrun swiftc -O "$WORK/pb.swift" -o "$PB" || { echo "FAIL: the test helper did not compile"; exit 1; }
xcrun swiftc -O "$HERE/clip-bridge.swift" -o "$BRIDGE" || { echo "FAIL: clip-bridge.swift did not compile"; exit 1; }

# A screenshot that is already in the folder at start is old: it must never reach the clipboard.
"$PB" put "$PASTEBOARD" public.utf8-plain-text=str:before-start
cp "$PB" "$SHOTS/Screenshot 2026-01-01 at 09.00.00.png"
start_bridge

echo "Job A: a picture gets a file path"
check "at start: the clipboard and the old screenshot are left alone" stays_untouched

"$PB" put "$PASTEBOARD" public.tiff=tiff:8 com.trolltech.anymime.application--x-qt-image=str:qt
"$PB" data "$PASTEBOARD" public.tiff "$WORK/original.tiff"
check "TIFF-only picture: the text is the first ring file's path" path_text_is "$CACHE/clip-01.png"
check "TIFF-only picture: the ring file is a PNG" is_png "$CACHE/clip-01.png"
check "TIFF-only picture: public.png was added" has_type public.png
"$PB" data "$PASTEBOARD" public.tiff "$WORK/kept.tiff"
check "TIFF-only picture: the TIFF is kept, byte for byte" cmp -s "$WORK/original.tiff" "$WORK/kept.tiff"
check "TIFF-only picture: the app's own type is kept" has_type com.trolltech.anymime.application--x-qt-image
check "one copy writes one file, and our own write starts no loop" stays_untouched
check "one copy writes one file: the ring holds exactly 1" [ "$(ring_files)" = 1 ]

"$PB" put "$PASTEBOARD" public.png=png:9
"$PB" data "$PASTEBOARD" public.png "$WORK/original.png"
check "PNG picture: the text is the second ring file's path" path_text_is "$CACHE/clip-02.png"
check "PNG picture: the ring file is the same PNG, byte for byte" cmp -s "$WORK/original.png" "$CACHE/clip-02.png"

"$PB" put "$PASTEBOARD" public.jpeg=jpeg:12
check "JPEG-only picture: the text is the third ring file's path" path_text_is "$CACHE/clip-03.png"
check "JPEG-only picture: the ring file is a PNG" is_png "$CACHE/clip-03.png"
check "JPEG-only picture: the JPEG is kept" has_type public.jpeg

echo "A picture with rich text only (a browser's Copy Image) also gets the path; the ring of 3 wraps"
"$PB" put "$PASTEBOARD" public.png=png:10 public.html=str:'<img src="https://example.com/a.png">'
"$PB" data "$PASTEBOARD" public.png "$WORK/fourth.png"
check "picture + HTML, the 4th picture: its path is clip-01.png again" path_text_is "$CACHE/clip-01.png"
check "picture + HTML: clip-01.png now holds the 4th picture" cmp -s "$WORK/fourth.png" "$CACHE/clip-01.png"
check "picture + HTML: the HTML is kept" has_type public.html
check "ring of 3 wraps: still 3 files" [ "$(ring_files)" = 3 ]

echo "Left alone on purpose"
"$PB" put "$PASTEBOARD" public.utf8-plain-text=str:hello
check "text only" stays_untouched
check "text only: the text is still the text" [ "$("$PB" string "$PASTEBOARD")" = hello ]
"$PB" put "$PASTEBOARD" public.tiff=tiff:8 org.nspasteboard.ConcealedType=str:
check "picture with the concealed (password manager) marker" stays_untouched
"$PB" put "$PASTEBOARD" public.tiff=tiff:8 org.nspasteboard.TransientType=str:
check "picture with the transient marker" stays_untouched
"$PB" put "$PASTEBOARD" public.tiff=tiff:8 org.nspasteboard.AutoGeneratedType=str:
check "picture with the auto-generated marker" stays_untouched
"$PB" put "$PASTEBOARD" public.png=png:8 public.utf8-plain-text=str:caption
check "picture + plain text" stays_untouched
check "picture + plain text: the text is still the caption" [ "$("$PB" string "$PASTEBOARD")" = caption ]
"$PB" put "$PASTEBOARD" public.png=png:8 public.utf16-plain-text=str:caption
check "picture + UTF-16 plain text" stays_untouched
"$PB" put "$PASTEBOARD" public.png=png:8 com.apple.is-remote-clipboard=str:
check "picture from another device (Universal Clipboard marker)" stays_untouched
"$PB" put "$PASTEBOARD" public.png=png:8 com.example.promised=none: &
PROMISE_PID=$!
sleep 0.2 # the helper has put its copy on the pasteboard
check "picture with a type whose data never comes: nothing is rewritten" stays_untouched
check "picture with a type whose data never comes: the type is still there" has_type com.example.promised
check "picture with a type whose data never comes: no path was added" [ -z "$("$PB" string "$PASTEBOARD")" ]
wait "$PROMISE_PID"
"$PB" put "$PASTEBOARD" public.png=png:8 public.file-url=str:file:///tmp/some-picture.png
check "picture + file URL (a Finder copy)" stays_untouched

echo "Job B: a new screenshot goes on the clipboard"
"$PB" put "$PASTEBOARD" public.utf8-plain-text=str:before-recording
cp "$PB" "$SHOTS/Screenshot 2026-11-28 at 10.00.00.mov"
check "a screen recording (.mov) is ignored" stays_untouched
cp "$WORK/original.png" "$SHOTS/Screenshot 2026-11-28 at 10.00.01.png"
check "new screenshot: the text is the next ring file's path" path_text_is "$CACHE/clip-02.png"
check "new screenshot: the clipboard holds a PNG" has_type public.png
check "new screenshot: the ring file is the screenshot, byte for byte" cmp -s "$WORK/original.png" "$CACHE/clip-02.png"
check "new screenshot: taken once, not again on later polls" stays_untouched

echo "After a restart"
stop_bridge
# The screenshot folder does not exist yet at this start (macOS creates it with the first screenshot).
SHOTS="$WORK/screenshots-made-later"
start_bridge
"$PB" put "$PASTEBOARD" public.png=png:13
"$PB" data "$PASTEBOARD" public.png "$WORK/after-restart.png"
check "the ring goes on after its newest file (clip-02 -> clip-03)" path_text_is "$CACHE/clip-03.png"
check "the ring: clip-03.png now holds the new picture" cmp -s "$WORK/after-restart.png" "$CACHE/clip-03.png"
mkdir -p "$SHOTS"
cp "$WORK/original.png" "$SHOTS/Screenshot 2026-01-01 at 09.00.00.png"
touch -t 202601010900 "$SHOTS/Screenshot 2026-01-01 at 09.00.00.png" # an earlier modified date moves the created date back too
check "folder missing at start: an old screenshot that shows up later is left alone" stays_untouched
cp "$WORK/fourth.png" "$SHOTS/Screenshot 2026-11-28 at 11.00.00.png"
check "folder missing at start: a new screenshot is still taken" path_text_is "$CACHE/clip-01.png"
check "folder missing at start: the ring file is the new screenshot" cmp -s "$WORK/fourth.png" "$CACHE/clip-01.png"

if [ "$FAILED" -eq 0 ]; then echo "PASS: every case"; else echo "FAIL: $FAILED case(s) - log: $WORK/clip-bridge.log"; fi
exit "$FAILED"
