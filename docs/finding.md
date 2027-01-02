# Finding

One format describes files, mails, games, people and everything else (a property, `search.property`: a name with a text, number, time or boolean), and one kind of condition
searches it, wherever the properties are stored. Title and content are properties too.

## Rules for implementations

- **Conditions** mean what `property.matches_conditions` says. An implementation must follow that, check the remaining conditions itself, or fail. It must never ignore a
  condition. Mail servers and web stores are the exception: their text search works in its own way, and their interfaces say so.
- A text that is large or far away is an `UnreadText`, read only if the result depends on it. A file without text, such as a picture, has none, which isn't a data loss; a
  damaged document is one.
- `results.Key` marks the field that identifies a found item, for fetching it again. Some keys are only as stable as the source: a todo.txt line or a booking without a number
  is identified by its text, a note in a folder by its path. IRC messages have no key.
- `resource_annotations.mark`'s `Shelf` (properties kept outside of things) isn't reached by the app. The store's implementation of properties uses its JSON lines format.

## Typed searches

What can be typed is described in `pdog/search_query.lua` and `pdog/query_tokens.lua`. A word without a name is searched in any property and matches any part of a text ("voice"
finds "invoice"); any unknown `name:value` is a condition
on the property of that name. In a folder without an index, a condition on a name reads the files.

Numbers and dates are compared one way everywhere (`property_type.parse_comparison`): what is typed stands for a range (a month, or a film length within half a second), and
`>` and `<` exclude all of it. So `length:>90s` doesn't find a film of 90.2 seconds, which `length:90s` finds. The reason: otherwise there would be no way to ask for more
than a value.

## Conditions as tokens

The user asked about `tag:blue` in the search: "are we gonna get airtable/discord style pills? tbf sounds a bit difficult to get the ux right", and then "up to u". The
behavior is an LLM's choice and is still open ([questions.md](questions.md)).

A token is only how a field draws a name, its colon and its value. The field's text stays what is typed, pasted, saved and compared, so nothing keeps conditions beside it,
and all text editing keys work as usual. No key treats a token as one thing. Suggestions appear for the piece at the caret (`pdog/condition_input.lua`).

The behavior follows:

- Discord's search, as third parties describe it (its help page refuses automated readers): a typed or picked name becomes a highlighted filter, filters mix with words, and
  values are offered as a list.
- The ARIA Authoring Practices' Combobox: Down enters the list, Enter accepts, Escape leaves, Left, Right and letters stay the field's, and typed text stays the value unless
  something is picked.
- Neither says how editing inside a token works; the Practices have no editable pills.

Limits: the search window's suggestions follow the text, not the caret (moving into an older token offers nothing until something is typed); only recently set values are
offered; a name with non-ASCII letters can't be typed before a colon; the page has no tokens.

## A search saved as a place

A search can be saved as a place, listed and updated live (`pdog/saved_searches.lua`). The interface calls it "saved search", the term of file managers and mail programs.
Saving and removing are undo steps.

It searches what the search window searches at that moment: folders opened recently, with that search's result limits, and the things whose properties the store keeps. Showing
the list reads every folder that has something found, whole.

## The search index

`search/indexed_source.lua` is a searchable source that doesn't go through all items, for sources without a search of their own. Each source has its own SQLite file, so removing
a source means deleting its file. Results are checked against the source again, so they always match; a search while the index is being built returns what is known and reports
how much hasn't been examined. Sources that report no changes are asked again every 15 minutes or at their own interval, and results until then are marked as possibly missing
newer changes.

An index is about 1.7 times the size of the text (742 files of our own code and docs). It can be rebuilt at any time, so it's in the cache directory and not in backups.

### Privacy

- The index contains nearly all indexed text. Only its user can read the file, and the log never says what is in it.
- Deleted content is overwritten (SQLite `secure_delete`): at once if the program deletes it through `erase_deleted_items`, otherwise when the index learns of it.
- Content on encrypted or removable disks, behind a password, or on a disk with unknown properties is only indexed if the user agrees. If they withdraw that, or a disk no longer
  counts as staying with the computer, the caller must call `delete_index`.
- Passwords are never indexed.
- By default, file content is only indexed in places that the user has opened as a source.

## Indexed folders

A folder is indexed when the user chooses "Index this folder", or after the first search in it if they turned that on. A search gives the same results with and without an
index. What the index doesn't have is read from the files at each search:

- hidden and Git-ignored files, if the search includes them
- files that may contain passwords or keys, by name (`search_index.excluded_file_names`) or because they contain a private key
- files over 4 MiB
- changes not yet indexed

Indexing runs in a separate low-priority process, so it doesn't block the app, and pauses on battery or with less than 5 GiB free. All indexes together watch at most a quarter
of the folders that the system allows, and at most 20,000, because other programs need watches too; the rest are compared every 15 minutes and on search.

## Search performance

Frequent operations should depend on the size of the result, not on the total number of items. "Rarest" is the number of items matching the rarest condition.

| Operation | Grows with |
|---|---|
| Finding with an index | the rarest condition × the number of conditions, and the number of distinct words containing the text |
| Updating an index after a change | the size of the changed items |
| Finding which condition sets fit an item (`search/condition_matching.lua`) | the size of the item, and the rarest condition |
| Adding or removing a condition set | its size, and the logarithm of the number of sets |

Known problems, where the total does matter:

- Building an index reads everything once.
- After a start, the size and time of every file in an indexed folder are checked, because Linux doesn't report changes made while nothing was listening.
- Each watched folder takes one system watch. Further folders are listed again periodically.
- Two common conditions that rarely occur together go through all matches of the rarer one.
- Only "not", or no condition, goes through everything. Condition sets like that are checked for every item.
- Scripts without spaces, and words over 24 bytes, are indexed as character pairs. In Latin text a pair such as "st" is in nearly every document, so searching for part of a
  long word can go through long lists.
- Properties in the store are all gone through for each typed text, and again for a saved search.
- Notebooks read every note when first asked ([notes.md](notes.md)).
- Log files are read backwards from the end, so rare or old entries take long.
- TMSU reads the tags of all tagged files if no condition names a tag or property.
- Feeds can only be requested whole.
- A search in a folder without an index reads all its files.
