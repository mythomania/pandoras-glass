# What this is, and what is settled

Read this before anything else here. The quotes are the user's words. What stands without quotes is a conclusion drawn from
them by an LLM, and can be wrong. If something contradicts a quote, the quote is right. Add new decisions here when they're made.

## One thing, not apps

- "i want an everything app". What is wrong with computers: "lack of automation. lack of direct manipulation. lack of history. lack
  of uniform logging. etc etc". And: "apps ARE the issue".
- "nothing was supposed to be its own program". Asked for a second and a third time: "why tf is bin/loose its own thing too", "why do
  we have 7 million apps that are windows INSTEAD OF the everything app????"
- So one program runs, and everything is in it. No kind of thing gets a window, a start command, a store or settings of its own. What
  shows a document or a terminal is a part that can stand anywhere. There can be many windows, and each can show anything.
- "why are there demos at all. why have we been overfitting on demos". No example programs, no made-up content as something to build
  for, and no goal in numbers that nobody has. Tests make their own data and stay tests.
- "design is meaningless if it's just substrate". Nothing is built before something real needs it.

## Everything is an API

- "everything is just api", "everything is just ocaps". On what computers lack: "lack of automation / just api", "lack of direct
  manipulation / just api", "lack of history / just dip", "lack of uniform logging / just wrapping".
- "if everything is just a fucking api what the fuck is so hard". When something seems to need a mechanism of its own, look first at
  whether it's an ordinary function, and whether a standard has it already: "if we should already support http api wtf do we need to do
  specially".
- A window, a web page, a command line, HTTP and MCP are ways to reach the same functions. The user has built this twice, in
  ~/git/rhizone/server-less and ~/git/rhizone/fractal. Start from those.
- One rule instead of a list of cases. A special case for each kind of thing drew "oh my fucking god monkeypatches".
- "thin client", and "not fucking vnc": on a phone the UI runs in the page and reacts at once, while data and work stay on the
  computer. "reloading refetching everything is bad": what was seen is kept there, and only what changed is fetched.
- "if the user is allowed to see it/can see it it's not very private anymore right": what a device may see, it may keep, whoever's it is. Whoever
  shouldn't have something isn't handed it. Only a password is never kept, as it isn't there to be shown.

## Interfaces

- "the goal here is the DIP": what uses a thing and what implements it both depend on the interface, and not on each other. It is not "this
  code says what it needs, and anything that fits can be handed in" ("thats not what dip is").
- An interface is a table with functions, never a bare function. "function names should be verbs", and names "should ideally be fully
  self-descriptive".
- What depends on where a thing is from is on the thing: "game.launch()". Its data is hidden in the closure, with no ids or
  addresses for the caller to carry. But not everything one can do with a thing belongs on it: "not necessarily?", "its just dip".
- Nothing empty. "A number that changes over time" was "slop"; for "Action": "is it a useful abstraction".
- "obviously we'd have to be a superset of unshape, pandoc, settings, run-game, steam, ffmpeg, magick etc". The weakest impl doesn't
  decide. What only some can do is Optional (interfaces.md).
- An interface isn't derived from a button ("a button just calls functions") or from what one program offers.
- Existing programs are impls, and the person can choose which. "never exposing raw programs". "swapped out" doesn't mean "delete
  imagemagick". "we wouldnt specialcase nix".
- Use what describes itself instead of bindings by hand: "dbus, openapi, mcp, symbols, manpages, --help, document format/protocol
  formal specs, rfcs, etc etc".

## How it grows

- "asymptotics. 'just' go through a list", "sounds like bad asymptotics :/". Nobody here picks how many there are. "A few dozen, so it's fast enough" isn't a reason: for
  a "few dozen" rules the user said "you mean a few hundred thousand". What is asked often must not get slower with all there is, only with what it finds.
- This isn't a call for benchmarks or for made-up amounts of data. It's about how the work grows, which one can see in the code.
- Known to be wrong: a search in notes reads all of them, `finding.by_looking` and `by_asking` look at each thing, and a folder is searched file by file.

## Things

- "folders are wrong". A file knows no name and no place, and is found by any metadata it has. A folder is a
  special case.
- Files can hold files: "tar, tar.gz, zip, rar, 7z, asar, zstd, jar, exe". That is a way of looking at a file, not a kind.
- "web email is still email, web messaging is still messaging", and "the web isn't just [web thing 1] [web thing 2]".
- "history is just a graph of values". Undo "depends on ***INTENT***".
- There is one way to look for things. Of "by text or by properties", the user said "wtf do you mean two", and of words and conditions as separate things "tf". So a text is a property, too, and
  a condition can leave open which property it's about.
- Pasting works without a target, "nowhere in general", and not in a program for it.

## The UI

- "there is no correct ui", "direct manip applies to the ui itself too", "why would anything have one form".
- "'direct manip' does not mean 'drag and drop and call it a day'", "wysiwyg css + html editor", "diegetic", "dont games do direct manip". On finding out what is under the pointer: "id buffer". "cranking is not direct
  manip".
- On pasting nowhere in particular: "it's just what the mouse hits when there's no window there. nobody really *means* 'put things on desktop' that often. and we shouldnt really have a desktop at all i think". On a pasted
  picture being there "as itself, on the screen the same way a window is now": "on most systems that'd be as an actual window".
- "ms office toolbars SUCK no?", "youd have to rearrange the entire toolbar to get something usable". What is missing today: "lack of marking menus/gestures (hello it's 2026)", "lack of composed actions (vocabulary too big)".
- "its complicated bc what about hover controls near/outside the thing itself". On a menu that can't be seen: "right click?". On touch: "handle + flick?", "what about tapping the handle".
- "i hope none of this gets hardcoded". "what about interact's keybinds architecture": actions, bindings and menus come from ~/git/interact.
- "conventional ui should still technically be possible right".
- "basic ui is still ui yes? how to make it fun is separate question". ARIA is what they named for how elements behave.
- "not ur place to design": where a published pattern exists (ARIA, the platforms' guidelines), use it. How it looks and feels is
  settled with the user, on something they can open.
- "dude i hope we dont manually virtualize": in a page, long lists are the browser's work.
- Searching what is shown (Ctrl+F) belongs to the UI, for everything.
- On texts that wrote themselves into their files: "preserved history doesnt mean write everything all the time no?". On texts that could be changed at once: "seems like text files are editable by default too which is maybe not ideal".
  On crop marks: "idk if that (edit mode) should be default behavior".
- "what if i want to quit the app and have it bring back all the windows next time".
- "why click away from selection (but still in window) no unselect?", "why right click cant close !!". After that: "clicking away unselects but still have blue border". "'new folder' didnt select the folder once it was done".
- "also i prefer transparent background, i guess we should be able to do theming", "transparent bg for transparent images when", "also why previews not rounded corner".

### Settled by using it (December 26)

- A thing opens to be looked at. "edit mode" is one switch for all that can be changed on it, and not the default: of crop marks "idk if that (edit mode) should be default
  behavior", and of texts that they're "editable by default too which is maybe not ideal".
- "preserved history doesnt mean write everything all the time". The history is kept apart, and a file is written when the person says so.
- "i want to quit the app and have it bring back all the windows next time".
- A label says what happens, to what: "what does 'remove' mean here on a picture". Where everybody has a word (Cut, Close), it's that one.
- "i prefer transparent background, i guess we should be able to do theming". A transparent picture has nothing behind it, either.
- "should preserve aspect ratio *unless* a modifier is held maybe?"
- What can be exchanged is a function, and which one is used can be changed for everything, a type, a thing or a spot: how something is shown, how things are sorted ("its just a type of
  sort"), how a picture is interpolated ("what about changing default/current interpolation mode"), what opens a file, which font code has ("not necessarily" fixed-width).
- What only one computer or one version has isn't the measure: "we should support this for all versions of hyprland, + the new wayland version right".
- "my standard setup is fully transparent": how see-through something is goes down to nothing, without a limit for the sake of reading. And of what is empty in a transparent picture:
  "transparent image no have clickthrough" was a complaint.
- A data file (JSON, YAML, TOML) opens as its structure: asked about it, "yes OR depends on size BUT text means you can break syntax". So which one opens first may be decided by a
  function of the file, its size included.
- "super careful about repo size", and "it's kinda fair that we can't fit EVERYTHING in a git repo. just almost everything". Git keeps each version of a library for good, so one is only
  committed when there's a reason. The full FFmpeg for films is fetched or built, with its checksum here. Pictures, databases and all else work in a fresh clone.
- What the program says uses the words that people know from other programs: Reload, Unsaved changes, Drag to move. Of "Once more removes “port” and the comment that belongs to it": "this ui prose
  idk about". The docs and comments here are written in a style of their own; it doesn't belong in the UI.

### Ideas, neither settled nor asked to be built

- "interactive images": "images with hyperlinks in certain areas", "interactive layers", "layered images in general, e.g. paperdoll dress up or scratch off one image to see another
  below", and "multiple layers to scratch off". "you mean images are fields??": an image is a function from a place to a color, so layers, masks, areas that lead somewhere and how deep
  something is scratched off are fields as well. What was scratched off is kept, forgotten or grows back: somebody may "want to scratch it off every time".
- Comparing two versions of a picture: "the standard way is one of those bars you can drag", and "imagine lasso tool mask". Which area shows which version is a field, too.
- Of low priority, by the user's word: "armature, rigging, drawing guides (perspective, ortho etc)" and "midi controllers". A "3d model preview" is wanted, and comes after drawing on the graphics card;
  ~/git/rhizone/unshape has glTF, meshes and rigs.
- "diff tool", and "previewing edits": the same view, of now and before, or of now and what would be.
- "lsp support eventually would be funny". ~/git/rhizone/normalize has a language server of its own, and takes its grammars from arborium.
- Turning and scaling a whole window, momentum, controls dragged "to another monitor for funsies", see-through things that one clicks through "for art references", sounds "for arbitrary
  things", "file bundle".

## Where it runs

- "ideally we must run seamlessly on gnome too", "this all has to work on windows too", "keep in mind every linux + windows + macos method". No system is the normal
  case with the others as exceptions: what a system has of its own is in an impl, and no interface takes one for granted. There's nothing for Windows or macOS yet.

## Safety

- "taking away ambient authority, my beloved". Everything gets only what it is handed, already narrowed.
- "make wrong stuff impossible to the fullest extent possible": no way around the checker, and no `any`.
- The log keeps values and not text ("is logging text..."). Whoever reads it gets the rights that are in it: "that's just ocaps".
  Private content is left out unless asked for.
- An LLM "doesnt belong here", other than as one service behind an interface.

## How to work on it

- Ask what is meant when it isn't clear. "authority laundering": never pass off a conclusion as something the user said.
- "it's safe to assume a llm is probably wrong so the goal here is to figure out how to build things in a way that doesn't fix any decision".
- Look into the user's own projects under ~/git/rhizone before inventing something.
- Nothing is deleted, overwritten or moved without their yes.

## Where it stands, December 26, 2026

There is one program, bin/everything, on the branch everything-program, and the user uses it with their own files: folders, pictures and texts, each as itself in its window. Documents, sound,
films, terminals, notes, tables and the rest are read here, and aren't shown in it yet. Finding has an index that it doesn't use yet. A page can't show real things yet.
examples/, lua/example and bin/loose are what is left of separate programs. What is general in them is moved out, and nothing new may
use them. Whether they're deleted then is the user's decision, and it's open.
