# Where things live

A design, of which the lowest layer is built: SQLite with its bindings, `lua/things/rows.lua`, and files that survive a power cut. The store itself isn't.
This says what those rest on, what isn't built, and what can't be changed once somebody has things in a store.

How each statement is known: **[T]** tried, **[R]** read in the source named, **[C]** concluded, **[M]** from memory and not looked up. Tried on a Ryzen 9 9900X with btrfs, while other work kept the machine
at a load of 30 to 40, so times are upper limits. No phone was tried, and no other file system.

## 1. What a store is

*Not built.*

- **A thing is an id and what is said about it.** A statement has an address (thing, field, source, item) and a value. The source is empty for a person, else the name of a program. A program's words stand beside a person's, never in their place.
- **What is so now never depends on history or on sync.** Both can be left out, thinned out or lost.
- **A change is all that one function writes.** It has a number, the place where it was made, a time, an author and words, which name values instead of copying them, so that nothing erased is left in them.
- **What is overwritten stays** unless somebody sets a rule: of a long value only what was replaced. A year in which a long text is saved every 5 seconds for 8 hours a day, with 2,000 other changes a day, is 164 MB. [T]
- **What is handed out is a record of functions,** from which nothing leads to more. Only the program that opened a store can say who speaks.

## 2. What can't be changed later

All else is a file of ours, or can be made anew by writing each store once from its own export.

1. An id is a text without meaning.
2. The address of a statement: thing, field, source, item.
3. A change has a number and a place, and no number is given twice. A copy that was restored from a backup is another place.
4. What "seen" means: everything from this place up to this number.
5. The types of values: text, number, boolean, link, content, nothing. New ones can be added.
6. A field never changes its meaning or type. A new meaning is a new name.
7. What a version doesn't know, it keeps and hands on.

Nothing of this is on a disk yet, so today it can still be changed. SQLite, its tables, how values are packed, and the ten functions below aren't on the list.

## 3. What is promised

| | |
|---|---|
| the program ends at any moment | every finished change is there |
| a power cut | never half a change, never a damaged file. The last changes can be missing, always the latest ones, never one from the middle |
| disks that lie about writing, or are damaged | nothing |

SQLite does it with a write-ahead log that is only stored as a whole when asked (`synchronous = NORMAL`): *"WAL mode is always consistent with synchronous=NORMAL, but WAL mode does lose durability"* (sqlite.org/pragma.html) [R].

| a small change | median | the slowest of 100 |
|---|---|---|
| **this way** | 0.011 ms | 8 ms |
| waiting for the disk each time (`FULL`) | 9.5 ms | 34 ms |
| a new file, stored and renamed | 9.7 ms | 32 ms |

[T] So a store will wait for the disk once after some changes, and always before it sends something to another place. That's `settle`, *not built*.

**Power cuts:** 600 changes ran while every write and each wait for the disk was noted. Then 4,000 cuts at random moments: what was waited for is there, of all other writes any part of 512 bytes is there or not, in any order. [T]

| | damaged or halved | lost at the end |
|---|---|---|
| `NORMAL` | 0 of 4,000 | 2 changes, at most 9 |
| `FULL` | 0 of 4,000 | none |
| `OFF`, to see whether the test finds anything | 3,820 of 4,000 | |

This ran in a trial with the same SQLite and *isn't in the tests yet*; it comes with the store. It leaves out what file systems do with directories, and real disks.

**A file of our own** is written by `replace_file` in `lua/linux/files.lua`: the bytes into a new file, a wait for the disk, the new name, and a wait for the directory. Without the first wait, some file systems store the name before the bytes, and a power cut leaves an empty file [C]. `sys.replace_file`
hands it to programs; `examples/run.lua` saves its state with it. The test checks the order, as a power cut can't be tried there. [T]

## 4. SQLite

**Why SQLite:** the power cuts; changes that needn't wait for the disk; an index of words; any tool opens the file. LMDB reads faster, but only waiting for the disk makes it safe, 6.6 ms for each change, and it took 482 MB for a million things instead of 227. [T] Our own would be a log, a tree and an index, each of which needs years of power cuts.

**`librows.so`** is SQLite 3.55.0 and `tools/rows.c`, 192 lines with ten functions, which are all it exports. `tools/native.sh <out> <target> rows` builds it for both architectures. A statement gets its values as bytes and gives its rows as bytes, so no address of SQLite's
reaches Lua, and nothing has to be claimed about how long a text lives. All 44 claims are about our own file. Whoever changes `data/c/rows/rows.h` or `tools/rows.c` gives `rows_version` another number, looks at the claims, builds, and runs `tools/claims/keep.lua`.

- **One thread** (`SQLITE_THREADSAFE=0`): two threads of one process may not use it at the same time. We have one.
- Files are only for this user (0600). Extensions can't be loaded, and no statement can write to SQLite's own tables.
- `VACUUM INTO` makes a copy. Copying the file while it's in use can give a damaged one [R], and so can opening and closing it with other functions: on Linux that drops SQLite's locks [R].

**`lua/things/rows.lua`** packs and unpacks: a file, queries with values, changes that are all or nothing. Who holds a database can do anything in it, and who holds the library can open any file, so a program gets neither. A whole number from 2^53 on is stored as a double, as that's what it is in Lua.

**Several processes can have the same file open.** `change` takes the lock for writing before it reads, so nobody writes in between, and it waits up to 5 seconds for it. Three processes made 20,000 changes each at the same time, each reading the last number and writing the next: 60,000 different numbers, none missing, the file whole. [T]
The file has to be on a disk of this machine. SQLite had a bug until 3.51.3 that could damage a file with several connections [R].

## 5. What isn't built

In this order; each step is of use without the next.

1. The store on disk: things, changes, smaller stores, programs' stores, undo, history, finding, several processes that notice each other, `settle`, and the power cuts as a test.
2. The songs and `ui.kept` on it; a program's own store.
3. Large contents, parts of pictures and texts; a manga page as an example.
4. An index of words by pairs of characters, rules for history, erasing.
5. Export and import, then sync: a folder first, encryption before any place that isn't one's own.
