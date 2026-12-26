# The program

What the user has settled is in everything.md. The rest here is concluded by an LLM. **Built:** pictures, texts and folders as windows, what can be done with them, finding, pasting, undo in each window, and all of it as it was after
a new start. *Designed, not built:* all other things, the log. **[T]** is tried: a sketch of it passes the checker; it wasn't run.

**A window is one thing.** There is nothing around it, and when nothing is open, nothing is there. Finding is called up by a key, over whatever is there, and goes away again.

## Any thing, in one form

It's the form that things have over a line (interfaces.md): the JSON of `folder_carried.lua`. A value is copied; a thing is its address (`at`), what can be called there now (`can`) and its fields. What a function takes, gives and
is marked with is data in `folder_types.lua`, a module of its own, as a page doesn't need it. The same tool writes both, so an interface written tomorrow needs the tool run once, and is shown.

`lua/web/reaching.lua` finds what an address leads to and calls it. The window has only that (`lua/everything/reach.lua`), so it would show things of another computer in the same way.

- **The window never has the real thing,** only an address. That's also how it's found again after a new start: a window is a list of addresses.
- **A way without its hash means what is there by then;** with it, exactly what was seen. Pages are kept without, and something is only done to what was seen, so a file that somebody has changed since isn't removed.
- **What nothing tells from others beside it** (no `Key`) can't be found again after a new start. The window says so.

## Who hands things over

`lua/everything/start.lua` is the only file that has the computer, and the only one that knows impls. What is there from the start is its table `begins`: a name, and the `_carried` that writes it. There is one entry, **what opens more**
(`everything.opener`): a table with a function `open_folder` that takes a path and tells a Folder. Its form comes by itself, like all others. So nobody gets a folder that the person hasn't
named. Another impl is one more function there, or one more entry.

What is open is in `$XDG_STATE_HOME/everything/open.json`: for each window its thing, what is chosen, where it was scrolled to, how large it is and what can be undone; what was open before; and how often what was used. Passwords aren't. It's
written a second after a change, and at once when something was done. A file that can't be read is left as it is, and `open.new.json` is used.

**`bin/everything PATH...`** opens files and folders in the instance that runs already, or starts with them (`asked.lua`). Every start writes what it wants opened into `asked/` in the state folder before it looks whether there is an instance,
then `only_one` calls that up, and it takes what is there. So `only_one`, which each system has its own of, carries no content, nothing gets lost when several are started at once, and other users can only call up finding. The token of the desktop that lets
a window come to the front (`XDG_ACTIVATION_TOKEN`) goes along.

**What is typed** is beside it, in one file for each text (`journal.lua`, `written.lua`): how it was when typing began, then a line for each step. A step is added when the next one begins or after a pause of a second, so typing never writes all of it
again. If the program is killed, the last word can be missing, and after a power cut also what the disk hadn't stored yet, as nothing waits for the disk.

**A file is only written by "Save".** Closing and "Quit" ask nothing: what isn't in the file yet is kept, is there again when the thing is opened, is said under its name, and can be given up. It's forgotten after 60 days, except if something in it
isn't in the file. A file that something else has changed isn't written over: the window says so and offers both. A picture's old content goes to the trash first.

## How a thing is shown

**A Way** (`everything/way.lua`) shows one kind of thing: a text as its text, a picture as the picture, a folder as the things in it, each as it looks itself. `start.lua` has the list; the first that can show it does. A Way says what only
it can do (`actions`), what of it can be changed while it's edited (`tools`), and which things are in it (`things`). It names no key, no movement, no menu and nothing around it. What no Way knows shows its name.

**What a person can do is one kind of action,** `{ id, needs, run }`, for everything that calls it (`lua/actions`, after ~/git/interact, packages/actions). Those of a thing come from the functions of its interface: what a function takes is what
the action needs (`everything/doing.lua`). What is still missing is asked for by how it was called: after a stroke the next folder that is pressed, after the palette by a picker, an area on the picture itself.

**All of these only present actions,** and can be exchanged without a thing, a Way or an action knowing it:

- the marking menu (`ui/marking.lua`): the right button. Clicked, it's open around the pointer; pressed and stroked, it's done without waiting. Which action is in which direction follows from use, seldom changes, and is set by
  pulling an entry elsewhere (`actions/slots.lua`)
- the palette (`ui/palette.lua`, `everything/finder.lua`): it's also the finding field
- what stands beside a thing (`ui/beside.lua`): what is grabbed directly, and the name. It comes with the pointer, can lie outside the window, and stays while the pointer is on its way there (WCAG 1.4.13)
- **what is around a thing** (`everything/around.lua`): a function that gets the page and the actions, and gives the page with what is around it. A toolbar, a menu bar, tabs or a way back is one more function there, and its name in
  `shipped.around`. Now it's nothing. A way back would also need the window to go to another thing; now a window has one

**What ships is data, in `everything/shipped.lua`:** what actions are called, which keys and movements call them, where they are in the menu, what is around. What a person has changed is kept beside it and lies over it; there's no page to change keys
with yet, only `keys` in the file with what is open.

Where it differs from ~/git/interact:

- An action tells by a callback when it's over, and what is missing comes by one, as there are no promises here. What is pending is one object with `cancel` (`actions/pending.lua`).
- The menu shows only to who hesitates (a third of a second), or who clicks. It and the controls are popups, as they can reach beyond the window.
- Bindings have no releases, holds, sequences or gamepads yet, as nothing needs them.
- What typing finds isn't ranked by use, only what can be done is.

## How it looks

**The look is data** (`everything/look.lua`): `shipped.look`, and over it the person's file, `$XDG_CONFIG_HOME/everything/look.json`. Nothing that draws has a color of its own; it asks the look while drawing, so all windows follow at once,
also when another program writes the file. The file is made only when the person changes something. What can't be used in it is named in a window, and the rest counts; the program changes only what it means to, so that stays. If it isn't JSON at all, what held before stays. A link to a file that can't be written, as Home Manager makes them, is said to be one. What is changed here is written after a pause (documents.md, "Settings").

    {
      "as": "dark",
      "all": { "opacity": 0.6, "round": 0, "colors": { "accent": "#c04a00" } },
      "types": { "picture": { "behind": "checkerboard" } }
    }

All fields are in the header of `look.lua`. Without `as` it's dark or light as the desktop is (org.freedesktop.portal.Settings). Actions change it, too, with undo: "More see-through", "Dark colors", "A checkerboard behind the picture", "Let all of this kind look like this one".

- **See-through is what lies behind letters and pictures,** never they themselves, and it goes down to 0: nothing is behind them then. What a person sets is what they get; nothing corrects it. One number holds for windows, finding and
  menus, and each can have its own. "Fully see-through" goes there at once. `blur` is a value of its own.
- **Letters with little behind them** get an edge of the opposite color. `everything/seen.lua` computes whether a letter could still be read over black or white without it (`contrast`, as WCAG 2 measures it). `outline` says how strong it
  is, and 0 is none. What is chosen, the ring and the caret have it too.
- **What is empty in a picture** isn't there for the pointer, touch or drops either, if nothing is set to be behind it: they go to what lies behind the window (`picture/solid.lua`, some pixels around what is there count as well). While
  the controls are there, the window's edges can be had. While it's cropped, all of it counts. A folder or a text takes clicks everywhere, however see-through it is.
- **How round** is one number, `round`, as a multiple of what ships; what lies inside is less round than what is around it. A picture with transparent pixels keeps its own shape.
- **Corners of a window** are the program's own only if the desktop leaves the decoration to it (xdg-decoration), and the window touches nothing. Hyprland answers that it decorates, rounds by itself, and gets square windows. No edge is drawn there either.
- **Hyprland** gets more than Wayland has words for, over its own socket (`wayland/hyprland.lua`), only about windows of this program, and its settings stay as they are. Tried with 0.57.2 and 0.49. It only lets a window be moved by a press
  on the window itself, and nothing outside of it but popups gets the pointer, so the name beside it moves it over the socket. It says of every window that it's maximized, which isn't believed. A picture with a shape of its own has no border,
  and one keeps its proportions also when Hyprland's own keys resize it. It ignores where a window takes the pointer, so a window has the property `no_focus` while the pointer is on an empty place of it.
- **What is chosen and what has the keys** are told apart: the ring shows only once a key was used, as `:focus-visible` does. What an action has just brought about is chosen, and scrolled to.

## Putting something somewhere

Things go through the clipboard or by the hand (`everything/handed.lua`): in the program as themselves, to other programs as files. "Take" and "put" move, "copy" and "put" copy, pulling moves. Into a folder it goes there. Nowhere in particular it goes
into `$XDG_DATA_HOME/everything/things` and is there as a window. From other programs it's always a copy.

Nothing is written over: a name that is taken gets a number, and the system's own call makes sure of it. A file whose rights say it's only for reading isn't replaced. What is removed goes to the trash of the desktop (`files/trash.lua`: freedesktop.org's on Linux, the Recycle Bin on Windows).

## Windows

One process. "Quit" ends it, and the next start has the same windows, the last used one in front. Where they are is up to the desktop: it's asked to remember it (xdg-session-management), and few do. Starting it again calls up finding (`only_one`), so a key of the desktop can be bound to that. Finding goes through all folders that were open, by names and by what is written in texts; there is no index.

Each window has its own undo, also after a new start, and says what was undone. What can't be undone says why, stays the next one, and can be given up. What a thing remembers by itself, as a text does, comes first.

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

`lua/web/described.lua` and the tool; `lua/actions/`; `lua/ui/`: `bindings`, `marking`, `near`, `beside`, `palette`; `lua/everything/`: `start`, `program` (all windows), `thing_window` (one), `desktop_presentation` (how it's drawn), `finder`, `doing`, `ways/`, `shipped`, `seen`;
`bin/everything`. If a file needs the name of an interface, other than `start`, the ways, and what puts things into folders, the design is wrong.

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
3. **What does "Move to trash" do to a window** of what is in the trash by then? It stays, so that it can be undone there.
4. **What does Ctrl+Z take back:** the last thing done in this window, or anywhere? Now it's this window. They said "depends on intent, ideally should be obvious what is being undone".
5. **How long does the log stay,** and what is in it? Until the program ends, without content and without what was only read.
6. **Passwords:** asked for again after each start. Or kept, and where: in the desktop's keyring?
7. **What asks first?** Nothing now, as all of it can be undone.
8. **`lua/loose`, `bin/loose`, `examples/` and `lua/example`:** may they be deleted once this does what they did?

How it looks and feels comes after that, on the first version.
