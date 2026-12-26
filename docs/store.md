# The store

`lua/things/store.lua` keeps a program's data on disk, using SQLite. Programs open a store with `sys.open_store`. Interfaces are described in the headers of the files; this document covers the model, the guarantees and the limits.

Measurements were made on a Ryzen 9 9900X with btrfs under heavy load, so times are upper limits. Phones and other file systems weren't tested.

## The model

- **A thing is an id and the statements about it.** A statement has an address (thing, field, source, item) and a value. The source is empty for the user, otherwise the name of a program. Programs' statements are stored beside the user's and never replace them.
- **The current state never depends on history or sync,** so both can be thinned out or lost.
- **A change** is everything that one function writes. It has a number, the place where it was made, a time, an author and a description. The description refers to values instead of copying them, so erased data can't remain in it.
- **Overwritten values are kept.** Of long values, only the replaced part is stored: a year of saving a long text every 5 seconds for 8 hours a day, plus 2,000 other changes a day, takes 164 MB.
- **All text is UTF-8.** Anything else is rejected.

### Access

`store.open` returns a keeper. `keeper.person` is the whole store as the user; `keeper.for_program(author, thing)` is what a program gets: everything, or one thing and its parts. These are plain records of functions that give no access to the keeper. A program with a limited store

- can only read, search and change what is in it. Of things linked from it, it sees only id, title and earlier titles;
- sees the history of its things, but not the descriptions of other authors' changes;
- always writes under its own name, and can only undo its own changes;
- can't move things in or out, and can't link to a thing just because it knows the id.

Programs are distinguished by name, so the caller must make sure that no program gets another's name. `tests/store_test.lua` checks these rules.

### History and undo

`was` and `log` return earlier values with author and time, and `at(change)` returns an earlier state. `put_back` writes an earlier state as a new change by the user, which can be undone too.

**Undo** reverts the last change made under one name (`doing`), also after a restart. It only reverts what that change said, never what others said, even if it's the same: if two windows delete a song, it returns once both have undone that.

- Fields that can't be reverted are reported with a reason, such as a later change or deletion.
- If nothing can be reverted, no change is recorded, and the next undo applies to the change before.
- Undoing a creation deletes the thing, unless the user has written to it since.
- Redo reverts an undo by the same rules.

### Erasing

Deleting a thing keeps its history, so it can be undone. `keeper.erase` removes a thing for good: its values and their history, by everybody; its parts; its links, lists and index entries; and the contents that nothing else has ever named.
Only the keeper has it, so no program that is handed a store can erase anything. Whoever calls it asks the person first, or follows a rule that they've set.

- **Afterwards nothing of it is in the files.** SQLite overwrites what is deleted (`secure_delete`), the helper process deletes the contents and then empties the WAL. This takes a moment, longer while a lot is being written. It's recorded in the
  store, so after a crash the next start finishes it.
- **What remains:** the id, that something was erased and when, and links from other things, which lead to nothing. The words for earlier changes show "…" in place of its values.
- **Undo skips it,** and reports what couldn't be reverted.
- **Not covered:** SSDs and file systems such as btrfs write to new places, so old bytes can stay on the disk until they're reused. Backups and snapshots keep what they have. Stores from before format 6 can have old copies in unused parts of the file;
  copying such a store with `VACUUM INTO` leaves them behind. Contents from before format 6 are never deleted, because which things name them wasn't recorded.

This was tried by searching the bytes of the files for 3,477 erased words, with the program running, after closing it, and after `kill -9` right after erasing and a new start.

### Searching

`store.find({ kind = "song", conditions = property.typed("blue gar") })` takes conditions as described in finding.md, along with a kind and links. An index in the store's own file (`lua/finding/by_value.lua`) leads to the matches. Queries with only "not" or an empty text check every thing of the kind.

Text is found anywhere, also inside words. `lua/unicode/folding.lua` defines which characters count as equal: case, accents, width, styled forms, Hiragana and Katakana. か/が, っ/つ and й/и stay distinct. Lists are sorted by the same rules.

A limited store searches only its own things and never uses the index, so that neither results nor timing reveal anything about the rest.

## Parts and large contents

### Parts

A part is a thing of its own, so it can be tagged, linked, corrected and undone. `lua/things/places.lua` reads and writes the notation.

| Field | Meaning |
|---|---|
| `of` | the thing that it's part of. Parts can have parts |
| `where` | the field and position, such as `image#xywh=pixel:120,340,60,80`, `text#char=120,180&before=…&after=…` or `film#t=10,20` (W3C Media Fragments, RFC 5147). Not searched |
| `on` | for pictures and films: the content that was marked. If the content was replaced since, the mark says so |
| `quote` | for text: the marked words |

A part of a text is located again after edits by its words and up to 96 bytes of context on each side. If the words occur several times, context decides, then distance. If the words themselves were edited, whatever is between the same context is used. If nothing fits, the part is reported as lost.

A query `with_parts` counts what is on a thing as its own: `{ kind = "page", links = { shows = { id, other } }, conditions = property.typed("剣") }` finds manga pages that show both characters and contain the word, on any part.

Deleting a thing deletes its parts in the same change, and `restore` brings back exactly those. Nothing can be added to a deleted thing.

### Text read by a program and corrected by the user

`lua/things/reading.lua` stores results such as OCR. The user's correction takes precedence and `said("text")` returns both. When the program runs again, it matches its earlier lines by position:

- corrections stay, and only the program's own text is updated;
- lines that the user deleted stay deleted;
- a line that the user drew gets the program's text beside the user's, not a duplicate;
- lines that disappeared are deleted, unless the user has said something about them.

### Contents

Large contents are files beside the store, `things-contents/<SHA-256>`. The store has only their name and size. SQLite would write each byte twice and make copies slow, and FFmpeg can read files directly. SHA-256 lets other tools verify them; ours runs at 100 MB/s in plain Lua.

- Files are written once and never changed. They are written under a temporary name, synced, renamed, and the directory is synced. **Only then can a change refer to them,** so a change never names a missing file after a power failure.
- Files that no change refers to are deleted after a day. All others stay, even when the thing is deleted, because that can be undone. Erasing removes them, see above.
- A backup must copy the store first, then the directory.
- Programs get a content as a readable record, never a path. Knowing a hash gives no access.

## Work that takes long

No store operation should block a window.

- **Lists** of very many things fill up over time until `is_done`. After large changes, the old list stays until the new one is ready. Callers poll every 20 ms until then. While a list is sorted by a field for the first time, it is shown by title.
- **Changes while another process writes** are tried for 50 ms, then queued: `change` returns false, and `ended` is called later. `keeper.waiting()` returns the length of the queue. `close` stores what is queued; what another process still blocks after 5 seconds is lost and reported, and everything queued is lost if the program is killed.
- **Changes to very many things** run for at most 30 ms at a time and continue in `work`. They remain one change: until everything is stored, all readers see the earlier state, and if it fails, nothing was changed. Other changes wait. Meanwhile the change is an open SQLite transaction on a connection of its own, suspended as a coroutine (`in_pieces` in `lua/sandbox.lua`).
- **Syncing, sorting and indexing** run in a helper process, `lua/things/helping.lua`, which `sys.open_store` starts for each store. If it's killed, the program does this work itself. It isn't sandboxed, because it only handles data that we wrote. Things that aren't indexed yet are searched directly.

Some operations aren't split, as they are fast at known sizes: `ids()` of a list (70 ms for 100,000), `log`, `parts`, the links of one thing, `put_back` of a whole limited store, and lists requested during a change.

## What can't be changed later

Everything else can be converted by exporting and rewriting a store. These would affect data and references that already exist:

1. An id is an opaque text: 16 random bytes as 32 hexadecimal digits. With 10⁹ things, the probability of any collision is about 10⁻²¹.
2. The address of a statement: thing, field, source, item.
3. A change has a number and a place, and no number is reused. A copy restored from a backup is a new place.
4. "Seen" means everything from a place up to a number.
5. The value types: text, number, boolean, link, content, nothing. More can be added.
6. A field never changes its meaning or type. A new meaning needs a new name.
7. A version keeps and passes on what it doesn't understand.
8. A content is named by the SHA-256 of its bytes.
9. The meaning of `of`, `where`, `on`, `quote`, `gone`, `kind` and `title`, and the notation in `where`. More notations can be added.

SQLite, its tables, the encoding of values, the location of contents and the functions may change.

## Durability

| Event | Result |
|---|---|
| The program ends at any moment | every finished change is kept |
| Power failure | no partial change and no damaged file. The most recent changes may be missing, never one from the middle |
| Disks that lie about writes, or are damaged | no guarantee |

SQLite runs in WAL mode with `synchronous = NORMAL`, which is consistent but can lose the last commits ([sqlite.org](https://www.sqlite.org/pragma.html#pragma_synchronous)). A small change takes 0.011 ms (median) instead of 9.5 ms with `FULL`. **Call `settle` some time after changes, and always before sending anything to another place;** it syncs once for everything before it.

`tests/store_test.lua` simulates power failures: it records all writes and syncs, cuts at random moments, and keeps any subset of the unsynced 512-byte blocks. It also checks that it detects missing syncs. Real disks aren't covered.

Ordinary files are replaced safely by `sys.replace_file` (`lua/linux/files.lua`): write a new file, sync, rename, sync the directory.

## SQLite

SQLite was chosen for its reliability after power failures, changes without a sync, its full-text index, and because any tool can open the file. LMDB needs a sync for each safe change (6.6 ms) and took 482 MB instead of 227 MB for a million things.

`librows.so` is SQLite 3.55.0 plus `tools/rows.c`, which exports a small interface. Statements take values as bytes and return rows as bytes, so no SQLite pointer reaches Lua. `tools/native.sh <out> <target> rows` builds it. After changing `data/c/rows/rows.h` or `tools/rows.c`, change `rows_version`, review the claims, build, and run `tools/claims/keep.lua`.

- **Only one thread may use it** (`SQLITE_THREADSAFE=0`).
- Files are readable only by the user (0600). Extensions can't be loaded, and statements can't write to SQLite's own tables.
- Use `VACUUM INTO` for copies. Copying the open file can produce a damaged copy, and opening and closing it with other functions drops SQLite's locks on Linux ([How to corrupt a database](https://www.sqlite.org/howtocorrupt.html)).
- Several processes can open the same store, but it must be on a local disk. `change` takes the write lock before it reads.
- `lua/things/rows.lua` gives full access to a database, and the library can open any file, so programs get neither. An unfinished `each` must be closed: an open query keeps the log from being emptied.
- Other programs' databases (`lua/tables/sqlite_apart.lua`) are opened in a sandboxed process with `rows_open_to_read`, which can't write at all. `query_only` would still write the log back into the file.
- Integers from 2^53 on are stored as doubles, as they are in Lua.

## Format on disk

`lua/things/kept.lua` defines the tables, `packed.lua` the encoding and `found.lua` the lists. The current statements about a thing are in one row, with long values in rows of their own. History, links and lists have separate tables.

- Long values keep reverse differences, and a full copy at least every 1,000 versions.
- The helper process writes the WAL back into the file about once a second. From 64 MB on, the program helps, and from 256 MB on, changes wait for it, so that the log can't fill the disk.
- A list holds 4 bytes per thing, so any position is available at once.
- Older formats are converted when opened; the current version is 6. Older programs can't open a converted store. Undo steps from before format 4 can't be redone, and are reported as "changed".

## Performance

`tests/store/run.lua` measures these. *Longest* is the longest time that a window would have been blocked.

| 1,000,000 things with six fields (`large`, measured before format 5) | Median or total | Longest |
|---|---|---|
| Opening | 3 ms | |
| Reading one thing | 0.07 ms | 4 ms |
| The list of all, by title, the first time | 227 ms | 5 ms |
| 50 things from any position | 2.3 ms | 39 ms |
| The 3,334 things with one tag | 60 ms | 10 ms |
| Changing a title | 0.3 ms | 34 ms |
| **Sorting by another field for the first time** | **73 s** in the background | 30 ms |
| Importing, 1,000 per change | 243 s | 3.5 s |

- Searching 100,000 things takes 0.2 s for a letter with 38,503 matches and 4 ms for a word with 3,478. Indexing them takes 17 s in the background. Indexing a text of 0.6 MB takes 0.2 s, during which changes wait.
- Deleting 100,000 songs in one change takes 3.6 s and undoing it 4.7 s, while windows stay responsive.
- With 50,000 pages of eight parts each, finding pages by a word on them takes 0.04 to 2 s, and by "e", which is on all of them, 16 s. Such a list is empty until it's complete. These were measured with about 70 other processes running.

`tests/store/simple.lua` is a simple in-memory implementation that random operations are compared against.

## A program's own store

Each program has its own file, `$XDG_STATE_HOME/everything/stores/NAME`. Whoever starts the program opens it and passes in the store (`lua/example/own.lua` in the example), so the program gets no path and can't open another. A shared store with a section for each program would be slow, because a limited store can't use the index. Data that several programs share belongs in a separate store, which isn't designed yet.

### The songs example

| Data | Stored as |
|---|---|
| Song | a thing of kind `song` with `title`, `seconds` and a link `artist` |
| State of a window or page | a thing for each, with what `ui.kept` returns in four fields |
| Open windows, connected devices | one text each |
| Progress of each page's changes | a thing for each page, see below |

Generated songs are the program's statements, and renames and deletions are the user's. `stored_songs.lua` uses the store. `songs.lua` keeps songs in memory, for the standalone page (`page=DIR`) and for when the store can't be opened, in which case the status says that nothing will be saved.

- **Undo** is the store's, with one name per device and one for all windows. Selection, scroll position and search aren't part of it.
- **Long changes** show their progress in all windows and pages, and everyone sees the earlier state until they end. Repeated Delete, undo or redo keys are ignored meanwhile where the change was made, so that impatience doesn't trigger another step.
- **Large selections** (over 1,000 songs) are sent as a named set, such as "all of this list after change 12", plus the exceptions. The set means what the list contained at that time, so songs that are added later aren't deleted with it. A range selected with Shift still sends all ids, 3.5 MB for 100,000.
- **UI state** is saved a second after the first interaction, and when a window loses focus or closes. The store is synced a second after a save, so a power failure costs about the last second. Every saved state of half-typed text stays in the history (`Own:put_ui`); whether it should is undecided.
- **If a change can't be stored,** for example because the disk is full, it's refused with the reason, and nothing changes. After waiting for a second, the status says that something else is being stored.

### Applying each change from a page exactly once

A record that is part of the change itself would be reverted by undo. So there are three steps (`lua/example/line_records.lua`), without a pause between them:

1. Record that change *n* of this page begins.
2. Make the change, or refuse it, which writes nothing.
3. Record the result, and only then tell the page.

After a crash following step 1, the change wasn't made and the page sends it again. After step 2, a store change follows the record, so it counts as done. This is decided once at the start, before anything else is changed. A power failure removes changes only from the end, so it leaves one of these states.

Known gaps:

- An undo that finds nothing to revert isn't a change. If the program is killed between it and step 3, the page's undo runs again and reverts the step before.
- A page that connects while a large change is being stored is recorded after it. If the program is killed before that, the page is told that the result of its changes is unknown, although they weren't made.

If a change gives no result for a minute, the page is told that the result is unknown, unless the store is still working.

## Not built

- Views for pages, marks and contents, and a program that reads pages.
- Rules for thinning out history.
- Export and import, then sync: first with a folder, and encrypted before any place that isn't the user's own.
- Data without history, such as half-typed text. It would also simplify the three steps above.
