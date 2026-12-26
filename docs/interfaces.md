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

### Seeing everything that is done (`lua/watching.lua`)

Whoever wants to log puts a wrapper around an interface: `folder_watched.Folder(folder, watcher)` is a Folder, too. Its functions tell the
watcher, and so do those of all that it gives out, such as the files in it. One wrapper serves every impl. `watching.log(tools, write)` is a
watcher that writes lines. What was given and told is in them, cut to 60 bytes for each text, so a log holds what is private.

A wrapper for all interfaces can't be a function that the typechecker accepts: it would have to replace functions with any
parameters in tables with any fields, and there is no `any`. What it does with one function it can: `lua/watching.lua` has that once, for any
types. Which functions there are, `tools/watched/write.lua` writes from the annotations of the interface, and the typechecker checks what it
wrote. A test writes the wrappers again and fails if one differs.

## The interfaces

Each is in its file, with what it promises. Why they are so:

**Folder** (disk, SFTP, WebDAV, S3). `add_file` never overwrites. `replace` and `remove` fail if the file isn't the one that was listed any
more, so nothing is lost that nobody has seen. Only an empty folder can be removed: removing all that is in it is done with
`folder.remove_with_contents`, so each removal goes through the interface and is seen by who watches. Renaming isn't there: S3 has none, and
done as copy and remove it can stop halfway.

**Mailbox** and **MailSender** (IMAP; SMTP; Mailpit's API for both). Two interfaces, as reading and sending are often two servers, and a script
that sends a report needs no mailbox. Reading a mail doesn't mark it as read. `send_mail` tells whom it won't go to, as a server can refuse
some and take the others.

**Chat** and **PastMessages** (IRC; Matrix). Two interfaces, as IRC gives nobody what was said before. Whoever needs that asks for a PastMessages, and
the typechecker says that IRC isn't one. `remembered(chat)` makes one of any chat, of what is said from then on.

**Repository** (git, jj, Pijul). `version.bring_back` makes a new version with the files as they were in that one. So going back loses nothing, can be
taken back the same way, and means the same whether a program keeps versions or changes. It fails if there is something that isn't saved, or if a
file that is ignored, and so in no version, is in the way: git would write over it. What the three have in common, which is nearly all of it, is in
`lua/repositories/keeping.lua`. It isn't an interface for whoever uses a repository.

**Printer** (IPP; PDF files in any Folder). `print_pdf` tells `done` when the paper is there, not when the printer has taken it, and stopping it
cancels the job. That can take long, so `list_problems` says what somebody has to see to. Copies and sides aren't in it: a file has none. They are for
whoever makes the printer.
