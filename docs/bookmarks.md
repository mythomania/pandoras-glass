# Importing bookmarks

Built on December 27, 2026. The user's words: "by the original 'bookmarks' whatever i probably meant to say browser bookmarks (for example)"; of the app
reading them: "probably would want explicit import, you know how people react to ms edge import", "or explicit sync i guess"; a bookmark is "just... a flag". The outline
(one interface with Firefox and Chromium as implementations, nothing read before a person asks, never written, sync not built) is the coordinator's. Everything else here
was chosen by the agent that built it, and is named so.

## What a person sees

- In the search (Ctrl+K): "Import bookmarks from Firefox…", and the same for Chromium, Google Chrome, Brave, Vivaldi and Microsoft Edge. Nothing of a browser is read or
  listed until one of them is called. It then asks for the profile: each choice is a profile's name with "Reads" and the path of the one file that choosing it reads.
  A browser without profiles says where it looked.
- On a file whose name ends in `.html` or `.htm`: "Import bookmarks from this file", for the file that every browser exports. A file that isn't one says so.
- One read. Afterwards: "Imported 3 bookmarks from Firefox (default-release)", and Undo takes the import back as one step.
- Found by the one search: `bookmark:` lists them, `bookmark:firefox`, `tag:boats`, `folder:sea`, or a word of the title. They are in the source "Properties"
  (`in:property`), called by their title, with the address behind the properties. Enter opens the address where links open (the desktop's portal).

## What an imported bookmark is

The thing is the web address, and the store keeps its properties under that address (`search.stored_editable_properties`, properties.md), like those of anything that can't
keep them itself. There is no bookmark type:

| Property | Is |
|---|---|
| `bookmark` | the flag: its text says where it came from, "Firefox (default-release)" or the file's name. One for each source that has the address |
| `title` | the bookmark's name there |
| `folder` | the folders it is in, from the outermost, with "/" between them: "Bookmarks Toolbar/Sea". One for each folder that has the address |
| `tag` | one for each tag (Firefox, and `TAGS` in an exported file; Chromium has none) |
| `added_at` | a time: when it was added there |
| `note` | an exported file's description |

The agent's picks: the names; that the flag is called `bookmark` and carries the source; that Firefox's folders at the top are called as its interface calls them
in English ("Bookmarks Menu", "Bookmarks Toolbar", "Other Bookmarks", "Mobile Bookmarks"), where the file says "menu", "toolbar", "unfiled", "mobile"; that Firefox's
kept searches (`place:` addresses) and separators aren't imported.

## Importing again

What an import brought is remembered for each source (browser and profile, or file), by the bookmark's identity: the browser's `guid`, which stays when a bookmark is
renamed, moved or given another address. An exported file has no identity, so there the address is one. The next import compares the source with that:

- **New in the source:** added. A thing that has a title or a time already keeps it.
- **As it was in the source:** nothing happens. So a property that a person changed here stays changed, and a bookmark that a person removed here (all of it, or its
  `bookmark` flag) stays removed.
- **Changed in the source** (title, folder, tags, address): what it lost there is taken from the thing if it's still as it was brought, and what it got is added.
  A title that a person changed here stays theirs. If the thing no longer has the `bookmark` flag of this source, nothing of it is touched.
- **Gone from the source:** nothing is removed here. An import adds; it doesn't mirror.

Two bookmarks with the same address, in one browser or in two, are one thing with a `folder` and a `bookmark` for each.

Undo takes back what the import added to the things that still have it, puts back what it took, and forgets that the import happened, so that importing again brings
the same. All of this is the agent's.

## Opening, and who hears of an import

Both were faults of the first version, and both had a rule behind them (found by the agent that fixed them; the coordinator named the faults).

- **A bookmark that can't be opened says so in the window:** "Can't open the link: " and the reason, the sentence that a pressed link in a document gives. The search's source had been handed a function of its own
  that opened web addresses and logged a failure, because the program's way to open what is at an address (`program.open`) knew no web addresses. Now `program.open`
  opens a web address where links open and says a failure as it says every other one, and the source is handed that. Nothing else opens an address by itself.
- **An import is heard by whoever follows properties** (a saved search that is shown, a folder's columns). Setting and removing had told them, each by remembering to;
  the importer writes through the store's manager directly and told nobody. Now the manager tells of every change that goes through it, with the things that changed
  (`settable_in_store.follow`), so an import, taking it back and doing it again are heard like any other change, and nobody who writes has to remember.

## How each is read

| | Read | What can be stale or wrong |
|---|---|---|
| Firefox | `places.sqlite` and `places.sqlite-wal` are read as bytes, like any file, and written into a folder of the app's own below its cache; SQLite reads that copy in a process of its own that can reach nothing else (`linux.databases`), with two questions; the copy is removed. SQLite never opens the browser's file, so no lock is taken on it, no `-shm` is made beside it, and its log is never moved into it. | The copy is of two files that a running Firefox writes. Their sizes and times are compared before and after reading, and the copy is taken again up to 3 times if they differ; a write that changes neither isn't noticed. SQLite checks each frame of the log and stops at the first that doesn't fit, so a torn log gives an older state, not a wrong one. What Firefox hasn't committed yet isn't in either file. A file over 1 GiB isn't read, as the copy is in memory once. |
| Chromium and the like | The file `Bookmarks` is read once and parsed as JSON. | The browser replaces the file as a whole, so a read has one state. It writes a moment after a change, so the last seconds can be missing. The checksum isn't checked. |
| An exported file | `resource_annotations.netscape`, which was there. | It is as old as the export. |

The other two ways to read Firefox's file, and why not: opening it in place takes locks that keep the browser's checkpoint from finishing, and opening it as
immutable ignores the log, which is where the newest bookmarks are (questions.md has the table with what was checked against SQLite's documentation; that an
immutable open ignores the log, that SQLite stops at a frame of the log that doesn't fit, and when Chromium writes its file are from memory).

The made-up files of the trial: the tables and columns of `places.sqlite` are those of Firefox's `nsPlacesTables.h`, the types and guids those of
`Bookmarks.sys.mjs`, and the keys of `Bookmarks` those of Chromium's `bookmark_codec.cc`, all read on the day; how tags are stored, the unit of `dateAdded` and
`profiles.ini` are from memory. No file that a browser wrote was read, so a real profile can differ from all of this.

Where the profiles are looked for, only after the browser's action was called: Firefox, `profiles.ini` in `~/.mozilla/firefox` and in `mozilla/firefox` below
`XDG_CONFIG_HOME`; the others, the folders `Default` and `Profile N` that have a `Bookmarks` file, in `chromium`, `google-chrome`, `BraveSoftware/Brave-Browser`,
`vivaldi` and `microsoft-edge` below `XDG_CONFIG_HOME`. These paths are from memory. Flatpak's and Snap's folders aren't looked in.

## Parts

| Part | Does |
|---|---|
| `lua/bookmarks/bookmark_source.lua` | the interface: a source's `read_all`, a bookmark's `id`, `address` and properties |
| `lua/bookmarks/firefox.lua` | Firefox's tables, asked through any `tables.sqlite` Asking |
| `lua/bookmarks/chromium.lua` | Chromium's JSON |
| `lua/bookmarks/exported.lua` | the exported file, by `resource_annotations.netscape` |
| `lua/bookmarks/bookmark_import.lua` | into the store, with what is remembered, and the step for Undo |
| `lua/pdog/bookmark_import.lua` | the actions and their texts |
| `lua/pdog/startup/bookmarks.lua` | the browsers' folders, and the private copy |
| `lua/search/stored_editable_properties.lua` | `held(key)` and `put_all`, one change in the store for many things |

## Tried

In a private box (Hyprland, a made-up home, no network, no session bus), with keys, seen in screenshots; the files were made for the run (`mk_places.lua` there
writes `places.sqlite` with the app's own SQLite and leaves the last bookmark only in the log):

- "import bookmarks" in the search lists the six actions. "Import bookmarks from Firefox…" asks "Profile to read" and offers "default-release" with "Reads
  ~/.mozilla/firefox/ab12cd34.default-release/places.sqlite"; a profile in `profiles.ini` without that file isn't offered.
- Chosen: "Imported 3 bookmarks from Firefox (default-release)". `bookmark:` lists the three with folder, time and address; the one that was only in the log is
  among them; the kept search and the separator aren't; `tag:boats` finds the tagged one. The profile's two files have the same checksums as before, nothing is
  beside them, and no copy is left in the app's cache.
- Undo: `bookmark:` finds nothing. Redo: the three again. Importing again: "No new bookmarks in Firefox (default-release)".
- After the made-up browser renamed one, moved one and added one: "Imported 1 new and 2 changed bookmarks from Firefox (default-release)", and the list has the
  new title and folder.
- Chromium: its profile "Default" with the path of `Bookmarks`; "Imported 2 bookmarks from Chromium (Default)"; `bookmark:chromium` lists both, one with the
  folder "Bookmarks bar/Maps". Brave, which has no folder: "No profiles with bookmarks" and where it looked.
- "Import bookmarks from this file" on an exported file: "Imported 2 bookmarks from bookmarks.html"; `tag:rope` finds one with its note; the address that Firefox
  also had is one thing with both sources and both folders, and keeps Firefox's title. On another `.html` file: "Can't import bookmarks from “plain.html”: not an
  exported bookmarks file".
- Enter on a found bookmark asks the desktop's portal to open the address. The box has none, and the failure went to the log only: nothing told the person. Since the
  faults of December 27 it is said in the window (below, "Opening, and who hears of an import").

Not with keys, but against the importer with a store made of a table (`logic.lua` in the trial folder): a title changed here stays when the source changes it; a
bookmark removed here, or one without its flag, stays as it is when the source changes it; a second bookmark for an address; an address changed in the source;
back and forth of a step.

Not tried: a real profile of any browser; a database that is written while it is copied; a profile with thousands of bookmarks; the profile folders of Google
Chrome, Vivaldi and Edge, and Firefox's below `XDG_CONFIG_HOME`.

## Not built

- **Sync**, in any direction. The source has what an end needs for reading (all of them, and an identity); writing one and noticing changes aren't there, and
  questions.md says what each browser offers for them.
- **From a running browser through its remote protocol.** questions.md says what it would take.
- **Listed as a place.** (Since then a saved search lists them, and a bookmark can be chosen there, put on the shelf and pasted onto a board: lists.md, "Things kept
  by their address".) There is no place for them: they are found by the search, which shows at most 20 at a time. A search kept as a place is another part of
  this topic, built by another agent; `bookmark:` kept as one would be the list.
- **Choosing a bookmark as a thing.** A web address has no window and no row in a folder, so "Set property…" and "Remove property…" can't be called on one from the
  interface yet. What "changed or removed here" does at the next import was tried against the importer, not with keys.
- **Kinds.** `added_at` is kept as a time, and the search's list shows its seconds.
- **In the page.** The actions aren't offered there, as "Set property…" isn't.
- **Safari, and Firefox on other systems.** The folders are Linux's.
