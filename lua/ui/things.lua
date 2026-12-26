-- What a UI is described with, whether it is shown in a window (ui.shown) or as a page (ui.page): what there is and what can
-- be done with it. Not where it is nor what it looks like; `look` only says which rule holds. Each kind is one that HTML
-- has, too.
local controls = require("ui.control")
local fields = require("ui.field")
local lists = require("ui.list")
local looks = require("ui.looks")
local planes = require("ui.plane")

local M = {}

-- key: who it is; no two things beside each other have the same one. A group whose key is "" is nobody: what is in it
-- stands beside what is around it, and it can't have a menu. Together with the keys of what it is in, it says what is kept: the focus, and where one has
-- scrolled to.
-- look: a rule that lies over that of its kind. states: words of the program's own that hold for it, for conditions of looks.
-- picture: the name of one, which the program hands over to ui.shown and ui.page.
--: Heading = { kind = "heading", key = String, look = Optional(looks.Rule), states = Optional(List(String)), text = String }
-- live: it says how something went, so who can't see it is told each time it is another text: "status", when they have a moment;
-- "alert", at once, for what went wrong. A status has to be there before it says something, with "" as long as there's nothing to say.
-- done: how far something is, from 0 to 1. Then it's a progress bar that is called label, and text is how that is written.
--: Text = { kind = "text", key = String, look = Optional(looks.Rule), states = Optional(List(String)), text = String, live = Optional(String), label = Optional(String), done = Optional(Number) }
-- label: what is on it, for those who can't see it; "" if it says nothing that isn't said beside it.
--: Picture = { kind = "picture", key = String, look = Optional(looks.Rule), states = Optional(List(String)), picture = String, label = String }
-- to: an address, which starts with http:, https:, mailto:, /, # or ?. picture: before the text; with both, `lay` of the
-- rule arranges them, by the names "picture" and "text".
--: Link = { kind = "link", key = String, look = Optional(looks.Rule), states = Optional(List(String)), text = String, label = Optional(String), picture = Optional(String), to = String }
-- What can be chosen in a menu. checked: "true" or "false", for one that is on or off. line: a line above it. items: a menu of
-- its own. opens: as for buttons. keys: as for buttons, for an item of the menu of a page.
--: Item = { keys = Optional(List(String)), key = String, text = String, press = Optional(Function({}, {})), off = Optional(Boolean), checked = Optional(String), line = Optional(Boolean), items = Optional(Function({}, { List(Item) })), opens = Optional(String) }
-- label: what it is called, if that isn't what is written on it. off: it does nothing at the moment.
-- keys: such as "ctrl+shift+z"; they press it wherever the focus is, unless a text that is being typed has a use for them.
-- menu: it opens that instead of doing anything itself. opens, closes: the key of the dialog that `press` opens or closes, so
-- that a page can do it by itself; the dialog belongs to the first button that opens it, and gives the focus back to that.
--: Button = { kind = "button", key = String, look = Optional(looks.Rule), states = Optional(List(String)), text = String, label = Optional(String), picture = Optional(String), press = Optional(Function({}, {})), off = Optional(Boolean), keys = Optional(List(String)), menu = Optional(Function({}, { List(Item) })), opens = Optional(String), closes = Optional(String) }
-- Its editor says whether it is of one line or several. done(how): "enter" (only of one line), "escape", or "left" when the
-- focus goes elsewhere. letters: "fixed", or the name of a family of fonts, if it isn't written in those of everything else (ui.elements' Person);
-- tab: how many spaces a tab goes at most, 8 if nothing is said; hangs: whether wrapped lines are indented like the line they belong to; numbers: whether line numbers are beside it; colors: for what its coloring finds, if not ui.code_colors'.
--: Field = { kind = "field", key = String, look = Optional(looks.Rule), states = Optional(List(String)), label = String, field = fields.Field, letters = Optional(String), tab = Optional(Number), hangs = Optional(Boolean), numbers = Optional(Boolean), colors = Optional(Map(String, Number)), search = Optional(Boolean), done = Optional(Function({ String }, {})) }
-- checked: "true", "false", or "mixed" when it stands for several that differ; set is given what it is to be.
--: Check = { kind = "check", key = String, look = Optional(looks.Rule), states = Optional(List(String)), text = String, checked = String, set = Function({ Boolean }, {}), off = Optional(Boolean) }
-- One of those in source. A list that opens, or if its rule has `spread`, all of them beside a button each, which then look
-- like checks whose box is in the state "one".
--: Choose = { kind = "one_of", key = String, look = Optional(looks.Rule), states = Optional(List(String)), label = String, source = controls.Source, value = Optional(String), set = Function({ String }, {}), off = Optional(Boolean) }
-- Its text is always there; what is inside only while it is open.
--: Unfold = { kind = "unfold", key = String, look = Optional(looks.Rule), states = Optional(List(String)), text = String, open = Boolean, set = Function({ Boolean }, {}), inside = Thing }
-- menu: what can be done there; it can have the focus then, so that keys can ask for the menu, too.
--: Group = { kind = "group", key = String, look = Optional(looks.Rule), states = Optional(List(String)), label = Optional(String), children = List(Thing), menu = Optional(Function({}, { List(Item) })) }

-- What a table shows of one thing: a text, or anything else but another table. look: its name is the name of the place in the
-- arrangement of the row.
--: Cell = { look = looks.Rule, states = Optional(List(String)), text = Optional(String), thing = Optional(Thing) }
--: Column = { name = String }
-- Lines of the same columns, by key; any number. As the `main` of the page it is as high as there is room in a window; elsewhere it is as
-- high as its lines, up to most_h of its rule or else 20. row(key): the cells.
-- shows: what it shows at the moment, if that isn't always the same; where one has scrolled to is kept for each.
-- list: which are chosen, and what the keys do; without it, nothing can be chosen. keys: those that it has a use for beyond
-- those of every list. menu(): what can be done with what is chosen.
--: Table = { kind = "table", key = String, look = Optional(looks.Rule), states = Optional(List(String)), row_look = Optional(looks.Rule), name = String, columns = List(Column), source = controls.Source, shows = Optional(String), row = Function({ String }, { List(Cell) }), row_states = Optional(Function({ String }, { List(String) })), list = Optional(lists.ListBox), keys = Optional(List(String)), menu = Optional(Function({}, { List(Item) })) }
-- A surface that can be shown larger and smaller, and scrolled both ways where it is larger than its room. w, h: how large it is, in units of its
-- own, whole numbers; shown as large as it is, one of them is a logical pixel. picture: fills it, whatever its own size is. label: what the plane is
-- called. plane: from ui.kept: how large it is shown at the moment. A look can't say any room between its edge and what is on it.
-- marks: what stands on it, by key, each with a look of the kind "mark"; a later one lies over those before it. list: which of them are chosen; the same one as of
-- a table that has a row for each. They are only for the pointer: the table is what says them to those who can't see them, and what the keys
-- are for. The mark whose row is chosen is brought into sight, and so is the row of a mark.
-- What a person is drawing there (plane:give()) lies over them.
--: Plane = { kind = "plane", key = String, look = Optional(looks.Rule), states = Optional(List(String)), label = String, w = Number, h = Number, picture = Optional(String), plane = planes.Plane, marks = Optional(List(planes.Mark)), list = Optional(lists.ListBox) }
--: extends(Plane, planes.On)
-- What somebody wrote elsewhere, such as a page of HTML or a text with headings, which looks as it says itself, so there is no look for it. It scrolls by itself. As the main of the page it
-- fills it; elsewhere it is as high as what is in it, up to 20.
-- document: the name of one, which the program hands over to ui.shown (pages.part) and ui.page (the address of a frame, pages.framed). label: what it is called.
--: Document = { kind = "document", key = String, look = Optional(looks.Rule), states = Optional(List(String)), document = String, label = String }
--: Thing = OneOf(Heading, Text, Picture, Link, Button, Field, Check, Choose, Unfold, Group, Table, Plane, Document)

-- Something that has to be answered before anything else can be used. close(): Escape.
--: Dialog = { kind = "dialog", key = String, look = Optional(looks.Rule), states = Optional(List(String)), name = String, open = Boolean, close = Function({}, {}), children = List(Thing) }

-- look: all rules, by name. top: stays in sight. main: what the page is about; if it is longer than the page, that scrolls. A
-- field of several lines, a plane or a document as main fills the page. side: stands beside such a main, or below it in a page that is narrower than 48 heights of the
-- text, and scrolls by itself. menu(): what can be done with all that it shows. The keys of its items work without it being opened; opening it is up to who shows the page, as
-- there can be more room beside it than in it.
--: Page = { menu = Optional(Function({}, { List(Item) })), title = String, look = looks.Sheet, top = List(Thing), main = Thing, side = Optional(Group), dialogs = Optional(List(Dialog)) }


-- What a page has beside its main, or nil.
function M.side_of(page)
	--: is(page, Page)
	local main, side = page.main, page.side
	if side and not (main.kind == "plane" or main.kind == "document" or main.kind == "field" and main.field:has_lines()) then
		error("only what fills the page can have something beside it: a plane, a document, or a field of several lines", 0)
	end
	return side
end
--: is_function(M.side_of, { Page }, { Optional(Group) })

-- Whether an address is one of those that a link can have. Others can run as a program in the page (javascript:).
function M.is_address(to)
	--: is(to, String)
	return to:find("^[Hh][Tt][Tt][Pp][Ss]?://") ~= nil or to:find("^[Mm][Aa][Ii][Ll][Tt][Oo]:") ~= nil or to:find("^[/?#]") ~= nil
end

-- Whether all that can be chosen is seen at once.
function M.is_spread(el, sheet)
	--: is(el, Choose)
	--: is(sheet, looks.Sheet)
	local own, all = el.look, sheet.one_of
	return own ~= nil and own.spread == true or all ~= nil and all.spread == true
end

return M
