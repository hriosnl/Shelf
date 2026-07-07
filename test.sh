#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
APP="/Applications/Shelf.app/Contents/MacOS/Shelf"
CTL="$ROOT/build/shelfctl"
STATUS_FILE="$(mktemp -t shelf-status)"
TEST_DIR="/tmp/shelf-test"

mkdir -p "$TEST_DIR"
echo "note content" > "$TEST_DIR/note.txt"
echo "sample" > "$TEST_DIR/sample.mov"
echo "third" > "$TEST_DIR/third.txt"

if [[ ! -x "$CTL" ]]; then
  swiftc -o "$CTL" "$ROOT/shelfctl.swift"
fi
if [[ ! -x "$ROOT/build/windowcount" ]]; then
  swiftc -o "$ROOT/build/windowcount" "$ROOT/windowcount.swift"
fi

send() {
  "$CTL" "$@"
}

item_count() {
  python3 -c 'import json,sys; print(json.load(sys.stdin).get("itemCount", 0))' < "$1"
}

has_item() {
  python3 -c 'import json,sys; name=sys.argv[1]; items=json.load(sys.stdin).get("items", []); print(any(i.get("name")==name for i in items))' "$1" < "$2"
}

transfer_mode() {
  python3 -c 'import json,sys; print(json.load(sys.stdin).get("transferMode", ""))' < "$1"
}

echo "== Shelf integration test =="

if ! pgrep -f "$APP" >/dev/null; then
  open "/Applications/Shelf.app"
  sleep 1.5
fi

# show/hide
send hide
sleep 0.3
send show
sleep 0.6
send status > "$STATUS_FILE"
panel_visible="$(python3 -c 'import json,sys; print(json.load(sys.stdin).get("panelVisible", False))' < "$STATUS_FILE")"
send hide
sleep 0.3
send status > "${STATUS_FILE}.after_hide"
panel_hidden="$(python3 -c 'import json,sys; print(json.load(sys.stdin).get("panelVisible", True))' < "${STATUS_FILE}.after_hide")"

if [[ "$panel_visible" == "True" && "$panel_hidden" == "False" ]]; then
  echo "PASS: shelf show/hide"
else
  echo "FAIL: shelf show/hide (visible=$panel_visible hidden=$panel_hidden)"
  exit 1
fi

# add multiple files
send clear
send add "$TEST_DIR/note.txt" "$TEST_DIR/sample.mov" "$TEST_DIR/third.txt"
sleep 0.5
send status > "$STATUS_FILE"

if [[ "$(item_count "$STATUS_FILE")" == "3" ]] \
   && [[ "$(has_item note.txt "$STATUS_FILE")" == "True" ]] \
   && [[ "$(has_item sample.mov "$STATUS_FILE")" == "True" ]] \
   && [[ "$(has_item third.txt "$STATUS_FILE")" == "True" ]]; then
  echo "PASS: add multiple files"
else
  echo "FAIL: add multiple files"
  cat "$STATUS_FILE"
  exit 1
fi

# remove single item via controller API (simulates X button backend)
send remove "$TEST_DIR/sample.mov"
sleep 0.4
send status > "$STATUS_FILE"

if [[ "$(item_count "$STATUS_FILE")" == "2" ]] \
   && [[ "$(has_item note.txt "$STATUS_FILE")" == "True" ]] \
   && [[ "$(has_item sample.mov "$STATUS_FILE")" == "False" ]] \
   && [[ "$(has_item third.txt "$STATUS_FILE")" == "True" ]]; then
  echo "PASS: remove single item"
else
  echo "FAIL: remove single item"
  cat "$STATUS_FILE"
  exit 1
fi

# transfer mode
send setMode copy
sleep 0.3
send status > "$STATUS_FILE"
if [[ "$(transfer_mode "$STATUS_FILE")" == "copy" ]]; then
  echo "PASS: set transfer mode to copy"
else
  echo "FAIL: set transfer mode to copy"
  cat "$STATUS_FILE"
  exit 1
fi

send setMode move
sleep 0.3
send status > "$STATUS_FILE"
if [[ "$(transfer_mode "$STATUS_FILE")" == "move" ]]; then
  echo "PASS: set transfer mode to move"
else
  echo "FAIL: set transfer mode to move"
  cat "$STATUS_FILE"
  exit 1
fi

send clear
echo "PASS: all automated tests"