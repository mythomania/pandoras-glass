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

## Seeing, moving through and changing tables

**Designed, not built.** **[T]** tried or measured here, on a Ryzen 9 9900X while other work ran, with files made for it; **[R]** read in the source named; **[M]** from memory; the rest is concluded. What depends on the user is at the end.

### What is in the way today

- **Rows only come from the beginning on** (`list_more`), so the end is only reached through all that is before it. That is in the interface, so it has to change.
- **`xlsx` opens the whole file again for each part of 500 rows and for each change,** and takes all texts of the workbook apart for that. CSV and xlsx put a new file in place for each row that changes. So "written only on Ctrl+S" can't be, and
  a pasted area would be hundreds of files, of which some may fail.
- **A condition on a table is one of its own** (`tables.Condition`) beside that of finding, though there is to be one way to look for things.
- **SQLite sorts all rows for each part** if there is no index: 56 ms for a million rows, each time, but 260 ms once for the order of all of them. The first or last 200 by key take 2 ms, most of which is starting the program; the last ones by
  `OFFSET` 11. [T]
- **The table of `ui.things`** chooses rows, not cells, and makes elements for all cells of a row, so a thousand columns are a thousand elements for each line.

### The interface: asking for the rows that are in sight

`list_rows` and `find_rows` become one function, and `Row.change` and `Row.remove` go. Whoever wants all rows, such as searching and `group`, has one ordinary function that goes through them.

```lua
-- place: "first", "last"; "after", "before", "from" a key; "about" a part of the whole, 0 to 1, for the scroll bar.
--: Asked = { conditions = List(property.Condition), order = List({ column = String, is_descending = Boolean }), place = Place, count = Number, columns = Optional(Span) }
-- number: such as 7 for the row 7 of a sheet; nil where rows have none, as in a database.
--: Row = { key = results.Key(String), number = Optional(Number), values = List(Value), looks = Optional(List(Look)) }
-- from, to: which part of the whole these are, about. first, last: whether there is none before, none after.
--: Rows = { rows = List(Row), from = Number, to = Number, first = Boolean, last = Boolean, losses = List(results.Loss) }
--: Table = { name = results.Key(String), columns = List(Column), kinds = List(Kind), read_rows = ReadOnly(…Asked, Told(Rows)…), count_rows = ReadOnly(…conditions, Told(Number)…), shape = Optional(Shape) }
```

- **A place is a row, not a number.** SQLite: "OFFSET requires time proportional to the offset value" ([R](https://sqlite.org/rowvalue.html)); it advises to remember the last row that was seen. The views here hold on to an item anyway. How many
  rows there are is a question of its own, asked beside everything else, and nothing waits for it.
- **An order that the source can't walk,** as there's no index for it, is found once and kept as a list of keys until the source changes. Then each part is as quick as the first.
- **A column has an `id`:** its name, or with its letter if the name is empty or there twice. That is the property's name in a condition.
- **Nothing in it needs the same computer:** one question for what is in sight and a screen on each side, and one answer. While it's under way, cells are empty and one can go on moving; answers for what is out of sight again are dropped.

| | the end | sorting and filtering |
|---|---|---|
| **SQLite** | without reading what is between | in SQL. A text that isn't ASCII is folded otherwise here than there, so SQL gives such rows as candidates, and `property.fits` decides. The answer is the same as everywhere |
| **CSV** | needs one pass over the file: whether a line end is one depends on all quotation marks before it. The first rows are there at once, the pass goes on beside it (58 MB: 0.5 s in plain Lua [T]), and leaves where each 256th row begins. The file needn't fit into memory | by going through it once, in slices |
| **xlsx** | needs one unpacking of that sheet, as deflate only goes forward; not of the others | the same |

The impls of files read once and keep that until the file is another. A sheet over 256 MB unpacked (`file.MOST_AT_ONCE`) isn't opened, and says so.

### Changing: beside the table, until Ctrl+S

**What was changed lies over the table** (`tables/changed.lua`, for every Table): which cells, new rows, removed rows. It's what "Edit" writes to, each action is one step of undo, also a pasted area, and it's kept over a new start as texts are. No impl knows
of it. On Ctrl+S all of it goes in one call:

```lua
-- For each table by its name: changed rows with what they were and are, new rows with the row that they come before, removed rows.
Tables.what_is_lost(changes, told)   -- a list of losses, without writing anything
Tables.change(changes, told)         -- all or nothing; tells how rows are called now, if they are called otherwise
```

- **If somebody else has changed the file or the database,** the rows that are still as they were seen don't mind. For those that aren't, nothing at all is written, both values are shown, and one chooses.
- **A database: the same.** All changes of all its tables are one transaction on Ctrl+S. Until then nothing is locked and nobody else sees anything of it. DB Browser for SQLite works that way for the person, too, but inside an open transaction
  ([R](https://github.com/sqlitebrowser/sqlitebrowser/wiki/Transactions)), which keeps other programs from writing [M]. Undo after Ctrl+S makes the opposite change, which again waits for Ctrl+S.
- **What a cell can't hold is refused while typing,** with the reason beside it: a formula that other cells share, a calculated column, a value of another kind. What a database refuses by itself, such as a number that is there already, is only known on Ctrl+S.
- **Rows of a sheet can't be removed or put in between,** as formulas would have to change with them; they can be emptied, and new ones go to the end. CSV and SQLite can.

**Formulas.** The last result is shown, and its source in the cell while that is edited. After a change, all results of the workbook are marked as perhaps old: which ones depend on it isn't known without calculating.
In the file they have to go. If they stay beside the request to calculate all again (`fullCalcOnLoad`), LibreOffice 26.8 shows the old ones as if they were right; without them it calculates. [T] So `xlsx` stays as it is there, and from the first change on
it's said under the name: "Saving removes 214 results until Excel or LibreOffice has opened the file". A formula without a result is shown as its source, pale.

### What a value is

- **Nothing is made into something else silently.** Excel turned names of genes into dates, and got settings against it in 2023 ([R](https://www.theregister.com/2023/10/23/excel_date_format_feature/)).
- **In a CSV all is text and stays so.** For sorting, filtering and which edge it stands at, a column *reads as* numbers or dates if all of its first 1,000 values do. The name of the column shows it, one can change it, and the file never knows. "007" makes a
  column of texts, and so does "1/2/2024", as nobody can tell whether that's January. What doesn't read as a number then comes after all that do. VisiData has the person say it for each column ([R](https://www.visidata.org/man/)); here that is only for when the guess is wrong.
- **What is typed** is what the cell was before, if it can be read as that. In an empty one it's a number only if the number would be written just like that, a date only as 2024-01-31, a formula after "=", and a text after "'" in any case.
- **Nothing and an empty text** look different in a database. Delete makes nothing.

### The control

`lua/ui/grid.lua` has what is active and chosen, the keys, widths and what stays in sight, and asks for rows. It knows neither files nor fonts, so a page runs the same code. `ui.things` gets it as the way a `table` is described; what now
chooses whole rows becomes a setting of it (`chooses = "rows"`), so there's one table, also for a folder, tasks and songs. A cell can have a thing in it, such as a picture.

- **Drawing.** In a window, the cells in sight are one drawing, and only what is typed into or has a thing in it is an element. Glide had an element for each: "Once you need to load/unload hundreds of DOM elements per frame nothing can save you"
  ([R](https://github.com/glideapps/glide-data-grid)). In a page it's a `table` with the rows and columns around what is in sight.
- **Scrolling** holds on to a row and a column. All rows have one height, a line of text. The thumb goes by the part of the whole that the source says. A browser can't show an element higher than about 33 million pixels, and those who recalculated the scroll
  position beyond that write "it will never feel natural" ([R](https://deephaven.io/blog/2022/01/24/displaying-a-quadrillion-rows/)). So a page of more than 500,000 rows has a bar of ours. *Not tried.*
- **Too long for its cell:** it goes on over empty cells beside it, as titles in sheets rely on that; else it's cut, and the active cell shows all of it.
- **Widths** are those that the file says, or by the names and the first rows read, up to 40 letters. They don't change while scrolling. By hand at the edge of a column's name; a double click fits it to what is in sight. They belong to the window, not to the file.
- **Staying in sight:** the names of the columns, and what the sheet says. "Keep in sight" does it for all above and before the active cell. If that takes more than half of the window, it scrolls along.
- **Chosen** are areas, each from one row and column to another, so a million rows are as quick as one. Sorting or filtering leaves only the active cell chosen, as the same area would have other rows in it.
- **A changed cell stays where it is,** also if it would now be elsewhere in the order or not fit the filter, until one asks again.
- **Sorting and filtering** are actions on a column: up, down, "only rows with this value", "only rows where…", which asks for a text, numbers or dates from and to. The conditions stand above the names, each can be taken out. Ctrl+F goes from one find to the
  next and leaves nothing out; it asks the source the same way.

**Keys.** Where ARIA's [grid](https://www.w3.org/WAI/ARIA/apg/patterns/grid/) and spreadsheets agree, that; where they don't, ARIA:

| key | |
|---|---|
| arrows, Page Up and Down, Ctrl+Home, Ctrl+End; Shift with them; Shift+Space, Ctrl+Space, Ctrl+A | both the same: moving, choosing on, the row, the column, all |
| Home, End | the ends of the row (ARIA). In Excel, End waits for an arrow |
| Ctrl+arrows | to the last cell before an empty one (spreadsheets; ARIA has nothing) |
| Enter, F2, or just typing, while edited | types into the cell |
| while typing: Enter, Tab, with Shift back; Escape; Alt+Enter | done and one further down or on; as it was; a new line |
| Tab otherwise | leaves the table (ARIA). In spreadsheets it goes one cell on |
| Delete | empties, while edited |
| Ctrl+Page Up, Page Down | the table before, the next one (spreadsheets) |

Ctrl+Space and Enter are taken in `everything.shipped`, for finding and "Done editing". A table needs them first.

**Copying** gives text with tabs, quoted as Excel does, HTML with a `table`, and our own form with the kinds of the values. One cell is just its text. Numbers are given in full, not as shown. **Pasting** takes the best of ours and the text. One value fills all that is
chosen; what is larger than the table adds rows if it can, and else says so and changes nothing. A formula is pasted as its result, as its references would mean other cells.

**Screen readers** get it as the table that lists are for Orca already, with each cell's column, row, value, whether it's a formula, chosen, or can't be changed. Cells aren't made for that. If nobody knows yet how many rows there are, it says that (`aria-rowcount="-1"`).

### Between the tables of a file

**A workbook or a database is a thing that has tables in it, as a folder has files.** So each table is a thing: it has a name and a window, can be found, copied and opened beside another, and there's nothing new to learn and no room taken by tabs.

- **Opening the file** shows the sheet that was open when it was saved, as the file says so. A database doesn't, so it shows its tables, each by its small look; with only one, that one. VisiData begins with the list, too ([R](https://www.visidata.org/man/)).
- **From one to the next:** Ctrl+Page Down; or the finder, where the tables of the file one is in come first; or up to the list. The name of the window says both: "Budget › Costs".

### What a sheet says of its look

Shown: formats of numbers (digits, thousands, percent, currencies, dates, negative ones), colors of the ground and the letters, bold, slanted, the edge it stands at, merged cells, widths, hidden rows and columns (as a line where they are; they can be shown), what stays in sight.
A dark look keeps a cell's own color and picks letters that can be read on it.

**Left out,** and said by the window if the file has it: colors by conditions, as these are often formulas; charts, pictures, notes and links; lists to choose from; borders, fonts, sizes, heights of rows; groups that fold; fractions as such. They stay in the
file untouched. Also not there: adding, removing and moving columns, joining tables, sums by group in the window.

### Small, in a folder

The first rows and columns in letters that can be read, about 6 by 3, and not a picture of the whole made small. CSV: the first 4 KB. SQLite: the first rows of its first table. xlsx: the list of the archive at its end, the workbook, the looks, and of the sheet and the texts only as
much from the beginning as these cells need. For that `Way.small` needs to read a part of the file; now it only has the beginning or all of it.

### In which order

1. The interface, the three impls, `tables/changed.lua`, conditions and order. 2. The control in a window: looking, moving, choosing, copying, widths; the small look. 3. Editing, pasting, saving, undo. 4. Looks of sheets. 5. Screen readers. 6. The page.

### What depends on the user

It would do what stands first.

1. **Changes in a database** wait for Ctrl+S like those in a file. Or is each one written as soon as one leaves the row, and undo takes it back there?
2. **A workbook opens** at its sheet, and a database with its list of tables. Or both with the list?
3. **Enter on a cell** begins typing once one edits, and does nothing while one only looks. Or does it go one down, as in Excel?
4. **After saving, results of formulas are missing** until Excel or LibreOffice has opened the file. Or should LibreOffice, if it's there, calculate a copy by itself, whose results are then shown and written? That starts another program with the file at each save.
5. **A CSV column that looks like numbers** is sorted as numbers, and a first row that looks like names becomes the names of the columns. Or is all text until they say otherwise?

How it looks is best settled on the first version.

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
