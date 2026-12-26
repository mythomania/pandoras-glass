# Where things live

What keeps things on a disk: `lua/things/store.lua`, on SQLite. A program opens one with `sys.open_store`.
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
a program said then is said by the person now, so that it looks as it did and no program's words are changed; what wasn't there then is deleted, with what is on it, which can be taken back, too.

**Undo** takes back the last change of one name (`doing`), in this or an earlier run. It takes back what that change said, and never what somebody else said, also if that's the same: if two windows delete the same song, it's back only after both have taken it back. For that, what is said already
is noted again if somebody says it who has an undo of their own; a program that says the same again and again still writes nothing.

- What is left as it is, is told for each field, with the reason: written since, deleted since, moved out of reach, already as it was, or still so because somebody else says the same.
- On something deleted nothing is taken back, and nothing comes back to where it would be on something deleted.
- If nothing can be taken back, it's no change: nothing in the history, nothing to do again, and the next step is about the change before.
- What a change made goes when it's undone. If nobody else said anything about it, nothing of it is left. If programs did, or put parts on it, it's deleted with all that is on it. If a person has written on it since, it stays, and that's told.
- Doing it again takes back what undo did, by the same rules.

**The words of a change** quote a value with at most 60 characters, on one line. That is done when they're read, so nothing is copied.

**Searching** takes conditions, as finding does everywhere (docs/finding.md): `store.find({ kind = "song", conditions = property.typed("blue gar") })`. A kind and links stand beside them, as what a thing is and what it's linked to are no properties. What the
things say is filed as for everything else that is searched (`lua/finding/by_value.lua`), so the link or the condition that the fewest have leads to those that fit, and only these are looked at. Only "not" and an empty text lead nowhere, and then each thing of that kind is looked at. It finds what contains the text, anywhere in its texts and also in the middle of a word: no language needs spaces for it. `lua/unicode/folding.lua` says what counts as the same: upper and lower case in all scripts, letters with and without accents (é and e, ø and o, ё and е, ß and ss),
wide, narrow and styled forms, Hiragana and Katakana, one space and several. Not the same are か and が, つ and っ, й and и, as those are other letters to who reads them. Lists are sorted by the same. A smaller store looks only through what is in it and never at what is filed, so neither the answer nor
the time it takes says anything about the rest. [T]

**Nothing makes a window stand still.** What takes long goes on while the program waits for something:

- *A list* of very many things grows at its end until `is_done`. When very much has changed, the old one stays until the new one is there. By a field that its kind was never sorted by, it's sorted by title until then. Whoever waits for that asks again every 20 ms until it is, so it needs no message from whoever sorts, and nothing is lost if another process was writing just then.
- *A change* while another process writes is tried for 50 ms, then it waits its turn: `change` returns false, all later ones go behind it, and `ended` is called when it's done or has failed. `keeper.waiting()` says how many wait. Whoever shows what was typed keeps showing it until then, and says after a second or so that
  something else is storing. The songs do (section 8). If the program ends before, `close` stores them; what another process that writes for 5 seconds without a pause keeps it from is lost, and it says how many that is; if it's killed, they're lost.
- *A change to very many things* runs for at most 30 ms at once. Then it stands still in the middle, `change` returns false, and it goes on in `work`, some ms at a time, before all later ones. It stays one change: until all of it is stored, everybody sees
  everything as it was before, also this window; afterwards all of it, at once. If it fails, the program ends or the power is cut, nothing of it was. `keeper.waiting()` also says how many values it has written, and of how many, if that's known, as it is for undo. What is changed meanwhile, here or in
  another process, waits until it's done.
- *Waiting for the disk, sorting, and filing what things say* are the work of another process, `lua/things/helping.lua`. `sys.open_store` (`lua/things/keepers.lua`) starts one for each store that is open, and it ends with it. If it's killed, the program does its work. It isn't locked, as it reads and writes only what we wrote.

A thing that has just changed isn't filed as it is now yet. Until it is, it's looked through itself, so it's found at once.

At once and not in pieces, as they are small in all that we know: `ids()` of a list, 70 ms for 100,000; `log`, `parts`, the links of one thing, `put_back` of a whole smaller store, and a list that is asked for in the middle of a change, as it has to be right for whoever goes on writing.

## 2. Parts and large contents

**A part is a thing of its own**, so it can be tagged, linked, corrected and taken back like any other. These fields make one, and `lua/things/places.lua` writes and reads the notation:

| field | |
|---|---|
| `of` | the thing it's on. Parts can be on parts: a line in a bubble in a panel |
| `where` | which field of that thing, and where in it, as in the fragment of an address: `image#xywh=pixel:120,340,60,80`, `text#char=120,180&before=…&after=…`, `film#t=10,20` (W3C Media Fragments, RFC 5147). A search for words leaves it out |
| `on` | for a picture or a film: the content it was marked on. If the page has got another scan since, the mark says so instead of pointing somewhere |
| `quote` | for a text: the words themselves |

A part of a text is found again after the text has changed: by its words, and by up to 96 bytes on each side. If the words are there several times, the surroundings decide, then the nearest. If somebody corrected the words themselves, what is between the same surroundings now is it. If nothing fits, it's lost, and is shown as that with its words, not put somewhere.

**A manga page** is made of just this: a page with an `image`; marks on it, whose field `shows` links to one or more wiki entries; and lines of dialogue on it, with `text`. None of these kinds or fields is known to the store.

**Finding by what is on it:** a query `with_parts` counts what's on a thing as its own. So `{ kind = "page", links = { shows = { id, other } }, conditions = property.typed("剣") }` finds pages that show both and have the word, each on some part or on the page itself. Without `with_parts`, the same query finds the marks and lines.

**Read by a program, corrected by a person** (`lua/things/reading.lua`): the program says what it read, the person's correction stands beside it and is the one that's heard and found. `said("text")` shows both. When the program reads again, it finds its own lines again by where they are, as a new thing each time would lose what the person said about the old one. So

- a correction stays, and the program's own words beside it become the new ones;
- a line that the person deleted stays deleted, also if the program sees it again;
- a line that the person drew gets the program's words beside the person's, not a second line on top;
- a line that isn't there any more is deleted, unless a person ever said anything about it.

**What is deleted** takes what is on it along, in the same change; `restore` brings back just what went with it, not what was deleted before. On something deleted nothing new can be put, so a program that is late doesn't leave lines without a page.

**A large content is a file,** next to the store: `things-contents/<SHA-256>`, as it is. So FFmpeg and everything else can read it, and memory doesn't grow with it. The store only has its name and size.

- It's written once and never changed. The same bytes are there only once.
- It goes there in pieces, in the other process: into a file `new-…`, a wait for the disk, the new name, a wait for the directory. **Only then is it handed to whoever wants to say something with it.** So a change never names something that isn't there, whenever the power fails.
- What no change names after a day is deleted: from a program that ended in between.
- A copy of a store needs the directory, too: first the store, then that, as it only gets more.
- What was named once stays, also when the page is deleted, as that can be taken back. Until there are rules for history, nothing gives that space back.
- A program gets a content as a record that can be read. Knowing a hash gives nothing, and a program gets no path. `keeper.path_of` has it, for whoever opens pictures.

*Why files:* in SQLite each byte would be written twice, copies of the store would take as long as all films do, and FFmpeg couldn't read it. *Why SHA-256:* everything else can check it, and two stores that have the same picture give it the same name. It's 100 MB/s here in plain Lua, felt only as how long it takes until a film is in.

## 3. What can't be changed later

All else is a file of ours, or can be made anew by writing each store once from its own export.

1. An id is a text without meaning.
2. The address of a statement: thing, field, source, item.
3. A change has a number and a place, and no number is given twice. A copy that was restored from a backup is another place.
4. What "seen" means: everything from this place up to this number.
5. The types of values: text, number, boolean, link, content, nothing. New ones can be added.
6. A field never changes its meaning or type. A new meaning is a new name.
7. What a version doesn't know, it keeps and hands on.
8. A content is named by the SHA-256 of all its bytes.
9. What `of`, `where`, `on`, `quote`, `gone`, `kind` and `title` mean, and the notation in `where`. New ways to say where can be added.

SQLite, its tables, how values are packed, where contents lie, and the functions below aren't on the list.

## 4. What is promised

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

Every 60th change is to 500 other things as well and stands still at each value, with so little memory that much of it is in the log long before it's done. All of them have to say the same number. [T]

Every tenth change also brings a picture as a file and names it. There, of what wasn't waited for, new names are there or not as well, and the bytes in parts of 4 KB. Every picture that a change names has to be there, byte for byte. [T]

| | wrong |
|---|---|
| as it is | 0 of 120 |
| planted: no wait for the file | 20 of 20 |
| planted: no wait for the directory | 16 of 20 |

`tests/store_test.lua` does it 60 times (`CUTS`), and 20 times with each mistake, which it has to find. It needs a C compiler. It leaves out real disks.

**A file of our own** is written by `replace_file` in `lua/linux/files.lua`: the bytes into a new file, a wait for the disk, the new name, and a wait for the directory. Without the first wait, some file systems store the name before the bytes, and a power cut leaves an empty file [C]. `sys.replace_file`
hands it to programs; `examples/run.lua` saves its state with it. The test checks the order, as a power cut can't be tried there. [T]

## 5. SQLite

**Why SQLite:** the power cuts; changes that needn't wait for the disk; an index of words; any tool opens the file. LMDB reads faster, but only waiting for the disk makes it safe, 6.6 ms for each change, and it took 482 MB for a million things instead of 227. [T] Our own would be a log, a tree and an index, each of which needs years of power cuts.

**`librows.so`** is SQLite 3.55.0 and `tools/rows.c`, 291 lines with twelve functions, which are all it exports, and what cuts texts into pairs of characters for SQLite's index of words (FTS5). `tools/native.sh <out> <target> rows` builds it for both architectures. A statement gets its values as bytes and gives its rows as bytes, so no address of SQLite's
reaches Lua, and nothing has to be claimed about how long a text lives. All 51 claims are about our own file, and a test compares what they quote with what is there. Whoever changes `data/c/rows/rows.h` or `tools/rows.c` gives `rows_version` another number, looks at the claims, builds, and runs `tools/claims/keep.lua`.

- **One thread** (`SQLITE_THREADSAFE=0`): two threads of one process may not use it at the same time. We have one.
- Files are only for this user (0600). Extensions can't be loaded, and no statement can write to SQLite's own tables.
- `VACUUM INTO` makes a copy. Copying the file while it's in use can give a damaged one [R], and so can opening and closing it with other functions: on Linux that drops SQLite's locks [R].

**Databases of others** (`tables/sqlite_apart.lua`) are read by the same library, in a process that is locked in. For them there's `rows_open_to_read`: it can't write at all, where `query_only` still brings a log into the file.

**`lua/things/rows.lua`** packs and unpacks: a file, queries with values, changes that are all or nothing. A query is read by `one`, or by `each`, which ends the reading wherever it stops: one that stays open keeps SQLite from emptying its log, and no change can be made meanwhile. Who holds a database can do anything in it, and who holds the library can open any file, so a program gets neither. A whole number from 2^53 on is stored as a double, as that's what it is in Lua.

**Several processes can have the same file open.** `change` takes the lock for writing before it reads, so nobody writes in between, and it waits 50 ms for it. Three processes made 20,000 changes each at the same time, each reading the last number and writing the next: 60,000 different numbers, none missing, the file whole. [T]
The file has to be on a disk of this machine. SQLite had a bug until 3.51.3 that could damage a file with several connections [R].

## 6. How the store is on the disk

`lua/things/kept.lua` holds the tables, `packed.lua` how a value and a difference are written, `found.lua` the lists. All that is said of a thing now is in one row, long values in rows of their own; the past, links and lists have their tables.

Of a long value, only what was replaced is kept, as the difference that leads back, and a whole one at least every 1,000 times. 2,300 changes of a text of 120 KB take less than 12 MB instead of 250. [T]

**The log** that changes are written to first is brought into the file by the other process, once a second while there is much to do. If somebody writes so much without a pause that it can't keep up, the program helps from 64 MB on, and from 256 MB on each change waits for it, up to 5 seconds for every 64 MB more. Otherwise the log would fill the disk: 7 GB for 200 MB of things, when this was missing. [T]

**A change that stands still** is one transaction of SQLite that stays open, on a connection of its own; `in_pieces` (`lua/sandbox.lua`), a coroutine, stops it at a value that it reads or writes. Meanwhile all that is read comes over another connection, which SQLite shows everything as it was before.
So nothing new has to be right after a power cut, and no list or search has to know of half a change. The price is that nobody else can write meanwhile. The alternative was to store only what is to be done, show it at once, and do it later in small changes: then everything that reads, also in other processes,
would have to put the two together for each value, each list and each search.

**Where the time goes,** for 100,000 songs deleted by one change [T]. SQLite alone needs 1.1 s for that, 2.5 s for taking it back and 2.9 s for doing it again, as for each song rows in four or five tables are read or written, and past values looked up; the rest is Lua. All of it was 5.2 s and is 3.4 s
since things are stored in the order in which they lie in the table, a thing is read by one query instead of three, and parts are looked for without storing first what was written until then. The plain tables in memory that this replaces took 0.2 s: they had no past, no lists to keep sorted, and nothing on a disk.
Less than about a second would need fewer tables.

`tests/store/run.lua many`, with the other process, and a window that shows 50 titles every 16 ms [T]:

| 100,000 songs in one change | at once | until it's done | longest piece | slowest picture meanwhile |
|---|---|---|---|---|
| deleted | 30 ms | 3.6 s | 10 ms | 6 ms |
| taken back | 30 ms | 4.7 s | 13 ms | 4 ms |
| done again | 30 ms | 5.2 s | 12 ms | 8 ms |
| taken back again | 30 ms | 6.5 s | 82 ms | 4 ms |
| done again | 50 ms | 5.6 s | 58 ms | 14 ms |

The two long pieces: from 64 MB of log on, this process brings it into the file itself, so that the disk can't get full. Without that, the longest was 25 ms. The list is right 0 to 10 ms after the change is done. Memory: 159 MB.

**A store of an older format** is brought up to date when it's opened. What was undone before format 4 can't be done again, and a change that was done again before it can't be undone, as it wasn't noted then who took back what; that's told as "changed".

**A list** holds 4 bytes for each thing in it, so any place in it is there at once. After up to 64 changes only those things are looked at again.

**Finding by what things say** is the same as in docs/finding.md, in tables of the store's own file: each value by its field, and each word. The folded texts are there once more, so that what was filed can be taken out. What is deleted is taken out as well, and filed again if it's restored. Erasing isn't built; it has to take out what is
filed in the same change. Until version 4 the file had each pair of neighboring characters instead. A store of that version is brought to 5 when it's opened, and an older program can't open it any more.

**A list** that few fit is made of those: up to 500, or a 200th of all things. They are looked at and sorted. If more fit, they are marked, and the list of all of that kind, which is sorted already, is gone through. So that takes longer only with how many fit, too.

`tests/store/simple.lua` does the same with plain tables, and random steps are compared with it: changes, errors in the middle, searches, lists that aren't done while things change, undo, history, smaller stores, two that have the file open, and opening it again.

**1,000,000 things** with six fields each, by `tests/store/run.lua large`, with the other process and a disk that others kept busy [T]. 436 MB. *Longest* is the longest that a window couldn't have answered meanwhile.

| | median, or until all is there | longest |
|---|---|---|
| opening | 3 ms | |
| one thing, all its fields | 0.07 ms | 4 ms |
| the list of all by title, the first time | 227 ms; the first 12,000 after 4 ms | 5 ms |
| 50 from any place of it, with two fields | 2.3 ms | 39 ms |
| the 3,334 with one tag | 60 ms | 10 ms |
| a change of a title | 0.3 ms | 34 ms |
| the same, with the list right after it | 8.6 ms | 20 ms |
| all as it was 100 changes ago | 58 ms | 24 ms |
| **the list by another field, the first time ever** | **73 s**, by title until then | 30 ms |
| bringing them in, a thousand in each change | 243 s | 3.5 s |

That was before version 5, which finds differently. With 100,000 things of five fields, some on others, tried once: "s" finds 38,503 songs in 0.2 s, "store" 3,478 in 4 ms, "時間日" 4 in 1 ms, and a number between two others 43 in 2 ms. The file has 57 MB, and had 40 before. Filing all of them takes 17 s, and took 6 before. While
that goes on, a search looks through what isn't filed yet. A text of 0.6 MB takes 0.2 s to file, in the other process, and whoever changes something meanwhile waits for that.

Sorting by another field happens once for each kind and field; it takes one to two seconds for 20,000 things. Memory: 318 MB with all these lists.

**50,000 pages with eight parts each,** 450,500 things, and a file of 900 MB, by `tests/store/run.lua pages`, while about 70 other processes wanted the processor [T]. So each of these can be several times shorter, and *longest* says more about them than about the store: a piece of the work is meant to take 4 ms. 141 MB without the file.

| | median, or until all is there | longest |
|---|---|---|
| opening | 7 ms | |
| pages by one who is on them (300), by two (100) | 0.4, 0.3 s | 95 ms |
| pages by a word of the dialogue: “zanzibar” (50), “store” (847), “剣” (3,807) | 0.04, 0.7, 1.9 s | 161 ms |
| pages by “e”, which is in 50,000 of them | 16 s | 220 ms |
| all parts of a page, with what they say | 0.5 ms | 60 ms |
| a line corrected, with a list of pages by a word after it | 6 ms | 481 ms |
| a page deleted, or taken back | 0.9 ms | 81 ms |
| the file of 900 MB until it's in | 27 s | 69 ms |
| 64 KB from any place of it | 0.2 ms | 19 ms |
| a picture of 1 MB until it's in | 71 ms | |

Memory: 43 MB, 2 MB more while the file came in, and 15 MB in the other process. A list by what is on things shows nothing until all is there.

## 7. What isn't settled or built

**How long an id is,** is settled: 16 random bytes, 128 bits, as 32 hexadecimal digits. It can't be changed once there are real things. How likely it is that any two of all things that ever meet in one store have the same one, wherever they were made, follows from how many there are and how many random bits each has [C]; the sizes are measured with 100,000 ids as a list in JSON [T]:

| | bits | in JSON | compressed | two the same among 10⁹ |
|---|---|---|---|---|
| **32 hexadecimal digits, as it is** | 128 | 3.5 MB | 2.0 MB | 10⁻²¹ |
| 22 letters, large and small | 128 | 2.5 MB | 1.8 MB | 10⁻²¹ |
| 20 letters, small, and digits (base 32) | 100 | 2.3 MB | 1.5 MB | 4·10⁻¹³ |
| 16 letters, large and small | 96 | 1.9 MB | 1.4 MB | 6·10⁻¹² |
| 16 letters, small, and digits | 80 | 1.9 MB | 1.2 MB | 4·10⁻⁷ |
| numbers, as this store counts its things | | 0.6 MB | | not the same elsewhere |

So shorter ones would save about half on the line. That isn't needed: whoever chooses everything sends no ids, but "all of this list, except these" (section 8).

**Notes without history,** such as half-typed text: not decided. They would be a table of their own next to these, with an address and a value and no change, so nothing here is in their way.

**Not built,** in this order; each step is of use without the next.

1. The songs and `ui.kept` on it; a program's own store; what a view says when a change couldn't be stored: built, see section 8.
2. Views for pages, marks and contents, and a real program that reads.
3. Rules for history, erasing; then also contents that nobody needs any more.
4. Export and import, then sync: a folder first, encryption before any place that isn't one's own.

## 8. A program's own store, and the songs in it

**Each program gets a file of its own,** `$XDG_STATE_HOME/everything/stores/NAME`. Whoever starts the program opens it and hands it what is in it (`lua/example/own.lua`): no path, no way to open another, nothing of the keeper. So it's private from other programs because they never get hold of it, and not because they are asked to keep out. The person can open the file, with this library or any other SQLite.

*Why not one store for all, with a part for each program:* a part can't use what is filed or the sorted table, as the time that takes would say something about the rest. 100,000 songs would be looked through one by one. What several programs are to share belongs in a store that isn't a program's own; that isn't decided here.

**What the program says and what the person says stay apart.** The songs that the example invents are the program's words. A rename or a delete is the person's, also from another device, and stands beside them.

| what | as |
|---|---|
| a song | a thing of kind `song`: `title`, `seconds`, and `artist`, a link to a thing of kind `artist`. So a search finds titles only, as before |
| what is open in a window or a page | a thing for each, the program's words: its form, and what `ui.kept` gives, in four fields, so that only what is different is written |
| which windows there are, which devices are let in | the program's words, one text each |
| up to where the line has done what a page sent | a thing for each page, see below |

`ui.kept` itself stays as it is: it knows of no store, and runs in a page too.

**The songs have two sources behind one interface** (`Source` in `song_handing.lua`): `stored_songs.lua` is the store, `songs.lua` has them only in memory, with `things/history.lua`. The second is for the page that is a whole program by itself (`page=DIR`), which has no store, and for when the store can't be opened; then the status says that nothing will be kept.

**Undo is the store's own,** one name for each device and one for all windows (`doing`). There is no second history. Taken back is only what that step said and what is still so; it's there after a new start; it has words. The place of the songs in the list, the search and the choice are the UI's, and not part of it, as before.

- *If something had to be left,* the status says so after what was taken back: "Taken back: delete 3 songs. But one has been deleted since". Or changed since, or somebody else has done the same.
- *If nothing could be taken back,* it's refused with "This has been changed since: …" or "This has been deleted since: …", and the next undo is about the step before.

**What half-typed text leaves behind** isn't settled: whether every state that was stored stays in the past, or only the latest. Now all of them stay. It's decided in one place, `Own:put_ui` in `lua/example/own.lua`.

**What touches very many songs takes a while,** some seconds for 100,000, in which the window and the pages go on. Until all of it is stored, everybody sees all songs as they were.

| | |
|---|---|
| who did it sees | after 0.3 s, "Deleting what is chosen. Until that's done, everything stays as it was.", or what is taken back or done again; and how far it is, as a progress bar that is called "Being stored" |
| everybody else, in the other windows and on the other devices | "Something large is being stored. What is done now comes after it.", and the same progress |
| at the end | "What was chosen is deleted", or what was taken back |
| Delete, undo or redo pressed again, where it was done | nothing. Also if it was pressed before anybody could know that it takes long: out of impatience it would have deleted what isn't there any more, or taken back a step further |
| the other keys | go on in the list as it still is. What is chosen meanwhile stays chosen; without that, what undo has brought back is |
| a title that is typed meanwhile | is stored after it. If the song is deleted by then, that's said beside the title |
| the window is closed | it's finished first, while it goes forward |
| the program is stopped with Ctrl+C, is killed, or the power goes | nothing of it was. A page that had asked for it says it again, and it's done once |

A small change is as it was: Delete twice in a row, or undo three times, counts each time. The view knows from `songs.storing()` that something is large; a status is told to screen readers when it changes, the progress only as often as they like, as ARIA has it for `progressbar`.

**Everything is chosen without all ids.** Up to 1,000 songs are named one by one. More are a set with a name, how many they are, and the few that aren't chosen of them: what was in a list after one change ("list 12 … winter"), or what an undo changed ("change 13 …"). It's *what was in the list then*, as it was when the ids were sent: a song that somebody brings in or renames afterwards isn't deleted with them. The
name says all that is needed to look that up in the past, so nothing is remembered for it, and it holds after a new start. The time of the change is in it, too, as after a power cut another change can get its number. A page asks for each part of a list that it shows which of it isn't in the set, so new songs are seen as not chosen.

A range over more than that, with Shift, still sends its ids, 3.5 MB for 100,000.

**When it's stored.** What is done, at once. What is open, a second after the person first did something since the last time, and when a window loses the focus or closes. A second after something was stored, the disk is waited for (`settle`), by the other process. So a power cut costs about the last second, as before.

**So that no change of a page is done twice, or said to be done and missing:** the line's record can't be part of the change itself, as undoing that would take back the record as well. So there are three, one after the other:

1. The line writes that it begins with change *n* of that page.
2. The thing does it, or refuses, which writes nothing.
3. The line writes how it ended, and then the page is told. Never before that, as it can take a while if something else is storing: a page that knew more than the next program would be taken for one whose program lost something. [T]

All three are called without a pause, so nothing gets between them, also where they wait. If the program ends after 1, it was not done, and is done when the page sends it again. After 2, there is a change behind 1, so it counts as done. That's decided once, at the start, before anything else is changed. After 3, the record says it. A power cut only takes changes from the end, so it leaves one of these three, or nothing of it.

*One gap is left:* an undo that finds nothing to take back is no change, but the store notes that the step was tried. If the program is killed right between that and 3, the page's undo is done again, and takes back the step before that one. It's some microseconds, and only for an undo that is refused.

*A page that connects while something large is being stored* is noted after it. If the program is killed before that, the page hears of what it had sent meanwhile that it isn't known whether it was done, though it wasn't. The other ways are worse: such a page would have to wait before it can send anything, or the line would have to guess, and could do something twice.

*What would be simpler:* a few bytes that are stored together with the next change, but without history and untouched by undo; the same as notes without history (section 7).

**A change can end late,** as another process may be writing: the one that files what things say does, for up to 2 seconds after very much was brought in. [T] So whoever is handed a change is told its end when it's there, and the line waits with whatever the same page has sent after it. If nobody says it for a minute, the page hears that it isn't known, unless the store still has something to do: then its end will come. What the page reads and asks is answered meanwhile. Only the question what an undo took back waits for that undo.

**What the person is told:**

| | |
|---|---|
| it has been waiting for a second | the status says "Something else is storing. This will be done after it." The keys wait, as for any change that is on its way |
| it couldn't be stored: the disk is full, or broken | it's refused with "This couldn't be stored: …" and why, where a refused change is said already: beside the field, whose text stays, or above the list. Nothing is changed |
| what is open couldn't be stored | the status says "Where you are and what is half typed can't be stored right now.", until it can be |
| the program ends, and something still waits | it's stored while closing (section 1). What is lost all the same goes to the log |

**The first start** brings in 100,000 invented songs, 50 at a time, in the pauses, which takes one to two minutes. [T] The list grows meanwhile and everything works; what a search finds grows, too. If the program ends before that's done, it goes on there the next time.

**How long it takes** with 100,000 songs is in section 6. Opening, scrolling, searching, renaming and undoing one are as fast as they were in memory; deleting them all took 0.2 s there.
