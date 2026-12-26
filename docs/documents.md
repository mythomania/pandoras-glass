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

**Designed, not built.** JSON (also with comments, and with one value on each line), YAML and TOML. CSV is a table, and any of them as text is the text control. **[T]** tried here, on a Ryzen 9 9900X while other work ran; **[R]** read in the
source named; **[M]** from memory; the rest is concluded. What depends on the user is at the end.

That settings are data with a description of what is allowed, and so need no editor of their own, is an LLM's conclusion. The user hasn't confirmed it.

### What one sees and does

**A data file opens as what is in it:** a line for each entry, its name on the left and its value on the right, further in for each level. Lists and records open and close; a closed one shows how it begins and how many are in it. Comments stand
where they are in the file, pale. A list of records is a table (`ui/grid.lua`). "As text" and "As structure" change to the other in the same window, at the same entry. Both can also be open side by side.

**While it's edited** ("Edit", as everywhere), each value is changed in its place, by what it is: yes or no by a press, one of several by picking, a number, a text or a color by typing. What is typed stays the kind that it was, if it can be read
as that; "As text" and "As number" change the kind. Entries are added, renamed, moved, copied and removed, one or several, and all of it is an action like any other. What is pasted is read as JSON, YAML or TOML and written as this file writes it.

| key | |
|---|---|
| Up, Down, Home, End, Right, Left | as in ARIA's [treegrid](https://www.w3.org/WAI/ARIA/apg/patterns/treegrid/): to the next, the ends, open, close or to the one that it's in |
| F2, Enter; Escape | type into the value, done; as it was |
| Alt+Up, Alt+Down | moves the entry |
| Delete; Ctrl+C, X, V; Ctrl+F; Ctrl+Z; Ctrl+S | as everywhere |

F2 and Enter are taken for the window now ("Rename", "Done editing"); a table needs them first, too. Where one is, `services.web.ports[0]`, stands above and can be copied. A screen reader hears name, value, kind, level, which of how many, what is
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

1. **JSON as structure:** seeing, moving, changing, adding, removing, beside the text. Up to 4 MB. For this, what `ways/text.lua` does with a file becomes a part that both use.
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
2. **Does a data file open as structure,** with the text one key away, and what was chosen for it is remembered? Or as text?
3. **Is their `look.json` made by Home Manager?** Then the lines to put in could be Nix as well. JSON until they say.
4. **May SchemaStore's list ship with the program?** It says which description belongs to which name of a file, so `package.json` has one without being told. The descriptions themselves would still only be fetched after a yes. It doesn't ship until they say so.
5. **What else is "etc"?** After these three: `.env`, INI and `.desktop`. Or XML or others first?
6. **Whose settings first** after the program's own: git, the desktop's, or a program that they name?

How it looks is best settled on the first version.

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
