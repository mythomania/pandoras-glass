# The program

*Designed, not built.* What the user has settled is in everything.md. The rest here is concluded by an LLM. **[T]** is tried: a sketch of it passes the checker; it wasn't run.

**A window shows one thing: what it says, and what one can do with it.** What comes out of that is a thing again. The start page, the log and what was pasted are things
like any other, so there are no screens to build for them. The program knows no interface.

## Any thing, in one form

The checker has no `any`, and a Lua table doesn't say what it is. But the annotations do, and `tools/watched` reads them already. So a tool writes `folder_described.lua` next to
`folder_watched.lua`, with a function for each type, `described.Folder(folder)`, that gives a **Value** (`lua/described.lua`):

    Value is    text, number, yes or no, nothing
                list:    items, losses, list_more
                record:  type_name "folder.Folder", fields { name, value }, functions
    Function    name, marks (ReadOnly, Idempotent, Destructive), takes: Asked or nil, call(given Value, told Result of a Value) -> Running
                or follow(follower) -> Running
    Asked       what a function takes, as data: text (also: long, secret), number, yes or no, one of, list, optional, record

- **The real thing stays hidden in the functions.** `described.File_from(value)` gives the File back, or nil if it's something else. No cast is needed: a `weak_map` from records to Files does it. [T]
- **A function that is missing isn't in the list.** One that asks for more in between, such as "needs login" with `go_on`, tells a record with that function, so nothing special is needed.
- **An interface written tomorrow** needs the tool run once, and is shown.
- **HTTP, a command line and MCP need the same description** (`line-things`). There should be one: a Value is what JSON is made of, Asked is the schema, and in a page `call` goes over HTTP. So the
  code of the program is the same there.

## Who hands things over

`lua/everything/start.lua` is the only file that has the computer, and the only one that knows impls. It makes them, puts the `_watched` wrapper around each, describes it, and hands the program:

| | |
|---|---|
| `things` | a list of names and Values: what the start page shows |
| `sources` | those of them that can be searched, as `finding.all` takes them |
| `ways` | how things can be shown, below |
| `own` | our Collection (`collections.in_store`), for what is pasted |

At first there is only `own`, the log, and **what opens more**: a table with a function `open`, for instance one that takes a path and tells a Folder. It's described like all else, so its form
comes by itself, and what it tells is put on the start page. So nobody gets a folder or a mailbox that the person hasn't named. Another impl is one more entry in `start.lua`.

## Showing it

**The plain way** takes any Value: fields as text, records and lists in them to be opened, a list as a table with the fields as columns, functions as buttons. Numbers are written by the unit in their name
(`_bytes`, `_unix_seconds`), which is the convention everywhere here.

- A function that is ReadOnly, takes nothing and tells a list in parts is called at once, so a folder shows its files. A follower that is ReadOnly runs as long as its thing is shown. Everything
  else waits until it's pressed, as it can be large or do something. Without a mark nothing is called by itself.
- After a change made here, what is seen from the same entry of the start page is asked again, in all windows. The same when a follower hears something.

**A better way** is an interface, and `start.lua` has the list of them:

    Way = { name, can_show(value, told Boolean) -> Running, show(value, around) -> View }

- A way for pictures requires `files.file`, takes the File out with `File_from`, reads how it begins, and says whether it can. The program only sees Ways. [T]
- The first that can is taken, the plain one is last and always can. All that can are in a menu, and the choice is kept for each type.
- `around` is what every view gets: the person, `ui.kept`, the time, and `room`: all of it, or a line in a table. So a File can be a small picture in a list.
- A View is a part of a page and not a page: a `things.Thing`, with its pictures and documents, its menu, and `close`. The views in `lua/loose` become this, and documents (`pages`) and terminals are Ways, too.

## Doing something with it

- **Buttons** for its own functions. The same goes for functions of what is on the start page that take such a thing, with it already filled in: a printer there puts "print" on a File.
- **What it takes** is a form in a dialog, made from Asked: field, check, choice, "add another". A secret is a password field and is never kept. A thing is chosen by the same search, with only what fits, or by pasting it. Where content
  is asked for, a File will do.
- **While it runs** there's its progress and Stop. The other things go on.
- **What became of it:** `done` shows the Value, with losses beside it. `failed` says why. `not now` says why, with "Again". `unclear` says that nobody knows, and "Again" asks first. `stopped` says so.
- **Destructive** asks first, as nobody can know before whether it can be taken back.

## Pasting

`loose.taking` already picks the best of what is offered: a path, bytes or a text. If no text field has the focus, it goes to `own.add_file({ content, properties })`: its name, the type that the other program
said, and when. What comes back is a File, and the window shows it. What it is isn't stored: a Way finds out by its content. The bytes of a path are copied, so the program keeps no right to
the disk. `loose.holding`, `finding`, `telling` and `loose` itself aren't needed then. `handing` stays, for copying out.

## Windows

One process. Starting it again opens another window (`only_one`). All windows have the same `things`, log and `own`. Each has its way back and forward, as a browser has, a field to search with, and `kept:under(window)`.
Anything can be opened here or in a new window. Searching is `finding.all` over the sources; they are of different types, and `finding.changed(source, described.Mail)` makes them one. [T]

## The log, and undo

**The log is a thing:** `list_entries`, `follow_entries`. It's what the watchers are told, from all wrappers: which function, on what, with what, and the Result. The things in an entry can be opened, as they are rights. Calls
that only read are left out once they have ended.

**Undo is an ordinary function that a change gives along:**

    Done(T) = { is = "done", value = T, take_back = Optional(Function({ Told(Nothing) }, { Running })) }

- Only the impl knows how: `rename` renames back, our store has its own undo, a mailbox moves back. Where there is none, it can't be taken back, and the log says that.
- It fails if somebody has changed the thing since, as `replace` does. If what it tells has a `take_back`, that is redo.
- Each entry of the log has it, in any order. Ctrl+Z takes the last one that a person did in this window, and the button names it.
- It's one optional field in `lua/results.lua`. With it, the whole repository still passes the checker. [T] Then `lua/watching.lua` has to pass it on, and each impl gets it when it's needed.
- *Not chosen:* a table of opposites for each interface. It would know what only the impl knows, and what a file said before is gone by then.

What it doesn't do: the functions are gone when the program ends, so only what our store holds can be taken back after that.

## What is written

`lua/described.lua` and the tool; `lua/everything/`: `start`, `window`, `plain` (the plain way), `form`, `log`, `pasting`; `bin/everything`. In this order, each to be opened: things and the plain way; functions and forms; pasting
and search; the log and undo; more ways. If a file needs the name of an interface, other than `start` and the ways, the design is wrong.

## What stands in the way

**In the interfaces**

1. *The marks aren't there yet* (`line-things`). Without ReadOnly every folder begins with a button "list".
2. *Nothing says which one it is in a list* (`Key`, the same). Without it, what is chosen is lost when a list is asked again.
3. *Coming back to a thing after a new start* is designed twice: `Kind` in `lua/marks/mark.lua` and the address in `line-things`. The program needs one, for windows, the start page and a log that stays.
4. *A File says nothing of what it's called,* and its properties take a call of their own for each. A list of found files is sizes and dates until a Way for a line asks.
5. *A Folder can't be searched,* only listed. So a disk isn't in the search yet.
6. *A wrapper leaves content out,* and with it the way back to a thing that has content in its fields, such as a Mail. Its entry in the log can be read, but not opened.
7. *What the tool can't read* has no description: converters and tables, as with their wrappers.

**In `lua/ui`**

1. A window's title is fixed when it's opened.
2. A page has one sheet of looks, one `pictures` and one `documents`. Parts from different Ways need theirs put together, under names of their own.
3. Only a table that is the `main` fills the window; any other is at most 20 lines high, unless its rule says more. A thing with two lists needs more than that.
4. A page in a browser takes nothing that is pasted, except into a field.

## What depends on the user

Until they say, it does what stands first.

1. **What is there at the first start?** Nothing but what they open. Or their home folder?
2. **A file that is pasted or dropped:** a copy of it, or the file itself, so that changing it changes that one? The second needs a lasting right to it.
3. **Does pasting show it here,** or in a window of its own, as `lua/loose` did?
4. **What does Ctrl+Z take back:** the last thing done in this window, or anywhere? They said "depends on intent, ideally should be obvious what is being undone".
5. **How long does the log stay,** and what is in it? Until the program ends, without content and without what was only read. Does undo have to work after a new start?
6. **Passwords:** asked for again after each start. Or kept, and where: in the desktop's keyring?
7. **What does opening something do:** go there in this window, or open another?
8. **What asks first?** Only what is marked Destructive.
9. **`lua/loose`, `bin/loose`, `examples/` and `lua/example`:** may they be deleted once this does what they did?

How it looks and feels comes after that, on the first version.
