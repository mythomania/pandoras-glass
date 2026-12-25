# The same UI in a window and as a page

A design, of which **steps 1, 2 and 5 and the words of step 8 are built:** rules with conditions, all kinds and controls, the examples described once for
both, and the page as a file. Section 14 says what there is and where it differs from what follows. It says how one description gives both a window, as `ui.md` has it, and a page as
somebody would write it who writes HTML and CSS well by hand. What it changes in `ui.md` is in section 11.

How each statement is known: **[T]** tried with a throwaway prototype, in Chromium 158 and where it says so in Firefox 160,
**[R]** read in the source named, **[C]** concluded, **[M]** from memory and not looked up. The machine had a load of 50 to
75 on 24 cores, so the times are upper limits.

## The short version

- **A description says what there is:** a heading, a button, a field, a table. Not where it is, and nothing of shapes. Each kind
  is one that HTML has too.
- **Looks are rules, as data.** The window computes with them, the page gets a style sheet from them. A state can change anything, size and arrangement too.
- **What the words don't have, anybody adds,** without touching the layer: an arrangement, a shape, a movement is a small function of numbers, written once. The window runs it, the page runs
  the same, translated. Notes like bricks with torn edges agreed within 0.13 pixels. [T]
- **Things carry numbers** where a place is what is said: maps, notes, nodes. Dragging and zooming happen in the page at once; physics sends only numbers.
- **The program runs where it is.** The page gets HTML, then what changed, and tells what was done. What a browser does
  by itself, it does: typing, caret, spelling, scrolling, zoom, focus, finding.
- **It works for the song program.** One description gave a window and a live page. At five widths and in both directions, 33 to 53 texts each,
  positions agreed within 1.7 pixels, except for three texts, which showed a real difference (section 8). A second look, as tiles, was only
  tried as a page. [T]
- **Ten real pages** from Neocities and Carrd to a piano roll can be described, with a few more kinds (section 12). The window's drawing is what's furthest behind.
- **The price:** elements, arrangements and examples are written anew, about 1,700 lines. About 3,000 come in addition for the
  page, and about 1,300 for what the window can't draw yet. The tree, the lists and the screen reader's side stay, 4,800 lines.

## 1. What stands in the way

The suspicion was: arrangements and drawings are functions that compute positions, and no CSS follows from those. **That's
right**, and there's no way around it. An arrangement asks its children for sizes, compares, and decides. From outside one only sees
the numbers for one width. Running it in the browser gives boxes at fixed places, which is what was
rejected. [C] The functions of numbers in section 3 run in the browser as well, but only where no CSS says it. The page around them keeps
its meaning, and they run again with the browser's own sizes of text.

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
| Names are different among siblings only | an `id` has to be different in the whole page. The prototype had a field and a menu item both called `rename`, and changes went to the wrong one [T]. *Solved:* an `id` is the whole way to the thing, such as `main:list/s7`, so what is a right description for a window is one for a page |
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
| `picture`, `figure`, `unfold`, `quote`, `code`, `sound`, `film` | `img`, `figure`, `details`, `blockquote`, `pre`, `audio`, `video` | *from section 12, not in the prototype* |
| `part` | nothing | as in `ui.md` |

The test for another kind: does HTML have it, or do the ARIA practices describe it? If neither does, it's put together
from these.

What a control does isn't a function for raw input any more, but said: `press`, `done(how)`, `keys = { "ctrl+z" }`. So both sides know
beforehand which keys are taken. Only a drawing still gets places of the pointer, for dials and the like.

### Looks

A rule has a name, and the name becomes the class. A rule named like a kind holds for all things of that kind and needs no class; a named rule lies over it.
A look is data. What it can say is in three layers, and only the first one is a fixed set of words:

1. **Basic words** for what a box is, below.
2. **Conditions.** Under a condition, a rule can change *anything* it can say, its arrangement and size too.
3. **Functions of numbers,** which anybody can add: another arrangement, shape, color per point, or movement. They're written once, and both sides
   run the same one (next part).

**The basic words:**

| | |
|---|---|
| room | inside, for each side; between; least and most width and height; a part of the room; a ratio of width to height |
| place | in the arrangement around it; `pinned` to sides or at numbers, over the others; staying in sight while scrolling; how high in the pile |
| text | font, size, weight, slant, room between letters and lines, at which edge lines begin, capitals, decoration |
| behind and in front | any number of layers: a color, a gradient, a picture (whole, filling, tiled, or cut in nine for frames), a shape, a color function |
| all of it | color, border, corners, shadows, how solid, turned, scaled, moved, blended, cut to a shape |
| pointer | which form it has, also a picture |

Pictures are named and handed over by the program. A look never holds an address, so a look from somebody else can't tell its author who uses it.

**The conditions:** `hovered`, `pressed`, `chosen`, `active`, `open` (the menu, submenu or list that it opens is there, or it's unfolded), `off`; any *state of the program's own*, such as `playing`; the same of a named thing around
it (`within = "card", hovered = true`); room below or above a width, any number of them; dark; less movement wished; no pointer that hovers. They stand in a list,
and *a later one wins*. In CSS, a selector with `:hover` would win over a later one for the width. Where two conditions
say different things about the same word, the translator therefore writes `:where(:hover)`, which has no weight. [T]

**Ready arrangements** are the four from before. They're now ordinary modules, of the same form as anybody's own:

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

**What of CSS is left out,** since it's what goes wrong there:

- *Which rule wins* is never a matter of counting selectors: the list says it.
- *Only what concerns text is passed on* to what is inside. Nothing else is.
- *No margins,* only room inside and between, so none that collapse. To overlap, something is pinned or moved.
- *Lengths go by the text,* 1 is the height of the person's text. So large text and zoom are the same thing in both.
- *Sharing is said by the arrangement,* not by the child (`ui.md`, section 4).
- *A border takes up room.* Today it's painted over the edge. That is a difference of a pixel that nobody would find.

### Why "nothing jumps under the pointer" is no rule any more

It was my taste, written as a law. A card that opens when one points at it is a choice, and a common one. What the layer has to promise is only that nothing
gets stuck: what lies under the pointer is found out again once per frame, never in a loop. If a look moves a thing away from the pointer, it flickers. A
browser does the same: in Chromium such a thing changed its place about 60 times a second, without the pointer moving. [T] That is visible at once to
whoever writes the look, and the layer doesn't forbid it.

### How somebody adds to it

Three ways were compared:

| | who can do it | where it ends as HTML nobody would write |
|---|---|---|
| **A new word with its meaning for both sides,** and a test that they agree | whoever knows the layout of our window *and* CSS, for each word | nowhere, if the author is good. But two meanings are written by hand, and only the test holds them together. That's what drifted in run-game |
| **More basic words,** from which others are built | everybody, within what they give | when a word is missing, boxes are put around boxes to get it. Shadows, turning and layers are worth having as words. Bricks can't be built from any number of them |
| **The program computes places** | everybody | `left: 213px; top: 1048px` on each element. Breaks with zoom or another font, comes a trip late, and is empty until the program has been told each size. Right only where the places *are* the content |

**The way out: one meaning, as a function of numbers, that both sides run.** It's the small language that `screens.md` has for effects: checked Lua with
numbers, `if`, lists of numbers and `for` from one number to another. No `while`, no text, nothing from outside. The window runs it as it is. For the page it is
translated, once, to a few lines of JavaScript, which read the same. The translator has 170 lines [T].

| what | gets | gives | in the page |
|---|---|---|---|
| arrangement | the room, how high each child is at a width | where each goes, and how high it all is | a function in the page's script |
| place of one thing | its number, how many there are, the room, its own numbers | x, y | `calc()` in the style sheet, no script |
| shape | width and height | points | `clip-path`, or a path in an `svg` |
| color per point | the point, the time, values | a color | a picture drawn by the browser's GPU. *Not tried* |
| movement | the time, from, to | a number | a curve in the style sheet, or the script. *Not tried* |

**CSS that says the same is allowed in addition,** as a file next to it. It's never needed, so there's never a word that only one side has. The test runs the
function and the CSS in the same browser and compares. This is how `across` works, and in Chromium and Firefox both gave the same places, to 0.00 pixels. [T] The browsers will soon
have a word for bricks: Safari has `grid-lanes`, the two tried here don't [R, T]. Then somebody adds three lines of CSS, and no description changes.

**The translator here was a trial.** These functions are to go through the same compiler as the rest of what runs in the page (`javascript.md`), not through a second one. The one trap was
that 0 is false in JavaScript and true in Lua, so conditions have to be comparisons. It refuses everything it doesn't know: `os.time()`, strings,
`while` and calling itself were refused in the trial. [T]

**One can take such a look from a stranger.** It can't read, send, or run on without end. The number of rounds has to be limited: in the trial, a missing number made
a loop to infinity and the page hung. [T] The prototype now limits each loop; the layer has to limit all of one run together. It can still lie, and make Delete look like Cancel.

### One example in full

Notes on a board: a new arrangement, a new shape, and a state that changes a size, so that everything makes room. Nobody touched the layer
for it. These files were checked with 0 errors and ran on both sides. [T] The arrangement:

```lua
-- Notes of different heights, each at the end of the column that is the shortest so far.
--: Options = { gap = Number, least = Number }
--: Room = { w = Number, h = Number }
--: Kids = { count = Number, height = Function({ Number, Number }, { Number }), put = Function({ Number, Number, Number, Number, Number }, {}) }

return function(o, room, kids)
	--: is(o, Options)
	--: is(room, Room)
	--: is(kids, Kids)
	local columns = math.max(1, math.floor((room.w + o.gap) / (o.least + o.gap)))
	local w = (room.w - (columns - 1) * o.gap) / columns
	local ends = {}
	--: is(ends, List(Number))
	for c = 1, columns do ends[c] = 0 end
	for i = 1, kids.count do
		local best = 1
		for c = 2, columns do
			if (ends[c] or 0) < (ends[best] or 0) then best = c end
		end
		local y, h = ends[best] or 0, kids.height(i, w)
		kids.put(i, (best - 1) * (w + o.gap), y, w, h)
		ends[best] = y + h + o.gap
	end
	local high = 0
	for c = 1, columns do high = math.max(high, (ends[c] or 0) - o.gap) end
	return high
end
```

The shape:

```lua
-- Paper with torn edges: along each side a point about every step, up to deep inside of the edge.
--: Options = { step = Number, deep = Number }
--: Room = { w = Number, h = Number }
--: Path = { to = Function({ Number, Number }, {}) }

return function(o, room, path)
	--: is(o, Options)
	--: is(room, Room)
	--: is(path, Path)
	for side = 0, 3 do
		local long = side % 2 == 0 and room.w or room.h
		local count = math.max(1, math.floor(long / o.step + 0.5))
		for i = 0, count - 1 do
			local along = long * i / count
			-- The same roughness each time: far digits of a sine.
			local far = math.sin(i * 12.9898 + side * 78.233) * 43758.5453
			local into = o.deep * (far - math.floor(far))
			if side == 0 then path.to(along, into)
			elseif side == 1 then path.to(room.w - into, along)
			elseif side == 2 then path.to(room.w - along, room.h - into)
			else path.to(into, room.h - along) end
		end
	end
end
```

What there is, and the look:

```lua
-- Notes on a board: what there is.
local rules = require("ui.looks")

--: Look = { page = rules.Rule, heading = rules.Rule, notes = rules.Rule, note = rules.Rule }
--: Note = { id = String, text = String, pinned = Boolean }
--: Item = { key = String, look = rules.Rule, text = String, states = Map(String, Boolean) }
--: Page = { title = String, look = rules.Rule, heading = { look = rules.Rule, text = String }, list = { key = String, look = rules.Rule, items = List(Item) } }

return function(notes, look)
	--: is(notes, List(Note))
	--: is(look, Look)
	local items = {}
	--: is(items, List(Item))
	for i, note in ipairs(notes) do
		items[i] = { key = note.id, look = look.note, text = note.text, states = { pinned = note.pinned } }
	end
	return { title = "Notes", look = look.page, heading = { look = look.heading, text = "Notes" },
		list = { key = "notes", look = look.notes, items = items } }
end
```

```lua
-- Torn paper on dark felt.
local rules = require("ui.looks")
local notes_page = require("example.notes_page")

local felt, ink, cream = rules.color("felt", 0xff2d4a3e), rules.color("ink", 0xff2b2118), rules.color("cream", 0xfff6ecd2)
local gold = rules.color("gold", 0xffffd45e)

local look = {
	page = { fill = felt, color = cream, across = 1, down = 1 },
	heading = { size = 2, down = 0.5 },
	notes = { lay = { by = "bricks", with = { gap = 0.75, least = 11 } } },
	note = {
		fill = cream, color = ink, across = 1, down = 0.875,
		shape = { by = "torn", with = { step = 0.5, deep = 0.25 } },
		when = {
			{ state = "pinned", fill = gold },
			{ hovered = true, size = 1.25 },
			{ below = 30, across = 0.75, down = 0.75 },
		},
	},
}
--: is(look, notes_page.Look)

return look
```

The page:

```html
<body>
	<h1>Notes</h1>
	<ul id="notes" class="notes">
		<li id="n1" class="note">Buy strings, the thin ones break first</li>
		<li id="n2" class="note">Garden at six</li>
		<li id="n3" class="note">The bridge of the third song needs another chord before the last line, maybe a minor one, and less reverb</li>
		<li id="n4" class="note pinned">Call Ines</li>
		<li id="n5" class="note">Window order: paper, glass, copper, and somebody who can carry it all up to the fourth floor</li>
		<li id="n6" class="note">River walk on Sunday if it does not rain</li>
		<li id="n7" class="note">Lantern</li>
		<li id="n8" class="note">Ask Yuki about the old tape machine and whether it still runs</li>
		<li id="n9" class="note">Two more verses</li>
	</ul>
</body>
</html>
```

The style sheet (left out: the same colors as variables, and what is the same for all pages):

```css
@property --arrange { syntax: "*"; inherits: false; }
@property --deep { syntax: "<length>"; inherits: false; initial-value: 0px; }
@property --gap { syntax: "<length>"; inherits: false; initial-value: 0px; }
@property --least { syntax: "<length>"; inherits: false; initial-value: 0px; }
@property --shape { syntax: "*"; inherits: false; }
@property --step { syntax: "<length>"; inherits: false; initial-value: 0px; }

body {
	padding: 1rem 1rem;
	color: var(--cream);
	background: var(--felt);
}

h1 {
	padding: .5rem 0rem;
	font-size: 2rem;
}

.notes {
	--arrange: bricks;
	--gap: .75rem;
	--least: 11rem;
}

.note {
	--shape: torn;
	--deep: .25rem;
	--step: .5rem;
	padding: .875rem 1rem;
	color: var(--ink);
	background: var(--cream);

	&.pinned {
		background: var(--gold);
	}

	&:hover {
		font-size: 1.25rem;
	}

	@media (width < 30rem) {
		padding: .75rem .75rem;
	}
}
```

And what the page runs, translated from the first file (`rounds` is the limit for loops):

```js
export const bricks = (o, room, kids) => {
	let columns = Math.max(1, Math.floor((room.w + o.gap) / (o.least + o.gap)));
	let w = (room.w - (columns - 1) * o.gap) / columns;
	let ends = [];
	for (let c = 1, end_c = rounds(c, columns); c <= end_c; c += 1) {
		ends[c] = 0;
	}
	for (let i = 1, end_i = rounds(i, kids.count); i <= end_i; i += 1) {
		let best = 1;
		for (let c = 2, end_c = rounds(c, columns); c <= end_c; c += 1) {
			if ((ends[c] ?? 0) < (ends[best] ?? 0)) {
				best = c;
			}
		}
		let y = (ends[best] ?? 0), h = kids.height(i, w);
		kids.put(i, (best - 1) * (w + o.gap), y, w, h);
		ends[best] = y + h + o.gap;
	}
	let high = 0;
	for (let c = 1, end_c = rounds(c, columns); c <= end_c; c += 1) {
		high = Math.max(high, ((ends[c] ?? 0)) - o.gap);
	}
	return high;
};
```

**The comparison** [T]: nine notes, each its left, top, width and height, in the window and the page. The largest difference was 0.13 pixels in Chromium (390, 900 and 1280 wide,
one of them from right to left, one with a real pointer over a note) and 0.04 in Firefox (900 and 1280).

- **How the page does it:** 33 lines, the same for all, read `--arrange` and `--shape` and run the function of that name when a size changes. The HTML stays clean. The places are set in the
  browser, as any library for this does.
- **What it costs:** a thousand notes took 40 to 90 ms in Chromium, 48 to 64 in Firefox. [T] Long lists are arranged in groups of 100, so bricks have a
  seam at each group. If the places were written between two measurements, it took 2.4 seconds the first time; the script writes them at the end.
- **Without the script** the notes lie one below the other. Until it has run, one may see that for a moment. *Not measured.*
- **The arrow keys** in an arrangement that the layer doesn't know go to the nearest one in that direction, computed from the places. *Not built.*

**A place from a number** needs no script at all. A ring of nine things, written as `room.w / 2 + r * math.cos(angle)`, became `left: calc(…)` with
`sibling-index()`, and was right to 0.02 pixels in both browsers. [T] All current browsers have that, Firefox since August 2026. [R] What CSS can't say, the translator
notices, and gives the function instead.

### Where a place is what is said

On a map, in a piano roll or among nodes, positions aren't layout but content. **A thing can carry numbers:** a note has `start`, `long` and `pitch`, and the look says
what they mean, `x = start * zoom`. In the page they are `style="--start: 4; --long: 1"`, and zooming changes one variable. Somebody writing by hand would do the same.

`placed`, whose positions the program computed, isn't needed any more. How numbers move is in section 5.

### Which edge a line of text begins at

- **The order within a text** comes from the text itself, on both sides. In the page: `unicode-bidi: plaintext`.
- **The edge** comes from the page's direction, and a look can say another one.

With that, 31 of the 34 texts at 390 pixels from right to left were right in the page, and "100000 songs" stays that. [T] The other three were second lines of wrapped texts. There the
page is right and *the window is wrong*: it puts lines at the left of their box. `text.layout` needs an edge for lines.

### A field in something to choose

ARIA allows no controls in an `option`, but does in a `gridcell`. So:

- **A table with things to choose is a grid,** and its cells can hold fields and buttons. The songs already are one in the page. In the window `ui/list` says `listbox` and
  `option` today, and has to say grid, row and cell.
- **A list to choose from holds only text** and is a `listbox`. A field described in it is an error.

### The song program

This is from the first round, when conditions were called `narrow` and had fixed names; now they stand in `when`, as above. It ran in both, unabridged, checked with 0 errors. Four mistakes put in on purpose were all reported: a kind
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
| plane | scrolling both ways, by wheel, finger, keys and bars | how far an arrow scrolls. Larger and smaller, and moving it with the mouse, are ours, the same as in the window |

`ui.md`, section 15, leaves some of these open. In the page the browser has already decided them. The window
could follow it, or the page could be brought to do what the window does. That is a matter of how it feels to use, so I leave it open.

## 5. Where the program runs, and what crosses the network

**Being designed again,** in `javascript.md`: the UI's own code is to be compiled to JavaScript and run in the page, while the things stay on the computer. What follows is the older design, where all
of a program stays there. What was measured still holds.

```
 songs ─▶ description ─┬─▶ window
 (one)    (each device)└─▶ HTML ──what changed──▶ page
                 ▲                                  │
                 └────────── what was done ─────────┘
```

**In the program's own place, not in the browser.** The songs, files and other programs are there. Running it in the
browser would work without a connection and answer at once, but needs two copies of the songs that are brought together again, and Lua in the
browser, as an interpreter or compiled.

**When the computer can't be reached,** its UI can't be used. On a phone the program can instead run on the phone itself, in Termux, with the page in the phone's own
browser. For the page nothing is different: the line is just short. What it needs:

- **The program has to run without a window,** and so without fonts, HarfBuzz or a GPU. *Done:* a page of the songs loads 0.27 MB of Lua and nothing of these. A field is a text with its selection and undo (`text.edit`); only a window lays it out (`ui.typing`). A test keeps it so.
- **It can end at any moment.** Android ends processes in the background, by a limit of 32 for all apps together or for using much processor time; since Android 14 a switch in the developer settings turns that off. [R] So `ui.kept` saves
  after a change, not at the end, the program starts no helpers, and does nothing while nothing happens.
- **The page can be thrown away as well.** Loaded again, it's where it was. Its connection comes back by itself.
- **A key is needed there too:** every app on the phone can reach a port of the phone. And browsers don't separate cookies by port, which section 7 deals with. So each program also gets a name of its own, such as
  `songs.localhost`. *Not tried on a phone.*
- **No HTTPS is needed there,** as browsers trust the machine itself. [R]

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

### Numbers that move

Three cases, and in each the question is who has the number.

**Dragged by the person: the page has it.** A slider, a node, the zoom, a note's length. The description says which number a gesture changes and how: `drag = { x = "start", step = 0.25 }`,
or a function of numbers. While it is held, the page changes the variable and nothing waits. The program is told on the way, only the newest value. After letting go,
the page keeps its value until the program has answered; the answer counts, also if it says no.

- A *wire* between two nodes is a drawing that is given the boxes of the things it names, so it follows in the page as well: 0.03 ms. [T]
- Zooming 5,000 notes with one variable took 30 to 35 ms [T], too long for each frame. So notes too have to be there only when they are near, as lines of a table are.

**Computed by the program all the time: only numbers cross.** Physics, a playing position, a level meter. Any library may compute them, Box2D as well. A thing says that its `x`, `y` and `turn` come
from a stream. What crosses is one time and three numbers for each thing.

| 100 thrown boxes, 20 times a second, a line of 100 to 180 ms [T] | shown at once | 60 ms late | 120 ms late |
|---|---|---|---|
| frames without anything new to go to | all | half | 6 of 242 |
| how far a step is off, median / 95% | 2.0 / 4.1 pixels | 1.7 / 4.1 | **0.0 / 0.4** |

- **How much:** 604 bytes a time, 12 KB a second.
- **Between two answers** the page goes evenly from one to the next, and so shows everything a little late. That's what makes it smooth; showing at once jerks. How late follows from how unevenly they
  come.
- **At a bounce** it cuts the corner, by up to 3.4 pixels here. Whoever minds sends more often.
- **When nothing comes** it stands still. Guessing further would let things go through walls.
- **Pushing one of the boxes** shows an effect only after the trip and that delay. A game with quick hands needs its physics in the page, and that isn't possible here (section 11).
- **In the window** the same numbers arrive without a line in between, and none of it is needed.

**Known beforehand: a movement.** A curve, from where to where, how long, or a function of time. That crosses once and runs in the page. A playing position is this, not a stream: "at 12.4 seconds, going on".

The program doesn't describe anew for each of these numbers. They go past `changes`, right to what shows them.

### What is typed before the field is there

F2 asks the program for a field, and the first letters used to go to the list. At 200 ms, "Blue Aardvark" became "dvark". Both ways out were built and worked in Chromium
and Firefox, typed quickly and slowly [T]:

1. **For every key that a program has taken,** the script holds what is typed next until the answer comes. Then it goes into the new field, or to the list if there is none. Nothing is lost, but nothing is seen for 200 ms.
2. **For a text that says it can be edited in place,** the page opens the field itself, at once. The program is told and agrees, or takes it away again. The answer must not
   replace the field, so lines are changed piece by piece instead of being swapped.

The second is what a rename should be described as, and the first is there for all else. Phones decide it: Safari opens the keyboard only if the field gets the focus within
the touch itself, not a trip later. [R] *Not tried on a phone.* While keys are held, an input method can't compose; there only the second way helps.

**When the connection is lost:** the text stays in the field, and more can be typed. When it's back, both sides tell what the other
missed; tried with a search typed while cut off. [T] Presses are different: whoever pressed Delete, saw nothing and went away doesn't want it to happen ten
minutes later. So once the page knows that it's cut off, buttons do nothing and it says so. What it
says, and where, is up to the program. The songs of `examples/run.lua` do it like that. [T] If the program was started again, the page gets a whole new one with what `ui.kept`
had saved.

**Two devices at once** are two UIs of the same songs, as two windows are: `kept:under(device)`. Each has its own search, choice and place. A
change by one shows in the other. [T] A device that wants to go on where the other is takes its name, and then they share all of it. Both have to be possible, as what
is meant depends on what one is up to (`ui.md`, section 14).

Undo takes back what was done from the same device. All windows on the computer itself count as one. (`javascript.md`, section 4)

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
- **Songs over the line** don't have this: the page only knows the names of what is near, so the browser's search finds those alone. The page's own search has all.
- *Not tried:* the browser's search window itself, and whether the mark on the found word survives when the words are replaced by real lines.
- Jumping to the middle by the bar showed lines after 40 ms in Chromium. Firefox without a screen took 2 to 5 s, as it hardly draws
  then; that says nothing about a real one. [T]
- **An element can't be higher than about 33 million pixels, 18 in Firefox.** [R] That's a million lines in Chromium, half of that in Firefox.
  Beyond, the browser's bar can't be used as it is.
- The window has no height of the whole and never jumps. The page has a guess for each group and corrects it; browsers keep in place what is seen, Safari only from
  27 on. [R]
- All 100,000 chosen is said as "all", not as 100,000 changes: the page gets the name of a set (`store.md`, section 8).

## 7. Who may connect

**What is handed out is a description,** not the machine and not the program. It can be the whole UI or less: one list, one button, the same without anything to press. A program describes it like any other.

**Nothing knows who holds a link,** the person themselves or somebody else. So there's no such distinction. Whoever has the key can do what is in that description, until it's taken back. By default there is nothing to connect to: no port is open. Somebody says at the
computer "show this on another device". Then:

*Built:* `lua/web/server.lua` and `devices.lua`, handed to a program as `sys.web`; `connecting.lua` describes the window for it, which `examples/run.lua songs browser window` opens. Tried with Chromium and Firefox. [T]

1. The window shows a link and the same as a picture to scan, a QR code (ISO/IEC 18004, `lua/web/qr.lua`). zxing-cpp read it out of pictures of the window, at scale 1 and 1.5 [T]; no phone has tried it yet. When a link was used or is too old, there is another one. In it is a random word that works once and for a few minutes. It stands after the `#`, so it isn't sent
   along or written down anywhere on the way.
2. The device opens it and gets a key of its own: a cookie of 32 random bytes that scripts can't read and other pages can't use. It belongs to a path that is random, too, and that only this device has (see "Other programs under the same name"). The program keeps only one hash of both.
3. The computer shows which devices were let in, how long ago, and whether one has the page open now, and can end it for each one. What it calls them, such as "Firefox on Android", is what their browser says of itself, so it only helps to tell them apart.

What such a device can do is what the description offers, no more: press what is shown, type into what is shown. The program checks that for each thing done (section 5), so leaving a button out is enough. *What a program lets one do with files, it lets a connected device do as well*, so what is handed out has to be shown when it's handed out.

**On top of that,** as is usual: only requests for its own name are answered (otherwise any web page could reach it through a name that it
points at this address), only those from its own page, and the page runs no script but ours, which `Content-Security-Policy` says. Programs send
descriptions, never HTML or scripts, so no title of a song can become one.

### Other programs under the same name

**A browser sends a cookie to each port of a name,** whatever the cookie is called [R]. So another program under our name, such as `machine.example:8443`, would get our key as soon as the device opens it, and any web page can lead a browser there with a link. That scripts can't read the key, and that other pages can't use it, doesn't help: it's a server that reads it, and a server can write any `Host` and `Origin` itself.

Without anything against it, it would be like this:

| who | would get the key |
|---|---|
| one of another user, in a container or in a sandbox, or on a phone another app | yes, on an address without HTTPS, such as `localhost` |
| one that anybody can reach at the name of the machine, without HTTPS | no, if ours has HTTPS: the cookie is then only for encrypted connections, and the certificate belongs to what stands in front |
| one that the same `tailscale serve` hands out at another port | yes |

**So each device has a path of its own,** `/3f9a…/`, 16 random bytes, and all that is ours lies in it. The cookie is only for this path, so a browser sends it to no port that isn't asked for exactly that. The path is as secret as the key: who knows it can lead the browser to it at another port, and gets the key.

- **How `/` leads there:** the page keeps the path in `localStorage`, which browsers separate by port, too [T]. Never in a cookie, which would go to each port. If it was deleted (Safari does that after 7 days of use without a visit [R]), the device needs a new link, or somebody opens the address with the path, such as from a bookmark.
- **Where it doesn't get:** into a `Referer`, a message of the program, or an answer to anybody without the key. The program keeps only one hash of path and key together. An unknown path, a known one without the key and a key at the wrong path get the same answer.
- **Who sees the address,** in a photo of the screen, say, has no key by that. They would also need a program under our name. Ending the device helps against both.
- **It costs** an address that nobody can type, and nothing else: the first page, pictures and sounds work as before. All addresses in a page have to be relative.

*Tried in Chromium and Firefox with a second server under the same name* [T]: it's opened from our page, then at `/`, `/line` and a guessed path, and gets no cookie, no path and nothing of what is kept. At the right path it gets the key, which shows that the test would notice. After a device is ended, its path leads nowhere (`tests/entering_test.lua`, `tests/web_test.lua`).

**What stays open:**

- **Programs of the same user on this computer** can read what we keep and what the browser keeps, or press the keys of the person. Nothing here is against that; only a sandbox around them would be.
- **Another program can crowd our cookie out** by setting many for our name. Then the device has to come in again. A key it sets itself gives it nothing.
- **It can look like us,** at its own port, and ask for a new link. A page can't prevent that.
- **Several programs under one name and one port,** `machine.example/songs`: for a browser they're one page with one storage. So ours refuses to be handed out like that: an origin has no path.

*Not taken:* a second secret that the page says in `/line`: the other one would still get the cookie, so nothing of the program could be in the first page, pictures and sounds. A name for each program, `songs.example`: closes nothing by itself on this machine, as each program here can listen there at another port. With Tailscale each name is a service, which only a machine with a tag can offer and somebody has to allow [R]. It stays good on top, against crowding out.

### What others do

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

**What `tailscale serve` does to a request,** by its source, version 1.106.7 [R]:

| | what arrives here |
|---|---|
| `Host`, `Origin` | as the browser sent them, so the program has to know the address outside, as the first of its origins |
| WebSocket | gets through, over HTTP/1.1. The rest is HTTP/2 between browser and Tailscale, HTTP/1.1 from there on |
| added | `X-Forwarded-Host`, `X-Forwarded-Proto: https`, `X-Forwarded-For` (the device's address in the network), `Tailscale-User-Login`, `-Name`, `-Profile-Pic`. Not the last three if the device has a tag. What a browser sends under these names is taken out |

The program uses none of what is added. One in front that sends another `Host` than the browser's gets 421, or 403 for the word of a link and the live line if that `Host` is one of ours too, so it has to be told to leave it alone.

*Tried in Chromium and Firefox* [T] with a small one that does the same, with HTTPS and HTTP/2 (`tests/front.js`): a device comes in, the live line works, the cookie is only for encrypted connections, and another program at another port of the same name gets nothing. Not tried with Tailscale itself.

**On this computer only.** If the first origin is `localhost` or another name of the machine for itself, a phone that opens the link would look for the program on the phone. So the window with the link then shows no picture to scan, and says that the link is for a browser on this computer.

## 8. How window and page can't drift apart

What's on one side can't be missing on the other if there's no place to write it only once:

1. **The checker.** A thing is one of the kinds. A translator that leaves one out isn't accepted. Looks are data with fixed names, so a word that only
   one side understands can't be written. The names of a function's options are compared with those that the function reads, when a look is loaded. *Not built.*
2. **The same positions.** A test shows random descriptions and looks both ways, with the same font, and compares where each text and box is.
   *Built* (section 14). Before that it was tried with the song list, at 390, 500, 640, 900 and 1280 pixels, from left to right and from right to left [T]:

   | | largest difference |
   |---|---|
   | width of a text | 0.03 pixels |
   | across | 1.7 pixels, as the window rounds the width of a text up |
   | down | 1.1 pixels, if the height of a line is given |
   | where lines break | none |

   At 390 pixels from right to left, three texts were off by up to 257 pixels.

   It found two mistakes on its first day. *My window put columns at the wrong edge from right to left;* corrected. And *the direction of a text,* now settled in section 3. Without a given height of lines, browsers round
   it to whole pixels, Chromium down, Firefox up, and after 20 songs that is 13 pixels.

   **Each function of numbers** gets the same test without anybody writing it: random children and rooms, once as Lua, once in the browser, and once as its CSS if it has some.
3. **The same meaning.** What `ui/meaning.lua` says about the UI is compared with the tree that the browser makes for screen readers. The
   browser's tree has the grid, the lines, the column headings, what is chosen and which keys there are. [T] *Built* (section 14).
4. **The same steps.** A test of a program is written once, in the words of `ui/trial.lua`: press the button Undo, type, press a key. It runs in the trial and in
   Chromium and Firefox. The prototype did twelve such steps in both browsers, among them the user's own with Ctrl+click and Delete. [T]
5. **The page as somebody writes it.** No style in an element but its own numbers, nothing placed by the program, no `div` without a name, each
   control has a label, `axe-core` finds nothing. run-game has such a test already. [R]

**What this can't promise:** how glyphs are drawn, native selects and scroll bars, effects that bend things (`screens.md`). But no browser lets a real button be bent and still be pressed where one sees it. If that is used,
the page shows the UI unbent.

## 9. What runs in the browser

**Being designed again,** see section 5.

One script, the same for all programs, written by hand in JavaScript. The prototype's has **167 lines, 3.2 KB packed**: tell what was done, 30; show what
changed, 60; fetch lines, 15; keys and choosing in a grid, 60. This round added 31 for typing after F2 and 33 for running functions. The finished one will have about 900, with menus, gestures, streams and drawings. [C]

- **The functions of numbers of a look** (section 3) came to 0.7 KB packed for bricks and torn paper.
- **What the list does** is decided by `ui/list.lua` alone. The script only guesses the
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
- **Section 8:** a movement would have to be data as well, such as a spring's stiffness, that CSS can take as a curve, or a function of the time (section 3).
- **Section 9:** "changes on top" become easier, as looks are data.
- **Section 13:** the steps below come before 7.
- **Section 15:** what browsers decide by themselves (section 4 here), and what "back" and the address of a page mean. A window has neither.
- **Section 16:** is replaced by this.
- **In `ui/list`:** a table to choose from says grid, row and cell; `listbox` is only for plain texts.

**What the window loses:**

- Arrangements that read or do something else than numbers. Of those in use, `whole` goes away and "as high as its content, but at most 240" becomes a word.
- Backgrounds that are any drawing code. A shape or color function takes their place.
- Columns as wide as their content in long tables.

**What still can't be done,** on either side or only one:

- *Bent real buttons in a page* (section 8). The page shows them unbent.
- *A program that draws each frame itself,* such as a game's picture. That would be a video over the network, or the program in the browser. A canvas for it isn't part of this.
- *Quick games over a slow line.* What a push does is seen a trip later.
- *Another site within ours:* a page could, the window would need a browser. So it isn't offered.
- *Text around pictures, in columns, broken at syllables:* CSS can, our text layout can't. Until it can, the words don't exist, or the two would differ.
- *An arrangement by function in a table of 100,000,* without seams at each group of 100.

**What it gets:** shapes, layers, movement, a test for right to left and for narrow windows for free, two looks without two descriptions, tables.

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
| **new:** the script | | about 900 (prototypes: 231) |
| **new:** functions of numbers: translator, limits, `calc()` | | about 400 (prototype: 170) |
| **new:** numbers of things, gestures, streams | | about 300 |
| **new in the window:** filled shapes, gradients, tiled, stretched and cut pictures, shadows | | about 500 |
| **new in the window:** turning and scaling, text too; or it waits for the GPU (`screens.md`) | | about 400 |
| **new in the window:** lines at an edge, room between letters, movement by a clock | | about 200 |
| **new in the window:** boxes that scroll within, sticking, carrying things | | about 200 |
| *later:* text around pictures, columns, large first letters | | about 600, and the hardest of these |
| **new:** HTTP, WebSocket, listening | | about 600; run-game has an HTTP server to start from |
| **new:** handing out, keys, who is connected | | about 300 |

**In which order,** each with something to try. Sizes are lines with their tests left out, [C]. *Steps 3 to 7 are being designed again,* with `javascript.md`:

| | | |
|---|---|---|
| 1, built | Rules with conditions, the ready arrangements as modules, the song program as a window. Grid in `ui/list`, lines at an edge | 1,300 |
| 2, built | The page as a file, and the comparison of positions | 500 |
| 3 | Functions of numbers: arrangements and shapes on both sides, the notes from section 3 | 600 |
| 4 | The live page on this machine: WebSocket, what changed, typing, editing in place | 1,100 |
| 5, built | All kinds and controls | 600 |
| 6 | Numbers, dragging, streams, by area: a piano roll and nodes to try it | 500 |
| 7 | Handing out, other devices, running in Termux | 400 |
| 8 | Layers, pictures, turning in the window, *built;* movement | 1,000 |

3 comes this early as it's what the rest of the words depend on. Whatever a function can say needn't become a word.

### What speaks against it

- **The basic words are still a fixed set.** What concerns text, above all, can't be added by a function.
- **A function's arrangement needs the script** in the page, and CSS of the same meaning is the better page. Most people won't write it.
- **A second, very small language.** It's a part of Lua, but somebody will want a string in it.
- **Two engines for layout,** and only tests say that they agree. Each new word has to be tried in three browsers. Safari wasn't.
- **The page is as good as the program's names.** Whoever calls a rule `x1` gets a class `x1`.
- **It depends on new things in browsers:** nested rules, `popover`, `hidden="until-found"`. An old phone gets less.
- **Each press takes a trip.** Good over a network at home, noticeable from far away.
- **A port that can be reached** is a danger that a window isn't.
- **What the prototype didn't try:** the menu in the page, switching the look while connected, the tiles in a window, touch, Safari, a real phone, Termux, a screen reader in the page,
  dialogs, selects, access and encryption; layers, movement, color functions, dragging with a real pointer. The streams ran in Chromium only.

## 12. Ten real pages

Opened in a private Chromium at 1280 × 860 and counted what each uses. [T] Whether they can be described is concluded, not tried, except where it says so. [C] "Window" means: the word exists, but today's window can't draw it.

| | what it consists of | described? | as HTML | what's missing |
|---|---|---|---|---|
| **Neocities, [alice](https://aliceinavocadoland.neocities.org)** | 55 elements. Photos in torn frames and texts lie anywhere on crumpled paper; pointing at a photo shows a word | yes: pictures, `pinned`, `hovered` of what is around | better than now: `figure`, `details` instead of `div`s with script | kinds for a picture and for something that unfolds |
| **Neocities, [linwood](https://linwood.neocities.org)** | 91 elements, 4 framed pages, 4 boxes that scroll. Painted signs as navigation, tiled forest, two columns | nearly all | `nav`, `main`, `section`. The navigation is a part, not a framed page | boxes that scroll inside the page; *another site's page within ours* can't be in the window. Window: tiled and stretched pictures |
| **[Melonking](https://melonking.net)** | 31 elements, almost all by looks: turning rings, masks, blending, a canvas, sound | the looks yes, with functions; the canvas no | short, with a real `a` for "enter" | sound; free drawing by the program for each frame. Window: turning, masks, blending |
| **Carrd, [a profile](https://caycepollard-demo.carrd.co)** | 56 elements: a card with picture, name, text, six icons | yes, all | `main`, `img`, `h1`, `p`, `ul` with named links | links with a drawing and a name |
| **Carrd, [Benesumi](https://benesumi.com)** | 1,494 elements, 48 animated, 341 with transitions, sections that replace each other | yes | `section`s, `dialog` for the large picture | which section is shown has to be in the address, so that "back" works |
| **Map, [OpenStreetMap](https://www.openstreetmap.org)** | 25 pictures at places, buttons and a field above them | yes, with numbers | pictures with `--x --y`, the zoom on the map | pinching; things that come by area rather than by line. A map drawn from shapes needs too many elements |
| **Piano roll, [Signal](https://signalmidi.app)** | 217 elements and 4 canvases. The notes are in a canvas, so no screen reader finds them | yes, and better | a `ul` of notes, each with `--start --long --pitch` | as above: by area. *Tried: 5,000 notes and zoom* |
| **Nodes, [React Flow](https://reactflow.dev/examples/nodes/custom-node)** | nodes as elements at places, wires as `svg`, a small overview | yes | nearly the same | dragging from one thing to another; how a wire is said to somebody who can't see it. *Tried: a node with its wire* |
| **Inventory, [Minecraft recipes](https://crafting.thedestruc7i0n.ca)** | 1,115 elements, 254 pictures, 780 at places by hand, 523 with a style of their own | yes | a grid of cells with picture, name and number | dragging as above, also by keys; pictures enlarged without blur; one cut from a sheet |
| **Magazine, [Quanta](https://www.quantamagazine.org)** | 1,593 elements. A picture over the whole width, large headings, things that float | yes, but for the flow of text | `article`, `figure`, `h2` | text around a picture, in columns, and a large first letter. CSS has them; the window's text can't do any of it |

**What follows from it:**

- **Nothing failed for lack of an arrangement.** With functions and numbers, all ten can be arranged. That was different with four words.
- **The kinds were too few:** `picture`, `figure`, `unfold` (`details`), `quote`, `code`, `sound`, `film`; and `nav` and `article` as sorts of `section`. The test for a new kind stays: does HTML have it?
- **Two gestures are missing:** carrying one thing to another, and pinching.
- **Two of them need things by area,** a source that is asked "what is between here and there".
- **The window is behind, not the page.** Today it draws colors, rounded boxes, lines, text and whole pictures. Pages like these need much more (section 11).

## 13. What programs and looks decide

These aren't questions for the design. The layer makes each possible and chooses none:

- **Undo on several devices:** what each device did or what was done last anywhere. The history says who did it; the program picks. As before, the button says what it would take back.
- **Whether something moves or grows** when it's pointed at.
- **What a page shows when the connection is gone,** and where.
- **Whether two devices share search, choice and place.**
- **What the controls of a browser do otherwise than the window** (section 4).
- **What "back" means,** and what is in the address.

Not decided here, as they get designs of their own: bringing the same things together on several devices, and the certificate for HTTPS.

## 14. What is built

Steps 1, 2 and 5, and the words of step 8. Nothing in them depends on how the live page is made: no function of a look is translated, and the page is only a
file. What a control does in it is what a browser does without a script.

| | |
|---|---|
| `lua/ui/things.lua` | what a page is described with: `page`, `heading`, `text`, `picture`, `link`, `button`, `field`, `check`, `one_of`, `unfold`, `group`, `table`, `plane`, `dialog`, and menus |
| `lua/ui/looks.lua` | rules and conditions, as data; what can't be said of a kind |
| `lua/ui/lays.lua`, `lays/` | the four ready arrangements, a file each. Each says how it places things in a window and what it is in CSS |
| `lua/ui/shown.lua`, `state.lua` | the description as elements for a window, and which conditions hold |
| `lua/ui/dress.lua`, `marks.lua`, `shifted.lua` | rules as boxes, layers and shadows of a window; ticks and triangles; what is turned or scaled |
| `lua/ui/radios.lua`, `asking.lua` | what buttons of which one is on do; what lists, selects and menus ask about items that may not be here |
| `lua/ui/markup.lua` | the description as elements of a page, as data. It also compiles to JavaScript (`javascript.md`) |
| `lua/ui/page.lua`, `styles.lua` | those elements as HTML, and a look as CSS |
| `lua/example/song_page.lua`, `song_looks.lua` | the songs, and their two looks |
| `lua/example/song_handed.lua`, `song_handing.lua`, `song_pages.lua`, `stored_songs.lua`, `song_opened.lua`, `line_records.lua`, `own.lua`, `examples/songs_page.js` | the songs for pages on other devices (`javascript.md`, section 4), and where they are kept (`store.md`, section 8) |
| `tests/songs_shared_test.lua`, `songs_shared.js` | two browsers and a window with the same songs |
| `lua/example/controls_page.lua`, `controls_look.lua` | one of each control |
| `tests/page_test.lua`, `browser.js` | the comparison, and what drives the browsers |

`bin/luajit examples/run.lua songs page=DIR` writes the page, and so for `controls`.

**The words of a rule:** `lay`, `across`, `down`, `before`, `after`, `top`, `bottom`, `least_w`, `most_w`, `least_h`, `most_h`, `size`, `weight`, `color`,
`align`, `fill`, `line`, `round`, `ring`, `behind`, `front`, `shadows`, `solid`, `turned`, `scaled`, `blend`, `cut`, `spread`. The top of `looks.lua` says what each means. **All
conditions** of section 3 are there. The rest of the table in section 3 isn't there and can't be said, neither for the window nor for the page alone.

**Where the focus is** can always be seen: each side draws a ring of 2 pixels in the color of the text where a look says nothing of `active`. A look can replace it
by saying something for `active`.

**What a look can't say,** as the two would differ. `looks.check` refuses it with a reason:

- `solid`, `turned`, `scaled`, `blend` and `cut` for `page` and `top`, which are always all there.
- Shadows, a line, a ring and round corners for the `page`: its body ends where its content does, a window doesn't.
- `behind`, `solid`, `turned`, `scaled`, `blend` and `cut` for the table that a page is about: they're about all of its lines, and a window only knows those that are
  seen. What lies behind can be said of the page.
- `tiles` for a menu or a dialog, `places` for a menu or for `choices`.
- A weight other than 400, if there is no font for it. The bundled font has only that one, so this is tried with a font made for the tests.

**What differs from the design:**

- **`within` means anything around,** not only the nearest with that name, as a CSS selector does. It can also name a kind.
- **What `active` means** goes by the kind, as in browsers: a button shows it only after Tab, a field and a line always, and a group, a table or a cell if
  something in it has the keys.
- **A field would like to be 12 heights of its text wide,** and never gets narrower than 3, however long the text in it is.
- **`fit` columns are** `minmax(auto, max-content)`, and things below each other stand in one column of `100%`, so that something wide breaks and
  doesn't widen the rest.
- **A condition of a kind is said again in a named rule** where that rule would otherwise win over it. In a look the later one wins, in CSS the one with more
  selectors.
- **A table with any number of lines is the `main` of its page.** Elsewhere it is as high as its lines, up to `most_h`.

**What the page doesn't do without a script:** choosing in a table and its keys, the arrow keys of a menu, the menu of a group or a table (the right button gives the
browser's own), and the third state of a check, which looks and is announced as off. Whatever changes a thing of the program does nothing either.

**What looks different, and stays so:**

- An open list of a `one_of` looks like the browser's.
- What sticks out because it's turned or scaled can be scrolled to in a page; a window doesn't count it.
- Beside a `top` that is narrower than the window, a page shows what is scrolled or sticks out upward there. In a window, what the page is about ends below `top`.
- While a menu is open, a browser still shows what is hovered outside of it.
- A check gets the focus when it is pressed, in a browser when its text is let go.
- The arrow of a button that is too narrow for it is drawn over what comes after it in a page, as something cut lies over what isn't, and under it in a window.
  What is pressed there is the same in both.
- The edges of tiles, cut shapes and flat arcs are smoothed a little differently by each program.

**The comparison** goes through these, each in Chromium 158 and Firefox 160, from both sides, at up to five widths:

| | |
|---|---|
| places, sizes and colors of all boxes, and of each line of text | each word and each condition on each kind; the songs in both looks; `controls`, also with a menu open; 120 random descriptions |
| the same with the person's text one and a half times as large | songs, controls, other kinds |
| pixel by pixel | what is drawn: each paint on each kind, the top over what is behind the page, the weights, random looks |
| what a screen reader is told | songs, controls, other kinds, with a menu or a dialog open |

Boxes agree within 0.35 pixels. [T] Texts are allowed 1.5 pixels down, as browsers round where a line stands. In Firefox each field adds up to 0.5 pixels, as it
rounds their height. A pixel is the same if its color lies between those beside it in the other picture, give or take 24 of 255; at most 40 may not be.

**What a screen reader is told** is the same in role, name, value and state, in the same order. [T] Firefox answers only how many there are of a role and a name, so
states and order are compared in Chromium alone. These aren't compared:

- The parts of a page (`banner`, `main`, `search`), for which a window has no word, and a search field, which is a field there.
- How a line is called as a whole: each puts it together from its cells in its own way.
- What a browser says of a list that isn't open.

It's left out of the random ones where browsers don't agree with each other, or nobody can say who is right:

- In Firefox: fields and tiles in a group that is as wide as what is in it. It gives a field the width of 20 letters there.
- Planes in a group. Where that is as wide as what is in it, a page never makes them narrower than they would like to be, which is 20 heights of the text, and a window does.
  CSS can say that something would like to be so wide, but may be narrower, only of what is replaced, such as fields. The same goes for tables.
- In Firefox: something that covers a share and another column. If it says how wide it has to be, the share gets no wider there.
- Tiles with a widest width, in a group that is as wide as what is in it.
- Lines that fill their room to within 0.35 pixels, if that makes a difference. That may be one page in ten at most; it was about one in fifty.
- In Firefox: a piece of a broken word that is a little wider than its line, as Firefox measures it within the word. The window measures it as it's drawn.
- What is higher than 3,000 pixels.
- Dark, less movement and no hovering were compared in Chromium only, as Firefox on this machine is locked to dark by a policy.

**Where what a control does, how it's drawn, and the things themselves still touch,** which matters for running a part of this in the page:

- How far a key goes in a list comes from the arrangement (`by`).
- `song_view:undo` changes the songs, the search and what is chosen in one go.
- In the description, `press`, `done` and `row` are functions that reach into all three.

### A plane

Something that is seen from above, such as a map or a scan: a picture as large as the plane, shown larger or smaller, and scrolled both ways. It is a `figure` with
`role="group"`, as HTML has no element for it. The browser scrolls it; `page/planes.js` tells `ui/plane.lua` how much room there is and where it stands, and is told
how large it has to be and where to scroll to, so the window and the page run the same calculation.

- **All of it** needs no script: `width: min(4000px, 100cqw, 100cqh * 4000 / 6000)`, from the numbers in its `style`. Any other size is `--wide` there.
- **Larger and smaller:** the wheel with Ctrl, which is also what browsers make of two fingers on a touchpad; two fingers on a screen; `+`, `-` and `0`; and
  buttons of the program, as nothing may need two fingers (WCAG 2.5.1). A wheel alone scrolls. Between 1/64 and 32 times.
- **The arrows** scroll it as long as there is something further that way. Otherwise a button that has the arrow as a key gets it.
- **100 %** is one unit of the plane for one logical pixel, as browsers do it.
- **What a look can't say** of it is room inside, as what is on it has its place up to the edge.
- **Marks** stand on it by place and size in its units, and the table beside it has a row for each. Both have the same `list`, so a chosen row is a chosen mark, and each
  side brings into sight what was chosen on the other. The marks are only for the pointer: the table is what a screen reader reads and where the keys are, once instead
  of for each of forty marks. It's also what WCAG 2.5.8 asks for where a mark is smaller than 24 pixels. A look says `mark`, with `hovered`, `pressed` and `chosen`, but not
  `active`, as the keys are never there.
- **A press** is found by `ui/plane.lua` from the places of the marks, not by the browser: the last one that lies there has it. Once the pointer has moved 4 pixels it moves the
  plane instead, also from a mark on, as one can fill all that is seen.
- **Nothing on it is positioned,** only arranged in a grid with margins. What is positioned would lie over the ring of the plane, and over what is turned beside it.
- **With a CSP** without `'unsafe-inline'` for styles, as `web/server.lua` sends one, a browser ignores each `style` that comes with the HTML, so nothing is seen of the
  picture and the marks until the script sets it, which is allowed. The test runs with that. [T] No page over the network has a plane yet; `style-src-attr 'unsafe-inline'`
  would show it before.
- **An area** is given by a person who draws it: a new one, or another place for one that is there. `plane:give(done, area)` asks for it, and `done` gets it once, in whole
  units of the plane, or nothing if they left it. The program's button for that is all it takes.
  - *By dragging.* A new one is done when it's let go. One that is changed is moved by its middle and resized by its edges and corners, and is done by Enter or a button.
  - *By a press on each of two opposite corners,* as nothing may need dragging (WCAG 2.5.7). The first is shown meanwhile, and one can scroll and zoom in between.
  - *By keyboard.* An arrow or Enter begins with an area in the middle of what is seen, a third as wide and high. Arrows move it, with Shift its right and lower edges, by 8
    logical pixels, so the larger the plane is shown, the finer. Enter is done, Escape leaves it.
  - A finger draws as long as an area is asked for, and scrolls otherwise. Two fingers still make the plane larger and move it, and end what one of them was drawing.
  - It looks as the rule `draft` says; without one, dark in light, which can be seen on any picture.
  - All of that is in `ui/plane.lua`, so the window and the page do the same. Neither has another pointer for it yet, nor handles at the corners.

`tests/plane_test.lua` does the same steps in a window and in both browsers, also random ones, and compares which marks are chosen and where the plane is after each: within 1.6 pixels, times
what it was made larger by since. [T] A browser moves what scrolls by itself when it gets another size (scroll anchoring), which is turned off here. Safari wasn't tried; on a Mac it tells of two fingers in a way of its own (`gesturechange`), which isn't listened to.

### Beside what fills the page

A plane, or a text of several lines, fills the page below the top. `side` of a page is a group that stands beside it, in an `aside`: 22 heights of the text wide, and scrolled by
itself. In a page that is narrower than 48 of them it's below, with two fifths of the height. A table as `main` can't have one, as the whole page scrolls with it.

### Who has the focus at first

- **In a window** somebody always has it, so that the keys work at once: who asks for it; else who had it the last time; else the first control of `main`, or of the page if there is
  none in it. It's shown, as if they had come there by Tab. Windows' guide gives it to the control that people are most likely to use first and always shows it [R], and
  GTK gives it to the first control [S]. A list then has its first item active but not chosen, which is what the ARIA practices say of a list of several [R].
- **In a page** nobody has it unless something asks for it. The arrows scroll the page then, and a screen reader begins at its start.

### With a finger, 390 pixels wide

Tried with the songs and the controls, with emulated touch in Chromium 158 and Firefox 160 without a window [T]. No phone, no Safari and no keyboard on the screen were part of it.

**What works:** searching, choosing a song, scrolling, undo, both looks, the menu with its submenu, the dialog, and after a long press renaming and deleting. Nothing sticks out sideways, down to 320 pixels.

**A long press opens the menu** of what is there. Android's browsers send a `contextmenu` for that, after the time that the person has set. Safari on an iPhone or iPad sends none [R], so there the page notices it itself:

- After 500 ms within 10 pixels, which is what iOS itself takes [R]. React Aria waits as long, Leaflet 600 ms within 15 pixels, Radix 700 ms [R].
- Not when the browser begins to scroll, not with a second finger, and not in a field, where a long press belongs to the text.
- The click that follows does nothing. Should Safari send a `contextmenu` one day, there is still only one menu.
- On devices whose main pointer is a finger, texts can't be selected and links have no preview where there is such a menu.

It's only Safari that knows `-webkit-touch-callout`, by which the page tells. The tests say so for the browser. *Not tried on an iPhone.*

**A menu keeps its width at the edge** and moves to where there is room, as in a window. A submenu without room on either side covers a part of its menu.

**What stays open:**

- **Deleting a song takes the menu or the Delete key.** On a phone that is a long press and nothing else. WCAG allows it: 2.5.1 counts a long press among the simple ways, and 2.5.2 and 2.5.7 are about taking a press back and about dragging [R]. Apple asks for more: what is in such a menu is always to be in the main interface, too [R].
- Nothing shows that there is a menu to press long for.
- Several songs can't be chosen with a finger, as that takes Ctrl or Shift.
- Buttons and lines of menus are 28 to 33 pixels high.
- Whether two taps rename a song. In this emulation Firefox counted each tap as a first one. By its source, on a phone it counts the second as a second [R].
- In a window, a finger can't open such a menu at all: only the right button and the keys do.

## Sources

[Numbers of siblings in CSS](https://web.dev/blog/web-platform-08-2026) ·
[grid lanes](https://caniuse.com/css-grid-lanes) ·
[Safari's keyboard and focus](https://bugs.webkit.org/show_bug.cgi?id=195884) ·
Android ending processes: [Termux](https://github.com/termux/termux-app/issues/2366), [explained](https://github.com/agnostic-apollo/Android-Docs/blob/master/en/docs/apps/processes/phantom-cached-and-empty-processes.md) ·
[grid pattern](https://www.w3.org/WAI/ARIA/apg/patterns/grid/) ·
[ARIA practices, list box](https://www.w3.org/WAI/ARIA/apg/patterns/listbox/) ·
Cookies and ports: [RFC 6265, section 8.5](https://www.rfc-editor.org/rfc/rfc6265#section-8.5) ·
Safari's 7 days: [WebKit](https://bugs.webkit.org/show_bug.cgi?id=209501) · Its `contextmenu`: [WebKit](https://bugs.webkit.org/show_bug.cgi?id=213953) · Long presses: [iOS, time](https://developer.apple.com/documentation/uikit/uilongpressgesturerecognizer/minimumpressduration) and [distance](https://developer.apple.com/documentation/uikit/uilongpressgesturerecognizer/allowablemovement), [React Aria](https://github.com/adobe/react-spectrum/blob/main/packages/react-aria/src/interactions/useLongPress.ts), [Leaflet](https://github.com/Leaflet/Leaflet/blob/v1.9.4/src/map/handler/Map.TapHold.js), [Radix](https://github.com/radix-ui/primitives/blob/main/packages/react/context-menu/src/context-menu.tsx), [WCAG 2.5.1](https://www.w3.org/WAI/WCAG22/Understanding/pointer-gestures.html), [Apple's context menus](https://developer.apple.com/design/human-interface-guidelines/context-menus) · Firefox and taps: [source](https://github.com/mozilla-firefox/firefox/blob/main/gfx/layers/apz/util/ChromeProcessController.cpp) ·
[Tailscale Services](https://tailscale.com/docs/features/tailscale-services) ·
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
Tailscale: [serve](https://tailscale.com/kb/1312/serve), [its source](https://github.com/tailscale/tailscale/blob/v1.106.7/ipn/ipnlocal/serve.go), and that of [Go's proxy](https://github.com/golang/go/blob/master/src/net/http/httputil/reverseproxy.go), [HTTPS](https://tailscale.com/kb/1153/enabling-https) ·
[Jupyter](https://jupyter-server.readthedocs.io/en/latest/operators/security.html). For Blazor, Turbo, the largest elements, the
support tables, Android, Safari's keyboard and Chrome I read what a search or a reader gave, not the whole pages. run-game: `docs/ui.md`, `web.md`, `appearance.md`, `web/`,
commits `69793b0` and `ee498bb`.
