-- What a UI is described with, whether it is shown in a window (ui.shown) or as a page (ui.page): what there is and what can
-- be done with it. Not where it is nor what it looks like; `look` only says which rule holds. Each kind is one that HTML
-- has, too.
local elements = require("ui.elements")
local fields = require("ui.field")
local lists = require("ui.list")
local looks = require("ui.looks")

local M = {}

-- key: who it is; no two things of a page have the same one, except in different rows of a table. It says what is kept: the
-- focus, and where one has scrolled to.
-- look: a rule that lies over that of its kind. states: words of the program's own that hold for it, for conditions of looks.
--: Heading = { kind = "heading", key = String, look = Optional(looks.Rule), states = Optional(List(String)), text = String }
--: Text = { kind = "text", key = String, look = Optional(looks.Rule), states = Optional(List(String)), text = String }
-- label: what it is called, if that isn't what is written on it. off: it does nothing at the moment.
-- keys: such as "ctrl+shift+z"; they press it wherever the focus is, unless a text that is being typed has a use for them.
--: Button = { kind = "button", key = String, look = Optional(looks.Rule), states = Optional(List(String)), text = String, label = Optional(String), press = Function({}, {}), off = Optional(Boolean), keys = Optional(List(String)) }
-- Of one line. done(how): "enter", "escape", or "left" when the focus goes elsewhere.
--: Field = { kind = "field", key = String, look = Optional(looks.Rule), states = Optional(List(String)), label = String, field = fields.Field, search = Optional(Boolean), done = Optional(Function({ String }, {})) }
--: Group = { kind = "group", key = String, look = Optional(looks.Rule), states = Optional(List(String)), label = Optional(String), children = List(Thing) }

-- What a table shows of one thing: a text or a field. look: its name is the name of the place in the arrangement of the row.
--: Cell = { look = looks.Rule, states = Optional(List(String)), text = Optional(String), field = Optional(Field) }
--: Column = { name = String }
-- Lines of the same columns, by key; any number, so it has to be the `main` of the page. row(key): the cells.
-- shows: what it shows at the moment, if that isn't always the same; where one has scrolled to is kept for each.
-- list: which are chosen, and what the keys do; without it, nothing can be chosen. keys: those that it has a use for beyond
-- those of every list. menu(): what can be done with what is chosen.
--: Table = { kind = "table", key = String, look = Optional(looks.Rule), states = Optional(List(String)), row_look = Optional(looks.Rule), name = String, columns = List(Column), source = elements.Source, shows = Optional(String), row = Function({ String }, { List(Cell) }), row_states = Optional(Function({ String }, { List(String) })), list = Optional(lists.ListBox), keys = Optional(List(String)), menu = Optional(Function({}, { List(Button) })) }
--: Thing = OneOf(Heading, Text, Button, Field, Group, Table)

-- look: all rules, by name. top: stays in sight. main: what the page is about; if it is longer than the page, that scrolls.
--: Page = { title = String, look = looks.Sheet, top = List(Thing), main = Thing }

return M
