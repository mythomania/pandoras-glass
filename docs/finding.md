# Properties and finding

There is one format for saying things about files, mails, games, people and everything else, and one way to search by it, wherever a property is stored.

## Concepts

- **Property** (`lua/search/property.lua`): a name with a text, number, time or boolean. Everything known about a thing is a property, including its title and content. A thing can have several properties with the same name, such as tags. Names are free-form data; common ones have constructors, such as `property.create_tag_property("blue")`, so that programs agree on them.
- **Condition**: an optional property name, a kind of match and a value. Without a name it applies to any property. In a list of conditions, all must hold. `property.conditions_from_search_text("invoice may")` turns typed text into conditions, one per word, and `property.matches_conditions(properties, conditions)` defines what they mean. Every implementation must follow that meaning, check the remaining conditions itself, or fail; it must never ignore a condition. Mail servers and web stores are the exception: their text search works in their own way, and their interfaces say so.
- **UnreadText**: a property for text that is large or far away, consisting of a name and a function that reads it. It's only read if the result depends on it, after all other properties. If reading fails, that is a loss.
- **File content** is an UnreadText. The caller passes in a `ReadText` that can extract it; `documents.searchable_text` builds one from the document and table readers. Files without text, such as pictures, have no `text` property, which isn't a loss. A damaged document is one.
- **Properties from a file's content,** such as the camera of a photo, come from a `PropertyReader` (`lua/files/file_search.lua`), which the caller passes in. It has a version, which is part of the version of an indexed file. Those of images are in metadata.md.
- **SearchableSource(T)** (`lua/search/searchable.lua`): anything with `find_items(conditions, callback)`, which returns results in parts. It says nothing about where the things are. Items that couldn't be examined are listed in the part's `losses`.
- **Shelf(T)** (`lua/resource_annotations/mark.lua`): properties stored outside the thing, such as bookmarks, notes and tags. It's a SearchableSource too. `take_out` removes the entry from the shelf, not the thing itself.

## What can be searched

- Mailboxes, shelves, file collections, notebooks and card decks are SearchableSources themselves.
- Games, people, events, tasks, feed entries, bookings and offers get one from their interface's `findable`, which lists all items and checks each.
- Folders: `folder_search.create_searchable_source(event_loop, folder, read_text)` in `lua/folders/folder_search.lua` searches a folder and its subfolders; names are the property "title". `add_text_search` in `lua/files/file_search.lua` adds file content to any file collection.
- Our own store accepts conditions in its queries (store.md).
- `searchable.combine_sources` combines several SearchableSources. Results arrive as soon as any source has some, and a failing source is reported without stopping the others.

## Finding a thing again

Interfaces mark the field that identifies an item (`results.Key`) and offer a method whose parameter has the same mark, which returns the item or nil if it no longer exists. Web addresses (`lua/web/resource_server.lua`), shelves (`lua/resource_annotations/item_types.lua`) and the index all use it.

Some keys are only as stable as the source: a todo.txt line or a booking without a number is identified by its text, and a note in a folder by its path. IRC messages have no key.

## Which things fit: the index

`indexed_source.new({ index_file, source, … }).findable` (`lua/search/indexed_source.lua`) is a SearchableSource of the same things that doesn't go through all of them. It's for sources without a search of their own; mail servers and our store don't need it. Each source has its own index file, so removing a source means deleting its file.

**What is indexed.** The SQLite file has sorted entries for:

| Entry | Used for |
|---|---|
| value, name, thing | "text is", with or without a name |
| name, number, thing (also times and booleans) | ranges and "is so" |
| name, thing | "has" |
| each distinct case-folded word and each of its suffixes | "text has": a suffix lookup finds "voice" in "invoice" |
| word, name, thing | where the word occurs |
| thing: its properties and folded texts | checking the other conditions, and removing the thing |

Scripts without spaces, and words over 24 bytes, are indexed as character pairs instead. In Latin text, a pair such as "st" is in nearly every document, so searching for part of a long word can go through long lists.

**Searching.** The lists of all conditions are read in turn, and the first one to end, the rarest, provides the candidates. The other conditions are checked against the indexed data. "any of" can provide candidates if each of its parts can; "not" never does. If the word lists are longer than the list of all things, as with a single letter, all things are checked. Each match is then fetched from the source, and indexed and checked again if it changed, so results always fit.

**Sources** (`lua/search/index_source.lua`) tell the index what changed, fetch things by key and report changes. Folders, notebooks, calendars, tasks, people, games, feeds, accounts and agent sessions have one. The index stores the path of keys to each thing, which grants no access beyond the source.

**Updating.** Each thing has a version that can be compared without reading it, such as size and time, an ETag or a mail key. A different text reader also counts as a new version.

- While changes are followed, only changed things are indexed again.
- After a start or a gap, all things are listed and compared. Missing ones are only removed after a complete listing.
- Sources that don't report changes, such as feeds and accounts, are asked again every 15 minutes, calendars more often. Until then, results have a loss with `since_unix_seconds`: newer changes may be missing. `refresh`, used by "Reload", asks at once.

**While it's being built,** `find_items` returns matches so far, and reports how many things of each source haven't been examined. Names and other small properties are indexed first, then texts. The work is done in pieces in another process and continues after a restart.

**Size.** 1.7 times the text, measured with 742 files of our own code and docs. Most of that is the folded text, kept to check adjacent words. The file can be rebuilt at any time, so it's in the cache directory and not in backups.

## Privacy of the index

- The index contains nearly all indexed text. Only its user can read the file, and the log never says what is in it.
- Deleted content is overwritten (SQLite `secure_delete`): at once if the program deletes it through `erase_deleted_items`, otherwise when the index learns of it.
- Things on encrypted or removable disks, behind a password, or on a disk with unknown properties are only indexed if the user agrees; otherwise `indexed_source.new` refuses. `sys.get_storage_properties` returns the properties of a folder's disk, and the user can mark a disk as staying with the computer (`sys.staying`).
- If the user withdraws that consent, or says that a disk no longer stays with the computer, the caller must call `delete_index`, which deletes the file.
- Passwords are never indexed.
- By default, file content is only indexed in places that the user has opened as a source (`text_reader_if_opened` in `lua/folders/folder_search.lua`).

## Which conditions fit

The reverse question is which of many condition sets fit one thing. It's meant for rules, such as how something is displayed, notifications and automation.

`matcher = condition_matching.new()` (`lua/search/condition_matching.lua`) has `matcher.add_conditions(conditions, value)`, which returns a function that removes the set, and `matcher.find_matches(properties, unread)`, which returns every `value` whose conditions hold, in no particular order.

- Each set is stored under one of its conditions, the one shared with the fewest other sets. "any of" is stored under each part.
- Exact values are looked up directly, and numbers and times in a tree of ranges. Text conditions are stored under a piece of up to 8 bytes, and each piece of the thing's text is looked up.
- Matches are verified with `property.matches_conditions`. Unread texts are never read, and a condition that depends on one doesn't fit, not even inside "not".
- It's in memory only, so the caller adds the conditions again at each start.

## Performance

Frequent operations should depend on the size of the result, not on the total number of things. "Rarest" is the number of things that match the rarest condition, or the number of sets stored where a thing leads.

| Operation | Grows with |
|---|---|
| Finding things | the rarest condition × the number of conditions, and the number of distinct words that contain the text |
| Updating the index after a change | the size of the changed things |
| Finding which conditions fit | the size of the thing, and the rarest condition |
| Adding or removing a condition set | its size, and the logarithm of the number of sets |

**What does grow with the total:**

- **Building the index** reads everything once.
- **Folders after a start:** the size and time of each file are checked, because Linux doesn't report changes made while nothing was listening. CalDAV and CardDAV report only changes. IMAP could (`MODSEQ`), but our implementation doesn't use that yet.
- **Watching folders** takes one watch per folder, and the system limits their number. Further folders are listed again periodically.
- **Two common conditions that rarely occur together** go through all matches of the rarer one.
- **Only "not", or no condition,** goes through everything. Condition sets like that are checked for every thing.
- **Notebooks** read all notes when opened, because links are only known then. After a change only changed notes are read again, but the table of notes is copied, and if a name or date changed, all links are resolved again. Notion and Joplin don't report which note changed, so theirs are listed again.
- **Logs in files** are read backwards from the end, so rare or old entries take long. A binary search by time isn't built.
- **TMSU** reads the tags of all tagged files if no condition names a tag or property.
- **Mark files** are searched in memory in full, and read again when they change.
- **Feeds** can only be requested whole, so finding in one requests it once for each part of the result.
- **Searching a folder that isn't indexed** reads all its files each time, both in the folder's search and in the command palette.
- **Files that aren't in the index** of an indexed folder are read for each search: see the next section.

## Indexed folders

A folder of the disk is indexed when the user chooses "Index this folder", or after the first search in its files if they have turned that on in the window "Indexed folders". The settings are under `search_index` (settings.md), the indexes in the program's cache folder, which only the user can read.

A search gives the same results with an index as without one. It finds the files with all words or parts of the query in the index, reads those, and compares the text itself. A pattern without a fixed part goes through all files.

**What isn't in the index:**

- Hidden files and those that Git ignores. The index knows that they're there, so that they can be counted as skipped. A search that includes them reads all files.
- Files that may contain passwords or keys, by their names (`search_index.excluded_file_names`; the default is `PRIVATE` in `lua/pdog/indexed_folders.lua`) or because they contain a private key. They're read for each search.
- Files over 4 MiB, also read for each search, up to the size that the app can open.
- Changes that haven't been indexed yet. The files they're in are read, too.

**Folders in folders:** indexing a folder deletes the separate indexes of the folders in it. Removing it removes those too.

**Names:** a search by name doesn't list the folder each time. An index that is whole answers for names, too; a searched folder without one has its names listed once, from when the search window opens, and kept in memory (`lua/pdog/file_name_cache.lua`), checked by the folders' change times and by what their `.gitignore` say while somebody searches.

**Building** runs in processes with low priority for processor and disk (not on Windows yet): the process that writes an index also lists its folder, reads the texts and hears of changes (`lua/search/index_maintenance.lua`), so none of that takes the app's own process, which starts it, is told its state, and searches. If that process ends, the app starts it again, and it looks at everything once. It pauses on battery, with less than 5 GB of free disk space and when the user says so. For this repository (3,800 files), it takes about 35 s and 62 MB. Searches then take 25 to 300 ms instead of 1 to 4 s.

**Watches:** all indexes together use at most a quarter of what the system allows, and never more than 20,000. Folders without one are compared by size and time every 15 minutes and when somebody searches; the window says so.

**Safety:** each index has a lock, so only one copy of the program writes it. Others read all files instead. An index that was interrupted continues where it was, and a damaged one is built again.

**Shared folders** are always searched without an index, as it has properties of images that others aren't to see.
