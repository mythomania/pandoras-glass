# Where things live

What keeps things on a disk: `lua/things/store.lua`, on SQLite. A program opens one with `sys.open_store`. Nothing uses it yet; the songs are still in `ui.kept`.
This says what it promises, what that rests on, what isn't built, and what can't be changed once somebody has things in a store.

How each statement is known: **[T]** tried, **[R]** read in the source named, **[C]** concluded, **[M]** from memory and not looked up. Tried on a Ryzen 9 9900X with btrfs, while other work kept the machine
at a load of 30 to 40, so times are upper limits. No phone was tried, and no other file system.

## 1. What a store is

- **A thing is an id and what is said about it.** A statement has an address (thing, field, source, item) and a value. The source is empty for a person, else the name of a program. A program's words stand beside a person's, never in their place.
- **What is so now never depends on history or on sync.** Both can be left out, thinned out or lost.
- **A change is all that one function writes.** It has a number, the place where it was made, a time, an author and words, which name values instead of copying them, so that nothing erased is left in them.
- **What is overwritten stays** unless somebody sets a rule: of a long value only what was replaced. A year in which a long text is saved every 5 seconds for 8 hours a day, with 2,000 other changes a day, is 164 MB. [T]
- **All texts are UTF-8,** names of fields, programs and undos and the words of a change as well. Anything else is refused where it comes in.
- **What is handed out is a record of functions,** from which nothing leads to more. Only the program that opened a store can say who speaks.

**Who can do what.** `store.open` gives a keeper. Its `person` is the whole store as the person has it; `for_program(author, thing)` is what a program gets: everything, or one thing with what is on it. From such a smaller store, a program

- reads, finds and changes only what is in it. Of what that links to it sees the id and the title, earlier titles too, and nothing else;
- sees the history of what is in it, also from before it was put there, but not what others called their changes;
- always speaks in its own name, and takes back only what it did itself;
- can't move anything out of it or into it, and can't link to something because it knows its id: only things that were handed to it count, however much a table looks like one.

`tests/store_test.lua` tries each of these. Two programs are told apart by their names, so whoever hands out stores has to make sure that no program gets another's.

**History.** `was` and `log` say what a field was, who said so and when; `at(change)` shows a thing or everything as it was after a change. `put_back` writes that again, as a new change, so it can be taken back like any other. If the person does it, what
a program said then is said by the person now, so that it looks as it did and no program's words are changed; what wasn't there then is deleted, which can be taken back, too.

**Undo** takes back the last change of one name (`doing`), in this or an earlier run. What somebody wrote since is left as it is, and it says which things that were.

**Searching** finds what contains the words, anywhere in its texts and also in the middle of a word: no language needs spaces for it. `lua/unicode/folding.lua` says what counts as the same: upper and lower case in all scripts, letters with and without accents (é and e, ø and o, ё and е, ß and ss),
wide, narrow and styled forms, Hiragana and Katakana, one space and several. Not the same are か and が, つ and っ, й and и, as those are other letters to who reads them. Lists are sorted by the same. A smaller store looks only through what is in it and never asks the index, so neither the answer nor
the time it takes says anything about the rest. [T]

**Nothing makes a window stand still.** What takes long goes on while the program waits for something:

- *A list* of very many things grows at its end until `is_done`. When very much has changed, the old one stays until the new one is there. By a field that its kind was never sorted by, it's sorted by title until then. Whoever waits for that asks again every 20 ms until it is, so it needs no message from whoever sorts, and nothing is lost if another process was writing just then.
- *A change* while another process writes is tried for 50 ms, then it waits its turn: `change` returns false, all later ones go behind it, and `ended` is called when it's done or has failed. `keeper.waiting()` says how many wait. Whoever shows what was typed keeps showing it until then, and says after a second or so that
  something else is storing. *No view does that yet.* If the program ends before, `close` stores them; what another process that writes for 5 seconds without a pause keeps it from is lost, and it says how many that is; if it's killed, they're lost.
- *Waiting for the disk, sorting, and the words for the index* are the work of another process, `lua/things/helping.lua`. `sys.open_store` (`lua/linux/stores.lua`) starts one for each store that is open, and it ends with it. If it's killed, the program does its work. It isn't locked, as it reads and writes only what we wrote.

A thing that has just changed isn't in the index yet. Until it is, it's looked through itself, so it's found at once.

At once and not in pieces, as they are small in all that we know: `log`, `parts`, the links of one thing, `put_back` of a whole smaller store, and a list that is asked for in the middle of a change, as it has to be right for whoever goes on writing.

## 2. What can't be changed later

All else is a file of ours, or can be made anew by writing each store once from its own export.

1. An id is a text without meaning.
2. The address of a statement: thing, field, source, item.
3. A change has a number and a place, and no number is given twice. A copy that was restored from a backup is another place.
4. What "seen" means: everything from this place up to this number.
5. The types of values: text, number, boolean, link, content, nothing. New ones can be added.
6. A field never changes its meaning or type. A new meaning is a new name.
7. What a version doesn't know, it keeps and hands on.

Nothing of this is on a disk yet, so today it can still be changed. SQLite, its tables, how values are packed, and the functions below aren't on the list.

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

[T] So whoever opens a store calls `settle` once after some changes, and always before something is sent to another place. It waits for the disk once, for everything until then.

**Power cuts:** 600 changes run in a store while every write and each wait for the disk is noted; every 25 changes it settles. Then the power is cut at random moments: what was waited for is there, of all other writes any part of 512 bytes is there or not, in any order.
Each time the store is opened again. It has to be whole, with all changes until some moment and nothing of a later one, in titles, links, lists, texts, the past and the words; what was settled has to be there; and it has to go on from there. [T]

| | wrong | lost at the end |
|---|---|---|
| as it is | 0 of 1,000 | 9 changes, at most 25 |
| planted: it never waits for the disk | 193 of 200 | |
| planted: `settle` doesn't wait | 145 of 200 | |

`tests/store_test.lua` does it 60 times (`CUTS`), and 20 times with each mistake, which it has to find. It needs a C compiler. It leaves out what file systems do with directories, and real disks.

**A file of our own** is written by `replace_file` in `lua/linux/files.lua`: the bytes into a new file, a wait for the disk, the new name, and a wait for the directory. Without the first wait, some file systems store the name before the bytes, and a power cut leaves an empty file [C]. `sys.replace_file`
hands it to programs; `examples/run.lua` saves its state with it. The test checks the order, as a power cut can't be tried there. [T]

## 4. SQLite

**Why SQLite:** the power cuts; changes that needn't wait for the disk; an index of words; any tool opens the file. LMDB reads faster, but only waiting for the disk makes it safe, 6.6 ms for each change, and it took 482 MB for a million things instead of 227. [T] Our own would be a log, a tree and an index, each of which needs years of power cuts.

**`librows.so`** is SQLite 3.55.0 and `tools/rows.c`, 278 lines with eleven functions, which are all it exports, and what cuts texts into pairs of characters for SQLite's index of words (FTS5). `tools/native.sh <out> <target> rows` builds it for both architectures. A statement gets its values as bytes and gives its rows as bytes, so no address of SQLite's
reaches Lua, and nothing has to be claimed about how long a text lives. All 45 claims are about our own file, and a test compares what they quote with what is there. Whoever changes `data/c/rows/rows.h` or `tools/rows.c` gives `rows_version` another number, looks at the claims, builds, and runs `tools/claims/keep.lua`.

- **One thread** (`SQLITE_THREADSAFE=0`): two threads of one process may not use it at the same time. We have one.
- Files are only for this user (0600). Extensions can't be loaded, and no statement can write to SQLite's own tables.
- `VACUUM INTO` makes a copy. Copying the file while it's in use can give a damaged one [R], and so can opening and closing it with other functions: on Linux that drops SQLite's locks [R].

**`lua/things/rows.lua`** packs and unpacks: a file, queries with values, changes that are all or nothing. A query is read by `one`, or by `each`, which ends the reading wherever it stops: one that stays open keeps SQLite from emptying its log, and no change can be made meanwhile. Who holds a database can do anything in it, and who holds the library can open any file, so a program gets neither. A whole number from 2^53 on is stored as a double, as that's what it is in Lua.

**Several processes can have the same file open.** `change` takes the lock for writing before it reads, so nobody writes in between, and it waits 50 ms for it. Three processes made 20,000 changes each at the same time, each reading the last number and writing the next: 60,000 different numbers, none missing, the file whole. [T]
The file has to be on a disk of this machine. SQLite had a bug until 3.51.3 that could damage a file with several connections [R].

## 5. How the store is on the disk

`lua/things/kept.lua` holds the tables, `packed.lua` how a value and a difference are written, `found.lua` the lists. All that is said of a thing now is in one row, long values in rows of their own; the past, links and lists have their tables.

Of a long value, only what was replaced is kept, as the difference that leads back, and a whole one at least every 1,000 times. 2,300 changes of a text of 120 KB take less than 12 MB instead of 250. [T]

**The log** that changes are written to first is brought into the file by the other process, once a second while there is much to do. If somebody writes so much without a pause that it can't keep up, the program helps from 64 MB on, and from 256 MB on each change waits for it, up to 5 seconds for every 64 MB more. Otherwise the log would fill the disk: 7 GB for 200 MB of things, when this was missing. [T]

**A list** holds 4 bytes for each thing in it, so any place in it is there at once. After up to 64 changes only those things are looked at again.

**The index of words** has each pair of neighboring characters, folded, and each character by itself; not the texts. A text of more than some KB is in several pieces that overlap by 196 bytes; what is longer than that is looked up by its beginning, and then in the text itself. Without the characters by themselves it would be a third smaller, but one letter would take 100 ms. [T]

`tests/store/simple.lua` does the same with plain tables, and random steps are compared with it: changes, errors in the middle, searches, lists that aren't done while things change, undo, history, smaller stores, two that have the file open, and opening it again.

**1,000,000 things** with six fields each, by `tests/store/run.lua large`, with the other process and a disk that others kept busy [T]. 436 MB, 83 of them for the words. *Longest* is the longest that a window couldn't have answered meanwhile.

| | median, or until all is there | longest |
|---|---|---|
| opening | 3 ms | |
| one thing, all its fields | 0.07 ms | 4 ms |
| the list of all by title, the first time | 227 ms; the first 12,000 after 4 ms | 5 ms |
| 50 from any place of it, with two fields | 2.3 ms | 39 ms |
| the 3,334 with one tag | 60 ms | 10 ms |
| a search: “s” finds 568,049, “store” 3,849, “時間” 4,902, “zq” none | 215, 91, 87, 92 ms | 19 ms |
| a change of a title | 0.3 ms | 34 ms |
| the same, with the list right after it | 8.6 ms | 20 ms |
| the words of 600 changes into the index | 0.2 s | 5 ms |
| all as it was 100 changes ago | 58 ms | 24 ms |
| **the list by another field, the first time ever** | **73 s**, by title until then | 30 ms |
| bringing them in, a thousand in each change | 243 s | 3.5 s |
| their words into the index, after that | 64 s | 43 ms |

Until those are in the index, a search looks through the things themselves: 20 s for all when none of them is, 38 ms at the longest.

Sorting by another field happens once for each kind and field; it takes one to two seconds for 20,000 things. Memory: 318 MB with all these lists.

## 6. What isn't built

In this order; each step is of use without the next.

1. The songs and `ui.kept` on it; a program's own store; what a view says when a change couldn't be stored.
2. Large contents, parts of pictures and texts; a manga page as an example.
3. Rules for history, erasing.
4. Export and import, then sync: a folder first, encryption before any place that isn't one's own.
