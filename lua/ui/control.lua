-- What a control is for the person, and what reaches it: a key, a press, the pointer. It says nothing of how it looks and where it
-- is, and needs neither fonts nor drawing, so it's the same in a window, in a page and where nobody shows anything.
local bars = require("ui.bar")
local field = require("ui.field")
local selections = require("window.selections")

local M = {}

--: Box = { x = Number, y = Number, w = Number, h = Number }

-- by: how many items further this key goes in the view that it goes to, if it goes anywhere there. Only the arrangement
-- knows. by_then(active): the same from another active item, once what was to be done before has been done. again: the key is held down. time: when it was pressed, in ms of a clock of which only differences count; it may have
-- waited before anybody hears of it. The clock can begin again at 0.
--: Key = { by = Optional(Number), by_then = Optional(Function({ Optional(String) }, { Optional(Number) })), key = Optional(String), text = Optional(String), shift = Boolean, ctrl = Boolean, alt = Boolean, super = Boolean, again = Boolean, time = Number }
-- Where, in the element's own coordinates; device: "mouse", "touch", "pen", "keyboard", or "reader" for a screen reader.
--: Press = { x = Number, y = Number, w = Number, h = Number, count = Number, shift = Boolean, ctrl = Boolean, device = String }

-- Where the pointer is, and the boxes of all that is open above everything else, in coordinates that both have in common.
-- there: it lay on the element before it moved.
--: Pointer = { x = Number, y = Number, above = List(Box), there = Boolean }

-- A pointer that was put down on an element and is held. start: it was put down just now. ends: it is let go now. x, y: also outside of it.
--: Drag = { x = Number, y = Number, w = Number, h = Number, start = Boolean, ends = Boolean, device = String }

-- What a pointer does over an element that takes it as it is, such as a program with a way of its own to use it. x, y: in the element's own coordinates, also outside
-- of it while a button is held. button: "left", "middle" or "right"; nil for a move with none held, and for a wheel. dx, dy: how far a wheel would scroll, else 0. count: of a
-- press: how many there were in a row, with this one.
--: PointingKind = OneOf("press", "release", "move", "wheel")
--: Pointing = { is = PointingKind, button = Optional(String), x = Number, y = Number, w = Number, h = Number, dx = Number, dy = Number, count = Number, shift = Boolean, ctrl = Boolean, device = String }

-- What is chosen in a view, for those who can't see it. many: any number can be. keys(): in the order of the view.
--: Chosen = { many = Boolean, keys = Function({}, { List(String) }), choose = Function({ List(String) }, {}) }

-- Where a row of a tree is: how deep, from 1, and which one of those beside it, of how many.
--: Level = { level = Number, index = Number, count = Number }

-- The cells of a table that draws them itself, for those who can't see it. Rows are counted from 1 in the whole table, and called by their keys; most aren't here. count_rows(): nil: nobody knows yet. row(key): the number of one that is here.
-- key_at(row): nil: it isn't here. active(): row and column. at(x, y): the cell there, in the table's own coordinates.
--: CellSaid = { name = String, is_chosen = Boolean, box = Optional(Box) }
--: Cells = { count_rows = Function({}, { Optional(Number) }), row = Function({ String }, { Optional(Number) }), key_at = Function({ Number }, { Optional(String) }), cell = Function({ String, Number }, { Optional(CellSaid) }), active = Function({}, { Optional(String), Optional(Number) }), at = Function({ Number, Number }, { Optional(String), Optional(Number) }) }

-- What an element is for the person, and what it takes. It says nothing of looks.
--   role: ARIA's names. checked: "true", "false" or "mixed". choice: of the items
--   inside. columns: what those of a table are called; cells: of one that draws them itself. expanded: whether what it opens is open; popup: the role of that. modal: nothing else can be
--   used while it is there. level: of a row in a treegrid. active: the key of the item that stands for the focus inside;
--   it is brought into view when active or asked is another. reveals: also if the view is new.
--   cursor: which shape the pointer has over it, as window.cursor_theme calls them; nil: the usual one.
--   focusable: Tab stops here. asks: it wants the focus, now. stays: a press leaves the focus where it is, for controls
--   that act on what has it. key(e): whether it took the key. copy(cut): the text to copy, or nil. offers(cut), takes(given): instead of copy and paste, where the clipboard has more than text. context: a menu was asked for, by the right button, the
--   menu key or Shift+F10. entered(at): the pointer moved over it; left(): it isn't over it any more. drag: instead of
--   press; with press, once the pointer has moved a little. can_drag(): whether there is anything to drag at the moment; only with press. bar: a wheel over it scrolls the view of that bar. scrolls: keys that scroll do so in the view of that bar, which is
--   in it. focused(got, by_key): the focus came or went, and whether by
--   Tab.
--   point(p): asked before anything else is made of what the pointer does; whether it took that. Who takes a press gets all until that button is let go.
--   keeps(e): whether this key goes to `key` before anybody makes copying, pasting or a menu of it. Tab is one of them for a program that has a use for it; with Ctrl, Tab then goes to
--   the next element, so that nobody is caught there.
--   zoom(dy, x, y): it is made smaller by a wheel with Ctrl, or by two fingers, that would have scrolled so far down; the place x, y in it
--   stays where it is. across: a scroll bar that goes from side to side.
--: Is = { point = Optional(Function({ Pointing }, { Boolean })), keeps = Optional(Function({ Key }, { Boolean })), cursor = Optional(String), zoom = Optional(Function({ Number, Number, Number }, {})), across = Optional(Boolean), role = String, name = Optional(String), level = Optional(Level), cells = Optional(Cells), value = Optional(String), selected = Optional(Boolean), checked = Optional(String), disabled = Optional(Boolean), choice = Optional(Chosen), columns = Optional(List(String)), expanded = Optional(Boolean), popup = Optional(String), modal = Optional(Boolean), active = Optional(String), asked = Optional(Number), focusable = Optional(Boolean), asks = Optional(Boolean), reveals = Optional(Boolean), stays = Optional(Boolean), press = Optional(Function({ Press }, {})), context = Optional(Function({ Press }, {})), entered = Optional(Function({ Pointer }, {})), left = Optional(Function({}, {})), drag = Optional(Function({ Drag }, {})), can_drag = Optional(Function({}, { Boolean })), bar = Optional(bars.Bar), scrolls = Optional(bars.Bar), key = Optional(Function({ Key }, { Boolean })), copy = Optional(Function({ Boolean }, { Optional(String) })), paste = Optional(Function({ String }, {})), offers = Optional(Function({ Boolean }, { Optional(selections.Offered) })), takes = Optional(Function({ selections.Given }, {})), edit = Optional(field.Field), focused = Optional(Function({ Boolean, Boolean }, {})) }

-- What a view shows: things in an order, by key.
--   key_at(index): nil if there is one but it isn't here yet. Being asked is the time to get it; when it is here, the source
--   changes in what count or key_at reads.
--   index_of(key) -> index, there: if it isn't there, the index of the one that took its place, which can be one more than
--   there are. No index: that isn't known yet, and whoever asked is told as with key_at. is_far: not all of it is here, so nobody
--   should ask for more than is shown. name(key): what typing finds it by, without making its element.
--: Source = { count = Function({}, { Number }), key_at = Function({ Number }, { Optional(String) }), index_of = Function({ String }, { Optional(Number), Boolean }), name = Function({ String }, { String }), is_far = Optional(Boolean) }

return M
