# Shelf

A lightweight macOS menu bar app that gives you a floating shelf for staging files and folders before you move or copy them elsewhere.

Inspired by [Dropover](https://dropoverapp.com/) — a handy drag-and-drop holding area for the Mac. Shelf is a personal, open-source take on that idea: summon a small panel near your cursor, drop files in, then drag them all out together.

## Features

- **Toggle the shelf** with **Ctrl+Option+S** or from the menu bar
- **Shake to summon** while dragging files in Finder (requires Input Monitoring / Accessibility)
- **Stage multiple files and folders** with thumbnails
- **Drag from any item** to move the whole set together
- **Copy or Move** mode toggle
- **Per-item remove** (minus button on each card)
- **Drop files, folders, or web images** onto the shelf
- Shelf stays open after a successful Move (like Copy)

## Requirements

- macOS 13+
- Apple Silicon (arm64 build)

## Build & install

```bash
./build.sh
```

This compiles Shelf, signs it locally, and installs to `/Applications/Shelf.app`.

To test temporary image cleanup in an isolated folder without opening Shelf, run

```bash
bash Tests/cleanup.sh
```

The integration tests control the installed app, clear staged items and change the transfer mode. Run them with an empty shelf.

```bash
./test.sh
```

## Usage

1. Open Shelf from `/Applications` (or run the built app).
2. Press **Ctrl+Option+S** or shake files while dragging in Finder.
3. Drop files onto the shelf, or add them while dragging elsewhere.
4. Choose **Copy** or **Move**, then drag items out to your destination.
5. Hover a card to see the full filename in a tooltip.

## Permissions

- **Input Monitoring / Accessibility** — used for the global hotkey and shake-to-summon while dragging files.

## Project layout

- `Shelf/` — Swift source
- `build.sh` — build and install script
- `test.sh` — integration tests via `shelfctl`
- `shelfctl.swift` — test/automation bridge

## License

Personal project. Use and modify as you like.

## Acknowledgements

[Dropover](https://dropoverapp.com/) by Damien Cavanagh — the inspiration for this staging-shelf workflow on macOS.
