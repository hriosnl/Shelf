#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work="$(mktemp -d "${TMPDIR:-/tmp}/shelf-app.XXXXXX")"
trap 'rm -rf "$work"' EXIT
sources=()
for source in Shelf/*.swift; do
  if [[ "$source" != Shelf/main.swift ]]; then sources+=("$source"); fi
done
swiftc -target arm64-apple-macos13.0 "${sources[@]}" Tests/app/main.swift -o "$work/ShelfTests"
TMPDIR="$work/" "$work/ShelfTests" "$work"
swiftc -o "$work/shelfctl" shelfctl.swift Shelf/Automation.swift Shelf/ShelfSettings.swift
export SHELF_AUTOMATION_DIR="$work/commands"
TMPDIR="$work/" python3 Tests/automation.py "$work"
