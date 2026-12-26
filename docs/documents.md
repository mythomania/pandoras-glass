# Documents, tables, and help while writing

What docs/interfaces.md says holds here, too. This is what is particular to them, and why it is as it is.

| Interface | What it is for | Impls |
|---|---|---|
| `documents.document`: Reader, Document, Writer | what a text says and how it's built, changing it, making a new one | Markdown, HTML, plain text, docx, epub (all ours); pandoc; pdftotext; Tesseract |
| `documents.converter`: Converter | from one format to another | pandoc, LibreOffice, any Reader with any Writer |
| `documents.syntax`: SyntaxReader | how a program is built | tree-sitter, our own parser of Lua |
| `writing.helper`: Helper | mistakes, completion, definitions, renaming | language servers, Hunspell |
| `tables.table`: Table, Tables | rows and columns | CSV, SQLite, xlsx |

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

**Losses are found by looking.** Programs that convert say little of what they leave out: pandoc turns a citation into plain text on the way to docx, without
a word. So what was written is read again and compared: `converting.checked` counts what was in it before and after. What can't be read again, such as a PDF by a
program that only makes them, has `is_checked = false`: nobody knows.

**A parser is made of functions.** `documents/markdown.lua` takes a list of functions for blocks and one for what's in a text. Each gets the source and a place, and
says what is there or nothing. The first that does wins, and since it's a list, the order is there to be read. Without a list it takes `markdown.usual`. There is no
registry, and no function gets the parser: what it needs of it, such as reading what is inside, it's handed.

## Tables

A database isn't a value: it's too large, and others write to it. So a Row has `change` and `remove` itself, like a File. Rows come in parts. A row that somebody else has
changed since isn't changed.

`table.find_rows` is there where the program behind it can look for rows itself. `tables.find_rows` works for every table, uses that, and otherwise looks at all rows. That both mean the
same is why the interface says how values are ordered: nothing, then numbers, then texts by their bytes, then bytes.

What a column holds is told, not hidden: CSV has only texts, SQLite has numbers of 64 bits that a Number can't hold. A value that a table can't hold fails.

## Help while writing

A spell checker and a language server answer the same question: where is something wrong, and what could be there instead? The other things are Optional: a spell checker knows no
definitions. Places are bytes everywhere; that language servers count in halves of UTF-16 stays in the impl.

A Helper is told the text, as it need not be in a file yet. What it finds in other files it names as they are called in the folder that it was handed.

## Not built

Named at the end of each file, and here: changing PDF, odt, pptx and rtf in place; translation; an index for searching in many documents; joining tables; editing one
document by several people at once.
