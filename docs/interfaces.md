# Interfaces

An interface describes something that people do on a computer. Code that uses a folder and code that implements one both depend on `lua/folders/folder.lua`, and neither knows the other. This document covers the rules that all interfaces share, and the reasons behind individual designs. What each function promises is in the header of its file, which is authoritative. System interfaces such as settings, sound and networks are in computer.md.

## Rules

- **An interface is a Lua module of types and functions** that requires no implementation. It describes the task. Features of one program, such as git's staging area, don't belong in it.
- **Operations are functions on the object:** `mail.remove(told)`. Details such as server ids stay in the closure, so callers never pass ids around. Operations that work the same for every implementation, such as reading all parts of a list, are ordinary functions of the module that take the object.
- **Objects are snapshots.** They describe the thing as it was when it was returned. A change returns the new object: `file.replace(content, told)` returns a File.
- **Implementations receive only the access they need:** a connection to one server, one program, one folder.
- **Separate capabilities are separate interfaces.** Sending mail doesn't need access to a mailbox.

### Results (`lua/results.lua`)

No function blocks. An asynchronous function returns an `Operation` at once, which can be canceled, and calls its `ResultCallback` exactly once, later, with a result:

| Result | Did it happen? | Retry? |
|---|---|---|
| `done`, with a value | yes | |
| `failed`, with a reason | no, or only partly where the interface says so | not without a change |
| `not now`, with a reason | no | later |
| `unclear`, with a reason | unknown | it might happen twice |
| `stopped` | no, the caller canceled it in time | |

A stop that comes too late to know the outcome results in `unclear`. Never report `failed` if the operation may have happened.

- **Long lists** return a `ListPage`: `{ items, data_losses, list_more }`. `list_more` fetches the next part and is nil at the end.
- **Data losses.** A function that can succeed while losing something returns `WithDataLosses(T)`: `{ value, data_losses }`. A `ListPage` has `data_losses` too, for items that exist but can't be read; otherwise "can't be read" would look like "doesn't exist". User-written text goes only into a data loss's `content`, so that logs can omit it.
- **Event listeners** (`EventListener(T)`) receive events: `on_started` when listening begins, `on_event` for each event, and `on_interrupted` when nothing can be received for now. Listening resumes by itself with another `on_started`, which says whether events may have been missed.
- **Progress:** `Operation.subscribe_to_progress` reports `{ completed_count, total, unit }`. It's nil if progress is unknown, and `total` is nil if the total is.
- **Questions** are results. If a function needs an answer, its value describes the question and has a function to continue: a merge returns `conflicted` with the conflicts and `finish`, and sending versions returns `needs login` with `go_on(login, told)`. The type shows that this can happen, and nothing hangs if nobody answers.

### Optional features

- **A function that some implementations lack is `Optional`,** on the individual object: `file_entry.rename` is nil in S3, which can't rename. The type checker requires a nil check, and a UI can use the same check to hide a button. Functions that only exist together form one table, such as `repository.branches`. Don't reduce an interface to what the weakest implementation supports.
- **Differing values are listed as choices,** such as a printer's paper sizes. An unlisted choice fails without doing anything.
- **Differing behavior is a field,** such as `repository.is_seen_by_others`.
- **Emulations have names of their own.** `folder.move_file_by_copying` can stop halfway, so it isn't offered as `move_to`.
- Code that needs an optional function takes that function as a parameter instead of the whole object.

### Annotations with a meaning

These types from `lua/results.lua` don't change anything for the type checker, but the generators below read them:

| Annotation | Meaning |
|---|---|
| `Content(String)` | something that a user wrote or made. Logs omit it by default |
| `Confidential(String)` | never logged and never cached |
| `Key(String)` | on a field: identifies an item among its siblings. On the parameter of a method that returns `Optional(ITEM)`: the method finds the item by this key. An interface has at most one such method |
| `ReadOnly(F)` | changes nothing observable |
| `ImmutableResult(F)` | ReadOnly, and the answer never changes |
| `Idempotent(F)` | repeating it has the same effect as doing it once, also after a failure |
| `Destructive(F)` | destroys something that the interface can't bring back |
| `Unobserved(T)` | too frequent or too private for watchers |

An unmarked function counts as unknown: it's called with POST, never cached and never repeated automatically. Never infer these from a function's name. Functions that make a `Plan` stay unmarked, because a repeated call could return a plan that the user didn't agree to.

### Adding an interface or an implementation

1. Write the interface as code, with the contract of each function above it (types.md, "Interfaces"; `lua/notifications/notifier.lua` is an example). What each function does, as in the table above, goes into a table of `results.InterfaceFunctionEffects`, by the member.
   Interfaces that steps 2 and 3 apply to are still types in annotations: both programs only read those, with the marks above.
2. `bin/luajit lua/watching_from_annotations/write_wrappers.lua folders.folder` generates the watcher (`folder_observer.lua`). Without arguments it regenerates all. A test fails if one is outdated.
3. If pages need it, `bin/luajit lua/web/codecs_from_annotations/write_codecs.lua folders.folder` generates `folder_codec.lua` and `folder_types.lua`. No test detects outdated ones, so run it after every change to the interface.
4. State an implementation's limits at the top of its file.

### Watching (`lua/call_observer.lua`)

`folder_observer.Folder(folder, watcher)` is a Folder that reports every call to the watcher, including calls on the files that it returns. It works with any implementation and lacks the same optional functions.

A watcher receives typed data, not text: the function (`does`), the object (`on`), the arguments (`given`) and the result. `does` identifies the type of the entry, so a log of several interfaces uses `OneOf(folder_observer.Call, chat_observer.Call)`. `folder_observer.to_text(call)` formats an entry.

- **Entries contain live objects.** Whoever can read an entry can use its File, so whoever creates the log must decide what it contains and who gets it.
- **Content is replaced by its size** unless the watcher's `keeps_content(where)` returns true for that place. Passwords are never included. Names, addresses and error reasons aren't content.
- To find all operations on a file, use `visit(call, { File = function(file) … end })` and `file.is_same_as(other)`, as `lua/folders/file_call_filter.lua` does.

## Files

**File** (`lua/files/file.lua`) is content with metadata and properties such as tags (finding.md). It has no name or location, because one file can have several or none. Code that only reads content, such as a printer, depends only on this. `replace` fails if the file has changed since it was returned, so that unseen changes aren't lost.

Files are held by

- **Collection** (`lua/files/collection.lua`), which finds files by their properties. A file can be in several collections.
- **Folder** (`lua/folders/folder.lua`), where every item has one name. Its files are **FileEntries**: the name, operations on the place such as `rename`, `move_to` and `remove`, and the File in the field `file`.

**Removing and deleting.** `placed.remove` removes the file from the folder; its content is only gone if it has no other place. `file.delete_everywhere` deletes it everywhere, and is nil if not all places are known.

**Operations apply to exactly what was listed.** They fail if another item has taken the name since. Every implementation must check this, also for folders and links, and has no way to skip it. `entity_tag` identifies the item for code that only has its values, such as a page. It's `""` if the server doesn't provide anything to distinguish two folders, as with SFTP and most WebDAV servers. Because checking and acting are usually separate steps, items on disk are first renamed to an unguessable name and checked again before they are removed. Remaining race conditions are documented in each implementation (`lua/files/disk_worker_tasks.lua` for disks).

**Changing a file, then its place.** Changes made through `file_entry.file` don't count as foreign, so `file_entry.rename`, `move_to` and `remove` still work afterwards, including after changes inside an archive. A FileEntry from another listing doesn't know of them and fails.

**Hard links.** `is_same_as` compares files, and `has_same_path` compares paths. `folder.add_hard_link` adds another hard link. A file with several hard links can't be replaced atomically, so `replace` is nil, and `file_entry.break_hard_link` gives one entry its own copy.

**Symbolic links** are a separate kind of entry, `Link`, and are never followed.

### Files inside files (`lua/files/container_formats.lua`)

A ZIP is a file and also contains files. A **Format** takes a File and returns its content in one of three forms:

| Formats | Content | Writable |
|---|---|---|
| gzip, zstd, xz, bzip2 | one File | yes |
| tar, ZIP (also jar, docx), asar | a Folder | yes |
| 7z, RAR | a Folder | no |
| PE (exe), ELF | a Collection of sections, resources and trailing data | no |

- `container_formats.find_formats` returns every format that recognizes the content, because an installer can be a program and a ZIP at the same time.
- Formats return ordinary Files and Folders, so they can be nested to any depth. Nothing is opened automatically, so an archive that contains itself is harmless.
- **Changing nested content** replaces each surrounding file, the outermost atomically. If one of them can't be replaced, the functions for changing content are nil.
- `file.data_losses_on_change` lists what a change would break, such as a jar's signature.
- `file.unpacked_bytes_before_start` says how much must be unpacked before the first byte of a partial read. Reading on from the previous end never starts over.
- **C code never processes untrusted archives in our process.** ZIP, tar, gzip, asar, PE and ELF are read by our own code; other formats by libarchive in a sandboxed process per archive (`lua/library_process/archives.lua`), without access to files, network or other programs. A malicious archive can only cause a failed read.

Archives are untrusted. What a Folder can't represent is listed in `problems`:

| Archive contains | Result |
|---|---|
| a name outside the archive ("../a", "/a") | left out, in `problems`, preserved when the archive is changed |
| the same name twice | the last one counts, as when unpacking. The others are in `problems` and are preserved |
| a name used for a file and a folder | the folder counts, otherwise as above |
| a link that leads outside | a `Link`, which `copy_folder` skips and reports as a loss |
| content that unpacks to huge sizes | `read` fails above 256 MiB, reading in pieces can be stopped, and `copy_folder` takes `most_bytes` |
| more or less content than declared | reading fails |
| entries that share bytes (zip bombs) | a ZIP fails. An asar is allowed to share |
| encrypted entries | listed, but reading fails with that reason |

## Notes on individual interfaces

**Mail** (`Mailbox`, `MailAccount`, `MailSender`). Reading and sending are separate rights and often separate servers. Reading a mail doesn't mark it as read. `move_to_trash` only exists where there is a trash. `send_mail` returns the recipients that the server refused. Sending a draft needs both a mailbox and a sender (`lua/mail/sending_drafts.lua`). Once it's sent, the result is `done` even if saving the copy or removing the draft failed, which is reported as a loss: a retry would send it twice.

**Chat.** History is optional, because IRC has none. Messages that are too long, or have several lines where that isn't supported, fail; `chat.send_in_several` splits them explicitly.

**Repository** (git, jj, Pijul, Subversion). `version.bring_back` creates a new version with the content of an old one, so it never loses anything and works for systems based on snapshots and on changes. It fails if there are unsaved changes, or an ignored file is in the way. What to save is chosen from the results of `list_unsaved`; how git stores that selection is internal. Conflicts are ordinary values. SSH works only if the implementation is given access to it, with keys and known hosts, and unknown hosts fail.

**Printer.** `print_pdf` is `done` when printing has finished, not when the printer accepted the job, and stopping it cancels the job. `list_problems` says what needs attention meanwhile.

**Game.** `game.launch()` hides how the game is started. `About` is what is known about a game, and `entry.game` is nil unless it's installed. `launch` is `unclear` if nothing shows whether the game started, as with a desktop entry that hands over to another program. Savegames are a Folder.

**Calendar, TaskList, AddressBook.** Recurring events are returned as individual occurrences. `event.change` changes one, and `series.change_all` and `series.change_from_here` change several, so no code has to ask "this event or all?". Times are in a time zone, floating or all-day. Free times and conflicts are functions over any calendars, and invitations combine a calendar and a mail sender (`lua/calendars/invitations.lua`).

**Page** is text, links, forms and metadata of a web page. A web service should be implemented as the interface that fits it, such as Mailbox or Store. Page is the fallback.

**Downloads** outlive the program, so they are a list and not an `Operation`. For content that is only needed now, use `downloads.saving`.

**Feed** covers blogs, podcasts and video channels.

**Store** searches shops and links to them. Owned games belong to a game library.

**Accounts** are read-only. An `Amount` has a currency and avoids fractions; amounts in different currencies can't be added. **No program may pay.** If that is ever built, a function must return the price and `go_on(amount, told)`, and fail unless exactly that amount is confirmed.

**Places, routes and weather** are three interfaces. Weather services receive positions rounded to two decimals, about 1 km.

**Model** (language models) takes a conversation and streams an answer. It reports why the answer ended, because a truncated or refused answer can look complete. Its output is only text, and no function is ever called because of it.

**Terminal** returns the visible rows of text with their styles, not bytes for an emulator. See terminals.md.

**Agent sessions** keep permission to approve actions separate from reading and writing messages. Nothing is approved automatically. See agent-sessions.md.

## From elsewhere

Pages call interfaces over HTTP, using code that is generated from the annotations. The idea is from [server-less](https://github.com/rhi-zone/server-less) and [fractal](https://docs.rhi.zone/fractal/), which do this for functions in Rust and TypeScript. We add addresses for returned objects.

**Values are copied, and functions become addresses.** A missing optional function has no address.

| Interface | HTTP |
|---|---|
| a function | `POST {at}/{function}` with JSON arguments, up to 32 MB |
| a `ReadOnly` function | `GET` with the arguments in the query, `POST` above 8,000 characters |
| a result | JSON with status 200 (`done`), 422 (`failed`), 409 (`stopped`), 503 (`not now`, with `Retry-After`) or 502 (`unclear`). Our page reads only the JSON |
| text that is the whole argument or answer | raw bytes, `application/octet-stream` |
| an object in an answer | its values, its address `at`, and `can`, the functions it has |
| an object as an argument | its `at` |
| `list_more` | the address of the next part |
| followers, and progress after 5 s | the page's one WebSocket |
| `stop` | a GET is aborted. Otherwise `POST calls/{key}/stop`, because a lost connection doesn't mean "stop" |

Interface functions can't take callbacks other than `ResultCallback` and `EventListener`; the generator rejects them.

| File | Role |
|---|---|
| `lua/web/codec.lua` | the library that the generated modules use |
| `lua/web/type_descriptions.lua` | the format of `folder_types.lua`: types as data, for generic UIs |
| `lua/web/resource_server.lua` | resolves addresses on the computer |
| `lua/web/call_registry.lua` | running and finished calls of one device |
| `lua/web/server.lua` | HTTP and `ETag`; `reached` returns the objects that a device starts from |
| `lua/web/event_stream.lua`, `lua/browser_client/event_stream_client.lua` | the WebSocket |
| `lua/browser_client/resource_requests.lua` | calls from the page |
| `lua/web/stale_while_revalidate.lua`, `page/web/stale_while_revalidate.js` | `request_cached_then_current`: the cached answer first, then the current one. In a window, only the current one |
| `lua/image/tiles.lua`, `lua/browser_client/remote_images.lua` | pictures as small files or tiles (media.md) |

### Addresses

The address of an object is the path that leads to it: `home/list/Pictures/list/sea.jpg/file`, percent-encoded as one URL segment.

- List items are addressed by their `Key` and found with the method whose parameter is marked `Key`. Items without a key can only be reached while the computer still has the answer that contained them.
- The computer caches recent objects and can drop them at any time, because it can follow the path again. So addresses remain valid after a restart, and pages never have to release objects.
- The names of the methods in a path are part of the address, and boards contain such addresses. So a method that leads to an object keeps its name forever.
- `at` ends in a short hash of the object's values. If the path now leads to an object with other values, the call fails. Lists are always current.
- Objects returned by a change have addresses under `calls/{key}/…`, as repeating the change isn't possible. They are kept until the page has been gone for an hour, and are lost on a restart. Unfinished `Writing`s are then abandoned.

**An address grants no access.** It starts at what the device was given and only works with the device's own path and key (web.md, "Authorization"). To share a single folder, give the device that folder as its starting point.

### When the connection breaks

Every call other than a GET has an `Idempotency-Key`. The computer keeps the result in memory for an hour and returns it if the call is repeated. When asked about an unknown key, it says how far back its memory reaches, so the page can tell a call that never arrived from one that was forgotten. A key that was reported as unknown is refused if it arrives later.

| Situation | Result |
|---|---|
| browser offline | `not now` |
| GET interrupted | retried, then `not now` |
| change interrupted | the page asks `GET calls/{key}`: the result if known, `not now` if the call never arrived, `unclear` after a restart of the program or a minute without an answer |
| longer than 5 s | status 202 (`Prefer: respond-async`, RFC 7240), so that long calls don't use up the browser's six connections. The WebSocket reports progress and completion, and the page fetches the result |
| follower | `interrupted`, then reconnected automatically |

The WebSocket is only open while needed. Both sides send something at least every 25 s and treat the connection as lost after 60 s of silence. Requests have no guaranteed order.

### Caching

The browser's HTTP cache is used, tested in Chromium and Firefox, not in Safari. Answers have an `ETag` and `Cache-Control: private, no-cache`.

- Pages show the cached answer immediately, marked as old, using `only-if-cached`, and then the current one.
- Changes are detected by comparing complete answers, so interfaces don't need modification times or sync tokens.
- Answers of `ImmutableResult` functions are `immutable`, provided that the object's address changes with its content.
- Addresses contain a hash of the answer's type, so a new version never misreads old data.
- Answers that contain a `Password` are `no-store`. Everything else may be cached on the device, unencrypted. Devices without access get `Clear-Site-Data`, which only helps if they connect again.
- Opening a page without a connection would need a service worker, which isn't built and needs HTTPS or `localhost`.

A folder of 200 photos takes 4.9 KB compressed and 0.2 KB when unchanged. Requests cost about 150 bytes of overhead over HTTP/2 and 800 over HTTP/1.1. A custom protocol would save less than 0.2 KB per call and would need its own cache and resumption, so there is none.

### Not built

- Server-sent events for clients other than our page.
- OpenAPI, a command line (`pdog home list Pictures list`) and MCP, all of which could be generated from the same annotations. `Destructive` would ask for confirmation, and the annotations correspond to MCP's `readOnlyHint`, `idempotentHint` and `destructiveHint`.

### Known problems

- `is_same_as` and `has_same_path` answer synchronously, which isn't possible remotely. Compare keys instead.
- An `Operation` may lack `subscribe_to_progress`, which a page can't know in advance.
