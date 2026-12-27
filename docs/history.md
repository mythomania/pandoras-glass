# History

The view of what was done and can be undone. The user's words are in [everything.md](everything.md): "lack of history", "history is just a graph of values", Undo "depends on ***INTENT***", "ideally should be obvious what is being undone", "preserved history doesnt mean write everything all the time", and, on what is missing, "btw no undo history view yet?". Everything else here was concluded by an LLM. What was taken without asking is in [questions.md](questions.md), "History".

## What there is

- **"History"** in the search (`everything do history`) lists the steps of every open window, the newest first.
- **"Show history"**, an action of every window, opens the same list filtered to the name of the thing that the window shows, or of the one item that is selected in a list. The filter is the list's ordinary one: its field shows the name, and clearing it shows everything.
- **A row** is one step: what was done, as Undo names it ("Rename “sea”", "Typing", "Crop"); "In": the thing whose window it was done in; "State": done, undone, or failed; "When"; and a note: "Current state" on the last step that is done, "Can't undo: …" with the reason on a step that Undo or Redo failed at.
- **"Go to this step"** on a row undoes every step after it, or redoes it and those before it. **"Undo this step and later ones"** goes to before it. Both do what pressing Undo or Redo that many times does, in the same window, so each single step is said there and can be stopped as before. The row that was the current one gets the note "Current state before the last jump": "Go to this step" on it takes the jump back.
- **Opening a row** shows its properties in a window, as for a running program.
- **In the search,** `history WORDS` (also `steps`, `undone`) finds steps by their names; Enter opens the row.

It is a list like "Running programs": `everything/history_rows.lua` is its interface, `list_kinds.history` its columns, sort and filter, `starting/lists.lua` gives it the address `history`, and the list Way and the row Way show it. Its sort, filter and view are settings (`lists.history`).

## Where the steps are

Nothing was moved. A step lives where it lived before (program.md, "Undo"):

- a window's own changes, `done` and `undone` in `everything/thing_window.lua`: file operations, image edits, board edits, sound connections, settings, the shelf;
- a view's own history (`way.History`): the edits of a text, shared by all windows of its file.

`everything/history.lua` is the record. A window registers with it (`everything/window_history.lua`) and says when its steps changed; the record reads a window's steps only when the list is listed, and while it's followed, for the windows that changed. It keeps no copy.

- **Order within a window** is Undo's: a view's own steps are undone before the window's, whenever each was made. The list sorts by time, so a setting changed between two edits of a text shows between them, though Undo reaches it after both.
- **Time** is taken when a step is made. A window's changes keep it across restarts, in the JSON that `kept` gives (`done_at_unix_seconds`). A text's edits keep it only until the program ends: older edits have no "When" and sort before everything of this run, in their own order.
- **What a step touched** is the thing of its window, and what its name says. Nothing more is recorded.

## What it doesn't do

- **No branches.** A new step after undoing still discards what was undone, in both mechanisms; the view shows one line per window and says nothing of what was discarded. See below.
- **Closed windows.** Their steps leave the list. "Reopen closed window" brings the window and its steps back.
- **Not listed:** a table's cell edits and typing in a board's text (their `History` can't list its steps; Undo and Redo work as before), and everything that never was a step: "Delete permanently", the functions of rows ("End", "Stop service", "Disconnect from everything"), opening and closing windows, copying.
- **No preview** of the state at a step. The list says which steps a jump undoes by their state after it, not before.
- **Two windows of one text** each list its edits.
- **The page** has no History: a page's windows don't register, and a device isn't handed the list.
- **After a restart,** a window's steps without `kept` are gone as before ("save" of an image, sound connections), with everything older in that window.

## What branching and one record would take

"history is just a graph of values": today a step is two closures in a window, or an edit in a text's list. Neither is a value that could stay when another step takes its place.

1. **Steps as values in a store.** `lua/things/store.lua` already keeps every change with its number, time, author, words and the things it wrote to; `at(change)` reads an earlier state and `put_back` writes one as a new change, so nothing is ever cut: going back is a step forward in a line, and any earlier state stays reachable. That is a graph of values with one path. Branches as such would be `put_back` naming the change it returned to, which the store doesn't record.
2. **What is in the store.** Notes, collections and the shelf's contents. Files, images, texts and settings are not: their steps would need `take_back` (program.md, "Planned"), a function that the change returns, which doesn't survive a restart unless the implementation can rebuild it from data, as `kept` and `again` do today.
3. **A record that outlives windows.** The list reads windows. A log of what a person did, for searching later, is the planned log (program.md): entries written when a function is called, with the function, its object and the result. The rows here have the shape such entries would be read as (name, thing, time, state as properties), and the search source reads the same rows, but nothing is written down.

## What it would take for a step to belong to the thing it changed

Today "Show history" on a file is a filter by name, and a rename done in a folder's window is the folder window's step. For the step to be the file's:

1. **A step says what it changed, by address.** `way.Change` gets a list of the things it wrote to, each with the address before and after (a rename and a move change it). File operations know this already (`brought`, and the paths in what `kept` gives); image, board and settings steps change the window's own thing; a setting changes the settings file.
2. **Steps are kept by thing, not by window.** One store of steps, each filed under every address it touched, as a text's edits are filed by its file today (`everything/written.lua`). A window then shows the steps of its thing and of what is in it, and closing the window loses nothing. The list would filter by address, which needs the list's filter to take a condition on a property instead of words.
3. **Undo order has to be decided.** A step that touched two things (a move from one folder to another) is in both histories; undoing it from one changes the other. And a thing's steps from different windows interleave, so Undo in a window can no longer mean "the last thing done here" without saying which of the two it follows: the user's words are that it "depends on ***INTENT***".
4. **Steps have to survive without their window.** That is `kept` and `again` for every step, where sound connections and an image's "save" have none now, or the store's own undo for what lives in a store.
