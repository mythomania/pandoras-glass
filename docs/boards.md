# Boards

The model and the view are built (stages 1 and 2), the rest is a design. The user asked for Excalidraw and tldraw files and "our own infinite and/or finite canvas". A format of our own is optional for now, so the app edits `.excalidraw` files and JSON Canvas (`.canvas`)
in place. Collaboration isn't planned, but every change is data, so it could be sent elsewhere later.

Both formats open as boards today, in windows and in the page, and can be changed there, or as text (Ctrl+T).

## What it comes down to

- **A canvas is finite if its plane has a size.** A picture that is drawn on is a board with a size and a picture at the bottom. An `.excalidraw` or `.canvas` file is a board without one.
- **There's one model (`Board`), one painter and one set of tools.** What differs is saving: a picture gets the drawing burned in, a board file keeps the objects.
- **A file on a board is a window whose surroundings are the board** instead of the desktop.

## The model

`lua/boards/board.lua`: a `Board` is a list of items, what is behind first. Each has an id, a place, a look, what it belongs to, and what it is (text, shape, file, line, …). Boards and edits are plain data; nothing in them refers to this process.

- **An edit says what is the case afterwards** for one item: added, removed, or another place, look, content, group or order. `change` returns the new board, the edits that undo it, and those that didn't fit. It shares all other items with the old board.
- **What goes along with a change is decided in one place,** `boards/dependent_edits.lua`, as more edits: lines follow the things they hold on to, frames take what's in them along, strokes grow with their box. So whoever gets the edits needs no rules.
- **Formats only read and write** (`excalidraw.lua`, `canvas.lua`). Writing compares the new board with the text it came from and changes only the bytes of what differs.
- **Edits as JSON** are read and written by `board_codec.lua`, which is generated from the types.
- **`holds`** says what a format can contain. JSON Canvas has no shapes, strokes or rotation, so those tools aren't offered there.
- **If another program changed the file,** the unsaved edits are applied to the new content. How many no longer fit, because their items are gone, is said.

| Elements of Excalidraw | a change, before | a change | memory, before | memory | reading | saving |
|---|---|---|---|---|---|---|
| 5,000 | 243 ms | 0.5 ms | 145 MB | 5 MB | 64 ms | 87 ms |
| 20,000 | 881 ms | 2.7 ms | 581 MB | 21 MB | 290 ms | 380 ms |

Known limits: how large a text is depends on the font, so the writer estimates it for a text in a shape or on a line. `write` takes a `pause` like `read`, so that saving can be divided too.

**Memory after saving.** LuaJIT starts collecting when its heap has doubled and returns little to the system afterwards, so the process stays about as large as the heap ever was. What counts is therefore how much garbage a step makes. Measured in the app with 20,000 items, all moved and saved, then moved and saved again: the process had 490 to 570 MB after the first save and 630 to 660 MB after the second (highest 860 MB) and kept growing; now it has 390 to 450 MB after both (highest 605 MB), with 130 to 180 MB of live data. Three causes were removed:

- The painter never freed the drawing of an item that was replaced: the drawing referred to its item, which was its key in a table with weak keys, and LuaJIT has no ephemerons. Each save reads the board again, so each one left 20,000 drawings behind.
- Writing parsed every changed element completely, with a place for each value in it: 960 MB of garbage for a file of 10 MB. `json_places.object_with` only looks for where the fields of the element itself are: 310 MB, of which 136 MB is reading the file. `Reader.change` reads the file once instead of twice.
- Between the slices of reading and writing, garbage is collected for 1 ms (`opening_boards.sliced`), which makes a save 8 % slower.

What remains: moving all 20,000 takes the process from 240 to 400 MB, and after a save the board is read again and all its drawings are made again, during which the heap reaches 400 MB.

**Memory when shown.** The readers go through a file element by element (`json_places.outline`) and keep only where each one is, not its parsed fields; writing opens the few that change. The app with a drawing of 20,000 elements (9.5 MB) takes 273 MB when all of them are drawn, instead of 730 MB. Of that, the board is about 21 MB, the places in the file and its text about 22 MB, and the display lists of all items about 37 MB.

## The view

The Way `board` (`lua/pdog/viewers/board.lua`) shows a `Plane`, so the wheel (Ctrl+wheel zooms), zoom keys and pinching work as in pictures. Dragging selects or moves. A double-click goes into a file that is live on the board, and opens another file or an address in its own window.

- **Reading** never takes the window's turn for long: 20,000 elements take 350 ms in 86 slices, the longest 4 ms (measured outside of the app). `opening_boards.lua` does it for windows. For the page, the computer reads (`reading_boards.lua`) and sends the board as JSON,
  since the readers work with positions in bytes, which JavaScript's strings don't have.
- **Drawing:** `boards/item_renderer.lua` decides what an item looks like, for both. `boards/window_renderer.lua` makes display lists of it, `page/boards/window_renderer.js` SVG elements. Each item is kept until it changes. What is new is made for at most 6 ms per drawing; the rest follows between frames, and is shown every 250 ms until all is there. Drawing all 20,000 again takes 15 ms.
- **Colors:** on a dark background, Excalidraw's colors are turned around as in its dark mode. The background color in the file lies under the whole board as a layer of its own, turned around as well. It's opaque, unless the settings say how opaque windows are (for all, for boards or for this file): then it has that opacity, over the window's own background, so that together they are a little more opaque. Without a color in the file, and in JSON Canvas, the window's own background is seen.
- **Files on it** are previews (`pdog/board_files.lua`) and follow changes on the disk; in a window, a text file on a JSON Canvas is live instead (see "Files and addresses on a board"). In the page, a board in a folder or on a board has its text as its preview.

- **No edge:** around everything on the board is as much space as that takes itself, and at least 4,000 units. Fitting it into the window goes by what is on it. When it grows to the left or top, the position moves along, so nothing jumps. During a drag the plane stays as it is.

## Changing a board

`boards/selection_tool.lua` is the tool that is always in use, in windows and pages. It gives edits to the Way, which keeps those that aren't saved, for undoing, saving and the next start.

- **Select:** click; Shift+click for several; dragging from empty space selects what is completely in the area; Ctrl+A. What is grouped is selected together. A shape without a fill is only hit at its edge, and a frame at its edge or name.
- **Pan:** the wheel, dragging with the middle button, or dragging with Space held; a finger pans from empty space. What a drag from empty space does are the bindings "select area" and "pan view". In the page the middle button is the browser's.
- **Space+drag** pans from anywhere, also from on top of an item and with a drawing tool in the hand, and selects or moves nothing. It is the pointer input `content:space+drag` of "pan view" (`pointer_bindings`), so another key or another drag command can take its place: a key in the name of a pointer input is held for it (`lua/ui/input_bindings.lua`). While a board holds the key, what the key is bound to otherwise waits: it runs when the key is let go, and not at all if a drag began meanwhile or the window lost the focus. Where nothing holds the key, such as on a film, it acts when pressed, as before. On Windows the release of a key doesn't reach the bindings yet (`lua/windows/window.lua`), so there the hold only ends when the window loses the focus.
- **Change:** drag to move, with Shift along one axis; handles to resize, with Shift in proportion; one above to turn, with Shift in steps of 15°. Several are resized together, in proportion. Double-click or Enter asks for the text at its place. Delete, Ctrl+D; arrow keys move by 1, with Shift by 10. Delete never means the file while a board is shown.
- **Lines** hold on to things and follow them. Dragging an end onto a thing attaches it. Each point of a line has a handle.
- **Frames:** what is dropped into a frame of Excalidraw belongs to it from then on, and moves with it.
- **Saving** only when the person saves, as with pictures. It reads the file, applies the edits, and writes it if it's still the one that was read. Reading and writing are divided: with 20,000 changed elements 2.5 s, mostly in slices of 4 ms, the longest 18 ms; with four changed ones 0.9 s.
- **Whether Excalidraw opens what is written hasn't been established.** One changed board was compared with a description of Excalidraw's check (`data/validate.ts`) and of its repairs (`data/restore.ts`), not with the code itself, and it wasn't opened in Excalidraw. By that description a file needs the type, a list of elements and an object as `appState`; elements of unknown types are dropped, and references to missing ones are repaired.
  To try it: in Excalidraw, draw two boxes with an arrow between them and text in one, and save it as a file. Open that file here. Move a box, duplicate it (Ctrl+D), add a rectangle, an ellipse, an arrow from one shape to another, a pen line and a text, and change the text in the box. Save (Ctrl+S; it's written into the same file), and open it in Excalidraw. Everything should be there, nothing reported as invalid, and the arrows should follow when a box is moved.
- **Text and board** can't have unsaved changes at once: one has to be saved or discarded first.
- **Moving many:** while a drag moves items, those that it only shifts stay as they are in the board and are drawn shifted, as one group for each run of them (`painting.Moved`); only lines of which one end stays are made anew at each movement. The edits are made once, at the drop. A step of more than 500 edits is written down for the next start in slices right after it; a crash in that moment loses that step, closing the window doesn't.
  Measured with 20,000 items, all selected, in a window that shows all of them, drawn on the CPU: a movement with its frame took 118 ms and takes 100 ms, where scrolling the same board by a step takes 89 ms, so what is left is drawing 20,000 items. A frame while they are only selected took 30 ms and takes 3 ms. At the drop, recording the step took 420 ms and takes 10 ms; making its 20,000 edits before that wasn't measured by itself.
- **Known limits:** a step with more than 2,000 edits can't be undone after a restart, though its result is kept. Each time the window's state is kept, all unsaved edits are written out again (`thing_window`), which takes about 130 ms for 20,000.

- **Copy, cut and paste** (Ctrl+C, Ctrl+X, Ctrl+V; `drawings/clipboard.lua`, `boards/copying.lua`), within a board, between boards and between a board and what is drawn over an image, in windows and in the page. Each is one step to undo.
  - **On the clipboard** are the selected items, with what is in selected frames, as a `Board` in JSON (`application/x-pdog-board`, written by `board_codec`), and their texts as plain text for other programs. The earlier plan was the board's own file format as text, read back by the computer for the page. It wasn't taken: an edit can only add what the model has, so the file format would carry nothing more into the board than the model does (a duplicate has the same limit); a page has to put something on the clipboard while the key is handled, which a round trip to the computer doesn't allow; and what is drawn over an image has no file format. So the page needs nothing from the computer to paste items.
  - **Pasting** goes through `changing.copies`, with new ids, into the middle of the visible part. `copying.fit` first makes each item one that the target can have, by its `holds`, and leaves out the rest; how many were left out is said.
  - **From this program:** a thing that is no file, such as a row of a list or a bookmark, becomes a link to its address: a web address as it is, anything else as `pdog:` and its address, which following opens (lists.md, "Things kept by their address"). In Excalidraw the text is the thing's name; a link on a JSON Canvas shows the address.
  - **From another program:** a text becomes a text (a card on a JSON Canvas), a web address a link, an image an embedded image in Excalidraw, a file an image, a box with its name and a link, or a file node in the vault. Reading the clipboard is `data_transfer/received_data.lua` in windows, as for folders; the opener (`opening_boards`) makes the `Came` list for both.
  - Ctrl+C and Ctrl+X mean the file while nothing is selected. Ctrl+V always means the board.
  - Not tried: the clipboard of a real browser from a real key (the trial recorded what Ctrl+C set and sent it in a paste event), pasting into a drawing over an image in the page, items from the clipboard history, a board of 20,000 items.

Not built yet: the order, dashes and rounded corners, typing without a separate field.

**Drawing.** `drawings/drawing_tools.lua` has the tools for boards and for pictures: select, pen, rectangle, ellipse, arrow, text and eraser, with a color, a fill and a width. They make board edits. What is drawn over a picture is a board, too (`drawings/drawing.lua`), so there it can be resized, turned, duplicated and selected with several others, and arrows attach.

- A color or width that is chosen while something is selected changes that. Otherwise it's for what is drawn next.
- An arrow attaches to what its end is on: also to a shape without a fill around it, the smallest. An arrow whose ends are both in the same shape attaches to neither.
- A double-click on empty space writes a text there. In JSON Canvas a text is a card, arrows go from one item to another, and there are no shapes or pen.
- What earlier versions have kept of drawings that aren't saved is still read.

**A picture and a board as two views of one thing:** possible in one direction without loss. "Save as Excalidraw drawing" makes a board from a picture and what is drawn on it, with the picture embedded. The other direction, "Save as picture", flattens the board.

**Large boards.** Only things in the visible area are drawn. Finding them by going through all of them takes 0.07 ms for 20,000 (measured), so there is no index. The drawing over a plane gets the visible area (`Over.parted`); in the page, half as much again on each side, so that scrolling rarely draws.

## Files and addresses on a board

**Built: one kind, a text file on a JSON Canvas, in windows.** The rest of this section is the design, with what the first text showed about it.

- **What is live:** a file node whose name says text or code (`files/file_categories.lua`), that isn't turned, is in the visible part, and is at least 96 by 64 logical pixels in the window (`board_files.lua`, starting values). It's opened by its own Way through `thing_window.open`, as the preview beside a folder is (`pdog/embedded_viewer.lua`), so a Markdown file is shown formatted, as in its window. It stays open until its node is gone or the board closes; there's no limit on how many yet. Everything else, and every file in the page, keeps its preview. Excalidraw has no file items (a file there is a rectangle with a link), so nothing is live on it.
- **Where:** on the card below the name, in the place and size of the node. It's laid out at the size that it has at 100 % and drawn at the scale of the board, so zooming doesn't wrap its text differently. Moving, resizing, panning and zooming keep it in place, as it's a child of the plane: `ui.page_description`' `Plane` has `held`, elements at places (`ui/zoomable_plane.lua`'s `Held`), which only windows show.
- **Entering:** a click selects the node and the wheel moves the board, since the pointer doesn't reach a held element until it has the focus. A double-click or Enter gives it the focus: then the wheel scrolls it, and its keys are its own. It's viewed only, like its window; Ctrl+E ("Edit") in it begins editing. Escape ends editing, and once more leaves it, as does a click outside. "Entered" is nothing but the focus being in it.
- **One text:** it has the same content, unsaved changes and undo history as a window of the file (`open_text.lua` has one text for each address), and what it says, its toolbar, "Done editing", Save and "Unsaved changes" are at its lower edge while the focus is in it (`nested.route`). For that, `program.open_inside` opens a file at the address by its path, as windows do: the address through the vault is another one, and then it was another text. The unsaved text is kept for the next start as that of a closed window.
- **Opening it in a window** is the action "Open file in new window" for a selected file node.
- **What the boundary lacked** (`presentation.lua`, `embedded_viewer.lua`), and what was done:
  - A view couldn't nest anything: only the folder's window could, with one fixed place beside it. Now a presentation can have `nest_in` (`pdog/embedded_viewers.lua` for the desktop, none for the page), and a view gets `nest(thing, told)` from its window (`way.Around`) and places the element itself.
  - A plane could only hold marks. `held` was added, with a cover that leaves the pointer to the plane.
  - A nested thing got the focus only through a press on it or by asking for a text. `ui.interaction_state`'s `ask("")` in a guest now means the first element in it that can have the focus.
  - A key that nothing nested handled went on to the plane (arrows moved the node, Escape unselected it). A group can end that (`ends_keys`). The board's own actions for items do nothing while the focus is in a file, and while the board is edited the tool in use doesn't get such a key either: Escape leaves the file and doesn't unselect its item or end the editing of the board.
  - Escape in a nested thing hid the window's controls and counted as used, so the view never saw it. The nested thing gets a window whose `hide_controls` does nothing.
  - A plane that was pressed while it had the focus kept asking for it, and took it back from what got it next (`plane:yield()`).
  - `nested.route` shows the controls of every nested thing, the focused one first, and each takes the place of the window's control with the same id. With many on a board that isn't wanted, so only the one with the focus is routed. So unsaved changes of a text that the focus isn't in are not shown on the board.
- **Not built, known:** a nested thing in the page (`embedded_viewer.lua` makes elements of `ui.window_renderer`, which a page doesn't have; the page would need its own `nest_in` with a nested `show()`); models and films; limits and closing what isn't visible; turned nodes; a sign on the card for unsaved changes; a key that the nested text doesn't use still reaches the window's bindings, as `nested.route` has it (not tried: Ctrl+S with nothing to save in the text).

**A file is opened by the same code as in a window** (`thing_window.open`), with a *presentation* that puts it on the board. `pdog/presentation.lua` is already the boundary for this: the desktop has one, the page another. Actions, editing, undo,
unsaved changes and the marking menu then work without a second implementation.

| Shared with windows on the desktop | Not shared |
|---|---|
| choosing the Way, the view, its state (`out()`), its look, actions, controls | who decides on the place: the compositor, or the board file |
| "this thing, here, this large, in this state" | the desktop has no zoom, and places don't belong to a file |

In the page, windows are already elements at places in one surface (`browser_client/window_layout.lua`), which is a board that can't be panned.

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

**What the UI needs:** a plane that can hold elements at places, not only marks; also for the field one types into. In a window that is a nested `ui.window_renderer`; in the page, a nested `show()`. There, listeners look for the closest `<figure>` from the outermost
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

Each ends with lua/annotated_lua/all.lua and a trial in windows and in the page.

1. **Model** (built): ids, edits as data, one place for the rules, writing only differences, the missing properties.
2. **Viewing** (built): the Way, the plane without an edge, the painter, only what's visible, files as previews.
3. **Editing:** selecting, moving, resizing, turning, typing, lines, undo, saving; the drawing tools for boards and pictures.
4. **Live files:** one text is built, to see whether the presentation boundary holds (it did, with the additions listed above); then models and films, then the limits by measuring.
5. **Converting** between pictures with drawings and boards.

`resource_window.lua` knows its window only through the presentation and the functions of the program that it gets, so stage 4 needed no split of it. One file shown twice, on a board and in a window, is one text with one history, if both have the same address; that is what
`program.open_inside` now sees to for files on the disk.
