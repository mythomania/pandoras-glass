# Notes, boards and flashcards

A note reuses existing interfaces: its text is a `documents.document`, its tags and dates are `search.property`, its to-dos are `tasks.task`.
`notes.notebook` adds what a single document can't: links between notes that stay intact when notes change. Implementations are in
`lua/notes/` (Obsidian, Logseq, Org, Joplin, Notion, our store); the interface's contract is at the top of `notes/notebook.lua`.

- Folders are the `folder` property, so the interface has no folder operations.
- The other app may be running at the same time. So only the bytes that must change are written, unknown syntax is kept (each format has a
  test), and the result is parsed and checked before saving.
- Joplin's API has no conditional write: the note is read before and its history after, and if both sides wrote, the result is "unclear".
- Notion links only to whole pages, so a link to a block loses the block, which is reported.
- In Obsidian, moving a note can change what a link elsewhere means if two files share a name, so all links are checked before and after. Which
  file Obsidian picks then is undocumented and wasn't tried.
- Opening a notebook reads and parses every note and gets slow and large with thousands of notes, so the app's search reads the files
  itself (`pdog/note_files.lua`).
- A flashcard deck (`flashcards/deck.lua`) is its own interface because a card's review schedule isn't part of a note. Anki schedules its own
  cards; cards in notes follow Obsidian's Spaced Repetition plugin.
- A board (`boards/board.lua`) is a value; see [boards.md](boards.md).

## Note and flashcard features that aren't built

- Views for notes and cards, an input field for `write_down`, and a notebook index ([finding.md](finding.md)).
- Apple Notes, Evernote, OneNote, Google Keep, Bear, Standard Notes, Roam, SiYuan, Trilium and Logseq's database graphs. Zettlr or Foam might work
  through the Obsidian implementation (untested).
- Obsidian: Excalidraw drawings embedded in Markdown, links into symlinked folders, and interpreting plugin data other than cards.
- Logseq: renaming a page doesn't rename the pages in its namespace. Org: footnotes stay plain text. Notion: files, comments, more than one data
  source; not tried against Notion itself. Our store: boards. Joplin: a change of only the tags isn't noticed.
- Flashcards: Anki media, editing Anki note types with fields other than "Front" and "Back", and FSRS or custom separators in notes.
