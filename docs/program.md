# The program

What the user has settled is in everything.md. The rest here is concluded by an LLM. **Built:** any thing in the plain way, functions and forms, windows, and all of it as it was after a new start. *Designed, not built:* better ways,
search, pasting, the log and undo. **[T]** is tried: a sketch of it passes the checker; it wasn't run.

**A window shows one thing: what it says, and what one can do with it.** What comes out of that is a thing again. The start page, the log and what was pasted are things
like any other, so there are no screens to build for them. The program knows no interface.

## Any thing, in one form

It's the form that things have over a line (interfaces.md): the JSON of `folder_carried.lua`. A value is copied; a thing is its address (`at`), what can be called there now (`can`) and its fields. What a function takes, gives and
is marked with is data in `folder_types.lua`, a module of its own, as a page doesn't need it. The same tool writes both, so an interface written tomorrow needs the tool run once, and is shown.

`lua/web/reaching.lua` finds what an address leads to and calls it. The window has only that (`lua/everything/reach.lua`), so it would show things of another computer in the same way.

- **The window never has the real thing,** only an address. That's also how it's found again after a new start: a window is a list of addresses.
- **A way without its hash means what is there by then;** with it, exactly what was seen. Pages are kept without, and something is only done to what was seen, so a file that somebody has changed since isn't removed.
- **What nothing tells from others beside it** (no `Key`) can't be found again after a new start. The window says so.

## Who hands things over

`lua/everything/start.lua` is the only file that has the computer, and the only one that knows impls. What is there from the start is its table `begins`: a name, and the `_carried` that writes it. There is one entry, **what opens more**
(`everything.opener`): a table with a function `open_folder` that takes a path and tells a Folder. Its form comes by itself, like all others, and what it tells is put on the start page. So nobody gets a folder that the person hasn't
named. Another impl is one more function there, or one more entry.

What is open is in `$XDG_STATE_HOME/everything/open.json`: what was opened, and for each window its pages, what is chosen, where it was scrolled to and half-typed text. Passwords aren't. It's written half a second after a change.

## Showing it

**The plain way** takes any Value: fields as text, records and lists in them to be opened, a list as a table with the fields as columns, functions as buttons. Numbers are written by the unit in their name
(`_bytes`, `_unix_seconds`), which is the convention everywhere here.

- A function that is ReadOnly, takes nothing and tells a list in parts is called at once, so a folder shows its files. A follower that is ReadOnly runs as long as its thing is shown. Everything
  else waits until it's pressed, as it can be large or do something. Without a mark nothing is called by itself.
- After a change made here, what is seen from the same entry of the start page is asked again, in all windows. When a follower hears something, its own window asks again.

**A better way** is an interface, and `start.lua` has the list of them:

    Way = { name, can_show(value, told Boolean) -> Running, show(value, around) -> View }

- A way for pictures requires `files.file_carried`, makes a File from the address with it, reads how it begins, and says whether it can. The program only sees Ways.
- The first that can is taken, the plain one is last and always can. All that can are in a menu, and the choice is kept for each type.
- `around` is what every view gets: the person, `ui.kept`, the time, and `room`: all of it, or a line in a table. So a File can be a small picture in a list.
- A View is a part of a page and not a page: a `things.Thing`, with its pictures and documents, its menu, and `close`. The views in `lua/loose` become this, and documents (`pages`) and terminals are Ways, too.

## Doing something with it

- **Buttons** for its own functions. The same goes for functions of what is on the start page that take such a thing, with it already filled in: a printer there puts "print" on a File.
- **What it takes** is a form in a dialog, made from Asked: field, check, choice, "add another". A secret is a password field and is never kept. A thing is chosen by the same search, with only what fits, or by pasting it. Where content
  is asked for, a File will do.
- **While it runs** there's its progress and Stop. The other things go on.
- **What became of it:** `done` shows the Value, with losses beside it. `failed` says why. `not now` says why, with "Again". `unclear` says that nobody knows, and "Again" asks first. `stopped` says so.
- **Destructive** asks first, as nobody can know before whether it can be taken back. With several things chosen it asks once, and names them.
- *Not built:* functions of other things that take such a thing, content out of a File, and choosing among more than what is open or on the start page.

## Pasting

`loose.taking` already picks the best of what is offered: a path, bytes or a text. If no text field has the focus, it goes to `own.add_file({ content, properties })`: its name, the type that the other program
said, and when. What comes back is a File, and the window shows it. What it is isn't stored: a Way finds out by its content. The bytes of a path are copied, so the program keeps no right to
the disk. `loose.holding`, `finding`, `telling` and `loose` itself aren't needed then. `handing` stays, for copying out.

## Windows

One process. Starting it again opens another window (`only_one`). All windows have the same `things`, log and `own`. Each has its way back and forward, as a browser has, a field to search with, and `kept:under(window)`.
Anything can be opened here or in a new window. Searching is `finding.all` over the sources; they are of different types, and `finding.changed` makes them one, by what `_carried` writes of each. [T]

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

`lua/web/described.lua` and the tool; `lua/everything/`: `start`, `program` (all windows), `window` (one, in the plain way), `listed`, `form`, `places`, `look`; `bin/everything`. In this order, each to be opened: things and the plain way; functions and forms; pasting
and search; the log and undo; more ways. If a file needs the name of an interface, other than `start` and the ways, the design is wrong.

## What stands in the way

**In the interfaces**

1. *Marks find a thing in a way of their own:* `Kind` in `lua/marks/mark.lua`. The program uses addresses. For marks to do so, too, a mark would keep the address in place of what `Kind` writes, and `find` would be `Reached:find`.
2. *A File says nothing of what it's called,* and its properties take a call of their own for each. A list of found files is sizes and dates until a Way for a line asks.
3. *A Folder can't be searched,* only listed. So a disk isn't in the search yet.
4. *A wrapper leaves content out,* and with it the way back to a thing that has content in its fields, such as a Mail. Its entry in the log can be read, but not opened.
5. *What the tool can't read* has no description: converters and tables, as with their wrappers.

**In `lua/ui`**

1. A page has one sheet of looks, one `pictures` and one `documents`. Parts from different Ways need theirs put together, under names of their own.
2. Only a table that is the `main` fills the window; any other is at most 20 lines high, unless its rule says more. A thing with two lists needs more than that.
3. A page in a browser takes nothing that is pasted, except into a field.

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
