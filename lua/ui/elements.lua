-- What a UI is described with: plain data. Four kinds of elements, and parts, which stand for an element that is made when
-- it is needed. docs/ui.md says why these.
local display = require("draw.list")
local editor = require("text.editor")
local field = require("ui.field")
local here = require("ui.here")
local layouts = require("text.layout")
local place = require("ui.place")

local M = {}

-- What the person asked for, whatever the UI looks like.
--   style(size): a text style at that size times the person's text scale. rtl: the UI runs from right to left.
--: Person = { style = Function({ Number }, { layouts.Wanted }), rtl = Boolean }

-- by: how many items further this key goes in the view that it goes to, if it goes anywhere there. Only the arrangement
-- knows. again: the key is held down.
--: Key = { by = Optional(Number), key = Optional(String), text = Optional(String), shift = Boolean, ctrl = Boolean, alt = Boolean, super = Boolean, again = Boolean }
-- Where, in the element's own coordinates; device: "mouse", "touch" or "pen".
--: Press = { x = Number, y = Number, w = Number, h = Number, count = Number, shift = Boolean, ctrl = Boolean, device = String }

-- What an element is for the person, and what it takes. It says nothing of looks.
--   role: ARIA's names. checked: "true", "false" or "mixed". active: the key of the item that stands for the focus inside;
--   it is brought into view when active or asked is another.
--   focusable: Tab stops here. asks: it wants the focus, now. stays: a press leaves the focus where it is, for controls
--   that act on what has it. key(e): whether it took the key. copy(cut): the text to copy, or nil. undo: what undo means
--   in here. focused(got, by_key): the focus came or went, and whether by Tab.
--: Is = { role = String, name = Optional(String), value = Optional(String), selected = Optional(Boolean), checked = Optional(String), disabled = Optional(Boolean), active = Optional(String), asked = Optional(Number), focusable = Optional(Boolean), asks = Optional(Boolean), stays = Optional(Boolean), press = Optional(Function({ Press }, {})), key = Optional(Function({ Key }, { Boolean })), copy = Optional(Function({ Boolean }, { Optional(String) })), paste = Optional(Function({ String }, {})), edit = Optional(field.Field), undo = Optional(here.Undo), focused = Optional(Function({ Boolean, Boolean }, {})) }

-- An arrangement asks its children how wide they'd be, gives each a room, and puts them somewhere.
--: Room = { w = Number, h = Optional(Number), rtl = Boolean }
--: Child = { widths = Method({}, { Number, Number }), measure = Method({ Number, Optional(Number) }, { Number, Number }), put = Method({ Number, Number }, {}) }
-- Children by number. In a view, one is made when it is asked for.
--: Items = { count = Number, at = Function({ Number }, { Child }) }
--: Arrange = { widths = Function({ Items }, { Number, Number }), place = Function({ Items, Room }, { Number, Number }) }

-- What a view shows: things in an order, by key.
--   index_of(key) -> index, there: if it isn't there, the index of the one that took its place, which can be one more than
--   there are. name(key): what typing finds it by, without making its element.
--: Source = { count = Function({}, { Number }), key_at = Function({ Number }, { Optional(String) }), index_of = Function({ String }, { Number, Boolean }), name = Function({ String }, { String }) }

-- fill(items, room, index, offset): places the items that are seen, and gives the first of them and its offset.
-- by(key, room, seen): for Key; seen: how many are.
--: Fill = { fill = Function({ Items, Room, Number, Number }, { Number, Number }), by = Function({ String, Room, Number }, { Optional(Number) }) }

-- What the nearest element around a drawing that has an `is` is at the moment. by_key: it got the focus by Tab.
--: Status = { focused = Boolean, by_key = Boolean, hovered = Boolean, pressed = Boolean }

-- key: who it is among its siblings; its scroll position and focus are kept under that. Without one, its place among them
-- counts for the moment, and nothing is kept.
-- editor: shows its text, selection and caret, on one line; stamp: another number if anything in it is different.
--: Text = { kind = "text", key = Optional(String), is = Optional(Is), text = String, style = layouts.Wanted, color = Number, editor = Optional(editor.Editor), stamp = Optional(Number), selection = Optional(Number), caret = Optional(Number) }
-- draw(list, w, h, args, status): called again only if draw, args, the size or status differ. So it must not be a function
-- that is made in the part. w, h: 0 for as large as there is room.
--: Draw = Function({ display.DisplayList, Number, Number, List(Number), Status }, {})
--: Drawing = { kind = "drawing", key = Optional(String), is = Optional(Is), draw = Draw, args = List(Number), w = Number, h = Number }
--: Group = { kind = "group", key = Optional(String), is = Optional(Is), children = List(Element), arrange = Arrange }
-- place: where it stands, from ui.kept, for views that share that; without it, it has one of its own.
--: View = { kind = "view", key = Optional(String), is = Optional(Is), place = Optional(place.Place), source = Source, item = Function({ String }, { Element }), fill = Fill }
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

return M
