-- What a UI is described with: plain data. Four kinds of elements, and parts, which stand for an element that is made when
-- it is needed. docs/ui.md says why these.
local bars = require("ui.bar")
local display = require("draw.list")
local editor = require("text.editor")
local field = require("ui.field")
local looks = require("ui.looks")
local layouts = require("text.layout")
local place = require("ui.place")

local M = {}

-- What the person asked for, whatever the UI looks like.
--   style(size, weight): a text style at that size times the person's text scale, and at that weight (400) if there is a font
--   for it. rtl: the UI runs from right to left.
--   dark, still, no_hover: they want dark colors, or less movement; they have no pointer that can be over something without
--   pressing it. Nobody finds that out yet.
--: Person = { style = Function({ Number, Optional(Number) }, { layouts.Wanted }), rtl = Boolean, dark = Optional(Boolean), still = Optional(Boolean), no_hover = Optional(Boolean) }

-- by: how many items further this key goes in the view that it goes to, if it goes anywhere there. Only the arrangement
-- knows. again: the key is held down. time: when it was pressed, in ms of a clock of which only differences count; it may have
-- waited before anybody hears of it. The clock can begin again at 0.
--: Key = { by = Optional(Number), key = Optional(String), text = Optional(String), shift = Boolean, ctrl = Boolean, alt = Boolean, super = Boolean, again = Boolean, time = Number }
-- Where, in the element's own coordinates; device: "mouse", "touch", "pen", "keyboard", or "reader" for a screen reader.
--: Press = { x = Number, y = Number, w = Number, h = Number, count = Number, shift = Boolean, ctrl = Boolean, device = String }

-- Where the pointer is, and the boxes of all that is open above everything else, in coordinates that both have in common.
--: Pointer = { x = Number, y = Number, above = List(Box) }

-- A pointer that was put down on an element and is held. start: it was put down just now. x, y: also outside of it.
--: Drag = { x = Number, y = Number, w = Number, h = Number, start = Boolean, device = String }

-- What is chosen in a view, for those who can't see it. many: any number can be. keys(): in the order of the view.
--: Chosen = { many = Boolean, keys = Function({}, { List(String) }), choose = Function({ List(String) }, {}) }

-- What an element is for the person, and what it takes. It says nothing of looks.
--   role: ARIA's names. checked: "true", "false" or "mixed". choice: of the items
--   inside. columns: what those of a table are called. expanded: whether what it opens is open; popup: the role of that. modal: nothing else can be
--   used while it is there. active: the key of the item that stands for the focus inside;
--   it is brought into view when active or asked is another.
--   focusable: Tab stops here. asks: it wants the focus, now. stays: a press leaves the focus where it is, for controls
--   that act on what has it. key(e): whether it took the key. copy(cut): the text to copy, or nil. context: a menu was asked for, by the right button, the
--   menu key or Shift+F10. entered(at): the pointer moved over it; left(): it isn't over it any more. drag: instead of
--   press. bar: a wheel over it scrolls the view of that bar. scrolls: keys that scroll do so in the view of that bar, which is
--   in it. focused(got, by_key): the focus came or went, and whether by
--   Tab.
--: Is = { role = String, name = Optional(String), value = Optional(String), selected = Optional(Boolean), checked = Optional(String), disabled = Optional(Boolean), choice = Optional(Chosen), columns = Optional(List(String)), expanded = Optional(Boolean), popup = Optional(String), modal = Optional(Boolean), active = Optional(String), asked = Optional(Number), focusable = Optional(Boolean), asks = Optional(Boolean), stays = Optional(Boolean), press = Optional(Function({ Press }, {})), context = Optional(Function({ Press }, {})), entered = Optional(Function({ Pointer }, {})), left = Optional(Function({}, {})), drag = Optional(Function({ Drag }, {})), bar = Optional(bars.Bar), scrolls = Optional(bars.Bar), key = Optional(Function({ Key }, { Boolean })), copy = Optional(Function({ Boolean }, { Optional(String) })), paste = Optional(Function({ String }, {})), edit = Optional(field.Field), focused = Optional(Function({ Boolean, Boolean }, {})) }

-- An arrangement asks its children how wide they'd be, gives each a room, and puts them somewhere.
--: Room = { w = Number, h = Optional(Number), rtl = Boolean }
-- content(): of a view that ends: how high all that it shows is, if that is less than its own height.
-- least(): the width that a group says it can have in any case (Group.least), if it does; and how wide it is with nothing in it.
--: Child = { widths = Method({}, { Number, Number }), least = Method({}, { Optional(Number), Number }), content = Method({}, { Optional(Number) }), measure = Method({ Number, Optional(Number) }, { Number, Number }), put = Method({ Number, Number }, {}) }
-- Children by number. In a view, one is made when it is asked for.
--: Items = { count = Number, at = Function({ Number }, { Child }) }
--: Arrange = { widths = Function({ Items }, { Number, Number }), place = Function({ Items, Room }, { Number, Number }) }

-- What a view shows: things in an order, by key.
--   key_at(index): nil if there is one but it isn't here yet. Being asked is the time to get it; when it is here, the source
--   changes in what count or key_at reads.
--   index_of(key) -> index, there: if it isn't there, the index of the one that took its place, which can be one more than
--   there are. name(key): what typing finds it by, without making its element.
--: Source = { count = Function({}, { Number }), key_at = Function({ Number }, { Optional(String) }), index_of = Function({ String }, { Number, Boolean }), name = Function({ String }, { String }) }

-- fill(items, room, index, offset): places the items that are seen, and gives the first of them and its offset. An offset
-- of math.huge is as far down as it can be. tail: room that it leaves after the last one.
-- by(key, room, seen, index, count): for Key; seen: how many are; index: of the active item, 0 for none.
--: Fill = { tail = Optional(Number), fill = Function({ Items, Room, Number, Number }, { Number, Number }), by = Function({ String, Room, Number, Number, Number }, { Optional(Number) }) }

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
-- under: drawn behind it as large as the window and from its corner, but seen only where the picture is.
--: Under = { draw = Draw, args = List(Number) }
-- last: it lies over all of the others. bare: how wide it is with nothing in it, logical pixels.
--: As = { under = Optional(Under), solid = Optional(Number), turned = Optional(Number), scaled = Optional(Number), blend = Optional(String), cut = Optional(looks.Cut) }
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
--: is(ONE, Source)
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
