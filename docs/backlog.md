# Backlog

What is in progress, what comes next and what waits for an answer, as of December 29, 2026. What the user has decided is in
settled.md; the choices here that aren't marked as the user's were made by the assistant. "Report" names the transcript
of the agent whose last message holds the design or findings, in the `subagents/` folder of the session.

## Dependency injection, interfaces and capabilities

What is decided is in settled.md, "Safety and privacy". The notifications are the first part that is built this way (`lua/pdog/startup/notifications.lua`).

1. **`require` only finds interfaces and helper modules.** Only the composition root gets the function that loads implementations. That function isn't
   built. The checker already reports each `require` of an implementation outside of the composition root (types.md, "Our conventions"). 690 files load 1,631 of them
   (`data/conventions/loaded_implementations.txt`). It doesn't find those of the types in `data/conventions/undeclared_interfaces.txt`: interfaces as code can't have type parameters, or
   methods that take `self`. A test puts its own objects together, so it can load implementations.
   `annotated_lua/serving_editor.lua` and `annotated_lua/workers_apart.lua` load `linux/sockets.lua`, which implements `linux/socket_event_loop.lua`, and have to be handed the event loop instead.
   `pdog/start.lua` adds the constructor of the event loop for every program started with `start=`, until those programs pass it themselves. The start files of helper processes still load other implementations.
2. **Files can't exchange anything through a module that they both load.** That takes `Mutable` being checked (docs/types.md, "Readonly"), and a rule that
   a helper module has no state that changes after loading. At most 155 files break the second, by a text search.
3. **The checker reports a function behind a revocable proxy whose declared results don't allow `nil` and the failure for revoked access.**
4. **Logging calls,** where the composition root wraps the constructors. An interface has to be able to say which of its functions aren't logged, such as those for audio samples.
   `folders/file_call_filter.lua` finds the calls that are about a file, and gets none until then.
5. **Everything else is rebuilt this way, one area at a time:** its interfaces are redesigned with what the best programs of that area can do in mind, get names that are clear
   by themselves, and return their answers instead of taking callbacks. Its constructors become ordinary functions. The declarations of January 2 only changed the form of the interfaces.

## In progress

Each on a branch of its own, from `together`.

| Work | Then |
|---|---|
| Branch `file-views`: views that show a file get the real `File` instead of an address (reports a51a1252d56233cb4, ab3cd017a151fe59f). Finished, not merged: a good part of it only exists because a `File` is another one after each save | wait for the design of `File` |

These come before everything below, as annotating and formatting now would write types next to thousands of addresses that go:

1. The trash hands out the trashed item itself, and Undo keeps that instead of a name (steps 1 and 2 of that report).
   Until then, Undo of a move or rename still takes another existing file that was put at that name (docs/program.md).
2. **The image viewer on an interface,** as a trial on a branch of its own: a photo, an SVG and a shader. The rest of this item is the
   assistant's sketch. `ImageField`: draws an area of itself into a target, which can be on the graphics card; may have bounds; an
   animated one is asked for a moment. The viewer knows nothing about files, paths or the next item. Functions make an `ImageField` from
   a file's content, an SVG or a shader. The window steps to the next item and picks the view. Open: how an image says "not there yet";
   what "actual size" is without pixels; a shader that never ends can freeze the desktop.
   The trial is on the branch `image-fields` (report a2c8b18b500683443), not merged: one interface held for all three, and stepping works.
   Before the real viewer is built on it: a turned picture takes 53 to 341 ms a frame, as the edges of turned shapes are worked out
   on the processor; "not there yet", "nothing here" and "reading failed" look the same; the app has no GLSL compiler; `w` and `h`.
3. **The text editor the same way,** as the first view that also changes what it shows. Then the other views in `lua/pdog/ways/`.
4. **`File` designed anew.** The assistant's judgment, which the user hasn't ruled on: the file is one reference that stays the same
   through every save, and its content at one moment is something else, which never changes and can only be read. The four functions
   for properties leave it, and metadata is kept in one place for everything, never in extended attributes. Look for where the app
   writes those today. Attributes that other programs wrote can still be read.
5. `Thing` and `Reach` are replaced by real interfaces (steps 3 to 8 of report a51a1252d56233cb4, to be compared with 2 to 4 first).

## Consistency

"pretty important" (the user, December 29), so it goes beside the list above and not after it. The order is the assistant's.

1. **Every type name and every member name is declared once,** in plain records too. The check is built (types.md, "Our conventions"); what
   broke it before is in `data/conventions/repeated_types.txt` and `data/conventions/repeated_members.txt`. Several types have the same field if `extends` says so.
   Open: how the cases of a `OneOf` share the field that tells them apart, and how types share a field that is optional or narrower in
   one of them. Until then, new code that needs this adds to the list. Names from outside, such as the browser's, are only used where we
   talk to it.
2. **Types that are declared more than once:** 729 of 2,081 names (report ad2d62fd697a65ca7). 98 groups are surely one thing, such as 28
   rectangles, and become one before `File` is designed. `Options` alone is declared 528 times.
3. **Rules of form as data:** a form that is refused, what is written instead, and nothing about either in the program. "forbidding
   inconsistency in general": the name of the module's table and whether there is one, `local function` or another way, several names
   assigned at once, the case and construction of names. A rewrite that can't be shown to change nothing is reported, not written.
4. **`error` goes** ("forbidden"), about 1,000 places: failures are results.
5. **What is written twice,** functions as well as types, found by comparing their trees; and forms that are rare beside a common one,
   which nobody has a rule for yet. Both are proposed to a person.
6. **Where our conventions are.** The style, the rules of form and names, and `lua/pdog/conventions.lua` belong together in a place whose
   name says that they are ours and what each is. The parts that apply them know nothing about ours.
7. The formatter: named items of a table that doesn't fit get a line each, and only plain lists are filled (the assistant's choice, "up
   to u"). Working out a style from existing code, with conditions "depending on whether 'exceptions' can be grouped", isn't built.

Formatting the repository waits for 3 and 4, as they change the layout again.

## Next, in this order

From December 30. Quotes are the user's, the rest is the assistant's.

1. **The cleanup of names, comments, docs and interface texts,** in all folders, before anything else is built. First the names used across folders, then the folders in parallel.
2. **Holes in the type checking,** as everything else relies on it.
   - A function that other files get has a declared type. What the checker infers from a body, such as `{ stop = Function({}, {}) }`, is "not a type". On December 30, 14 functions returned that where an `Operation` with `cancel` was meant, without an error.
     The check is built (docs/types.md, "Our conventions"). 1,462 functions broke it on December 31: `data/conventions/undeclared_functions.txt`. They get their types folder by folder, which shortens the list.
     A function that is written where it's handed over is "fully contextually typed" and needs nothing. A separate one has its signature and says what it is, as in `is(title_comes_before, SongOrder)`; that its signature fits isn't enough.
   - Names in files without types are compared with the types they are used on (docs/types.md, "Files without types"). Not yet in the 13 tests that `unchecked_names` in `lua/pdog/conventions.lua` lists as not gone through, and in the checker's own files.
   - The methods of a resource are found by their names as text (`remote_methods.cancel` in `lua/web/resource_server.lua`), so an old one isn't noticed.
   - Edge cases for Lua's own functions are written by hand (below).
3. **Screenshots open immediately.** "the take a screenshot action is way too slow": today the app encodes a PNG in Lua before the window opens, and is blocked meanwhile.
   - The window shows the captured pixels from shared memory. Several screens are combined in shared memory too. Another process reads it and stores the unsaved screenshot as QOI, so it survives a restart. The raw pixels would take 33 MB for 3840×2160: "too big".
   - PNG only when it's saved, pasted or dragged out: "shouldnt we encode only at the end", "png is too slow". With a faster encoder: rows as differences to the row above, matches only with the previous pixel, one Huffman table.
   - Standard QOI. A marker for groups of incompressible pixels made strong noise smaller (25 instead of 31 to 33 MB) and nothing else: "idk if it's worth violating spec".
   - Measured with encoders written in Lua, one core, at 3840×2160. App windows: PNG today 0.91 s, fast PNG 0.35 s, QOI 0.06 s. A photo: 4.66 s, 1.42 s, 0.15 s. Sizes are similar, except for strong noise. They aren't in the repository.
4. **An icon for Edit:** a pencil.
5. **The rest of the type checking,** "also pretty critical". The order is the assistant's.
   - **Subtyping instead of `OneOf` in our own code:** `Shape`, with `extends(Circle, Shape)` and `extends(Rectangle, Shape)`, and "exhaustiveness for subtyping": an error where a case is forgotten. The error comes first, then our code is changed. It doesn't wait longer because of "context poisoning": whoever reads our code writes more of it.
     Enums are the same without data, and never strings ("eww strings"): `Left`, `Right` and `Center` are each a `TextAlignment`, a value declared once and referred to. Text is only used where something leaves the program, such as in a saved file, and is converted there.
     In the way: such a value is an empty table, and the checker lets any `{}` pass as one. Most `OneOf`s in our code are enums.
     "closed sets ever being right should be rare": code asks the value, such as an alignment for the position of the text, instead of listing the cases. Then a subtype that an extension adds needs no change in our code.
     A lint of ours, not the type checker, refuses code that lists the cases of a type, unless the type is in "a comprehensive list" for our code. The assistant's: the list is the only place where a type is said to be closed, with the reason why it can never grow.
     So `OneOf` isn't replaced one to one. A tool can find the places that list cases; what they ask instead is thought through for each type.
   - **One refactoring tool:** "Working with code" below. It comes first now, before 2.
   - **Types for the files that aren't checked:** 355 on December 29, of the checker, the tests and the tools. Refactoring gets stuck in them.
   - **Newtypes, errors as types, and `Mutable`,** as things and properties are built from them.
   - **Linear types,** after `Mutable`: used at most once, for a table that is filled and then put somewhere, which can also become immutable that way; and exactly once, for what has to be closed. See "What can't change, and who owns a value".
   - **Checking names:** "The vocabulary is enforced" in "Working with code".
6. **Things and their properties,** the foundation that the UI stands on. The assistant's place for it ("up to u"): the UI shows things and views of them, so built before this it would have to be built again.
   - Code gets the thing, not its path or a typed name ("Older steps, from December 28").
   - Properties are statically typed, the same for every kind of thing, and a value can be a thing. Metadata on our own code is no different.
   - Views, searches and filters are one thing. These two are described under "Notes", but aren't about notes only.
   - It needs a design first, which begins with how the code does each of these today.
7. **The UI is Lua that can be changed on the screen,** and automations: below.

**Vector instructions** don't depend on any of these and can be done at the same time as anything after the cleanup: "wouldn't be super low priority". See "Vectors" below.


## Working with code

From December 28 to January 2. Quotes are the user's, the rest is the assistant's. It comes before the rebuild on interfaces and abilities goes on, as a
rebuild made by hand pays for every place instead of every decision: "why the hell are refactors expensive".

It is a part of the app, for any project and language, and the same in the editor, on the command line and for an agent: "pdog is meant to be everything", "why do
you always assume external". Lua comes first, as the checker knows its types. What `normalize` does belongs here; it is "prior art".

**What somebody does,** "this is a fucking ux design task":

- **Look around.** A project shows the few parts that it's made of, what each is for and how they are connected, and each part shows the same of itself. Nobody has to know a name
  first. An agent gets the top of it without asking.
- **Find,** by what it should do, by name, by type ("Searching functions by type") or by pointing at it on the screen. Aliases are part of the first version ("aliases when..."). "Nothing found" says what was looked for.
- **See one piece** with what it's for, what it uses and who uses it, without the file around it. Of 500 uses it shows how many and a few.
- **Make something new,** starting with what goes in and what comes out, not with a file. Similar things that exist are shown. It runs from the start with what it's handed, and can stay a sketch.
- **Change** it where it's shown. What no longer fits because of the change is shown by itself, apart from what was broken before.
- **Change every place at once,** below.
- **Remove** it: what still needs it, and what nobody needs afterward.
- Rare questions need one general way to ask that can be combined, not a command for each: what something can get at through everything below it, who implements an interface, who changes a field
  and who reads it, what is there twice. An answer says where it can be incomplete, such as with fields read from raw JSON.

**Changing every place at once.** "One refactoring tool" that finds places by what they mean: "ideally eventually this would be THE control surface for semantic refactors".

- A change is data: a pattern with holes, a condition, and what to write instead. Nothing about a single change is built into the program: "hard coding is forbidden".
- Built: `lua/annotated_lua/change.lua`, for Lua (docs/changing_code.md). Conditions ask about types and about what a name refers to. No rule of form is in force yet.
  A change can hand something down through all callers, up to where it is, and what nobody needs afterward goes ("Handing something down" there).
- Missing: renaming locals, moving files and `Mutable` on the same base instead of a program each; moving code to another file.
- First it shows what it would change, and lists what it can't decide. Then the checker runs over the result. All files are saved in one step, or none.
- It's kept with what was asked for, such as "rename `Told` to `Callback`", so that it can be undone, tried differently and compared.
- It gets stuck in files without types, so those get types along with it ("Older steps, from December 29", 3).

**The vocabulary is enforced:** "dies. needs to be enforced".

- A word is defined before a name uses it: "dont names have to be defined first". One entry for each word, with its meaning and its aliases. Search, the name check and the page for people are made from the same entries.
- A name with an undefined word is an error, and so is one with an alias: if "delete" is an alias of "remove", `delete_file` is refused.
- It holds for each piece once that is rebuilt, without a list of exceptions. Names from C, protocols and formats are known by where they are declared.
- What the terms in docs/vocabulary.md replaced aren't all aliases; each is looked at once.

**So that it's used:** the text that an agent of this project reads before each step says that the commands exist ("they have to FUCKING KNOW ABOUT THE TOOL"). It lies outside of the repository.

**To keep in mind:** 73 of 133 test files ran again after one changed file on January 2, in 73 seconds, as many start the whole app and so depend on all of its code.

## Older steps, from December 29

What isn't finished here has no place in the order above yet, unless a step there names it.

From December 29, the assistant's order: the few causes of most `Mutable`; then 3 below, only the move; then 1, also for what was moved; then readonly,
immutable with lists, and what has to be closed ("What can't change, and who owns a value"); then the callbacks. The move comes before readonly, so that
all code is gone through once. 2 waits for the rules of form ("Consistency").

1. **Write inferred annotations in** (report ab25e3cc5f6427ef5), once the checker's branch is merged. Candidates: the types of
   the file and of the modules it requires directly. Calls count within the file. If a type and its declared parent both fit,
   a person is asked. Every parameter and return type gets written, locals don't; the report's design writes only where the
   checker demands one, which is too narrow. Look at what it writes for the 21,900 places it wasn't tried on, generic
   functions above all, before applying it. List every annotation it writes. Where a written one no longer fits: an ordinary
   error, and a comment in `lua/annotated_lua/walk.lua` that rewriting is to be built only once it is needed.
2. **Format the repository** in one commit with nothing else in it, once the branches above are merged, then list it in
   `.git-blame-ignore-revs` in a second commit.
3. **The checker, the tools and the tests are part of the app,** in `lua/`. They lie there, and `lua/pdog/start.lua start=MODULE` starts the checker, the page's
   program, the language server and ssh's question. It loads only what it's asked to start, so that something broken takes nothing else down. Still to do: the tools
   and tests get what they may read, write and start handed instead of taking it, and are started the same way; then types for them.
   - **Types for them:** the files that have some are in `typed_places` of `lua/pdog/conventions.lua`; 355 have none yet: 148 of the checker, 160 of the tests and 47 tools. `syntax.lua` declares
     the nodes of a tree. What the tests are handed has one type, `Support` in `lua/pdog_tests/handed.lua`. `write_types.lua` doesn't help with the rest: what is missing are types that nobody declared.
     - **Reading a node by a computed name:** `node[field]`, with the names from `syntax.children`, is in `declared.lua`, `filled.lua`, `flat.lua`, `naming.lua`, `parse.lua`, `parser.lua`, `scan.lua`,
       `still_true.lua` and `uses.lua`. It has no type, and allowing it would be unsound, as a value of a declared type can have further fields (`extends`). To decide: how these get at the children.
     - **The type objects of `types.lua`** aren't declared: `walk.lua`, `closing.lua`, `generics.lua`, `definitions.lua`, `patterns.lua`, `interface.lua` and others are about them.
     - **What the programs of `lua/annotated_lua` are handed** (`outside`, by `starting.lua`) has no declared type. The tools elsewhere aren't started by `starting.lua`: they take `arg`, `io`, `os` and `dofile` themselves.
     - **`neighbors.lua`:** its `world` needs a declared type, which 56 tests use. It runs each test with `xpcall`, for the traceback; 21 files of the tests have an `xpcall`, and 33 a `pcall`.
     - The checker refuses what some files are made of: `pcall`, `xpcall`, `select`, `coroutine` (`deep.lua`), and the metamethods `__mode`, `__newindex`, `__call` and an `__index` that isn't the class.
   - **One file with `io`, `os` and `ffi`:** "only one file ever is allowed io/os/ffi" (the user). It needs a design of its own. In the way, of what the app itself runs:
     - `lua/linux.lua` and `lua/windows.lua` take `ffi`, files and the environment themselves; `lua/platform.lua` takes the collector and loads them with `dofile`.
     - `lua/bind/raw.lua`, `raw_linux.lua` and `raw_windows.lua` are handed `ffi`, so they don't take it, but have all of it. So do `lua/library_process/child_main.lua`, `sandbox.lua` and the
       library files beside them.
     - `lua/vulkan_loader.lua` and `lua/gpu/gpu_process_start.lua` run with the C library of the machine and not with ours. What they take can't come from `linux.lua` as it is.
     - Processes that lock themselves in: `lua/sandboxed_process/child_start.lua` loads its libraries and opens its files, turns the compiler off and then locks itself; `lua/library_process/child_start.lua`
       holds one library, uses `ffi` for its first calls and hands it, `io` and the lock to `child_main.lua`. What starts them has to load, hand and forget in just that order.
     - The helpers with a start of their own, which only take `dofile`: `pdog/index_start.lua`, `files/disk_worker_start.lua`, `files/save_worker_start.lua`, `search/index_process_start.lua`,
       `linux/daemon_start.lua`, `object_store/store_worker_start.lua`, `writing/grammar_unpacking_process_start.lua`. Companions can be started with `start=MODULE` now, as the page's is.
     - `lua/sandbox.lua` reads the modules with `io` and is loaded before there is anything that could be handed to it.
     - `lua/script_host.lua` takes `ffi`, `io` and `os`, for the tools, the tests and the checker.
     Then the tools and the tests: they are what else `outside` in `lua/pdog/conventions.lua` lists.
   - **`lua/writing/language_server_start.lua` goes** once the user has installed the extension for VS Code anew (types.md, "VS Code"). It only passes on: the extension that
     is installed looks for the language server there.
4. **UI description that holds everything** (report a5c556aa5dafe744b): only data, reads and tells; the app runs on the
   computer and is put together once; a page is real HTML without hand-written JavaScript. Its first step, a rule in the type
   checker, is dropped: the types in `lua/ui/page_description.lua` and the generated code that sends them do that. Unsolved: nothing
   notices a read that answers differently for the same question.
5. **The other C:** `tls.c`, `colors.c`, `write.c`, `comb.c`, then Windows. The Windows steps are tried in the virtual machine;
   it has no graphics card or sound.
6. **Files that are one huge function,** divided once annotations are written by the tool.

## Older steps, from December 28, evening

The same goes for these.

What is in quotation marks is the user's; the rest is the assistant's summary.

- **Code gets the thing, not its path or a typed name.** The rule is old (settled.md: callers "don't pass IDs or addresses around";
  "this is just basic ocaps"), and code breaks it: `files.trash` takes paths, so an item of the trash is told apart by the name that was
  free there. "needs to be designed & fixed probably". The design is being made; it begins with where this happens.
- **Annotation imports.** A file that needs another one only for its annotations has to `require` it for real today, which is a defect.
  They are "valid only for annotations". Never in a circle: "i despise circular imports". After the checker's branch.
- **Names that can't be wrong.** Built from a defined vocabulary only and checked against the signature (settled.md, "Code").
  "our names should be forbidden to be wrong"; what does something else is "a different action". Not built: `lua/annotated_lua/check_names.lua` has no vocabulary.
  All of them, also of locals and parameters: "all names need to be clear", said of `hsl(r, g, b)`, `two` and `tenths` in `lua/colors/notation.lua`. That a
  name is there twice "is not the real issue". The grammar to start from is the one in ~/git/rhizone/step-experiments, where `hsl` is `hsl_from_rgb`; what its
  words mean is written there as sentences, "llm slop", and isn't taken over.
- **"everything has to be semantic"** and "fully structured": what something is or means isn't text that only a person can read, as "just saying things is
  bullshit". So `{ Number, Number, Number }` for a color is as wrong as the name `two`. "maybe a tiny fraction of stuff cant be checked", but that the
  checker can't tell is no excuse for being sloppy. How far down it goes isn't settled.
- **Many windows over each other:** a window under others is cut into parts, and their number grows with the square of the number of windows (`lua/ui/window_fade.lua`):
  26,000 for one window under 160.
  Checking that a function named with a verb changes something, and that others don't, waits for readonly ("The language and the checker, later").
- **Metadata on our own code:** arbitrary, typed, and no different from the properties of other things. It is ordinary code: a table with weak
  keys, the function being the key, and "should be an implementation detail". Ours has to be correct, and "that does not mean a user
  can't define their own". `shows_danger` is what it would replace first.
- **Interfaces as code,** with a value for each field, so that metadata has something to be on (settled.md, "Interfaces"). Built
  (types.md, "Interfaces") and used for the notifications and D-Bus. Missing: interfaces with type parameters, and a logger that the
  composition root wraps around constructors, which also says which files each call involved, for `lua/folders/file_call_filter.lua`.
- **No two of our interfaces have a member of the same name,** enforced by a convention of ours, not by the type checker (types.md, "Our
  conventions"). Where two would, they are cut by what things are and not by what the code using them needs. An idea, not decided: to
  compare the words of names, without case and underscores, also with names from outside such as the browser's.
- **Types with the same name.** At least 21 are called `Item`, 16 `File`, and more `Entry`. Each is either badly named or the same
  thing declared again, as those of the menus in `lua/ui/` may be. First a list of all, with which of the two each is.
- **Functions from one thing to another, and defaults for them:** a list of such functions by what goes in and what comes out. The
  running app finds the way from a file to an image in it.
- **Other people's Lua** is left alone. The app only says that our conventions exist and where the config is.
- Branch `known-keys`: the checker tells the fields of a table apart when their keys are functions or tables. It works, isn't fully
  checked, and isn't merged, because nothing needs it now that members are found by name.
- **To settle later:** how an action gives out a token that leads to it again after a restart. What people say about actions waits for
  that; ours doesn't.
- History must not be what makes something else work: "what if history is corrupted".

## Wanted, in no order

What there should be. What is in quotation marks is the user's; much of it was an idea and not an order. The user put what comes next from it "on hold, there's no rush so i
might as well think carefully about it".

- **Kinds of things:** mail, calendar, chat, contacts, a photo library, music, anime, manga and other libraries, passwords, system
  settings, printing, games, todo lists, alarms and a stopwatch, kanban boards. As kinds of things in this one app, not as apps of their own.
- **Documentation and help,** also without a network, for many languages and for apps; and docs of our own code, with sorting,
  filtering and search for declarations and implementations.
- **When this happens, do that:** notifications and sounds for whatever a person chooses; custom actions, such as the user's script for file pages
  (keys for a random item, the next numbered file, copying the path, opening an address made from the name); automation, also over many files,
  such as renaming: "i'm not a fan of string formatting" as the general form for that.
- **From December 31,** when the website was talked about. Quotes are the user's, the rest is the assistant's:
  - What it is: "unlock your computer", "pdog is just a library", "the entire thing is library", "the goal of this is *everything*". What people can't do today: "how do you convert an image", "how do you make a quick
    note that's less... neolithic than a sticky note and doesnt get lost", "how do i restore my windows/group and hide/unhide them", "how do i browse my folder history", "how do i undo/manage deleted files and other
    actions without losing track of all of them in trash", "how do i undo a saved edited image".
  - **History that belongs to things:** "History" lists the steps of open windows, and undoing an older step undoes the later ones of that window too. What it would take is in [history.md](history.md).
  - **A group of windows** that can be hidden and shown. So far it's all windows or none.
  - **Every major image format in a fresh download:** PNG and JPEG are written without anything else. WebP, AVIF and GIF need a library that each person has to build ([converting.md](converting.md), "Image, audio and video encoders").
  - **The first screen** is a search field with a list of actions. Nothing on it shows that the parts can be taken and put together differently.
  - **Starting on Linux after a ZIP was unpacked without the executable bits:** `sh bin/pdog` fails, as the copy that it runs from has none either. It could set them on the copy.
  - **A list in a window hangs the program** if its first item has a height of 0, for example because it couldn't be built (`lines` in `lua/ui/layout_functions.lua`). Reported by an agent on December 31, not looked into yet.
- **Ideas from December 30,** none of them designed. Quotes are the user's, the rest is the assistant's:
  - **Controls from a signature:** "design automation", which "should internally be just another projection of the api"; "buttons to do arbitrary things", "drop areas to do arbitrary things",
    "multiple drop areas for multiple inputs; and multi select for list inputs". A drop area for each parameter. "ok example of real world usecases":
    <https://www.xda-developers.com/used-coding-agent-build-tiny-windows-utilities-kept-installing-entire-apps/>, where an agent made a PDF tool, a view of what takes up space, and a converter for many pictures.
    On a window that was made by hand for converting many pictures, and taken out again on December 30: "oh god no", "WHY THE HELL DO WE HAVE CUSTOM UI AT ALL". It takes one format for everything:
    "what if they want to convert images to webp and audio to ogg". And "it has to beat every single app out there in terms of intuitiveness".
  - **Putting programs together with the hands.** "*direct manip* is the right idea", not typing ("almost a century of ux design"). It "IS" programming, for anything that takes files; conditions don't belong to converting.
    Talked through on December 30, nothing built. What isn't quoted is the assistant's, and the user said "sure" to how it runs:
    - One works on the files themselves, in groups. Sorting a group by something and pulling a line, say at 5 MB, splits it ("webp if over 5mb else png"). What gives yes or no, or a kind, splits without a line. Where several fit, the first counts.
    - While files are held, what takes them appears as places to drop them, found by types: first the interfaces, such as converting, which open when files are held over them. Files that a place can't take stay in the hand.
    - With too many files for one line, it shows how many there are at each size, and only those next to the divider as files. What is drawn is bounded by the screen, whatever the number of files.
    - Many splits: several dividers on one line; one split with a group for each value; splits that get a name. For a file one can see the splits that brought it where it is.
    - "recursive splits": a side is a group like any other, and one goes into it as into a folder. A folder that is grabbed counts with all that is in it, however deep.
    - A group is a function of a file. A split fills in an `if`, a drop is a call of what it's dropped on, and what comes out is a new group. A group is a place to drop too: dropping a later one on it is the loop.
      The program is Lua, and the screen shows and changes that Lua; there is no second structure beside it. Single files picked from a group aren't part of the program.
    - To run it: "check once + permissions dialog (iff necessary) + loadstring". Once for each change of the program; the value of a divider is an argument. Grabbing files is the permission for them. Results are written on Ctrl+S.
      Each call of a group pauses, so a loop that never ends doesn't freeze the app and can be stopped.
    - Also wanted by the user: "cron, `watch -n 1`, text find and replace, selecting files matching a certain pattern, naming batch converted files using e.g. %counter%_%originalfilename%_%MM%_%DD%_%YYYY%_%HH%:%mm%:%ss% etc etc".
      The assistant's thoughts on these: a counter depends on the order of the whole group, so it isn't a function of one file; a date has to say which one it is (today's, the file's, the photo's);
      a program can also be started by a time or by a file that arrives, not only by hand.
    - Order, proposed by the assistant: after names and prose are cleaned up; then showing and changing Lua on the screen, which the UI needs as well, first for the controls of a picture; then separate types for images, sounds and file formats, and `ConvertFrom`; then a small first version: drag files onto a conversion, split by size
      with a line, see the results before Ctrl+S. The user tries it before loops, names for many files and schedules are added: "not sure/doubt it'll be 100% correct but feels somewhat correct".
    - Open: whether the interfaces are few enough to show all of them at first.
    - Open: a program that runs by itself writes without Ctrl+S. The assistant's proposal: setting it to run by itself is the permission, and undo works as always.
  - **The UI is Lua that can be changed on the screen.** What is wrong today: "the fact that our ui is hardcoded at all". Talked through on December 30, nothing built. What isn't quoted is the assistant's.
    - A UI file in a format of its own would be code too ("what's the difference between data and code"), and so would a structure that Lua is generated from ("whats the difference between the structure and the lua"). So the default UI is Lua, checked and
      sandboxed like the user's own, and it can do nothing that the user's can't. Changing it on the screen changes the Lua. The app doesn't have to understand all code for that, and it's the same work as for automations, which need it anyway.
    - **Controls of a window:** a function for each type gets the open items and returns the main row. By default that is what people do most with the type; for a picture: previous, next, zoom, Edit, Share, Delete. Edit and Share are groups:
      a click shows their actions in the row. A group can contain one more level, and an action can be in several groups. An action says itself which groups it belongs to. Share, Delete, Search and Close are in every window, at the end and in the same order.
    - **Recently used** actions of the type are on a secondary bar (the user's idea), so the main row never changes by itself. This replaces adding a button by hand. In the command palette, recently used is global.
    - **Groups made by hand,** by dragging one button onto another. While dragging, it's visible whether the button will be moved or grouped. Without a name, a group shows the icons of its actions.
    - **A selection** gets the row of the type that all items share. It says what is selected ("198 pictures, 2 texts"), and a click on one of these narrows the selection to it. An action that isn't possible for some says so before the click ("Rotate 195 of 198").
    - **Shortcuts:** buttons show them while Ctrl is held. A click on a shortcut, wherever it's shown, changes it. The marking menu no longer adapts to use; it's changed by dragging entries, also from the row.
    - **Context menu:** "right click can show the context menu and seven directions". The menu takes the place of one of the marking menu's eight directions; the assistant would take the lower one, and its action moves into the menu.
    - **Settings** in a window with search: first what was changed, then groups by purpose, each setting with where it applies; shortcuts on a drawn keyboard. Also reachable from the tray menu.
    - **Search** finds actions, groups and settings by aliases: "we should have a complete set of aliases". A check refuses an action without any. It also finds words with typos ("like 'trun' or 'rotte'"). Whether it does today wasn't checked.
    - **Learning from wrong guesses:** "we want to approach zero". Somebody who opens Share, doesn't find Resize and then uses it from Edit gets it in Share too, from the first time on. Giving up counts as well. The app only adds, at the end of a group, and
      removes only what it added itself and what was never used there. What the user moved or removed always wins.
    - **Folders:** three functions, for the look of one file (by its type, the same in search results and on the shelf), for the arrangement, and for which files are shown in which order. An arrangement is a function like any other. Most need no code: a property of the
      files gives their position or size (a timeline, a map, areas by size), or one arrangement contains another. It has to find the files in the visible part without going through all. Here changing the UI needs a mode of its own, as dragging moves files.
    - **Rejected by the user:** a UI made from the interfaces, as that puts every action in a toolbar; adding a button by dragging it out of a menu, with pins, by a right-click on the row, or from a window with all actions
      ("why is everything inside a menu", "listing them all out is clutter").
    - **Open:** which changes on the screen turn into which changes of the Lua; what such a function is given; how the app knows that actions belong together; the player and the search window; updates of a default that the user has changed.
  - **Converting is an interface,** generic in two types, from the user's `ConvertFrom(T, U)` and `ConvertInto(T, U)`. Whoever writes a conversion declares it as one, so the app finds what something can become by its type.
    Which of the two, and the order: "whatever works". The assistant's choice: only `ConvertFrom(Result, Source)`, the result first as in `hex_from_bytes`.
  - **Vectors:** "vector assembler + dsl probably in lua so we don't have to fork luajit", instead of the vectors in the compiler that were agreed on December 29. "for all vector ops obviously we'd need vanilla as fallback": other processors, and web pages.
    The assistant's: each operation is described once, and plain Lua and the vector versions are generated from that, with the same results. The app chooses at startup by what the processor supports.
    Useful where many files are processed ("batch"): encoding and decoding images, resizing, checksums.
  - **Edge cases for Lua's own functions:** "shouldnt we manually make edge cases for stdlib functions". The type checker trusts `lua/annotated_lua/lua_library.lua`, and `library_test.lua` compares it with LuaJIT by calls with random arguments.
    The assistant's: arguments chosen by hand from the manual and LuaJIT's source, in addition to the random ones; the expected result always comes from running LuaJIT.
  - **Array accesses proven in range by the type checker,** as in Wuffs (the user's example). Today each access to a `bind.memory` is checked at runtime. The assistant's: number types with ranges, facts from conditions and loops, memories with their size in the type;
    the checker doesn't search for proofs, so it stays fast. A mistake in the checker or in `lua_library.lua` would then corrupt memory and break the sandbox. So the runtime checks stay in at first, and one that fails on a proven access shows a mistake in the checker.
    To consider: numbers that aren't integers, NaN, facts about values that change, shared memory that another process shrinks. Not measured yet: what the runtime checks cost.
  - **Notes.** Still being discussed ("we're not done"), nothing built. What isn't quoted is the assistant's.
    - What people note down is "structured data": a list, a phone number, a sketch, a photo, and also "browser bookmarks... cli commands... software...". That it's only text while somebody writes it "is as idiotic as saying programming languages are text"; "if anything the text is garbage".
      For "milk, eggs, bread", writing is right.
    - Not a mode of its own: what somebody keeps are the same things that the app shows already.
    - **All notes in one place.** That is what makes Notion, Obsidian, Evernote and the like similar, and what sticky notes, Notepad and Word don't have. It contains what the user wrote or kept, not every file on the disk. A note that sticks to a thing is there too.
    - **Where a note belongs** can be set before, while or after it's written, and changed at any time. Many people sort their notes as they write them. "or when youre jotting something down in a rush": then nothing is asked, and the note is in "unsorted notes" until it's put somewhere.
    - **Links.** A link is words in a sentence that are connected to a thing; there is no syntax for it in the note ("i hate dsls"). Writing the link makes the thing, not the first click on it. Editing the words doesn't change what the link is connected to.
      The rest of this point is the assistant's:
      - Something that is only mentioned isn't stored as a note. It exists as long as something mentions it, so a corrected typo leaves nothing behind. As soon as it has text, a property or a sticky note, it is kept.
      - A list "Not written yet" shows what is mentioned and has no text. While somebody types a link, existing things are suggested, and it shows when the link would make a new one. Two things that turn out to be the same can be joined.
      - A thing that the user hasn't named is called what the links to it say, with several links what most of them say. Editing a link never changes a name that the user gave.
    - **Typing Markdown, BBCode, wikitext and the like** ("dwim?", the user's idea, not decided): a way of typing, never what the note is. The rest is the assistant's:
      - `**bold**` becomes bold and the marks disappear. One Ctrl+Z gives back exactly what was typed. Where languages disagree, Markdown's meaning is used, and that can be changed.
      - Typing a closing mark at the end of something steps out of it, however it was started: `]]` after a link that was picked from the suggestions, `**` after Ctrl+B. No closing marks are added by themselves in notes.
      - Ctrl+B at the end of bold text steps out as well, and pressed again goes back in. Whether the next letter will be bold is shown at the cursor.
    - **Grouping by properties,** not by tags: "i dont like tags", "'tags' are a subset of arbitrary metadata no?". A property says how the two are related, and its value can be a thing. A folder is a property with one value; nobody has to use folders, and everybody can.
    - **Properties are the same for every kind of thing** ("files should not be specialcased") and "statically typed". Today a file's properties are written into its extended attributes and everything else's into the store; declaring a type is optional; a value can't be a thing.
      Tags are values of a property that says what they are for, "`content_tags` or similar", name open. Tags from other programs don't say what they mean, so they stay under a plain name.
    - **Views, searches and filters are one thing:** "'view' = 'search' = 'filter'". There is one way to say what should be shown, everywhere in the program, and whatever can be typed there can be kept. The rest is the assistant's:
      - One that is kept has a name, and can have a color, an arrangement and settings. It exists even if nothing matches. Removing it doesn't remove what it shows.
      - "Unsorted notes" and "Not written yet" are such views, not hardcoded. So a search has to be able to ask for what is missing: no place, no text, nothing that links to it.
      - What is written while a view is open gets a property for each condition that exactly one settable value fulfills: "work" and "not done", but not "work or study" or "longer than a page". If it still doesn't match the view, it stays visible while it is being written, and says that it won't be shown there later.
    - **Every way to look at notes is supported,** also those that the assistant doesn't find useful: a graph of the links, a folder tree at the side, a canvas, a note for each day. "we need to support everything".
    - **A vault is a saved view** ("'saved views'..."), so there is nothing to build for vaults alone. In two threads of the Obsidian forum, people split their notes so that the rest is out of the way and so that they notice where they are. What annoyed them: deciding where a note goes, switching, forgetting the other vault, no links between them, and setting up each one.
      What has to be really separate goes into another instance of the program (below), not into another store of the same one.
    - **Permissions belong to the place:** "if it's in x it has x permissions in x". They are never combined, so they can't contradict each other. Where else a thing is and who can change it there is shown to its owner, and the consequence of putting it somewhere is shown immediately.
      In several places it is the same thing by default. It can be forked: separate from then on, or following the original until it is changed. Keys while dragging, not decided ("ok possibly"): none moves it, Alt keeps the same thing in both, Ctrl copies, Ctrl+Alt makes a copy that follows. What will happen is shown at the cursor.
      For this, the store has to give access to a group and not only to one thing, and without the titles of linked things outside it.
    - **A page** that shows a table, a checklist and a picture: "the page is a thing", "the table is a thing". The page only shows the table, so deleting the page doesn't delete it. What prevents this today is that views are hardcoded.
    - **Tens of thousands of notes** are normal, so a list by date isn't enough. The assistant's ideas: record what was open when a note was written, to find it by that, without showing the note there; show related notes while somebody writes a new one.
    - **General form,** the assistant's: things (also parts of things, days and times), connections between things, and functions that select or show things. A sticky note, a reminder, a backlink, a page and a trip are connections; a search, a table and a map are functions.
    - **Keeping something** ("save this webpage") means to have a thing; when it's needed is often not known. People rarely want the page, but what is on it, such as a recipe or a receipt. One function for everything, with an interface that each type implements: what of it is kept.
      If a type has no implementation: a picture of what is on the screen, and its text where the app exposes it.
    - Exists without a UI: `lua/notes` reads and writes the notes of Obsidian, Logseq, Org, Joplin and Notion, updates links when a note is renamed, and saves a text without asking for a title or a place ([notes.md](notes.md)). The app uses it only for search and tasks.
    - What other notes apps have and this one doesn't, from the assistant's memory: working on a note with others, sync and phone apps, databases with fields and views of one's own, backlinks, a page for each day, links to single lines, saving web pages, finding text in photos.
    - "sticky notes + hotkey": a global shortcut opens a new note, without asking for a name or a place. "the notes you write with the hotkey shouldnt all be sticky".
    - A sticky note reminds at the right moment without being looked for. It sticks to a thing, not to the screen, and is shown where that thing is. "page and project are things", like files, people, programs and other notes, so there is no rule for each.
      A note that is in the way is "in the wrong place"; closing it is no answer to that.
    - What is open in other apps comes from one interface with several implementations: a browser extension, accessibility, the files and folders that a process has open, media players, window titles. None of it was tried for this.
    - Sticking a note, the assistant's idea: the note is put on the thing and pressed down, also on a paragraph or on a file in a folder, and pulled off again. A reminder is a note that is stuck to a time.
    - Open: sticking a note to something that isn't on the screen; whether related notes can be found well enough.
  - **Separate instances that can be locked down.** "if you need private stuff for work just. make another instance", with "fully lock down work stuff like enterprise grade" as a bonus. "we want the groundwork to be there". Every layer is "composable + dip + optional". The rest is the assistant's.
    - An instance is defined from outside: where its store, settings and cache are, and which abilities it is handed. Whoever sets it up decides that: a company, a parent ("parental control"), or the user.
    - From inside, the abilities can only be reduced.
    - Layers: a user or a sandbox of its own, as two instances of the same user can read each other's files; encryption with a key of its own; the list of abilities; a log of what leaves the instance.
    - Encryption needs one place through which everything is written: the store, large contents, caches, the clipboard history and temporary files. Not checked: how many places write files today.
    - The user of an instance always sees that somebody else decides, what is restricted and what is logged; there is no setting that hides it. Deciding the list gives no right to replace the program. Whoever controls the computer can still do both.
  - **Extension APIs,** "every extension api in the world", "unifying": one interface for tabs, with Firefox, Chromium, VS Code and our own windows behind it, and "Firefox tabs sync, chromium, vscode etc state sync".
    Running extensions made for those in ours: "TEMPTING".
  - **Btrfs on Windows:** "filesystem 'drivers'", and "we'd need to be able to install winbtrfs too".
  - **OSD and widgets,** as in the user's Quickshell configuration. Both show a value, and differ in when they are seen. What was wrong there: "no direct manip", and that one can't make a clock of one's own by changing its fields.
  - **A key display for streaming,** "bonus points for password field detection across multiple ui frameworks incl. browsers and terminal". A miss can't be taken back, so letters are only shown where it's known that the field isn't for a password.
  - **Sounds for keys,** as in Mechvibes, whose packs "we should recognize just like vsixs": a folder or ZIP with a `config.json`, in two formats. A pack opens as a page and
    can be tried in its window ([key_sounds.md](key_sounds.md)); nothing sounds while other windows have the keyboard. If that is built: where each key has a sound of its own, somebody who hears them, also in a call or a
    recording, can work out a password. Mechvibes' own packs are CC BY 4.0. Shipping one or two: "maybe yeah".
  - Not understood yet: "auth both clientside and serverside", "xyz usage, management etc".
- **Comparing with a branch in the file browser,** instead of only with the last commit: which files differ, by how many lines, sorted and filtered by that, also with text that
  is typed the way a person would write it. Opening a file shows its changes. Asked for by the user; not designed yet.
- **Better than VS Code:** "low prio". The same tasks done in both, and what is worse in the app becomes a defect.
- **Notifications and the tray.** Not known: the app's own, or also showing those of other programs. The app itself "shouldn't it have a tray item": yes, and it has one
  ([screens.md](screens.md), "The tray icon").
- **One process from login to logout,** started by the system, whether or not there are windows. The Nix package is there (`package.nix`); the start at
  login and a module for NixOS aren't. No system is special, so what starts it is one of several ways.
- **Sessions with coding agents, on the desktop and on the phone:** "i want my own remote control", and "it shouldnt be terminal on phone". `lua/agent_sessions/`
  runs them (agent-sessions.md), in a process that stays ("ideally i'd want the session to survive everything restarts", "its more about api stability"); missing
  are a view, starting that process from the app, trying the agents that speak ACP, and what is said about background tasks. Tried with Claude Code 2.1.355: a message can't be sent to a subagent over JSON, it
  always reaches the main session.
  What the user said of the view: on the phone the "same thing as pc ideally", so starting sessions as well as answering; it opens with a "full restore of last state", and with "the
  list by default". A phone can be allowed everything. "wasnt it supposed to be a thin client?": what is open is kept on the computer, where the page keeps it in the browser's tab today, and
  can be listed and brought back ("'sessions'/'tabs' that i can manage/bring back"). Open: whether all devices share what is open, or each has its own. The phone caches what it has seen.
- **The page without a connection,** "not high prio": "bonus points if a bunch of stuff works/can work clientside". The assistant's: a service worker, which needs HTTPS, for the page's program and
  pictures, and IndexedDB for the rest. What was typed stays marked as not sent until it has arrived, and an answer to a request that is over by then counts for nothing else. Browsers may delete
  what they keep, so the page asks them not to and says so if they refuse.
- **Other people's computers:** "it stuff like managing installs on other people's computers (and recovery/robustness against bad upgrades)", for a few of
  family and friends as well as for a company's. The assistant's: a computer gets out of a bad upgrade by itself, as nobody may be able to reach it then: it
  goes back unless the new version shows in time that it works. Open: data that a new version has converted already.
- **A small system of its own to boot into,** "huge impact" and "pretty big", "but not necessarily high prio": "being able to, for any distro, add a boot
  entry with a minimal immutable ish version where `everything` can run to undo an update from inside the mini version". The assistant's notes, nothing
  tried: it uses nothing of the installed system and is never updated together with it. There has to be something to go back to, such as generations on NixOS
  or a Btrfs snapshot; elsewhere it has to be kept before the update. In the way: encrypted disks, Secure Boot, small boot partitions, and that there is no
  desktop for windows. It would also help with a full disk, a forgotten password, and getting files off a system that doesn't start.
- **Going back to the app's own last version.** `bin/pdog` deletes the copies of older versions that don't run, so after a broken update there is only git.
- **Getting what isn't here,** begun with "automatic lsp acquisition? or does that belong as part of a broader thing". It isn't only for programs ("'get me
  this... *program*' specifically?"): also fonts, dictionaries, models, schemas, extensions. Places to get things from, by the user: "dafont, google fonts",
  "github, huggingface, maybe gitlab, codeberg, sourcehut, s3/b2/r2 etc", SMB. Installing is separate: "if it has reason to be separate then it just is separate".
  The assistant's: whoever needs something only says what, and not where it comes from. Some places know projects, versions and licenses, others only hold
  files. Either it's known what is needed, or somebody looks through a catalog. Where it came from and its license stay with it. Nothing is downloaded without
  asking, unless a setting allows it. A project can say which version it needs. Schemas are downloaded already, in a way of their own.
- **Clouds, and what runs in them,** "just part of everything": Wrangler, the APIs of AWS and Google Cloud, workerd, LocalStack, `act` (GitHub Actions on one's
  own computer), Cloudflare's Kitesurf (a browser engine that runs on Workers). Deno's celld was named too; it has no more releases and is being merged into workerd.
  The assistant's: LocalStack speaks the API of AWS, so the same code can control either.
- **Folders on SMB,** such as a NAS or a Windows share: one more implementation of `Folder`, beside SFTP, WebDAV and S3.
- **Extensions of other programs:** "extension managers for various apps", "updating etc etc". Built for VS Code and its relatives ([extensions.md](extensions.md)). Missing:
  which updates there are, which needs a marketplace to be asked; other programs, GNOME Shell being the next that fits.
- **Who gets which version:** "phased rollouts should just be compositions", and "same with perhaps a/b testing, feature flags etc". Picking computers, waiting,
  and what counts as better are functions ("we can run arbitrary code so").
- **Settings of every program:** ~/git/rhizone/settings becomes part of the app, "folding their entire domain in": finding, reading, writing, merging, versioning and syncing the
  settings of every program on every system. Ours are those of one more program. It needs a settings UI generated from the descriptions, for people who never see a
  settings file; "Settings…" today opens our file as a tree. Described by data or by Lua, one interface, and written once on top of that. Schemas that
  exist are read: GSettings, JSON Schema, NixOS options first, then others. Installing, updating and removing software is "yes, big gap".
- **Which interfaces a program has** is said in one place for each protocol (HTTP, MCP, D-Bus, a command line), and an interface is named by a URL "like
  xmlns", which is only compared. Optional additions keep the URL, anything else gets a new one.
- **Models that run here** (llama.cpp, whisper.cpp, vision.cpp, downloads from Hugging Face): the same code, processes of their own, an interface for
  each task and none for "AI".
- **Functions over code,** for viewing and for editing: "arbitrary functions that we can do to code", each says what it needs. Views such as a graph don't
  know that it's code. "ideally eventually this would be THE control surface for semantic refactors".
- **A folder's items:** looks that follow from properties and from states (hovered, open in a window, selected), also as the same highlight wherever a
  thing is shown. Items glide to their place when they're sorted, or when the window is resized. As an option, they move out of the way of a window on
  top, "especially if transparency-aware"; then nothing has to be darkened under it.
- **A past state** can be dragged into a folder, as a copy, or onto the shelf, where it stays as long as something has it.
- **Turning a model** with the keys is in steps; holding a key should turn it smoothly.
- **Shortcuts for the whole desktop** shouldn't be proposed with Ctrl ("ctrl for global binds is weird").
- **Saving made of parts, and history that is optional.**
- **Tagging parts of an image,** and reading its text.
- **Presets for the abilities** that an app is handed.
- **Sync, S3, backup.** Sending to a device nearby (AirDrop and the like).
- **Default handler** for the kinds of files that the app supports; the user has to be asked.
- **Fun:** looks, movement and sound that aren't plain, and no assumption in a design that rules them out.
- **Native UI** (GTK, Qt, platform apps) and macOS, once things work.
- **Systems:** package managers, virtual machines in each other, a distribution of our own.
- Token counts with several tokenizers ("low prio"), "card's fields for now mostly".
- **Managing a whole computer:** "why cant we edit and manage every os' settings/packages". That each program needs work of its own is no
  reason against it: "if we dont do it who will". ~/git/rhizone/settings describes the settings of programs. ~/git/rhizone/run-game (runtimes and
  saves of games) is "super niche so fine to not move up".
- **Data from services:** browser history, YouTube and Spotify history, seen as something other than a "big list"; the goals of ~/git/pad.
- **Sync from anywhere to anywhere:** "any source/target, any direction, any method of reconciliation".
- **Several things in one window:** "layout? grid, rows, cols, canvas/freeform etc etc? timeline?", "possibly calendar too". Where the side
  preview is, in the window or in one of its own, with a "global toggle for default".
- **A preview while a key is held,** and actions and information on hover, "kinda like a marking menu".
- **Window arrangements:** saved, loaded, several at a time, with metadata. Snapping, for windows and for resizing, with "a way to specify what to
  snap to". One folder shown by several windows that stay in step ("a thought experiment for now").
- **The menu with all actions** has to become something else; "what would games do". Groups in the row would replace it: "The UI is Lua" above.
- **Interactive images:** links in areas, layers, "paperdoll dress up or scratch off one image to see another below". Areas, masks and scratch depth
  are fields too.
- **An editor of our own,** with language support of our own "eventually", and keys as in Vim or Emacs "maybe". A color to show as transparent.
- **Terminal programs managed and wrapped** ("would/could we be managing and wrapping tuis").
- **More than one person at a time:** other people's pointers, drawn as windows so that nothing clips them; multi-seat. A small menu that the pointer
  carries along, as a "temp clipboard".
- **Building the interface in the app:** "wysiwyg css + html editor". Other ideas: turned and scaled windows, momentum, "telemetry (esp. for things
  the app thinks are friction)" (never discussed further), MIDI controllers and rigging (low priority).
- **On a phone alone,** with the computer off: Termux, by the user's answer "no and termux".
- **An LLM app** that isn't bound to one program: "VERY difficult to design". Nothing of SillyTavern in particular goes in, except reading its files.
- **Files of proprietary programs,** converted by those programs where the person has them.
- **Profiler traces** of the tools that people actually use: "profiler traces for various formats", "browsers, qml, gdb, tools people actually use, etc", where gdb
  stood for C. Formats to look at first, the assistant's list, not checked: Chrome's performance traces and `.cpuprofile`, Firefox Profiler, `qmlprofiler`, pprof, and
  for C `perf`, Callgrind and heaptrack.
- **Help pages for the entire OS in one place:** "help page(s) for ur entire os", "it's already enough just to unify help pages". Man pages, `--help`, programs' own help.
  After things and their properties (above, "Next"), as docs belong to a thing: asked what a page is about, "x is a thing". Two steps: "one is unified 'well the docs
  for x is here' the other is in theory for e.g. converting into a graph of things, following links etc". The first is already a link from a page to its thing, so the
  second only adds links.
  - **There before they're needed:** many docs aren't on the computer, and "ideally we'd have a way to acquire them ahead of time lest our beloathed flaky internet stem
    the ability to gain knowledge". The assistant's: the app knows what is installed and in which version; a copy says when it's from. Open: whether docs are fetched by
    themselves when something is installed.
  - **Sources,** the assistant's: collections made for offline use, such as those of Zeal and Kiwix (not checked), and those behind cht.sh, whose `--standalone-install`
    (the user's pointer) fetches them to `~/.cheat.sh/upstream`. Its docs say that some answers need the internet even then.
- **Searching functions by type,** as Hoogle does: "pdog hoogle when". For our own Lua, "*for now*". The name counts too ("name still helps tho"), with "aliases/fuzzy search
  esp. based on declared aliases/synonyms of the words in the name". The assistant's: synonyms are declared once for each word, not for each function; docs/vocabulary.md is
  a start, but not each word that a term replaces is a synonym; matches through a synonym come below those with the word itself; checking names could use the same list.
  Needs the declared types that the cleanup adds.
- **Choosing a color.** The user: "why no picker alongside the preset list (and isn't it more standard to have a grid than a list)", and on the
  assistant's proposal: "up to u". So: one small window that opens from the button, for color, fill and the background behind transparent pictures. On top the presets
  as a grid with their names on hover, then the colors used last; below them a field for lightness and strength, sliders for hue and transparency, and the code to type
  or copy. An eyedropper takes the place of "Pick from screen", and "Other…" goes: in a window it only asks for a code. What is selected changes while dragging. The user
  tries it before it's final. To fix along with it, both in the tools for drawing over a picture: after a color or fill is chosen with the keyboard, the first stroke
  draws nothing; and clicking elsewhere throws away text typed with the text tool, which only Enter keeps.
- **The readme,** for the public repository (`mythomania/pandoras-glass`), which has none. A draft is on the branch `readme`: "not shit as a starting point but not what i want",
  "wrong register", "its empty and not full of the right content". What the user said about it:
  - "this readme is targeted towards users. we can show some neat features/trivia for programmers but they're not the primary audience".
  - On top: the icon, centered, and "pandora's glass" in lowercase with "- unlock your computer -" below. "i dont want it to sound like aislop".
  - A list of what it can do "misrepresents it", and "no number of examples can depict that accurately".
  - What it can't do yet is "poisoning": "for linux and windows", "needs wayland for now". Shortcuts and the path of the settings file are "worrying", and `git clone` is
    "too difficult". The license is a "nothingburger". The screenshot of a made-up garden project got an "ew?".
  - "readme is ux design". The assistant's, not answered: two buttons, "Try it" and "Download" (both below), and what is for programmers at the very end.
- **A website,** "which we do want": a "full product website", "our static site for the public". It "doesnt need to be up" yet. What isn't quoted is the assistant's.
  - It's in a repository of its own, as this one is what people clone or download as a ZIP. Its hand-written docs and the changelog are there too, not here. The reference comes "(mostly)" from the doc comments.
  - "we should ideally get the architecture right. afterwards, the content is easy". Turning a guide into a page is the same problem as turning a PNG into a WebP (the user: "yes"), and a page is put together from
    small functions: "a monolithic function is objectively wrong", "hardcoding is fundamentally wrong", "anything we come up with should ideally be fully general".
  - Built on the branch `formatted-text`, not merged: documents become pages and HTML through one function for each kind of block and mark, which can be handed in. Still to do there: the same for `lua/ui`.
  - Missing after that: links to things instead of addresses, navigation made from a list, page descriptions, a folder written from paths and contents, doc comments joined to what they describe (also for the help pages and for searching functions by type).
  - Not decided: what the home page says. The assistant's: the site could be "Try it".
- **A download** that somebody who isn't a programmer can start. There is none: `lua/windows/packaged/package.lua` makes a zip for Windows that isn't published, and Linux has nothing.
  Tried on December 31 with a ZIP of the repository: it starts on Windows 11, after a warning about an unknown publisher, as the program isn't signed. On Linux its files start too, as long as they keep their executable bits.
- **X11 and Arcan** as implementations of the window interfaces, beside Wayland and Windows. On X11 the app doesn't start today: "no Wayland compositor". docs/screens.md has an
  estimate of 2,500 to 4,000 lines for X11, which nobody has tried; for Arcan nothing was looked into except its readme. Asked and not answered: whether X11 and the download come
  before screenshots and the pencil.
- **The app in a browser, without a computer behind it:** "i like the concept but how". It is the app itself and no demo. The UI already runs there, compiled to JavaScript; what it
  asks for is answered by `lua/web/resource_server.lua` on the computer, which needs only plain Lua modules and could run in the page (not tried). The assistant's: files in
  the browser's own storage, in Chromium also a folder that is picked; Web Audio, `getUserMedia`, `getDisplayMedia`, WebGPU; our native libraries as WebAssembly. In the
  way: much of the app reads a file or waits for the next event and stands still meanwhile, which a page mostly may not. After `Computer` is split up.
- **Splitting up `Computer`:** one record with about 80 fields. Many files in `lua/pdog/startup` take all of it and use little; each system has to answer for every field;
  some belong to one system only (`connect_dbus`), and some to none (`start_page_builder`). The assistant's: each part names the interfaces it needs, each system offers
  the ones it has, and what needs a missing one isn't offered. Most of these interfaces exist. Needs a design; what checks today that no system forgets a field needs a successor.
- **From a file to its folder:** "how show in folder". A file's window has no way to it: "Go to parent folder" (Alt+Up) is only offered where a folder is shown, and "Show path"
  only shows text. The user's example was "ctrl+clicking an arbitrary path segment in the filename", and "we should support EVERY natural way". The list is the
  assistant's, and the user agreed that this is the idea; it isn't complete: Alt+Up; the right-click menu; the search, by any words for it ("show in folder", "reveal",
  "open containing folder", "where is this"); a click on any part of a path, wherever one is shown; Ctrl+click or a right click on the name at the window. Each
  opens that folder with what one came from selected. Open: the name at the window shows no path, so there is no part of it to click yet; and Ctrl+click elsewhere
  opens a new tab.
- **Where a window opens that a command opened** (`bin/pdog PATH`): "why doesnt it open on the workspace the cursor is on/under the cursor". Hyprland places it, probably by
  the `HL_INITIAL_WORKSPACE_TOKEN` that the command inherited. The assistant's proposal, not answered yet: what is newly opened appears at the cursor where the desktop
  allows it, and restored windows go back to their places.
- **The whole API on the command line:** "ideally we should expose our entire api via cli no?", "ideally we could autogenerate help, hopefully our cli isnt manual commands".
  It is manual: `lua/pdog/startup/single_instance.lua` matches each option by hand, `pdog do` only has actions that need no window, and opening a file that is open says
  nothing of only bringing its window to the front. Not even a second window of the same file can be opened from there. It should be "intuitive for llms".
  - The assistant's: commands, options, help and errors come from the descriptions that `lua/web/resource_server.lua` already gives the page (addresses, functions, their
    parameters and results). An answer says what happened and which command does the other likely thing (`--new-window`). Missing: what an action can be done to is
    decided in an open window's code, and actions have no results.
  - **What a caller may do:** "we cant travel up parent processes? obviously still can be manipulated but still". The process at the other end of the connection and all its
    parents, with their command lines, say who calls, such as `backup.py` started by Claude Code. That it can be faked is no reason against it. The assistant's: pdog asks the first
    time, with that chain in the question, and the person chooses how far the answer reaches; a caller whose chain is broken counts as unknown.

## LuaJIT

"minor perf improvements" that the user expected to be here. Neither is started or designed. The source stays ordinary Lua and still
has to run on the stock LuaJIT, only slower (the assistant's condition).

In a fork of our own, as patches in this repository that `lua/built_from_source/luajit.lua` puts on the pinned version, one for each improvement. After every
update, the result is compared with the unchanged LuaJIT on random programs, as a patch can still apply and be wrong.

- **64-bit integers that aren't boxed.** By another session, compiled code already calculates with them natively; what costs is keeping
  one in a table or taking it out of a trace.
- **Vectors that are written out,** agreed on December 29, after types and readonly: a type for several numbers at once in the compiler, and Lua that calculates
  with it. SSE2 first, as every 64-bit PC has it, then AVX2, and NEON on ARM. It's for wherever the processor draws: with `graphics_card = "none"`, on Windows, and on computers whose graphics card we can't use.
  It follows [Mike Pall's plan of 2012](http://lua-users.org/lists/lua-l/2012-02/msg00207.html). Instructions defined by a template of machine code are an
  ability; other code only gets the finished vectors. It begins with one type and what the loop of `raster.image` needs, to see whether it's worth the rest.
  Measured on a Ryzen 9 9900X, a picture with soft parts at 1920×1080: 13.9 ms with branches, 4.9 without, as it is now; gcc -O3 without branches 0.97 with SSE2 and 0.32
  with AVX2. If the patch gets out of hand: machine code made by Lua, for the few loops that need it.
- **Vectorizing plain loops** by itself: not planned. "Umm, err ... that's really tough" (Pall), and a mistake in it could break any loop.
- A candidate, not asked for: compiling the making of a function whose captured variables never change (`FNEW`). A loop that makes a
  callback each time isn't compiled today: about 80 ns for each, against 1.5 for returning the answer.

## Known defects

- The checker reports no wrong arguments for a generic function that is a field of a record: `{ wrap = Function({ T }, { T }) }`.
- pdog's notification windows: if the screen is full, a new one opens below its edge, where it can expire without having been seen.

## The language and the checker, later

- **What can't change, and who owns a value:** `immutable(var, T)` as a fact about the value, "temporary immutable when you know you're the only owner",
  linearity; inferred and written in like other annotations. The worry: "how do we stop the type system from runaway complexity".
  "soontm": before the callbacks are converted, because closing and stopping depend on it. To be designed with the user. So far:
  - "readonly vs immutable": readonly is "I won't change it" and takes both kinds of values; immutable is "nobody changes it".
  - The assistant's: both hold all the way down. A list of one type can be passed as a readonly list of a more general one. What has a
    single owner can become immutable without a copy. If an open file has to be used up exactly once, forgetting to close it is a type
    error; then a stopped function has to run to its end, as the event loop can't just forget it.
  - Readonly is what one gets without writing anything, "mut and immute both explicit". The assistant's, from a trial (branch `readonly`): that goes for
    every place in an annotation, also fields, results and items: `lines = Mutable(List(Mutable(Line)))`. It says what is done through that place, not
    whether a field can be assigned, so storing something needs no word. A table that is written out for a local can be filled by whoever wrote it.
    Readonly doesn't cover what a function in the table does when it's called. Filling a cache counts as changing.
  - "writeback into annotations to prevent it from changing": the checker works out where `Mutable` is needed and writes it in. From then on it compares, and
    a function that needs more than it says is an error. What is no longer needed can be taken out by itself, except in interfaces, where it can be meant.
  - What the trial showed on December 29: with 22,400 `Mutable` in our code and 15,100 in what is generated, all files pass, at about the same speed. Three
    quarters only hand something on. Finding them took 19 rounds over all files and has to become one pass. Not built: writing them in, error messages, the generators.
    About 3,300 are of `Json`, which is one type for everything: calendar and contact files, among others, are read, changed in place and written.
    The trial's own rules cause about 1,900 in our code: a local that begins with a table that is written out and later gets another one; a
    result that is `Mutable` as a whole because what it brings is; and a list in a new table, which its maker can't fill without a word.
  - Built on December 30, switched off (types.md, "Readonly"): one pass finds what is missing, `find_mutable.lua`. On that day's code the trial's rules needed 38,256 `Mutable`,
    23,181 of them in our own code; now it's 18,068 and 12,708. Not built: writing them in, and the generators. Taking out single writes hardly helps: most places have several causes.
  - Settled with the user on December 30: `Mutable` is there so that one can tell, without reading the code, whether something that is handed over can be changed. So every signature says it, also of
    functions that only their own file uses. "if external functions need to change it it kinda needs to be mutable": then the place it comes from says it, too, a local as well. What only
    the function that made it changes needs no word. Filling a table is making it: after that `List(String)` isn't changed, which may be "about eventually immutable".
  - The signature comes before writing `Mutable` in. It stands at the top of the function: "the first list is supposed to be the signature", which is `is(out, List(String)); is(one, Condition)`.
    That was settled on December 19, in an earlier project of the user's, where it replaced `params` and `returns`. The results are to be said there, too (December 30).
    On December 19 they came from the body and nothing was written ("does it matter"); now they are "for validation": the body is checked against them.
    The user's form for a function that returns in several ways is a line for each: `returns(Song, Nil)` and `returns(Nil, String)`, "as long as they're compatible with each other".
    That is "probably": as many values on each line, and the values tell which line it was. So once `song` is checked, the checker knows what `why` is. `Nil` is "clearly a type"; it doesn't exist yet.
    Open: whether failures are returned like this, too, instead of as a `OneOf`. The user: "idk about having DUs but i guess this specifically is a decently standard pattern in lua".
  - An error is never a string ("why would errors ever be strings"), and neither is what tells errors apart. That is a plain field; by the metatable is "so hacky". What's in the field is
    declared once and referred to; the assistant's idea: an empty table, as each is equal only to itself. Our code has four names for the field today, about 8,200 `is = "..."`, 1,700 `kind`,
    440 `type` and 20 `tag`. The assistant's conclusion from the next point: `discriminator`, first said by the user as a joke, then taken: "i dont have any better ideas".
  - What names are for, December 30: that whoever reads the code, mostly an LLM, gets it right from the words alone and doesn't have to guess or go and look. "the names have to be *correct*,
    forcing ambiguity due to a reader not knowing makes no sense". So things that mean something different have different names, and things that mean the same have the same one. How common, how long or
    how much used elsewhere a word is doesn't count.
  - `type` alone is ambiguous, also in code, and a definition in the docs doesn't change that for whoever reads the name. So the name says which: `c_type` for the field of a C struct, `lua_type`,
    `media_type`, and `data_type` for one of a type system in general ("sounds about right"). What isn't one of those gets the name of what it is: `"ext4"`, the `type` of a mounted disk today, is the
    format of its file system. Where a format of others says `type`, as a browser does for a dropped file, that stays where it's read. Renaming waits for the vocabulary.
  - `Mutable` is only a name for now, as a refactoring can change it.
  - A table is filled, then put somewhere, and "only changed before": after that it isn't changed through the old name, whatever it was put into; if
    that can be changed, then through that. "that's linearity": putting a list somewhere uses it up, at most once; an open file is used up exactly
    once. A signature has to say whether a function borrows what it's given or keeps it.
  - "constructing all at once is more consistent" (said as a joke, and the assistant agrees): an immutable table with fixed fields is
    written out in one go. Only lists, maps and sets are filled step by step.
  - Trials on December 29, rough counts of our code without what is generated: of 5,052 declared table types, 1,652 are never seen to change and have only plain data in them, and
    1,547 more have functions in them. With 1,618 of the first made immutable, the checker had 153 errors, 151 of them for filling a table step by step; with the
    lists in them, 677, about 360 of them for handing a list to a function that takes a `List`. Of 4,251 tables that are made in a local and put somewhere, 80 are
    changed through the local afterwards in the same function, and there are 119 such changes in functions inside.
  - "Only one owner" can't hold for everything: of about 13,800 times that a table is put somewhere, it's somewhere already about 1,700 times and is of a type that
    changes, as in `there[id], order[#order + 1] = own, own`. One owner is only asked for where it's needed: to become immutable, and for what has to be closed.
  - Of 245 functions that return a part of what they're given, 23 have callers that change it and callers that don't. So no notation for "as changeable as what was given".
  - Order, each step merged once it holds for all of our code ("ideally no half finished step"): filled before it's put somewhere; then the few places that cause the
    most `Mutable`; readonly; immutable, with lists; what has to be closed.
- **Types of our own for plain values** ("newtypes my beloved"), such as `Name`, `ReadProblem`, `Moment`, `Duration`. They cost nothing at
  runtime. Talked through on December 29, not decided as a whole; the notations are made up. So far:
  - Two kinds (the assistant's). A `Share` is a number between 0 and 1: it can be used as a number by itself, and operators on it give a number.
    A `Moment` is only stored as a number and never becomes one by itself.
  - "faux refinement types forbidding casts that dont go through the single blessed constructor": a `Share` is "whatever share_of checks", and
    nothing else makes one. The assistant's: `--: Share = made_by(share_of)`, where `share_of` is an ordinary function that returns the value or
    nil and looks only at what it's given. For lists this needs immutable first. Where there is nothing to check, as with `Moment`, anyone can make one.
  - December 30: "we should use newtypes liberally", with lints for "avoiding bare string/number". "`SongName: Name`": a `SongName` is a `Name`, an `AlbumName` too, and neither is the other.
    `FileName` is one as well, but doesn't promise that a folder takes it, as that "depends on fs": the folder says so when saving.
    `SongName = Name` is a type of its own, and `extends(SongName, Name)` makes it count as one. Without that line, as for `Moment = Number`, it's only stored as one.
  - Settled later on December 30, after "why do we have aliases at all": if a type gets a name, it's a type of its own, also a `String`, a `Number`, a `OneOf` or a type of another module.
    `--: local Foo = module.Foo` is only a short name in its file for the same type ("oh. yeah."). Such a name is `Foo` or `ModuleFoo`, the two cases that the user named.
    - Done for `String`, `Number` and `Boolean`. Missing: a `OneOf`, `List`, `Map`, `Set`, `Optional` or generic type that gets a name is still only short for what it stands for.
    - In the way for `OneOf`: about 57,000 values arrive at a named one in 1,122 files, nearly all as one of its cases. This hardly matters once our own code has no `OneOf`.
  - Operators have signatures, for example `is_operator(Moment, "-", Moment, Duration)`. One without a signature is a type error, so there
    is no `Moment + Moment` and no `-Moment`. An operator or a function can have several signatures if one body fits all of them; it can't
    do something different for each, as the types are gone at runtime.
  - `==` between types that differ at runtime is allowed, as in Lua, and false. Between two of ours that are the same at runtime, such as a `Moment`
    and a `Duration`, it is a type error, because LuaJIT could say that they are equal.
- Lints: `extends` that is lower than it has to be; types that LuaJIT or JavaScript run badly.
- Refactoring tools; other languages than Lua and JavaScript to compile to (a direction, not ordered).
- **`OneOf`, enums, DUs and literal types** "can be a thing, HOWEVER we want to avoid using them ourselves imo", and "ideally sooner rather than later",
  like the names and the checker. So the checker keeps them, and our code should get rid of them: 490 places written by hand, 266 of them only fixed
  texts, 151 only types of ours. What takes their place is subtyping, also for enums ("Next, in this order"). An earlier candidate, "worth evaluating as one potential solution with tradeoffs":
  `BoardEdit = { add = , remove = , new_place = , }`, the interpreter pattern. It says the same as a DU of steps, so the change alone gains nothing;
  what counts is whether code has to know which kind it has at all ("possibly...").
- **What is there from the start is declared like anything else.** "built into checker is very worrying"; what the checker does itself "can be
  intrinsics/builtins". One file in our notation with `String`, `List`, `is`, `tostring`, `math`, so that hover and "go to definition" find them. In the
  way: `OneOf` takes no `T`, and nothing can say that an argument is a type (`is`, `is_function`, `extends`).
  - Done for Lua's own library: `lua/annotated_lua/lua_library.lua`. Missing: `String`, `List`, `is` and so on, and `io`, `os` and `ffi`, which stay out of what our files see, as ours is sandboxed;
    their types go in a file that only the one file gets that may use them.
  - "pcall is fine no? error not fine": `pcall` is there, with `returns(True, T)` and `returns(False, LuaErrorMessage)`, where `LuaErrorMessage = String` is a newtype ("neat"), and `attempt` is gone.
    Without `error`, `pcall` only catches Lua's own errors. Failures of ours are returned, and whoever called deals with them right there.
- **Generating code,** talked through on December 30, not designed as a whole. "in general we should codegen whenever possible?" Today more than ten generators each put Lua together from pieces of text,
  and most generated files aren't compared with what their generator makes. What isn't quoted is the assistant's:
  - A generator only knows an interface that it hands syntax to, one function for each kind of syntax, generic in what an expression and a statement are. "doesnt DIP make tree vs streaming a non-choice":
    behind it can be a tree, text that is written right away, or a comparison with the file that is there. Turning a finished tree into text is a walk that calls the same functions.
  - Leaving a variable that doesn't exist to the checker afterwards is a "copout" (the user). So a variable is only had by declaring it, or from what a library or another file really has, and reading one takes that and
    not a name. The writer refuses one that is used outside of its block, while generating ("yeah").
  - To start with: PDF, from the Arlington PDF Model (tables of all objects and their keys, Apache 2.0, <https://github.com/pdf-association/arlington-pdf-model>), for the writer in pdf_pages.md; and one of the generators
    that exist, to see what the two share. The user's `rescribe` has schemas for Office files and OpenDocument, lists of names for them, and example files.

## Not planned yet

- **What is dropped where no folder is becomes a file at once,** in a folder that the app picks. It should be open and unsaved until the person saves it.
  A dropped address of an image becomes a link file; it should show the image if the rules for loading from the web allow it, and otherwise offer to load it.

- Trials of the app are driven by screenshots and pixel positions. The UI work may give them text to read instead.
- `bin/luajit` and `bin/pdog` as shell made from Lua: open obstacles.
- "Who uses this" and "what else changed when a similar feature was added" worked as lookups; asking for a place with all it is
  linked to didn't (45 % of what a change needed).
- The compressed files in `data/x11-locale/` differ in bytes, not in content, when made anew.
- The workflows in `.github/workflows/` have never run.
- SQLite is bound directly now (`lua/c/sqlite.lua`). Its aarch64 library was never run. The layer can't say two things yet that the
  next libraries need: memory that C allocates and Lua has to free, and a pointer that C both reads and moves forward.
- The type checker's nine causes of unsoundness are closed by general rules, and no program is known that it accepts and that then fails.
  Still refused though correct: `pairs` stored under an annotated function type, and using `b` after testing only `a` in
  `local a, b = s:match(...)`.
- The tests that can catch a mistake are back (report a66197f05a51e15bc): the quick ones run in `lua/annotated_lua/all.lua`, the others with
  `lua/pdog_tests/all.lua`. Still out: Unicode's own test files, the keymaps compared with libxkbcommon, and what needs a program that the
  development shell doesn't have. Page layout differs from Chromium in 47 of 150 random pages, not all causes known
  (`lua/pdog_tests/run.lua by_hand/pages_laid random`). Six generated files for pages differed from what their generator makes; nothing checks that.
- Connecting a device again with a new link leaves its earlier access valid, so ending only one of the two doesn't cut it off.
- **How an operation says how it ended** is unsolved. Every one gives a `Result` with five endings, so by its type even reading a file can
  end with "it's unknown whether it happened". Looked at: an ending for each operation, callbacks for each ending, `Result(T, E)`,
  effects, coroutines, two return values. Two mistakes can be fixed before that: reading can't end with "unclear", and what did happen
  but failed afterwards ("it was renamed, but can't be found") isn't "unclear". Where an answer is there at once, nothing should use a
  callback at all.
  Counted on December 29, by a text search: "done" is asked for 1,212 times, "failed" 83, "stopped" 61, "not now" 31, "unclear" 13. The
  reasons are English text in the code, so nothing can compare or translate them.
- **Answers are returned, not handed to callbacks** (settled.md, "Interfaces"). The trial on reading files worked (branch `pausing`,
  report abfa7f9ee1223d961, not merged). A stopped function runs to its own end, as each further wait gives "stopped" at once. Before the
  rest is changed: how something says that it failed has to be settled, as both are in the same signatures; forgetting that a cleanup
  waits (`finishing`) leaves something open without a word; only a pass over the whole program can refuse a pause where none is possible,
  such as in drawing; the JavaScript for it isn't generated yet; the one `error` in `lua/pausing.lua` goes. The user on the idea in
  general, before the trial: "weird control flow just seems... bad in general".
- **Failures, stopping and cleanup: where the conversation of December 29 got to.** Only the first point is decided; what isn't quoted is the assistant's thinking.
  - What came of it later that day, reluctantly: a function returns either what was asked for or why there is none, as a `OneOf`, and whoever calls it checks
    that and can return the failure as it is. "i dont like DUs... alas...", then "idk i guess we do need a DU after all. OneOf it is...". So this is where our own
    code uses one, although it avoids them elsewhere. Two results that can each be missing also allow both or neither. Still open: what a failure has in
    it, as a reason that is only text is "awful horrible". The assistant's: what types can refuse isn't a failure, such as a wrong argument.
  - December 30: the shared `Result` with its five endings was objected to on December 28 already ("im gonna cry bruh. why is this in result", "result still seems very sus"). The user's idea for what
    takes its place: "subclassing...". The assistant's reading: each error is a type of its own, `extends(NoSuchFile, ReadError)`, and a function says `returns(Content, Nil)` and `returns(Nil, ReadError)`.
    The checker sees every `extends`, so it can tell when a case is forgotten. To be tried on reading files first, with the names shown to the user before anything is built on them.
  - A function type with several ways to return is the user's `Function(args, ret, ret, ret)`, each `ret` a list like one `returns` line. Names of parameters are "pretty important, maybe make them mandatory":
    what has no body here, such as `string.rep`, is declared as an empty function with a signature. For a field there is no good notation yet; `{ from = Position }` "doesnt work", as it has no order.
  - `OneOf` for enums is "slop" to the user. Of its 764 uses, 541 are only fixed texts, 161 only types of ours, 62 have `Number` or `String`. An enum of
    plain values (`M.gone = {}` with a named type `{}`) works in the checker today, except that any `{}` passes as one; a newtype would stop that.
    Values that carry something are "just DUs but idk about unions". A closed list of cases doesn't fit what can go wrong behind an interface.
  - So a problem could be an interface that answers what code asks of it, such as whether trying again helps. The user's measure: "either the way we handle it is
    consistent or it's not one thing". By it, being stopped isn't a problem.
  - Stopping could mean that the function is never continued, and that everything opened through what it was handed is closed. A `defer` for state of
    one's own. The user: "coroutines as objects in general are questionable". Not solved: two that wait for the same answer, and closing that itself takes time.
- **Blending in with the desktop:** "by default we should blend in invisibly when possible, same applies with light vs dark mode". The first that has an
  answer counts (the assistant's order): the app's settings, the desktop's portal, GTK's settings (`gsettings`, `settings.ini`), KDE's `kdeglobals`.
  Missing today: everything after the portal, for light and dark and for fewer animations; a setting `reduced_animations`, `"system"` by default as with
  `color_scheme`; fewer animations on Windows; the desktop's double click time (fixed at 400 ms), icon theme and accent color. Fonts, cursor and scroll speed weren't looked at.
- **Waiting before what can't be taken back,** such as "undo send" for mail (the user's idea, "maybe for e.g. destructive actions"): it says what is true, "Sending in
  10 seconds", "with send now button in case laptop super out of battery". It doesn't replace the question before deleting permanently, as nobody may be there
  to stop it.
- **When the state folder can't be written to any more while the app runs,** "Your changes will be lost when you restart." appears, but what is typed from then on is already gone
  when the app is quit. Only a start chooses a place in memory (program.md).
- **Two changed versions of the store** (clipboard history, shelf, properties, saved searches) can't be joined (store.md, "Not built"). One is kept beside the other as `stores/pdog.apart`,
  which the app only shows as tables.
- **Folders that can't be written to on Windows:** nothing takes their place there.
- **Waiting on Windows:** `lua/windows/event_loop.lua` goes through everything that is watched, and all times, at every wait. `lua/scheduled_calls.lua` has the times in order.
- **`dig`, `netcat`, IRC, HTTP requests, services described by OpenAPI or GraphQL:** the code below exists in part, and nothing in the app offers it. Missing below: other
  records than addresses, UDP. ~/git/lua has a lookup with all kinds of records (`lib/dns`).
- Closing an image window: "sometimes closing image window takes a while idk why" (the user). Closed pictures have been freed since; whether that was it isn't known.
- `lua/pdog_tests/by_hand/running_test.lua` can leave its endless loops running: 12 were found after five hours, each using a whole core. They
  have to end with the test, also when it is stopped or fails.
- The warning before a disk is divided also names volumes that are really empty, as the app can't tell them from those whose format it
  doesn't recognize.
- `terminals: interrupts_here` fails now and then, about 1 in 8 under load; the cause isn't known.
- `inline_for_typechecking()` was settled on December 23 for any function, and then left out when the checker was written, without a
  decision. Unfolding doesn't always end (a function passed to itself), which has to be noticed.
- The formatter is in and switched off (`formatting` in `lua/pdog/conventions.lua`; docs/types.md, "Formatting"). The app's editor doesn't call it yet, and
  it wasn't run on Windows.
  The generators that need downloaded sources weren't run with it.
- What the computer gives the program has types now (`lua/computer/platform_interface.lua`), and the files that start the app are checked.
  Not run since: Windows, and anything that needs D-Bus.
- The build scripts are Lua now. Not run for real since: ffmpeg, `write` and the grammars, anything for Windows, aarch64 or
  glibc, and `lua/built_from_source/ffmpeg_build.lua` and `lua/built_from_source/image_encoder_build.lua` from start to finish. Seven short shell scripts are left, which only
  find and start LuaJIT.
- **Handing a picture to the compositor before the card has finished it,** with explicit synchronization (`linux-drm-syncobj`): not decided, and not tried. The program did it until December 30, with a sync file in the dma-buf
  for the kernel to let the compositor wait. In a private sway that draws with OpenGL, 33 of 1,540 pictures at rest after scrolling were then an older one, until something else changed (21 of 980, then 12 of 560). It was 0 of 420 with
  sway on Vulkan, and 0 of 1,540 since the picture is only handed over once it's finished. The cause isn't known, nor whether other compositors have it. It would bring the hand-over forward by the time that the card draws, 3 to 5 ms for scrolling and zooming, though
  a screen can't show the picture before the card has finished. Films don't need it: the built-in graphics
  shows one of 3840×2160 at 60 per second on a screen of that size without it.

## Questions for the user

- Blank lines in this repository's style: the author's are kept for now. Deciding by rule would change 38 more files.
- Opening the page on another device: the windows and unsaved text of the desktop, or a fresh start there?
