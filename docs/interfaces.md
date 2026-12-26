# Interfaces

What a person does on a computer, as interfaces: code that uses a folder and code that is one both depend on `lua/folders/folder.lua`, and
neither knows the other. This says how all of them are made, and why these are as they are.

## What all have in common

- **An interface is a table with functions**, in a file of its own that requires no impl. It says what is meant. What only some program
  has, such as the staging area of git, isn't in it.
- **What varies with where a thing comes from is on the thing**: `mail.remove(told)`. What it takes to do that, such as a number that the
  server gave it, is hidden in the function. Nobody carries an id around. What is done alike for all, such as reading all parts of a long
  list, is an ordinary function that takes the interface.
- **A thing is what it was when it was told.** What changes it tells the new one: `file.replace(content, told)` tells a File.
- **An impl is handed what it needs, already narrowed**: a connection to one server, one program, one folder. The outermost folder can't be
  removed by whoever has it, as that would change what it is in.

### What becomes of it (`lua/results.lua`)

Nothing waits. Each function returns at once, with a way to stop it, and tells later, exactly once, what became of it:

| | Did it happen? | Again? |
|---|---|---|
| `done`, with a value | yes | |
| `failed`, and why | no, or not all of it, where the interface says so | no use as it is |
| `not now`, and why | no | yes, later |
| `unclear`, and why | nobody knows | it could be done twice |
| `stopped` | no: whoever asked didn't want it any more | |

If it's stopped too late to know, that is `unclear`.

A list that can be long comes in parts: `{ items, list_more }`. Where the next part begins is hidden in `list_more`, too.

What happens over there is told to a follower: `started` once it hears, `heard` for each, and `interrupted` when nothing can be heard for
now. It goes on by itself, and tells `started` again then, with whether something in between may be missing.

**Progress.** What takes long returns a `Running` with `follow_progress`: `{ done, total, unit }`, with no total if nobody knows. Where nothing can be
said on the way, there is none.

**Done, but something was lost.** That isn't an outcome of its own, as most functions can't lose anything, and who asks them shouldn't have to
think of it. A function that can tells `WithLosses(T)`: `{ value, losses }`. Whoever wants the value sees the losses beside it. Which one it is, in the words of whoever wrote it, is the `content` of a loss and nowhere else, so that a log can leave it out.
A `Part` of a list has `losses`, too: what else would be there, but can't be read. Without them, whoever looks for an event would take "it can't be read" for "there is none".

**Something has to be asked in between.** Nothing asks by itself. The function tells what it needs as its value, with a function to go on: a merge tells
`conflicted`, with the conflicts and `finish`; sending versions tells `needs login`, with `go_on(login, told)`. So its type says that it can ask, the
typechecker sees to it that it's answered or left alone, and nothing hangs while nobody answers.

### What only some can do

**A function that isn't everywhere is `Optional`, on the thing itself**: `file.rename` is nil for a file in S3. The typechecker lets nobody call it
without a test, and the test is how to ask beforehand, for instance to leave out a button. It's on the single thing, since in one mailbox
mails can be flagged and in the next they can't. Functions that are only there together are one table: `repository.branches`.

**What differs is only which values are possible: then they are told as values** to choose from, such as the paper that a printer has. A
choice that isn't among them fails, and nothing is done.

What all have in some way, but not in the same way everywhere, is a plain field: `repository.is_seen_by_others`.

What needs one of the optional functions says so by taking it: `Function({ String, Told(File) }, { Running })` instead of a File. Nothing
pretends. A file is moved by copying with `folder.move_by_copying`, whose name says that it can stop halfway.

An interface of its own is what somebody can have without the other: sending mail without a mailbox.

### Seeing everything that is done (`lua/watching.lua`)

Whoever wants to log puts a wrapper around an interface: `folder_watched.Folder(folder, watcher)` is a Folder, too. Its functions tell the
watcher, and so do those of all that it gives out, such as the files in it. One wrapper serves every impl. What isn't there in the impl isn't
there in the wrapper. A thing that is given back, as in `file.move_to`, is unwrapped before the impl gets it.

**A watcher is told what really happened, not a text about it**: which function, on which thing, with what, and the Result as it is. Each function has
a type for that, and a log of folders has entries of any of them, also of those that are declared in another interface, such as File:

    File_replace = { does = "file.File.replace", on = file.File, given = watching.Content, result = Optional(results.Result(file.File)) }

`does` tells the types apart, so after `if call.does == "file.File.replace"` the typechecker knows the rest. One log for several interfaces takes
`OneOf(folder_watched.Call, chat_watched.Call)`, and nothing of that is lost. Text is made by whoever shows an entry, with `folder_watched.to_text(call)`
or in another way.

- **Rights are the things themselves.** `on` is the File, so whoever can read the entry can do all that a File can. Whoever hands in the log decides
  what gets into it, and can hand on something narrower, such as only texts.
- **Content is left out by what it is.** Where an interface says `results.Content(String)`, the watcher gets only how long it is, unless its
  `keeps_content(where)` says otherwise for that place, such as "Message.text". So Message is there once more in `chat_watched`, with that field
  changed and the same functions. Names, addresses and why something failed aren't content. `results.Password(String)` is never there.
  This is about what is in an entry: a File in it can still be read, as that is a right.
- **All that was done with one thing** is found with `visit(call, { File = function(file) … end })`, which hands over the files in a call, and
  `file.is_same_as(other)`. That holds under whatever name it had by then, so `lua/folders/file_log.lua` needs nothing else. What another program renames is only known
  to be the same file where the disk says so.

A wrapper for all interfaces can't be a function that the typechecker accepts: it would have to replace functions with any
parameters in tables with any fields, and there is no `any`. What it does with one function it can: `lua/watching.lua` has that once, for any
types. Which functions there are, `tools/watched/write.lua` writes from the annotations of the interface, and the typechecker checks what it
wrote. A test writes the wrappers again and fails if one differs.

## The interfaces

Each is in its file, with what it promises. Why they are so:

### Files

What a file is, what holds it, and what is in it are three questions, each with an interface of its own.

**File** (`lua/files/file.lua`) has content, and what is known about it: how large it is, when it was changed, and any **properties** that somebody or some
program gave it, such as a tag, a rating or who is on a picture. A property is a `property.Property` (docs/finding.md), as with everything that can be found. It knows no name and no place: the same file can be in two folders, have ten tags, and be a part of an
album. `replace` fails if the file isn't the one that was told any more, so nothing is lost that nobody has seen. What only looks at files, such as a
printer or a picture viewer, depends on this and nothing else.

**What holds files:**

- **Collection** (`lua/files/collection.lua`: our own store, TMSU, a disk with extended attributes, S3 with its tags, the parts of a program) is asked for files by what
  is known about them, with `find(conditions, told)`. So it's a `finding.Findable(File)`, and one search over everything takes it as it is. A file can turn up in any number of them, and in one of them for any number of reasons.
- **Folder** (`lua/folders/folder.lua`: disk, SFTP, WebDAV, S3, ZIP, tar, 7z, RAR, asar) is the special case in which each has one name, and folders are in each other.
  What is told is a **PlacedFile**: the name, what can be done with the place, such as `rename` and `move_to`, and in the field `file` the File. Only what is about folders
  depends on it.

**Taking away and deleting.** `file.remove_property(tag)` takes a tag from a file, and `placed.remove` takes it out of the folder. The file is only gone if it wasn't anywhere else.
`file.delete_everywhere` deletes the file, whatever has it. It isn't there where that can't be done, as for a file with several names on a disk: nobody knows the others.

**Changing a file and then its place.** `file.replace` tells a new File, and knows nothing of places. `placed.rename`, `placed.move_to` and `placed.remove` still work after it,
as they fail only for what somebody else has changed: a change through this very `placed.file` is one's own, also if it was made further inside, in an archive that the file is. So
whoever is handed only the File can change it, and whoever has the place needn't be told. Another PlacedFile of the same place, told by listing once more, knows nothing of that and fails,
as before.

**What was listed, and nothing else.** What a person does with an entry is done to the very thing that they saw, and fails if another one has its name by then. So an impl is told
what was listed with every question, for folders, links and others as well as for files, and there is no way to leave it out. `told_by` says which thing it is, for whoever has only the
values: it's `""` where a server says nothing that tells one folder from another, as SFTP and most WebDAV servers do. Looking and doing are two steps on nearly every system, so what is
removed is given a name that nobody else knows first, and is looked at under that. What still can't be noticed is at the top of each impl (`lua/linux/disk_work.lua` for the disk).

**One file, several names.** On a disk a file can be at several places (hard links). `is_same_as` asks for the same file, `is_same_place` for the same place: after
renaming it's the same file at another place, and after deleting it and making a new one another file at the same place. `folder.add_same_file` gives a file one more place.
Such a file can't be replaced: the disk can only do that at one of its places, in one step. So `replace` is nil then, and `placed.make_separate` gives that place a
file of its own. A symbolic link is a Link, and nothing follows it.

**What is in a file** (`lua/files/inside.lua`). A ZIP is a file and holds files. That isn't a kind of file but a way of looking at it, so nothing says "archive" where a
File is told. A **Format** takes a File and tells what is in it that way:

| | is | written back |
|---|---|---|
| gzip, zstd, xz, bzip2 | one content: a File | yes |
| tar, ZIP (jar, docx), asar | a Folder | yes |
| 7z, RAR | a Folder | no |
| exe (PE), ELF | a Collection: sections, resources, and what is behind the end | no |

- `inside.find_formats(formats, file, told)` tries the formats that it's handed on the content. There can be several, and none is preferred: an installer is a
  program with a ZIP behind it.
- What comes out are ordinary Files and Folders, and what goes in is any File. So a tar.zst is two formats that know nothing of each other, on any depth and wherever the outermost
  file is. Nothing looks inside by itself, so an archive that contains itself is one more file.
- **Changing something inside** replaces the file around it, and that the one around it, up to the outermost, which is replaced in one step. So all of it is there or
  nothing. Where one of them can't be replaced, what is in it can't be changed either: the functions aren't there.
- **`file.loses_if_changed`** says beforehand what breaks by changing a file, such as the signature of a jar, also of one further out.
- **C code never sees a stranger's archive inside the program.** Our own code reads ZIP, tar, gzip, asar, PE and ELF. 7z, RAR and zstd are read by libarchive, in a process of its own for
  each archive that is being read (`lua/apart/archives.lua`). It has no files, no network and no other programs, only the bytes that it asks for, so whatever a broken archive does to it, the result is a
  failed `read`. It ends by itself when nobody has read on for a while.
- **`file.unpacks_before_bytes`** says what it costs to begin in the middle: nil if any part can be read right away, and otherwise how many bytes come
  before its first one. Reading on where the last part ended never starts over.

**Archives come from strangers.** What a Folder can't hold as it's meant isn't hidden: `problems` says it.

| | what becomes of it |
|---|---|
| a name that leads out ("../a", "/a") | isn't there; in `problems`; kept if the archive is changed |
| two with one name | the last one is there, as when unpacking; the others are in `problems`, and kept |
| a name that is a file and a folder | the folder is there; as above |
| a link that leads out | is a Link that says so. Nothing follows it, and `copy_folder` leaves it out and tells that as a loss |
| something that unpacks to terabytes | sizes that are told are only what the archive says. `read` fails above 256 MB, reading in pieces can be stopped, and `copy_folder` takes `most_bytes` |
| more content than was said, or less | fails |
| entries that share their bytes, as in small ZIPs that unpack to petabytes | the ZIP fails; in an asar they still share them after a change |
| an archive in itself | is a File in it |
| encrypted | is there, and reading it fails and says so |

**Mailbox**, **MailAccount** and **MailSender** (IMAP; SMTP; Mailpit's API). Whoever may read one mailbox needn't get the others. Reading and
sending are often two servers, and a script that sends a report needs no mailbox. Reading a mail doesn't mark it as read. `remove_for_good`
says what it does, and `move_to_trash` is only there where there is a trash. `send_mail` tells whom it won't go to, as a server can refuse some and take the others.
A mail that is a draft has `draft`, to read it as a new mail and to put another in its place; what a new mail can't have is told as lost. Sending one needs
both rights, the mailbox and the sender, so it's a function that takes both (`lua/mails/sending_drafts.lua`). Once it's sent, the result is "done", even if the copy or
removing the draft failed: that is told as lost, since trying again would send it twice.

**Chat** (IRC; Matrix). What was said before is optional, as IRC gives it to nobody. Those who
follow hear what was said, edited, removed and reacted to. A text that is too long, or has lines where there are none, fails: several messages are
something else than one, and `chat.send_in_several` does that.

**Repository** (git, jj, Pijul, Subversion). `version.bring_back` makes a new version with the files as they were in that one. So going back loses
nothing, can be taken back the same way, and means the same whether a program keeps versions or changes. It fails if there is something that
isn't saved, or if a file that is ignored, and so in no version, is in the way. Which changes to save is a choice of what `list_unsaved` told: how git
keeps that choice is its own matter. In Subversion what is saved is seen by all at once, so `is_seen_by_others` says that, and there
is nothing to send. Merging and what others have saved can end in conflicts, which are a value like any other.
Another repository is reached over HTTP with a login that is asked for, or over SSH only if the impl was handed that, with its keys and the servers that are known. A server that
isn't known fails: whether to trust it isn't asked yet.

**Printer** (IPP; PDF files in any Folder). `print_pdf` tells `done` when the paper is there, not when the printer has taken it, and stopping it
cancels the job. That can take long, so `list_problems` says what somebody has to see to. Copies, sides, paper, trays and pages are values to
choose from, as far as the printer says that it has them.

## From elsewhere: HTTP, a command line, MCP

*Built, over HTTP and in a page. Not yet: server-sent events for others than our page, and the service worker.* An interface is written once, and each way to reach it is made from its annotations. The basis is [server-less](https://github.com/rhi-zone/server-less) and [fractal](https://docs.rhi.zone/fractal/), which do this for functions in Rust and
TypeScript. The page is a client of the HTTP one like any other.

**One rule: values are copied, and a function becomes something one can call.** Over HTTP that is an address. A function that is missing has none.

| the interface | HTTP | as in fractal and server-less? |
|---|---|---|
| a function | `POST {thing}/{function}`, what it takes as JSON in the body; up to 32 MB, more only in pieces | yes: POST is a call |
| one that only reads | `GET`, what it takes in the query. Above 8 KB: `POST` | yes |
| what it tells | the answer: the Result as JSON. `done` is 200, `failed` 422, `stopped` 409, `not now` 503 with `Retry-After`, `unclear` 502. A page reads only the Result | yes: errors have a kind, the status follows from it |
| a text that is all of the answer, or all of what is taken | the bytes as they are, `application/octet-stream` | |
| a thing in an answer | its values, `at`: its address, `can`: the functions it has | **new,** below |
| a thing that is given back, as in `move_to` | its `at` | **new** |
| `list_more` | the address of the next part | their `cursor`, but whole |
| a follower | `follow` and `leave` over the page's one WebSocket. For others the same address as server-sent events | theirs is one stream for each call; `web.md`, "Connecting other devices", has why a page can't: six connections |
| `follow_progress` | over the same WebSocket, from when something takes longer than 5 s | theirs is in the answer |
| `stop` | a GET is hung up. Else `POST calls/{key}/stop`, as a phone that loses its network doesn't mean "stop" | theirs always hangs up |

Only `Told`, `Follower` and `Running` get a treatment of their own, since HTTP has no way to call back. They are in `lua/results.lua`, once, and today no function of an interface takes any other function. One that does is refused when it's made.

### What a function does

Fractal's words for it, in `lua/results.lua` and written like `results.Content`: `ReadOnly(F)`, `Idempotent(F)` and `Destructive(F)`, and our own `Lasting(F)`, for what is ReadOnly and never changes, are F for the checker, and say something to whoever reads the annotation.

```lua
--: Folder = { list = results.ReadOnly(Function({ results.Told(results.Part(Entry)) }, { Running })), … }
```

As there: `ReadOnly` includes `Idempotent` and excludes `Destructive`, and **what isn't said is unknown,** so it's a POST and never kept. Guessing from the name is what server-less did, and its notes list where that went wrong. What makes a `Plan` isn't marked, though it changes nothing: what is marked can be asked again unseen, and the new plan needn't be the one that somebody has agreed to. The log and undo can read the same.

### Where it is

| | |
|---|---|
| `tools/carried/write.lua folders.folder` | writes `lua/folders/folder_carried.lua` from the annotations. Our checker checks it, and both sides use it, the page as JavaScript. So an interface that's written tomorrow needs this one command |
| `lua/web/carried.lua` | what those modules are made of |
| `lua/web/calls.lua` | what one device asks for, by its keys, and what became of it |
| `lua/web/telling.lua`, `page/web/told.js` | the one WebSocket |
| `lua/web/reaching.lua` | the computer's side: addresses, and going the way again |
| `lua/web/server.lua`, `reached` | what a device begins at, and the answers with their `ETag` |
| `page/web/asking.js` | the page's side |
| `lua/web/kept.lua`, `page/web/kept.js` | `both`: the old answer, then the new one; in a window only the new one |
| `lua/picture/tiles.lua`, `page/web/pictures.js`, `page/tiles.js` | pictures as small files or in tiles of fixed steps |
| `lua/picture/looks.lua`, `lua/picture/thumbnails.lua` | small looks of files, kept on disk with those of other programs |

### Things that give out things

Neither project has this: their functions are fixed, and a thing is an id among what a function takes. The nearest is a mount in server-less, `app user 42 edit`: the way to a thing, and then its function. That is what we take, made from what was given out instead of written by hand.

**The address of a thing is the way to it:** `home/list/Pictures/list/sea.jpg/file`. In a URL it's one part, percent-encoded, so that OpenAPI can describe `/{at}/list`.

- **Which one in a list** says a field that the interface marks: `name = results.Key(String)` in a folder, `key` elsewhere. `find_one(key, told)` beside the list tells that one, so nobody goes through the list again (finding.md). Without such a field a thing can be reached as long as the computer keeps the answer that it came in.
- **The computer keeps the things that it gave lately, and may forget any of them.** Then it goes the way again. So nobody has to say when the page is done with a thing, and an address is still good after the program was started again.
- **Nothing is overwritten that nobody has seen.** `at` ends in a short hash of the values that the thing was told with. If the way leads to one with other values, the call fails: "it was changed since". A list has no such values, so it's always as it is now.
- **What a change gives** can't be reached a second time by doing it again. Its address begins with the call's, `calls/{key}/…`, and it's kept until the page has been gone for an hour. A Writing that isn't finished by then is given up. After a restart of the program: "look again".

**An address alone gives no right.** It begins at what this device was handed, and counts only with the device's own path and key (`web.md`, "Authorization"). So nobody can guess themselves to more than they were given, and what usually gives such addresses away, a history, a referrer, a log or a
copied link, gives nothing away. *Not chosen:* a random address for each thing. It would be another one after each start, so nothing kept could be used again, and the computer would have to remember all of them. To show somebody a single folder, it's handed out as a new beginning of its own, with a path of its own.

### When the line breaks

Each call that isn't a GET has an `Idempotency-Key`, made by the page. The computer keeps what became of it for an hour, in its memory. A call that comes again gets the result that is there. If the page asks for a key that isn't there, the answer says for how long the computer would know of it, which is since the program started and at most
that hour. So the page knows whether its call never came or may have been forgotten, and nothing has to be written to a disk. A key that was asked for and wasn't there isn't done any more when it comes late.

| | |
|---|---|
| the browser is offline | `not now` |
| a GET breaks | asked again, then `not now` |
| a change breaks | the page asks `GET calls/{key}`. The result, if there is one. `not now`, if the key never came. `unclear`, if the program was started again since, or if nobody answers for a minute |
| it takes longer than 5 s, also a GET | 202, if the page asks for that with `Prefer: respond-async` (RFC 7240), so that long ones don't use up the six connections. The WebSocket says when it's there and how far it is until then, and the page asks again. So what is long comes over HTTP, too, packed, and kept like all else |
| a follower | `interrupted`; then the page follows again by itself: `started`, with `can_have_missed_some` |

The WebSocket is only open while a page follows something or waits for something. Each side hears from the other at least every 25 s, or counts the connection as broken after a minute.

Requests have no order among each other. The interfaces don't need one, as the next step begins when the last has told.

### What a page keeps

**The browser does it.** Each GET has an `ETag` and `Cache-Control: private, no-cache`: kept, and asked again each time. *Tried in Chromium and Firefox, without HTTPS, with the browser started again in between* [T]: `fetch` with `only-if-cached` gives the old answer without asking anybody, a list and a picture of 3 MB;
asking again is a 304; and after `Clear-Site-Data: "cache"` both are gone. Safari: *not tried.*

- **So a page shows the old answer at once, marked as old, and then the new one.** That is one function for the UI, which hears both. In a window it hears only the new one.
- **What changed** is only the computer's business: it makes the answer anew and compares. No interface needs times, `MODSEQ` or sync tokens for that; those save something between the computer and a server.
- **What never changes isn't asked for again:** `results.Lasting`, for what is asked about things whose address has the time of their last change in its hash. Then the server says `immutable`.
- **Pictures come in tiles of fixed steps,** or as the file if it's small, from functions that take a File, on the computer (`media.md`, "Pictures in steps"). They're Lasting.
- **Another version of our types** has another address, by a hash of the answer's type in the query, so nothing old is read wrongly. Bytes have none and stay.
- **What is kept is what somebody looked at.** It lies in the browser's cache, no better protected than the device. What has a `results.Password` in it is `no-store`. All else is kept, as whoever may see something may keep it (`everything.md`).
- **If the browser throws it away,** which it may do at any time, it's fetched again.
- **A device that isn't let in any more** gets `Clear-Site-Data` with the refusal. That doesn't help if it never connects again.
- **Without any connection** the page itself has to come from somewhere: a service worker with the page and its program, and nothing else. It needs HTTPS or `localhost`. At home without a certificate, a page that is open goes on showing what it has, but can't be opened.

**What it costs,** measured in Chromium with 200 requests, beside the content itself [T]:

| bytes up and down, for each | HTTP/2, as over `tailscale serve` | HTTP/1.1 |
|---|---|---|
| a GET, the first time | 97 + 50 | 609 + 185 |
| asked again, nothing changed | 110 + 44 | 641 + 174 |
| a change | 154 + 97 | 724 + 148 |

*One folder with 12 pictures of 350 KB each, shown at 320 by 240, in Chromium* [T]: 87.5 KB when it's first opened, with all pictures; 2.7 KB after a reload, all of it there at once from the cache; 11.5 KB after one picture changed. The computer keeps the small
pictures that it made last with the size and time of their files, so it doesn't make one again only to find that it's the same.

A folder with 200 photos (made-up names, sizes and times) is 4.9 KB packed. Opened again: 0.2 KB. After one file changed: 4.9 KB again, as the list is another one; while it's open, `follow_changes` says the name, and that entry alone is about 0.4 KB. With 1,000 in one part it would be 23 KB, so a part has 200. A line of our own would save less than 0.2 KB for each call, and we'd have to build the cache, the comparing, resuming and the bytes beside it. That's why there is none.

### The others, from the same description

- **OpenAPI:** a path for each function of each type, `/{at}/list`. What it can't say is which `at` belongs to which type, other than in words.
- **A command line:** the way is the words, `everything home list Pictures list`, as with server-less's mounts. `Destructive` asks first. Missing is only reading and printing the values.
- **MCP:** a tool for each function of each type, which takes `at`. `readOnlyHint`, `idempotentHint` and `destructiveHint` are the three words above.

Only HTTP is built now, as only the page needs it.

### What is hard because of the interfaces

- **`is_same_as` and `is_same_place` answer at once,** and from afar nothing can. With a `Key`, comparing is `==`, and lists in the UI, addresses and the log use the same. `is_same_place` is used by tests only.
- **`Mail.read` gives all attachments with their content,** so a phone would get 20 MB to show a text. They need a `read` of their own, as a file in a chat has.
- **`follow_progress` can be missing on a Running,** which a page can't know when it calls. It should always be there, and say nothing where nothing can be said.

**Game** (`lua/games/game.lua`: Steam, run-game, itch through its butler, desktop entries, and games of this program such as minesweeper). `game.launch()` starts
it, and all that takes, such as Steam's number, a path or nothing at all, is in the function. Nothing is there that games are handed to. What is known about a game (`About`)
is something else than the game: one can know a cover and a playtime without having it, so `entry.game` is nil until it's installed. `launch` is `unclear` where nobody can see
whether it runs, as with a program from the menu that hands over to another one. Its saves are a Folder, so copying them is what copying folders is; `games.saves` only sees to it
that the game isn't running, and that what was there is kept.

**Calendar**, **TaskList** and **AddressBook** (CalDAV, CardDAV, one file, a folder of files, todo.txt; birthdays as a calendar; people from mails as an address book). An event that
repeats is told as each time that it happens, and what is about all of them is in `event.series`: `event.change` is for this one, `series.change_all` and
`series.change_from_here` for the others, so nobody is asked "this one or all" by a question that a program has to answer. A time says how it was planned: by the clocks of a place, by those on the wall wherever
one is, or whole days. Free times and conflicts are functions over any calendars. An invitation is a mail with a calendar in it (`lua/calendars/invitations.lua`): made of a calendar and a sender, and
no interface of its own. So is what a page announces: `lua/calendars/on_pages.lua` makes events of it.

**Web** (`lua/pages/page.lua`: as the server sent it; in Chromium). A page is text, links, forms and facts, which is what it says for programs. A service on the web isn't
one more page to its users: mail on the web is a Mailbox, and a shop a Store. This is what such an impl is made of where there is nothing better.

**Downloads** (own; aria2; Transmission). They outlive the program, so they're a list and not a Running. For something that is only wanted now, there is `downloads.saving`.

**Feed** (Atom, RSS, JSON Feed; yt-dlp). A blog, a podcast and a channel with videos are the same: entries, some with media that can be saved.

**Store** (Steam; itch.io; any shop whose pages say what they sell). It finds and shows, and tells where a person can buy. Games one has are a Library, not a store.

**Accounts** (statements of banks as CAMT.053, MT940, OFX and tables; hledger). Read only. An Amount has its currency and no fraction, and amounts of two currencies don't add up.

**What costs something** isn't built, as no program here may pay. If it ever is: a function tells an Offer with its Amount and `go_on(amount, told)`, as with all that has to be asked in
between, and it fails unless exactly that amount is given back, also if the price has changed since. So no code pays without having been told a price, and who
answers is up to whoever calls.

**Places**, **Ways** and **Weather** (a map in a file; Nominatim, OSRM; Open-Meteo, MET Norway). Three interfaces, as one can have each without the others. A Position is
two numbers. Weather services learn it only to two digits, about a kilometer.

**Model** (`lua/language_models/model.lua`: OpenAI's way of asking, which llama.cpp and others have, too; Anthropic's). A question with all that was said before, and an answer in parts. It says why it ended,
since one that is too long or refused reads like a whole one. It can do nothing: what it writes is text, and no function of this program is called because of it.

**Terminals** (`lua/terminals/terminal.lua`: kept by a process of their own; in this one; sessions of tmux). For programs that have nothing else. A Terminal is shown by whoever wants to, or by nobody, and says
what is seen as rows of text with a look, not as bytes for an emulator. Whether it runs, waits or has ended is a part of what is seen, so nobody can miss it. `docs/terminals.md`.

**Session**, **Permissions**, **SavedSessions** and **Agent** (`lua/agent_sessions/session.lua`: Claude Code and Codex, running and saved; what OpenCode saved): conversations with programs that run commands
and change files. Allowing is a right apart from reading and talking, and nothing is ever allowed by itself. Why, and how these relate to Chat and Repository: docs/agent-sessions.md.

**Finding and bookmarks** are the same for all of these: docs/finding.md.
