# Keeping hold of things

What the program keeps about a file or folder (properties, shelf entries, open and closed windows, unsaved text, Back and Forward, recent things) still finds it after
another program renamed it, moved it, or saved it by replacing the file. Keepers store an opaque key from `pdog/persistent_references.lua`. Its one source,
`pdog/disk_references.lua`, covers files of local disks with a table in the state folder (`kept.json`); for anything else the key is the address.

The user said only that a file's kind may not decide ("but we don't know about EVERY program that touches it"), and that having seen the thing gone decides the unclear
case ("well if we didnt see it disappear for longer than [duration]..."). On identifiers: "machine id + item id possibly", and the machine shouldn't have to give "its
own uuid 3000000 times". The rules were proposed and answered by agents; none is settled by the user.

## How a file is recognized

The token is the file system's id with the btrfs subvolume's id, the inode number and the birth time. Not the device number: on btrfs it changes at every boot. Without
birth times, a reused inode number can be taken for the old file.

A token survives a rename or move within a file system, but not a save that writes a new file over the old name, a copy, or a move to another file system. The path
survives the first of those. So neither is enough alone:

1. Same path, same token: the same thing.
2. Same path, another token: still the same thing, as that is a save by rename.
3. Path empty: the token is searched for where the thing was, which finds a rename of it or of a folder above it. Also, whenever any folder is listed, its entries are
   compared with the tokens of missing things, which finds a move.
4. Seen empty for more than 5 s and then filled: another thing. A save by rename leaves no gap, delete-then-write a few ms, a person replacing a file longer. A gap
   the program didn't see doesn't count.
5. In the trash names are reused, so another token there is another thing at once.
6. A copy is another thing. A file moved to another file system is "Missing".

## Cost

So that rule 4 doesn't depend on an open window, folders with kept things are watched. Measured 12 s after start:

| Kept things | In folders | Kernel watches | Lua memory | Resident memory | CPU until then |
|---|---|---|---|---|---|
| none (3000 folders on disk) | | 12 | 35 MB | 81 MB | 1.0 s |
| 3000 | 3000 | 3012 | 65 MB | 162 MB | 1.3 s |
| 3000 | 300 | 312 | not measured | 131 MB | 1.0 s |
| 3000 | 1 | 13 | 42 MB | 92 to 119 MB | 0.9 s |
| 6000 | 1 | 13 | 46 MB | 137 MB | 1.3 s |

A record costs about 1.7 kB, and a watched folder about 10 kB of Lua and 27 kB of resident memory, mostly in `pdog.folder_watcher` and the folder's reach, which were
made for a few windows. So at most 1024 folders are watched; beyond that things are only looked at when asked for and at start. Looking through a folder for a renamed
file costs one stat per entry while the program waits (5000 entries, the limit, took about 50 ms).

## Keepers that still use paths or addresses

- The shelf keeps addresses, as its entries are clipboard copies whose text pasting and boards read as addresses. It tells the table its paths and rewrites an entry
  when the file moved.
- The look settings of folders stay paths, as people write them; they're rewritten when a move is learned of.
- Links on boards aren't followed.
- `web_access.json` identifies files by device, inode and birth time with its own code, not through this table.

## Identifiers

An id is 6 hex digits of the table's random maker id, a point, and 8 random bytes. The item part isn't a counter: a counter is only unique if it's on disk before the
next id is handed out, so every new id would wait for the disk, and it tells how many things were kept and in which order. A table that can't be read gets a new maker
id, so that no old key means another thing.

## Joining tables of several computers

Ids would not collide, but records don't say which computer their path and token belong to, states and earlier paths have no times, two ids can't be declared one thing,
and the file names one maker and is written whole. A copied state folder isn't detected.

## Limits

- A move to another folder is only found once that folder is listed, as the search index has no tokens. Until then the thing is "Missing".
- A file and a folder above it both renamed while the program isn't running are only found that way too.
- A window whose thing wasn't found at start doesn't open later in the same run.
- Rows of an outline are only compared when they're made.
- If `kept.json` is lost, keys in the store and in `open.json` lead nowhere. Nothing is written into or beside the kept files.
- Not tried: a move to another file system, a file system without birth times, the folder limits, the 400 day sweep, Undo of a move, a trashed thing on the shelf.
