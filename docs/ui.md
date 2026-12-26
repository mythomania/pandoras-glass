# The basic UI layer

It is what lies between the window, drawing and text that exist and a program: elements, layout, scrolling, focus,
selection, controls. It says nothing about how a UI should look or feel.

**Built** in `lua/ui/` are steps 1 to 6 of section 13: elements and groups; input, focus, button, checkbox and text
fields; lists and the scroll bar; several windows and looks; the screen reader; menus, selects and dialogs.
`examples/songs.lua` and `examples/controls.lua` use them. On top of that is a second way to describe a UI, by what there is and by rules for how it
looks, from which a window and a page follow: `web.md`, section 14. The songs use it; the controls are still described as here. What was only tried in the prototype before that, outside the
repository, says *prototype*. What nothing settles and is therefore left to the program is listed in section 15.

How each statement is known: **[T]** tried, here or with the prototype, **[R]** read in the source named, **[C]**
concluded, **[M]** from memory and not looked up. Measured on a Ryzen 9 9900X with the drawing code as it is now (on the
CPU), one thread, while other work ran. The code shown passes the checker; code marked *not built* is a sketch.

## The short version

- **A UI is a function that returns plain data.** The data says what's there: texts, drawings, groups, and views of long
  lists. After a change the function runs again, and the layer finds out what's different.
- **It can be cut into parts.** A part runs again only if something it read has changed. That never changes what is
  shown, only how much is done for it. A program that is one single part works just as well.
- **Things don't know about UIs.** A song list says "this was read" and "this was written" to an object it is handed.
  Any number of UIs can hang on to that.
- **What belongs only to the UI is kept by name:** scroll position, focus, what is chosen, a half-typed title with its
  caret and undo. So it survives when its element is scrolled away, wrapped in something else, or removed and brought
  back, and when the program is started again. [T]
- **A long list has no total height.** The view knows one item and where that stands, and fills up from there. So
  nothing jumps when heights turn out different, and 100,000 items cost as much as 30. [T]
- **What a control does is one record**, from which keyboard, pointer, focus and the screen reader's tree are all made.
  What it looks like is somewhere else entirely. A bar and a dial share one slider. [T]
- **Whoever can't see the screen gets the same UI**, from the same records. Orca reads the examples, and nothing in them
  was written for it. [T]
- **One change among 100,000 songs takes 0.03 to 0.3 ms**, plus 0.1 to 0.2 ms of drawing. Scrolling takes 1 ms per
  frame. The UI needs 2.4 MB at the start and stays below 5 MB, or 6 to 7 while all 100,000 are chosen. [T]

## 1. What an element is

An element is something that somebody other than the code that made it has to be able to point at: layout, to place it;
input, to hit it; the screen reader, to name it; the person, to change it. So it has a place, and can have a name. What
nobody has to point at, like a border or a shadow, is a line in a drawing.

A *kind* exists only where the layer itself has to do something different, because it knows something that no
combination of the others can say:

| kind | what only it knows |
|---|---|
| `text` | its height follows from its width in jumps, and there are positions inside it: a caret, a selection |
| `drawing` | what it looks like: it gets a size and records shapes, text and pictures into `draw.list` |
| `group` | its children, and an arrangement that places them |
| `view` | that it shows a piece of something larger, whose items are made only when they are seen |
| `foreign` | that something else draws there and takes the input, such as another program (`screens.md`). *Not built* |

That's all of them. What is **not** a kind, and why:

- **Row, column, grid, layers** are arrangements: ordinary functions that a group is given. Whoever needs another one
  writes it.
- **Button, checkbox, slider, list** are what an element *does*. That is the field `is`, which any kind can have.
- **Image, icon, line** are drawings.
- **Menus, dialogs and tooltips** are groups that are drawn above the others (`above`, section 4).

Besides these there is the `part`. It isn't an element, but stands for one that is made when it's needed.

The test for a sixth kind: can't it be written as a function that returns the five? If it can, it is one.

```lua
-- An arrangement asks its children how wide they'd be, gives each a room, and puts them somewhere.
--: Room = { w = Number, h = Optional(Number), rtl = Boolean }
--: Child = { widths = Method({}, { Number, Number }), measure = Method({ Number, Optional(Number) }, { Number, Number }), put = Method({ Number, Number }, {}) }
-- Children by number. In a view, one is made when it is asked for.
--: Items = { count = Number, at = Function({ Number }, { Child }) }
--: Arrange = { widths = Function({ Items }, { Number, Number }), place = Function({ Items, Room }, { Number, Number }) }

-- What a view shows: things in an order, by key.
--   key_at(index): nil if there is one but it isn't here yet. Being asked is the time to get it; when it is here, the source
--   changes in what count or key_at reads.
--   index_of(key) -> index, there: if it isn't there, the index of the one that took its place, which can be one more than
--   there are. name(key): what typing finds it by, without making its element.
--: Source = { count = Function({}, { Number }), key_at = Function({ Number }, { Optional(String) }), index_of = Function({ String }, { Number, Boolean }), name = Function({ String }, { String }) }

-- fill(items, room, index, offset): places the items that are seen, and gives the first of them and its offset.
-- by(key, room, seen, index, count): for Key; seen: how many are; index: of the active item, 0 for none.
--: Fill = { fill = Function({ Items, Room, Number, Number }, { Number, Number }), by = Function({ String, Room, Number, Number, Number }, { Optional(Number) }) }

-- What the nearest element around a drawing that has an `is` is at the moment. focused: also the active item
-- of a view that has the focus. by_key: it got the focus by Tab.
--: Status = { focused = Boolean, by_key = Boolean, hovered = Boolean, pressed = Boolean }

--: Box = { x = Number, y = Number, w = Number, h = Number }
-- For a group that is drawn above everything else, and takes no room where it is described: a menu is described in its
-- button, and so has its focus, keys and place in the order from there. The arrangement around it doesn't count it.
--   put(child, around, room): measures it and puts it at a place in the UI. around: the box there of the nearest around it
--   that has an `is`. room: the UI's.
--   away(): something outside of it was pressed; whether what lies there gets the press.
--   With away, or if it is modal, nobody outside of it gets anything from the pointer, and Tab stays inside. Keys that nobody
--   inside takes never go on to what is around it.
--: Above = { put = Function({ Child, Box, Room }, {}), away = Optional(Function({}, { Boolean })) }

-- key: who it is among its siblings; its scroll position and focus are kept under that. Without one, its place among them
-- counts for the moment, and nothing is kept.
-- editor: shows its text, selection and caret, on one line, or broken into lines if it is of several, for which a view
-- goes around it (arrange.whole); stamp: another number if anything in it is different.
-- wide: it takes all the room it is given, as a paragraph does, and not only as much as its longest line. whole: it stays on
-- one line, and what doesn't fit isn't seen.
--: Text = { kind = "text", key = Optional(String), is = Optional(Is), text = String, style = layouts.Wanted, color = Number, editor = Optional(editor.Editor), stamp = Optional(Number), selection = Optional(Number), caret = Optional(Number), wide = Optional(Boolean), whole = Optional(Boolean) }
-- draw(list, w, h, args, status): called again only if draw, args, the size or status differ. So it must not be a function
-- that is made in the part. w, h: 0 for as large as there is room.
--: Draw = Function({ display.DisplayList, Number, Number, List(Number), Status }, {})
--: Drawing = { kind = "drawing", key = Optional(String), is = Optional(Is), draw = Draw, args = List(Number), w = Number, h = Number }
-- one: it counts as the same as the one inside that has an `is`: a press beside that but in here is a press on it, and
-- drawings in here are told how it is. felt: ui.state says whether the pointer is over it, though it has no `is`.
-- clip: nothing in it, except drawings right in it, is seen outside of it less a border on all sides, nor beyond corners
-- that are so round there.
-- as: drawn as one picture, which is let through, turned (radians), scaled, blended or cut as ui.looks has it, with round in logical
-- pixels. It takes the room that it would have otherwise, and lies over what stands beside it, as in a page.
-- last: it lies over all of the others. bare: how wide it is with nothing in it, logical pixels.
--: As = { solid = Optional(Number), turned = Optional(Number), scaled = Optional(Number), blend = Optional(String), cut = Optional(looks.Cut) }
--: Clip = { border = Number, round = Number }
--: Group = { kind = "group", key = Optional(String), is = Optional(Is), children = List(Element), arrange = Arrange, above = Optional(Above), one = Optional(Boolean), felt = Optional(Boolean), least = Optional(Number), bare = Optional(Number), clip = Optional(Clip), as = Optional(As), last = Optional(Boolean) }
-- place: where it stands, from ui.kept, for views that share that; without it, it has one of its own. bar: told what is
-- seen of the whole. waiting(index): what stands for an item that isn't here yet, for sources that have such.
-- grows: it is as high as what is in it, up to the room that it's given, and would like to be as wide as its first item.
-- ends: it is as high as it's told, and its content() is asked for, so what is around it is placed anew when that changes.
-- only: all that is in it, for a view of a single thing (M.only), which is then described right here.
--: View = { kind = "view", only = Optional(Element), grows = Optional(Boolean), ends = Optional(Boolean), key = Optional(String), is = Optional(Is), place = Optional(place.Place), bar = Optional(bars.Bar), waiting = Optional(Function({ String }, { Element })), source = Source, item = Function({ String }, { Element }), fill = Fill }
-- make(given): called again only if it is another function, given differs, or something that it read has changed.
--: Part = { kind = "part", key = Optional(String), is = Optional(Is), make = Function({ String }, { Element }), given = String }
--: Element = OneOf(Text, Drawing, Group, View, Part)
```

A program that gives a table with a wrong field, or forgets a kind when it goes through elements, is refused by the
checker, not at run time. [T]

## 2. How the UI follows from the state

### The small program

`examples/songs.lua`: a list of songs with a search field, a selection, a rename in place, deleting, and undo that says
what it would take back. The songs are in `lua/example/stored_songs.lua`, or only in memory in `songs.lua`, what one window does with them in `song_view.lua`, and
each look in a file of its own. The view asks for songs as a page does over a line, where answers come later
(`javascript.md`, section 4), so one file serves both. The look as a list is about 170 lines. Two of its parts, without the menu of a song:

```lua
local function title(id)
	local song = songs:get(id)
	if view.renames:has(id) then
		local field = view:title(id)
		return { kind = "text", key = "rename", text = field.on.text, style = body, color = INK, editor = typing.wear(field, body),
			stamp = field:shown(), selection = SOFT, caret = CARET, is = typing.edit({ name = "Title", field = field,
			done = function(how) view:close(id, how) end }) }
	end
	return { kind = "text", text = song and song.title or "", style = body, color = INK }
end
--: is_function(title, { String }, { elements.Element })

local function song_row(id)
	local song = songs:get(id)
	return { kind = "group", arrange = ROW, is = view.list:option(id), children = {
		{ kind = "drawing", w = 0, h = 0, draw = mark, args = { choice:has(id) and 1 or 0 } },
		{ kind = "group", arrange = SIDE, children = {
			part("title", title, id),
			{ kind = "text", text = song and song.artist or "", style = small, color = PALE },
			{ kind = "text", text = time(song and song.seconds or 0), style = small, color = PALE },
		} },
	} }
end
--: is_function(song_row, { String }, { elements.Element })
```

What the program doesn't mention, because it comes with the layer: arrow keys, Page Up, Home and End,
Shift and Ctrl for the selection, Ctrl+A, typing a name to get to it, Tab, double press, tap, the caret, moving by words,
scrolling to what is active, dragging the scroll bar, the focus going back to the list after Enter, right to left, large
fonts, copying and pasting, the middle click, the screen reader. Input methods are connected but weren't tried with a real one.

### What a thing has to do

```lua
function Songs:get(id)
	self.changes:read(id)
	return self.by_id[id]
end
-- and wherever it changes something:
self.changes:wrote(id)
```

`things/changes.lua` is a small module of its own and knows nothing of UIs. There are two ways to use it, as there are
two kinds of users:

- **Whoever uses little** (a part of a UI) is noted at each `read`, and told once when one of these is written.
- **Whoever uses much** asks `since(version)`: which keys were written since? `things/sorted.lua`, the songs in the
  order of their titles, does that. So one renamed song means taking one out and putting it in elsewhere, not looking at
  100,000. If too much has happened, the answer is `nil`, and it looks at everything.

**What isn't here yet.** A source can answer `key_at(i)` with `nil`: there is such an item, but it still has to be got.
Being asked is the moment to get it. The view shows what `waiting(index)` describes, and fills again when the source says
that something changed. Tried with a source that is only partly there; the songs are all in memory. [T]

**A history is a thing of its own**, and nobody has to have one. `things/history.lua` keeps steps in words and as data. A
thing that is given one tells it what it did and can take it back; the songs that are only in memory (`lua/example/songs.lua`) also work without. Those in a store have the store's (`store.md`, section 8), which has no limit. It takes a limit in bytes
and forgets the oldest steps beyond it, but never the last one. The example gives it 4 MB, about 6,000 renames. That is
the honest answer to "it grows without limit": what can be taken back has to be kept, so somebody has to say how much
that is worth, and only the program knows. [T]

Nobody has to unsubscribe. A part that goes away is taken out of the notes, and the note goes with its last reader. The
first version left empty notes behind, 17 MB after some use, which I only noticed by measuring. [T]

### Four ways, the same program

This was measured with the prototype; only B was built. I wrote the program four times. A, B and C run on the same layer
and pass the same 14 tests; D has a small runtime of its own and was only measured, not tested.

| | A: describe all | **B: in parts** | C: signals | D: immediate |
|---|---|---|---|---|
| like | Elm, React | Compose, SwiftUI | QML, Solid | Dear ImGui |
| idea | after any change, all that's seen is described again | the same, but only parts that read what changed | built once; each value that can change is a function | runs every frame and draws while it runs |
| lines of the program | 88 | 85 | 85 | 86 |

The same piece, abridged: a row's title that can turn into a text field.

```lua
-- A and B: an ordinary `if`. (B: this function is a part, so it runs alone.)
local field = renames:has(id) and drafts[id]
if field then return { kind = "text", editor = typing.wear(field, body), ... } end
return { kind = "text", text = song.title, style = body, color = look.INK }

-- C: the choice is an element of its own, and everything that can change is wrapped in a function.
signals.when(function() return renames:has(id) end, function() return rename_box(id) end, function()
	return signals.text({ text = song_text(id, function(s) return s.title end), style = body, color = look.INK })
end)

-- D: drawing, input and what follows from it, all in one place.
if renaming == id and on then
	local _, left = im:field("rename", on, 28, y + 6, right - 40, look.INK, look.SOFT)
	if left then ... end
else
	im:text(28, y + 6, song.title, body, look.INK)
end
```

**Measured with 100,000 songs**, 900 × 1200 pixels, 30 rows seen. Milliseconds, median; in brackets without drawing. [T]

| | A | **B** | C | D |
|---|---|---|---|---|
| nothing changed | 0.01 | **0.01** | 0.02 | 0.67 |
| another song chosen | 0.17 (0.10) | **0.09 (0.02)** | 0.11 (0.03) | 1.9 (two runs) |
| a seen song renamed | 0.30 (0.26) | **0.25 (0.20)** | 0.26 (0.20) | 0.92 |
| a song far away renamed | 0.12 (0.11) | **0.10 (0.05)** | 0.10 (0.05) | 0.75 |
| scrolled by 60 pixels | 0.67 (0.10) | **0.70 (0.11)** | 0.73 (0.14) | 1.35 |
| all 100,000 chosen (Ctrl+A) | 16 | **15** | 14 | not measured |
| first letter of a search | 12 | **15** | 14 | 13 |
| memory of the UI | 6.3 MB | **6.4 MB** | 6.9 MB | 5.5 MB |

**The same with 3,000 rows seen at once** (21,000 to 42,000 elements), without drawing:

| | A | **B** | C |
|---|---|---|---|
| another song chosen | 20 | **5.6** | 11 |
| a seen song renamed | 18 | **2.4** | 2.8 |
| first two frames | 341 | **374** | 491 |
| memory | 135 MB | **145 MB** | 199 MB |

What follows from that:

- **With a list that only makes what's seen, all of A, B and C are fast enough.** What saves the time is the view, not
  the way the UI is described. Whoever says otherwise has to have a lot on the screen at once.
- **With a lot on the screen, A takes longer than a frame at 60 Hz** for one change, and B doesn't. A map, a score or a
  table on a large screen does have thousands of elements.
- **C isn't faster than B here**, needs a third more memory, and asks more of the author: a value read while building is
  never read again, and nobody says so. In B the same line is right wherever it stands.
- **D can't do two things that are settled.** A screen reader has to find elements that aren't being drawn, and rows of
  different heights need something that remembers them. It also redraws everything each time: 2.1 ms at double density
  with nothing changed.

**So B**, and in such a way that A is the special case with one part. One can begin without thinking about parts, and
divide where measuring says so. That doesn't alter the result, and this can be checked: `UI:missed()` makes every part
once more and compares, as descriptions are plain data. `ui/trial.lua`, with which
programs are tested without a window, asks it after every step, and also whether two elements have the same name. So no
test has to think of that. [T]

**Against B:**
- A thing that forgets a `read` leaves something old on the screen. The check finds that only where a test goes.
- A drawing function that is made inside a part is a new one each time, so it is drawn each time. The same check found
  this in my own program.
- At 30 rows, parts save less than a tenth of a millisecond. Were it only for lists, A would be the simpler design.

## 3. What belongs only to the UI

**The rule for who holds it:** if another UI of the same thing should show it too, it belongs to the thing. Otherwise to
the UI.

| what | who holds it | until when |
|---|---|---|
| scroll position, focus | `ui.kept`, by name | forever, unless it is at the start |
| how large a plane is shown | a `Plane` from `ui.kept` | forever, unless all of it is seen |
| which items are chosen, which one is active | a `Choice` from `ui.kept` | the program lets go of it |
| whether the focus came by keyboard, so that it is shown. A window begins like that; `web.md`, "Who has the focus at first" | `ui.kept`, with the focus | |
| whether a menu or select is open | the `Menu` or `Select`, one for each UI | it is closed; not kept |
| a half-typed text with its undo and caret | a `Field` from `ui.kept`, by the id of the song | the rename ends |
| a running gesture | the layer | the gesture or its element ends |
| the title of a song, and what was done to it | the songs | |

**After a restart** everything is as it was. `kept:out()` gives all of it as plain data, and `kept.new(saved)` takes it
back. The layer never writes a file; that is up to the program. The examples put it into their store (`store.md`, section 8), and
`things/plain.lua` turns it into text that a person can read. A test takes the state out in the middle of a rename,
starts a new UI with it, and compares the two pictures: they are the same to the pixel. Undo then takes back what was
typed before the restart. [T] What it looks like, shortened:

```lua
{
	["focus"] = { [""] = "/list/found winter/6f23…/title/rename/field" },
	["places"] = { ["/list/found winter"] = { ["key"] = "6f23…", ["index"] = 102, ["offset"] = 111.76 } },
	["choices"] = { ["songs"] = { ["active"] = "6f23…", ["from"] = "6f23…", ["keys"] = { "6f23…" } },
		["renames"] = { ["keys"] = { "6f23…" } } },
	["fields"] = {
		["search"] = { ["text"] = "winter", ... },
		["rename/6f23…"] = { ["text"] = "Half a ti", ["anchor"] = 9, ["caret"] = 9, ["affinity"] = "down",
			["done"] = { ... }, ["undone"] = {} },   -- three steps: “Half ”, “a ”, “ti”
	},
}
```

Passwords are never in it, and neither is a text that an input method is still composing.

**The same in another form, or a second view?** Only the program knows which one is meant, and it says so by the name:

```lua
local choice, place = kept:choice("songs"), kept:place("songs")    -- another form of the same: chosen songs and place come along
local second = kept:under("second")                                -- a second view: everything in it starts fresh
local choice, place = second:choice("songs"), second:place("songs")
```

Two UIs that share a place and are both seen go along when somebody scrolls in one of them. [T]

**Who somebody is follows from names alone.** An element with a `key` has the path of the named ones around it. Those
without a name don't count. I first counted all of them. Then putting a frame around a list made it another list, and it
lost its place. Now it keeps place and focus. [T]

What happens then, tried except where marked:

| | |
|---|---|
| **Its item is scrolled out of sight** | Without the focus, the element is dropped, and what is kept by name stays. With the focus, it stays made and still gets the keys. |
| **It moves elsewhere in the list** | Same name, so it's the same one, with everything. |
| **It disappears while it has the focus** | The focus goes back to where it came from, or else to the nearest around it that can have it. |
| **The active item of a list is deleted, or a search leaves it out** | The one that took its place is active, so keys go on from there. It isn't chosen: Delete acts on what is chosen, and nothing is (section 6). |
| **It comes back** | A view stands where it stood. A deleted song that undo brings back is chosen and active again, as nobody had changed that. |
| **The UI is another list now** | It gets another name. In the program, what a search found is `"found mirrors"` and begins at the top. Clear the search, and `"songs"` stands where it was. |

**Two looks of the same** share the behavior and the things. The songs have two as data, in `lua/example/song_looks.lua`, over one description. But
two descriptions work as well: the first version had them, and they didn't know of each other. What made one of them the other form of the same view was that they used the
same names, "search" for the field and "list" for what is around the songs. Then a half-typed search, what is chosen, the
focus and the place go along when the form changes. Another window is `kept:under("2")` and starts fresh. Both were tried,
also a restart with two windows in different forms. [T]

**Against it:** names have to be given, and be different. Two of the same name would share what's kept. The layer
notices when it makes the second one, and says so. And what is kept for a name that never comes back stays until the UI
ends. For places of views that's a few dozen bytes each; drafts are cleared by the program.

## 4. Layout

**One pass.** Each element is told how much room there is and answers how much it takes. Who arranges can ask three
things:

```lua
widths()       -- how narrow it can be, and how wide it would like to be
measure(w, h)  -- take this much room (h may be left open); returns what it takes
put(x, y)      -- stand here
```

- **Text that wraps:** `widths` gives the longest word and the longest line, `measure(w)` the height at that width.
  That's what `text.layout` already has.
- **Sizes that depend on each other** are the arrangement's to settle, as it sees all children: `row` lets those give
  way that can, each in proportion. A table needs widths shared between rows. For that, an object that all its rows hand
  to their arrangement (*not built*).
- **What stays, isn't computed.** An element that's given the same room as before answers from memory. If the size of
  something changes, all around it is arranged again, up to the next view, since nothing in a view changes its size.
- **How the room is shared is said by the arrangement**, `arrange.row(12, { 1 })`, not by the child. In the first
  version a child had a `share`, and it went wrong at once: the same number meant the width to one and the height to the
  next.
- **Right to left:** arrangements get it as part of the room, and mirror. What a drawing paints it has to mirror itself.
- **Large fonts:** all sizes of text go through the person's scale. Nothing else has a fixed height. Tried at 2. [T]

**Not a constraint solver.** Cassowary keeps linear relations true, even if they are given in any order. But the height
of wrapped text isn't linear in its width, conflicts only show while running, and what a change costs can't be seen from
the outside. [C] Where somebody needs one, it can be written as an arrangement.

### Scrolling without a jump

The view keeps `{ item, how far it is from the top }`, and nothing else. It places that one, then what comes after it
until the view is full, and what comes before.

- There is no height of everything, so none that could turn out wrong. 41 items above got other heights later, and what
  was seen stayed to the pixel. [T]
- **Which item it holds on to:** the one with the focus or the active one, as long as it's seen, otherwise the first
  whose *start* is seen. I had the first one seen at all, and the test found the mistake: it can still grow, and then
  moves everything below. [T]
- Compose does it nearly like this (first visible item and offset, by key). QML estimates, and its documentation warns
  that the scroll bar may skip. Browsers scroll first and correct afterwards ("scroll anchoring"). [R]

**The scroll bar** is a drawing with a record, like any control. A `Bar` (`ui/bar.lua`) lies between it and the view, and
neither knows the other: the view says what it shows, the bar says where to go. Dragging keeps the thumb under the
pointer at the place where it was grabbed. What a press beside the thumb does is up to the program (section 15). [T]

**Both ways.** A view can hold its place to the side as well, from the side where the person begins to read. Only the arrangement of a plane gives one: it has
a single item, as large as the plane is shown at the moment. When that changes, a place in it stays where it was: the one under the pointer, else the
middle. `ui/plane.lua` calculates that, and the page asks the same module, so both end up at the same pixel. [T] A bar takes up room, so one can
make the other necessary; both come only where they are.

**What was chosen elsewhere is brought into sight** on a plane as in a list, as little as it takes; what is larger than the room is not moved as long as it fills it. The
mark that was pressed stays where it is, under the pointer.

**A large picture** is a drawing that is told which part of it is seen (`parted`). `picture/large.lua` then reads all of it once, as sharp as it fits into the
view, and beyond that only what is seen, with a quarter more on each side, as sharp as the screen shows it. Until that is there, what there is already
stands in its place. So one of 4,000 by 6,000 pixels never takes more room than a few screens. [T]

**An area of a plane,** such as what is to be marked on a scan, is drawn by dragging, by a press on each of two corners, or by keyboard; `web.md`, section "A plane", says how.

**Against it:**
- **The scroll bar** only knows items: from where to where of 100,000 the view shows, as parts of the whole. With very
  uneven heights it moves unevenly, and there is no "5,000 pixels from the start". In a view of one single item, such as a
  long text, it goes by that item's height.
- **An item taller than the view** is only held at its start. A long article has to be a view of paragraphs.
- **Scrolling further than one view in one step** takes the rows on the way to be as high as those before them. Nothing
  that was seen is seen afterwards, so nobody can tell; but scrolling the same way back can end a few pixels off if the
  heights differ a lot. The prototype made every row on the way: 7 ms for 5,000 pixels instead of 2.6.

### Above the others

A menu belongs to its button for focus, keys and the screen reader, but is drawn above everything. So it is described
inside the button, as a group with one more field:

```lua
above = { put = arrange.below, away = function() menu:hide() return false end }
```

- **`put(child, around, room)`** measures it and says where it goes. It is an ordinary function like an arrangement.
  `arrange` has `below`, `beside` (submenus), `at(x, y)` and `middle`. The first two go to the other side if there is
  only room there, and all of them stay inside the window, as xdg-shell's positioners do.
- **`away()`** is called for a press outside, and says whether what lies there gets the press too.
- With `away`, or if `is.modal` is set, nothing outside gets anything from the pointer, and Tab stays inside. Without
  either it is only drawn above the others, like a tooltip.
- **Keys never go on to what is around it.** Otherwise Delete in the menu of a song would delete songs.
- **When it goes,** the focus goes back to who had it before, or to what it belongs to. That is also why it is described
  inside of that: after a restart nobody remembers who had the focus before.

[T] for all of it, except a tooltip.

**Against it:** it can't be larger than the window. Under Wayland that needs a surface of its own (`xdg_popup`). The
window can open those now (`win:open_popup`), but menus don't use them yet. And a view inside of it has to be given its height, as a view has none of its own.

## 5. Input

| | who gets it |
|---|---|
| **a press** | the innermost one that takes presses, when it's let go. If the pointer has left it, or it has gone, nobody. |
| **a drag** | who has `drag`, from the moment it is pressed: the scroll bar. What can be pressed as well, such as a plane, once the pointer moved 4 pixels. Choosing text and scrolling by finger begin once the pointer moved 4 pixels (finger: 10), and from then on nobody was pressed. Moving things by hand is *prototype*. |
| **a finger that moves** | whatever comes first from the inside out: something that can be dragged, or a view, if it's more down than across |
| **the right button, the menu key, Shift+F10** | the innermost one that has a menu (`context`), at the pointer or under the active item |
| **the wheel** | the innermost view that can still go there; over a scroll bar, the view of that bar. It keeps it until there's a pause of 150 ms, so what's around doesn't take off at its end. With Shift it goes to the side. With Ctrl it makes what has `zoom` larger and smaller, which is a plane |
| **the pointer as it is** | an element with `point` is asked first, before pressing, dragging, scrolling and menus, for all buttons and also while none is held. Who takes a press gets everything until that button is let go. For what has its own way with the pointer, such as a program in a terminal |
| **keys as they are** | `keeps(e)` of what has the focus: this key goes to its `key` before copying, pasting and the menu are made of it. It can take Tab, too; Ctrl+Tab then goes to the next element |
| **copy, cut, paste** | from who has the focus outward, the first that has something to copy or takes text |
| **a key** | the input method first, then who has the focus, then whoever is around it, step by step, up to the edge of a menu or dialog. If nobody has a use for the arrows or Page Down, a view around scrolls, as in browsers, to the side as well if it can. Tab last. |

**When the UI changes during a gesture:** a gesture belongs to a name, not to an element of that moment. Three rules
came out of tests, and each was wrong before. [T]

- A song that moves away under the pressed button isn't pressed, and neither is the one that took its place.
- **Each event meets a UI that is up to date.** Several come between two frames. Without this, the wheel worked on the
  state from before the click, and the list jumped back.
- **A drag keeps talking to the function that it began with.** The slider is described anew with each value. "What was
  it before?", for Escape, can only be known by the function from the start.

One more from the real window: a press gave the list the focus, the list then made its first song active, scrolled
there, and the pressed song was gone. So the one who gets the focus is told whether it came by a key.

**Undo isn't in the layer.** Ctrl+Z is a key like any other. A text field takes it for what was typed in it, as text
fields do everywhere; everything else is up to the program. The song program puts it at its outermost element, for the
songs, and shows on its buttons what they would take back. The words come from the songs, so every UI says the same. [T]

**Selection.** Of items: a `Choice`, a set of ids. Choosing 100,000 takes 20 ms and is still right after sorting. "From
here to there" would be quicker, but mean other songs after a rename. Of text **across elements** (*not built*): two
positions, each `{ path, byte, side }`, held by the group within which one can select. The order is that of the
description. The text of items that aren't made comes from the source of the view, so copying works beyond what is seen.

**Tab** stops once at each control, and arrow keys go on inside it. Which way an arrow goes is known by the arrangement:
in lines, Down is the next item, among tiles it is the one below. The list itself doesn't know that it is shown as
tiles.

Touch was tried through the input layer only. The window has touch events now, which the UI layer doesn't ask for yet. Of two fingers on a
touchpad that make something larger, not even the window hears yet (Wayland's `zwp_pointer_gestures_v1`).

### Chosen, and active

The user found this: choose some songs, take one out again with Ctrl+click, press Delete, and the one taken out was
deleted. The list had taken the active song when that one wasn't among the chosen ones. Two things that mostly coincide
had been mixed up, so there is a rule now: **what acts, acts on what is chosen. The active item is only where the keys go
on from.** `list:chosen()` is the only thing that a program gets to act on, and with nothing chosen nothing is done. [T]

| key | what it does | source |
|---|---|---|
| arrows, Home, End, Page Up and Down | move, and choose only that one | ARIA practices, list box, the way where moving also chooses |
| with Ctrl | only move | same |
| with Shift | choose from where the range began | same |
| Ctrl+Space | takes the active one in or out | same |
| Shift+Space | up to the active one | same |
| Space | chooses only the active one | GTK 4's list |
| Ctrl+A | chooses all | same as the first |
| letters | go to the next name that begins like that; a pause of 1 s begins anew | same; the pause is Chromium's |
| Enter | the program is given what is chosen | Nautilus; Dolphin takes the current one if nothing is chosen |
| Delete, F2 | belong to the program; the song program does the same | Nautilus, Dolphin, Thunar |

A drawing is told whether its item has the focus, chosen or not. In the example an item that is chosen is blue, and the
active one has a frame.

## 6. What a control does, apart from its look

Built are `button`, `checkbox` (also with a third state), `edit` (of one line or several), `scroll_bar` and `dialog` in
`ui/behaviors.lua`, what unfolds and links too, `ui/radios.lua`, `ui/list.lua`, `ui/menu.lua` (with submenus, items that are on or off, and as a context menu) and
`ui/select.lua`. The slider here is from the *prototype*.

Their keys are those of the ARIA practices, with two differences. An open select has the focus itself, as in GTK, while
in the practices it stays on the button. And a press elsewhere closes a select without taking the value, as in every desktop and browser; the example in the practices takes it.

**Submenus** open and close by the pointer as follows, in windows and in pages by the same code (`ui/menu.lua`):

| | what happens | others |
|---|---|---|
| resting on an item with a submenu | it opens after 250 ms (`REST_MS`). Nothing in it is active until one points at it or presses → | GTK at once, web libraries 100 to 200 ms, Qt 256, Chromium and WinUI 400 [R] |
| a click with the mouse | opens it at once, and never closes it: a click just after resting was meant to open it | all of these [R] |
| a tap by finger, a press by a screen reader | opens it, or closes it if it's open | [Base UI](https://github.com/mui/base-ui/pull/5824) since September 2026, as with TalkBack there was no way to close it [R] |
| resting on another item | that one is active and the submenu closed, after the same time | |
| going into the submenu across other items | it stays, as long as each move leads into the triangle between where the pointer was and the near edge of the submenu. Each such move begins the 250 ms anew, so whoever stops on the way is resting there | [Radix](https://github.com/radix-ui/primitives/blob/main/packages/react/menu/src/menu.tsx) and Ariakit have the triangle too, with a limit of 300 ms in Radix; React Aria takes the direction, with 1,000 [R] |
| Escape | closes only the submenu, wherever the pointer is. It doesn't open again until the pointer has left the item | [WCAG 1.4.13](https://www.w3.org/WAI/WCAG22/Understanding/content-on-hover-or-focus.html), which names submenus: they can be closed without moving the pointer, it can go into them, and they stay until one goes away [R] |

The menu needs three things for that from whoever shows it: `entered(at)` with the place of the pointer and the boxes of what is open, `left()`, and `ui/timer.lua` run with the time.
It was tried with a real pointer on a hidden screen, and with 100,000 random steps in LuaJIT, Node, Chromium and Firefox, which came to the same. [T]

A behavior is a function that returns the record for `is`. It draws nothing and knows no element.

```lua
-- A number between two others: ARIA's slider. at(x, y, w, h): which part of the way a point means, 0 to 1. Only the look
-- knows that; everything else is the same for a bar and for a dial. set is called for each step on the way.
--: SliderOptions = { name = String, value = Number, min = Number, max = Number, step = Number, rtl = Boolean, at = Function({ Number, Number, Number, Number }, { Number }), text = Function({ Number }, { String }), set = Function({ Number }, {}) }

function M.slider(o)
	--: is(o, SliderOptions)
	local before = o.value
	local function set(value)
		--: is(value, Number)
		value = o.min + math.floor((value - o.min) / o.step + 0.5) * o.step
		o.set(max(o.min, min(value, o.max)))
	end
	local range = { value = o.value, min = o.min, max = o.max, step = o.step, set = set }
	--: is(range, elements.Range)
	local along, large = o.rtl and -o.step or o.step, max(o.step, (o.max - o.min) / 10)
	local steps = { right = along, left = -along, up = o.step, down = -o.step, page_up = large, page_down = -large }
	--: is(steps, Map(String, Number))
	return {
		role = "slider", name = o.name, value = o.text(o.value), range = range, focusable = true,
		key = function(e)
			local by = steps[e.key or ""]
			if by then set(o.value + by) elseif e.key == "home" then set(o.min) elseif e.key == "end" then set(o.max) else return false end
			return true
		end,
		press = function(p) set(o.min + o.at(p.x, p.y, p.w, p.h) * (o.max - o.min)) end,
		-- Taken back, it is what it was before.
		drag = function(d)
			if d.phase == "cancel" then set(before) else set(o.min + o.at(d.x, d.y, d.w, d.h) * (o.max - o.min)) end
		end,
	}
end
--: is_function(M.slider, { SliderOptions }, { elements.Is })
```

Two looks of it, a bar and a dial. They share nothing, not even which way the hand moves:

```lua
-- One number, two looks. Neither knows of the other, and neither says anything about keys, focus or screen readers.
local behaviors = require("ui.behaviors")
local elements = require("ui.elements")

local M = {}

--: Look = Function({ elements.Person, Function({}, { Number }), Function({ Number }, {}) }, { Function({ String }, { elements.Element }) })

local function bar(list, w, h, args)
	list:fill(0, h / 2 - 3, w, 6, 0xffc3c9d4)
	list:fill(0, h / 2 - 3, w * (args[1] or 0), 6, 0xff2f6fde)
end
--: is(bar, elements.Draw)

function M.bar(person, get, set)
	return function()
		return { kind = "drawing", key = "volume", draw = bar, args = { get() / 100 }, w = 0, h = 40, is = behaviors.slider({
			name = "Volume", value = get(), min = 0, max = 100, step = 5, rtl = person.rtl, set = set,
			at = function(x, _, w) return x / w end, text = function(v) return v .. "%" end }) }
	end
end
--: is(M.bar, Look)

-- From lower left over the top to lower right, three quarters of a circle.
local FROM, TURN = 0.75 * math.pi, 1.5 * math.pi

local function dial(list, w, h, args)
	local points, r = {}, math.min(w, h) / 2 - 12
	--: is(points, List(Number))
	for i = 0, 40 do
		local a = FROM + TURN * (args[1] or 0) * i / 40
		points[2 * i + 1], points[2 * i + 2] = w / 2 + r * math.cos(a), h / 2 + r * math.sin(a)
	end
	list:round_rect(0, 0, w, h, w / 2, 0xff12100e)
	list:stroke(points, 12, 0xffffc914)
end
--: is(dial, elements.Draw)

function M.dial(person, get, set)
	return function()
		return { kind = "drawing", key = "volume", draw = dial, args = { get() / 100 }, w = 200, h = 200, is = behaviors.slider({
			name = "Volume", value = get(), min = 0, max = 100, step = 5, rtl = person.rtl, set = set,
			at = function(x, y, w, h)
				local a = (math.atan2(y - h / 2, x - w / 2) - FROM) % (2 * math.pi)
				-- The gap at the bottom belongs to the nearer end.
				if a > TURN then return a - TURN < (2 * math.pi - TURN) / 2 and 1 or 0 end
				return a / TURN
			end, text = function(v) return v .. "%" end }) }
	end
end
--: is(M.dial, Look)

return M
```

The same goes for the song list: its second look shows it in several columns. It uses the same list, and got all the
keys, now in two directions. Renaming in one window shows in the other. [T]

**The rule for the line between them:** a behavior may ask the look for geometry (`at`), never decide it. If a look
needs to know whether its control is focused, by Tab or not, hovered or pressed, its drawing is told when it is drawn.
Then only that drawing is made again, and not the part.

**Against it:** `Is` has 28 fields, and a control needs a handful of them. This is the place where a list could grow at
random after all. So it has a rule too: a field is added only if AT-SPI has a word for it, or if input can't be decided
without it.

## 7. What a screen reader sees

The same description, nothing extra. Every element with an `is`, and every text, is a node; groups without one are left
out, and their children take their place. `ui/meaning.lua` makes this and knows no protocol; `ui/atspi.lua` speaks AT-SPI.

- **It is made when somebody asks**, not with each frame. If no screen reader runs, it costs nothing, and a program
  without an accessibility bus starts as well. A session bus that never answers delays the start by a quarter of a
  second. [T]
- **Also for what isn't on the screen.** The list has 100,000 children, and the 50,000th says its title and "50,001 of
  100,000", without an element being made: its description is only data. Pressing it calls the same function as a click,
  and it can be scrolled into view. Asking for the name of one takes under 1 ms, with both sides of the bus. [T]
- **Over AT-SPI** each node is an object on D-Bus, with its path as the address: `Accessible` and `Component` for all,
  `Action` for `press`, `Selection` for `choice`, `Value` for the scroll bar, `Text` and `EditableText` for fields, `Table` and `TableCell` for tables.
- **A list whose items have cells is a table** (`list:grid()`, `list:row(key)`), as nothing that is typed into can stand in an `option`. Orca then says "table
  with 100000 rows 3 columns" instead of "multi-select list with 100000 items", and no longer "not selected" at the first. Without the interface `Table` it says nothing at all. [T]
- **What changed is only told if somebody listens,** and then only of the focus, the text being typed in, the window, and
  what this somebody has asked about before.

Tried in a private session without sound, on a private bus:

| | with |
|---|---|
| name, role, states, places, children, asking for item 50,000, pressing, choosing, scrolling, reading and changing text, moving the scroll bar, events | a client on libatspi, the library that Orca uses |
| what it says when one goes through the songs, renames, opens menus, selects and a dialog, and presses a checkbox | Orca 51, by the log of what it would have said |
| Orca's own keys, reading letters aloud while typing, braille, reading with the mouse | *not tried*; Orca needs a compositor that hands it the keys |

Two things came out of Orca's log. It reads every child of a list box to count them, unless the list says its size, so it
does. And for what is chosen it goes through all children if there is no `Selection`.

**Against it:** with 100,000 songs chosen, whoever wants to hear all of them asks 100,000 times. A menu that `context`
opens has no action of its own in AT-SPI; one gets there by its key.

AccessKit goes the other way: the program pushes its whole tree, then all changes, and says itself that this needs ids
that stay the same. GNOME's Newton does so per frame, and expects trouble with the speed of large documents. [R] Being
asked is a better fit for long lists; pushing would save round trips. `ui/meaning.lua` can serve both.

**The page says the same,** in role, name, value and state; `tests/page_test.lua` compares both (`web.md`, section 14). That includes the names of a table's columns:
`is.columns` has them, and each cell says to which it belongs.

**Against it:** a drawing says nothing by itself. Who paints a chart has to say what's in it, or have elements lie on
it. The layer can find drawings that take input and have no name, and should refuse them.

## 8. Motion

*Prototype.*

- **The display is in charge of time.** It says when a frame will be *seen*, and what moves is computed for that moment.
- **The layout is always at the goal.** A movement is only an offset in drawing, from where it was to where it is, going
  to zero. So nobody has to wait for one: the next key press works on the new state.
- **The pointer hits what one sees**, so where it's drawn. The screen reader gets the goal.
- **Interrupting:** a movement is two functions of time, where it is and how fast. A new one begins there and as fast as
  that. Tried in the middle of a movement: no jump, neither in place nor in speed. [T]

```lua
-- For an element's `moves`.
function M.gliding(stiffness)
	--: is(stiffness, Number)
	return function(distance, before, now)
		if before and now < before.ends then
			return M.spring(distance + before.value(now), before.speed(now), now, stiffness)
		end
		return M.spring(distance, 0, now, stiffness)
	end
end
--: is_function(M.gliding, { Number }, { elements.Moves })
```

The layer only has the hook `moves`; without it, nothing moves. If the person doesn't want motion, all of it is at its
goal at once. As movements are functions of time, the display can go on with them while the program is busy, as
`screens.md` wants. For now the program draws them.

What disappears could still be shown on its way out, as a picture without input (*not built*).

## 9. What the layer has for changing the UI itself

*Prototype*, except for the last one.

Not how that's done, only what it needs:

- **From a point to its origin:** `UI:drawn_at(x, y)` gives the path. Its beginnings are the parts it's in, and each
  part has a function that made it. [T]
- **A description is plain data.** It can be shown, compared, saved, and changed by a function.
- **Changes on top:** `UI:change(path, f)`. From then on what this part returns goes through `f`. Tried on a running UI
  with a half-typed title: each row got something added, and text and focus stayed. [T]
- **State isn't in the part**, but kept by name. So a part's function can be exchanged for another while it is in use.
  [C]
- **A mistake stays where it is.** If a part fails, what it showed last stays, the error is noted with it, and the
  others go on. [T]

## 10. What it costs, and what speaks against it

In milliseconds, with drawing, 100,000 songs, 900 × 1200 pixels. [T] Drawing itself has become slower since the
prototype was measured, as the pixels are now checked memory.

| | median | 95% are below | without drawing |
|---|---|---|---|
| another song chosen | 0.12 | 0.4 | 0.03 |
| a seen song renamed | 0.48 | 0.8 | 0.30 |
| a song far away renamed | 0.17 | 0.3 | 0.09 |
| one song deleted | 1.8 | 3.6 | 0.44 |
| scrolling by 60 pixels, 6,000 frames | 1.0 | 4.4 (longest 11) | 0.16 |
| the same at double density | 3.1 | 5.9 (longest 12) | |
| scrolling by 5,000 pixels at once | 2.6 | 16 to 19 (longest 35) | 1.5 |
| all chosen (Ctrl+A) | 20 | 43 | 19 |
| first, second letter of a search | 13, 6 | 17, 10 | 11, 5 |
| dragging the scroll bar | 4.4 | 29 (longest 49) | |
| typing the beginning of a name, near and far away | 28, 52 | 42, 57 | |
| start: songs and index 200, first two frames 27 | | | |

**Since the songs are described by `web.md`,** the same is measured again, before and after in turn, four runs each, while the machine had 25 other things to
do. In milliseconds of processor time, median of the runs:

| | before: median, 95%, longest | after |
|---|---|---|
| another song chosen | 0.17, 1.2, 5 | 0.22, 1.5, 4 |
| a seen song renamed | 0.46, 1.9, 6 | 0.47, 2.0, 6 |
| scrolling by 60 pixels | 1.5, 3.7, 9 | 1.3, 3.4, 9 |
| scrolling by 5,000 pixels at once (mean instead of median) | 2.3, 8, 38 | 2.1, 8, 33 |
| dragging the scroll bar | 3.0, 21, 36 | 2.9, 16, 33 |
| tiles, scrolling by 60 pixels | 2.3, 6, 13 | 2.9, 7, 15 |
| first two frames | 47 | 39 |

That is the same but for the tiles, which now show Undo and Redo as well and have one more place to compute in each. Memory is the same, too: 54 MB at the start,
of which nearly all are the songs and their index, and up to 137 MB while scrolling far. [T] With `collectgarbage("setstepmul", 100)` the longest frame while dragging was 29 instead of 33, but far scrolling
took 12 instead of 8 at 95%, and memory went up to 161 MB. So it stays as it is. [T]

The machine was too busy to measure what came last in the first table. All of the above took two to six times as long then, and so did
these: opening a song's menu 2.8, from the list to the tiles 50 to 75, a second window 400 to 1,300, as each window has
its own index of the songs. That index takes 6.5 MB.

- **Memory:** 2.4 MB for the UI at the start, without the picture of the window (4.1 MB at this size), which the first
  version of this document counted with it. What grew by 4 MB while measuring was mostly the set of chosen songs: after
  Ctrl+A it held 100,000, and a Lua table never gets smaller. It is a new table now whenever other songs are chosen, so
  all chosen is 6.1 MB, and then one chosen 3.1. The rest is lists that have a limit: what changed lately (0.4 MB), the
  steps of undo in the search field, pictures of letters. In 16 rounds of 3,000 changes and 30 searches each it went up
  to 4.5 MB, stayed there from the 13th on, and then fell to 3. What was done to the songs wasn't
  limited then; now it is (section 2). [T]
- **The garbage collector** is behind the slowest frames: without it, 95% of the 5,000-pixel steps take less than 3.7
  ms. A short laid out text makes 14.6 KB of garbage (it was 27). A frame while dragging the scroll bar, with about 34 new rows, makes 1.9 MB,
  one in which another song is chosen 180 KB.
- **Search and "choose all" take longer than a frame** at 120 Hz: 13 to 20 ms for 100,000. It's the scan, not the UI,
  and was the same in all four ways. For a million it has to be cut into pieces or be a real index.
- **With 24,000 elements, a frame takes 5 ms even if nothing in it changed**, as all are walked through. A frame is only
  drawn when something happened, but this can be better.
- **Conventions a checker can't see:** noting reads, giving names, making drawing functions outside. All three are found
  by `ui/trial.lua`, where a test goes.
- **8,500 lines** so far, 1,450 of them for screen readers and 2,400 for `web.md`.

**Not tried at all:** `foreign`, tables, text selection across elements, views within views, a real input method, touch in
a window, drawing by the GPU.

**In a window:** the program ran in a private headless sway with a virtual mouse and keyboard, also with text at double
size and from right to left: searching, scrolling, double click, renaming, deleting, closing in the middle of a rename,
starting again, going on typing, undo; dragging the scroll bar; two windows and both looks; menus, selects and the
dialog. While nothing happens, two windows use no processor time at all. The title bar for compositors that draw none was tried on the tests' own
compositor.

## 11. What others solved, and what they're stuck with

| | solved | stuck with |
|---|---|---|
| **QML** | what depends on what is found out by itself | assigning a value silently removes the binding ("common cause of bugs"); "state should never be stored in a delegate" [R] |
| **SwiftUI** | the parent offers, the child decides; springs that keep their speed when interrupted | identity by the place in the code: another branch of an `if`, and the state is gone [R] |
| **Compose** | reads are noted per phase; the list's place is item and offset | in lists, state goes by position unless one gives a key [R] |
| **Flutter** | one pass for layout, constraints down and sizes up; the gesture arena | asking for natural sizes needs an extra walk; "global keys" for moving something [R] |
| **Zag, Ark UI** | behavior apart from looks, for several frameworks | is tied to the DOM and its attributes [R] |
| **React Aria** | one "press" for mouse, finger, keys and screen reader, called off when scrolling | the same [R] |
| **AccessKit** | one tree for all systems | see section 7 [R] |
| **Cassowary** | relations in any order | text that wraps; see section 4 [M] |
| **Flexbox** | sharing out room in one direction | many rules that act on each other, properties on the child that mean something only to the parent [M] |
| **Dear ImGui** | no state to keep in step, very little code | lists of even height; no tree for a screen reader [R] |
| **Elm** | the UI is a function of the state, nothing else | `lazy` compares by reference, so it's easily without effect [R] |
| **Adapton, Salsa** | doing again only what's needed, even in long chains | bookkeeping: Salsa took about 300 ms just to check that nothing had changed in the standard library, until it had "durability" [R] |
| **Morphic** | everything on the screen can be taken in hand and changed while it runs | object and look are one, so there is no second UI for the same thing [R; the last part C] |

**Druid, Xilem, Masonry**, as their authors wrote most openly about it [R]:

- Druid's "lens", which showed each widget its piece of the state, was "confusing", and all state had to be cloned and
  compared. Here a part reads what it wants.
- An experiment that ran like immediate mode over a tree that is kept was dropped for "state tearing": half of the UI
  showed the old state. Here every description is made after the change, never during it.
- What forced them to begin anew was always the same: several windows, screen readers, long lists that make only what's
  seen, and asynchronous work. Their advice is to begin with these. Lists and the tree for screen readers are therefore
  in the first prototype. The other two aren't, see section 13.
- The set of widgets should not depend on the way they are described. Here A, B and C ran on the same elements, tree and
  behaviors.

## 12. What to take from `interact`

I compared the 23 controls with the ARIA Authoring Practices, by reading their key bindings and the transcripts of
earlier runs in a browser. Their tests: 357 pass, 2 fail because Firefox and WebKit aren't installed here. [T]

| | |
|---|---|
| **As they are** (keys and states match) | button, toggle button, checkbox with three states, switch, disclosure, slider, slider with several thumbs, spin button, select, combobox, menu button, menu, menu bar, tabs, dialog, feed, full list box |
| **With gaps** | *List box:* no active option on focus, no typing to find. *Toolbar:* begins at a disabled button. *Grid:* no choosing of rows and columns by key, no way into a cell. *Tree and grid:* not mirrored for right to left. |
| **Missing** | splitter, tooltip, progress, alert |
| **Modules to take** | moving among items, typing to find, steps of values, dragging and reordering, where a popup goes and when it closes, trees that fold |
| **Not to take** | their windowing and scroll anchor (the view does that with much less), text editing (we have an editor), everything about the DOM |

What is worth most are the tables of keys and the test cases, as data. The code has to be written anew for the checker.
One find for its own tests: a button that is let go elsewhere still counts as pressed there, and no test notices.

## 13. In which order

After each step there's something to try. **1 to 6 are built**, except the tooltip, which nothing has needed yet.

1. **`changes`, elements, tree, `text`, `drawing`, `group`.** *To try:* a window with a heading and a clock; make it
   narrow and the text wraps.
2. **Input, focus, button, checkbox, text field.** *To try:* a small form, with Tab only, with an input method, at
   double font size, from right to left.
3. **The view and the list.** *To try:* 100,000 songs with search, rename and undo: the program above.
4. **A second look for the same.** *To try:* tiles and rows in two windows; a change in one shows in the other. This
   comes early, as it shows whether the line between things and UIs is right. It also tries several windows.
5. **The screen reader.** *To try:* the song list with Orca and the screen off. Before there are more controls, since
   all would have to be changed.
6. **Above the others:** menu, select, tooltip, dialog. *To try:* a context menu for a song.
7. **Touch, dragging, reordering, motion.** *To try:* sort songs by hand and grab one while it still moves.
8. **Text across elements, tables, trees,** the rest from `interact`. *To try:* select across several paragraphs and
   copy.
9. **Changing the UI itself,** on section 9. This needs its own design first.

## 14. What the user decided

What I asked, what they said, and what the one who coordinates this work concluded from it. The conclusions are not the
user's words.

1. **If you look at the same songs in another UI, should what you've chosen come along? And where you were?** *They
   said:* "yes depends on ***INTENT***". *Concluded:* showing the same view in another form and opening a second view
   are two different actions. The first keeps selection and place, the second starts fresh. The layer makes both easy,
   and never guesses which one was meant.
2. **Should everything be as you left it after a restart, even a half-typed title?** *They said:* yes. *Concluded:* the
   example saves its state and restores it at the next start. The layer gives the state out and takes it back; where
   it's kept is the program's business.
3. **What does undo take back: the last thing you did anywhere, or in what you're in right now?** *They said:* "depends
   on intent, ideally should be obvious what is being undone". *Concluded:* each change says in words what it did, and
   where. The example shows what undo would take back before it's pressed, and afterwards brings the place where it
   happened into view. In a text field, undo is about the typing; in the list, about the songs.

After trying the song program they said: "lots of ux issues just assume everything not very good but not ur place to
design", missed a scroll bar, and found that Delete acted on the wrong song (section 5). *Concluded:* how things feel to use
is designed by neither the layer nor its examples. Where a published standard or what every desktop does settles a
behavior, the layer follows it and names the source. Where nothing does, the program says it.

They also want to use a UI from other devices, "for showing ui over tailscale". That is open. What would stand in the way
is in section 16.

## 15. What nothing settles

The layer leaves these to the program, or, where marked, has the simplest until somebody says otherwise. Without a
recommendation.

| | what there is | where it is said |
|---|---|---|
| How far undo reaches: one text, one window, or everything done to the songs in any window | the last | `song_view.lua` |
| Where Undo and Redo are, and whether they say what they would do | next to each other; they do | the looks |
| Clicking away from a half-done rename keeps it or drops it | keeps it | `song_view.lua` |
| Undo after clicking away from a finished rename | the songs, wherever the focus is but in a field | `song_view.lua` |
| What is chosen after a delete. Dolphin chooses the next one, Thunar too unless one is searching, in Nautilus I found nothing that does | nothing | **the layer** |
| F2 with several chosen, or none | nothing | `song_view.lua` |
| Enter with several chosen | what F2 does | `song_view.lua` |
| What happens to a search that hides what undo brought back | it is cleared | `song_view.lua` |
| A press beside the thumb of the scroll bar: one page further, or there. GTK has a setting | there | the looks, `track` |
| A press beside an open menu or select: only closes it, or also presses what is there | only closes it | the parts, `away` |

| Whether the item under a right click gets chosen, and the others not | if it isn't chosen already | `shown.lua` |
| A tap by finger while several are chosen | chooses only that one | **the layer** |
| Which windows come back if several were closed one by one | the last | `songs.lua` |
| Two windows of one program that show the same: which gets a new place, which form it begins with | fresh, as a list | `songs.lua` |
| Selecting text beyond the edge of a field scrolls by itself, and how fast | it only follows the pointer | **the layer** |
| How long one rests on an item until its submenu opens (250 ms). Double click (400 ms), when a drag begins (4 pixels, finger 10), how far one step of the wheel goes. Desktops keep these as settings | fixed | **the layer** |
| Whether a dialog darkens what is behind it. The ARIA practices want it to be told apart | no | the parts |

## 16. From another device

What there is that supposes that the person sits at the machine where the program runs:

- **Drawing ends in pixels.** `UI:draw` paints into a surface in memory. But each element's drawing is a `draw.list`, which
  is data, and the tree knows which ones changed. What is missing is a way to write such a list down, and the fonts or
  glyph pictures that it refers to.
- **Sizes of text come from the fonts of this machine,** as layout runs here. Another device has to be given the same fonts
  or the glyphs, or it shows something else than what is pressed.
- **Everything goes through the program.** Hovering, the caret, scrolling and dragging are answered by a new drawing from
  here, so each takes one trip there and back. A view knows what lies next to what is seen, so it could be sent ahead.
- **Times are taken when an event arrives.** Double click, typing a name and the wheel compare `now_ms()` in the program. An
  event has no time of its own, so a slow line can tear a double click apart.
- **One person for a window.** `Person` (text size, direction) and the density are handed over when the UI is made. Two
  devices need two UIs; that they can share what is chosen, places and texts is tried, but the focus and the half-typed
  text of one name are one and the same for both.
- **The clipboard, the input method and the screen reader are those of this machine.** The first two are handed to the UI
  from outside, so they can be others. What `ui/meaning.lua` says is plain data, but `ui/atspi.lua` has to run where the
  screen reader is.
- **Only `ui/window.lua` knows of a window.** It holds the shape of the pointer and the title bar, nothing that a person
  did. No element asks for pixels: places and sizes are logical, and `draw.list` is too.

## 17. Searching what is shown

Ctrl+F searches in what is shown. That is neither a filter, which leaves something out of a list, nor a question to the store. So far only documents can be searched; what else is shown can answer
the same three questions (`ui.search`, Searched): find a text, go to the next, say how many there are and which one this is.

- **What is searched** is the document that has the focus, or else the first of the page. The field says which: "Find in Notes". A button or a menu of the program that has Ctrl+F
  wins, and so does whatever has the focus and a use for it.
- **The keys** are those that browsers and editors have in common: Enter and F3 go on, Shift+F3 goes back, also Ctrl+G and Ctrl+Shift+G; round the end; Escape closes. Then the focus is where it was, and what was found
  last is selected. While somebody types, each letter counts from where they were before the first one.
- **In parts:** in a whole book, one search takes up to 0.9 seconds (Moby Dick, 1.5 MB), so it goes on between other events, and says "12 of 300 so far".
- **When the document changes,** it's counted again, and nobody is moved.
- **Who can't see it** is told "3 of 12" and what is written there, as a status, which the [WCAG](https://www.w3.org/WAI/WCAG22/Understanding/status-messages.html) wants for the number of results. The focus stays in the field.
- **In a web page there's none of this.** All of a document's text is in its frame, so the browser's own search finds all of it, and Ctrl+F stays the browser's. The
  [ARIA guide](https://www.w3.org/WAI/ARIA/apg/practices/keyboard-interface/) counts it among the keys not to take, unless the browser's function is of little use there.

## Where it is

| | |
|---|---|
| `lua/ui/elements.lua` | the types: what a window is described with |
| `lua/ui/control.lua` | the types: what a control does, also without a window |
| `lua/ui/arrange.lua` | column, row, one behind the other, lines and tiles of a view, places above the others |
| `lua/ui/tree.lua` | from one description to the next, sizes, drawing, scrolling |
| `lua/ui/input.lua` | who gets a press, a key, the wheel |
| `lua/ui/behaviors.lua`, `list.lua`, `menu.lua`, `select.lua`, `radios.lua`, `type_ahead.lua`, `asking.lua`, `timer.lua` | what controls do, what they ask about items that may not be here, and what happens after some time |
| `lua/ui/bar.lua` | between a view and its scroll bar |
| `lua/ui/plane.lua`, `lua/picture/large.lua` | how large something is shown and which part of it; a picture that is read as it is seen |
| `examples/pictures.lua` | the picture viewer; `bin/luajit examples/run.lua pictures FILE...` |
| `examples/scans.lua`, `lua/example/scan_look.lua` | scanned pages in the store: who is on them, and what is said there (`store.md`, "A manga page"); `bin/luajit examples/run.lua scans PICTURE...` |
| `lua/example/scan_reader.lua` | what stands in for a program that reads a page: it always finds the same four lines |
| `lua/ui/kept.lua`, `choice.lua`, `field.lua`, `place.lua` | what belongs only to the UI |
| `lua/text/edit.lua`; `lua/ui/typing.lua`, `lua/text/editor.lua` | a text that is edited, its selection and undo; only for windows, how it's laid out and what the keys do in it |
| `lua/ui/meaning.lua`, `atspi.lua` | what a UI says apart from its looks, and the same for screen readers |
| `lua/ui/window.lua`, `person.lua` | UIs in windows; what the person asked for |
| `lua/ui/search.lua` | searching what is shown (section 17) |
| `lua/ui/trial.lua` | a UI without a window, for tests |
| `lua/example/song_handed.lua`, `song_handing.lua`, `song_pages.lua` | the songs for windows and for pages on other devices; `bin/luajit examples/run.lua songs browser` |
| `lua/things/` | for things, without any UI: what changed, keys in order, a history, plain data as text |
| `lua/example/` | what the examples share: the songs, what a window does with them, how menus and buttons look |
| `lua/ui/things.lua`, `looks.lua`, `lays.lua`, `lays/`, `shown.lua`, `state.lua`, `dress.lua`, `marks.lua`, `shifted.lua`, `markup.lua`, `styles.lua`, `page.lua` | described once for a window and a page (`web.md`, section 14) |
| `examples/songs.lua`, `lua/example/song_page.lua`, `song_looks.lua` | the song program, what it shows, and its two looks; `bin/luajit examples/run.lua songs` |
| `examples/controls.lua`, `lua/example/controls_page.lua`, `controls_look.lua` | one of each control; `bin/luajit examples/run.lua controls` |
| `tests/ui_test.lua`, `ui_window_test.lua`, `asking_test.lua`, `songs_test.lua`, `songs_shared_test.lua`, `controls_test.lua`, `screen_reader_test.lua`, `history_test.lua`, `things_test.lua`, `page_test.lua`, `pages_viewing_test.lua` (documents and searching them), `pages_page_test.lua`, `plane_test.lua`, `pictures_test.lua` | `tests/all` runs all tests, in parts at the same time |

Sources: the [ARIA Authoring Practices](https://www.w3.org/WAI/ARIA/apg/) for list box, menu, menu button, select-only
combobox and modal dialog; the [Core Accessibility API Mappings](https://www.w3.org/TR/core-aam-1.2/) and at-spi2-core's
interfaces; for submenus also the code of GTK, Qt, WinUI, Chromium, Radix, React Aria, Base UI and Ariakit; the code of GTK 4, Nautilus, Dolphin, Thunar and Orca 51. The other pages named are [Xilem's design](https://raphlinus.github.io/rust/gui/2022/05/07/ui-architecture.html),
[the next dozen GUIs](https://raphlinus.github.io/rust/gui/2022/07/15/next-dozen-guis.html), [Druid's reactive
UI](https://raphlinus.github.io/ui/druid/2019/11/22/reactive-ui.html),
[Masonry](https://poignardazur.github.io/2023/02/02/masonry-01-and-my-vision-for-rust-ui/), [Inside
Flutter](https://docs.flutter.dev/resources/inside-flutter), [scroll
anchoring](https://drafts.csswg.org/css-scroll-anchoring/), [Newton](https://blogs.gnome.org/a11y/2024/06/18/), the
talks 10022 (2021), 237 (2019) and 10156 (2023) of Apple's WWDC, the documentation of QML and Compose, and the READMEs
of AccessKit and Druid. I couldn't get the paper on Cassowary, Masonry's page on its passes and Apple's talk on Auto
Layout.
