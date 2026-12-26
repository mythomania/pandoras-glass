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
| a note on something that isn't a note | a mark on a shelf (`marks.mark`) |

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
- **Nothing is overwritten that nobody has seen.** An edit is about a note as it was told. If anybody has changed it since, all of the edits fail. A "new content" that says `joins` is put together
  with theirs instead (`documents.joining`): what was changed in different places is kept from both, and if it was in the same place, it fails with nothing written.
- **What a change would do can be seen first.** `foresee(edits)` tells the new notes as they would be read, how many others would change and what would be lost, and writes nothing.
- **Writing something down needs no decision:** `write_down(text)`. Where it goes is a habit of whoever keeps the notes: today's page, an inbox. It tells the note in which it is.
  With several notebooks, `notebook.write_down` takes the first that can now. It goes on only after "not now": what is unclear could be written twice.
- **Tasks in notes are tasks.** `notebook.task_list` is a `tasks.task` TaskList of them, so they're in one list with all others.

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

What they made of the interface:

- **Joplin's API overwrites.** It has no "only if nobody changed it since". The note is read right before and its history of events right after; if both wrote, the change is `unclear`, not done.
- **Notion changes a text only by its old one**, which is a check against others for free. Links there lead to whole pages, so a link to a block becomes one to its page, told as a loss.
- **A new note has no id before it's there.** Where links hold on to ids, notes that are made together and link each other are written with a placeholder, and a second time with the ids.
- **In Logseq and Org a block has properties of its own**, and in Logseq a page is nothing but blocks. That's why there are `sayings`, and why a task has its block.
- **What Obsidian calls a file is a note's name.** So is the folder, if two have the same name, and moving one can change what a link in a third means. All links are looked at before and after.

## Moving over

`moving.plan(from, to)` reads all notes and says what would be lost before anything is written, note by note. `plan.move` then does it, as one change that can be undone. The old notes stay. Losses are
found by looking: what would be written is read again and compared (`foresee`). So the usual ones, such as a title that can't be a file's name or a property that the other doesn't have, aren't a list
that somebody has to keep. Files that notes show go first, and stay if it's undone, as a Notebook can't take one away.

## Boards and cards

A **Board** (`lua/boards/board.lua`; JSON Canvas, Excalidraw) is a value as a Document is: things on a plane, and lines between them. It isn't a note, but its texts can have links, and it can be a file that a
note shows. Where an app has boards among its notes, as Obsidian does, `page.board` is one.

A **Deck** (`lua/learning/deck.lua`; Anki, cards in notes) has cards that come back when they're about to be forgotten. What is asked is made of a note; when it comes back is
nobody's note, so this is an interface of its own. What was graded since it was told isn't graded again, so that no answer counts twice. Anki decides by its own rules when a card comes back; in notes it's
the rule of the plugin Spaced Repetition of Obsidian, whose comments are read and written.

## Not built

- What shows a note or a card, and where one types what is to be written down. Notes get no window and no program of their own: these are parts of the one program, which call `write_down` and the rest.
- Wrappers for logs (`tools/watched`): it can't make them yet for functions that take two values or tell their result at once, as `board.Reader` and `card.change` do. Texts are marked as contents already.
- An index. Whoever opens a notebook reads all of its notes, and each search looks at all of them.
- Notes and cards as things on a shelf (`marks.kinds`). Notes have tags of their own; what is said about other things is on a shelf already.
- Apple Notes, Evernote (its ENEX files), OneNote, Google Keep, Bear, Standard Notes, Roam, SiYuan, Trilium, and Logseq's graphs in a database. Zettlr, Foam and others that keep Markdown with
  wikilinks can be opened as Obsidian's, but nobody has tried it.
- Obsidian: what plugins keep in notes stays as it is, but means nothing here, but for cards. Drawings that its plugin Excalidraw puts into Markdown. Links in a folder that is a symlink.
- Logseq: renaming a page doesn't rename those below it in its namespace. Org: footnotes are text. Notion: files, comments, and more than one data source. Our store: boards.
- Joplin: that only a tag was changed isn't followed, as its events don't have it.
- Cards: Anki's own media, note types with other fields than "Front" and "Back" can't be changed. In notes: the plugin's other rule, FSRS, and signs that somebody has chosen themselves.
