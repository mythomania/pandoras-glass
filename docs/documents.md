# Documents, tables, and help while writing

What docs/interfaces.md says holds here, too. This is what is particular to them, and why it is as it is.

| Interface | What it is for | Impls |
|---|---|---|
| `documents.document`: Reader, Document, Writer | what a text says and how it's built, changing it, making a new one | Markdown, HTML, Org, plain text, docx, epub, odt (all ours; odt is only read); pandoc; pdftotext; Tesseract |
| `documents.document_converter`: Converter | from one format to another | pandoc, LibreOffice, any Reader with any Writer |
| `documents.syntax`: SyntaxReader | how a program is built | tree-sitter, our own parser of Lua |
| `writing.language_assistant`: Helper | mistakes, completion, definitions, renaming | language servers, Hunspell, our type checker (types.md, "In an editor") |
| `tables.table`: Table, Tables | rows and columns | CSV, SQLite, xlsx |

Ordinary functions that work with any of them: `documents.document_diff` (two versions), `documents.text_merge` (two texts that came from the same one), `documents.searchable_text` (what is written in any file, for finding it: docs/finding.md), `writing.in_documents` (mistakes in a document),
`tables.list_rows`, `tables.group` and `tables.sort`.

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
the new text would be a list in Markdown, the change fails and says so. This is one function for all of them (`documents/source_mapped_document.lua`).

**What can't be changed in place has no `change`.** That is nil for what pandoc, pdftotext and Tesseract read, as they don't know where something came from, and for odt, whose reader does but has no writer yet.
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

**What a text becomes is made of functions, too.** `documents.block_conversion` has a type with one function for each kind of block, and one for each kind of mark. What they give can be anything: `pages.from_document` makes the elements of a page, `documents.html` texts. Their `create_…` functions take what the converters need, such as where a link leads, and give a new table each time. Whoever wants other pictures replaces `convert_picture` in it and keeps the rest. The checker refuses converters that lack a kind.
`from_document.page` and `html.serialize` only put these together. `from_document.convert_to_nodes` and `html.serialize_with` take all of it from whoever calls them: the converters, and what becomes of the notes.
`documents.nested_marks` makes a tree of a text and its marks, `documents.numbered_notes` numbers notes for a list at the end, and `documents.resolved_links` replaces what links lead to. The type of the result says so: `AddressedBlock(PageAddress)` isn't a `Block`, whose links are still as somebody wrote them.

**Kinds can be added without changing the library.** The types of blocks and marks take what is inside of them, so a `OneOf` can have others beside them. Its blocks can be inside of the library's, and the other way around:

```lua
--: function Chart(A) return { discriminator = "chart", bar_heights = List(Number), caption = List(ChartedBlock(A)) } end
--: function ChartedMark(A) return OneOf(documents.Look, documents.LinkOf(A), documents.NoteOf(ChartedBlock(A))) end
--: function ChartedBlock(A) return OneOf(documents.ParagraphOf(ChartedMark(A)), documents.ListBlockOf(ChartedBlock(A)), Chart(A)) end
```

A function for these handles its own kinds and leaves the others to the library:

```lua
if block.discriminator == "chart" then return create_chart(block, context) else return block_conversion.convert_block(block, converters, context) end
```

The library's functions only take the kinds that they know. So where a kind is forgotten, the checker names it. That is also true of finding notes in it (`documents.content_kinds`) and of replacing what links lead to (`documents.block_mapping`). Writers such as Markdown's refuse blocks with added kinds, until `block_mapping` has replaced those by some that they know.
`ui.markup` and `ui.markdown_elements` don't use any of this yet.

**Our Markdown** agrees with 596 of the 652 examples of CommonMark 0.31. What it reads in another way than the others: code with tabs right after the sign of a list
or a quote, rare names of signs in HTML, titles of links over several lines, HTML that is interrupted by empty lines.

## Tables

A database isn't a value: it's too large, and others write to it. So a Table is only asked for the rows that somebody wants to see, and `Tables.change` writes all changes at once, with what each cell was before. A row that somebody else has
changed since isn't changed, and then nothing is. Only the fields that are others are written: a CSV file keeps how it's quoted, a spreadsheet its looks.

Conditions are those of finding (`search.property`), and each column is a property. That a source and all others mean the same by them is why the interface says how values are ordered: nothing, false, true, numbers, moments, texts by their bytes, bytes.

What a table can hold is told in `kinds`: CSV has only texts, SQLite has numbers of 64 bits that a Number can't hold, a spreadsheet has moments and formulas. A value that a table can't
hold fails, also where a column of SQLite would silently make another one of it. Nothing here calculates: when a cell of a spreadsheet changes, the results of
all formulas are gone until a program has calculated them again.

A row of a spreadsheet can't be removed: whatever speaks of the rows below it would have to change with it.

## Seeing, moving through and changing tables

Built: the interface and what is behind it; the control in a window for viewing, sorting, filtering, finding, copying, editing and saving; the formatting of sheets; the view in the app (`pdog/viewers/table.lua`) and the previews in folders. Not yet: the page. **[T]** tried or measured here, on a Ryzen 9 9900X while other work ran, with files made for it; **[R]** read in the source named; **[M]** from memory; the rest is concluded. What depends on the user is at the end.

### Asking for the rows that are in sight

- **A place is a row, not a number:** the first or last ones, those before, after or from a row, or about a part of the whole, for the scroll bar. SQLite: "OFFSET requires time proportional to the offset value" ([R](https://sqlite.org/rowvalue.html)); it
  advises to remember the last row that was seen. The views here hold on to an item anyway. How many rows there are is a question of its own, and nothing waits for it. Sorting and filtering say how far they are after 0.4 s, and can be canceled with Escape or a button; the rows from before stay in sight until then. [T] A million rows of CSV (43 MB) take 6 to 9 s, in slices of 6 ms, and the longest anybody else waited was 0.1 s. A million rows of SQLite take 2 s, in a process of its own, which can't say how far it is.
- **An order that the source can't walk,** as there's no index for it, and conditions are answered once, and the keys of the rows are kept as long as the Table is. Then each part is as quick as the first. For a million rows in SQLite: 260 ms once, instead of
  56 ms for each part. [T]
- **A column has an `id`:** its name, or with its letter if the name is empty or there twice. That is the property's name in a condition.
- **Nothing in it needs the same computer:** one question for what is in sight and a screen on each side, and one answer. While it's under way, cells are empty and one can go on moving; answers for what is out of sight again are dropped.

| | the end | sorting and filtering |
|---|---|---|
| **SQLite** | without reading what is between: the last 40 by key of a million take 1 ms, and the first question 3 ms, with starting the process [T] | in SQL. A text that isn't ASCII is folded otherwise here than there, so SQL gives such rows as candidates, and `property.fits` decides. The answer is the same as everywhere. A million rows are sorted in 1.5 s, and searched for a text in all their columns in 7 [T] |
| **CSV** | needs one pass over the file: whether a line end is one depends on all quotation marks before it. The first rows are there at once, the pass goes on beside it (58 MB: 0.5 s in plain Lua [T]), and leaves where each 64th row begins. The file needn't fit into memory | by going through it once, in slices (`tables/sequential_table.lua`) |
| **xlsx** | needs one unpacking of that sheet, as deflate only goes forward; not of the others | the same |

A sheet over 256 MB unpacked (`file.MOST_AT_ONCE`) isn't read further, and says so. A Table shows the file as it was when it was opened.

### A database of somebody else

SQLite is C, and the file can come from anybody. So it's opened by the `libsqlite.so` that comes with the program, in a process that is locked in (`library_process/database.lua`, `tables/sqlite_apart.lua`): it reaches the file and what SQLite keeps beside it, and no network. No `sqlite3` has to be installed.

- **Looking can't write.** The kernel doesn't let that process, and it's opened only for reading. A change has a process of its own, which gets the directory, as SQLite makes a journal there, and ends with it.
- **What the file brings** can't do anything outside of it: no function that does is there, SQLite is built with `trusted_schema` off, and extensions can't be loaded. A trigger that wants more makes the change fail, and nothing of it is written. A view that asks for a function that isn't there can't be opened, and says so; the other tables can. [T]
- **Two lanes:** what somebody who moves through a table waits for, and what can go through all rows, such as counting and sorting. Each has a process, which ends 5 s after its last question. SQLite can't be told anything while it works, so stopping ends the process. [T]
- **A write-ahead log** needs files beside the database even for reading. If another program has it open, they are there. If nobody has, it's read without them; if there's a log that a stopped program has left, with it. Nothing is written in either case. [T] If a program begins meanwhile, a new process is started, once, and then it's "not now". What another program has saved only in the log is seen as well: the log is followed, and the database is read again, at most once a second.
- **Not there:** tables of the modules FTS3, FTS4 and R*Tree, which our SQLite is built without; they say so when they are opened. The content of more than 16 KB of bytes: only their size is read, and such a cell can be replaced, but not copied. After a program was stopped in the middle of a change without a write-ahead log, only one that may write can take that back, so it's said, and not done by looking. Encrypted databases. On Windows nothing can lock a process in yet, so databases don't open there.
- Foreign keys are kept while something is changed, as the database says so: a row that others belong to can't be removed, or they go with it.

### Changing: beside the table, until Ctrl+S

**What was changed lies over the table** (`tables/table_edits.lua`, for every Table): which cells, new rows, removed rows. It's what "Edit" writes to, each action is one step of undo, also a pasted area, and it's kept over a new start as texts are. No impl knows
of it. On Ctrl+S all of it goes in one call:

```lua
-- For each table by its name: changed rows with what they were and are, new rows with the row that they come before, removed rows.
Tables.what_is_lost(changes, told)   -- a list of losses, without writing anything
Tables.change(changes, told)         -- all or nothing; tells how rows are called now, if they are called otherwise
```

- **If somebody else has changed the file or the database,** the rows that are still as they were seen don't mind. For those that aren't, nothing at all is written, both values are shown, and one chooses.
  All that was seen of a row is compared, not only the cells that were changed. Where a key says only where a row is (CSV, sheets), the row is looked for by what was in it, so a line that somebody put before it isn't a conflict.
- **What isn't saved is seen:** a bar beside the row, a corner in the cell, a line through a row that will be removed; it stays there until it's saved. The bar and the corner have another color where somebody else has written.
- **A loss is known soon after the change that brings it,** and said from then on (`changed.lost`). If saving finds one that hasn't been said, it says it and writes nothing; done again, it writes.
- **Who writes needn't be this.** The control gives what is typed to `tables.Writes`: these cells, these rows, each call one step to undo. `changed:writes()` is one; a file of JSON has its own.
- **A database: the same.** All changes of all its tables are one transaction on Ctrl+S. Until then nothing is locked and nobody else sees anything of it. DB Browser for SQLite works that way for the person, too, but inside an open transaction
  ([R](https://github.com/sqlitebrowser/sqlitebrowser/wiki/Transactions)), which keeps other programs from writing [M]. Undo after Ctrl+S makes the opposite change, which again waits for Ctrl+S.
- **What a cell can't hold is refused while typing,** with the reason beside it: a formula that other cells share, a calculated column, a value of another kind. What a database refuses by itself, such as a number that is there already, is only known on Ctrl+S.
- **Rows of a sheet can't be removed or put in between,** as formulas would have to change with them; they can be emptied, and new ones go to the end. CSV and SQLite can.

**Formulas.** The last result is shown, and its source in the cell while that is edited. After a change, all results of the workbook are pale and slanted, as they may be old: which ones depend on it isn't known without calculating.
In the file they have to go. If they stay beside the request to calculate all again (`fullCalcOnLoad`), LibreOffice 26.8 shows the old ones as if they were right; without them it calculates. [T] So `xlsx` stays as it is there, and from the first change on
it's said under the name: "Saving removes 214 results until Excel or LibreOffice has opened the file". A formula without a result is shown as its source, pale.

### What a value is

- **Nothing is made into something else silently.** Excel turned names of genes into dates, and got settings against it in 2023 ([R](https://www.theregister.com/2023/10/23/excel_date_format_feature/)).
- **In a CSV all is text and stays so.** For sorting, filtering and which edge it stands at, a column *reads as* numbers or dates if all of its first 1,000 values do. The name of the column shows it, one can change it, and the file never knows. "007" makes a
  column of texts, and so does "1/2/2024", as nobody can tell whether that's January. What doesn't read as a number then comes after all that do. VisiData has the person say it for each column ([R](https://www.visidata.org/man/)); here that is only for when the guess is wrong.
- **What is typed** is what the cell was before, if it can be read as that. In an empty one it's a number only if the number would be written just like that, a date only as 2024-01-31, a formula after "=", and a text after "'" in any case.
- **Nothing and an empty text** look different in a database. Delete makes nothing.

### The control

`lua/ui/grid.lua` has what is active and chosen, the keys, widths and what stays in sight, and asks for rows. It knows neither files nor fonts, so a page runs the same code. `lua/ui/grid_shown.lua` draws it in a window and has the pointer. `ui.page_description` gets it as the way a `table` is described; what now
chooses whole rows becomes a setting of it (`chooses = "rows"`), so there's one table, also for a folder, tasks and songs. A cell can have a thing in it, such as a picture.

- **Drawing.** In a window, the cells in sight are one drawing, and only what is typed into or has a thing in it is an element. Glide had an element for each: "Once you need to load/unload hundreds of DOM elements per frame nothing can save you"
  ([R](https://github.com/glideapps/glide-data-grid)). In a page it's a `table` with the rows and columns around what is in sight.
- **Scrolling** holds on to a row and a column. Rows can differ in height (`rows.ht`, wrapped texts), and nobody goes through those before to know where one is: heights are only added up for the up to 800 rows that are here, and where these are in the whole is
  a part of the whole, by rows, as the source says. So a jump is as quick as with one height, and the thumb is off by as much as the rows before differ. A wrapped text is as high as its lines in the width that its column has; that is only measured for rows that are here. The thumb goes by the part of the whole that the source says. A browser can't show an element higher than about 33 million pixels, and those who recalculated the scroll
  position beyond that write "it will never feel natural" ([R](https://deephaven.io/blog/2022/01/24/displaying-a-quadrillion-rows/)). So a page of more than 500,000 rows has a bar of ours. *Not tried.*
- **Too long for its cell:** a text goes on over empty cells beside it, as titles in sheets rely on that; else it's cut. A number or a date is never cut, as a part of it is another one: it shows as "####", or with fewer digits behind the point where a sheet doesn't say how it's to be written, as spreadsheets do. The active cell shows all of it.
- **Widths** are those that the file says, or by the names and the first rows read, up to 40 letters. A column gets wider if what comes needs it, as a number that is cut is another number, and never narrower by itself. By hand at the edge of a column's name; a double click fits it to what is in sight. They belong to the window, not to the file.
- **Staying in sight:** the names of the columns, and what the sheet says. "Keep in sight" does it for all above and before the active cell. If that takes more than half of the window, it scrolls along.
- **Chosen** are areas, each from one row and column to another, so a million rows are as quick as one. Sorting or filtering leaves only the active cell chosen, as the same area would have other rows in it.
- **A changed cell stays where it is,** also if it would now be elsewhere in the order or not fit the filter, until one asks again.
- **Sorting and filtering** are actions on a column: up, down, "only rows with this value", "only rows where…", which asks for a text, numbers or dates from and to. Tables have the same controls beside the window as folders (`pdog/grid_choosers.lua`). "Filter" offers the columns, a text field for the selected one, and its 10 most frequent values among the loaded rows, because reading all of them could take minutes. While rows are filtered out, the control stays visible without hovering and shows "5000 of 20000 · city is “Oslo”" with a ✕, so that no one takes the visible rows for the whole table. Pointing at a column name shows an arrow that sorts by the column, and pressing it again reverses the order. Clicking the name itself selects the column, as in other spreadsheets. Ctrl+Shift+L opens the filter, as in Excel, because Ctrl+F goes from one find to the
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

Ctrl+Space and Enter are taken in `pdog.default_configuration`, for finding and "Done editing". A table needs them first.

**Copying** gives text with tabs, quoted as Excel does, HTML with a `table`, and our own form with the kinds of the values. One cell is just its text. Numbers are given in full, not as shown. **Pasting** takes the best of ours and the text. One value fills all that is
chosen; what is larger than the table adds rows if it can, and else says so and changes nothing. A formula is pasted as its result, as its references would mean other cells. LibreOffice also gives the exact day of a date, which is used instead of the displayed text, because 1/2/2026 is a different day in different countries. A workbook without a date format gets one when a date is saved in it; otherwise the date would appear as a number.

**Cutting** leaves the cells where they are, dimmed, until they are pasted, as with files. This way nothing is lost if they never are, or if they are pasted in another program. Moving them within a table is one step to undo. Escape, copying something else, and sorting, filtering or changing the table end the cut; pasting then copies the cells.

**A CSV or TSV file is a table and a text.** "Show as text" and "Show as table" (Ctrl+T) switch, as for data files, and `default_view` in the settings says how such files open. What isn't saved goes along. To the text, the changed cells are typed as one step, so that all else in the file stays as it was written. To the table, the text is a draft which the table reads instead of the file (`pdog/draft_file.lua`); the draft survives a restart, and saving writes it. If another program changes the file meanwhile, one chooses which version to keep. Steps in the text can be undone in the text, and those in the table in the table, as long as the text wasn't changed between. A file without any cell opens as text. As text it can have up to 100 MB, like any other.

**Files that aren't UTF-8** ("Texts in other encodings" below) are converted as a whole when they're opened, as the table needs UTF-8 and reads the file in parts. If the first such character is only found while the rows are counted, the table is opened again.

What is copied and pasted in the same table stays the kind that it was. Between two windows, our own form (`tables/clipboard_cells.lua`) keeps the types; a program that only takes HTML is told which cells are text, so "007" stays text there, too. From other programs, a table in HTML is pasted as cells (`tables/html_cells.lua`), if there is nothing but that table; else the text is. LibreOffice and Excel say there which cells are texts, and LibreOffice the numbers as they are and not as they are shown. The page is read only as text: nothing runs, nothing is loaded, and what begins with "=" stays a text, since a formula could send cells to somebody.

**Not there while editing:** cells beyond the last column, and dragging a corner to go on with a row of numbers. More than 100,000 cells at once are refused.

**Screen readers** get it as the table that lists are for Orca already, with each cell's column, row, text, whether it's chosen, and what isn't saved about it (`controls.Cells`). Cells aren't made for that; those that are here are asked for when a reader wants them. If nobody knows yet how many rows there are, it says that (`aria-rowcount="-1"`). *Not there:* whether a cell is a formula or can't be changed. *Not tried* with a real reader, only as AT-SPI answers.

### Between the tables of a file

**A workbook or a database is a thing that has tables in it, as a folder has files.** So each table is a thing: it has a name and a window, can be found, copied and opened beside another, and there's nothing new to learn and no room taken by tabs.

- **The list** is a table itself (`tables/table_names.lua`), whose rows are the names; Enter opens one.
- **Opening the file** shows the sheet that was open when it was saved, as the file says so. A database doesn't, so it shows its tables, each by its small look; with only one, that one. VisiData begins with the list, too ([R](https://www.visidata.org/man/)).
- **From one to the next:** Ctrl+Page Down; or the finder, where the tables of the file one is in come first; or up to the list. The name of the window says both: "Budget › Costs".

*Built so far:* one window for the file, with a pop-up menu for the table above the cells, Ctrl+Page Up and Down, and "Show all tables" for the list. Changes in all its tables are saved together. A table isn't a thing of its own yet, so the finder doesn't know it and it can't be opened in a second window.

### What a sheet says of its look

Shown: formats of numbers (digits, thousands, percent, currencies, dates, negative ones), colors of the ground and the letters, bold, slanted, the edge it stands at, merged cells, widths, hidden rows and columns (as a line where they are; they can be shown), what stays in sight.
A dark look keeps a cell's own color and picks letters that can be read on it.

**Left out,** and said by the window if the file has it: colors by conditions, as these are often formulas; charts, pictures, notes and links; lists to choose from; borders, fonts, sizes of letters; groups that fold; fractions as such. They stay in the
file untouched. Also not there: adding, removing and moving columns, joining tables, sums by group in the window.

### Small, in a folder

The first rows and columns in letters that can be read, about 6 by 3, and not a picture of the whole made small. CSV: the first MB, by which it is also guessed what the columns read as. SQLite: the first rows of its first table. xlsx: the list of the archive at its end, the workbook, the looks, and of the sheet and the texts only as
much from the beginning as these cells need (256 KB at once). It is the same control with small letters (`small` in `ui.grid_shown`), that asks for as many rows as are in sight and for nothing else: neither how many there are nor the widths and merged cells of a sheet, which can stand after all rows. `tables/table_preview.lua` reads 14 rows of 10 columns into memory and closes the file; if the first table of a database is empty, it tries the next ones, up to 5. After 4 seconds a preview is given up.

### In which order

1. The interface, the three impls, `tables/table_edits.lua`, conditions and order. 2. The control in a window: looking, moving, choosing, copying, widths; the small look. 3. Editing, pasting, saving, undo. 4. Looks of sheets. 5. Screen readers. 6. The page.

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
`writing/lsp.lua` makes a Helper of a language server, and `writing/language_server.lua` a language server of any Helper.

A Helper is told the text, as it need not be in a file yet. What it finds in other files it names as they are called in the folder that it was handed.

**A problem belongs to one version of a text**, and a server says by itself, late, what it found. One that names the version is taken at its word, and one that can be asked is asked. harper-ls does neither, so nobody can know
which version it means once it has seen two. For each changed text whose problems are asked for, another harper-ls is started then, which only ever sees that version: a process each time, but no guess. An answer to a question is
only told if no text that it is about has changed since. That of Lua says nothing if nothing is wrong. Nobody knows then, so `list_problems` tells "not now".

**Servers for code** are found and started by `pdog/startup/code_help.lua`; the editor only gets their Helpers. Each is one file in `writing/language_servers/` and one line of `code_help` in the settings. An entry is there only if the real server was tried shut in.

| entry | for | without more |
|---|---|---|
| `clangd` | C, C++ | uses in files that aren't open need a `compile_commands.json`. Headers that only another compiler knows aren't found |
| `typescript` | TypeScript, JavaScript | `tsc` of version 7 or later, as installed for the person; one in the project isn't used |
| `nixd` | Nix | what is in the file; it isn't given nixpkgs, so it doesn't know packages and options |
| `pdog_lua` | Lua in a copy of this repository | that copy's own checker (types.md, "In an editor") |

- **One server for each folder that belongs together,** shared by its open texts: the nearest folder above the file with `.git`, else with a file that the entry names, else the file's own. Never the home folder or one above it.
- **It starts** with "Edit" or when a definition, uses or suggestions are asked for, not by opening a file or resting the pointer on it. It ends with the last window of a text that it has open.
- **What it gets:** the folder and the system's programs and libraries, for reading, and no network. `/tmp` is its own and is gone with it, so an index is made anew each time. Each of its processes has `max_server_memory_mebibytes`.
- **Files that others change** are told to it, in up to 4096 folders, without hidden ones and those in `.gitignore`.
- **If it's missing, slow or broken,** typing goes on, and "Go to definition" says why there is no answer. After three unexpected ends within a minute it isn't started again until the minute is over.

**"Go to definition" (F12) and "Find uses" (Shift+F12)** ask all Helpers of the text. One place is gone to; several are a list, which can be searched by text and file name. Another file opens in a window of its own. Back and Forward (Alt+Left, Alt+Right) lead through these places first (`pdog/text_navigation.lua`). A definition outside the folder, such as in a system header, isn't opened, and that is said.

**Servers that need more** have no entry. What they would need is from their documentation and source; none of them was tried.

- **rust-analyzer** runs build scripts and macros of the project by default, and [says that it assumes all code is trusted](https://rust-analyzer.github.io/book/security.html). It would need the Rust toolchain, the downloaded crates and a folder to build in.
- **gopls** runs `go list`, with [the network off for loading](https://github.com/golang/tools/blob/master/gopls/internal/cache/snapshot.go). It would need the Go toolchain and the downloaded modules for reading, and a cache that it can write.
- **pyright** [starts the Python interpreter](https://github.com/microsoft/pyright/blob/main/docs/import-resolution.md) to find installed packages. It would need the project's environment, which often is outside the folder.
- **lua-language-server** writes its log and library definitions [beside itself](https://luals.github.io/wiki/usage/) unless told otherwise, and can load [plugins written in Lua](https://luals.github.io/wiki/plugins/).

Allowing more for one trusted folder isn't built. It would be a setting by folder that names what is allowed there: other folders for reading, one for writing, the network. It can't be in a file of the folder, as that comes from the same stranger.

## Data files, and settings

**Built, up to 4 MB: JSON** (also with comments, and with one value on each line), **YAML, TOML, INI, `.env`, `.desktop`,** units of systemd and `.properties`, **and the look as settings.** All else here is designed. What differs from the design is said at the steps below. CSV is a table, and any of them as text is the text control. **[T]** tried here, on a Ryzen 9 9900X while other work ran; **[R]** read in the
source named; **[M]** from memory; the rest is concluded. What depends on the user is at the end.

That settings are data with a description of what is allowed, and so need no editor of their own, is an LLM's conclusion. The user hasn't confirmed it.

### What one sees and does

**A data file opens as what is in it:** a line for each entry, its name on the left and its value on the right, further in for each level. Lists and records open and close; a closed one shows how it begins and how many are in it. Comments stand
where they are in the file, pale. A list of records can be shown as a table ("Show as table"). "Show as text" and "Show as tree" (Ctrl+T) change to the other in the same window, at the same entry. A ComfyUI workflow can also be shown as a graph (docs/metadata.md). Both can also be open side by side.

**While it's edited** ("Edit", as everywhere), each value is changed in its place, by what it is: yes or no by a press, one of several by picking, a number, a text or a color by typing. What is typed stays the kind that it was, if it can be read
as that; "Change to text" and "Change to number" change the kind. Entries are added, renamed, moved, copied and removed, one or several, and all of it is an action like any other. What is pasted is read as this file's language, else as JSON, YAML or TOML, and written as this file writes it; into INI and its like only what is written so.

| key | |
|---|---|
| Up, Down, Home, End, Right, Left | as in ARIA's [treegrid](https://www.w3.org/WAI/ARIA/apg/patterns/treegrid/): to the next, the ends, open, close or to the one that it's in |
| F2, Enter; Escape | type into the value, done; as it was |
| Alt+Up, Alt+Down | moves the entry |
| Insert | adds one: its name, Enter, its value. Into what is open or empty, else behind where one is |
| F8 | the next mistake |
| Ctrl+E, Escape | done editing |
| Delete; Ctrl+C, X, V; Ctrl+F; Ctrl+Z; Ctrl+S | as everywhere |

F2, Enter, Delete and copying are the tree's as long as it has the keys, and not the window's: Delete would otherwise put the file in the trash (`Input:uses`). While it's only looked at, they say so. Where one is, `services.web.ports[0]`, stands above and can be copied. A screen reader hears name, value, kind, level, which of how many, what is
wrong and the explanation.

**With a description,** what isn't set is there as well, pale, with what holds then; typing into it sets it. An explanation shows at the entry one is on. What is wrong or missing is marked at its place, and "Next error" goes there.

**Changing many:** "All like this one" at a value makes a path with a star, `services.*.image`. Conditions narrow it, such as `replicas` from 3 on. Then what to do: set, add beside, rename, replace a part of the text, remove. A list shows each place
with what is there and what will be there; each can be left out. It's the same form and the same view as for all edits that aren't made yet, such as renaming in many files; who works on the text control designs it. Doing it is one step of undo. Conditions are those of finding (`search.property`), each entry being a property by its path from the item, so there's no second way to look for
things. Typed, it's written as JSONPath (RFC 9535), as far as that says the same.

### What is kept, and how

**The text is the only truth.** The structure is read from it, and what is done in the structure becomes an edit of the text, with several parts if need be (`text.edit`). So one undo, one Ctrl+S, what is kept over a new start, and what happens if
somebody else has changed the file come from the text, and nothing here writes a file. It's also why all that isn't changed stays byte by byte: nothing ever writes the whole file from values.

**A language** (`data/language.lua` has the interface; `json.lua`, `yaml.lua`, `toml.lua`, `ini.lua`) knows how it's written, and nothing else does; `data/languages.lua` knows which one a file is in, by its name. A value is its source, never a Number: 1.0, 1e3 and 12345678901234567890 stay as they are.
JSON is read where it's looked at. The others are read into a tree that `data/syntax_tree.lua` compares before and after each edit; from 32 KB on in parts (see “Large files”). `data/rules.lua` says what a description means for what is there, for the tree and for the text.

- **A new or changed value is written as its neighbors are:** quotes, spaces, one line or several, a comma after the last. If there are none, as the rest of the file.
- **The result is read again before it counts,** and has to say what was meant and leave all else as it was (as `documents.source_mapped_document` does). If it doesn't, nothing is done, and the reason is said.
- **What goes along is said by the action:** "Delete “port” and its comment". Typing into a value that stands for another (`*name`) says that it's replaced here only; the one that others use says in how many places, and can't be removed. TOML has no null: it's refused where
  it's typed or pasted.
- **YAML is read as 1.2,** so `no` is a text. Readers of 1.1 take it for false and `22:22` for 1342 ([R](https://ruuda.nl/2023/the-yaml-document-from-hell)), and a file doesn't say who will read it. So a new text that either would take for something else
  gets quotes, and one that is there already is marked as a doubt.
- **A mistake** takes only the entry that it's in, which shows its source and can be typed right there. All else can be used. A bracket or a quote that is missing can reach to the end of the file; then it's shown at the one that was never closed.

**Tables refuse what they can't write safely,** with the reason: a value that other places share (`&name`) is edited in the tree, as each of them would change; so is a row that takes entries from another (`<<`), whose cells for those are empty. New lines end as the others in the file do, and a file without a line end at its end stays so.

**One reader of YAML instead of three** (`data/yaml_read.lua`). Before, `net/yaml.lua` gave values without places, and makes 1 of `1.0` and 1.2345678901234567e+19 of `12345678901234567890` [T]. `kernel/yaml.lua` joins the lines of a text after `|` into one, and of a key that is
there twice it takes the second [T]. `notes/front_matter.lua` looks for lines by itself. The new one knows places and sources; it gives the first two their values and the third its places. `web/json.lua` stays: it's for what comes from strangers, and refuses on
purpose.

### Large files

What is in sight is read, and what was changed. For that, the tree of pieces that the text has can also keep what each piece means for the structure, for each state that it can begin in, such as within a text: how it changes the depth, the
lowest depth in it, and how many commas are there. The branches add that up, so "item 40,000", "what is around this place" and "where does this end" go down the tree. In YAML the depth is how far in a line begins.

| JSON in pieces of 1 KB, plain Lua [T] | 2.2 MB | 57 MB, 500,000 records |
|---|---|---|
| read for the first time | 31 ms | 0.75 s, to be done in slices |
| put right after a change in one piece | 14 µs | 14 µs |
| memory besides the text | 0.4 MB | 6 MB |

**Built for JSON** (`data/brackets.lua`), with commas and what is irregular in each piece, but only for the state that it really begins in. A list of 32 KB or more, and a file with a value on each line, is read only where somebody looks, as long as it's plain: no comments of its own and nothing missing. All else is read a whole list or record at a time, passing over what is
in brackets there. The tree makes a line only once it's asked for (`data/data_outline.lua`), and mistakes that are known are carried on after a change, by looking around it. Tried without a window, with 50 lines read again after each change [T]:

| | 1 MB | 4 MB | 57 MB |
|---|---|---|---|
| list of records, first look | 4 ms | 11 ms | 160 ms |
| change a value, delete, move, undo | 1 to 2 ms | 1 to 2 ms | 1 to 2 ms |
| look for all mistakes, in slices of 4 ms | | 1 s | |
| 17,000 and 68,000 names in one record, a change | 40 to 80 ms | 0.2 to 0.4 s | |

It was compared with the reader before it on random texts and changes, also broken ones: the same. What does grow with the file: the first reading; a quote or `|` that is opened and not closed, as it changes what all that follows means; and looking for errors, which is done in slices of 4 ms, in files of any size. It stops when the text changes and goes on 0.3 s after the last change; until then the last number stays.
A file opens up to 4 MB now, which is the limit of `pdog/open_text.lua`.

**YAML, TOML and INI** (`data/safe_split_points.lua`, `data/incremental_tree.lua`): a text from 32 KB on is cut in front of entries whose line can't belong to anything above, into parts of 8 KB or more, also inside of a long entry. A part is read when somebody looks at it, up to 8 are kept, and a change reads only its own one again. With 4 MB of each [T]:

| | first reading | change a value | memory besides the text |
|---|---|---|---|
| YAML, 98,000 records in a list | 0.2 s | 3 ms | 35 MB |
| YAML, a pnpm lockfile; Kubernetes | 0.2 s; 0.14 s | 3 ms | 27 MB; 25 MB |
| TOML, a Cargo.lock | 0.12 s | 3 ms | 26 MB |
| INI, 30,000 sections | 0.13 s | 1 ms | 38 MB |

It was compared with reading the whole on random texts, edits and typing: the same, except that broken text can be split into entries in another way, and INI refuses a few additions at the end of the file less or more often. *Where the whole is still read after a change,* 0.2 to 0.7 s for each MB:

- YAML with an alias (`*name`), as it means what stands anywhere above; with `%` directives or tabs in the indentation; with a name twice, or lines that begin less far in than others of the same.
- TOML whose tables of one name stand in several places, as `[a.b]` can come in any order. A Cargo.lock and most settings are in order.
- One entry of 64 KB or more without any in it that begin on lines of their own, such as a long list in brackets.
- Once for a change that isn't inside of one entry: the name of a TOML table, or adding and deleting next to a long entry.

Those that can't be cut open as text beyond 450 KB of YAML, 350 KB of TOML and 750 KB of INI, as before; the others up to 4 MB as a tree.

### What is allowed

One form for all, `net.service_types`, which `net/schema.lua` already makes of JSON Schema, with explanations and defaults. Our own types come from the annotations (`web/type_descriptions.lua`). These have neither limits nor explanations nor defaults: the first two are said
beside the type, and the default is what ships.

Built, in the tree (`data/schemas.lua`, `schema_names.lua`, `description.lua`):

- **Which schema a file has** is as in VS Code and its YAML extension ([R](https://github.com/microsoft/vscode-json-languageservice/blob/main/src/services/jsonSchemaService.ts), [R](https://github.com/redhat-developer/yaml-language-server/blob/main/src/languageservice/services/yamlSchemaService.ts)): what the file names itself
  (`# yaml-language-server: $schema=`, `#:schema` in TOML, then `$schema`), then `schemas.files` in the settings, then SchemaStore's list. Only the highest applies; if several of its patterns fit, all their schemas do. *Different from VS Code for JSON,* which joins the settings with what extensions bring: a wrong entry in the list couldn't be corrected then.
  *Different, too:* in the settings it's a pattern and its schema, without "!"; "none" takes the schema away. "Choose schema…" writes there and never into the file.
- **The list ships,** so no name of a file is sent anywhere: 1514 addresses with 3235 patterns, 32 KB. `bin/luajit lua/data/from_schemastore.lua` makes it again; as each update adds that much to the history, only when there's a reason. Looking a name up takes 2 to 3 ms [T].
- **From the network only when the person says so,** with the whole address in sight, as a file from somebody else can name any address and so learn that it was opened. "Always download from…" holds for a site, and is in the settings. Where an address leads elsewhere, or a schema refers to others, that is asked for as well. Only over TLS. It's kept in the cache
  then, and gotten again with "Update schema". A schema on this computer is read as data; what it refers to is asked for like all else.
- **Never from this computer or the local network because a file says so,** only if the person entered it: checked for the name, for each address that the name turns out to have (it connects to the very ones that were checked), and after redirections (`linux/tcp_client.lua`, `net/dns.lua`).
- **It never stands in the way:** what doesn't fit is marked, and can be written. `schemas.on` and `schemas.formats` turn it off, as a whole or by format.
- **What isn't checked is said** by "Next error" once there is none: `pattern`, `if`, `not`, `multipleOf`, `uniqueItems`, `contains`, `dependencies` and others, and which of several `patternProperties` a name fits. Records with more than 1000 entries aren't compared with what they could be.
- **What isn't set** is seen with "Show unset fields".

**In the text** the same is a Helper (`data/completion.lua`, for `writing/language_assistant.lua`, as language servers are): problems, with the choices as fixes; names and choices that can be there; and what they are for. To complete, it puts a word in that isn't in the text and reads that, so it works with a bracket, a value or a colon missing, the same way for each format. What the description finds is a doubt, what can't be read is a mistake.

It's shown as everything that a Helper says, see “What is shown of a server's help”; the schema to download is offered above the text.

*Missing:* offering the names and values that other items of a list have; schemas written in YAML.

- **It's a Helper** (`writing.language_assistant`: problems, completing, explaining), so the text control has all of it, too, with the same words.

### Settings

**The program's own** are `settings.toml` with a description (from `pdog/settings_schema.lua`). "Settings…" opens it as any other data file: all that can be set, what holds now, what is changed, with colors as colors.

- **Tried at once, and not written:** as long as something is in the text that isn't in the file, the program goes by the text. A value that isn't allowed is marked, and what held before stays for that one; the rest holds.
- **Written once,** on Ctrl+S or when the settings are closed. Actions such as "Make window more transparent" change the same text by path, which is written 3 seconds after the last one, or when the program ends. Until then it's kept with
  the state that brings windows back.
- **What somebody else writes meanwhile isn't lost:** both sets of changes are joined by path (`data/setting.lua`). Only where both changed the same setting, both values are shown and one version is chosen; if no window shows the file, what was changed here stays, and that is said. It's the same for any data file; for other texts, `documents.text_merge` can do it by words and lines.
- **If the file can't be written,** it says so before one begins, and where the file comes from. What is tried holds anyway, and "Copy changes as JSON" gives the lines to put in. A link that leads to a file that can be written is written there.

**Of other programs** (`settings.setting`: git, GSettings, sysctl) it's the same structure over another source: names and values, what is allowed, and for each where it comes from, what counts more, and when it takes effect. They can't be tried without
writing them, as only their program can apply them. So changes wait for Ctrl+S, which shows what will be set where. Many settings of programs are just data files, and need nothing but a description. What NixOS, Ansible and OpenTofu make real
(`declared`) stays a plan to look at first; a file in Nix is a program, and is seen as text.

### What others do, and what is said of them

| | what is good, and what is said | ours |
|---|---|---|
| jless | moves through JSON and YAML; a "command-line JSON viewer" ([R](https://github.com/PaulJuliusMartinez/jless)) | also changes it. *Not better:* theirs runs in any terminal |
| fx | JavaScript over the data. Editing in place was asked for ([R](https://github.com/antonmedv/fx/issues/329)). YAML goes through values, so very large numbers became texts ([R](https://github.com/antonmedv/fx/issues/469)) | changes the file, and never a number that wasn't touched. *Not better:* theirs can calculate anything |
| Dadroit | "2GB per second file read", and as much memory as the file is large ([R](https://dadroit.com/)); the page speaks of no editing | the index is a tenth of the file, and it edits. *Not better:* the first reading is about 25 times slower than what they say |
| VS Code, settings | search, explanations, "modified", applied at once. Some can "only be edited in `settings.json`" ([R](https://code.visualstudio.com/docs/configure/settings)); names within such values aren't searched ([R](https://github.com/microsoft/vscode/issues/45363)) | nothing has to be done in the text, however deep. *Not better:* its extensions describe their settings there |
| VS Code, JSON | completes from descriptions, fetched by itself from trusted sites; outline and folds end at 5,000 ([R](https://github.com/microsoft/vscode/blob/main/extensions/json-language-features/package.json)); "limited support" for the two newest drafts ([R](https://code.visualstudio.com/docs/languages/json)) | no such end, and asks before fetching. *Not better:* it knows many files by their names; see the questions |
| Taplo | completes and formats TOML. Its author left it, and calls finding what a description says of a place "quite buggy" ([R](https://github.com/tamasfe/taplo/issues/715)). Tombi's author says that it deletes parts of an unfinished file when formatting ([R](https://tombi-toml.github.io/tombi/main/docs/reference/difference-taplo/)) | an unfinished file loses nothing. *Not better:* ours doesn't format a file |
| yq | one language for many formats. Keeps comments and spaces "as much as possible, but it does not handle all scenarios" ([R](https://github.com/mikefarah/yq)) | keeps all bytes that weren't meant. *Not better:* in scripts |
| ruamel.yaml | keeps comments and order; "individual indentation of lines is not preserved", and removing keys can lose comments ([R](https://yaml.dev/doc/ruamel.yaml/overview/)) | both are kept, and what is lost is said before |
| CUE, Dhall | in CUE a type is a value, so limits, defaults and data come together in any order ([R](https://cuelang.org/docs/concept/the-logic-of-cue/)); what Dhall accepts never fails and always ends ([R](https://docs.dhall-lang.org/discussions/Safety-guarantees.html)) | *not better:* they can say more than JSON Schema. Taken from CUE: of two defaults that differ, none is picked. Their files are programs, and are seen as text |
| tables for JSON, such as svelte-jsoneditor | a column for each field, also of inner records; as text, more than 10 MB is only shown after asking ([R](https://github.com/josdejong/svelte-jsoneditor)) | the text stays as it was written; there it's written anew [M]. *Not better:* inner fields don't get columns at first |
| structure editors | never became usual. Users "tend to expect or benefit from a text-like editing experience" ([Beckmann et al. 2023](https://doi.org/10.1145/3544548.3580785), only a summary was read) | the text is always there, a file may be broken, and nothing can be done only in the structure |

### In a page on a phone

The page gets the entries in sight and a screen more, and sends changes by path; the text, the description and the undo are on the computer. A change shows at once, and is taken back with the reason if it's refused. Where it's narrow, the value stands below
its name. *Not tried.*

### In which order

1. **JSON as structure:** seeing, moving, changing, adding, removing, beside the text. Up to 4 MB. Built: `data/json.lua`, `data/data_outline.lua`, `pdog/viewers/data.lua`, and `pdog/open_text.lua`, which has what a text does with its file. Tried in a private compositor: all of the keys above, a file with five mistakes,
   3.7 MB with 40,000 records, and going on after a new start. A screen reader gets level, place and whether it's open; that wasn't tried with one, nor was the page. Comments
   are changed, removed and moved by themselves only as text. A comma that is missing between two lines, too. A file opens as a tree, and as text if it's so large that a change in the tree takes more than about a quarter of a second (see “Large files”). Then that is said, with "Show as tree". `views` in the settings says it for each format.
2. **The look as settings.** Built: all that is said above, tried in a private compositor, also with the program killed before it had written, and with a link to a file that can't be written. What isn't set stands after what is, in the order of the description.
3. **YAML and TOML,** the three readers as one, then INI and its like. Built. A value over several lines in INI, and a comment, are changed as text. Large ones are read in parts, see “Large files”.
4. **Lists as tables.** Built: `data/records.lua` is a `tables.Table` over a list in the text, for `ui.grid`. A column for each name, in the order in which they come; the first 1000 records are looked through, others add theirs when they're read. A missing field is empty and null is pale; clearing a cell removes the field, and typing `null` writes one. Numbers
   stay as they're written. A record or list in a cell shows how it begins, and Enter goes to it in the tree. Several cells are one edit and one step to undo: 1000 cells in a list of 40,000 records take 0.13 s, 500 cells in 21 KB of YAML 0.03 s, sorting the 40,000 1.5 s in slices [T]. Tried with 8,000 random changes to JSON, YAML, TOML and JSON Lines, each read again. In TOML, a value
   can't take the place of a `[table]` of its own. *Missing:* columns for fields of inner records. **Descriptions** for any file: built in the tree, see “What is allowed”.
5. **Changing many.** Then **large files,** with the tree of the text. Then **settings of other programs.** Then **the page.**

**Agreed with those who work beside this.** *Tables:* the grid is handed what it writes to, so that a list in JSON, and a CSV that is open as text, become edits of that text; `tables.table` gets values for "not there" and for a list or record in a cell.
*The text control:* several can follow a text (`on:follow`, on the branch `code`), its pieces take measures from others, the Helper's `change` takes edits, and the colors of YAML and TOML come from these readers. *The program:* it gets showing a thing by another Way,
and one open text for each file; the part for step 1 is taken out of `viewers/text.lua` here.

### What depends on the user

The first and the third are answered: as built, and by hand.

1. **When is `settings.toml` written?** Only on Ctrl+S, as every other file; until then what was changed holds, also after a new start, and it's said that it isn't in the file. Or by itself once the settings are closed, and for an action like "More see-through"
   when the program ends?
2. **From what size on does a data file open as text?** Answered: as structure, or by size, as text means that one can break the syntax. Built as said at the first step.
3. **Is their `settings.toml` made by Home Manager?** Then the lines to put in could be Nix as well. TOML until they say.
4. **May SchemaStore's list ship with the program?** Answered: yes.
5. **What else is "etc"?** After these three: `.env`, INI and `.desktop`. Or XML or others first?
6. **Whose settings first** after the program's own: git, the desktop's, or a program that they name?

How it looks is best settled on the first version.

## Writing in a text, code included

**Colors, long texts, tabs, hanging indents, monospace fonts and read-only texts are built; the rest is designed.** It's about the one text control (`text.edit`, `text.editor`, `ui.text_field`, `ui.text_field_renderer`), so notes and mails get all of it. **[T]** tried or measured here, on a Ryzen 9 9900X while other work ran; **[R]** read
in the source named, **[M]** from memory; the rest is concluded.

### Long texts

A keystroke takes as long in a file of 100 MB as in one of 1 KB. Measured with `text.editor` at a width of 800 pixels, on the CPU alone [T]:

| | open | keystroke | jump to the middle | new width | memory |
|---|---|---|---|---|---|
| code, 4.2 MB, 50,000 lines | 47 ms | 0.2 ms | 10 ms | 5 ms | 5 MB |
| code, 100 MB, 1,200,000 lines | 0.8 s | 0.2 ms | 7 ms | 3 ms | 50 MB, without the text itself |
| one line of 1 MB | 12 ms | 1.5 ms, at first up to 18 | 3 ms | 4 ms | 8 MB |

Before, 3.9 MB took 2.2 s to open, 17.5 ms per keystroke and 1.3 GB.

**A file opens as a text up to 100 MB** (`pdog/open_text.lua`) [T]. What had set the limit at 4 MB before wasn't the control, but what happens to the whole text around it:

- To know the same text again after a restart, its SHA-256 was calculated, in Lua: 2.3 s for 100 MB. A hash that isn't cryptographic takes 0.06 s, and checking for UTF-8 and control characters 0.1 s instead of 2.
- At the first keystroke all of the text was written down for the next start, which took 3 s. Now that's done in parts of a few milliseconds, and what is typed meanwhile comes after them. If the program crashes in these seconds, what was typed since the first keystroke is lost; the file and what was written down before are not.
- A step in which two lines far from each other changed, as after editing cells, kept all between them twice, for undoing. Such a step now has several places, by a comparison of lines.
- The draft that a CSV table reads (`pdog/draft_file.lua`) was part of the saved session, which is written again at every change of a window. Now it's written down as typed text is.
- What a change is given was written into an address that nobody used, as JSON, so saving took 6 s for 94 MB.

A file of 94 MB opens in 2 s and is saved in 1, and the window doesn't react meanwhile. Longer files aren't opened as text. *Not built:* searching in files still skips those above 4 MB.

**A long text is in memory once.** Everything that needs it shares the one string that was read: `text/piece_tree.lua` is a tree of ranges of it, with what was typed as small pieces between them. What the file has, what is being saved, each undo step and what is still to be written down are such trees, too. With each comes an index: for every 2 KB, how many lines, characters and wrapped lines come before. It takes about 13 % of the size of the text. The memory of the whole program, in MB, in a private compositor with a second small window [T]; in brackets the highest since the step before:

| | 1 MB | 10 MB | 97 MB | 97 MB before |
|---|---|---|---|---|
| before, with the small window | 43 | 43 | 43 | 47 |
| opened | 62 | 78 (110) | 165 (448) | 587 |
| at the end | 59 | 79 | 166 | 488 (601) |
| one letter typed | 62 | 77 | 170 (220) | 948 |
| saved | 71 | 69 (135) | 170 (654) | 922 (1110) |
| closed | 63 | 68 | 64 | 923 |

What had held the rest:

- The text itself up to three times: as read, as pieces of 1 KB, and as the string that was last put together from them. The pieces with their measures were 400,000 tables, 120 MB.
- After closing, everything. A closed window's parts were still told of changes to what outlives it, the window list remembered the window that was used last, and the editor of a field was in a weak table whose value led back to its key, which Lua never collects. LuaJIT's compiled code also keeps the functions that it was made for, and all that these hold; so when a window closes and much is left, that code is dropped.
- Labels beside a window that has just begun: whoever opens one before the window is there is refused, and the content that was made for it went on listening. So each window that was restored with unsaved changes stayed in memory after it was closed.
- Garbage, because LuaJIT only collects while it allocates, so a program that waits for a person keeps it. Now it's collected before waiting if there are more than 32 MB.
- Holes. LuaJIT gives strings of more than 128 KB back to the system, but not the pages of small ones as long as anything on them is alive. So a long text is read, compared, hashed and written down in larger parts, and the file of a typed text has it as it is and not as JSON, whose escapes made millions of small strings.

**It's read and saved in parts** of 8 MB, through the check for control characters, the encodings and the line ends (`pdog/text_files.lua`), so there is no second copy in another encoding either. The highest was mostly that: the text put together, beside its parts and LuaJIT's buffer. A guessed encoding that turns out wrong in a later part starts the reading again with the right one. A part never ends within a character or between CR and LF, as whoever reads one alone would see something else. The memory of the program with files of 97 MB, in brackets the highest [T]:

| | opened | saved | closed |
|---|---|---|---|
| UTF-8, read as a whole | 165 (448) | 170 (654) | 64 |
| UTF-8 | 164 (261) | 166 (267) | 61 |
| UTF-8 with Windows line ends | 179 (257) | 242 (301) | 78 |
| Latin-1 | 229 (277) | 287 (393) | 82 |

**What only undo needs is on disk:** a removed or inserted text of 256 KB or more is in the file of unsaved texts anyway (program.md), so memory lets go of it once it's written. Undoing reads it from there, and what comes back shares the memory of the file's own version where the two are the same. Without that it was there twice, and each look at whether something is unsaved compared all of it: 0.5 s for each key. If it can't be read, nothing changes, and the person is told "Can't undo: …". Nothing is let go of in a page, or where that file can't be written. All of a file of 97 MB deleted: 176 MB in memory and not 394; undone: 179 and not 369; closed after a restart: 77.

**The parts of a text belong to `text/piece_tree.lua`.** Others ask with its functions, and of the fields only `bytes`: a reader of the inner ones had cut off every JSON file of more than 64 KB when they changed.

**Saving.** A file that this program has just written isn't read again: what the call gave is at another address than the file, but both end with the same hash of size and time. "Saving…" stands under the name after half a second. A character that the encoding doesn't have is said at once, without looking at the file first, and the message goes away once nothing is unsaved. In an encoding with one byte per letter, writing needn't be checked by decoding everything again, unless a stand-in for a byte without a meaning is in the text. 97 MB until the program is idle again [T]: Latin-1 4.0 s, before 5.7–6.1; UTF-8 1.3.

**A restart** reads an unsaved text in parts, and shares it with the file as soon as that is read: with 97 MB, the highest is 294 MB and not 514 [T]. The view stands at the same line as before because the first visible character is kept. In pixels it was 26,000 lines off, since the height of what isn't laid out is only estimated.

**A screen reader** counts in characters. Each of its questions, and each key press while one ran, decoded the whole text: 0.5 s and 2.4 GB for 97 MB. Now the characters of each block are counted once (0.04 s), and of a change it's told at most 10,000.

*Not built:* what still puts a long text together as one string for a moment: saving from a page, "Save as…", joining with another program's version, and the suggestions in data files and prose after an edit. It's once the size of the text, only then, and freed again. The file is not mapped: if another program shortens a mapped file, the next look at the missing part ends the program with SIGBUS, and if it writes into the file, the text changes under the edits that refer to places in it. A copy of our own can't be changed by anybody. That a file was changed is noticed by its version; only then is it read again.

**The font is a choice, and nothing relies on a fixed width:** code uses the system's monospace font by default (`letters = "fixed"`), and even there Japanese, emoji and glyphs from fallback fonts are wider. So positions are
measured, never counted. A tab goes to the next stop from the beginning of its line, also after wrapping; stops are 8 or `tab` spaces apart, as measured in the font, and one that is nearer than half a digit is skipped, as in CSS Text 3.

### Text storage

**A persistent balanced tree** (`text/piece_tree.lua`) of strings of about 1 KB, also cut within long lines. An edit makes a new tree that shares all but the pieces around the edit. So keeping the text as it was in the file, as a server knows it or as
it is being saved costs nothing, and comparing two states only looks at what they don't share.

**Measures** are sums over the pieces, each calculated once and kept: line ends and UTF-16 units for positions in the way of a language server, and the sizes that heights are estimated from. Anything that can be joined can be one, such as the
nesting depth of brackets. Finding line 40,000 takes 4 µs.

**`text.edit`** has the tree as `on.content`, and `on:length()` and `on:between(from, to)`. `on:text()` joins all of it into one string, which is fine for a field of one line and 2 ms per edit for 4 MB. `ui.text_field` tells of a change with a function
that returns the text, so it is only joined if somebody wants it.

**An edit has several parts,** `{ pos, removed, inserted }` each, and there are several selections. Typing with three cursors, moving a line and renaming are one undo step each.

*Not chosen:* a list of lines, which VS Code gave up for its memory: 600 MB for 35 MB ([R](https://code.visualstudio.com/blogs/2018/03/23/text-buffer-reimplementation)); and a piece table that points into the original file, as it only gets more
fragmented with each edit.

### Layout and wrapping

**Only the viewport is laid out, plus one more on each side** (`text/virtualized_layout.lua`). The height of the rest is estimated from the number of paragraphs and their lengths, so the estimate is exact where lines aren't wrapped and use one font. When real
heights replace estimated ones, the first visible line stays where it is and the scroll position is corrected; only the thumb of the scroll bar moves. The same holds when the width changes, or when something above is edited. What is more than four
viewports away is dropped again.

**A paragraph of more than 6 KB is laid out in chunks of 4 KB,** cut where a line may break. One line in about 50 can end early there, and bidi reordering ends at the cut. In return all of a long line is shown: VS Code stops rendering a line after
10,000 characters ([R](https://github.com/microsoft/vscode/blob/main/src/vs/editor/common/config/editorOptions.ts), `stopRenderingLineAfter`).

**Hanging indents:** a wrapped line starts at the indentation of the line it belongs to, by half the width at most. `hangs = true` on a field; for code.

**Bold and italic** come from the same marks as the colors, by name (`code_colors.emphasis`): emphasis and headings in Markdown, and in other markup whose grammar has such names. The faces are those of the font's own family; if it has none, HarfBuzz
makes them bolder or slanted. Letters can get wider when their marks arrive, so a paragraph may wrap anew then; the first visible line stays where it is. Marks don't overlap, so bold within italic is shown as bold alone.

Not built: long lines without wrapping, which would need the same horizontally; and folded lines. A field of one line is still laid out as a whole.

### Several selections, and line commands

`text.edit` has a list of selections (`on.selected`), the main one last; `on.anchor` and `on.caret` are the main one's. Selections that overlap become one. Each edit applies to all of them and is one undo step, which also restores the selections. Pasting as many lines as there are selections gives each its line. Alt+click adds a caret or removes one.

Selected text can be dragged with the pointer: within its text it is moved, as one step to undo, and into another text it is copied (`Input:hold`, `Input:drop`). A caret shows where it would go. Files that are dropped on a text go into its folder.

What the keys do in a text are commands in `ui.text_commands`, each with an id, default keys, and a label if it makes sense in a menu; `ui.text_field_renderer` itself only handles typed letters. `typing.actions(field)` returns the commands with a label that the field has, for menus and the palette; `typing.bind(own)` sets a person's own keys, by id.

| Command | Keys |
|---|---|
| Select next match, Select all matches | Ctrl+D, Ctrl+Shift+L |
| Add cursor above, below | Ctrl+Alt+Up, Ctrl+Alt+Down |
| Move lines up, down | Alt+Up, Alt+Down |
| Duplicate, delete, join lines | Alt+Shift+Down, Ctrl+Shift+K, Ctrl+J |
| Indent, Unindent | Ctrl+], Ctrl+[; in code also Tab, Shift+Tab |
| Toggle comment, Go to matching bracket (code only) | Ctrl+/, Ctrl+Shift+\ |
| Find, Find and replace, Go to line | Ctrl+F, Ctrl+H, Ctrl+G |
| Fold, Unfold (code only) | Ctrl+Shift+[, Ctrl+Shift+] |
| Fold all, Unfold all (code only) | Ctrl+Alt+[, Ctrl+Alt+] |

`field:write_as({ line, around, indent })` marks a field as code. Then Tab indents, Enter keeps the indentation of the line and adds a step after what opens a block (`opens`, `heads` and `closes` of the language), the bracket at the caret and its partner are highlighted, and lines can be commented. Ctrl+Tab moves the focus out of the field. One step of indentation is what the text already uses, else `indent`, else a tab. Brackets in strings and comments don't match those outside, as far as the colors are known.

Line numbers are drawn beside the text if the element has `numbers`. Wrapped lines have none, and the text can't be selected with them.

Accessibility (AT-SPI), the input method and what is kept between starts only know the main selection.

### Where the colors come from

**An interface, `writing.syntax_highlighter`:** `open(language, read, around)`, then `change(edits)` and `ask(from, to, told)`, which tells marks: from, to, and a word for what it is, such as `comment` or `function.call`. It knows no color. Tree-sitter is the first
impl; a language server's semantic tokens can be a second, laid over the first. The same reader tells what is around a place: for folding, for selecting more, for the other bracket.

**Tree-sitter as a library, in a locked process** (`lua/locked`), one for each open text that is seen. The process has the text, the tree and the grammar, and neither files nor network. A broken text can at worst color itself wrongly.

- `native/libcolors.so`: tree-sitter and a small file of ours in C. It keeps the text in pieces, so nothing calls back into Lua. Grammars are libraries beside it, built by `lua/built_from_source/native.lua`.
- **A grammar's library runs code as soon as it's loaded,** which is before the process locks itself, as nothing can be loaded afterwards. For grammars that we build from their source that's fine. Before one that a person adds is loaded, a first
  wall goes up (`colors_shut`), which already refuses network, programs and all files but these libraries; then comes the second. Where the kernel can't do that, only those that ship are loaded.
- **One question at a time:** what was typed since the last one, through memory that both have, and which lines are in sight. The answer has the marks for these. While it calculates, edits are collected, so it's never behind by more than one.
  A first reading is never begun again because somebody types: on a long text it would never end.
- **If it takes too long or too much memory, it's ended,** and the text is plain. Once it has changed it's tried again, after 2 seconds, and after twice as long each time that fails, up to a minute. That's the limit, besides 32 MB: 5 seconds for what was typed, 2 and a bit more for each MB for a whole text.

| tried with grammar and queries for C, shut in [T] | 0.2 MB | 3.7 MB | one list of 250,000 numbers, 1.2 MB |
|---|---|---|---|
| read for the first time | 31 ms | 600 ms | 165 ms |
| read again after a letter | 0.2 ms | 4 to 5 ms | 70 to 100 ms |
| marks for 4 KB in sight | 0.3 ms | 0.3 ms | 0.8 ms |
| memory of the tree | 6 MB | 153 MB | 75 MB |

So it does **not** read only what changed: what a letter costs still grows with the text, mostly with how many things stand side by side. That is why it's not in the program's own process, whatever its size.
`ts_tree_get_changed_ranges` cost as much as reading in the longest cases, and isn't needed: what is in sight is simply asked again.

**Which pattern counts:** of several for the same node the last, as tree-sitter's own highlighter has it ([R](https://github.com/tree-sitter/tree-sitter/blob/master/crates/highlight/src/highlight.rs)). Conditions such as `#match?` aren't
done by the library ([R](https://github.com/tree-sitter/tree-sitter/blob/master/docs/src/using-parsers/queries/3-predicates-and-directives.md)); ours come as far as the grammars that ship use them.

**Where the syntax is broken,** tree-sitter puts what it can't read into an `ERROR` node, and most queries color a keyword only in a complete statement. `writing.syntax_error_highlighting` adds patterns for the
keywords in such nodes, taken from the query itself. `writing.unclosed_strings` is for strings that must end on their line, in languages whose grammar reads on to the next quote (`short_strings` in
`writing/shipped_languages.lua`): the process gets the line's last character as the missing quote, so that the text below keeps its colors. That includes quotes that the grammar sees no string at all in, as in CSS. The text itself isn't changed. In shell scripts a broken
statement can still lose its colors, as the parser leaves its words out.

**What a language costs** is its library, one to four files with queries, and a line in `writing/shipped_languages.lua`. Nothing of one is opened before a text needs it; knowing all 103 takes the start of the program half a millisecond [T].
A text whose language has no library here is plain, and nothing else happens. So it is with seven large grammars that aren't in the repository (agda, d, fsharp, hlsl, lean, tlaplus, verilog), and with all of them on aarch64, where
none has been run yet: `bin/luajit lua/built_from_source/native.lua DIR linux-x86_64 languages` builds them from their pinned sources, to be copied into `native/linux-x86_64/languages`.

**Where they come from:** [arborium](https://github.com/bearcove/arborium), which looks after about a hundred grammars and their queries, from version 2.17.0 of its packages; only the C sources and the queries are taken. Three don't: Rust, as
its grammar there is twice as large and comes from a source that says nothing about its license; Markdown, as there is none there for what is within a line; and Jinja2, whose grammar is from normalize, with queries written here.
Each license is beside the queries, as `LICENSE`: nearly all MIT, some Apache-2.0, BSD, ISC, CC0 or public domain; that of Uiua is MPL-2.0, which asks for the source of its own files alone.

**Not all that is there is good.** Each was looked at in the colors of the program, on a real piece of code. Left out: SCSS, KDL and batch files, which their grammars often misread; COBOL, whose scanner never ends on a text such as `x`; zsh, which
lacks its scanner; nginx (GPL), Prolog (AGPL at its source, whatever its package says), Visual Basic and Styx (no license found). Go, GraphQL, HCL, HLSL, GLSL, Dot, D, MATLAB, Typst, Verilog, Starlark and
device trees want the first pattern to count, and say so nowhere.

**On disk each is compressed** (`NAME.so.gz`), and decompressed into a memfd by the process that needs it: 12.6 MB instead of 152 for all of them on one architecture, 8.7 for those that are committed. That takes 1 ms, and 20 for the largest.
`gzip -n` keeps the file the same when the library is; another version of the compiler gives another library, so rebuild only what changed.

| | library, for x86-64 | packed | by hand (`ours.scm`) | first colors of a page of it, with starting the process [T] | a letter in 1 MB [T] |
|---|---|---|---|---|---|
| Lua | 70 KB | 16 KB | 2 lines | 11 ms | 6 ms |
| C | 640 KB | 80 KB | 13: many keywords, operators, brackets | 15 ms | 20 ms |
| JavaScript | 435 KB | 55 KB | 5 | 19 ms | 14 ms |
| TypeScript, and with elements | 1,471 and 1,529 KB | 143 and 150 KB | 3, on top of JavaScript's | 32 ms | 4 ms |
| Python | 488 KB | 70 KB | 13: brackets, parameters, methods | 17 ms | 10 ms |
| Rust | 1,136 KB | 121 KB | 7: a stray `'` in the pattern for constants | 28 ms | 10 ms |
| Nix | 99 KB | 19 KB | 2; its queries want the first pattern to count | 19 ms | 21 ms |
| shell | 1,393 KB | 195 KB | 9: many keywords, operators | 18 ms | 53 ms |
| HTML | 37 KB | 12 KB | 2 | 21 ms | 4 ms |
| CSS | 132 KB | 27 KB | 7: the general name came last | 12 ms | 7 ms |
| JSON | 20 KB | 4 KB | 3: likewise | 10 ms | 3 ms |
| Markdown | 380 and 359 KB | 66 and 66 KB | 9 | 16 ms, and 50 for what is in other languages | 53 ms |
| the slowest to start: Haskell, Swift, SQL | 3.9, 3.3 and 9.7 MB | 300, 326 and 749 KB | | 126, 75 and 56 ms, mostly for their queries | |

1 MB is a text of about 25 lines, written again and again, measured with the grammars as their authors publish them; those of arborium are the same but for the version they were generated with.

**With a bad text** nothing waits, but its colors come late or not at all. 0.25 MB of brackets, quotes and words by chance: 2 to 300 ms after each letter, and for Lua none, as it took too long. 0.2 MB of `({[` that never close: 90 to 380 ms, and
none for Lua, JavaScript, TypeScript, Python, Rust and shell. In Nix, 1 MB that isn't one expression takes 5 seconds for each letter.

**Languages within others** (`injections.scm`): the same process reads each part with its own grammar, up to four deep, so JavaScript and CSS in HTML, shell in Nix and all in Markdown have their colors. A grammar has to be there before the process locks itself, so what nearly
every text has is part of the line of its language, such as JavaScript for HTML. What a text only names, such as Go after `` ``` `` in Markdown, the process asks for, and another one begins with it, while the colors that are there stay.

**Templates:** a file like `page.html.j2` is in Jinja2, and its name tells what is around that. What lies between the statements is read as one text in that language, as if the statements weren't there.

### How colors move along

Marks are a list for what is in sight and 8 KB around it (`writing.live_highlighting`), so that moving them all is nothing. One that is typed in grows, and what is new beside it is plain. If more comes in sight, more is asked for.

An answer is about the text as it was asked. The edits since then are applied to it. Nothing waits for an answer: drawing takes the marks that are there.

**A color never changes how wide something is.** Marks can give a color, but no size, and bold or italic only where the text itself means it (Markdown): otherwise lines would jump when the answer comes.

The display list says it: a line of text gets a list of `{ from, to, color }`. The painter for graphics cards doesn't read it yet, and pages don't have colors yet.

### What a person or a type of text has

A **language** is a record: its name, how it's recognized (endings of names, how the first line begins), grammar and queries, what it writes before a comment, how it indents, which server. A **habit** is one thing to have or not: numbers of
lines, wrapping, which letters, the width of a tab, colors, folding, completing while typing. No bracket closes by itself. What ships says which habits a type of text has; what the person says lies over that, for all texts or for one
type. Which color a word such as `comment` has is part of the look of the program; one that isn't there takes what stands before its last dot.

Both are data beside `lua/pdog/default_configuration.lua`. The control only gets the habits, and knows no language.

### What is shown of a server's help

The Helpers that exist (`writing.language_assistant`) stay the interface. It's changed in two ways: `change` takes edits, as the protocol does ([R](https://microsoft.github.io/language-server-protocol/specifications/lsp/3.17/specification/),
`TextDocumentSyncKind.Incremental`), and places are found in the tree. Now each letter would send the whole text, and each place is looked for from its beginning.

| | how it's seen |
|---|---|
| problems | a wavy line below, in the color of its kind. The message stands at the place when the pointer rests there, or after "next problem". They move along. A mistake has a wavy line, a doubt a dashed one, a hint a dotted one, so color isn't needed to tell. If the place is folded, the line is below the mark of the fold, and "next problem" opens it |
| completing | a list at the caret, which comes by itself while code is typed. Nothing in it is chosen then: Enter and Tab do what they always do until Up or Down has chosen something. After Ctrl+Space the first is chosen. What is typed narrows the list here, without asking, unless the server says it isn't complete |
| what something is | where the pointer rests, or at the caret by an action, with the problem there and its fixes |
| definition | its window opens there, or the text goes there if it's the same one |
| uses | the palette, with the line of each |
| renaming | the name is typed in its place. All places are shown before anything happens. The new names are in the texts, but in no file until all are saved, by one action; until then the files that aren't open count as unsaved too, and one sees which they are |

Each is an action like all others, with an id, and says what it needs: a text, a place, a new name.

*Built* for problems, fixes, completing and explaining (`writing/assisted_text.lua` asks, `ui/field_help.lua` has the state and the keys, `ui/help_popup.lua` shows it); definitions, uses and renaming can ask by `helped:ask`. A Helper gets what was typed after a pause of 250 ms, as edits; one that fails three times isn't asked again. `help` in the settings turns problems, the list that comes by itself and the explanations at the pointer off, for all, a type or a thing; the actions stay. *Missing:* turning them off for one place in a text; showing them in a page.

**A change over many files** is a list of edits by file, applied with one step in each text's history and one Change that takes all back. If one of the files has changed meanwhile, nothing is applied.

### What runs where

| process | has | is asked |
|---|---|---|
| the program | the text, its history, lines, marks, drawing | |
| colors, one for each text in sight | a copy of the text, the tree | after each letter, never waited for |
| server, one for each project and language | the project's folder to read, nothing else, no network | edits at once; questions when a person does something, problems once nothing was typed for a moment |

xi had the text in one process and what shows it in another, and its author regrets that: "I now firmly believe that the process separation between front-end and core was not a good idea." Of colors in another process he says the opposite:
"typing is never slowed down" ([R](https://raphlinus.github.io/xi/2020/06/27/xi-retrospective.html)). What others do:

- **Zed** waits for the new colors for up to 1 ms and otherwise moves the old ones along; an edit that comes while it reads makes it read once more afterwards
  ([R](https://github.com/zed-industries/zed/blob/main/crates/language/src/buffer.rs)).
- **Helix** reads while one waits and gives up after half a second ([R](https://github.com/helix-editor/helix/blob/master/helix-core/src/syntax.rs)). Its first highlighter "grew to become unmaintainable", and what was
  kept in the new one is that reading and asking are apart ([R](https://helix-editor.com/news/release-25-07-highlights/)).
- **Neovim** reads in slices of 3 ms, but still looks for languages within others in the whole text, "which can be slow" ([R](https://neovim.io/doc/user/treesitter.html)).
- **CodeMirror 6** guesses heights that aren't seen and corrects them, as here. Only what is given directly may change heights, not what follows from what is in sight ([R](https://codemirror.net/docs/guide/)).

### In a page on a phone

The text, its history, the colors and the server are on the computer. The page has a copy of the text, so typing shows at once and also without a connection.

- **Up, for each letter:** the number of the edit, the line and the place in it, how much goes, and the letter: below 100 bytes.
- **Down:** that it's there, and the marks in sight that are different: usually none to a few, 10 to 20 bytes each. After a `"` that opens a text it's all in sight, 1 or 2 KB. A list to complete comes only if it was asked for.
- What was typed elsewhere meanwhile is moved past what the computer hasn't confirmed yet, as with marks.

A `textarea` can't be colored. So it's an element with `contenteditable="plaintext-only"`, a block for every 50 lines or so, and the colors are laid over it with CSS's custom highlights, which don't touch the elements: the phone's keyboard
should not be disturbed by a color that arrives. The browser leaves out the layout of what isn't seen (`content-visibility`). All browsers have `plaintext-only` since March 2025 and custom highlights since March 2026
([R](https://github.com/web-platform-dx/web-features)); in an older one the text is plain. *Not tried on a phone.* Now the page hands over the whole text after each letter.

### In which order

1. **Colors,** on the text as it is now, up to 4 MB, and with them languages within others. Built.
2. **Long texts:** the tree of pieces, layout of the viewport alone, hanging indents, and bold and italic. Built.
3. **Several selections, and line commands:** commenting, moving, indenting, matching brackets, line numbers. All as actions. Built.
4. **Comparing, and seeing edits before they're made.** Begun: see below. What the user was told of it:
   - Comparing is one action on two things, or on a thing and an earlier one of itself: from a repository, from the program's history, or the file while something isn't saved. For texts: in one text or beside each other, by words within
     changed lines, with what is the same folded, and what differs taken over one by one in either direction, as ordinary edits that can be undone. It must not take the square of the text's length. What belongs to texts stays apart from the
     action, as pictures, tables and folders get their own way of being compared by it.
   - Edits that aren't made yet are the same view, of now and what would be: for replacing in many files, renaming everywhere, a patch, and what another program or a person suggests. All places are in one list, each to be taken or left,
     and what is taken is one step to undo. A single small edit that can be undone isn't asked about.
   - What such a set of edits is has one form, also for JSON, YAML and settings: by file, with the text it was made for. What is taken or left is an entry with a label from whoever proposes it, such as `services.web.image`, and it
     can have several parts, such as a value and a comma elsewhere.
5. **The server:** problems, completing, definitions; then uses and renaming over many files.
6. **The page.**
7. **Folding.** What comparing needs of it comes with that.

### Comparing, and previewing edits

**Built:** the diff, the view of one text (`field:compare(base)`), inline and side by side, with folding, two texts whose sides can be swapped (`ui.compared`), `next_change`, `previous_change` and `revert_change`, the edit sets (`text.edit_set`), and the list over many files (`ui.edit_review`): by file, a checkbox for each edit and each file, beside a preview of the selected one. `edit_set.apply` makes the selected edits in all texts as one step, which can be undone at once. Finding and replacing in the files of a folder opens this list (below). **Not built:** comparing things of other kinds. Removed lines have syntax colors if the base was opened in a colorer (`field:compare(base, how, colored)`). Screen readers get removed and added lines and folds as children of the text (`controls.Is.inner`), and can open a fold.

**Finding and replacing in files** (`pdog.finding_in_files`, Ctrl+Shift+F in a folder's window) shows the matches in place of the folder's items. With nothing in "Replace with", they're only shown: no checkboxes, and Ctrl+Enter does nothing. With a replacement they're proposed edits. "Delete matches…" proposes deleting them, and only then can they be deleted, with a second button or Ctrl+Enter.
- What is searched for (`text.find_and_replace`) is a plain text or a regular expression (`text.regular_expression`), with or without case and whole words. `text.regular_expression` never tries the same step at the same place twice, so an expression can't take exponential time. It has no lookahead, lookbehind or references to groups.
- Which files (`pdog.file_search`) uses `folders.folder_search` with "text has" conditions from the text or from what an expression requires; the index can take its place. Hidden files, what `.gitignore` leaves out (`files.gitignore`, with the files of the folders further out, up to the one with `.git`) and `.git` aren't searched unless the person says so. Those, files that aren't text or not in UTF-8, and files over 100 MB are counted beside the result. Of files over 4 MiB, only those with a possible match are in memory as a whole; at most 256 MB of matching texts are kept. At most 5000 matches are shown. Nothing is held up while it searches: an expression works in parts of about 30 ms at most, also in a file of 4 MB. All 3300 files of this repository (80 MB) take about 1 s; the next files are read while one is searched (`files.read_ahead`), and results appear as they're found.
- Applying (`pdog.file_texts`) changes the text of an open window directly. For any other file it stores the change as unsaved text in `pdog.edited_texts`, with its undo steps. "Save all" in the folder's window writes them, except a file that somebody else has changed since. Undo in that window takes everything back; after a restart, only undo in each text does.
- A table with changed cells isn't text at that moment. Applying to it fails before anything is changed, and says which file it is.
- Not built: it isn't available in a page, since that needs all files of the folder.
- "Open match" (Enter or a double-click in the list) opens the file in its window with the match selected. If the text has changed meanwhile, the nearest place with the same text is selected. A view without a text, such as a table, opens as usual.

**One model for both.** A comparison is a base text and a list of entries that change it. Comparing two versions makes the entries by a diff; replacing in files, renaming, a patch, a helper or a person proposes them. Everything after that (view, list, applying, undo) is the same.

```lua
--: EditedText = { address = String, content = String }           -- the text the entries were made for
--: EditPart = { text = Number, from_byte = Number, to_byte = Number, replacement = String }   -- text: index in texts
--: EditEntry = { label = Optional(String), parts = List(EditPart) }
--: EditSet = { title = String, texts = List(EditedText), entries = List(EditEntry), check = Optional(Function({ Number, String }, { Optional(String) })) }
```

A part names its text, and not the other way around, so that one entry can move something from one file to another. An entry is applied as a whole or not at all. Entries don't overlap; those that insert at the same byte are applied in the order of the list. `check` sees the final text before it is applied, so that a data file can refuse a result with another meaning. JSON, YAML and settings give the label, such as `services.web.image`; without one the list shows the changed line.

**Diff** (`text.difference`). Lines are compared by number, not by content. Equal ends are cut off; lines that occur once in both texts are anchors (patience diff); between anchors runs Myers' algorithm in linear space, with a limit on the number of steps, beyond which the region counts as replaced. So time is O(n log n) plus the limit times n, and memory is linear. Within a changed region the same runs over the words of `documents.comparing.pieces`, unless it is longer than 64 KB. It can run in slices, but doesn't need to so far: comparing two texts of 60,000 lines takes 50 ms, and 30,000 lines with nothing but repetitions 70 ms [T]. After an edit only the region between the nearest unchanged anchors is compared again. `documents.document_diff` can use it in place of its own, which stores a table for each step.

**View.** The current text stays the usual field: editable, colored, with undo.

- **Inline:** removed lines are shown between the lines, read-only. **Side by side:** one field, with the base drawn beside it. Unchanged lines are the same layout drawn twice, removed lines stand beside the added ones, and a gap below the shorter side keeps the rest level. So there is one layout and one scroll position, and equal lines can't get out of step. Text can be selected and copied on both sides, but typed only on the right.
- **Whitespace hidden:** a line that differs only in whitespace counts as unchanged, and both sides then show it as it is in the edited text.
- Changed lines have a background, changed words a stronger one, and the gutter shows + and −, so nothing depends on color alone.
- Unchanged parts are folded to one row, such as "124 unchanged lines", which expands when clicked. Three lines around each change stay.

All of this needs one addition to `text.virtualized_layout`: a row of a given height that stands for the paragraphs from a to b. With an empty range it is a removed block or a gap; otherwise it is a fold. Folding (step 7) uses the same.

**Editing both texts.** `ui.compared` holds two fields and shows one as the base of the other. The action "Swap sides" goes on with the other one, at the corresponding line; both keep their unsaved changes, history and undo. The base may change while it isn't shown (`comparison:base_replaced`).

To type on both sides without swapping, the left column would need: carets and an input method position in the column of the base (`Editor:is_in_base` and the selection there exist already); every command sent to the text of the side with the caret, instead of always `field.on`; after an edit there, `base_replaced`, which exists but compares everything again, so it should use `difference.replaced` with the sides exchanged; two texts for screen readers instead of one with children. The rows, the layout and the comparison stay as they are, so nothing built so far rules it out.

**Folds and edits.** What an edit does never depends on what is folded. A step or a deletion by a character or a word goes into a fold, which opens it, and so does a caret or a selection that reaches into it; nothing that an edit changed is hidden afterwards. Up and Down skip a fold. `lua/pdog_tests/ui_test.lua` runs every editing command beside folds, with one and several cursors, and compares with the same edit in an unfolded text. Folding of code keeps to this, and the same file checks it.

**What the editor shows** is set in the look under `editor` (`pdog.appearance_layers`), for everything, a type, or one thing; each has an action, too. Line numbers, indentation guides, and line, column and size of the selection (`pdog.caret_description`, beside the window's name, on hover or always) are on in code if nothing is set; wrapping (Alt+Z) and highlighting other places with the selected text are on everywhere; visible spaces and tabs are off. Without wrapping, a text is scrolled sideways (`typing.across` in `ui.element_tree`); how far is known only from the lines that are laid out. A comparison always wraps. In a page, `page/edited.js` draws all this over the text field.

**Marks for what changed since the last commit** stand beside the text: a green line for added lines, a blue line with gaps for changed ones, and a red line across where lines were removed. They are on by default (`editor.changed_lines` in the look, with actions). "Show changes since last commit" shows the same as a comparison.

- **What a file had earlier is an interface** (`files.previous_versions`): `follow(path, told)` tells the bytes, and again when they are others. `pdog/startup/main.lua` has the list of implementations; `repositories.git_commit` is the only one so far. The editor knows nothing of Git.
- **A Git repository is read by our own code** (`repositories.git_objects`), not by running `git`: loose objects, packs with their differences, packed references, several working trees and submodules, SHA-1 and SHA-256. It runs in a locked process (`lua/locked`) that can't open files. It names which part of which file it needs, and `git_commit` only gives it those that Git has in a repository, read by the process for disk access. Compared with `git show` for 84 files of a clone of this repository, and for small ones of both kinds: all the same [T]. Submodules weren't tried.
- **Not read, so without marks:** objects borrowed from another repository (`objects/info/alternates`), references in reftables, pack indexes of version 1, and files that Git LFS keeps elsewhere. Files above 10 MB and files that aren't in the last commit have none either.
- **Outside of a repository** nothing is started: the folders above the file are checked once for `.git`.
- **Typing doesn't wait:** the texts are compared in slices between other work, and edits made meanwhile are applied afterwards. An edit compares at most 64 KB again; a larger changed part counts as changed as a whole until it was compared anew in slices. With 100,000 lines that all differ, a slice took at most 16 ms, 26 ms if the lines are of few kinds, and an edit 0.4 ms [T].
- `HEAD`, the branch and `packed-refs` are followed, so a commit or another branch updates the marks.
- Not built: marks in the web page.

**Go to symbol** (Ctrl+Shift+O, `pdog.symbols`) lists the functions, classes, headings and so on that a text defines. `data/languages/*/outline.scm` has a query for each language that supports it; the captures are the names, called by their kind. A locked process of its own reads the text once with these queries (`writing.outlines`) and then ends. Only the languages in `shipped_languages.outlined` have such a file; for others, the action isn't offered. A page asks the computer (`text_colors.outline`).

**Folding code** (`text.folding`, `field.folding`). A line can be folded if the lines below it are indented more; they are hidden up to the last of these. This needs no knowledge of the language, and only the visible lines are examined, except by "Fold all". It can't see blocks with a less indented line in them, such as strings over several lines; an implementation from the syntax tree could be added behind the same interface. A folded line ends with "⋯", which opens it when clicked. The gap beside the line numbers shows an arrow, for lines that can be folded only while the pointer is over the text; clicking there folds or unfolds. "Fold" folds the lines below the one with the caret, or else the block around it. Folds are kept when the window is opened again, if the text is still the same. While a text is compared, only unchanged lines are folded. While the pointer is over a sign, the lines that a press would fold are tinted; over the "⋯" of folded lines, the first 12 of them appear in the popup of the text's help, where a text has one (`Help:hover`). The signs aren't elements, so a control can say the pointer's shape by the place in it (`cursor_at` in `ui.control`), and `Input:cursor` asks the element that takes a press there.

**Applying.** Each entry has Apply (a proposal) or Revert (a difference to an earlier version), and there is Apply All. Each is one edit in the history of the text. The other direction is offered if the other text can be changed too.

**Many files.** The list of entries is grouped by file, each with a checkbox that is on at first; selecting one shows its text. Applying changes the texts, not the files; files that aren't open count as unsaved, as with renaming. It is one undo step: undoing it takes back every text, and is refused with the names of the files if a later edit touches the same place.

**A text that has changed since.** The base is compared with the current text. Entries in unchanged places move along; the others are shown as "Text has changed" and can't be applied.

**Commands:** `compare` (needs another thing or version), `compare_saved` (the file, while there are unsaved changes), `next_change`, `previous_change`, `apply_change`, `revert_change`, `apply_all_changes`. `compare` asks a table of comparers by kind of thing, so pictures, tables and folders can have their own; texts are the first.

**Chosen by the coordinator until the user says otherwise:** side by side if the window has room for two texts of 80 characters, otherwise inline. Differences only in whitespace count, with a setting to hide them.

### What is decided

By the coordinator, for as long as the user says nothing else: renaming is in the texts until all is saved; a server starts on "Edit", or when something is asked of it; the list to complete comes by itself; no bracket closes by itself; code begins with
the system's fixed-width letters. These are settings by type, thing and spot, as all others.

## What programs can do besides

Documents come from strangers, so LibreOffice and language servers only start as programs that are shut in (`program.is_sandboxed`, linux.commands): no network, and only the files that they are given.
Whoever needs more hands it in: a place in the `call` of a language server. What LibreOffice does with links to elsewhere depends on its version: 26.8 follows none when it converts, whether shut in or not. pandoc is always run with
`--sandbox`.

## Not built

- Changing PDF, odt, pptx and rtf in place. A PDF is read as far as pdftotext knows it: its lines and where they are, not its headings or tables. Changing ods.
- Translation. Handwriting, and more languages for text in pictures than the program has.
- An index for searching in many documents: each search reads all of them.
- Replacing in many files with one call; joining tables; changing the columns of a table; removing a table.
- The table of contents of an epub isn't changed with its headings.
- What a document looks like in full: fonts, sizes, pages. How two documents differ in anything but their texts.
- Editing one document by several people at once.
- Formatting code, and what a language server suggests besides fixes.
- Wrappers for logs of the converter and of tables: `lua/watching_from_annotations` knows neither types from other files nor a value that is either a plain text or a table. Their private texts are marked, but numbers in a table have no mark: `values` has to be left out as a whole.

## Texts in other encodings

All texts, code, data files and CSV open in any encoding of the [WHATWG standard](https://encoding.spec.whatwg.org/), but ISO-2022-JP. Everything above `pdog/transcoded_text_file.lua` sees UTF-8, and nothing else has to know of it. `unicode/encodings.lua` converts, `unicode/encoding_guess.lua` guesses.

**The tables come with the program, 65 KB in Git for all of Shift-JIS, EUC-JP, GB18030, Big5 and EUC-KR.** What the systems have doesn't do, although it would cost nothing:

| | |
| --- | --- |
| `iconv` of musl, which comes with our LuaJIT | knows only JIS X 0208 of Shift-JIS, so ①, ㈱ and 髙 in files from Windows are missing [T]; takes pointers that it moves, which the claims of c.md can't say; doesn't write GB18030, Big5 and EUC-KR |
| `iconv` of glibc | its tables are separate files, which distributions can leave out |
| Windows, `MultiByteToWideChar` | another function with other results, that can't be tried here |

They're the differences between neighbors, as printable characters, as Git packs that to less than half of the characters themselves (145 KB). It takes about 10 ms to unpack one, only when it's needed.

**Which one it is:** a byte order mark, or valid UTF-8, says it. All else is a guess, and the window says so, with a list of encodings in which each shows a line of this file as it would read. That's how one can tell without knowing their names. Editors differ here: VS Code has guessing off by default and takes UTF-8, with replacement characters; Vim takes the first of a list that fits, in the end Latin-1, which always does. Firefox guesses best, with [chardetng](https://hsivonen.fi/chardetng/), at 62 KB of tables. Ours goes the same way with a few KB: an encoding with two bytes a letter is ruled out by the first that doesn't fit, and else scored by how many characters are among the most common half; one with a single byte by whether the letters are those of one language, and where capitals are. Where the bytes don't decide, the language of the system does. 44 samples of a line or less in 27 encodings are all guessed right (`lua/pdog_tests/encodings_test.lua`) [T]; one word often isn't enough, and languages that aren't in the list are guessed worse.

**Nothing is lost.** Bytes that mean nothing in the encoding are private characters, as in the standard's `x-user-defined`, one each. The window says how many there are, and they're written as they were. So a log in UTF-8 with a damaged byte opens as UTF-8, and only that byte is shown as a box. Where an encoding has two codes for a character, the text goes on with the one that it uses. Any bytes come out as they went in, which is tested with random ones for each encoding. Before saving, what is to be written is read again and compared.

**A character that the encoding doesn't have** isn't replaced: saving says which one and in which line, and offers "Save as UTF-8", which is also in Ctrl+K. The byte order mark and line ends stay as they are.

The encoding that was chosen is remembered with the window. It can only be changed when nothing is unsaved, as what was typed would be other characters. After that nothing can be undone from before, for the same reason.

Web pages of the program do the same (docs/web.md). The program's own settings have to be UTF-8.
