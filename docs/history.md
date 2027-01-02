# History

"History" lists the steps that Undo and Redo have in every open window; "Show history" in a window opens it filtered to the name of that window's thing, or of the one
selected item. `pdog/history.lua` reads the windows' steps and keeps no copy: a step is a window's own change (`pdog/resource_window.lua`) or an edit in a text, which
all windows of that file share.

The user's words: "lack of history", "history is just a graph of values", Undo "depends on ***INTENT***", "ideally should be obvious what is being undone", "preserved
history doesnt mean write everything all the time", and "btw no undo history view yet?". What is settled about history is in [settled.md](settled.md); what was taken
without asking is in [questions.md](questions.md), "History".

## Limits

- The list sorts by time, but Undo in a window takes a text's edits before the window's own changes, whenever each was made.
- A text's edits lose their time when the program ends. Steps that can't be saved (an image's "save", sound connections) are gone after a restart, with everything older
  in that window.
- A step records only its window's thing and its name, not what else it changed.
- No branches: a new step after undoing discards what was undone.
- Not listed: a table's cell edits and typing in a board's text (their `way.History` can't list steps), and what never was a step, such as permanent deletion, ending a
  program, or copying.
- A closed window's steps leave the list until it's reopened. Two windows of one text each list its edits. Web pages have no History.

## What a graph of values would take

Today a step is two closures in a window, or an edit in a text. Neither is a value that could stay when another step takes its place.

1. `object_store/store.lua` already keeps every change with its number, time, author and what it wrote; `at(change)` reads an earlier state and `restore_state` writes it
   as a new change, so nothing is cut. That is a line, not branches: the store doesn't record which change was restored.
2. Only notes, collections and the shelf are in the store. Files, images, texts and settings would need their changes stored too.
3. A list that outlives windows is the planned log ([program.md](program.md)).

## What it would take for a step to belong to the thing it changed

1. Each step says which things it wrote to, with the address before and after.
2. Steps are kept by thing, filed under every address they touched (as `pdog/edited_texts.lua` files edits by file), and the list filters by address instead of words.
3. Undo order has to be decided: a move is in two folders' histories, and "the last thing done in this window" and "the last thing done to this file" differ. The user's
   words are that it "depends on ***INTENT***".
4. Every step has to survive without its window.
