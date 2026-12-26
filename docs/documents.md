# Documents, tables, and help while writing

What docs/interfaces.md says holds here, too. This is what is particular to them, and why it is as it is.

| Interface | What it is for | Impls |
|---|---|---|
| `documents.document`: Reader, Document, Writer | what a text says and how it's built, changing it, making a new one | Markdown, HTML, Org, plain text, docx, epub (all ours); pandoc; pdftotext; Tesseract |
| `documents.converter`: Converter | from one format to another | pandoc, LibreOffice, any Reader with any Writer |
| `documents.syntax`: SyntaxReader | how a program is built | tree-sitter, our own parser of Lua |
| `writing.helper`: Helper | mistakes, completion, definitions, renaming | language servers, Hunspell |
| `tables.table`: Table, Tables | rows and columns | CSV, SQLite, xlsx |

Ordinary functions that work with any of them: `documents.comparing` (two versions), `documents.joining` (two texts that came from the same one), `documents.searching` (what is written in any file, for finding it: docs/finding.md), `writing.in_documents` (mistakes in a document),
`tables.find_rows`, `tables.group` and `tables.sort`.

## Documents

**A Document is a value.** It is what was read from some bytes, and `content` has these bytes. `document.change` tells another Document and touches no
file: whoever wants to keep it writes its `content` where the old one was, with `file.replace`. So what a change loses is known before anything is changed.
Undoing is having the old one.

**A text and marks over it, not a tree of pieces.** "\*wor\*ld" is the text `world` with the mark "emphasized" over its first three bytes. In a tree, as
pandoc and unified have one, the word is in two nodes, and nobody who looks for "world" finds it. Marks can overlap. A link, a note, a citation, a
picture, a formula and a tracked change are marks, too. A note that only has a number in the text is a mark over nothing, at its place.
Around the texts there is a tree: lists, quotes and tables have blocks in them.

**Each place knows where it comes from, and only the impl knows how.** The impl keeps for each piece of a text which bytes of the source it
came from. A change replaces these bytes and no others. `find_in_source` tells where a passage is, for formats that a person can read as text.
A passage is given back as the block and two numbers in it, so there are no addresses. A block of another Document, or of the same before it
changed, is refused.

**Nothing is changed blindly.** After each change the new source is read again. If a text doesn't say what it should then, for example since
the new text would be a list in Markdown, the change fails and says so. This is one function for all of them (`documents/source.lua`).

**What can't be changed in place has no `change`.** That is nil for what pandoc, pdftotext and Tesseract read, as they don't know where something came from.
What's left is making a new one: `writer.write`. Its name says that nothing of the old file comes along that isn't in the blocks. Nothing falls back from
the one to the other.

**Tracked changes.** `document.suggest` puts new texts beside the old ones, by somebody. They are the marks "insertion" and "deletion", and accepting or rejecting one is a
change like any other. `comparing.new_texts` makes suggestions of what is different between two versions.

**Losses are found by looking.** Programs that convert say little of what they leave out: pandoc turns a citation into plain text on the way to docx, without
a word. So what was written is read again and compared: `comparing.lost` counts what was in it before and after. What can't be read again has
`is_checked = false`: nobody knows. `target` says beforehand what an impl can do for a format: contents, numbered headings, another document whose look it takes.

**A parser is made of functions.** `documents/markdown.lua` takes a list of functions for blocks and one for what's in a text. Each gets the source and a place, and
says what is there or nothing. The first that does wins, and since it's a list, the order is there to be read. There is no
registry, and no function gets the parser: what it needs of it, such as reading what is inside, it's handed.
The same with writing: `own` in these Parts says how marks are written that only this kind of Markdown has, such as links between notes (docs/notes.md).

**Our Markdown** agrees with 596 of the 652 examples of CommonMark 0.31. What it reads in another way than the others: code with tabs right after the sign of a list
or a quote, rare names of signs in HTML, titles of links over several lines, HTML that is interrupted by empty lines.

## Tables

A database isn't a value: it's too large, and others write to it. So a Row has `change` and `remove` itself, like a File. Rows come in parts. A row that somebody else has
changed since isn't changed. Only the fields that are others are written: a CSV file keeps how it's quoted, a spreadsheet its looks.

`table.find_rows` is there where the program behind it can look for rows itself. `tables.find_rows` works for every table, uses that, and otherwise looks at all rows. That both mean the
same is why the interface says how values are ordered: nothing, false, true, numbers, moments, texts by their bytes, bytes.

What a table can hold is told in `kinds`: CSV has only texts, SQLite has numbers of 64 bits that a Number can't hold, a spreadsheet has moments and formulas. A value that a table can't
hold fails, also where a column of SQLite would silently make another one of it. Nothing here calculates: when a cell of a spreadsheet changes, the results of
all formulas are gone until a program has calculated them again.

A row of a spreadsheet can't be removed: whatever speaks of the rows below it would have to change with it.

## Help while writing

A spell checker and a language server answer the same question: where is something wrong, and what could be there instead? The other things are Optional: a spell checker knows no
definitions. Places are bytes everywhere; that language servers count in halves of UTF-16 stays in the impl.

A Helper is told the text, as it need not be in a file yet. What it finds in other files it names as they are called in the folder that it was handed.

**A problem belongs to one version of a text**, and a server says by itself, late, what it found. One that names the version is taken at its word, and one that can be asked is asked. harper-ls does neither, so nobody can know
which version it means once it has seen two. For each changed text whose problems are asked for, another harper-ls is started then, which only ever sees that version: a process each time, but no guess. An answer to a question is
only told if no text that it is about has changed since. That of Lua says nothing if nothing is wrong. Nobody knows then, so `list_problems` tells "not now".

## What programs can do besides

Documents come from strangers, so LibreOffice and language servers only start as programs that are shut in (`program.is_shut_in`, linux.commands): no network, and only the files that they are given.
Whoever needs more hands it in: a place in the `call` of a language server. What LibreOffice does with links to elsewhere depends on its version: 26.8 follows none when it converts, whether shut in or not. pandoc is always run with
`--sandbox`, sqlite3 with `-safe`.

## Not built

- Changing PDF, odt, pptx and rtf in place. A PDF is read as far as pdftotext knows it: its lines and where they are, not its headings or tables. Changing ods.
- Translation. Handwriting, and more languages for text in pictures than the program has.
- An index for searching in many documents: each search reads all of them.
- Replacing in many files with one call; joining tables; changing the columns of a table; removing a table.
- The table of contents of an epub isn't changed with its headings.
- What a document looks like in full: fonts, sizes, pages. How two documents differ in anything but their texts.
- Editing one document by several people at once.
- Formatting code, and what a language server suggests besides fixes.
- Wrappers for logs of the converter and of tables: `tools/watched` knows neither types from other files nor a value that is either a plain text or a table. Their private texts are marked, but numbers in a table have no mark: `values` has to be left out as a whole.
