# Boards

Design, not built. The user asked for Excalidraw and tldraw files and "our own infinite and/or finite canvas". A format of our own is optional for now, so the app edits `.excalidraw` files and JSON Canvas (`.canvas`)
in place. Collaboration isn't planned, but every change is data, so it could be sent elsewhere later.

`lua/boards` reads and writes both formats today, without a view (see [notes](notes.md)).

## What it comes down to

- **A canvas is finite if its plane has a size.** A picture that is drawn on is a board with a size and a picture at the bottom. An `.excalidraw` or `.canvas` file is a board without one.
- **There's one model (`Board`), one painter and one set of tools.** What differs is saving: a picture gets the drawing burned in, a board file keeps the objects.
- **A file on a board is a window whose surroundings are the board** instead of the desktop.

## The model has to change first

| Now | Problem | Then |
|---|---|---|
| An Edit names a thing by its Lua table | it can't be stored or sent, and after a change all things are new tables, so the selection is lost | things and lines have an `id`, and edits name that |
| Each change rewrites the text and reads it again | 5,000 elements: 243 ms and 145 MB per change; 20,000: 0.9 s and 580 MB (measured) | an edit makes a new Board that shares all other things; the text is only written when saving |
| Each format has its own rules for what an edit does, such as lines that follow | done twice, and the picture tools would be the third | `board.lua` applies edits; a format only reads, and writes the things that differ |
| Things and lines are two lists | what is in front is lost | one order |
| A line has only its ends; no fill, line width, opacity or text size | drawing needs them | added. An edit can set them, change the order, and reshape lines and strokes |

- **Edits:** add, remove, set (place, text, style, points), order. Each has an inverse, so undo is an edit as well, and unsaved edits are kept across a restart as the picture edits are.
- **Saving** reads the places in the text once more and changes only the bytes of things that differ, as now.
- **If another program changed the file,** the unsaved edits are applied to the new content. Those that no longer fit are named.
- **`holds`** says what a format can contain. JSON Canvas has no shapes, strokes or rotation, so those tools aren't offered there.

## The view

The Way `board` (`lua/everything/ways/board.lua`) shows a `Plane`, so the wheel (Ctrl+wheel zooms), zoom keys and pinching work as in pictures. Only dragging differs, since on a board it selects.

- **No edge:** the plane is as large as everything on it, plus one screen on each side. When it grows to the left or top, the position moves along, so nothing jumps. It doesn't shrink during a drag. With a size, it has that size.
- **Select:** click; Shift+click for several; dragging from empty space selects an area; Ctrl+A. Panning is Space+drag, the middle button or the wheel.
- **Change:** drag to move, handles at the edges to resize and one above to turn. Double-click or Enter types into it, in place. Delete, copy, paste and duplicate; arrow keys move.
- **Lines** hold on to things and follow them. Dragging an end onto a thing attaches it.
- **Saving** only when the person saves, as with pictures.

**Drawing.** `drawings/tools.lua` keeps its tools, options and keys, but makes board edits instead of its own Shapes. `drawings/drawing.lua` is replaced by the board model; what is stored for pictures today is still read. Pictures thereby get
resizing, turning, lines that attach, and selecting several.

**A picture and a board as two views of one thing:** possible in one direction without loss. "Save as Excalidraw drawing" makes a board from a picture and what is drawn on it, with the picture embedded. The other direction, "Save as picture", flattens the board.

**Large boards.** Only things in the visible area are drawn. Finding them by going through all of them takes 0.07 ms for 20,000 (measured), so there is no index. The drawing over a plane gets the visible area, which it doesn't today, neither in windows nor in the page.

## Files and addresses on a board

**A file is opened by the same code as in a window** (`thing_window.open`), with a *presentation* that puts it on the board. `everything/presentation.lua` is already the boundary for this: the desktop has one, the page another. Actions, editing, undo,
unsaved changes and the marking menu then work without a second implementation.

| Shared with windows on the desktop | Not shared |
|---|---|
| choosing the Way, the view, its state (`out()`), its look, actions, controls | who decides on the place: the compositor, or the board file |
| "this thing, here, this large, in this state" | the desktop has no zoom, and places don't belong to a file |

In the page, windows are already elements at places in one surface (`in_page/desk.lua`), which is a board that can't be panned.

**Entering it.** A click selects the file, and the wheel still moves the board, so that nothing traps the pointer. A double-click or Enter goes into it: the wheel scrolls its text, dragging turns its model. Escape or a click outside leaves it.

**What it costs.** Text is cheap, but each film is an FFmpeg process, and each model is geometry in memory and frames to draw. So:

| State | When | Shows |
|---|---|---|
| live | visible, and at least 96 pixels wide and high | the view; films are paused until played |
| small | too small, too many, or not visible | the preview that folders show, or its last frame |

At most 12 are live, of these 2 films and 2 models, closest to the middle first. These are starting values, to be measured. A file that leaves the visible area is closed after 30 seconds and later continues where it was. One that is being edited, has unsaved
changes or is playing sound stays open. A file that can't be found shows its name and why.

- **Zooming** scales the text of a live file instead of wrapping it differently.
- **Turned files** show the preview, since live views can't be turned.
- **Web addresses** are a card with the address, and a click opens the browser. Nothing is loaded by itself, as that would tell the site.
- **A board on a board** shows its preview, one level deep.
- **Paths** in JSON Canvas start at the vault, the closest folder above with `.obsidian`; without one, at the folder of the board.

**What the UI needs:** a plane that can hold elements at places, not only marks; also for the field one types into. In a window that is a nested `ui.shown`; in the page, a nested `show()`. There, listeners look for the closest `<figure>` from the outermost
element, so they'd handle an event twice. Each has to ignore what belongs to a nested one.

## Excalidraw

Kept byte for byte, but not shown as Excalidraw does:

| In the file | What we do |
|---|---|
| hand-drawn look (`roughness`, `seed`), hatching, dashes | clean lines and plain fills. Drawing the same wobble means porting rough.js; possible later |
| fonts | our font at their size, so text can be wider than its box there |
| arrow bindings (`fixedPoint`, `mode`) | the end moves along with the thing. New arrows are written the old way (`focus`, `gap`), which Excalidraw converts when loading (checked in its `restore.ts`) |
| elbow arrows | the end and the corner next to it move, so it stays right-angled; no new route |
| frames | groups. Moving one moves what's in it |
| `groupIds` | selected and moved together |
| pressure of a pen, cropped or mirrored pictures, `link`, `customData`, `locked` | pressure isn't drawn; crops, mirroring and locking are respected; a link can be opened |
| sticky notes (new) | read as a rectangle with text; today they're "unknown" |

- **Embedded files:** pictures are in the file as `data:` URLs, so adding one adds a third to its size. A file of another type can't be embedded: it becomes a rectangle with its name and a link to it.
- **Libraries** (`.excalidrawlib`) are lists of elements. Not planned; a reader could offer them for pasting.
- **Unknown types:** Excalidraw drops them on loading, so we never write any.
- Drawings inside Markdown (Obsidian's plugin), PNG and SVG aren't read.

## tldraw

Not built. A `.tldr` file is JSON with `tldrawFileFormatVersion`, a `schema` and a flat list of `records` (checked in its `file.ts`). A reader would need:

- pages, of which we'd show one at a time; shapes with a parent, whose position is relative to it; bindings and assets as records of their own;
- its text (nested JSON) and its strokes (base64 of 16-bit differences, checked in `TLDrawShape.ts`);
- **versions:** each record type has a version, and tldraw migrates old files when loading. We'd read the versions we know, edit only the newest of them, and show others read-only. This is the largest part of the work, and it continues with each tldraw release.

Reading it to view or convert to Excalidraw is worthwhile before editing it in place.

## Related ideas, not ordered

- **Metadata and filtering:** Excalidraw has `customData` for each element, and JSON Canvas keeps extra fields in our writer. A `properties` field and one more thing to set is enough, and the search can filter by it like by any property.
- **Kanban** groups things by a property and has no free positions, so it's a layout of a search, not a board. A board can contain one like any other file.
- **Saved window arrangements** are the same record as a file on a board: thing, place, size, state. They need no plane, and a place refers to a screen. Loading and saving can be built on their own.

## Stages

Each ends with check/all and a trial in windows and in the page.

1. **Model:** ids, edits as data, one place for the rules, writing only differences, the missing properties.
2. **Viewing:** the Way, the plane without an edge, the painter, only what's visible, files as previews. The readers have to compile to JavaScript for the page, which they never had to.
3. **Editing:** selecting, moving, resizing, turning, typing, lines, undo, saving; the drawing tools for boards and pictures.
4. **Live files,** first one text to see whether the presentation boundary holds, then models and films, then the limits by measuring.
5. **Converting** between pictures with drawings and boards.

Risk: stage 4 depends on `thing_window.lua` working without a window of its own. If it doesn't, the part that opens and holds a view is split from the part with the window; the design stays the same.
