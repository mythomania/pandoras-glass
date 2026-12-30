# Keeping hold of things

A thing that the program keeps (a property set on it, an entry on the shelf, an open or closed window, typed and unsaved text, Back and Forward, recent things) is found
again after another program renamed it, moved it, or saved it by replacing the file. Before this, each of those kept a path, heard only of moves made in the program, and
lost the thing at the first `mv` from a terminal.

What the user said about it is little, and none of it settles a rule: no branch on a file's kind ("but we don't know about EVERY program that touches it"), and whether a
thing was seen to be gone decides the unclear case ("well if we didnt see it disappear for longer than [duration]..."). The rules below were proposed by the agent that
built this and answered by the coordinating agent; they are marked so. Nothing here is "settled by the user".

## The parts

- `pdog/persistent_references.lua`: what a keeper uses. A keeper asks for the **key** of the thing at an address, stores the key, and later asks where the thing with that key is.
  A key is opaque: nothing outside the source that made it reads it. Sources answer for the things that they can recognize; for anything else the key is the address, as
  before (a web address, a row of a list, a file in an archive or on another computer).
- `pdog/disk_references.lua`: the one source there is, for files and folders of this computer's disks. It has a table of records in the state folder (`kept.json`).
  This is the shape of Cap'n Proto's capabilities and of the browser's handles: an opaque token outside, a table on the side that owns the thing. It is this source's own
  table, not a registry that every kind of thing has to use.
- `pdog/address_references.lua`: wraps the keepers that are asked by address (unsaved texts, Back and Forward, the properties store), so that they store keys.
- `pdog/startup/persistent_references.lua`: makes them at the start, and keeps the copies named under "What changed on disk".

A record is `{ id, path, token, state, used, was }`. The lookups by id, by path, by token and by an earlier path are each one lookup in a map; nothing passes over all
records except the start, the sweep and writing the file.

## What a file is recognized by

The token is `volume inode birth`: the file system's id with the subvolume's id (`files.volume`: `statvfs` gives the first, `statx` the second, which btrfs fills
without being asked), the inode number, and the time of birth. The device number is not in it: on btrfs it changes at every start of the computer. Without a time of
birth (some file systems) the token is the other two, and an inode number that the file system gives to a new file can then be taken for the old one.

A token survives a rename and a move within a file system. It doesn't survive a save that writes a new file and renames it over the old one, a copy, or a move to another
file system. The path survives exactly the first of those. So neither alone is enough, and the rules use both.

## The rules

1. **The path stands and the token is the same:** it is the thing.
2. **The path stands with another token:** it is the same thing, and the record takes the new token (the coordinator's answer: "the path wins"). That is a save by
   rename, by any program and for any kind of file. The exceptions are rules 5 and 8.
3. **The path is gone:** the record's token is searched at once, only where the thing was: in the deepest folder of its path that still exists, each entry is tried in
   place of the missing name, with the rest of the path kept. That finds a rename, and a rename of any folder above it. A folder with more than 5000 entries isn't
   looked through (my pick: each entry is one look at the disk while the program waits; 5000 took about 50 ms here), and after 3 searches of
   one folder for the same name that found nothing, it isn't searched again for a minute.
4. **Found by its token anywhere a listing shows it:** every entry that a folder of the disk gives to the program (`folders.disk_folder`'s `met`) is compared with the tokens
   of records whose path is gone. That finds a move to another folder as soon as anything lists that folder. Until then the thing is "Missing".
5. **Gone for longer than 5 s, as seen, and then something has its path:** that is another thing. The record gives up the path (state `lost`) and can only be found by
   its token from then on. 5 s is my pick: a save by rename leaves the path empty for no time at all, a save that deletes first and writes then for milliseconds, and
   a person who deletes a file and makes another with its name needs longer. If the program didn't see the path empty (it didn't run, or the folder wasn't followed),
   rule 2 holds: the default for what wasn't seen is "the same thing".
6. **A copy has no key.** It gets its own when something keeps it.
7. **A move to another file system** leaves the thing "Missing": the token doesn't cross, and nothing else is tried (the coordinator's answer).
8. **In the trash, the path says nothing** (the coordinator's rule): a name there is given again once its item is gone, so another token at the path is another thing at once. It's also
   compared whenever something asks for the key of a path there.

When this program moves something, whatever was recorded at the new path before has lost it, as nothing was there a moment ago.

When a record gets another path, every record below it gets its path changed with it, and whoever follows the table hears of each (`keeping.follow`): the program shows
windows on it again where it is (`program.lua`'s `after_move`, the same code that runs after a move made in the program), and rewrites the paths in the look settings
of folders, which stay paths because people write them.

So that rule 5 doesn't depend on a window being open, the folders that hold kept things are followed. Measured in the box, on the made-up trees named, with the
program's window on the tree's top folder, 12 s after the start:

| Kept things | In folders | Watches of the kernel | Lua memory | Resident memory | CPU until then |
|---|---|---|---|---|---|
| none (3000 folders on disk) | | 12 | 35 MB | 81 MB | 1.0 s |
| 3000 | 3000 | 3012 | 65 MB | 162 MB | 1.3 s |
| 3000 | 300 | 312 | not measured | 131 MB | 1.0 s |
| 3000 | 1 | 13 | 42 MB | 92 to 119 MB | 0.9 s |
| 6000 | 1 | 13 | 46 MB | 137 MB | 1.3 s |

A record costs about 1.7 kB, a followed folder about 10 kB of Lua memory and 27 kB of resident memory, most of it in what `pdog.folder_watcher` and the folder's
reach keep for each folder, which were made for a few windows. That can't be had for nothing, so it is bounded: 1024 folders are followed at most (my pick: about
10 MB of Lua memory at worst), the first ones that are asked for. What is kept in a folder beyond that is looked at when it's asked for and at each start, so rule 5 can't
apply there: a new file at its path is taken for the same thing. The resident memory varied by 30 MB between two runs of the same case; the Lua memory was measured
after a full collection.

## Each keeper

| Keeper | Stores | When the thing is elsewhere |
|---|---|---|
| Properties in the store (`set_properties`, `kept_places.in_store`) | the key | they are listed and searched at its path of the moment |
| Open windows, windows that weren't opened this time, recently closed windows, recent things (`program.lua`) | the key, in `open.json` | an open window shows it again there, with what was typed; the others open there |
| Back and Forward (`kept_places.visits`) | keys | they lead there |
| Typed and unsaved text (`kept_places.written`) | the key | it is offered in the window of the thing where it is |
| The shelf | the address in the clipboard history, as before, and the shelf tells the table its paths | the entry is written anew with the new path when the shelf is read |
| The look settings of a folder | the path | rewritten when a move is learned of (the coordinator's answer) |
| Links on a board | as before (the coordinator's answer) | not followed |

The shelf keeps addresses because its entry is a clipboard copy whose text other parts read as addresses (`clipboard_history.lua`, pasting, boards): a key there would reach
programs that paste it. A record keeps the last 4 paths that it had (`was`), so that an entry with an old path still leads to the thing.

A record that nothing holds (no property, not on the shelf) and that wasn't used for 400 days is removed (my pick: longer than anything unheld lasts, a closed window
is forgotten after 60 days).

## Identifiers

An id is `MMMMMM.IIIIIIIIIIIIIIII`: the first 6 hex digits of the table's maker id, a point, and 16 hex digits from 8 random bytes. The maker id is 16 random bytes,
written once in the file (`maker`), and belongs to one line of writing, not to the hardware: a table that can't be read gets a new one. The user's words were only
"machine id + item id possibly" and that the machine shouldn't have to give "its own uuid 3000000 times".

The item part is random and not a count; that is my pick. A count is only unique if its last value is safely on disk before the next id is handed out, or a crash gives
an id twice, so every new id would wait for the disk; a count also tells how many things were kept and in which order. 64 random bits collide once in about 4 billion
tables of 100,000 records. The 6 digits of the maker are a reference for reading a merged table, not what makes an id unique.

Detecting that a state folder was copied (two lines of writing with one maker id) is not built. Giving a copy a new maker id is one change, to `maker`; ids made
before keep the old reference.

## Not one authority

The program is to run on no fixed number of computers that can split apart and come together again. Nothing of that is built here. What the saved form does for it: a
record doesn't depend on its position in the file or on any other record, and no id is a count. What would still stand in the way of joining two tables:

- **A path and a token mean something only on the computer that wrote them.** A record doesn't say which, so records of two computers can't be told apart, and one path
  can only have one record.
- **A state is one observer's last look, without a time.** "There", "gone" and "lost" of two tables for the same id can't be ordered; `used` is a day. The earlier
  paths have an order but no times either.
- **The same thing kept by both** (a shared disk, a synced folder) has two ids. There is no way to say that two ids are one thing.
- **The file names one maker.** A joined table would need the full ids of all makers of its records, of which a record has 6 digits.
- **The file is written whole by one program,** the last writer wins; two programs on one state folder would overwrite each other's records.
- **A copied state** makes ids that can't collide with the original's new ones, but the same id can then have two different paths, and nothing decides between them.

## What changed on disk

The change is one way (the coordinator's answer): `open.json`, the files of unsaved texts and the properties in the store have keys where they had paths, and a version
of the program from before can't read them. So before the first write, once, when the state folder has no `kept.json`, each of these is copied beside itself with
`.before-kept-keys` at the end of its name, in the state folder (`~/.local/state/pdog/`, or `$XDG_STATE_HOME/pdog/`):

- `open.json.before-kept-keys`, `open.new.json.before-kept-keys`
- `stores/pdog.before-kept-keys`, `stores/pdog-wal.before-kept-keys`
- `written.N.before-kept-keys` for each file of unsaved text

The program never reads or removes them. To go back: stop the program, remove `kept.json`, and put each copy back under its name.

`kept.json` has the paths of kept things, with up to 4 earlier paths of each. It is in the state folder, which only its owner can read, as `open.json` is. Nothing is
written into the kept files or beside them: no extended attribute carries an identifier.

If `kept.json` is lost, keys in the store and in `open.json` lead nowhere: properties in the store are orphaned (they stay in the store, as every earlier value does),
and windows don't come back.

## What it doesn't do

- **A move to another folder is only found when that folder is listed.** The search index has no token, so nothing can ask "where is this file now". The coordinator's
  answer was to add the token to the index and measure its growth; this is not built. A token is 45 bytes as text, so with a lookup by it the index would grow by about
  110 bytes for each file, 11 MB for 100,000 files, or about 60 bytes each if it's packed. That is an estimate, not a measurement.
- **Two changes at once while the program doesn't run** (a file renamed, and a folder above it renamed) aren't found by the search of rule 3; rule 4 finds them later.
- **A window whose thing wasn't found at the start** isn't opened when the thing is found later in the same run; it is at the next start.
- **Rows of an outline** are only compared (rule 4) when they are made.
- **`web_access.json`** still keeps its files by device, inode and birth with a path, by its own code; it wasn't moved onto this table.
- **btrfs can say where an inode is** (`BTRFS_IOC_INO_LOOKUP_USER`) without root; not built (questions.md).

## Pressed

In a box on btrfs, with a made-up tree, each of a property in the store, a shelf entry, an open window and unsaved typing:

| | Property | Shelf entry | Open window | Unsaved typing |
|---|---|---|---|---|
| `mv` to another name, running | found under the new name | new name | title and content follow | kept, in the window |
| Save by rename, running | still on it | not pressed | shows the new content | kept; "Another app changed this file. Your changes aren't saved." |
| Copy, running | the copy has none | not pressed | no window | none |
| `mv` to another name, stopped | found under the new name | new name | comes back under the new name | kept |
| Save by rename, stopped | still on it | still it | comes back | kept, with the same notice |
| Copy, then `mv` to another folder, stopped | Missing, then found when the folder is listed | Missing, then the new name | doesn't come back in that run | not pressed further |
| A state written by the version before | found, and after a rename | follows | follows | kept |

The two cells of the shelf weren't pressed because that run's tree was below `/tmp`, where the shelf keeps a copy of a small file and not its path. Not pressed
either: a move to another file system, a file system without times of birth, a folder with more than 5000 entries, more than 1024 followed folders in one run
with a rename in a folder beyond them, rule 5 in the program (only in a trial of the table alone, with a clock of its own), the sweep after 400 days, Undo of a move
in the program after this change, a thing in the trash on the shelf.
