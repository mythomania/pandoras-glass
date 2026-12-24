# The same UI in a window and as a page

A design. Nothing of it is built. It says how one description gives both a window, as `ui.md` has it, and a page as
somebody would write it who writes HTML and CSS well by hand. What it changes in `ui.md` is in section 11.

How each statement is known: **[T]** tried with a throwaway prototype, in Chromium 158 and where it says so in Firefox 160,
**[R]** read in the source named, **[C]** concluded, **[M]** from memory and not looked up. The machine had a load of 50 to
75 on 24 cores, so the times are upper limits.

## The short version

- **A description says what there is:** a heading, a button, a field, a table. Not where it is, and nothing of shapes. Each kind
  is one that HTML has too.
- **Looks are rules, as data,** in few words that each have an exact meaning. The window computes with them. The page gets a
  style sheet from them. A look can't call anything, so it can't mean one thing here and another there.
- **The program runs where it is.** The page gets HTML, then what changed, and tells what was done. What a browser does
  by itself, it does: typing, caret, spelling, scrolling, zoom, focus, finding.
- **It works for the song program.** One description gave a window and a live page. At five widths and in both directions, 33 to 53 texts each,
  positions agreed within 1.7 pixels, except for three texts, which showed a real difference (section 8). A second look, as tiles, was only
  tried as a page. [T]
- **What the window loses:** arrangements and backgrounds that are any function. They stay possible where a place *is* what
  is said, as on a map, and in drawings.
- **The price:** elements, arrangements and examples are written anew, about 1,700 lines, and about 1,900 come in addition for the
  page. The tree, the lists and the screen reader's side stay, 4,800 lines.

## 1. What stands in the way

The suspicion was: arrangements and drawings are functions that compute positions, and no CSS follows from those. **That's
right**, and there's no way around it. An arrangement asks its children for sizes, compares, and decides. From outside one only sees
the numbers for one width. Running it in the browser gives boxes at fixed places, which is what was
rejected. [C]

There is more, and `ui.md`, section 16, doesn't name it either:

| what there is | why no good page follows from it |
|---|---|
| Nothing says that a text is a heading, or that three texts are a line of a table | `role` is only there for what can be used. The rest would be `div`s |
| A background is a drawing that lies behind as a sibling | an element that means nothing, for each button |
| Drawings are told `hovered`, `pressed`, `focused` and then run code | `:hover` can't run it, so each move of the pointer goes to the program and back |
| `key(e)` answers whether it took the key | the browser has to know that at once, or it does its own thing with it as well |
| The scroll bar is an element | the browser has one |
| A text field is a drawing of our editor | the browser has one, with spelling and the phone's keyboard |
| Nothing says what is different when there is little room | a phone gets a squeezed desktop |
| Names are different among siblings only | an `id` has to be different in the whole page. The prototype had a field and a menu item both called `rename`, and changes went to the wrong one [T] |
| A song is an `option` in a `listbox`, and holds a text field while it is renamed | ARIA has no place for that: options can't hold controls. It says to use a grid [R] |

The last one is a mistake in the window too, that nobody noticed as Orca read it anyway.

## 2. Two ways, and a third

| | **A: what there is, and rules** | B: arrangements as data at each element | C: the page is the source |
|---|---|---|---|
| idea | things have kinds and names; looks are rules by name | as now, but `row(12, { 1 })` is a table instead of a function; each element carries its own | programs are written in HTML and a part of CSS; the window shows that |
| others | SwiftUI's controls, "separate content from looks" | React Native for Web, run-game now | react-strict-dom, Sciter |
| the page | reads like written by hand | names for "row with gap m" in each element; the look is in the document | is written by hand |
| the window | computes the rules | hardly changes | needs a part of CSS with its rules for what wins, margins and sizes |
| two looks | another set of rules | another description | another style sheet |
| against it | a fixed set of words that will be missing something | the page is only as good as the nesting that the window needed | copies CSS and its mistakes, and gives the window's look to its limits |

**B is what run-game has now** [R: `web/index.html`, `web/host/window.js`]. Its elements are right: real headings, tables, dialogs. But
each container is a `div` with `data-flow="row" data-gap="m" data-align="center"`, about 30 lines of its style sheet are there to read
these attributes, and a `div` is there because the desktop needed a box. Nobody writes that by hand. Classes made by a machine,
as in React Native for Web, are the same thing with other names.

**C is the most honest about the page.** The author of React Native for Web went that way himself, since with the old one
"the web experience itself is diminished" [R]. But then CSS is the language in which every window is described, and that was ruled out.

**A.** In it, the page is good because the words were chosen so that somebody would write them there, and the window can still say
what they mean in one sentence each.

## 3. How it is described

### What there is

| kind | in HTML | |
|---|---|---|
| `page` | `title`, `header`, `main` | `top` stays in sight, `main` can be longer than the page |
| `heading` | `h1` to `h6` | the level follows from how deep it is, so it can't be wrong |
| `text` | `p`; in a cell or a button just the text | can hold pieces with a name or a link |
| `link` | `a` | *not in the prototype* |
| `button` | `button` | `keys` press it from anywhere |
| `field` | `input` or `textarea`, with its label | `search`, `secret`, several lines |
| `check` | `input type="checkbox"` in a `label` | *not in the prototype* |
| `one_of` | `select`, or radio buttons in a `fieldset` | the look says which; *not in the prototype* |
| `range` | `input type="range"` | *not in the prototype* |
| `list` | `ul` or `ol` | *not in the prototype* |
| `table` | `table`; with things to choose, `role="grid"` | any number of lines |
| `group` | `div`, with a label `role="group"` | |
| `section` | `section`, named by its heading | *not in the prototype* |
| `menu`, `dialog` | `menu popover`, `dialog` | *the dialog isn't in the prototype* |
| `drawing` | `svg` with a title | shapes from `draw.list`; *not in the prototype* |
| `placed` | elements at places | where the place says something (below) |
| `part` | nothing | as in `ui.md` |

The test for another kind: does HTML have it, or do the ARIA practices describe it? If neither does, it's put together
from these.

What a control does isn't a function for raw input any more, but said: `press`, `done(how)`, `keys = { "ctrl+z" }`. So both sides know
beforehand which keys are taken. Only a drawing still gets places of the pointer, for dials and the like.

### Looks

A rule has a name, and the name becomes the class. A rule named like a kind holds for all things of that kind and needs no class.

**Arrangements** are four, and each has one sentence:

| | meaning | CSS |
|---|---|---|
| `down` | One below the other, each as wide as there is room. | `display: grid` |
| `across` | Side by side as wide as they'd like, never wider than the room, on another line if they don't fit. | `flex-wrap: wrap` |
| `places` | A picture of the arrangement: the names of the cells, line by line. | `grid-template` |
| `tiles` | As many equal columns of at least this width as fit. | `repeat(auto-fill, minmax(…, 1fr))` |

**Columns** have one rule: *each gets its longest word. What is left goes in equal parts to those that `fit`, until they have what they'd
like, and the rest to those with a `share`.* `row` in `ui.arrange` shares otherwise: who can give way more, gives more. CSS has
no exact word for that, so the rule changes. In a long table there's no `fit`, as nobody knows what is in the
lines that aren't made. [C]

**The rest:** room inside, room between, color, border, corners, size of text, and six states: `off`, `hovered`, `pressed`, `chosen`, `active`, in
this order, a later one wins; and `narrow`, for less room than a given width. A state can change colors, not the arrangement, so nothing jumps under
the pointer.

**What of CSS is left out,** since it's what goes wrong there:

- *Which rule wins* is never computed. A thing has one rule, and states have a fixed order.
- *Only size and color of text are passed on* to what is inside. Nothing else is.
- *No margins,* only room inside and between, so none that collapse.
- *Lengths go by the text,* 1 is the height of the person's text. So large text and zoom are the same thing in both.
- *Sharing is said by the arrangement,* not by the child (`ui.md`, section 4).
- *A border takes up room.* Today it's painted over the edge. That is a difference of a pixel that nobody would find.

### Where a place is what is said

On a map, a time line or a graph, positions aren't layout but content. For these there is `placed`: children with `x`, `y`, `w`, `h`,
computed by any function in the program. Somebody writing by hand would place them just the same. In the page, the function is told of
a new width when it changes, so it is one trip late. Its children are ordinary things. It isn't for layout, and the test in section 8 asks whether
each text in it is a whole one.

### The song program

This is what ran in both, unabridged, checked with 0 errors. Four mistakes put in on purpose were all reported: a kind
that doesn't exist, two misspelled rules, and a word that an arrangement doesn't have. [T] What there is:

```lua
-- The songs, described for a window and a page at once: page(view, look) -> what there is. Looks are in song_looks.
local looks = require("ui.looks")
local song_view = require("example.song_view")
local layouts = require("text.layout")
local things = require("ui.things")

-- The names of the rules that this description uses.
--: Look = { page = looks.Rule, top = looks.Rule, heading = looks.Rule, field = looks.Rule, button = looks.Rule, actions = looks.Rule, songs = looks.Rule, song = looks.Rule, title = looks.Rule, artist = looks.Rule, time = looks.Rule }

local function time(seconds)
	--: is(seconds, Number)
	return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end

return function(view, look, style)
	--: is(view, song_view.View)
	--: is(look, Look)
	--: is(style, layouts.Wanted)
	local songs = view.songs

	local function song(id)
		local one = songs:get(id)
		local title = { look = look.title, text = one and one.title or "" }
		--: is(title, things.Cell)
		if view.renames:has(id) then
			title = { look = look.title, field = { kind = "field", key = "new title", label = "Title", field = view:title(id, style),
				done = function(how) view:close(id, how) end } }
		end
		return { title, { look = look.artist, text = one and one.artist or "" },
			{ look = look.time, text = time(one and one.seconds or 0) } }
	end
	--: is_function(song, { String }, { List(things.Cell) })

	local function page()
		local back, forth = songs:says()
		local text = view.shown:looks_for()
		return { title = "Songs", look = look.page, top_look = look.top, top = {
			{ kind = "heading", key = "count", text = view.source.count() .. " songs" },
			{ kind = "field", key = "search", label = "Search", field = view:search(style), search = true },
			{ kind = "group", key = "actions", look = look.actions, label = "Actions", children = {
				-- They say what they would do.
				{ kind = "button", key = "undo", text = back and "Undo " .. back or "Undo", off = not back, keys = { "ctrl+z" },
					press = function() view:undo(false) end },
				{ kind = "button", key = "redo", text = forth and "Redo " .. forth or "Redo", off = not forth, keys = { "ctrl+shift+z", "ctrl+y" },
					press = function() view:undo(true) end },
				{ kind = "button", key = "form", text = view:form() == "list" and "Tiles" or "List",
					press = function() view:show_as(view:form() == "list" and "tiles" or "list") end },
				{ kind = "button", key = "again", text = "New window", press = view.again },
			} },
		}, main = { kind = "table", key = text == "" and "songs" or "found " .. text, look = look.songs, row_look = look.song, name = "Songs",
			columns = { { name = "Title" }, { name = "Artist" }, { name = "Length" } }, source = view.source, row = song,
			list = view.list, keys = { "enter", "f2", "delete" }, menu = {
				{ kind = "button", key = "rename", text = "Rename", off = view.choice.count ~= 1, press = function() view:open(view.list:chosen()) end },
				{ kind = "button", key = "delete", text = "Delete", off = view.choice.count == 0,
					press = function() songs:delete(view.list:chosen()) end },
			} } }
	end
	--: is_function(page, {}, { things.Page })
	return page
end
```

And two looks:

```lua
-- Two looks of the songs, one below the other and as tiles. They are data, and neither knows of the other.
local looks = require("ui.looks")
local song_page = require("example.song_page")

local color = looks.color

local ink, pale, line, accent = color("ink", 0xff20242b), color("pale", 0xff6b7280), color("line", 0xffc3c9d4), color("accent", 0xff2f6fde)
local paper, white, soft = color("paper", 0xfff4f5f8), color("white", 0xffffffff), color("soft", 0xffdbe7ff)
local over, held = color("over", 0xffeef1f6), color("held", 0xffd3d9e4)

local list = {
	page = { fill = paper, color = ink },
	top = { fill = paper, lay = { kind = "down", gap = 0.75 }, across = 1, down = 0.75 },
	heading = { size = 1.375 },
	field = { fill = white, line = line, round = 0.5, across = 0.625, down = 0.375, active = { ring = accent } },
	actions = { lay = { kind = "across", gap = 0.75 } },
	button = { fill = white, line = line, round = 0.5, across = 0.625, down = 0.375, size = 0.8125,
		off = { fill = paper, color = pale }, hovered = { fill = over }, pressed = { fill = held }, active = { ring = accent } },
	songs = { across = 1 },
	song = {
		lay = { kind = "places", gap = 0.75, columns = { { kind = "share", of = 1 }, { kind = "fixed", size = 7 }, { kind = "fixed", size = 3 } },
			lines = { { "title", "artist", "time" } } },
		across = 0.75, down = 0.375, chosen = { fill = soft }, active = { ring = accent },
		narrow = { below = 32, lay = { kind = "places", gap = 0, columns = { { kind = "share", of = 1 }, { kind = "fixed", size = 3 } },
			lines = { { "title", "time" }, { "artist", "time" } } } },
	},
	title = {},
	artist = { size = 0.8125, color = pale },
	time = { size = 0.8125, color = pale },
}
--: is(list, song_page.Look)

local black, white_ink, gray, dark, brown = color("black", 0xff000000), color("light", 0xffffffff), color("gray", 0xff9a9a9a),
	color("dark", 0xff303030), color("brown", 0xff704a00)

local tiles = {
	page = { fill = black, color = white_ink, size = 0.875 },
	top = { fill = black, lay = { kind = "down", gap = 0.5 }, across = 0.5, down = 0.5 },
	heading = { size = 0.875 },
	field = { fill = dark, across = 0.5, down = 0.5, active = { ring = white_ink } },
	actions = { lay = { kind = "across", gap = 0.5 } },
	button = { fill = black, across = 0.5, down = 0.5, off = { color = gray }, hovered = { fill = dark }, pressed = { fill = brown },
		active = { ring = white_ink } },
	songs = { lay = { kind = "tiles", gap = 0.25, least = 11 }, across = 0.5 },
	song = { fill = dark, lay = { kind = "places", gap = 0.125, columns = { { kind = "share", of = 1 }, { kind = "fixed", size = 3 } },
			lines = { { "title", "title" }, { "artist", "time" } } },
		across = 0.5, down = 0.5, chosen = { fill = brown }, active = { ring = white_ink } },
	title = {},
	artist = { color = gray },
	time = { color = gray },
}
--: is(tiles, song_page.Look)

return { list = list, tiles = tiles }
```

## 4. The page that comes out of it

Made by the prototype; only the line breaks inside of a `tr` were added here. The state: one song renamed, two chosen further down. Left out, marked with `…`: more lines of the same.

```html
<!doctype html>
<html lang="en">
<head>
	<meta charset="utf-8">
	<meta name="viewport" content="width=device-width">
	<title>Songs</title>
	<link rel="stylesheet" href="base.css">
	<link rel="stylesheet" href="look.css">
	<script type="module" src="page.js"></script>
</head>
<body>
	<header>
		<h1 id="count">100000 songs</h1>
		<search>
			<input id="search" type="search" aria-label="Search" value="" autocomplete="off">
		</search>
		<div id="actions" class="actions" role="group" aria-label="Actions">
			<button id="undo" type="button" aria-keyshortcuts="Control+Z">Undo rename “Winter Lanterns 7” to “A rather long title that…”</button>
			<button id="redo" type="button" disabled aria-keyshortcuts="Control+Shift+Z Control+Y">Redo</button>
			<button id="form" type="button">Tiles</button>
			<button id="again" type="button">New window</button>
		</div>
	</header>
	<main>
		<table id="list" class="songs" data-shows="songs" role="grid" aria-label="Songs" aria-multiselectable="true" aria-rowcount="100001" aria-keyshortcuts="Enter F2 Delete" tabindex="0">
			<thead>
				<tr><th scope="col">Title</th><th scope="col">Artist</th><th scope="col">Length</th></tr>
			</thead>
			<tbody id="rows-0">
				<tr id="s7" class="song" aria-rowindex="2" aria-selected="false" tabindex="-1">
					<td class="title">A rather long title that somebody gave to this song</td><td class="artist">Low Tide</td><td class="time">5:23</td>
				</tr>
				<tr id="s10008" class="song" aria-rowindex="3" aria-selected="false" tabindex="-1">
					<td class="title">Blue Garden 10008</td><td class="artist">Low Tide</td><td class="time">5:42</td>
				</tr>
				<tr id="s10140" class="song" aria-rowindex="4" aria-selected="false" tabindex="-1">
					<td class="title">Blue Garden 10140</td><td class="artist">Field &amp; Wire</td><td class="time">2:30</td>
				</tr>
				…
			</tbody>
			<tbody id="rows-1" style="--rows: 100"></tbody>
			…
		</table>
	</main>
	<menu id="menu" popover role="menu">
		<button id="rename" type="button" role="menuitem" disabled>Rename</button>
		<button id="delete" type="button" role="menuitem">Delete</button>
	</menu>
</body>
</html>
```

The style sheet of the list:

```css
:root {
	--ink: #20242b;
	--paper: #f4f5f8;
	--white: #ffffff;
	--line: #c3c9d4;
	--accent: #2f6fde;
	--pale: #6b7280;
	--over: #eef1f6;
	--held: #d3d9e4;
	--soft: #dbe7ff;
}

body {
	color: var(--ink);
	background: var(--paper);
}

header {
	display: grid;
	gap: .75rem;
	padding: .75rem 1rem;
	background: var(--paper);
}

h1 {
	font-size: 1.375rem;
}

input {
	padding: .375rem .625rem;
	background: var(--white);
	border: 1px solid var(--line);
	border-radius: .5rem;

	&:focus-visible {
		outline: 2px solid var(--accent);
		outline-offset: -2px;
	}
}

button {
	padding: .375rem .625rem;
	font-size: .8125rem;
	background: var(--white);
	border: 1px solid var(--line);
	border-radius: .5rem;

	&:disabled {
		color: var(--pale);
		background: var(--paper);
	}

	&:hover:enabled {
		background: var(--over);
	}

	&:active:enabled {
		background: var(--held);
	}

	&:focus-visible {
		outline: 2px solid var(--accent);
		outline-offset: -2px;
	}
}

.actions {
	display: flex;
	flex-wrap: wrap;
	align-items: center;
	gap: .75rem;
}

.songs {
	padding: 0 1rem;
}

.song {
	display: grid;
	grid-template: "title artist time" / minmax(min-content, 1fr) 7rem 3rem;
	align-items: center;
	gap: .75rem;
	padding: .375rem .75rem;

	&[aria-selected="true"] {
		background: var(--soft);
	}

	&:focus-visible {
		outline: 2px solid var(--accent);
		outline-offset: -2px;
	}

	@media (width < 32rem) {
		grid-template: "title time" "artist time" / minmax(min-content, 1fr) 3rem;
		gap: 0;
	}
}

.title {
	grid-area: title;
}

.artist {
	grid-area: artist;
	font-size: .8125rem;
	color: var(--pale);
}

.time {
	grid-area: time;
	font-size: .8125rem;
	color: var(--pale);
}
```

Before that comes one that is the same for all pages, 17 lines: it takes away the browser's own margins and frames,
makes `header` stay, and hides the column headings, which the window doesn't show either.

**With the styles turned off** it is a page from 1995: a heading, a field, four buttons and a table with headings. [T]

**What somebody writing by hand would hold against it:**

- A thousand empty `tbody` for the songs that aren't there yet, each with `style="--rows: 100"`. That's the price of 100,000 (section 6).
- Each line has an `id`, a number and `tabindex`. By hand one would let a script add these. Here the program needs the `id` to say what
  changed.
- Without the script one sees the first 100 songs, and the buttons do nothing. They could be in a `form`, and then work with a new page for each press. *Not
  worked out.*

### Each control

Left what `ui.md`, section 6, records. Only the grid needs a script of ours; the menu needs a few lines.

| | the browser does | is different from the window |
|---|---|---|
| button | all | Space acts when it's let go, and holding Enter presses again and again. The window acts at once, and once [M] |
| check | all | the third state can only be set by a script [M] |
| field | caret, undo, spelling, input methods, copying, the phone's keyboard | after a reload the text is there, but not its undo or caret |
| one_of | all, a wheel on phones | what is in it can't be styled everywhere, so the open one looks like the browser's |
| dialog | nothing outside can be used, Escape, the focus goes back | Tab also gets to the browser's own buttons [M] |
| menu | is above everything, Escape, closes by a press elsewhere | that press also does what lies there [M]; the window only closes it. Arrow keys are ours |
| scroll bar | all, also what a press beside the thumb does | there is no element for it any more |
| grid | nothing | keys and choosing are ours, the same as in the window |

`ui.md`, section 15, leaves some of these open. In the page the browser has already decided them. The window
could follow it, or the page could be brought to do what the window does. That is a matter of how it feels to use, so I leave it open.

## 5. Where the program runs, and what crosses the network

```
 songs ─▶ description ─┬─▶ window
 (one)    (each device)└─▶ HTML ──what changed──▶ page
                 ▲                                  │
                 └────────── what was done ─────────┘
```

**In the program's own place, not in the browser.** The songs, files and other programs are there. Running it in the
browser would work without a connection and answer at once, but needs two copies of the songs that are brought together again, and Lua in the
browser: a compiler, which they had in run-game and didn't want, or an interpreter. **If a UI has to work without its computer, this is the
wrong design,** and it has to be known before anything is built (section 12).

- **Down:** first a whole page, 75 KB, 6 KB packed. Then only what changed: 200 bytes for the median, as `{ id, attributes }`, `{ id, text }` or
  new lines. The program compares descriptions as it does today; it needs 6 ms for the median, 70 to 150 at most in different runs. [T]
- **Up:** what was done, by name: `press undo`, `line s12`, `text of search is "win"`. Never "click at 40, 80". Each has a number, and what
  arrives twice is done once.
- **The program takes nothing on trust.** It looks up the name in what this device is shown right now, and does what is said there, if it isn't `off`. What
  isn't shown can't be done.

**On a slow line** (200 ms there and back [T]):

| | |
|---|---|
| typing | at once, as the browser does it. 14 letters at 60 ms each were never overwritten, though answers to earlier ones came in between. What the program sends for a field counts only if it knew the last letter |
| scrolling | at once. Lines that aren't there yet are empty until they come |
| hovering, pressing down | at once, it's in the style sheet |
| choosing a line | at once: the script shows what will most likely happen, 1 ms. When the answer comes, it takes its guess back, applies what is true, and guesses anew for what is still unanswered |
| everything else | after one trip. *Pressing and right after it F2 took 420 ms*, two trips, as the prototype waits for the first before it sends the second. Sent one after the other without waiting, it's one |

What is typed right after F2, before the field is there, goes to the list today. The script has to hold it back until the
answer comes. *Not built.*

**When the connection is lost:** the text stays in the field, and more can be typed. When it's back, both sides tell what the other
missed; tried with a search typed while cut off. [T] Presses are different: whoever pressed Delete, saw nothing and went away doesn't want it to happen ten
minutes later. So once the page knows that it's cut off, buttons do nothing and it says so. What it
says, and where, is up to the program. *Not built:* the prototype keeps presses as well, and does them later. If the program was started again, the page gets a whole new one with what `ui.kept`
had saved.

**Two devices at once** are two UIs of the same songs, as two windows are: `kept:under(device)`. Each has its own search, choice and place. A
change by one shows in the other. [T] A device that wants to go on where the other is takes its name, and then they share all of it. Both have to be possible, as what
is meant depends on what one is up to (`ui.md`, section 14).

*Undo is shared today:* Ctrl+Z on the second device took back what the first one had just done, and chose that song on the second. That
follows from "the songs, wherever". With two windows on one screen one sees it happen. With two devices one doesn't.

**One connection, a WebSocket.** The prototype used Server-Sent Events, which come back by themselves, and a request for each thing done. But browsers
allow only six connections to one address without HTTP/2, over all tabs, and won't change that [R]. With seven windows open, the seventh
would hang. A WebSocket doesn't have that, and keeps the order. *Not tried.*

## 6. 100,000 songs

The page scrolls, with the browser's bar. The table consists of groups of 100, `tbody`, which is what HTML has for this. Groups near what is
seen have their lines; the others only know how many they'd be. Four ways, at the size of a phone [T]:

| | near ones only | **near ones, the others as words** | all, skipped while unseen | all |
|---|---|---|---|---|
| sent, packed | 6 KB | **0.4 MB** | 1.3 MB | 1.3 MB |
| elements | 1,400 | **3,400** | 401,000 | 401,000 |
| until it's shown | 0.2 s | **0.15 s** | 0.85 s | 6.6 s |
| memory, Chromium | 133 MB | **228 MB** | 1,700 MB | 1,696 MB |
| the browser's search finds song 99,955 | no | **yes** | yes | yes |

**The second one.** A group that isn't near holds the names of its songs as plain words with `hidden="until-found"`. The browser's own search finds them, shows
the group and scrolls there; tried with `window.find()` and with a link to a text, in Chromium and Firefox. [T] The page is sent without the
words, and they come afterwards.

- **Safari** has this attribute only partly, from 26.2 on. [R] There, only what is near is found.
- *Not tried:* the browser's search window itself, and whether the mark on the found word survives when the words are replaced by real lines.
- Jumping to the middle by the bar showed lines after 40 ms in Chromium. Firefox without a screen took 2 to 5 s, as it hardly draws
  then; that says nothing about a real one. [T]
- **An element can't be higher than about 33 million pixels, 18 in Firefox.** [R] That's a million lines in Chromium, half of that in Firefox.
  Beyond, the browser's bar can't be used as it is.
- The window has no height of the whole and never jumps. The page has a guess for each group and corrects it; browsers keep in place what is seen, Safari only from
  27 on. [R]
- All 100,000 chosen is said as "all", not as 100,000 changes. *Not built.*

## 7. Who may connect

**What is handed out is one UI,** not the machine and not the program. By default there is nothing to connect to: no port is open. Somebody says at the
computer "show this on another device". Then:

1. The window shows a link and the same as a picture to scan. In it is a random word that works once and for a few minutes. It stands after the `#`, so it isn't sent
   along or written down anywhere on the way.
2. The device opens it and gets a key of its own: a cookie of 32 random bytes that scripts can't read and other pages can't use. The program keeps only its hash.
3. The computer shows who is connected and since when, and can end it for each one.

What such a device can do is what the UI offers, no more: press what is shown, type into what is shown. "Only look" is the same without the way
up. *What a program lets one do with files, it lets a connected device do as well*, so "this UI" has to be named when it's handed out.

**On top of that,** as is usual: only requests for its own name are answered (otherwise any web page could reach it through a name that it
points at this address), only those from its own page, and the page runs no script but ours, which `Content-Security-Policy` says. Programs send
descriptions, never HTML or scripts, so no title of a song can become one.

| others | how | what one gets |
|---|---|---|
| Jupyter | a word in the link, then a cookie [R] | everything, and that is running any code |
| Tailscale Serve | says who it is in a header, HTTPS [R] | what the program allows; only within a Tailscale network |
| Home Assistant, Plex | an account and password [M] | by account |
| KDE Connect, Syncthing | both sides confirm a key [M] | by device |

The last one is nearest to this. Being in the same Tailscale network says who can reach it, not who may. Its header can be used in addition, if the
program listens only on this machine, as their documentation asks. [R]

**HTTPS.** Without it a page still works, even on a private address, and Chrome doesn't warn there [R]. But browsers then
withhold the clipboard for scripts, running in the background, and passkeys [R, partly M], and a cookie can't be marked as only for
encrypted connections. In a Wi-Fi network others can read along; over Tailscale they can't. For a certificate that browsers accept, there has to be a public
name:

| | works in | costs |
|---|---|---|
| `tailscale serve` in front | a Tailscale network | the name of the machine becomes public, in the list of all certificates [R] |
| an own domain with Let's Encrypt | any network | a domain, and a way to prove that it's one's own |
| an own authority | any network | each device has to be told to trust it, on phones deep in the settings |
| a name from a service, as Plex does | any network | that service |
| no HTTPS | any network that one trusts | see above |

**So the program doesn't depend on any of them.** It listens where it's told and takes a certificate if it's given one. Encryption
itself isn't something to write ourselves: that needs a library (C agent), or a program in front. First step: `tailscale serve` or
another one in front, and the program listens only on this machine.

## 8. How window and page can't drift apart

What's on one side can't be missing on the other if there's no place to write it only once:

1. **The checker.** A thing is one of the kinds. A translator that leaves one out isn't accepted. Looks are data with fixed names, so a word that only
   one side understands can't be written.
2. **The same positions.** A test shows random descriptions and looks both ways, with the same font, and compares where each text and box is. Tried with
   the song list, at 390, 500, 640, 900 and 1280 pixels, from left to right and from right to left [T]:

   | | largest difference |
   |---|---|
   | width of a text | 0.03 pixels |
   | across | 1.7 pixels, as the window rounds the width of a text up |
   | down | 1.1 pixels, if the height of a line is given |
   | where lines break | none |

   At 390 pixels from right to left, three texts were off by up to 257 pixels.

   It found two mistakes on its first day. *My window put columns at the wrong edge from right to left;* corrected. And *the direction of a text,* the
   reason for those three: the window takes it from the text itself, the page from the page. So lines of a longer text begin at another edge, and
   "100000 songs" became "songs 100000", which the comparison didn't notice, only the picture. The text itself is right, so the page
   has to say `unicode-bidi: plaintext`, and the look at which edge lines begin. Without a given height of lines, browsers round
   it to whole pixels, Chromium down, Firefox up, and after 20 songs that is 13 pixels.
3. **The same meaning.** What `ui/meaning.lua` says about the UI is compared with the tree that the browser makes for screen readers. The
   browser's tree has the grid, the lines, the column headings, what is chosen and which keys there are. [T] The comparison itself isn't written.
4. **The same steps.** A test of a program is written once, in the words of `ui/trial.lua`: press the button Undo, type, press a key. It runs in the trial and in
   Chromium and Firefox. The prototype did twelve such steps in both browsers, among them the user's own with Ctrl+click and Delete. [T]
5. **The page as somebody writes it.** No style in an element but the number of missing lines, nothing placed but `placed`, no `div` without a name, each
   control has a label, `axe-core` finds nothing. run-game has such a test already. [R]

**What this can't promise:** how glyphs are drawn, native selects and scroll bars, effects that bend things (`screens.md`). A color function could be translated for the browser's GPU, as it only
has numbers, `if` and loops [C]. But no browser lets a real button be bent and still be pressed where one sees it. If that is used,
the page shows the UI unbent.

## 9. What runs in the browser

One script, the same for all programs, written by hand in JavaScript. The prototype's has **167 lines, 3.2 KB packed**: tell what was done, 30; show what
changed, 60; fetch lines, 15; keys and choosing in a grid, 60. The finished one will have about 400 to 600, with menus, waiting, and drawings. [C]

- **Not compiled from Lua.** Nothing of a program runs there, so there's nothing to compile. What the list does is decided by `ui/list.lua` alone. The script only guesses the
  simplest case, and the answer replaces the guess.
- **Against it:** the browser has to know which keys move by how many lines, which is said twice now. The steps in section 8 run on both sides to catch that. And our checker doesn't
  read JavaScript.

## 10. What others did, and where it went wrong

| | what they do | what it teaches |
|---|---|---|
| **Phoenix LiveView** | the program runs on the server, sends changes. "The JavaScript client is always the source of truth for current input values" [R] | the nearest to this. Same rule for fields. Known weak spots are slow lines, "a dialog can become jarring", and that all is lost when the process ends [R, forums]. Hence the guesses, and `ui.kept` |
| **Hotwire** | sends pieces of HTML, compares in the browser | without care, fields lose text or focus, and each needs a mark against it [R]. So the program has to know what is in a field |
| **Blazor Server** | the same as LiveView in .NET | after a longer break, everything was gone; only .NET 10 keeps it [R]. State has to be data that can be saved, from the beginning |
| **React Native for Web** | the vocabulary of phones, translated to `div` | "the web experience itself is diminished"; its author now starts from HTML [R] |
| **Flutter's HTML renderer** | paints with elements | removed; "has never been idiomatic" [R]. Now a canvas, with a second, invisible page for screen readers |
| **SwiftUI: Tokamak** | HTML and CSS, "approximations"; later a layout of its own past CSS [R] | archived in January 2026 [R]. If the rules of layout aren't chosen for both, one of the two can only approximate |
| **QML in the browser** | a canvas; fonts have to be sent along [R] | nothing of the browser is left |
| **GTK's Broadway** | boxes as elements, but text as pictures [R] | deprecated, going with GTK 5 [R]. Drawing comes too late to translate, the meaning is lost by then |
| **run-game** | meaning and arrangement as data, compiled to JavaScript | the right elements, but the arrangement is written into the document |

They fail for one of two reasons: they translate drawing instead of meaning, or they take a layout that was made for one side and imitate it on the
other.

## 11. What changes in `ui.md`

- **Section 1:** the kinds are those of section 3 here. The five there become what the window makes of them.
- **Section 2:** describing in parts, `changes`, histories and sources stay. Parts name an element of the page.
- **Section 3:** names are different in the whole UI, not just among siblings. The rest stays.
- **Section 4:** arrangements are data. One pass, three questions and the scrolling without a jump stay, inside. `above.put` becomes a word: `below`, `beside`, `at`, `middle`. The
  scroll bar is no longer described.
- **Section 5:** keys are said beforehand. A list of things to choose from is a grid, with the same keys.
- **Section 6:** controls are kinds. `at(x, y)` stays for drawings.
- **Section 7:** stays; roles follow from kinds.
- **Section 8:** a movement would have to be data as well, such as a spring's stiffness, that CSS can take as a curve. *Not worked out.*
- **Section 9:** "changes on top" become easier, as looks are data.
- **Section 13:** the steps below come before 7.
- **Section 15:** what browsers decide by themselves (section 4 here), and what "back" and the address of a page mean. A window has neither.
- **Section 16:** is replaced by this.

**What the window loses:** see the short version, and in full:

- Arrangements that are any function, outside of `placed`. Of those in use, three can't be said: how `row` shares, "as high as its content, but at most
  240" for selects, which becomes a word, and `whole`, which goes away.
- Backgrounds that are any function. A pattern or a glow needs a drawing behind, which has a word: the rule's `behind`. In a page that's a picture for the size of the
  element, one trip late after a change of size.
- States that change something else than colors.
- Columns as wide as their content in long tables.

**What it gets:** a test for right to left and for narrow windows for free, two looks without two descriptions, tables.

### How much has to be written anew

Lines today, estimated from the prototype. [C]

| | today | then |
|---|---|---|
| `tree`, `input`, `window`, `kept`, `choice`, `list`, `type_ahead`, `meaning`, `atspi`, `things/` and small ones | 4,800 | stay, with small changes in `input` and `tree` |
| `elements`, `arrange` | 390 | new, about 600. The prototype puts the new words on top of the old functions, in 251 lines, so nothing below has to be touched at first |
| `behaviors`, `menu`, `select`, `bar` | 590 | half of it stays |
| examples and their parts | 1,500 | new, about 800. The two looks of the songs had 314 lines, and have 116 with what they describe |
| tests of these | | the steps stay, what they look for by role changes |
| **new:** description to HTML and CSS, what changed | | about 500 (prototype: 302) |
| **new:** the script | | 400 to 600 (prototype: 167) |
| **new:** HTTP, WebSocket, listening | | about 600; run-game has an HTTP server to start from |
| **new:** handing out, keys, who is connected | | about 300 |

**In which order,** each with something to try: 1. The words and the window, with the song program; nothing else is different. 2. The page as a file, and the comparison of
positions. 3. The live page on this machine. 4. All controls. 5. Handing out, and other devices. 6. Drawings and `placed`.

### What speaks against it

- **A fixed set of words.** Sooner or later one is missing, and then it has to be found for both sides. That's slower than writing a function. It is also what keeps them the same.
- **Two engines for layout,** and only tests say that they agree. Each new word has to be tried in three browsers. Safari wasn't.
- **The page is as good as the program's names.** Whoever calls a rule `x1` gets a class `x1`.
- **It depends on new things in browsers:** nested rules, `popover`, `hidden="until-found"`. An old phone gets less.
- **Each press takes a trip.** Good over a network at home, noticeable from far away.
- **A port that can be reached** is a danger that a window isn't.
- **What the prototype didn't try:** the menu in the page, switching the look while connected, the tiles in a window, touch, Safari, a real phone, a screen reader in the page, drawings,
  dialogs, selects, access and encryption.

## 12. What only the user can say

1. **Must a UI also work when its computer can't be reached,** in a tunnel or when it's off? This design says no. A yes makes it another one.
2. **Is it only for your own devices, or do you want to give a UI to other people as well?** With others, "who did that" and "only look" come first.
3. **If you press undo on the phone, should it take back what you last did at the computer?** Today it would, and you wouldn't see it happen there.
4. **Do you have a domain name of your own, and do you mind if the names of your machines become public?** That decides which way to HTTPS comes first.

## Sources

[ARIA practices, list box](https://www.w3.org/WAI/ARIA/apg/patterns/listbox/) ·
LiveView: [syncing changes](https://phoenix-live-view.hexdocs.pm/syncing-changes.html), [forms](https://phoenix-live-view.hexdocs.pm/form-bindings.html), [forum](https://elixirforum.com/t/shortcomings-in-liveview-are-there-any-i-should-look-out-for/31831) ·
Turbo: [morphing](https://fly.io/ruby-dispatch/8-turbo-8-gotchas.md), [focus](https://github.com/hotwired/turbo/pull/436) ·
Blazor: [state](https://learn.microsoft.com/en-us/aspnet/core/blazor/state-management/server) ·
[One React for web and native](https://nicolasgallagher.com/one-react-for-web-and-native/) ·
[Flutter's announcement](https://groups.google.com/g/flutter-announce/c/JqkMe7cPkQo) ·
Tokamak: [questions](https://github.com/TokamakUI/Tokamak/blob/main/docs/FAQ.md) ·
[Qt for WebAssembly](https://doc.qt.io/qt-6.5/wasm.html) ·
Broadway: [in GTK 4](https://blogs.gnome.org/alexl/2019/03/29/broadway-adventures-in-gtk4/), [its end](https://blog.gtk.org/2025/02/01/whats-new-in-gtk-winter-2025-edition/) ·
[Largest elements](https://meyerweb.com/eric/thoughts/2025/08/07/infinite-pixels/) ·
[until-found](https://caniuse.com/mdn-html_global_attributes_hidden_until-found) ·
[scroll anchoring](https://caniuse.com/css-overflow-anchor) ·
[six connections](https://developer.mozilla.org/en-US/docs/Web/API/Server-sent_events/Using_server-sent_events) ·
[secure contexts](https://developer.mozilla.org/en-US/docs/Web/Security/Secure_Contexts) ·
[Chrome and HTTP](https://www.searchenginejournal.com/chrome-to-warn-users-before-loading-http-sites-starting-next-year/559583/) ·
Tailscale: [serve](https://tailscale.com/kb/1312/serve), [HTTPS](https://tailscale.com/kb/1153/enabling-https) ·
[Jupyter](https://jupyter-server.readthedocs.io/en/latest/operators/security.html). For Blazor, Turbo, the largest elements, the
support tables and Chrome I read what a search or a reader gave, not the whole pages. run-game: `docs/ui.md`, `web.md`, `appearance.md`, `web/`,
commits `69793b0` and `ee498bb`.
