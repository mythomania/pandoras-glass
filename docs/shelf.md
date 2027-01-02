# Shelf

A place to put things during a drag and drag them out of later (`pdog/shelf.lua`, `pdog/shelf_folder.lua`). Asked whether they want one, the user said "probably",
after asking for "a clipboard 'area' i can drag files into instead of ctrl+x ctrl+v".

## Design

- **The shelf is the part of the clipboard history that the person put there:** the same store, with a mark on the entry, shown as a folder (`shelf`). The history
  already keeps all formats, previews, searches, drags out and survives restarts; it only lacked drops and entries that don't expire. Other clipboard managers call
  this "pinned".
- Dropping something there changes nothing on disk and doesn't touch the clipboard.
- The shelf works with the history off or paused: that switch is about recording what is copied, and a drop is deliberate.
- Dragging must not be the only way (WCAG 2.5.7), and a touchscreen has no key to press, so "Put on shelf" is an action on every thing and copy.
- Moving out of the shelf is the default because it is meant to replace Ctrl+X and Ctrl+V. So a file dragged in from another program is moved when it's dragged out
  into a folder of ours, if that program allowed moving; otherwise it's copied.
- Other programs are only offered a copy, unless Shift is held when the drag starts, so that nothing is deleted by dragging it out. On Windows drags only copy so far.
- Nothing appears by itself when a drag starts.

What the user hasn't decided is in [questions.md](questions.md), "Shelf and clipboard".

## Limits

- At most 150 items.
- Files in temporary folders are kept as a copy of their content, up to 64 MiB. A larger one stays a reference, without a note saying so.
- A folder in an archive, or a file above 64 MiB in one, can't be put there; it has to be extracted first.
- Files on encrypted or removable disks are remembered only until the program ends.
- Undoing a move after a restart brings the file back, but not onto the shelf.
- A move or rename by another program is only sometimes followed ([kept.md](kept.md)).

## Opening it during a drag

A key opens it (Ctrl+Alt+S). From other programs' drags this needs a system-wide shortcut: where the desktop offers them to programs (KDE, GNOME 48 and later,
Hyprland, Windows), the action "Enable global shortcut for the shelf" asks for one; elsewhere, such as in Sway, a shortcut of the desktop runs `bin/pdog do shelf`.

| Desktop | Key during a drag |
|---|---|
| Sway 1.12 | Tried: works, and the drop arrives |
| Hyprland 0.57.2 | A window opened during a drag got the drop (tried). The key couldn't be tried with a simulated keyboard; in the source, only Escape ends a drag |
| GNOME (Mutter 51.1), KDE (KWin 6.6.6) | Not tried. In the source, shortcuts still work during a drag, and only Escape ends it |
| Windows | Not tried |

Not tried: the key from a real keyboard on Hyprland, GNOME, KDE and Windows.

Other ways to open it that were left out:

- **Whenever a drag starts:** Wayland tells no program about a drag that starts elsewhere, and where it's possible people dislike it: [Gruber on
  Dropover](https://daringfireball.net/linked/2026/05/15/dropover) calls it distracting (and praises shaking), and Windows 11's drag tray, which did this, is [being
  removed](https://www.digitaltrends.com/computing/windows-11-is-getting-rid-of-the-drag-tray-feature/).
- **Shaking the pointer** needs the pointer's position over other programs, which Wayland doesn't give.
- **A strip at the screen's edge** is possible, but it takes the clicks on its pixels, needs our extension on GNOME, and is useless on an edge with another screen
  behind it. It could be added later, off by default.
