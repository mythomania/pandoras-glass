# Importing bookmarks

The user: "by the original 'bookmarks' whatever i probably meant to say browser bookmarks (for example)". On the app reading them: "probably would want explicit
import, you know how people react to ms edge import", "or explicit sync i guess". A bookmark is "just... a flag".

The outline is the coordinating agent's: one interface with Firefox and Chromium as implementations, nothing read before the person asks, nothing ever written to
the browser, sync not built. The other choices were made by the agent that built it; the user's to decide are in [questions.md](questions.md), "Properties, saved searches and bookmarks".

- Code: `lua/bookmarks/` (the interface is `bookmark_source.lua`), `lua/pdog/bookmark_import.lua` (the actions), `lua/pdog/startup/bookmarks.lua` (profile folders
  and reading).
- An imported bookmark is no type of its own: the thing is the web address, and `bookmark`, `title`, `folder`, `tag`, `added_at` and `note` are its properties in
  the store ([properties.md](properties.md)).
- What importing again does is described at the top of `lua/bookmarks/bookmark_import.lua`. In short: it adds and updates, never removes what the browser no longer
  has, and doesn't overwrite what the person changed or removed in the app.

## Reading Firefox's `places.sqlite`

`places.sqlite` and `places.sqlite-wal` are copied as plain files, and SQLite reads the copy. The alternatives are worse:

- Opening the file in place takes locks: while a reader is active, Firefox's checkpoint can't finish or reset the log
  ([sqlite.org/wal.html](https://sqlite.org/wal.html)). It also can create files beside it. Firefox probably holds an exclusive lock anyway (from memory).
- Opening it with `immutable=1` takes no locks, but can give wrong results or `SQLITE_CORRUPT` if the file changes
  ([sqlite.org/uri.html](https://sqlite.org/uri.html)), and it ignores the log, where the newest bookmarks are (from memory).

## What can be stale or wrong

- **Firefox:** the two files are copied while Firefox may be writing them. Their sizes and times are compared before and after, with up to 3 tries; a write that
  changes neither goes unnoticed. SQLite stops at the first log frame that doesn't fit, so a torn log gives an older state, not a wrong one (from memory). What
  Firefox hasn't committed is missing. A file over 1 GiB isn't read, as the copy is held in memory.
- **Chromium and browsers built on it:** `Bookmarks` is read once. The browser replaces the file as a whole, but writes a moment after a change, so the last seconds
  can be missing (from memory). Its checksum isn't checked.
- **Exported HTML file:** as old as the export.
- **No file written by a real browser has been read.** The tables of `places.sqlite` follow Firefox's `nsPlacesTables.h`, the types and fixed guids
  `Bookmarks.sys.mjs`, and `Bookmarks` follows Chromium's `bookmark_codec.cc`. From memory: how tags are stored, the unit of `dateAdded`, `profiles.ini`, and all
  the profile folders.

## Not built

- **Sync** in any direction. The interface can read all bookmarks and gives each an identity; it can't write one or notice changes. [questions.md](questions.md), "A
  browser's bookmarks as one end of a sync", says what each browser offers, including its remote protocol.
- A place that lists them, unless the search `bookmark:` is saved.
- Importing in the page.
- Flatpak's and Snap's profile folders, Safari, and the profile folders of systems other than Linux.

## Not tried

A real profile of any browser, a database being written while it is copied, thousands of bookmarks, the profile folders of Google Chrome, Vivaldi and Edge, and
Firefox's below `XDG_CONFIG_HOME`.
