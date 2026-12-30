# Clipboard manager

| Part | State |
|---|---|
| Permanent deletion in the store | built, [store.md](store.md) |
| Copies made in this program: history, rules, expiry, Pause, "Paste as…" | built, in `lua/clipboard` and `lua/pdog/clipboard_history.lua` |
| Putting the last copy back after a start, and when the clipboard becomes empty | built; the second only with data control, as Mutter doesn't report an empty clipboard |
| Copies made in other programs, on from the first start | built with data control (both protocols), and through X11 for GNOME; not for Windows |
| Windows, the web page, staying in the background, "Don't remember copies from this program" | not built |

What was built differs from the design in a few places, listed under "As built". The user asked for "a proper clipboard manager perhaps. bonus points if it survives app restarts". On whether it should remember everything or only what is
copied in the app, they said "the question is seldom a or b no?", so that is adjustable. Everything else here was concluded by an LLM.

**[T]** was tried on December 27, 2026 with Mutter 51.1, in a sandbox without the user's session. **[S]** was read in the source or the official documentation. The rest is reasoning.

Things put aside by dragging: shelf.md, which is built on top of this one.

## In short

- Each copy is a thing in the program's store. It's searched, previewed, dragged and deleted like any other thing. There is no clipboard window.
- Rules decide what is remembered, and for how long. They use the same conditions as search.
- Passwords are left out if the program they come from marks them. Many do, but not all, and an unmarked password can't be recognized.
- After a restart, the last copy is put back if the clipboard is empty.
- On GNOME, all copies can be seen without an extension, through XWayland.

## As built

- **Where:** `Clipboard history` (Ctrl+Alt+V) and `Paste as…` (Ctrl+Shift+V) are in every window. Choosing a copy puts it on the clipboard, and also pastes it if the window it was opened from has the cursor in a text or a table. Pause, "Clear clipboard history…" and the settings are at the end of the same list.
- **As a folder:** "Open as folder" shows the copies in a window like any other folder (`clipboard/history_folder.lua`), with previews. It lists the 300 newest; search finds all of them, but also shows at most 300 at a time. "Delete copy" (Delete) can be undone until the window is
  closed. "Delete copy permanently…" (Shift+Delete) asks first.
- **The shelf** ([shelf.md](shelf.md)) is the part of the history that the person put there. It comes first in the list, doesn't expire and stays when the history is cleared.
- **Settings** are under `clipboard_history` in the [settings](settings.md), with the usual rules in `shipped.clipboard`; `clipboard/rules.lua` describes the format. `rules` in the file replace the usual ones, and `excluded_programs` count before any rule.
- **Formats from our own program:** only the ones named in `keeps` of an `Offered` are stored, since the others can be produced from them: the addresses for files, the cells for tables.
- **Not recorded:** what is dragged, and passwords from our own password fields, which can't be copied at all.
- **Tried in private sessions** on December 27, 2026: Hyprland 0.57.2, Sway 1.12 (both protocols), KWin 6.6.6 and Mutter 51.1.
- **Which program copied something** is a guess on wlroots compositors, Hyprland and KDE: the one whose window had the focus. It's shown as "probably Firefox". With our own window in front, it isn't guessed, because then the copy comes from the background. "Don't remember copies from Firefox…" is in the list, and in the menu of a copy in the folder. It adds the program to `excluded_programs`, and is only there if a program is known. On KDE a script in KWin is asked for each copy (`data/kwin/placing.js`), and only while copies from other programs are remembered.
- **On from the start, and one switch for everything.** The user decided that copies from other programs are remembered from the first start, as long as the program is clear that it's also a clipboard manager, behaves as people expect of one, and can be turned off. So:
  - It says so once, at the first start: in the search window, or next to the first window. That includes how long copies are kept, and how to turn it off. `knows_copies` in the program's saved state remembers that it was said.
  - "Turn off clipboard history" is in the search window (Ctrl+K) and in the clipboard history, and is `enabled` in the settings. It applies at once, also to our own copies: nothing is read, recorded or put back anymore. Earlier copies stay and expire as usual. The message says so, and names "Clear clipboard history…", which is in the search window as well.
  - What was copied while it was off isn't recorded when it's turned on again. At a start with the history on, what is already on the clipboard is recorded.
- **Only copies from other programs** can be switched off as well, at the end of the list. That changes `record_other_programs`. While it's off, the program knows that something was copied and in which formats, but reads none of it.
- **Our own copies** get one more type, `application/x-pdog-copy-` and a random number for each run. That's how the program recognizes them among what the desktop reports.
- **After a start** the last copy is put back within a second. Without data control that takes the first key or press in one of our windows, since Wayland only lets a window set the clipboard in answer to one. It has all its formats again.
- **On GNOME,** Mutter keeps text and images itself when a program ends, but only as plain text or one image format. Everything else, such as copied files, is gone until it's chosen from the history or the program starts again. The program only connects to XWayland while `record_other_programs` is on.
- **Large content on GNOME:** Mutter 51.1 gets stuck when an X11 program sends it content in many small pieces; `xsel` has the same problem [T]. So up to 16 MiB are sent in one piece (BIG-REQUESTS). 20 MB in two pieces arrived complete [T].
- **Encrypted and removable disks:** what counts is the file that the window in front shows.

## What is remembered

### A copy

A copy is a thing of kind `copy` with these fields:

| Field | Content |
|---|---|
| `title` | the first line of the text, the names of the files, or "Image, 1200 × 800" |
| `text` | the plain text, if there is any, so that search finds it |
| `format` | one value for each MIME type: a short text directly, anything else as a content (store.md) |
| `left out` | types that were offered but not kept, and why |
| `copied` | when, the last time |
| `program`, `program is a guess` | which program it came from, see below |
| `origin` | this program, another one, or a web page |

**It's shown by the views that exist:** an image as an image, a text as a text, cells as a table, files as a list. The view is chosen from the best format, in the same way as for a file. The existing actions apply (open, drag, tag, save as
a file), and three are new:

- **Copy** puts it on the clipboard again, with all formats.
- **Paste as…** lists the formats by common names: Plain text, Formatted text, Image, Table.
- **Delete permanently**, see "Deleting".

**The history is a search:** `kind is copy`, newest first. An action "Clipboard history" opens the finder with it. If a field in one of our windows had the focus, choosing a copy pastes it there. For another program it's only put on the
clipboard, and the user pastes it. Pasting into other programs directly would require simulating key presses, which isn't part of this design.

**Copying the same thing again** updates `copied` and doesn't add an entry. "The same" means the same bytes in the formats that both have. An index on the hash finds it, so this doesn't depend on how much is remembered.

### Formats

All formats are kept, except:

- **Aliases.** `UTF8_STRING`, `STRING`, `TEXT` and `text/plain` are derived from `text/plain;charset=utf-8`, as `selections.text` does.
- **Other encodings of the same image.** Programs often offer a picture as PNG, BMP and TIFF at once. If there's a lossless one, the uncompressed ones aren't read, and are produced when they're requested.
- **Formats that end with the program,** such as `application/vnd.portal.filetransfer`, a key for one session. The files behind it are looked up when it's copied, and their paths are kept.
- **Entries that aren't formats:** `TARGETS`, `TIMESTAMP`, `MULTIPLE`, `SAVE_TARGETS`. Mutter passes `TARGETS` on to Wayland programs as if it were one [T].

**Reading everything has a cost.** Many programs only produce a format when it's requested, so reading all of them makes every copy more work for the source. For our own tables, HTML can be several times the size of the values, which can be 64 MiB. So:

- formats are read one after another, the most useful first: our own types, files, text, HTML, images, then the rest in the order in which they're offered;
- reading a format stops at the size limit or after 10 seconds, and `left out` says so;
- if something else is copied meanwhile, what was read completely is kept. If that's nothing, there is no entry;
- for our own cells, only `application/x-pdog-cells` is kept. HTML and text are made from it again (`lua/tables/clipboard_cells.lua`).

**Files** are kept as references: their addresses, not their content. If a file has been moved or deleted, the entry says so. There's one exception: a file that our program only created so that others could paste something (`files/temporary_files.lua`)
is kept as content, because it doesn't last.

**Cut** becomes Copy once it's in the history. Otherwise, pasting an old entry would move files again.

### Rules

A rule has conditions (`property.Condition`, as in finding.md), and says what happens to copies that they fit:

    { conditions, remember = "no" | "until the program ends" | "on disk", days, most_bytes }

- **Conditions** can use `program`, `format`, `size`, `origin`, `is secret`, and the time of day. A new property needs no change to the rules.
- **The first rule in the user's order wins.** So "nothing from this program" can stand above "everything", and an exception above that. `search/condition_matching.lua` finds the matching rules without going through all of them, and the one with the
  lowest position is used.
- **The decision is made before anything is read,** as far as possible: program, formats and marks are known before the content. If a rule says no, the content is never requested. Only the size is unknown until it's read, so reading stops at the limit.
- **Pause** is a rule without conditions at the top, for 10 minutes, for an hour, or until it's turned off. While paused, nothing is read. The state is visible in the history, and is kept across restarts.
- "Don't remember copies from this program" is an action on every entry that has a program. It adds a rule, and like every action it can be undone.

What ships is data like everything else in `default_configuration.lua`:

| Rule | Default |
|---|---|
| marked as secret | no |
| copied in this program, from an encrypted or removable disk | until the program ends, as with the index (finding.md) |
| copied in this program | on disk, 30 days |
| copied in other programs | on disk, 30 days |
| largest format | 64 MiB |
| everything together | 2 GiB, the oldest are removed first |
| selected text (pasted with a middle click) | no |

Entries that were tagged or that somebody links to don't expire.

Removing old entries only touches the expired ones, because the list is sorted by the time of expiry. The total size is a counter.

### Deleting

There are two actions, because they do different things:

- **Delete** is the usual one. The entry disappears, Undo brings it back, and the history of the store still has it.
- **Delete permanently** also removes it from the history of the store, the index, the logged changes and the contents. It can't be undone, so it asks first. If the copy is still on the clipboard, that is cleared too. "Clear clipboard history" does it for all.

Entries that expire are always deleted permanently.

**The store can't do this yet.** store.md lists erasing under "Not built". It's required before anything from other programs is written to disk:

1. `erase(ids)` removes the current statements, their history, links, index entries and list entries in one change, and the contents that nothing else refers to.
2. SQLite overwrites what is deleted (`secure_delete`, which `search/index_file.lua` already uses), and the WAL is emptied afterwards.
3. When stores are synced one day, the erasure has to reach the other devices.

**What this can't promise:** SSDs and file systems such as btrfs write to new places, so old bytes can remain until they're reused. Snapshots and backups keep what they have.

## Secrets

### Marks

| System | What programs set | Who does [S] |
|---|---|---|
| Linux | the format `x-kde-passwordManagerHint` with the value `secret` | KeePassXC, Firefox and Chromium for what they consider private, `pass` and `wl-copy` with `--sensitive`, programs that use the library arboard and ask for it |
| Windows | `ExcludeClipboardContentFromMonitorProcessing` (any value), `CanIncludeInClipboardHistory` with 0 | KeePassXC, Firefox. Microsoft documents both |
| Windows | `CanUploadToCloudClipboard` with 0 | the same. It only forbids sending the content to other devices, so we remember it but don't sync it |
| macOS | `org.nspasteboard.ConcealedType`, `TransientType`, `AutoGeneratedType` | a convention of clipboard managers (nspasteboard.org) |

The presence of the format is enough; the value isn't read. `formats.is_secret` knows the first one, `ExcludeClipboardContentFromMonitorProcessing` and `ConcealedType`; `CanIncludeInClipboardHistory` depends on its value, which the Windows part has to read. When our own program copies a password, it sets these marks.

**GNOME loses the mark.** If a program ends while its password is on the clipboard, Mutter keeps the text but not the mark, so afterwards it looks like ordinary text [T]. So the program keeps a hash of the last secret, in memory only. If the same
text comes back, it's still a secret. This requires reading the secret once to compute the hash, after which it's discarded. If our program starts after that has happened, it can't know.

### What can't be detected

- **A password without a mark.** That includes passwords copied from a text file, a terminal, a chat, a web page that shows it as text, or a password manager that doesn't set one. It's treated as ordinary text.
- **Guessing isn't a solution.** "Short, no spaces, letters and digits" also describes file names, commit hashes and order numbers. If the program guessed, it would lose things without a word and still miss passphrases. The user can write such a rule, though.
- **A program that clears the clipboard** to protect a password without a mark. That looks the same as a program that has ended. See "When the clipboard becomes empty".
- **`wl-copy --paste-once`** gives its content to the first reader, which would then be us, and the user's paste would find nothing. Such a copy looks like any other, unless `--sensitive` is used as well.

What helps are rules by program, Pause, the expiry, and Delete permanently.

### Where it is, and who can read it

It's in the program's store in `$XDG_STATE_HOME/pdog/stores`, with large contents in files next to it, readable only by the user (0600). It's **not encrypted.** So it can be read by

- every program that runs as the user, unless it's sandboxed;
- the administrator;
- anybody who has the disk or a backup, if those aren't encrypted.

Encrypting it with a key from the keyring would only help against the last one. Programs of the same user can request the key as well. So the design relies on an encrypted disk, and the settings say if there isn't one (`sys.place_of`).

The program never sends copies anywhere. A phone or another device only sees them if it was given the history, like any other thing. Secrets are never included. The log says that something was copied, but not what.

## What other clipboard managers do

Looked up on December 27, 2026 in their source or documentation.

| | On by default | Copies marked as secret | Images | How many | Largest | How long | Clear | Turned off |
|---|---|---|---|---|---|---|---|---|
| Klipper (Plasma 6.6) | yes | left out, if the value is `secret` | off by default | 20 | | until newer ones replace them, also across restarts | asks, and whether starred ones go too | without "keep contents", the saved ones are deleted |
| CopyQ | yes | left out | yes | 200 | 100 MB | the same | | "Disable clipboard storing"; the rest stays |
| Clipboard Indicator (GNOME) | yes | **not recognized** | yes | 15 | 5 MB for the cache | the same | asks; pinned ones stay | private mode: nothing is recorded, the rest stays |
| cliphist | started by the user | left out | yes | 750 | 5 MB | the same | at once | not started |
| Windows (Win+V) | no, asks at the first use | left out | yes | 25 | 4 MB | until a restart; pinned ones stay | pinned ones stay | Microsoft doesn't say what happens to earlier ones |

Empty: not found out.

What they have in common is what we do: leave out what is marked, keep text and images, limit it, ask before clearing. Two things differ. We limit by time and total size instead of by number, so a few weeks can be searched. And none of them stops
because another one is running. Neither do we: on Plasma, Klipper always runs, and Wayland doesn't tell who is watching.

## Watching the system's clipboard

One interface, `lua/clipboard/system_clipboard.lua`:

    SystemClipboard = {
      follow = Function({ Function({ Change }, {}) }, { Running }),   -- first the current state, then every change
      offer = Function({ Offered, Told(Nothing) }, { Running }),      -- needs no window and no focus
      coverage = OneOf("every copy", "while a window of ours has the focus", "only copies made here"),
    }
    Change = { given = Optional(Given), program = Optional(Program), is_secret = Boolean }

`Offered` and `Given` are those of `window/data_exchange.lua`. `given` is nil if the clipboard is empty. `offer` fails if the implementation can only do it with a focused window. `coverage` is shown to the user in the settings, because
"remember everything" isn't true everywhere.

| Implementation | Where | Coverage | Knows the program |
|---|---|---|---|
| `ext-data-control-v1` | KWin from 6.4, wlroots from 0.19 (Sway 1.11), Hyprland from 0.51, niri, COSMIC | every copy | no |
| `wlr-data-control-unstable-v1` | KWin up to 6.3, wlroots, Hyprland, niri, COSMIC | every copy | no |
| X11 selections with XFixes | GNOME, through XWayland; X11 desktops | every copy | only for X11 programs |
| core Wayland, through our windows | anywhere else | while a window of ours has the focus | no |
| Windows | Windows Vista and later | every copy | usually |
| web page | browsers | only copies made here, more in Chromium | no |

The first one that works is used, in this order. For the versions that have to work [S]:

| | Compositor | Used |
|---|---|---|
| Debian 13 | Mutter 48.7 | XWayland |
| | KWin 6.3.6, Sway 1.10, labwc 0.8 | wlr |
| Ubuntu 24.04 | Mutter 46.2 | XWayland |
| | KWin 5.27, Sway 1.9 | wlr |
| Ubuntu 26.04 | Mutter 50.1 | XWayland |
| | KWin 6.6, Sway 1.11, Hyprland 0.53 | ext |

### Wayland with data control

The two protocols are the same apart from their names, so they're one implementation with two sets of names, as `KINDS` in `wayland/data_exchange.lua` already does for the clipboard and the primary selection. It uses a connection of its own, which
isn't tied to a window. `offer` works without focus. Programs in a sandbox such as Flatpak are refused by some compositors (security-context), and then core Wayland is what's left.

### GNOME

Mutter doesn't support data control, not even in 51.1 [T]. There are three other ways:

1. **XWayland: chosen.** Mutter mirrors the clipboard for X11 programs, and unlike KWin and Hyprland it doesn't require them to have the focus. In a private Mutter 51.1, an X11 program without a window was told about a copy made by a Wayland program,
   saw all formats including the password mark, and read the text. What it put on the clipboard itself was readable in Wayland [T]. The code is the same in 46.2 and 50.1 apart from details [S], but those versions weren't tried. Nothing has to be installed.
2. **An extension.** CopyQ ships one. It has to be installed and enabled by the user, and each GNOME version can break it. It's only needed where there's no XWayland, and for the name of the program: `pinning@pdog` could report which window
   had the focus when something was copied. That's optional and comes later.
3. **The RemoteDesktop portal.** It only grants access to the clipboard together with a remote control session, which the user has to allow, and which GNOME displays the whole time. Not suitable.

This needs an X11 client without any drawing: connecting with the authorization file, one invisible window, selections, and transfers in pieces (INCR). That's `x11/clipboard.lua`. Connecting starts XWayland if it isn't running, and
then it stays. In a private Mutter 51.1 without a graphics card, that took about 50 MB: 20 MB for XWayland, and the rest mostly for the program that draws the frames of X11 windows [T]. A complete GNOME session starts a few more helpers with it, which weren't measured. The message at the first start says so there, and so does the question before switching it on again. The connection fails if XWayland isn't installed, and then core Wayland is used.

### Windows

`AddClipboardFormatListener` reports every change, and `GetClipboardOwner` leads to the window and its process. It returns nothing if the program copied without a window. The clipboard can only be open in one program at a time, so opening it is
tried again a few times. `data/c/win/source/passing.c` has most of what is needed; what's missing is the listener, reading without a window of ours in front, and the marks.

Windows' own history (Win+V) can stay on. It doesn't put anything back by itself. What our program has copied remains there after it ends (windows.md).

### Web page

A page sees what is copied, cut and pasted in it. It can't watch the computer it's displayed on:

- Chromium has a `clipboardchange` event since version 144. It only fires while the page has the focus, and gives the formats but not the content. Firefox and Safari don't have it.
- Reading requires permission in Chromium, and a confirmation for each paste in Firefox.
- A page can only write plain text, HTML and PNG for other programs. Custom formats get the prefix `web `, and there's no way to mark a secret.
- All of that requires HTTPS or localhost (web.md).

So in the page, the history shows the copies from the computer it's connected to, and what is copied in the page is added to them. Tapping an entry copies it to the device.

### Which program a copy came from

On Wayland, no protocol says that, not even data control. The best guess is the program that had the focus: from `wlr-foreign-toplevel-management` on wlroots compositors and Hyprland, and from the extension on GNOME. KWin only gives this to
programs that ask for it in their desktop file, but its scripts can tell, which is what we use.

The guess is wrong when something copies in the background, such as a script. So it's stored as a guess, and displayed as one ("probably Firefox"). A rule that excludes a program applies to guesses as well. If nothing is known, it can't apply, and
the settings say that such rules don't work reliably on this desktop.

## Putting copies back

**Our own copies while the program runs.** An agent is changing `wayland/data_exchange.lua` so that a window's connection stays open after the window closes, for as long as it owns the clipboard. All formats remain then, and are still only produced when they're
requested. This design builds on that and doesn't replace it. It adds the entry in the history, which is read at the moment of copying.

**After a restart.** When the program starts and the clipboard is empty, the last remembered copy is offered again. If there's something on the clipboard, it's left alone.

**When the clipboard becomes empty,** because the program that owned it has ended, the last copy is offered again, if it's remembered. This is needed on Hyprland and Sway, where the content is lost. Plasma does it by itself, and Mutter keeps one format
(up to 4 MiB of text or 200 MiB of image). It isn't done

- after a secret, so that the clipboard stays empty when a password manager clears it;
- if the last copy wasn't remembered. The one before it is never put back in its place;
- after the user has cleared the clipboard with our action.

A program that clears a password without a mark would get it put back. Plasma has the same problem.

**With another clipboard manager running,** both could react. There's no way to ask whether one is there, and it isn't necessary, because these three rules prevent a conflict:

1. The program waits for half a second after the clipboard has become empty, and does the same at its start. If something is there by then, somebody else was faster, and nothing happens.
2. It only reacts to an empty clipboard, never to a change. So two managers can't keep replacing each other's content.
3. It reacts once each time. If the clipboard is emptied again immediately, it stays empty.

If another manager offers the same content again, as `wl-clip-persist` does every time, it's recognized as the same copy. It may have fewer formats by then; the entry keeps all of them. Both managers have a history of their own. Ours doesn't read theirs.

**After Quit** nothing remains on Wayland, unless another manager or GNOME keeps it. At the next start it's put back.

## Staying in the background

Remembering only works while the program is running, and today it ends with its last window. The clipboard has no setting of its own for that: it uses the program's
"Keep running when all windows are closed", which is in the search window and off by default. With it, the process stays without a window, and Quit ends it. Starting it with the session isn't built.

## Order of work

Each step is usable by itself.

1. Copies made in our program become entries in memory, with the views, "Paste as…" and search. This needs nothing from the system.
2. `erase` in the store. Then entries on disk with expiry, and restoring after a start, through a window of ours.
3. The interface with data control (both versions), rules, marks, and Pause.
4. X11 for GNOME, then Windows.
5. The source program, the web page. Running in the background comes from the program's own setting.

bin/pdog doesn't use the store yet, only its own file with what is open. Step 2 is the first that does.

## Open questions

**For the user,** with the default that applies until they decide:

1. **For how long?** Default: 30 days and at most 2 GiB. Tagged entries stay.
2. **Keep running without windows, so that nothing is missed?** Default: no. It's the program's setting "Keep running when all windows are closed".

**To be tried before building:**

- XWayland on GNOME 46, 48 and 50.
- Whether GNOME's experimental `autoclose-xwayland` setting closes XWayland while only our invisible client is connected.
- How noticeable reading all formats is in programs that produce them slowly, such as spreadsheets and remote desktops.
