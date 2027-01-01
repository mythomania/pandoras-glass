# Archives

The user's words: files can contain files, "tar, tar.gz, zip, rar, 7z, asar, zstd, jar, exe", and "an archive is a way of viewing a file, not a separate type" (settled.md). On unpacking: "and drag out of archives!". The rest here was concluded by an LLM.

## What it is

An archive opens as a folder, in the same view as any folder, and what is inside can be opened, copied out and dragged out. "Unpack" copies everything out, beside the archive. Nothing here is a new kind of window, store or setting.

The formats were already read by `lua/files/container_formats.lua` and its Formats, which return an ordinary `Folder`. The program didn't use them. What is new is the wiring:

| Part | Where |
|---|---|
| The inside of a file as a thing with an address | `Opener.open_inside({ path, within })` in `pdog/resource_opener.lua`, `pdog/local_opener.lua` |
| An archive shown as a folder | the Way `pdog/viewers/archive.lua`, which hands the inside to the Way for folders |
| Copying out | `pdog/local_file_operations.lua`: a source that isn't on the disk is copied with `folders.copy_folder` and `folders.copy_file`, which work for any Folder |
| Unpack | `doing.unpack`, the action `unpack` |
| Pack | `files/archive_writer.lua`, `files_here.pack`, `doing.pack`, the action `compress` |
| Files for other programs | `pdog/item_transfer.lua`: `text/uri-list` for things that have no path, unpacked when a program asks for it |

**Addresses.** `open/open_inside={"path":"/a/b.zip","within":[]}/list/docs/list/readme.txt`. `within` names archives inside the archive, each by its path in the one before, so nesting has no limit and nothing is opened that nobody asked for. `disk.inside_of(at)` reads such an address.

**Listings are kept** for the last few archives that were opened (`local_opener.lua`, `KEPT`), by path and by the file's version on disk, because every address inside an archive leads through `open_inside`. A changed file is listed again.

**Archives are read-only in the program for now.** The Formats can add, rename and remove entries in ZIP, tar and asar, by writing the whole archive again. That is switched off (`local_opener.lua` hands the Format a file without `replace`), because undo for it would need the trash, which only holds files of the disk. So dropping something on an archive says that it can't be changed.

## Copying out and unpacking

- **A drag out of an archive copies,** as a drag from another volume does on Windows and macOS. It goes through the same code as every drag (`thing_window`'s `carry`, `handed.offer`, `pasting.put`), so modifier keys apply to it as to any other.
- **Unpack** (the action "Extract Here", on files that are archives by their name, and in a window that shows one) puts the result beside the archive. An archive with one top entry gives that entry; one with several gives a folder named after the archive ("photos.tar.gz" gives "photos"). A taken name gets a number. Nothing is overwritten: both come from `doing`'s existing rules for copies.
- **A partly written result never looks finished.** A file only appears under its name when it's complete (`add_file_in_chunks`). A folder is written as `NAME.part` and renamed at the end, as copies between disks are. When unpacking fails or is stopped, `NAME.part` is removed: what a damaged archive still has can be copied out of its window entry by entry, and a leftover folder would have to be looked through and deleted by hand.
- **Stopping, progress and undo** are those of copying: the window says that it's extracting and that Escape stops it, and undo moves what was unpacked to the trash as one step.
- **Times:** a file keeps the time of its last change from the archive (`File.set_changed_at`, which `folders.copy_file` calls for every copy between storages). ZIP has it in the "UT" and NTFS fields; a ZIP with only the old DOS time, which is in the unknown time zone of whoever packed it, gets the time of unpacking. Folders get the time of unpacking.

## Safety

An archive comes from strangers. Nothing is ever written outside of the target folder:

| The archive has | What happens |
|---|---|
| names with `..`, absolute names, a zero byte | not shown, not unpacked, listed in `problems` (`files/archive.lua`, `normalize_path`) |
| a link that leads outside of what is copied | not created, reported as a loss |
| a link, and an entry below it | the folder counts and the link isn't shown; the disk never follows links when it writes (`files/disk_worker_tasks.lua`) |
| devices, pipes, sockets | not created, reported as a loss |
| permissions | only "executable" is kept. No owner, no setuid |
| the same name twice | the last one counts |
| entries that overlap (zip bombs) | the archive fails |
| more content than it declares | reading fails |
| more than fits on the disk | refused before anything is written: the declared sizes are added up and compared with the free space (`room`). While unpacking, no more than that is written, so an entry without a declared size can't fill the disk either |
| more than 2^20 entries | the archive fails |
| a name that the file system can't hold, or two names that differ only in case on a file system that doesn't tell them apart | unpacking stops there and says which; nothing stays |
| encrypted entries | listed; reading fails with that reason |

Code in C never reads an archive in the program's own process: ZIP, tar, gzip and asar are read by our own Lua, the others by libarchive in a process per archive that can reach no files and no network (`library_process/archives.lua`).

## Formats

| Format | Read by | One entry without the rest? |
|---|---|---|
| ZIP (also jar, apk, vsix, docx, epub, …) | our own | yes: the directory at the end is read, then only that entry |
| tar | our own | listing reads every header, not the contents; one entry is read directly |
| tar.gz, tgz | our own (gzip, then tar) | no: gzip has no index. Listing unpacks all of it once in memory-sized pieces, and reading an entry unpacks everything before it. Reading on from where the last read ended doesn't start over, so unpacking all of it is one pass |
| asar | our own | yes |
| 7z, RAR, tar.xz, tar.zst, tar.bz2, and single files packed with xz, zstd or bzip2 | libarchive, if the system has `libarchive.so.13` where its loader looks, or in a directory of `LD_LIBRARY_PATH` (`linux/libarchive_process.lua`) | 7z and RAR as far as the archive is in separate blocks; the others as tar.gz |
| cab, iso, dmg, deb, rpm, lzh, … | not read | |

Without libarchive, those formats say that it can't be used and why. It isn't shipped in `native/`; shipping it would make them work everywhere. More formats are more Formats in `local_opener.lua`'s list. A Format that runs an installed program (`7z`, `unrar`) would fit the same interface: list with `7z l -slt`, read an entry with `7z x -so`, in the sandbox that `linux/commands.lua` has. It isn't built.

A file with one packed content and no folder in it (`notes.txt.gz`) isn't shown as a folder. Showing its content as the file it is isn't built.

## Other programs

A thing inside an archive has no path, and other programs take files by path (`text/uri-list`). So the entry is unpacked to `$XDG_CACHE_HOME/pdog/given/` when a program asks for the list, which is at the drop for most, and that path is given. The same entry of the same version of the archive is unpacked once. What is older than a week is removed at the start.

- **Wayland** (Hyprland, sway, GNOME, KDE) has no transfer of files that don't exist yet: X11 had XDS, and nothing replaced it. The data of a drag is written when the target asks, and the target waits, so unpacking at that moment works everywhere. A program that asks while the pointer is only over it makes the entry unpack early; nothing but the cache is written.
- **Windows:** the same model exists there as delayed rendering of `CF_HDROP`, which is how 7-Zip does it. Whether `lua/windows` asks for the data that late wasn't tried.
- **Sandboxed programs** (Flatpak) can't read the cache folder. That needs the portal's file transfer, which no drag of the program uses yet.

## Compress…

"Compress…" (`compress`) makes one archive of the selected files and folders, beside the first of them. It asks for the format, then for the name, which is proposed: one item gives its own name without the ending, several give the name of the folder they're in. A name that is taken gets a number. Progress and stopping are those of copying (`pasting.transfer`), and undo removes the archive.

- **The writer** (`files/archive_writer.lua`) takes the items and writes once, from the first byte to the last, a piece of a file at a time, so nothing holds a whole file or archive. Folders are written with everything in them, in the order of their names; links as links; anything else is left out and said afterwards.
- **Formats** are those the app could already write: ZIP ("deflate", sizes behind the content, ZIP64 for files above 2 GB) and tar inside gzip with code of our own, and tar inside Zstandard through the system's libarchive, offered only once the library has packed a trial piece, as `files/formats/libarchive_single_file.lua` already packed with it. 7z isn't offered, because nothing here writes it. What the two kinds of writers share is in `files/formats/zip_parts.lua`, `tar_headers.lua` and `gzip_packer.lua`.
- **Nothing of it is there until all of it is**: the archive is written under a hidden `.NAME.part-…` name (`folder.add_file_in_chunks`) and removed when it fails or is stopped.
- Only for what is on a disk of this computer; not in a web page, and not for what is inside an archive.

## Not built
- Changing an archive in place (see above), passwords, RAR in several parts.
- A page in a browser shows an archive as a folder and opens what is in it, but copying out is only built for the computer that has the files.
