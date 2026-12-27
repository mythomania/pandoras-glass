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

Only text can be kept there; a number or a time fails.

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

## Not built

- **Kinds** (the coordinator's, from the user's "ideally we'd want to not just allow arbitrary untyped metadata, not least for perf. but anyone can theoretically arbitrarily
  make new kinds"). Every set property is text. What it takes: a kind per name, declared in the program's type language and kept in the store; `settable_in_store` already
  keeps numbers, times and yes-or-no as such (`marks.lines` writes them), but the actions only make text, and extended attributes only hold text, so a kind would also say
  how a value is written there.
- **A search kept as a place.** There are no folders of search results to add keeping to: the search window lists, and a list that isn't a folder is a `finding.listing`
  shown by a Way. What it takes: a listing whose rows are what `everything.looking` finds for kept words, each with its `path`; `everything/ways/trash.lua` is nearly that Way
  (rows that name a path, shown as the files they are) and needs its "original location" made optional; a line in `begins` per kept search, as addresses are looked up by
  their first part; and where the kept words live (the store). Live: `looking` doesn't follow, so the listing would search again when one of its roots changes.
- **Columns, sort, filter and the info view.** A column is a `Part` of a list's `Kind`, declared as data, and the folder's are fixed; the properties of files are read for
  `of` kinds only. Set properties are in none of them, and "Show metadata" doesn't list them. What it takes: parts made from the names that the listed things have.
- **A binding that sets one particular property.** `key_bindings` and `pointer_bindings` in the settings are by action, without arguments. The action takes them; the
  settings can't give them yet.
- **Browser bookmarks by import** are built since: [bookmarks.md](bookmarks.md). The other programs' bookmark files (GTK's, KDE's) aren't read.
- **In the index.** An indexed folder knows a file again by its size and time, and an attribute changes neither, so a property set on an indexed file is found once the
  file is indexed again for another reason. Not tried.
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
