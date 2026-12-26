# Notes

What docs/interfaces.md, docs/documents.md and docs/finding.md say holds here, too.

## What a note is

Something written that others point at. Nearly all of it is there already, and is used as it is:

| | is |
|---|---|
| what it says | a `documents.document`: read, changed in place, compared |
| tags, when it was made, any other thing said about it | `finding.property` |
| finding it | `finding.findable`: so it's in the one search with files, mails and bookmarks |
| something to do in it | a `tasks.task` |
| a note on something that isn't a note | a mark on a shelf (`marks.mark`, branch `daily`) |

What is left, and what no document or file can do alone, is **what lies between them**. "[[Pears]]" means something only among other notes: which one that is, whether there is
one yet, and what has to change in all others if it's called "Apples" tomorrow. So the interface is about that: a **Notebook**, which is whatever knows what a link in
one of its notes means. There is no editor, no folder and no app in it.

`lua/notes/notebook.lua` has it, with what each function promises.

- **A Note has no place.** Where an app has folders, the folder is a property like any other: `folder = "Projects"`. It can be changed, which moves the note, and be searched for. Whoever
  makes a note doesn't have to say one.
- **Links lead somewhere, and the caller sees no address.** A Link says what it leads to: a note, and a block in it if it names one; a file; an address outside; or `nothing yet`, with the title that
  such a note would have. To write one, `new link` takes what it is to lead to. How that's written, and whether the paragraph needs a name for it first, is the matter of the impl.
- **A block is a place.** A link to a heading or a paragraph leads to that block of the note's document. What is said about a block alone, as Logseq and Org have it, is in `sayings`.
- **Everything that changes something is one function: `notebook.change(edits)`.** All of the edits happen or none, whatever number of notes that is about, and what
  comes back has `undo`. A new title is one edit, and all links to that note go along in the same change, as anything else would leave them broken. So a rename that touched
  forty notes is one change, and is taken back as one.
- **Nothing is overwritten that nobody has seen.** An edit is about a note as it was told. If anybody has changed it since, all of the edits fail. `joining.write` then puts both together: what was
  changed in different places is kept from both, and what was changed in the same place is told as a conflict, with nothing written.
- **Writing something down needs no decision:** `write_down(text)`. Where it goes is a habit of whoever keeps the notes: today's page, an inbox. It tells the note in which it is.

## Notes in an app

The app may run at the same time, and it knows nothing of us. So

- only the bytes change that have to. Everything that we don't understand is still there, in its place, and a test for each format compares all other bytes;
- what we write is read again before it's stored, and has to say what was meant (docs/documents.md);
- a change of several notes in files isn't one step for the disk. It's written down first, in a place that whoever opens the notebook hands over. If the program ends in the middle, the next one that
  opens it takes back what was done, but only where a note still is as we wrote it.

| Impl | Notes are | A link holds on to | Several at once |
|---|---|---|---|
| Obsidian | files of Markdown | the name of the file | one after the other, taken back if one fails |
| Logseq (file graphs) | files of Markdown, each a list of blocks | the title; a block by its `id::` | likewise |
| Org | files of Org | the name of the file, or an `:ID:` | likewise |
| Joplin | records behind an HTTP API | an id | likewise |
| Notion | records behind an HTTP API, given as Markdown | an id | likewise |
| our store | things in `things.store` | an id | one step |

All but how they're kept and written is one implementation (`lua/notes/kept.lua`), which takes a **Keeping** (where the notes are: list, and write one) and a **Notation** (how they're
written: what a text says, what a link in it means, how to change one). The six are pairs of these.

## Moving over

`moving.plan(from, to)` reads all notes and says what would be lost before anything is written, note by note. `plan.move` then does it. The old notes stay.

## Boards and cards

A **Board** (`lua/boards/board.lua`; JSON Canvas, Excalidraw) is a value as a Document is: things on a plane, and lines between them. It isn't a note, but its texts can have links, and it can be a file that a
note shows.

A **Deck** (`lua/learning/deck.lua`; Anki, cards in notes) has cards that come back when they're about to be forgotten. What is asked is made of a note; when it comes back is
nobody's note, so this is an interface of its own.
