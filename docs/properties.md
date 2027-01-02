# Properties that people set

A person can set any property, with any name and value, on one thing or on all selected things. The user: "folders are wrong", a file "can be found by any of its metadata",
"'tags' are a subset of arbitrary metadata no?", and a bookmark is "just... a flag", its name "a lot of the time it's a bad version of metadata as a string". So there is no
separate tag or bookmark feature and no built-in flag: a search for a property is how to get everything that has it. Only the quotes are the user's; the rest was decided by
LLMs. Searching by properties is in [finding.md](finding.md).

Code: `search.editable_properties` is the interface (it says nothing about files), `pdog/set_properties.lua` picks the implementation and has the actions.

## Where properties are stored

A file on a disk of this computer keeps its properties in its `user.*` extended attributes. What the file doesn't take goes to the app's store, and both are listed. Any
failure counts, not only "not supported", since a file that the person may not write can't keep them either. Everything else (folders, web addresses, list rows) uses the store.

The user has said that extended attributes are "the wrong place" for metadata ([settled.md](settled.md)); moving away from them is in [backlog.md](backlog.md).

- `user.xdg.tags` and `user.xdg.comment` follow freedesktop.org's "Common Extended Attributes", which file managers share.
- In the store, properties are kept under the key of the thing, which for a file or folder survives renames and moves, also by other programs ([kept.md](kept.md)).
- **A copy doesn't get what the store keeps.** A file's own attributes are copied with it by the file system.
- Writing an attribute changes the file's status change time, which is part of its version in the search index, so indexes notice it.

A tag is a property called `tag`, or, in storage shared with other programs, a name with an empty text. Setting a name without a value creates a tag.

## Property types

A person can declare a type for a property name (`search.property_type`, in the syntax of [types.md](types.md)). The app reads that syntax itself, because it doesn't load the
type checker, and accepts nothing that the checker wouldn't.

- **Declaring a type rewrites nothing.** A value that doesn't fit stays a text and sorts last. Extended attributes are read with the type that is declared at that moment, so
  a number written by another program becomes a number here once its name is declared.
- **File readers don't know the declared types.** They give each stored text and also what it parses as (a number, a date, yes or no, a comma-separated list), so nothing has
  to be told or indexed again when a type is declared. One consequence: `3, 4` under a name declared as a single number is shown as text but found as 3 and 4.
- A value that is another item is only the text of its address or path: nothing follows it when the item moves.

## Property columns in folder lists

A folder's list has a column for each name that the app knows: names with a declared type, recently set names, and `tag`. It isn't built from the names that the listed files
have, because that would mean reading every file before the column menu opens, and columns would differ between folders. A name that only another program wrote gets a column
once it's declared or set here. Lists other than folders have none. Sorting a very large folder by such a column reads all its files without asking first.

## A window on what is moved

A viewer is created for one address, and everything it's given holds that address. So after a move, the window gets a new viewer at the new address with the old one's state
(selection, scroll position, unsaved text, playback), as when a tab moves to another window. The alternative, a `moved` handler in every viewer, would have to be written
about 27 times and would be forgotten in the next one.

- The page's windows can't replace their view, so there only the title changes.
- After a move to the trash, the window stays and says "In the trash". Undo restores it.

## Key bindings that set a property

A key or pointer binding can run any action with preset arguments, such as `set_property name=rating value=5` (`actions.bound_action` has the syntax,
[settings.md](settings.md) where it's written). It runs on what is selected and asks for nothing that was given. No key is bound to setting a property by default.
