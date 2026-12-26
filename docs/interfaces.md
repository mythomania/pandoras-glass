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
a type for that, and a log of folders has entries of any of them:

    File_replace = { does = "folder.File.replace", on = folder.File, given = watching.Content, result = Optional(results.Result(folder.File)) }

`does` tells the types apart, so after `if call.does == "folder.File.replace"` the typechecker knows the rest. One log for several interfaces takes
`OneOf(folder_watched.Call, chat_watched.Call)`, and nothing of that is lost. Text is made by whoever shows an entry, with `folder_watched.to_text(call)`
or in another way.

- **Rights are the things themselves.** `on` is the File, so whoever can read the entry can do all that a File can. Whoever hands in the log decides
  what gets into it, and can hand on something narrower, such as only texts.
- **Content is left out by what it is.** Where an interface says `results.Content(String)`, the watcher gets only how long it is, unless its
  `keeps_content(where)` says otherwise for that place, such as "Message.text". So Message is there once more in `chat_watched`, with that field
  changed and the same functions. Names, addresses and why something failed aren't content. `results.Password(String)` is never there.
  This is about what is in an entry: a File in it can still be read, as that is a right.
- **All that was done with one thing** is found with `visit(call, { File = function(file) … end })`, which hands over the files in a call, and
  `file.is_same_as(other)`. That is about the place, so a file with a new name is another one. `lua/folders/file_log.lua` follows a file through its names.

A wrapper for all interfaces can't be a function that the typechecker accepts: it would have to replace functions with any
parameters in tables with any fields, and there is no `any`. What it does with one function it can: `lua/watching.lua` has that once, for any
types. Which functions there are, `tools/watched/write.lua` writes from the annotations of the interface, and the typechecker checks what it
wrote. A test writes the wrappers again and fails if one differs.

## The interfaces

Each is in its file, with what it promises. Why they are so:

**Folder** (disk, SFTP, WebDAV, S3, ZIP). `add_file` never overwrites. `replace` and `remove` fail if the file isn't the one that was listed any
more, so nothing is lost that nobody has seen. Only an empty folder can be removed: removing all that is in it is done with
`folder.remove_with_contents`, so each removal goes through the interface and is seen by who watches. Reading a part is everywhere, and
writing in pieces where something can be put together over there. Renaming and moving, links, programs and hearing of changes are optional.
A disk is reached through a process of its own, so that a slow one doesn't stop the program.

**Mailbox**, **MailAccount** and **MailSender** (IMAP; SMTP; Mailpit's API). Whoever may read one mailbox needn't get the others. Reading and
sending are often two servers, and a script that sends a report needs no mailbox. Reading a mail doesn't mark it as read. `remove_for_good`
says what it does, and `move_to_trash` is only there where there is a trash. `send_mail` tells whom it won't go to, as a server can refuse some and take the others.

**Chat** (IRC; Matrix). What was said before is optional, as IRC gives it to nobody. Those who
follow hear what was said, edited, removed and reacted to. A text that is too long, or has lines where there are none, fails: several messages are
something else than one, and `chat.send_in_several` does that.

**Repository** (git, jj, Pijul, Subversion). `version.bring_back` makes a new version with the files as they were in that one. So going back loses
nothing, can be taken back the same way, and means the same whether a program keeps versions or changes. It fails if there is something that
isn't saved, or if a file that is ignored, and so in no version, is in the way. Which changes to save is a choice of what `list_unsaved` told: how git
keeps that choice is its own matter. In Subversion what is saved is seen by all at once, so `is_seen_by_others` says that, and there
is nothing to send. Merging and what others have saved can end in conflicts, which are a value like any other.

**Printer** (IPP; PDF files in any Folder). `print_pdf` tells `done` when the paper is there, not when the printer has taken it, and stopping it
cancels the job. That can take long, so `list_problems` says what somebody has to see to. Copies, sides, paper, trays and pages are values to
choose from, as far as the printer says that it has them.
