-- What a UI is described with: plain data. Four kinds of elements, and parts, which stand for an element that is made when
-- it is needed. docs/ui.md says why these.
local bars = require("ui.bar")
local controls = require("ui.control")
local display = require("draw.list")
local editor = require("text.editor")
local looks = require("ui.looks")
local layouts = require("text.layout")
local place = require("ui.place")

local M = {}

-- What the person asked for, whatever the UI looks like.
--   style(size, weight): a text style at that size times the person's text scale, and at that weight (400) if there is a font
--   for it. lettered(size, letters): the same for text in other letters: "fixed", which are all as wide as each other as far as the font has
--   them, or the name of a family. nil if there is none. has_weights: whether style can be asked for a weight
--   other than 400, which is an error otherwise. rtl: the UI runs from right to left.
--   dark, still, no_hover: they want dark colors, or less movement; they have no pointer that can be over something without
--   pressing it. Nobody finds that out yet.
--: Person = { style = Function({ Number, Optional(Number) }, { layouts.Wanted }), lettered = Optional(Function({ Number, String }, { Optional(layouts.Wanted) })), has_weights = Optional(Boolean), rtl = Boolean, dark = Optional(Boolean), still = Optional(Boolean), no_hover = Optional(Boolean) }

-- An arrangement asks its children how wide they'd be, gives each a room, and puts them somewhere.
-- over, under: of a view: how much further than to its first item and past its last one it can be scrolled. x: where it is from side to
-- side (place.At); an arrangement that can be scrolled that way puts there where it is by now, and others nil.
--: Room = { x = Optional(Number), w = Number, h = Optional(Number), rtl = Boolean, over = Optional(Number), under = Optional(Number) }
-- content(): of a view that ends: how high all that it shows is, if that is less than its own height.
-- least(): the width that a group says it can have in any case (Group.least), if it does; and how wide it is with nothing in it.
--: Child = { widths = Method({}, { Number, Number }), least = Method({}, { Optional(Number), Number }), content = Method({}, { Optional(Number) }), measure = Method({ Number, Optional(Number) }, { Number, Number }), put = Method({ Number, Number }, {}) }
-- Children by number. In a view, one is made when it is asked for.
--: Items = { count = Number, at = Function({ Number }, { Child }) }
--: Arrange = { widths = Function({ Items }, { Number, Number }), place = Function({ Items, Room }, { Number, Number }) }

-- fill(items, room, index, offset): places the items that are seen, and gives the first of them and its offset. An offset
-- of math.huge is as far down as it can be. lead, tail: room that it leaves before the first and after the last one.
-- by(key, room, seen, index, count): for Key; seen: how many are; index: of the active item, 0 for none.
--: Fill = { lead = Optional(Number), tail = Optional(Number), fill = Function({ Items, Room, Number, Number }, { Number, Number }), by = Function({ String, Room, Number, Number, Number }, { Optional(Number) }) }

-- What the nearest element around a drawing that has an `is` is at the moment. focused: also the active item
-- of a view that has the focus. by_key: it got the focus by Tab.
-- seen: only for drawings that ask for it: which part of it is seen, and how many device pixels a logical one has.
--: Status = { seen = Optional(controls.Box), scale = Optional(Number), focused = Boolean, by_key = Boolean, hovered = Boolean, pressed = Boolean }

-- For a group that is drawn above everything else, and takes no room where it is described: a menu is described in its
-- button, and so has its focus, keys and place in the order from there. The arrangement around it doesn't count it.
--   put(child, around, room): measures it and puts it at a place in the UI. around: the box there of the nearest around it
--   that has an `is`. room: the UI's.
--   away(): something outside of it was pressed; whether what lies there gets the press.
--   With away, or if it is modal, nobody outside of it gets anything from the pointer, and Tab stays inside. Keys that nobody
--   inside takes never go on to what is around it.
--: Above = { put = Function({ Child, controls.Box, Room }, {}), away = Optional(Function({}, { Boolean })) }

-- key: who it is among its siblings; its scroll position and focus are kept under that. Without one, its place among them
-- counts for the moment, and nothing is kept.
-- editor: shows its text, selection and caret, on one line, or broken into lines if it is of several, for which a view
-- goes around it (arrange.whole); stamp: another number if anything in it is different.
-- colors: what is drawn in which color, by the names of the marks of its editor's coloring; colored: another number if anything in that is different.
-- wide: it takes all the room it is given, as a paragraph does, and not only as much as its longest line. whole: it stays on
-- one line, and what doesn't fit isn't seen.
--: Text = { kind = "text", key = Optional(String), is = Optional(controls.Is), text = String, style = layouts.Wanted, color = Number, editor = Optional(editor.Editor), stamp = Optional(Number), colors = Optional(Map(String, Number)), colored = Optional(Number), selection = Optional(Number), caret = Optional(Number), wide = Optional(Boolean), whole = Optional(Boolean), halo = Optional(display.Halo) }
-- draw(list, w, h, args, status): called again only if draw, args, the size or status differ. So it must not be a function
-- that is made in the part. w, h: 0 for as large as there is room. parted: it is told which part of it is seen, and called again when that is another.
--: Draw = Function({ display.DisplayList, Number, Number, List(Number), Status }, {})
--: Drawing = { kind = "drawing", key = Optional(String), is = Optional(controls.Is), draw = Draw, args = List(Number), w = Number, h = Number, parted = Optional(Boolean) }
-- one: it counts as the same as the one inside that has an `is`: a press beside that but in here is a press on it, and
-- drawings in here are told how it is. felt: ui.state says whether the pointer is over it, though it has no `is`.
-- clip: nothing in it, except drawings right in it, is seen outside of it less a border on all sides, nor beyond corners
-- that are so round there.
-- as: drawn as one picture, which is let through, turned (radians), scaled, blended or cut as ui.looks has it, with round in logical
-- pixels. It takes the room that it would have otherwise, and lies over what stands beside it, as in a page.
-- under: drawn behind it as large as the window and from its corner, but seen only where the picture is.
--: Under = { draw = Draw, args = List(Number) }
-- begins: when a window opens and nobody has the focus or asks for it, the first in here that can have it gets it. last: it lies over all of the others. bare: how wide it is with nothing in it, logical pixels.
--: As = { under = Optional(Under), solid = Optional(Number), turned = Optional(Number), scaled = Optional(Number), blend = Optional(String), cut = Optional(looks.Cut) }
--: Clip = { border = Number, round = Number }
--: Group = { kind = "group", key = Optional(String), is = Optional(controls.Is), children = List(Element), arrange = Arrange, above = Optional(Above), one = Optional(Boolean), felt = Optional(Boolean), least = Optional(Number), bare = Optional(Number), clip = Optional(Clip), as = Optional(As), last = Optional(Boolean), begins = Optional(Boolean) }
-- place: where it stands, from ui.kept, for views that share that; without it, it has one of its own. bar: told what is
-- seen of the whole. waiting(index): what stands for an item that isn't here yet, for sources that have such.
-- grows: it is as high as what is in it, up to the room that it's given, and would like to be as wide as its first item.
-- ends: it is as high as it's told, and its content() is asked for, so what is around it is placed anew when that changes.
-- holds: it is below something that can get higher or lower. What is seen in it stays where it is in the window then, so that nobody
-- presses something else than what was there, if the root was made again, and this sheet and the window's size are as before.
-- Otherwise only the look of what is above changes, such as when somebody points at it; then it goes along, as in a page.
-- only: all that is in it, for a view of a single thing (M.only), which is then described right here.
--: View = { kind = "view", only = Optional(Element), grows = Optional(Boolean), ends = Optional(Boolean), holds = Optional(looks.Sheet), key = Optional(String), is = Optional(controls.Is), place = Optional(place.Place), bar = Optional(bars.Bar), waiting = Optional(Function({ String }, { Element })), source = controls.Source, item = Function({ String }, { Element }), fill = Fill }
-- make(given): called again only if it is another function, given differs, or something that it read has changed.
--: Part = { kind = "part", key = Optional(String), is = Optional(controls.Is), make = Function({ String }, { Element }), given = String }
--: Element = OneOf(Text, Drawing, Group, View, Part)

function M.part(key, make, given)
	--: is(key, String)
	--: is(make, Function({ String }, { Element }))
	--: is(given, Optional(String))
	return { kind = "part", key = key, make = make, given = given or "" }
end
--: is_function(M.part, { String, Function({ String }, { Element }), Optional(String) }, { Part })

-- A view that scrolls a single thing.
local ONE = { count = function() return 1 end, key_at = function() return "all" end, index_of = function(key) return 1, key == "all" end,
	name = function() return "" end }
--: is(ONE, controls.Source)
local function nothing() return { kind = "drawing", w = 0, h = 0, draw = function() end, args = {} } end
--: is_function(nothing, { String }, { Element })

function M.only(el, fill, bar, grows)
	--: is(el, Element)
	--: is(fill, Fill)
	--: is(bar, bars.Bar)
	--: is(grows, Boolean)
	return { kind = "view", key = "all", only = el, source = ONE, item = nothing, fill = fill, bar = bar, grows = grows }
end
--: is_function(M.only, { Element, Fill, bars.Bar, Boolean }, { Element })

return M
