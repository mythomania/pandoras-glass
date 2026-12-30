# Notes, boards and flashcards

A note is mostly made of existing interfaces: its text is a `documents.document`, its tags and dates are `search.property`, its to-dos are `tasks.task`, and search is
`finding.findable`. `lua/notes/notebook.lua` adds what a single document can't provide: links between notes. A **Notebook** resolves links and keeps them intact when notes change. The interface has no editor and no folders.

## Notebook

- **Folders are properties** (`folder = "Projects"`). Changing the property moves the note.
- **Link targets are values**, not addresses: a note (optionally a block in it), a file, an external address, or `nothing yet` with the title the note would have. The implementation decides on the syntax.
- **All changes go through `change(edits)`**, which is all-or-nothing across any number of notes and returns `undo`. Renaming a note updates all links to it in the same change.
- **No lost updates.** An edit refers to the note as it was read, and the whole change fails if the note was modified since. With `joins`, both sets of changes are merged unless they overlap.
- `foresee(edits)` is a dry run: the resulting notes, how many others would change, and what would be lost.
- `write_down(text)` saves text without asking for a title or location. The notebook decides, for example today's page or an inbox. The module function `notebook.write_down` takes several notebooks and tries the next one only after "not now", because after `unclear` the text might be saved twice.
- `notebook.task_list` exposes the to-dos of all notes as a `TaskList`.

## Implementations

`lua/notes/notebook_implementation.lua` contains everything the implementations share. Each one combines a **Keeping** (storage: list and write notes) with a **Notation** (syntax: parse and edit text and links).

| | Storage | Links refer to | Several notes at once |
|---|---|---|---|
| Obsidian | Markdown files | the file name | one after another, rolled back on failure |
| Logseq (file graphs) | Markdown files, each a list of blocks | the title; a block by its `id::` | same |
| Org | Org files | the file name or an `:ID:` | same |
| Joplin | HTTP API | an ID | same |
| Notion | HTTP API, as Markdown | an ID | same |
| our store | `object_store.store` | an ID | atomic |

The app may be running at the same time, so:

- Only the bytes that must change are changed, and unknown syntax is preserved. Each format has a test for this.
- The new text is parsed and compared with the intended result before it's saved.
- A change to several files is journaled first, if the caller provides a place for the journal (`unfinished`). After a crash, the next open rolls it back, but only in notes that still contain what we wrote.

Peculiarities:

- Joplin's API has no conditional write. We read the note right before and its event history right after; if both sides wrote, the result is `unclear`.
- Notion can only link to whole pages, so a link to a block loses the block, which is reported as a loss.
- Where links use IDs, new notes that link to each other are written twice: first with placeholders, then with the IDs.
- In Obsidian, moving a note can change what a link in a third note means if two files have the same name. All links are checked before and after.

`moving.plan(from, to)` copies all notes to another notebook. It first reports the losses for each note, found by parsing the converted text and comparing it. The old notes stay.

## Boards and flashcards

A **Board** (`lua/boards/board.lua`; JSON Canvas, Excalidraw) is a value: items on a plane and lines between them, see [boards](boards.md). Where an app keeps boards among its notes, as Obsidian does, `page.board` contains one.

A **Deck** (`lua/flashcards/deck.lua`; Anki, or cards in notes) schedules flashcards. It's a separate interface because the schedule isn't part of any note. Anki uses its own scheduler; cards in notes use the algorithm and
comments of Obsidian's Spaced Repetition plugin. A card that was graded since it was read isn't graded again.

## Not built, and known limitations

- No view for notes, boards or cards, and no input field for `write_down`.
- No index: opening a notebook reads all notes, and every search goes through all of them. See finding.md.
- Not supported: Apple Notes, Evernote, OneNote, Google Keep, Bear, Standard Notes, Roam, SiYuan, Trilium, Logseq's database graphs. Zettlr, Foam and similar apps might work through the Obsidian implementation (untested).
- Obsidian: plugin data other than cards is preserved but not interpreted; Excalidraw drawings embedded in Markdown and links into symlinked folders aren't supported.
- Logseq: renaming a page doesn't rename the pages in its namespace. Org: footnotes are plain text. Notion: no files, comments or multiple data sources. Our store: no boards. Joplin: a change of only the tags isn't noticed.
- Flashcards: no Anki media; Anki note types with fields other than "Front" and "Back" are read-only; no FSRS or custom separators in notes.
