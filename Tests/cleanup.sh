#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
work="$(mktemp -d "${TMPDIR:-/tmp}/shelf-cleanup.XXXXXX")"
trap 'rm -rf "$work"' EXIT
swiftc -target arm64-apple-macos13.0 Shelf/TempFileStore.swift Shelf/ShelfItem.swift Tests/main.swift -o "$work/check"
TMPDIR="$work/" "$work/check" "$work"
