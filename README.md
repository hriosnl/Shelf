# Shelf

A lightweight macOS menu bar app that gives you a floating shelf for staging files and folders before you move or copy them elsewhere.

Inspired by [Dropover](https://dropoverapp.com/) — a handy drag-and-drop holding area for the Mac. Shelf is a personal, open-source take on that idea: summon a small panel near your cursor, drop files in, then drag them all out together.

## Features

- **Toggle the shelf** with **Ctrl+Option+S** or from the menu bar
- **Shake to Summon** while dragging files in Finder. Shelf remembers your choice across launches.
- **Shake Sensitivity** sets how far you need to move. Choose High for smaller shakes, Medium for the default, or Low if Shelf opens too easily.
- **Launch at Login** starts Shelf quietly in the menu bar. Turn it on from the Shelf menu. The checkmark follows macOS System Settings.
- The menu bar icon shows the **staged item count** whenever the shelf is nonempty.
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

Run the full suite with the command below. It builds a disposable AppKit host and a matching `shelfctl`, opens a temporary panel and uses isolated files and preferences. It leaves the installed app and its staged items alone.

```bash
./test.sh
```

For automation outside the tests, use the `build/shelfctl` built alongside the running app. Each invocation waits up to four seconds for its own reply. A timeout exits with an error. Check status before repeating a command that may already have started.

## Usage

1. Open Shelf from `/Applications` (or run the built app).
2. Press **Ctrl+Option+S** or shake files while dragging in Finder.
3. Drop files onto the shelf, or add them while dragging elsewhere.
4. Choose **Copy** or **Move**, then drag items out to your destination.
5. Each card shows its file or folder name below the thumbnail. Long names shorten in the middle. Hover over the card to see the full name.

### Auto-Clear Shelf (2 min)

By default, hiding the shelf for two minutes clears its staged items. Sleep counts. Reopening cancels the countdown. When a drag or share finishes, a hidden shelf gets a fresh two minutes.

**Save any temporary web images you want to keep before hiding the shelf.** Auto-Clear deletes temporary images Shelf created from image data. Your original files and folders stay where they are.

Turn off Auto-Clear in the menu bar to cancel the countdown. Shelf remembers this setting. Turning it back on gives a hidden, idle shelf another two minutes.

## Permissions

- With Shake to Summon enabled, Shelf checks Accessibility permission when you first open the panel with the shortcut or menu. Enabling Shake to Summon also checks permission. Shelf skips the prompt at login.

## Project layout

- `Shelf/` — Swift source
- `build.sh` — build and install script
- `test.sh` and `Tests/` — isolated cleanup, drag, staging and automation checks
- `shelfctl.swift` — test/automation bridge

## License

Personal project. Use and modify as you like.

## Acknowledgements

[Dropover](https://dropoverapp.com/) by Damien Cavanagh — the inspiration for this staging-shelf workflow on macOS.
