# Shelf

A place to put things during a drag, and to drag them out of later. Built on December 27, 2026, except for what "Not built" names. Asked whether they want one, the user said "probably", after asking for "a clipboard 'area' i can drag files into instead of ctrl+x ctrl+v".

## As built

- **Files:** `everything/shelf.lua` has what can be done with the shelf: putting things there, taking them from it, and following files that are moved. `everything/shelf_folder.lua` lists it as a folder. Neither knows about windows, so something else could show the shelf too.
- **Keys:** "Shelf" (Ctrl+Alt+S) in every window and in the search window. "Open the shelf with a key from anywhere" in the search window asks the desktop for the same key (`"shelf"` in `desktop.global_shortcuts`), or says what to write into its configuration.
- **It opens on the current workspace.** If it's open already, it's closed and opened again there.
- **Actions:** "Put on shelf" for every thing: a file or folder as what is at its path, a copy in the history as itself, and anything else (a row of a list, a web address) as a link to its address (lists.md, "Things kept by their address"), "Remove from shelf" (Delete) and "Clear shelf", all with Undo. Pasting into the shelf works as well.
- **Without dragging:** "Cut" on the shelf and "Paste" in a folder moves, "Copy" and "Paste" copies. The design had "Move here" and "Copy here" instead; these are the usual commands for the same.
- **At most 150 items.** For more, put their folder there.

**Not built:**

- A folder in an archive, or a file above 64 MiB in one, can't be put there; the message says to extract it first. Smaller files are kept as a copy of their content.
- A temporary file above 64 MiB stays a reference, without a note about that.
- Undoing a move after a restart brings the file back, but not onto the shelf.
- If another program moves a file that was dragged to it with Shift, the file counts as gone.

## In short

- **The shelf is the part of the clipboard history that you put there yourself.** It's the same store, with one mark on the entry. It opens in a window like a folder.
- **A key opens it, also in the middle of a drag.** That works without any help from the desktop beyond a keyboard shortcut.
- **Dropping something there changes nothing on disk.** A file on the shelf is a reference to the file.
- **Dragging a file out into a folder of ours moves it,** and it leaves the shelf. Dragging it to another program copies it, and it stays.
- Nothing appears by itself when a drag starts.

## One place

The history already keeps things with all their formats, previews them, finds them, drags them out, and has them after a restart. A shelf needs exactly that. Two things are missing:

1. **The history doesn't accept drops.** It would.
2. **Entries get buried under newer copies and expire after 30 days.** An entry marked "on the shelf" doesn't expire, and has a view of its own, with only the marked ones.

Other clipboard managers call this mark "pinned". So the one mark gives both features: "Put on shelf" on any copy in the history pins it.

- **Address:** `shelf`, next to `copies`. It's a folder window with the usual views, sorting, filter and search.
- **In the history** (Ctrl+Alt+V) its entries are listed first.
- **The clipboard itself isn't touched** by dropping something on the shelf.
- **With the history off or paused, the shelf still works.** The switch is about recording what you copy; a drop is deliberate.
- **"Clear clipboard history…" leaves the shelf alone** and says so. "Clear shelf" can be undone.

## Reaching it

Things can be put there in three ways:

- **During a drag:** press the key, the shelf opens, drop. This works for drags from any program.
- **Before a drag:** open it like any other folder and leave it open.
- **Without dragging:** "Put on shelf" is an action on every thing and copy. Cut or copy on the shelf and paste in a folder. Dragging must not be the only way (WCAG 2.5.7), and a touchscreen has no key to press.

The key is a system-wide shortcut where the desktop offers them to programs (KDE, GNOME 48 and later, Hyprland, Windows). Elsewhere, for example in Sway, a shortcut of the desktop runs `bin/everything do shelf`.

| Desktop | A key during a drag |
|---|---|
| Sway 1.12 | Works. Tried: the shortcut opened a new window, and the drop arrived in it |
| Hyprland 0.57.2 | A window opened during a drag, and got the drop (tried). The line for the shortcut is accepted, but the key itself couldn't be tried with a simulated keyboard. In the source, only Escape ends a drag, and shortcuts are handled as usual |
| GNOME (Mutter 51.1) | From the source: shortcuts are handled before the drag sees the key, and only Escape ends it. Not tried |
| KDE (KWin 6.6.6) | From the source: the same. Not tried |
| Windows | Not tried. There is no reason known why `RegisterHotKey` wouldn't work |

**What was left out:**

- **Appearing whenever a drag starts.** On Wayland no program is told about a drag that starts elsewhere. Where it's possible, people complain about it (below).
- **Shaking the pointer.** It needs the pointer's position over other programs, which Wayland doesn't give.
- **A strip at the edge of the screen** that opens the shelf when something is dragged against it. It's possible, but the strip also takes the clicks on its pixels, needs our extension on GNOME, and is of no use on an edge with another screen behind it. It can be added later, off at first like "Accept drops on the desktop".
- **A target next to our own window during a drag.** Only for drags that start in our program, and these can use the key as well.

## What is on it

- **Files and folders:** the address. Several files dropped together become several entries.
- **Text, images and links from other programs:** the content in all formats, as in the history.
- **Files in temporary folders,** such as from archive managers and the document portal: a copy of the content, because the file will soon be gone. Up to the history's limit per format (64 MiB); above that, only a reference.
- **Files on encrypted or removable disks:** remembered only until the program ends, as in the history.

**If a file changes,** the shelf shows and gives the file as it is now. **If our program moves or renames it,** the entry follows. **If it's gone,** the entry stays, faded and marked "Missing", as is any link in a folder whose target is gone. Opening it says that it no longer exists. It works again when the file or its disk is back. **If another program renames or moves it,** the entry follows when the shelf is read next, if the file is found again; a move to another folder is only found once that folder is listed, and a move to another file system isn't ([kept.md](kept.md)). **If another program saves it by replacing the file,** it is still the entry's file.

**It survives a restart,** like the history.

## Dragging out

| To | What happens | The entry |
|---|---|---|
| a folder of ours | moved | leaves the shelf; Undo brings back both |
| a folder of ours, if the program it came from only allowed copying | copied | stays |
| another program | copied | stays |
| anywhere, if it's text, an image or a link | copied | stays |

- **Moving is what dragging does everywhere in our program,** and it's what cutting and pasting does. One case differs from a direct drag: files dragged from another program straight into our folder are copied unless Shift is held. From the shelf they are moved if that program allowed moving.
- **To other programs we only offer copying,** so that nothing is deleted by dragging it out, unless Shift is held when the drag starts. On Windows, dragging only copies so far, so it does here too.
- **Choosing:** hold Ctrl to copy, Shift to move, as in other file managers. Every drag of ours has this (`everything/dropping.lua`), with Alt for a link.
- **While dragging, the target says "Move" or "Copy".**

## What others do

| | Opens by | Dragging out | What people say |
|---|---|---|---|
| [Yoink](https://eternalstorms.at/yoink/mac/tips) (macOS) | every drag, or near the edge, or at the pointer | as in Finder; Option copies, Command moves; the item leaves unless locked | [TidBITS](https://tidbits.com/2017/09/05/yoink-takes-mac-drag-and-drop-to-the-next-level/): long ways on large and several screens. Also has a clipboard history |
| [Dropover](https://dropoverapp.com/) (macOS) | shaking, a key, a docked edge | not documented | [Gruber](https://daringfireball.net/linked/2026/05/15/dropover): "Appearing on every single drag is, to me, distracting"; praises shaking |
| Windows 11 drag tray | every drag, at the top | shares or moves | ["Keeps popping up"](https://windowslatest.com/2026/02/20/windows-11s-drag-tray-keeps-popping-up-normal-drag-and-drop-frustrating-desktop-users), covers targets; [being removed](https://www.digitaltrends.com/computing/windows-11-is-getting-rid-of-the-drag-tray-feature/) |
| [Path Finder](https://support.cocoatech.com/hc/en-us/articles/43505869579796-Drop-Stack-Temporary-Holding-Area-for-Files) (macOS) | always in the window | moves or copies, by modifier | |
| KDE | [kio-stash](https://github.com/KDE/kio-stash), an optional virtual folder | | [Requested for Dolphin](https://discuss.kde.org/t/dropzone-dynamic-bar-for-dolphin-in-plasma-6/48978), with references and unavailable entries marked |
| [tsumiba](https://github.com/hjosugi/tsumiba) (Linux) | on Wayland, a shortcut that the user sets up | | |

## For the user

1. **Is a shelf inside the clipboard history right,** as its pinned part? Taken: yes.
2. **Does a key suffice for opening it during a drag, or should an edge of the screen do it too?** Taken: the key. Which one is open as well; proposed is Ctrl+Alt+S, changeable.
3. **Should a file that was dragged from another program be moved when it leaves the shelf?** Taken: yes, if that program allowed it, since the shelf is meant to replace Ctrl+X and Ctrl+V.
4. **Does an entry stay after it was copied somewhere?** Taken: yes. Yoink removes it.
5. **Ctrl and Shift for copying and moving, in every drag of ours?** Taken: yes, built for every drag (program.md).

## Still to do

1. Try the key with a real keyboard on Hyprland, and on GNOME, KDE and Windows.
2. If wanted, the strip at the edge.
