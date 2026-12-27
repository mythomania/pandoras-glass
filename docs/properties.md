# Properties that people set

Built on December 27, 2026, except for what "Not built" names. The user's words are in everything.md: "folders are wrong", a file "can be found by any of its metadata",
"'tags' are a subset of arbitrary metadata no?", and a bookmark is "just... a flag", its name "a lot of the time it's a bad version of metadata as a string". Everything else
here was concluded by the coordinator or by the agent that built it, and is named so.

## The shape (the coordinator's)

- The app has no tag and no bookmark. A person sets, changes and removes properties of a thing: any name, any value (`to read`, `for: the harbor project`).
- What already reads properties sees them. "Everything that has this" is a search by property.
- One interface for a thing's settable properties, with the thing's own storage and the app's store as implementations. Nothing in it says "file".

## As built

| Part | Does |
|---|---|
| `lua/finding/settable.lua` | the interface: `list`, `set` (replaces all of a name), `add_another`, `remove`; and `either(own, kept)` for a thing whose own storage refuses some |
| `lua/files/attribute_names.lua` | extended attributes as named texts and back, with `user.xdg.tags` and `user.xdg.comment` in their established form |
| `lua/files/disk_work.lua` | a file's `list_properties`, `set_property`, `add_another_property`, `remove_property` (they existed) now go through that |
| `lua/finding/settable_in_store.lua` | the implementation in the app's store (`things.store`), by a key, and what was set recently |
| `lua/everything/set_properties.lua` | which implementation a thing gets, and the two actions |
| `lua/everything/typed_search.lua` | any `name:value` is a condition on the property of that name |

**What a tag is.** The property model already had it (`finding.property`, `files.named_texts`): a thing can have several properties of one name, and a tag is a text property
called `tag`; in storage that shares names and texts with other programs, it's a name without a text. So "a property that is merely there" and "a value of the list-valued
property `tag`" are the same thing in this model, written in two ways. Nothing was added for it. The one place that names it is `set_properties.meant`: a property set without a
value is `property.tag(name)`, and setting `tag` with a value adds one instead of replacing the others.

**On a disk.** A file's properties are its `user.*` extended attributes: the attribute's name is the property's name, its value the text. Two names are conventions that file
managers share (freedesktop.org, "Common Extended Attributes"), and are read and written in their form:

- `user.xdg.tags`: tags with commas between them. Dolphin writes them this way. A tag with a comma in it can't be kept there, and says so.
- `user.xdg.comment`: the property `comment`.
- An attribute with an empty value is read as a tag, as before. New tags go to `user.xdg.tags`.

Only text can be kept there: a number, a date and a yes or no are written as the text that their kind reads back (below).

**In the app's store.** For what can't keep properties itself, by the thing's address: folders (the folder interface has no properties), files that don't take the attribute
(a file that can't be written to, a file system without extended attributes), and things that aren't files. The store keeps every earlier value of a field (store.md), so
earlier states of a thing's properties are there. A thing that is renamed or moved has another address, and its properties stay under the old one.

**Which one.** A file on a disk of this computer gets `either(its own, the store's)`: what the file refuses goes to the store, and both are listed. Anything else gets the store.
The agent's pick: any failure of the file counts, not only "not supported", as a file that the person may not write is as unable to keep it.

**The actions.** "Set property…" and "Remove property…" are in every menu of things and in the search (Ctrl+K), for one thing or all that are chosen.

- `set_property` takes `name` and `value` as parameters (`actions.invoking`'s `Param`), each asked in the search window, where what was set recently is offered and what is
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
| `lua/finding/property_kind.lua` | a kind as a type, read and written; a typed value as properties, as a text for storage that keeps only texts, and back; what the search compares |
| `lua/finding/kinds_in_store.lua` | the declared kinds, by name, in the app's store |
| `lua/finding/settable_as_text.lua` | a Settable over storage with one text per name (a file's extended attributes), with the kinds |
| `lua/everything/property_kinds.lua` | the question for a value of a kind, and the action "Set property type…" |
| `lua/everything/set_parts.lua` | set properties as parts of a list: columns, lines of tiles, sort, filter |
| `lua/actions/given.lua` | an action with arguments as one text, for a binding in the settings |

**A kind is a type.** Of the type language of the `--:` annotations ([types.md](types.md)), these are what a value that a person types can have:

| Written | Is | Typed as | In an extended attribute |
|---|---|---|---|
| `String` | text | anything | as it is |
| `Number` | a number | `4`, `2.5` | `4`, `2.5` |
| `Boolean` | yes or no | yes, no (also true, false, on, off) | `yes`, `no` |
| `times.days.Day` | a date | `2026-12-27` | `2026-12-27` |
| `OneOf("open", "done")` | one of these texts | one of them, in any case | the text |
| `everything.thing.Thing` | another item | its address or path | the text |
| `List(…)` of one of the above | several | with commas between them | one text, with commas between them |

The reader of these is a small one of its own in `property_kind.lua`, as the app doesn't load the checker (`check/`); it takes nothing that the checker wouldn't. A name with
no declared kind has texts, as before, and a property without a value is still a tag.

**Declared in the store.** Each name's kind is a thing of its own in the app's store (`property kind` and the name), with the type as written, so the store has every earlier
declaration of a name. One more thing lists the declared names, so that a list that opens reads one thing and doesn't search. Declaring is one step for Undo.

**What is set already stays.** A kind declared later doesn't rewrite anything: an attribute that holds `abc` under a name that is now a number is still read as the text
`abc`, sorts last in its column, and can be removed or set anew. In the store a typed value is kept as what it is (a number, a time, a yes or no), in an extended attribute as
the text above, read back as the kind that is declared at that moment. So declaring `baloo.rating` a number makes what another program wrote there a number here.

**Setting.** "Set property…" asks the name and then the value as the kind says: the choices of a `OneOf`, Yes and No, or what is typed if it is of the kind (a text that
isn't a number offers nothing to pick). Given as arguments (a binding), a value that isn't of the kind fails with the reason. A list replaces the list.

**Found.** `everything.typed_search` takes the kinds: `rating:>3`, `rating:2..5`, `due:2026-12`, `due:2026-01..2026-06`, `done:yes`, `status:open`. `>` and `<` leave the
number itself out, `>=` and `<=` don't.

**In lists.** A folder's list has a part for each name that the app knows of: those with a declared kind, those that were set lately
(`settable_in_store`'s forty), and `tag`. Each is a column, a line below a tile's name, and something to sort by, in the same menus as size and date; numbers and dates sort
as such and begin with the largest. In the filter's text, a word that is such a name, a colon and a value is compared as the search compares it (`rating:>3`, `tag:blue`,
`status:`). A thing's properties are read when one of these parts of it is looked at, sorted by or filtered by, four things at a time, and again when the file changes, when
a property is set or removed here, and when a kind is declared. A name that is set or declared while a folder is open is a part of its list from then on.

The first part's note said "parts made from the names that the listed things have". That isn't what was built: to know the names that the things of a folder have, every
one of them has to be read before a menu can list columns, and the columns of a folder would differ from the next one's. The names that the app knows are there at once and
are the same everywhere; a name that only another program wrote gets a column once it's declared or set here.

A `Kind` (`everything.arranging`) stays data. What is new there: a part can be `set`; a `Supply` can say what a word of the filter compares (`conditions`); and `More` is
the interface through which a Way gets parts that its kind doesn't say, which `set_parts.more` implements. `everything/ways/folder.lua` takes one. The page gets none.
`lua/everything/list_view.lua` wasn't changed.

**In "Show metadata".** The metadata of an image has a first section "Properties" with what is set on it, each name once with all that it has.

**A binding that sets one property.** A command in `key_bindings` and `pointer_bindings` can be an action with its arguments (`actions.given`):

```toml
[key_bindings]
'set_property name="to read" value=""' = ["ctrl+shift+b"]
"set_property name=rating value=5" = ["ctrl+5"]
```

The action's id, then each argument as name, `=` and a word or a text in double quotes. It runs on what the action alone would run on (what is chosen), and asks nothing
that was given. This is for every action with parameters, not only this one. `ui.bindings`' Binding carries what it runs (`runs`, `args`).

**In the index.** Tried: a property set on a file of an indexed folder is found by the search at once. The first part's doubt didn't hold: an index knows a file again by
its stamp, which has the file's status change time in it (`disk_work.version_of`), and writing an attribute changes that.

### Not in it

- **Ranges over what files keep.** A file's attribute is a text also for the index and for the search in folders without one, as both read files in processes that
  don't know the declared kinds. So `rating:4`, `done:yes`, `status:open` and `due:2026-12` find files (the same number, the same word, a date that begins so), and
  `rating:>3` or `due:2026-01..2026-06` find only what the store keeps. In a folder's own filter all of them work, as the list reads the properties with their kinds.
  What it takes: the declared kinds where every process that reads files finds them (a file beside the indexes), read in `folders/on_disk.lua`, and the reader's version
  in an index's stamps changed by a declaration, so that the files are read again.
- **A value that is another item** is the text of its address or path: nothing picks it from a list, follows it when the item moves, or shows it as a link.
- **Filter groups** (the checkboxes of the filter) for a `OneOf` or a yes or no: a group's choices are ids with blanks between them in the settings, which a value can't be.
- **Lists that aren't folders** (the trash, the search's results) have no such parts.
- **"Show metadata" for what has no metadata view** (a text file, a folder): the action isn't offered there, so their set properties show in columns only.
- **Sorting a very large folder by a set property** reads all of its things, without the question that sorting by a film's length asks above `most_files_read_to_sort`.

## Not built

- **A search kept as a place.** There are no folders of search results to add keeping to: the search window lists, and a list that isn't a folder is a `finding.listing`
  shown by a Way. What it takes: a listing whose rows are what `everything.looking` finds for kept words, each with its `path`; `everything/ways/trash.lua` is nearly that Way
  (rows that name a path, shown as the files they are) and needs its "original location" made optional; a line in `begins` per kept search, as addresses are looked up by
  their first part; and where the kept words live (the store). Live: `looking` doesn't follow, so the listing would search again when one of its roots changes.
- **Browser bookmarks by import, and the other programs' bookmark files.** Nothing reads a browser. See questions.md.
- **Writing metadata into the file itself** (what metadata.md reads): a writer per format (EXIF, XMP, IPTC, PNG text), each as careful as the readers, and a rule for which
  property goes where; saving would go through `files.saving` as a new version of the file, which, unlike an attribute, changes its content and its checksum.
- **In the page.** `in_page` gets no `properties`, so the actions aren't offered there.

## `lua/marks`

It was looked at before anything was written. It holds `Shelf(T)`, properties kept outside of things with a `Kind` that says how to come back to each (pages, games, mails,
messages, files), shelves in files (`in_file`) with two forms (`lines`: JSON lines; `netscape`: the bookmark file that browsers export), and a watched wrapper. Nothing in the
app reaches it. Used from it: `marks.lines`, which writes a list of properties of every kind as a line; the store's implementation keeps a thing's properties in that form.
`marks.netscape` would read an exported bookmarks file as things with properties, which is one way to an import that needs no browser profile.

## Found, also what the store keeps

What the store keeps isn't on any file, so where files are searched doesn't see it. `set_properties.source` is a source of the search window ("Properties", `in:property`)
that asks the store with the same typed conditions, and lists each thing with its properties behind its name. It goes through all things that have properties in the store
for each typed text.

## Tried

In a private box (Hyprland, a made-up home on btrfs, which takes `user.*` attributes), with keys, checked with `getfattr` from outside and in screenshots: "Set property…" on
one file writes `user.xdg.tags`; Undo and Redo; on five chosen things at once `for: harbor` goes to three files as `user.for`, and to a file without write permission and a
folder through the store; Undo and Redo of that as one step; the name's question offers what was set before; a tag added to a file that another program had given
`user.xdg.tags="blue,green"` makes it `blue,green,red`; `for:harbor`, `tag:blue` and `comment:another` in the search find them, the store's among them; "Remove property…"
takes one tag out of the list and removes `user.for`.
