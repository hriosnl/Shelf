# Launch at Login

**Launch at Login** is off by default. Only enable it when the user opts in.

When enabled, Shelf starts quietly at login with the panel hidden. Shelf must not request permissions during login.

The checkmark reflects the current macOS login item status. If the user disables Shelf in System Settings, the next time they open the menu the checkmark is gone. Relaunching Shelf must never silently re-enable it.

## Shared menu layout

Keep all controls in the existing menu bar menu. These features add no settings window or notifications. The checkmarks below show the defaults.

```text
  Toggle Shelf
────────────────────────────
✓ Shake to Summon
✓ Auto-Clear Shelf (2 min)
  Launch at Login
  Transfer Mode            ›
────────────────────────────
  Clear Shelf
  Share Shelf…
────────────────────────────
  Quit Shelf
```
