# Shelf expiration

**Auto-Clear Shelf (2 min)** is a menu bar toggle. It defaults to on, remembers the user's choice across launches and uses a fixed two-minute interval.

Turning it off immediately cancels any countdown. Turning it back on starts a fresh countdown if the shelf is hidden, nonempty and idle.

## When the shelf expires

- With Auto-Clear enabled, hiding a nonempty, idle shelf starts the countdown. Close, Escape, the keyboard shortcut and the menu bar toggle follow the same rule.
- Showing the shelf cancels the countdown. The next hide starts a full two minutes.
- A drag or share cancels the countdown. Once all dragging and sharing ends, start a fresh two minutes if Auto-Clear is enabled and the shelf is still hidden and nonempty.
- Sleep counts toward an active countdown. If the deadline passes during sleep, clear on wake only if Auto-Clear is still enabled and the shelf is still hidden and idle.

## What gets cleared

Remove all staged items from the shelf. Leave user-supplied files and folders untouched, regardless of transfer mode. As with Clear Shelf, delete only temporary images that Shelf still owns. A replacement file at the same path must survive.

A temporary image may be the user's only copy. If the user wants to keep it, they must save it elsewhere before expiration.

## Examples

- Hide for 90 seconds, reopen and hide again. After another 30 seconds the items are still staged. They expire after 90 more seconds if the shelf stays hidden and idle.
- Start sharing from the menu bar five seconds before expiration. Even if sharing takes a minute, the items stay staged for two full minutes after sharing ends while the shelf remains hidden.
- Disable Auto-Clear just before expiration. Leave the shelf hidden for ten minutes, then re-enable it. The staged items remain for another two minutes.
- Stage a PDF and a temporary image, hide the shelf and sleep for an hour. On wake the shelf is empty, the PDF remains at its original location and Shelf has removed its temporary image.
