# Properties that people set

Built on December 27, 2026, except for what "Not built" names. The user's words: "folders are wrong", a file "can be found by any of its metadata",
"'tags' are a subset of arbitrary metadata no?", and a bookmark is "just... a flag", its name "a lot of the time it's a bad version of metadata as a string". Everything else
here was concluded by the coordinator or by the agent that built it, and is named so.

## The shape (the coordinator's)

- The app has no tag and no bookmark. A person sets, changes and removes properties of a thing: any name, any value (`to read`, `for: the harbor project`).
- What already reads properties sees them. "Everything that has this" is a search by property.
- One interface for a thing's settable properties, with the thing's own storage and the app's store as implementations. Nothing in it says "file".

## As built

| Part | Does |
|---|---|
| `lua/search/editable_properties.lua` | the interface: `list`, `set` (replaces all of a name), `add_another`, `remove`; and `either(own, kept)` for a thing whose own storage refuses some |
| `lua/files/extended_attributes.lua` | extended attributes as named texts and back, with `user.xdg.tags` and `user.xdg.comment` in their established form |
| `lua/files/disk_worker_tasks.lua` | a file's `list_properties`, `set_property`, `add_another_property`, `remove_property` (they existed) now go through that |
| `lua/search/stored_editable_properties.lua` | the implementation in the app's store (`object_store.store`), by a key, and what was set recently; it tells of every change with the keys, and carries from one key to another |
| `lua/search/sorted_texts.lua` | texts in order, to find the kept things in a folder that moves without going through all of them |
| `lua/pdog/set_properties.lua` | which implementation a thing gets, and the two actions |
| `lua/pdog/search_query.lua` | any `name:value` is a condition on the property of that name |

**What a tag is.** The property model already had it (`search.property`, `files.text_properties`): a thing can have several properties of one name, and a tag is a text property
called `tag`; in storage that shares names and texts with other programs, it's a name without a text. So "a property that is merely there" and "a value of the list-valued
property `tag`" are the same thing in this model, written in two ways. Nothing was added for it. The one place that names it is `set_properties.meant`: a property set without a
value is `property.tag(name)`, and setting `tag` with a value adds one instead of replacing the others.

**On a disk.** A file's properties are its `user.*` extended attributes: the attribute's name is the property's name, its value the text. Two names are conventions that file
managers share (freedesktop.org, "Common Extended Attributes"), and are read and written in their form:

- `user.xdg.tags`: tags with commas between them. Dolphin writes them this way. A tag with a comma in it can't be kept there, and says so.
- `user.xdg.comment`: the property `comment`.
- An attribute with an empty value is read as a tag, as before. New tags go to `user.xdg.tags`.

Only text can be kept there: a number, a date and a yes or no are written as the text that their kind reads back (below).

**In the app's store.** For what can't keep properties itself: folders (the folder interface has no properties), files that don't take the attribute
(a file that can't be written to, a file system without extended attributes), and things that aren't files. The store keeps every earlier value of a field (store.md), so
earlier states of a thing's properties are there.

They are kept under one key for each thing (`set_properties.key_of`). What is on a disk has many addresses, as an item of its folder or of any folder further out, so its
key is the one address that its path has; anything else has its address. Since December 28 a file or folder of this computer's disks is kept in the store under a key
that doesn't change when it is renamed, moved or saved by replacing it, by the program or by another one ([kept.md](kept.md) has the rules and what isn't found); what
was kept under its path before is put under that key at the first start. A copy doesn't get them (see "Not in it").

**Which one.** A file on a disk of this computer gets `either(its own, the store's)`: what the file refuses goes to the store, and both are listed. Anything else gets the store.
The agent's pick: any failure of the file counts, not only "not supported", as a file that the person may not write is as unable to keep it.

**The actions.** "Set property…" and "Remove property…" are in every menu of things and in the search (Ctrl+K), for one thing or all that are chosen.

- `set_property` takes `name` and `value` as parameters (`actions.action`'s `Param`), each asked in the search window, where what was set recently is offered and what is
  typed is taken as it is. "No value" is the first choice for the value.
- `remove_property` takes `name`: every property of that name goes, and the one without a value that is called so.
- Each is one step for Undo and Redo, for all chosen things together ("set “to read” on 3 items"). Undo removes what the step set and puts back what it replaced.
- No key is bound to either, and there is no built-in flag.

**Found.** `tag:blue`, `for:harbor`, `for:"the harbor project"`, `comment:` in the search window: a name with a colon that the search doesn't know is the property of that name,
as typed. As with `camera:`, such a condition reads the files of the opened folders that have no index. A word without a name doesn't look at these properties in a folder
without an index.

## Kinds, and where set properties show (the second part, December 27, 2026)

The coordinator's outline: a settable property has a kind that says what its values are, declared by a person, written in the program's own type language and kept in the
store with history; the value's question, the column, the sort and the search's comparison follow from it; a key in the settings can set one particular property. How each
is done is the pick of the agent that built it.

| Part | Does |
|---|---|
| `lua/search/property_type.lua` | a kind as a type, read and written; a typed value as properties, as a text for storage that keeps only texts, and back; what the search compares |
| `lua/search/stored_property_types.lua` | the declared kinds, by name, in the app's store |
| `lua/search/text_editable_properties.lua` | a Settable over storage with one text per name (a file's extended attributes), with the kinds |
| `lua/pdog/property_kinds.lua` | the question for a value of a kind, and the action "Set property type…" |
| `lua/pdog/property_columns.lua` | set properties as parts of a list: columns, lines of tiles, sort, filter |
| `lua/actions/bound_action.lua` | an action with arguments as one text, for a binding in the settings |

**A kind is a type.** Of the type language of the `--:` annotations ([types.md](types.md)), these are what a value that a person types can have:

| Written | Is | Typed as | In an extended attribute |
|---|---|---|---|
| `String` | text | anything | as it is |
| `Number` | a number | `4`, `2.5` | `4`, `2.5` |
| `Boolean` | yes or no | yes, no (also true, false, on, off) | `yes`, `no` |
| `times.days.Day` | a date | `2026-12-27` | `2026-12-27` |
| `OneOf("open", "done")` | one of these texts | one of them, in any case | the text |
| `pdog.resource.Thing` | another item | its address or path | the text |
| `List(…)` of one of the above | several | with commas between them | one text, with commas between them |

The reader of these is a small one of its own in `property_type.lua`, as the app doesn't load the checker (`lua/annotated_lua/`); it takes nothing that the checker wouldn't. A name with
no declared kind has texts, as before, and a property without a value is still a tag.

**Declared in the store.** Each name's kind is a thing of its own in the app's store (`property kind` and the name), with the type as written, so the store has every earlier
declaration of a name. One more thing lists the declared names, so that a list that opens reads one thing and doesn't search. Declaring is one step for Undo.

**What is set already stays.** A kind declared later doesn't rewrite anything: an attribute that holds `abc` under a name that is now a number is still read as the text
`abc`, sorts last in its column, and can be removed or set anew. In the store a typed value is kept as what it is (a number, a time, a yes or no), in an extended attribute as
the text above, read back as the kind that is declared at that moment. So declaring `baloo.rating` a number makes what another program wrote there a number here.

**Setting.** "Set property…" asks the name and then the value as the kind says: the choices of a `OneOf`, Yes and No, or what is typed if it is of the kind (a text that
isn't a number offers nothing to pick). Given as arguments (a binding), a value that isn't of the kind fails with the reason. A list replaces the list.

**Found.** `pdog.search_query` takes the kinds: `rating:>3`, `rating:2..5`, `due:2026-12`, `due:2026-01..2026-06`, `due:>2026-06`, `done:yes`, `status:open`.

**One way to compare** (`property_kind.compared`), for set properties and for what the search already compared in files (`length:`, `width:`, `height:`, `fps:`,
`taken:`); before, each had its own reading, and `>` had its bound in it for a film's length and not for a set number. What is typed stands for a span: a number for
itself, a length for what is within half a second of it (as `length:90s` always found), a year, a month or a day for all of its seconds.

| Typed | Finds |
|---|---|
| `a` | what is in the span of a |
| `a..b`, `a..`, `..b` | from the beginning of a to the end of b |
| `>=a`, `<=a` | from the beginning of a; to the end of a |
| `>a`, `<a` | what is beyond a, or before it: nothing that `a` alone finds |

So `>` and `<` never have their bound in them, and `>=` and `<=` always do. The pick is the agent's (the coordinator asked for one rule): both signs can be typed, and
if `>` had the bound in it there would be no way to ask for more than it. For a length this moved two things by half a second: `length:>90s` no longer finds a film of
90.2 seconds (which `length:90s` finds), and `length:10min..` begins at 9:59.5.

**What a file keeps is compared as what it's written as.** An extended attribute is a text, and the processes that read files for the search and for an index don't know
the declared kinds. They don't have to: whoever reads a file's own properties for a search also gives what each text says when it's read as the kinds write
(`property_kind.readings` in `request_file_properties` of `files.file_search`): `4` under `rating` is the text and the number 4, `2026-03-01` also that day, `yes` also a yes, and several with
commas each of them. The kind that is declared for a name decides what a search asks for (`rating:>3` asks for a number), not what a reader finds, so nothing has to reach
the readers when a kind is declared, and nothing is read again then. The same is done for a text that the store keeps from before its name had a kind. An index reads its
files again once for this (the version of a file's own properties, `folders/folder_search.lua`).

**In lists.** A folder's list has a part for each name that the app knows of: those with a declared kind, those that were set lately
(`settable_in_store`'s forty), and `tag`. Each is a column, a line below a tile's name, and something to sort by, in the same menus as size and date; numbers and dates sort
as such and begin with the largest. In the filter's text, a word that is such a name, a colon and a value is compared as the search compares it (`rating:>3`, `tag:blue`,
`status:`). A thing's properties are read when one of these parts of it is looked at, sorted by or filtered by, four things at a time, and again when the file changes, when
a property is set or removed here, and when a kind is declared. A name that is set or declared while a folder is open is a part of its list from then on.

The first part's note said "parts made from the names that the listed things have". That isn't what was built: to know the names that the things of a folder have, every
one of them has to be read before a menu can list columns, and the columns of a folder would differ from the next one's. The names that the app knows are there at once and
are the same everywhere; a name that only another program wrote gets a column once it's declared or set here.

A `Kind` (`pdog.list_sorting`) stays data. What is new there: a part can be `set`; a `Supply` can say what a word of the filter compares (`conditions`); and `More` is
the interface through which a Way gets parts that its kind doesn't say, which `set_parts.more` implements. `pdog/viewers/folder.lua` takes one. The page gets none.
`lua/pdog/list_view.lua` wasn't changed.

**In "Show metadata".** The metadata of an image has a first section "Properties" with what is set on it, each name once with all that it has.

**A binding that sets one property.** A command in `key_bindings` and `pointer_bindings` can be an action with its arguments (`actions.bound_action`):

```toml
[key_bindings]
'set_property name="to read" value=""' = ["ctrl+shift+b"]
"set_property name=rating value=5" = ["ctrl+5"]
```

The action's id, then each argument as name, `=` and a word or a text in double quotes. It runs on what the action alone would run on (what is chosen), and asks nothing
that was given. This is for every action with parameters, not only this one. `ui.input_bindings`' Binding carries what it runs (`runs`, `args`).

**In the index.** Tried: a property set on a file of an indexed folder is found by the search at once. The first part's doubt didn't hold: an index knows a file again by
its stamp, which has the file's status change time in it (`disk_worker_tasks.version_from_status`), and writing an attribute changes that.

### Not in it

- **A copy doesn't get what the store keeps** of the thing it was copied from (a file's own attributes go with its copy, as the file system copies them).
- **A move or rename by another program** leaves what the store keeps under the old path. The app hears of such a change as one name gone and another come, not as a move.
- **A text that reads as two things.** A file's attribute `3, 4` under a name declared as a number (not a list) is the text in the folder's list, as the kind says, and the
  numbers 3 and 4 for the search, which reads what is written without the kind.
- **A value that is another item** is the text of its address or path: nothing picks it from a list, follows it when the item moves, or shows it as a link.
- **Filter groups** (the checkboxes of the filter) for a `OneOf` or a yes or no: a group's choices are ids with blanks between them in the settings, which a value can't be.
- **Lists that aren't folders** (the trash, the search's results) have no such parts.
- **"Show metadata" for what has no metadata view** (a text file, a folder): the action isn't offered there, so their set properties show in columns only.
- **Sorting a very large folder by a set property** reads all of its things, without the question that sorting by a film's length asks above `most_files_read_to_sort`.


## Conditions as tokens (December 27, 2026)

The user asked of `tag:blue` in the search: "are we gonna get airtable/discord style pills? tbf sounds a bit difficult to get the ux right", and left it to the
coordinator ("up to u"). Building it is the coordinator's pick; how it behaves is the pick of the agent that built it, by the patterns below, and is open with the
user in questions.md.

| Part | Does |
|---|---|
| `lua/pdog/query_tokens.lua` | the one reading of a typed text: where each word, name, colon and value is; the names that the search knows by itself |
| `lua/pdog/condition_input.lua` | which pieces are tokens, and how the piece at the caret could go on |
| `lua/ui/text_field.lua` (`set_token_reader`, `replace_range`), `lua/text/editor.lua` (`token_provider`), `lua/ui/element_tree.lua` | a field's tokens, drawn as plates under its letters |
| `lua/ui/palette.lua`, `lua/pdog/command_palette.lua` | the search window: tokens, and suggestions among its items |
| `lua/ui/chooser.lua` (`fills`, `fill`), `lua/pdog/list_view.lua`, `lua/pdog/property_columns.lua` | a list's filter: the same tokens and suggestions |

**A token is text.** The field's text stays what is typed, pasted, kept as a saved search and compared: a token is how the field draws a name, its colon and its
value (a plate, darker under the name), read from the text anew whenever it changes. Nothing keeps conditions beside the text. So text with conditions that is
pasted, or put there when the window opens, shows tokens at once; words and conditions mix in any order; and everything is done with the keys of a text field.

**Keys.** Left and Right move by a character through a token, Ctrl+Left and Ctrl+Right by a word; Backspace deletes a character, and what is offered follows the
piece as it is then. A token is edited by putting the caret in it and typing. No key treats a token as one thing.

**Offered.** For the piece at the caret: before a colon, the names that begin as the word does, from its second letter: the declared ones with their type, those
set lately, in the search also the names it knows by itself (`camera`, `taken`, …) and `in`. Behind the colon: the choices of a `OneOf`, yes and no, for a date
today, yesterday, this and last month, this and last year; for every other name the values set under it lately (so for `tag` the tags set lately); behind `in:` the
sources. A value with a blank is put in quotation marks.

- **Search window.** They are items of its list, as the list is already the list of a combobox: a value for a typed name comes first, a name for a word is ranked
  like a thing whose name begins with the word, behind the things. Enter or a press puts it in the text, with the caret behind it, and the window stays open.
- **Filter.** They are rows right below the field in the filter's panel. Down goes from the field to them, Enter or a press puts one in and the keyboard is in the
  field again. Here only the names that the filter compares are tokens and offered: the parts of the list that people set.

**Where each behavior is from.**

| Behavior | From |
|---|---|
| A name typed with its colon, or picked from the list, becomes a filter that is shown with a dark background on the word; filters stack and mix with words; a filter's values come as a list | Discord's search, as third parties describe it (its help page refuses automated readers, and nothing public describes its keys) |
| The list belongs to the field; Down goes into it; Enter accepts and puts the value in the field with the caret behind it; Escape leaves; Left, Right and letters stay the field's | ARIA Authoring Practices, Combobox |
| What is typed stays the value unless something is picked | the same, "list autocomplete with manual selection"; in the search window the first item is the one Enter runs, as for every item there |
| Arrow keys, Backspace and editing inside a token | no pattern: the Combobox pattern has one value and says nothing of tokens, and the only pills in the Practices (Grid, "Pill List For a List of Message Recipients") are a list beside an input, each removed by its own button, never edited. Taken: a token is text |

**What changed in the reading of a typed text.** In the search, nothing: `typed_search` reads through `typed_names.pieces` what it read itself before (40,000
made-up texts gave the same conditions before and after). In a filter, one thing: a name that the filter compares takes a value in quotation marks as the search
does (`for:"the harbor project"` is one condition; before, each word between blanks was read alone, and the marks were part of the value). `arranging`'s Supply
has `pieces(text)` in place of `conditions(word)`, as a word alone can't say that.

### Not in it

- **A calendar for a date.** Days are offered as a list. Discord shows a calendar.
- **All values that exist** for a name: only those set lately are offered (forty properties, `settable_in_store`).
- **The search window's list follows the text, not the caret:** moving the caret into an older token offers nothing until a letter is typed or deleted there. The
  filter's panel follows the caret.
- **The page.** Its fields are the browser's, which can't draw a plate under part of their text; nothing is offered there either.
- **The questions of "Set property…"** (name, then value) are lists of their own and have no tokens.
- **A name with letters outside ASCII** can't be typed before a colon in the search (`typed_names`), as before.

## Not built

- **Browser bookmarks by import** are built since: [bookmarks.md](bookmarks.md). The other programs' bookmark files (GTK's, KDE's) aren't read.
- **Writing metadata into the file itself** (what metadata.md reads): a writer per format (EXIF, XMP, IPTC, PNG text), each as careful as the readers, and a rule for which
  property goes where; saving would go through `files.save_queue` as a new version of the file, which, unlike an attribute, changes its content and its checksum.
- **In the page.** `in_page` gets no `properties`, so the actions aren't offered there.

## A search saved as a place

Built on December 27, 2026 by another agent. The coordinator's: a search can be kept as a place, found again from the search, shown in the same tab as other places, live,
and back after a restart; its rows are the things themselves; removing it goes through Undo. Everything else here is that agent's, and the interface says "saved search"
(its pick: the word file managers and mail programs use).

| Part | Does |
|---|---|
| `lua/pdog/search_rows.lua` | the list's types (a `search.item_list`): a row per found thing, with its `path` |
| `lua/pdog/saved_searches.lua` | the saved words in the store, a listing per saved search, its address and line in `begins`, the source of the search window, save and remove as steps for Undo |
| `lua/pdog/viewers/trash.lua` | shows it: `origin` is optional now, and without it an item is called as it is where it is |
| `lua/pdog/list_types.lua` | `saved_search`: Path, Size, Date modified, Type; filter by type and size |

- **Saving.** Every search in the search window offers "Save search “…”" below what it found, unless these words are saved. Picking it saves the words as typed and opens the place.
- **Found again.** The source "Saved searches" (`in:saved`, `in:searches`) gives each by its words, and all of them for "saved" or "search".
- **The place.** Its address is `saved_search_` and the words as hexadecimal digits; its window is called by the words. It is a place as the trash is (`is_place`), so it opens where
  a folder would. A row is the file or folder at its path: it opens, is dragged, has its menu and its properties as in its folder.
- **What it finds** is what the search window's "Files" finds for the words at that moment (`pdog.open_folder_search`, contents only from an index), so in the folders that were
  opened recently, and with that search's limits (300 by content, 200 names of each rank); and the things whose properties the store keeps (`set_properties.find_kept`),
  whatever they are: a file or folder is a row by its path, anything else (a bookmark's web address, a row of a list) by its address, shown as what is there now
  (lists.md, "Things kept by their address"; until then only files and folders of a disk were rows).
- **Live.** While a window shows it, a change is searched for by itself. Whoever changes kept properties is heard with the things that it changed (the store's manager tells,
  `settable_in_store.follow`, so an action, Undo, Redo, an import and a move are all heard without having to say so), and a folder tells the name of what changed in it (a
  searched folder itself, and a folder that has something found, the first 64; an extended attribute set by another program is such a change). The search is then only about
  these things and what is in them (`pdog.open_folder_search`'s fifth parameter): the folders on the way to them are listed, they are read, and the list keeps its other rows
  as they are. So the work after a change is for what changed, not for all that the searched folders have. Everything is searched again only when it isn't known what
  changed: a kind was declared, a folder may have missed changes, or the list is listed after nobody showed it. Something new in a subfolder that has nothing found yet,
  made by another program, is found at the next search of everything or "Reload". It waits 300 ms for more changes, and at least as long as the last search took.
- **Kept** in the store as one thing with all saved words, one per line, so earlier states are in the store's history. It is read at start, before windows are restored.
- **Removing.** "Remove saved search" on the place (in its buttons, its menu and Ctrl+K) is a step: Undo saves it again. The window stays and keeps listing; after a restart
  a removed search has no place. Saving is a step too, if the search window was opened from a window.

Tried in a private box, with keys, and seen in screenshots: `tag:blue` saved from the search window and opened in the folder's window; a second file given the tag with
`setfattr` from outside appears; "Remove property…" on a row takes it out of the list, Undo brings it back; Enter on a row opens the file; "saved" in the search lists it;
Quit and a new start bring the window back with its rows; "Remove saved search", then Undo.

Not tried: dragging a row, a row's marking menu, a search by plain words or over an indexed folder, many results, the page.

Known costs: showing the list reads every folder that has something found, whole (as the trash's Way does for the trash's folders), not only the found items; a search
of everything reads what the search window would read for these words; and the list itself goes through its own rows after each change, in memory. The folders on the
way to a changed thing are listed (not read) to know that nothing on the way is hidden or left out by a `.gitignore`, so a change in a folder with very many entries
costs listing that folder.

## `lua/marks`

It was looked at before anything was written. It holds `Shelf(T)`, properties kept outside of things with a `Kind` that says how to come back to each (pages, games, mails,
messages, files), shelves in files (`in_file`) with two forms (`lines`: JSON lines; `netscape`: the bookmark file that browsers export), and a watched wrapper. Nothing in the
app reaches it. Used from it: `resource_annotations.json_lines`, which writes a list of properties of every kind as a line; the store's implementation keeps a thing's properties in that form.
`resource_annotations.netscape` would read an exported bookmarks file as things with properties, which is one way to an import that needs no browser profile.

## Found, also what the store keeps

What the store keeps isn't on any file, so where files are searched doesn't see it. `set_properties.source` is a source of the search window ("Properties", `in:property`)
that asks the store with the same typed conditions, and lists each thing with its properties behind its name. It goes through all things that have properties in the store
for each typed text. What it finds is opened by the program's one way to open an address (`program.open`), which opens a web address where links open and says in the
window if it can't.

## Tried

In a private box (Hyprland, a made-up home on btrfs, which takes `user.*` attributes), with keys, checked with `getfattr` from outside and in screenshots: "Set property…" on
one file writes `user.xdg.tags`; Undo and Redo; on five chosen things at once `for: harbor` goes to three files as `user.for`, and to a file without write permission and a
folder through the store; Undo and Redo of that as one step; the name's question offers what was set before; a tag added to a file that another program had given
`user.xdg.tags="blue,green"` makes it `blue,green,red`; `for:harbor`, `tag:blue` and `comment:another` in the search find them, the store's among them; "Remove property…"
takes one tag out of the list and removes `user.for`.

## The faults of December 27, and the rule behind each

Seven faults that the coordinator named, fixed by one agent; for each, the rule that made it wrong, as that agent found it.

| Fault | The rule that was wrong | Now |
|---|---|---|
| A bookmark that can't be opened says nothing | `program.open` knew no web addresses, so a caller had a way of its own to open one, with a failure of its own (logged) | `program.open` opens web addresses where links open and says a failure in the window; nobody opens an address by itself |
| An import doesn't tell saved searches | whoever changed kept properties had to remember to tell | the store's manager tells of every change through it, with the keys |
| Kept properties stay behind at a rename | they were kept under an address, which is no identity: a thing has several, and another after a move; and their keeper wasn't among those that hear `moved` | one key for each thing; `moved` carries them, also back |
| A saved property search reads everything again at every change | a change was told without saying what changed, so everyone who heard read everything | changes come with their keys, folders with the name; a search can be about given things only; a folder's columns read only the changed things again |
| Ranges don't work on files from the search window | what a kept text means was decided where it's read, so every reader would have to know the kinds | a reader gives what a text is written as; the kind decides what the search asks for |
| `>` has its bound for a length and not for a set number | each kind of value had its own reading of comparisons | one reading (`property_kind.compared`) |
| The filter shows "Repository status" with nothing under it in a folder that is in no repository | whoever made a chooser's groups had to leave out an empty one, and the list's groups of texts didn't | `ui.chooser` shows no group without choices, with or without a heading |

Tried in a private box (Hyprland, a made-up home, with keys, seen in screenshots):

- Files with `user.rating` 4, 3, 2 and `user.due` set with `setfattr`, `rating` declared a number and `due` a date in the app: in the search window `rating:>3` finds the 4,
  `rating:>=3` the 4 and the 3, `rating:<3` the 2, `rating:2..3` two, `rating:4` one, `due:2026-01..2026-06` and `due:>2026-03` the right one each. The folder had no index.
- A folder and a file that can't be written each get a property, which the store keeps. The folder is renamed with F2: the search finds it under its new name, and the
  folder's filter finds the file in it by its property; Undo and Redo take both back and forth.
- A saved search `tag:blue` that is shown: a file tagged with `setfattr`, a new tagged file, a deleted one and one that loses the tag appear and go; a folder tagged in
  another window appears (the store's), follows a rename and its Undo; "Remove property…" on a row and Undo; a folder with a tagged file in it, moved in from outside.
- With 4,000 other files in the folder, the processor time of the app's processes around one such change: on the version before, it grew by 73 and by 107 hundredths of a
  second for two changes; on this one it didn't grow (helper processes ended meanwhile, so the sums are rough).
- A bookmark imported from a made-up Firefox profile, Enter on it: the window says "Can't open the link: " and the reason (the box has no portal).
- The filter's popup in a folder that is in no repository: no "Repository status".
- With things kept by their address merged in: a saved `bookmark:` search that is shown gets its three rows at an import and loses them at Undo; the rename and the
  saved `tag:blue` trials above, pressed again, show the same.

Against the modules, not with keys (`logic.lua`, `logic2.lua` of the trial): 37 comparisons, among them `length:>90s` against 90, 90.4 and 90.6 seconds; an import, taking
it back and doing it again each tell the keys; a move carries a folder's and its files' properties and not those of `Subway` beside `Sub`; a key under another address
of a thing is put under its one key at start.

Not tried: an indexed folder (that an index reads its files again, and that ranges then find in it); a move between folders and to the trash; very many kept things;
a change in a folder with very many entries; the page.

### A window on what is moved (December 28)

Seen first as: `Pk` and `Pk/Sub` in two windows, `Sub` renamed in the first; the second got the new title and said "cannot find" the old path until Undo. It was so before
the faults above were touched.

The rule that was wrong: a view is made for one address, and everything it's given there holds it (the folder to list, the file's path, the thing itself; `way.Around`).
The window heard of a move and changed its own thing and title, and its view was never told. So the view isn't told now either: for another address there is another
view, in the same window or tab, with the state of the one before (what was selected, where it was scrolled, what is typed and not saved, editing), as when a window
goes to another folder, without leaving a visit (`travel.again`, called by the program's `moved` once every keeper has the new address). This is my choice; the other
way, a `moved` of every Way, would have to be written 27 times and forgotten in the 28th.

What a move inside the program carries, and by whom:

| Holder | Carried |
|---|---|
| A window's or tab's thing and title, its Back and Forward, recently closed windows, recent things, the shelf, typed and unsaved texts with the state of closed views, changes to the look of a folder, set properties | already, each by its own `moved`; since the keys of [kept.md](kept.md), only the shelf and the look of a folder still need to be told, the others keep a key that a move doesn't change |
| The view of a window or tab on what was moved, or on anything below it | now: shown again there |
| The folder that a window's thing was opened from, for "next item" (its stepping) | now: made again at the folder's new address |
| The saved state of the windows | follows from the two above |

Left as they are, and why:
- The steppings kept inside Back and Forward entries, and a stepping through the results of a search: the first is only used after going back, where the place is read again
  and a folder that isn't there has no next item; the second is a list of addresses that nobody keeps. Not done; small.
- The page: its windows have no way to show another view in place (`again` is optional in `Travel`), so there the title follows and the view doesn't, as before.
- A saved search whose words name a folder, and the list of indexed folders: not looked at.
- A move to the trash isn't a move of the thing to another address for the windows: a window on it stays, lists what it had and says "In the trash"; Undo brings it back
  as it was. Pressed; unchanged by this.
- A move or rename by another program: the program can't know where it went. The window says "cannot find" the old path, as before.

Pressed in a private box, with keys (`t9.sh`, `t10.sh` of the trial; `out/p-a.png`, `p-b.png`, `p-c.png`, `q-all.png`): three windows, a folder, a folder in it and a text
in that. Rename of the inner folder: its window lists on under the new title, keeps its selection, the keyboard stays in the window of the rename, and a file that
another program then adds appears in it. Undo. To the trash and Undo. Cut and paste into another folder and Undo: the window lists on. Then moved by another program:
"cannot find". A text that is being edited with unsaved changes keeps them, the cursor and editing through the rename and its Undo, is saved to where the file is by
then, and its "1 of 1" stays.

A tab that isn't the one shown was left out by that: a window could only put something else in the place of the content it shows (`ui.window`'s `replace` refused
any other one, and said "the window was closed", which it wasn't). The rule there was that only what is shown can be replaced; now one that isn't shown is replaced
where it is, behind, and the window goes on showing what it shows. Pressed (`t11.sh`, `out/r-a.png`): a tab on `Sub`, the first tab shown, `Sub` renamed there; the
second tab is labeled "Other", and gone to it lists the folder, gets a file that another program adds, and is `Sub` again after Undo in the first tab.

Something that plays while the folder above it is renamed: not seen, as nothing plays in the trial's box. With its stand-in PipeWire alone the program says "no sound:
cannot connect to …/pulse/native"; with `pipewire-pulse` started beside it the program's stream is made and times out, as nothing in the box links it to the stand-in
speaker, and the shown position stood still before the rename as after it (`t12.sh`, `t13.sh`). By the code, the new view is told that the one before goes on
(`goes_on`, as a tab that moves to another window), which is what has a film play on from where it was.

Not pressed: a film or sound that plays, a picture with unsaved edits, the side preview, a window that has been to other folders (Back after a move), many windows at once.

