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

## Data files, and settings

**JSON is built** (also with comments, and with one value on each line), up to 4 MB; YAML, TOML and all else here is designed. What differs from the design is said at the first step below. CSV is a table, and any of them as text is the text control. **[T]** tried here, on a Ryzen 9 9900X while other work ran; **[R]** read in the
source named; **[M]** from memory; the rest is concluded. What depends on the user is at the end.

That settings are data with a description of what is allowed, and so need no editor of their own, is an LLM's conclusion. The user hasn't confirmed it.

### What one sees and does

**A data file opens as what is in it:** a line for each entry, its name on the left and its value on the right, further in for each level. Lists and records open and close; a closed one shows how it begins and how many are in it. Comments stand
where they are in the file, pale. A list of records is a table (`ui/grid.lua`). "Show as text" and "Show as structure" (Ctrl+T) change to the other in the same window, at the same entry. Both can also be open side by side.

**While it's edited** ("Edit", as everywhere), each value is changed in its place, by what it is: yes or no by a press, one of several by picking, a number, a text or a color by typing. What is typed stays the kind that it was, if it can be read
as that; "Make the value a text" and "a number" change the kind. Entries are added, renamed, moved, copied and removed, one or several, and all of it is an action like any other. What is pasted is read as JSON, YAML or TOML and written as this file writes it.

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

**With a description,** what isn't set is there as well, pale, with what holds then; typing into it sets it. An explanation shows at the entry one is on. What is wrong or missing is marked at its place, and "Next problem" goes there.

**Changing many:** "All like this one" at a value makes a path with a star, `services.*.image`. Conditions narrow it, such as `replicas` from 3 on. Then what to do: set, add beside, rename, replace a part of the text, remove. A list shows each place
with what is there and what will be there; each can be left out. It's the same form and the same view as for all edits that aren't made yet, such as renaming in many files; who works on the text control designs it. Doing it is one step of undo. Conditions are those of finding (`finding.property`), each entry being a property by its path from the item, so there's no second way to look for
things. Typed, it's written as JSONPath (RFC 9535), as far as that says the same.

### What is kept, and how

**The text is the only truth.** The structure is read from it, and what is done in the structure becomes an edit of the text, with several parts if need be (`text.edit`). So one undo, one Ctrl+S, what is kept over a new start, and what happens if
somebody else has changed the file come from the text, and nothing here writes a file. It's also why all that isn't changed stays byte by byte: nothing ever writes the whole file from values.

**A language** (`lua/data/json.lua`, `yaml.lua`, `toml.lua`) knows how it's written, and nothing else does:

```lua
-- Entry: name, kind, where it, its name and its value are, its comments, how many are in it. A value is its source, never a Number: 1.0, 1e3 and 12345678901234567890 are compared by their digits.
list(at, from, count)        -- some of the entries in the one at this place
around(byte)                 -- the path to what is there
problems(from, to)           -- what can't be read, at its place
write(changes)               -- the parts of an edit, and what is lost by it; or nil and why
```

- **A new or changed value is written as its neighbors are:** quotes, spaces, one line or several, a comma after the last. If there are none, as the rest of the file.
- **The result is read again before it counts,** and has to say what was meant and leave all else as it was (as `documents.source` does). If it doesn't, nothing is done, and the reason is said.
- **What can't be kept is said by the action, before:** "Remove `port` and the comment behind it". A value that stands for another (`*name`) asks: change it for all three that use it, or only here, which writes it out. TOML has no null: it's refused where
  it's typed or pasted.
- **YAML is read as 1.2,** so `no` is a text. Readers of 1.1 take it for false and `22:22` for 1342 ([R](https://ruuda.nl/2023/the-yaml-document-from-hell)), and a file doesn't say who will read it. So a new text that either would take for something else
  gets quotes, and one that is there already is marked as a doubt.
- **A mistake** takes only the entry that it's in, which shows its source and can be typed right there. All else can be used. A bracket or a quote that is missing can reach to the end of the file; then it's shown at the one that was never closed.

**One reader of YAML instead of three.** `net/yaml.lua` gives values without places, and makes 1 of `1.0` and 1.2345678901234567e+19 of `12345678901234567890` [T]. `kernel/yaml.lua` joins the lines of a text after `|` into one, and of a key that is
there twice it takes the second [T]. `notes/front.lua` looks for lines by itself. The new one knows places and sources; it gives the first two their values and the third its places. `web/json.lua` stays: it's for what comes from strangers, and refuses on
purpose.

### Large files

What is in sight is read, and what was changed. For that, the tree of pieces that the text is going to have also keeps what each piece means for the structure, for each state that it can begin in, such as within a text: how it changes the depth, the
lowest depth in it, and how many commas are there. The branches add that up, so "item 40,000", "what is around this place" and "where does this end" go down the tree. In YAML the depth is how far in a line begins.

| JSON in pieces of 1 KB, plain Lua [T] | 2.2 MB | 57 MB, 500,000 records |
|---|---|---|
| read for the first time | 31 ms | 0.75 s, to be done in slices |
| put right after a change in one piece | 14 µs | 14 µs |
| memory besides the text | 0.4 MB | 6 MB |

Only adding up and counting were tried, and only for JSON. What does grow with the file: the first reading; a quote or `|` that is opened and not closed, as it changes what all that follows means; problems and conditions in all of it, which are looked
for in slices, beginning with what is in sight. TOML's `[a.b]` can come in any order, so its headers are kept by their path; YAML's names for values, too. Until the text has its tree, all of it is read again after each change, up to the 4 MB that are
the limit for texts now.

### What is allowed

One form for all, `net.types`, which `net/schema.lua` already makes of JSON Schema, with explanations and defaults. Our own types come from the annotations (`web/described.lua`). These have neither limits nor explanations nor defaults: the first two are said
beside the type, and the default is what ships.

- **Where a description is from,** the first that there is: what the person said for this file; what the file names itself (`$schema`; `# yaml-language-server: $schema=`, [R](https://github.com/redhat-developer/yaml-language-server); `#:schema` in TOML [M]).
  Without one, the fields and values that the other items of a list have are offered, and nothing is called wrong.
- **From the network only when the person says so:** "This file is described at example.org. Get it?" It's kept then, and not asked for again by itself.
- **What isn't understood of a description is said.** Now `net/schema.lua` passes over `if`, `not`, `multipleOf`, `uniqueItems` and others without a word, and sorts the fields by name. It has to know them or tell them, and keep the order.
- **It's a Helper** (`writing.helper`: problems, completing, explaining), so the text control has all of it, too, with the same words.

### Settings

**The program's own** are `look.json` with a description. "Change the look" opens it as any other data file: all that can be set, what holds now, what is changed, with colors as colors.

- **Tried at once, and not written:** as long as something is in the text that isn't in the file, the program goes by the text. A value that isn't allowed is marked, and what held before stays for that one; the rest holds. Today one unknown name makes the
  whole file count for nothing.
- **Written once,** on Ctrl+S. Actions such as "More see-through" change the same text by path. Today each writes the file, anew from its values, so a person's own order and lines are gone.
- **What somebody else writes meanwhile isn't lost:** both sets of changes are joined by path. Only where both changed the same setting, both values are shown and one is chosen. It's the same for any data file; for other texts, `documents.joining` can do it by words and lines.
- **If the file can't be written,** it says so before one begins, and where the file comes from. What is tried holds anyway, and "Copy what is changed" gives the lines to put in. A link that leads to a file that can be written is written there; today every link is
  refused.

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

1. **JSON as structure:** seeing, moving, changing, adding, removing, beside the text. Up to 4 MB. Built: `data/json.lua`, `data/structure.lua`, `everything/ways/data.lua`, and `everything/open_text.lua`, which has what a text does with its file. Tried in a private compositor: all of the keys above, a file with five mistakes,
   3.7 MB with 40,000 records, and going on after a new start. A screen reader gets level, place and whether it's open; that wasn't tried with one, nor was the page. Where it's more than half a megabyte, mistakes are only looked for when asked (0.5 s for 2.6 MB), else after each change. Comments
   are changed, removed and moved by themselves only as text. A comma that is missing between two lines, too. *Missing:* which view comes first is the structure, and what was chosen is kept with the window; the setting for all, a type or a function of the file's size isn't there yet.
2. **The look as settings:** its description, trying, writing once, joining, the file that can't be written.
3. **YAML and TOML,** and the three readers become one.
4. **Descriptions** for any file, in structure and text. **Lists as tables,** once the grid edits.
5. **Changing many.** Then **large files,** with the tree of the text. Then **settings of other programs.** Then **the page.**

**Agreed with those who work beside this.** *Tables:* the grid is handed what it writes to, so that a list in JSON, and a CSV that is open as text, become edits of that text; `tables.table` gets values for "not there" and for a list or record in a cell.
*The text control:* several can follow a text (`on:follow`, on the branch `code`), its pieces take measures from others, the Helper's `change` takes edits, and the colors of YAML and TOML come from these readers. *The program:* it gets showing a thing by another Way,
and one open text for each file; the part for step 1 is taken out of `ways/text.lua` here.

### What depends on the user

It would do what stands first. Only 1 to 3 matter before the second step is done.

1. **When is `look.json` written?** Only on Ctrl+S, as every other file; until then what was changed holds, also after a new start, and it's said that it isn't in the file. Or by itself once the settings are closed, and for an action like "More see-through"
   when the program ends?
2. **From what size on does a data file open as text?** It opens as structure, which they agreed to, "or depends on size". Now it never opens as text by itself.
3. **Is their `look.json` made by Home Manager?** Then the lines to put in could be Nix as well. JSON until they say.
4. **May SchemaStore's list ship with the program?** It says which description belongs to which name of a file, so `package.json` has one without being told. The descriptions themselves would still only be fetched after a yes. It doesn't ship until they say so.
5. **What else is "etc"?** After these three: `.env`, INI and `.desktop`. Or XML or others first?
6. **Whose settings first** after the program's own: git, the desktop's, or a program that they name?

How it looks is best settled on the first version.

## Writing in a text, code included

**Colors, tabs, fixed-width letters and texts that are only for reading are built; the rest is designed.** It's about the one text control (`text.edit`, `text.editor`, `ui.field`, `ui.typing`), so notes and mails get all of it. **[T]** tried or measured here, on a Ryzen 9 9900X while other work ran; **[R]** read
in the source named, **[M]** from memory; the rest is concluded.

### What is so today

Not every line is broken again at each letter, only the paragraph with the letter. But every line is placed again, the whole text is copied, and each letter that has been laid out is kept as tables, seen or not. [T]

| | opening | a letter typed | memory |
|---|---|---|---|
| 0.8 MB, 10,000 lines | 0.4 s | 2.3 ms | 256 MB |
| 3.9 MB, 50,000 lines | 2.2 s | 17.5 ms | 1,270 MB |
| one line of 100,000 letters | 26 ms | 37 ms | 26 MB |

So a line of a million letters would take about a third of a second for each, by that. 

**What letters look like is a choice, and nothing relies on them being of one width:** code begins with the system's fixed-width font (`letters = "fixed"`), and even there Japanese, emoji and letters from another font are wider. So places are
measured, never counted. A tab goes to the next stop from the beginning of its line, also after wrapping; stops are 8 or `tab` spaces apart, as measured in the font, and one that is nearer than half a digit is skipped, as in CSS Text 3.

### How a text is kept

**A tree of pieces** (`text/pieces.lua`), each about 1 KB and also cut within long lines. Each branch knows how many bytes, ends of lines and halves of UTF-16 are below it. So changing something, finding line 40,000 and saying a place as a
language server or a page counts it all take as long as the tree is deep.

**It's a value:** a change gives another text that shares all pieces but the changed ones. So having the text as it was in the file, as a server knows it or as it is being saved costs nothing. Whether two of them differ is found by looking
only at what they don't share. A text is only put together in one piece where a file or a whole answer needs it: `text.edit` gets `length()` and `between(a, b)`, and `on.text` goes.

**An edit has several parts,** `{ pos, removed, inserted }` each, and there are several selections. A letter with three cursors, a line that is moved and a rename are one step to undo. One selection is what there is today.

*Not chosen:* a list of lines, which VS Code gave up for its memory: 600 MB for 35 MB ([R](https://code.visualstudio.com/blogs/2018/03/23/text-buffer-reimplementation)); and pieces that point into the old file, as those only get more
with each edit.

### How it's broken into lines

**Only what is in sight, and a screen more on each side.** All else is a stretch with a guessed height, in a tree of heights. What is seen holds on to its first line, as lists do (ui.md, "Scrolling without a jump"), so nothing moves when a
guess turns out wrong; only the thumb of the scroll bar does. Where lines aren't wrapped and have one height, nothing is guessed. What is far away is forgotten again.

**A paragraph of more than 8 KB is laid out in pieces,** cut where a line may break. In a wrapped text one line in about a hundred may end early there, and what is written from right to left is only put in order within a piece.
In return all of it is seen: VS Code stops drawing a line after 10,000 letters ([R](https://github.com/microsoft/vscode/blob/main/src/vs/editor/common/config/editorOptions.ts), `stopRenderingLineAfter`).

**Folded lines** have no height. **Tabs** go to the next stop. **Numbers of lines** are drawn beside the lines in sight.

### Where the colors come from

**An interface, `writing.colorer`:** `open(language, text)`, then `change(edits)` and `ask(from, to, told)`, which tells marks: from, to, and a word for what it is, such as `comment` or `function.call`. It knows no color. Tree-sitter is the first
impl; a language server's semantic tokens can be a second, laid over the first. The same reader tells what is around a place: for folding, for selecting more, for the other bracket.

**Tree-sitter as a library, in a locked process** (`lua/locked`), one for each open text that is seen. The process has the text, the tree and the grammar, and neither files nor network. A broken text can at worst color itself wrongly.

- `native/libcolors.so`: tree-sitter and a small file of ours in C, as `librows.so` is for SQLite. It keeps the text in pieces, so nothing calls back into Lua. Grammars are libraries beside it, built by `tools/native.sh`.
- **A grammar's library runs code as soon as it's loaded,** which is before the process locks itself, as nothing can be loaded afterwards. For grammars that we build from their source that's fine. Before one that a person adds is loaded, a first
  wall goes up (`colors_shut`), which already refuses network, programs and all files but these libraries; then comes the second. Where the kernel can't do that, only those that ship are loaded.
- **One question at a time:** what was typed since the last one, through memory that both have, and which lines are in sight. The answer has the marks for these. While it calculates, edits are collected, so it's never behind by more than one.
  A first reading is never begun again because somebody types: on a long text it would never end.
- **If it takes too long or too much memory, it's ended,** and the text stays plain until it's opened again. That's the limit, besides 32 MB: 5 seconds for what was typed, 2 and a bit more for each MB for a whole text.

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

**What a language costs** is its library, two or three files with queries, and a line in `writing/languages.lua`. Nothing is loaded before a text needs it. For all below the source is as its authors publish it, and the
license is MIT, for the queries too. "By hand": lines of `ours.scm`, which has what their queries leave out or get wrong. [T]

| | library, for x86-64 | has a scanner written by hand in C | by hand | first colors of a page of it | a letter in 1 MB |
|---|---|---|---|---|---|
| Lua | 72 KB | yes | 2 | 16 ms | 6 ms |
| C | 624 KB | no | 13: many keywords, operators, brackets | 22 ms | 20 ms |
| JavaScript | 424 KB | yes | 5 | 22 ms | 14 ms |
| TypeScript, and with elements | 1,405 and 1,437 KB | yes | 3, on top of JavaScript's | 28 ms | 4 ms |
| Python | 476 KB | yes | 13: brackets, parameters, methods | 14 ms | 10 ms |
| Rust | 1,109 KB | yes | 7: a stray `'` in the pattern for constants | 22 ms | 10 ms |
| Nix | 99 KB | yes | 2; its queries want the first pattern to count | 30 ms | 21 ms |
| shell | 1,336 KB | yes | 9: many keywords, operators | 19 ms | 53 ms |
| HTML | 36 KB | yes | 2 | 26 ms | 4 ms |
| CSS | 128 KB | yes | 7: the general name came last | 10 ms | 7 ms |
| JSON | 15 KB | no | 3: likewise | 13 ms | 3 ms |
| Markdown | 370 and 350 KB | yes | 9 | 79 ms, as it loads all others | 53 ms |

All of them take 7.8 MB. The first colors include starting the process. 1 MB is a text of about 25 lines, written again and again.

**With a bad text** nothing waits, but its colors come late or not at all. 0.25 MB of brackets, quotes and words by chance: 2 to 300 ms after each letter, and for Lua none, as it took too long. 0.2 MB of `({[` that never close: 90 to 380 ms, and
none for Lua, JavaScript, TypeScript, Python, Rust and shell. In Nix, 1 MB that isn't one expression takes 5 seconds for each letter.

**Languages within others** (`injections.scm`): the same process reads each part with its own grammar, up to four deep, so JavaScript and CSS in HTML, shell in Nix and all in Markdown have their colors. What can occur in a language is part of its line in
`writing/languages.lua`, as its grammar has to be there before the process locks itself.

### How colors move along

Marks are a list for what is in sight and 8 KB around it (`writing.coloring`), so that moving them all is nothing. One that is typed in grows, and what is new beside it is plain. If more comes in sight, more is asked for.

An answer is about the text as it was asked. The edits since then are applied to it. Nothing waits for an answer: drawing takes the marks that are there.

**A color never changes how wide something is.** So marks can give a color, a ground and a line below, but no weight and no size: else lines would jump when the answer comes.

The display list says it: a line of text gets a list of `{ from, to, color }`. The painter for graphics cards doesn't read it yet, and pages don't have colors yet.

### What a person or a type of text has

A **language** is a record: its name, how it's recognized (endings of names, how the first line begins), grammar and queries, what it writes before a comment, how it indents, which server. A **habit** is one thing to have or not: numbers of
lines, wrapping, which letters, the width of a tab, colors, folding, completing while typing. No bracket closes by itself. What ships says which habits a type of text has; what the person says lies over that, for all texts or for one
type. Which color a word such as `comment` has is part of the look of the program; one that isn't there takes what stands before its last dot.

Both are data beside `lua/everything/shipped.lua`. The control only gets the habits, and knows no language.

### What is shown of a server's help

The Helpers that exist (`writing.helper`) stay the interface. It's changed in two ways: `change` takes edits, as the protocol does ([R](https://microsoft.github.io/language-server-protocol/specifications/lsp/3.17/specification/),
`TextDocumentSyncKind.Incremental`), and places are found in the tree. Now each letter would send the whole text, and each place is looked for from its beginning.

| | how it's seen |
|---|---|
| problems | a wavy line below, in the color of its kind. The message stands at the place when the pointer rests there, or after "next problem". They move along, and are pale while the text is newer than they are |
| completing | a list at the caret, which comes by itself while code is typed. Up, Down and Tab are its keys; Enter only once something in it was chosen with them. What is typed narrows the list here, without asking, unless the server says it isn't complete |
| what something is | at the pointer or the caret, by an action |
| definition | its window opens there, or the text goes there if it's the same one |
| uses | the palette, with the line of each |
| renaming | the name is typed in its place. All places are shown before anything happens. The new names are in the texts, but in no file until all are saved, by one action; until then the files that aren't open count as unsaved too, and one sees which they are |

Each is an action like all others, with an id, and says what it needs: a text, a place, a new name. So is "comment out", "move the line", "another cursor at the next same word", "select more". `ui.typing` gives them out, and their keys move
from its code into the bindings; it keeps only letters, and what an input method says.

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
2. **The tree of pieces, and lines only where they are seen.** Then the 4 MB go.
3. **Several selections, and what is done to lines:** commenting, moving, indenting, brackets, numbers of lines. All as actions.
4. **Comparing, and seeing edits before they're made.** To be designed before it's built. What the user was told of it:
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

### What is decided

By the coordinator, for as long as the user says nothing else: renaming is in the texts until all is saved; a server starts on "Edit", or when something is asked of it; the list to complete comes by itself; no bracket closes by itself; code begins with
the system's fixed-width letters. These are settings by type, thing and spot, as all others.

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
