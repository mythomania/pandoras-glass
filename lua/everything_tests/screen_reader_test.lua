-- What a screen reader is told (ui.meaning, ui.atspi), over a connection (input.dbus) whose sender is its own receiver.
local arrange = require("ui.arrange")
local atspi = require("ui.atspi")
local choices = require("ui.choice")
local dbus = require("input.dbus")
local controls = require("ui.control")
local elements = require("ui.elements")
local fields = require("ui.field")
local grids = require("ui.grid")
local shown_grids = require("ui.grid_shown")
local results = require("results")
local tables = require("tables.table")
local images = require("text.glyphs")
local keeping = require("ui.kept")
local layouts = require("text.layout")
local lists = require("ui.list")
local meanings = require("ui.meaning")
local memory = require("bind.memory")
local sockets = require("linux.sockets")
local things_changes = require("things.changes")
local trials = require("ui.trial")
local typing = require("ui.typing")
local v = require("input.dbus_value")

--: Support = { style = Function({ Number }, { layouts.Wanted }), socket_pair = Function({}, { sockets.Socket, sockets.Socket }), glyphs = Function({}, { images.M }), memory = memory.Memory }
local support = ... or error("lua/everything_tests/run.lua runs this", 0)
--: is(support, Support)

local SPI, BASE = "org.a11y.atspi.", "/org/a11y/atspi/accessible/"
local style = support.style(16)
local ROW, COLUMN = arrange.row(0), arrange.column(0, { [4] = 1 })

local function eq(got, want, what)
	--: is(what, Optional(String))
	if got ~= want then error((what or "") .. ": expected " .. tostring(want) .. ", got " .. tostring(got), 2) end
end

-- "OK", then the answer to Hello, by the bytes: a METHOD_RETURN for serial 1 that names the connection ":1.7".
local WELCOME = "OK 1\r\n"
local NAMED = "l\2\0\1\9\0\0\0\1\0\0\0\15\0\0\0\5\1u\0\1\0\0\0\8\1g\0\1s\0\0\4\0\0\0:1.7\0"

--: Loop = { conn = dbus.Conn, far = sockets.Socket }
local function loop()
	local near, far = support.socket_pair()
	far:send(WELCOME)
	local named = false
	local bus = dbus({ uid = 1000, memory = support.memory, watch = function() end, connect = function() return near, nil end,
		now_ms = function()
			-- It first asks for the time when it waits for its name.
			if not named then far:send(NAMED) end
			named = true
			return 0
		end })
	local conn, why = bus.connect("unix:path=/loop", 1000)
	if not conn then error(why) end
	far:recv(65536, 0)
	return { conn = conn, far = far }
end
--: is_function(loop, {}, { Loop })

-- What was sent arrives.
local function turn(l)
	--: is(l, Loop)
	local got = l.far:recv(65536, 0)
	if got and got.data ~= "" then l.far:send(got.data) end
	while l.conn:pump(0) do end
end
--: is_function(turn, { Loop }, {})

local NAMES = { "Ada", "Bert", "Cleo", "Dora", "Emil", "Fay", "Gus", "Hal", "Ida", "Jon", "Kim", "Lea" }

--: Texts = { status = String, alert = String, done = String }
-- A field, a button, a disabled button and a list of people of which three fit in, or a table of them. says: with a status and an alert
-- before it.
--: Shown = { trial = trials.Trial, loop = Loop, reader = atspi.Reader, choice = choices.Choice, heard = List(String), pressed = List(String), field = fields.Field, said = things_changes.Changes, texts = Texts }
local function start(listening, password, as_table, says)
	--: is(says, Optional(Boolean))
	--: is(listening, Boolean)
	--: is(password, Optional(Boolean))
	--: is(as_table, Optional(Boolean))
	local kept, choice, pressed = keeping.new(nil), choices.new(nil), {}
	--: is(pressed, List(String))
	local source = {
		count = function() return #NAMES end, key_at = function(i) return NAMES[i] end,
		index_of = function(key)
			for i, name in ipairs(NAMES) do
				if name == key then return i, true end
			end
			return 1, false
		end,
		name = function(key) return key .. " Lind" end,
	}
	--: is(source, controls.Source)
	local clock = { now = 0 }
	--: is(clock, trials.Clock)
	local list = lists.new({ name = "People", source = source, asked = kept:asking():of(source), choice = choice,
		open = function() end })
	local said, texts = things_changes.new(), { status = "", alert = "", done = "" }
	--: is(texts, Texts)
	local field = kept:field("find", { password = password, now_ms = function() return clock.now end })
	local function button(name, disabled)
		--: is(name, String)
		--: is(disabled, Boolean)
		return { kind = "group", key = name, arrange = ROW,
			is = { role = "button", name = name, disabled = disabled, focusable = true, press = function() pressed[#pressed + 1] = name end },
			children = { { kind = "text", text = name, style = style, color = 0xff000000 } } }
	end
	--: is_function(button, { String, Boolean }, { elements.Element })
	local function item(key)
		--: is(key, String)
		return { kind = "group", arrange = ROW, is = as_table and list:row(key) or list:option(key),
			children = { { kind = "text", key = "first", text = key, style = style, color = 0xff000000, is = as_table and { role = "gridcell", name = key } or nil } } }
	end
	--: is_function(item, { String }, { elements.Element })
	local function root()
		local is = as_table and list:grid() or list:is()
		if as_table then is.columns = { "First name" } end
		local children = {
			{ kind = "text", key = "field", text = field.on:text(), style = style, color = 0xff000000, editor = typing.wear(field, style),
				stamp = field:shown(), selection = 0xff8888ff, caret = 0xffff0000,
				is = typing.edit({ name = "Find", field = field, done = nil }) },
			button("Go", false), button("Stop", true),
			{ kind = "view", key = "people", fill = arrange.lines, source = source, item = item, is = is },
		}
		--: is(children, List(elements.Element))
		if says then
			said:read("texts")
			for i, role in ipairs({ "status", "alert" }) do
				local text = role == "status" and texts.status or texts.alert
				table.insert(children, i, { kind = "text", key = role, text = text, style = style, color = 0xff000000, is = { role = role, name = text } })
			end
			if texts.done ~= "" then
				children[#children + 1] = { kind = "text", key = "done", text = texts.done, style = style, color = 0xff000000,
					is = { role = "progressbar", name = "Being stored", value = texts.done } }
			end
		end
		return { kind = "group", arrange = COLUMN, children = children }
	end
	--: is_function(root, {}, { elements.Element })
	local person = { rtl = false, style = function() return style end }
	--: is(person, elements.Person)
	local trial = trials.new({ person = person, glyphs = support.glyphs(), memory = support.memory, kept = kept, root = root,
		w = 200, h = 160, clock = clock })
	local l, heard = loop(), {}
	local conn = l.conn
	--: is(heard, List(String))
	for _, member in ipairs({ "StateChanged", "ChildrenChanged", "PropertyChange", "TextChanged", "TextCaretMoved", "TextSelectionChanged",
		"SelectionChanged", "Activate", "Announcement" }) do
		conn:subscribe({ sender = nil, interface = nil, member = member }, function(body)
			--: is(body, List(v.Value))
			heard[#heard + 1] = member .. " " .. (v.as_text(body[1]) or "") .. " " .. (v.as_number(body[2]) or "") .. " "
				.. (v.as_text(v.as_variant(body[4])) or "")
		end)
	end
	local reader = atspi.new(conn, "Test")
	reader:add(trial.ui, "People of mine")
	if listening then
		conn:signal("/org/a11y/atspi/registry", SPI .. "Registry", "EventListenerRegistered", "", {})
		turn(l)
	end
	return { trial = trial, loop = l, reader = reader, choice = choice, heard = heard, pressed = pressed, field = field, said = said, texts = texts }
end
--: is_function(start, { Boolean, Optional(Boolean), Optional(Boolean), Optional(Boolean) }, { Shown })

local function told(shown)
	--: is(shown, Shown)
	shown.trial:settle()
	shown.reader:sync()
	turn(shown.loop)
	table.sort(shown.heard)
	local all = table.concat(shown.heard, ", ")
	for i = #shown.heard, 1, -1 do shown.heard[i] = nil end
	return all
end
--: is_function(told, { Shown }, { String })

-- What a client gets when it asks; values as text, lists in brackets.
local function plain(value)
	--: is(value, Optional(v.Value))
	if not value then return "nothing" end
	if value.type == "items" then
		local parts = {}
		--: is(parts, List(String))
		for _, one in ipairs(value.items) do parts[#parts + 1] = plain(one) end
		return "[" .. table.concat(parts, " ") .. "]"
	elseif value.type == "variant" then return plain(value.value)
	elseif value.type == "text" then return value.text
	elseif value.type == "number" then return tostring(value.number)
	else return tostring(value.flag) end
end
--: is_function(plain, { Optional(v.Value) }, { String })

local function ask(shown, path, interface, member, args)
	--: is(shown, Shown)
	--: is(path, String)
	--: is(interface, String)
	--: is(member, String)
	--: is(args, List(v.Value))
	local server = shown.loop.conn.server or error("nothing answers")
	local answer = server({ path = BASE .. path, interface = interface, member = member, body = args, sender = nil })
	if answer.error then return "error " .. (answer.error:match("[^.]*$") or "") end
	local parts = {}
	--: is(parts, List(String))
	for _, one in ipairs(answer.body) do parts[#parts + 1] = plain(one) end
	return table.concat(parts, " ")
end
--: is_function(ask, { Shown, String, String, String, List(v.Value) }, { String })

local function get(shown, path, interface, name)
	--: is(shown, Shown)
	--: is(path, String)
	--: is(interface, String)
	--: is(name, String)
	return ask(shown, path, "org.freedesktop.DBus.Properties", "Get", { v.text(SPI .. interface), v.text(name) })
end
--: is_function(get, { Shown, String, String, String }, { String })

local function call(shown, path, member, numbers)
	--: is(shown, Shown)
	--: is(path, String)
	--: is(member, String)
	--: is(numbers, List(Number))
	local interface, name = member:match("^(%a+)%.(%a+)$")
	if not interface or not name then error(member) end
	local args = {}
	--: is(args, List(v.Value))
	for i, n in ipairs(numbers) do args[i] = v.number(n) end
	return ask(shown, path, SPI .. interface, name, args)
end
--: is_function(call, { Shown, String, String, List(Number) }, { String })

local FIELD, LIST = "1/_2ffield", "1/_2fpeople"
local FAR = LIST .. "_2fKim"

local function has_state(shown, path, bit)
	--: is(shown, Shown)
	--: is(path, String)
	--: is(bit, Number)
	local low, high = call(shown, path, "Accessible.GetState", {}):match("^%[(%d+) (%d+)%]$")
	local word = tonumber(bit < 32 and low or high) or 0
	return math.floor(word / 2 ^ (bit % 32)) % 2 == 1
end
--: is_function(has_state, { Shown, String, Number }, { Boolean })

local T = {}

function T.what_there_is_and_what_it_is_called()
	local shown = start(false)
	eq(get(shown, "root", "Accessible", "Name"), "Test")
	eq(call(shown, "root", "Accessible.GetChildAtIndex", { 0 }), "[:1.7 " .. BASE .. "1]")
	eq(get(shown, "1", "Accessible", "Name"), "People of mine")
	eq(get(shown, "1", "Accessible", "ChildCount"), "4")
	eq(call(shown, "1", "Accessible.GetChildAtIndex", { 3 }), "[:1.7 " .. BASE .. LIST .. "]")
	eq(call(shown, FIELD, "Accessible.GetRoleName", {}), "entry")
	eq(call(shown, LIST, "Accessible.GetRole", {}), "98")
	eq(get(shown, LIST, "Accessible", "ChildCount"), "12")
	eq(call(shown, LIST, "Accessible.GetIndexInParent", {}), "3")
	eq(call(shown, "1/_2fStop", "Accessible.GetIndexInParent", {}), "2")
	-- A button is called what is written on it; that isn't said twice.
	eq(get(shown, "1/_2fGo", "Accessible", "ChildCount"), "0")
	eq(has_state(shown, "1/_2fGo", 24), true, "sensitive") eq(has_state(shown, "1/_2fStop", 24), false, "sensitive")
	eq(get(shown, "1/_2fnowhere", "Accessible", "Name"), "error UnknownObject")
	eq(call(shown, FIELD, "Accessible.DoSomething", {}), "error UnknownMethod")
end
--: is_function(T.what_there_is_and_what_it_is_called, {}, {})

function T.an_item_that_is_not_made()
	local shown = start(false)
	eq(call(shown, LIST, "Accessible.GetChildAtIndex", { 10 }), "[:1.7 " .. BASE .. FAR .. "]")
	eq(get(shown, FAR, "Accessible", "Name"), "Kim Lind")
	eq(call(shown, FAR, "Accessible.GetIndexInParent", {}), "10")
	eq(get(shown, FAR, "Accessible", "Parent"), "[:1.7 " .. BASE .. LIST .. "]")
	eq(has_state(shown, FAR, 25), false, "showing")
	eq(call(shown, FAR, "Component.ScrollTo", { 6 }), "true")
	shown.trial:settle()
	eq(has_state(shown, FAR, 25), true, "showing after it was scrolled to")
	eq(call(shown, FAR, "Action.DoAction", { 0 }), "true")
	eq(shown.choice:has("Kim"), true)
	eq(has_state(shown, FAR, 23), true, "selected")
end
--: is_function(T.an_item_that_is_not_made, {}, {})

function T.a_table_has_rows_of_cells()
	local shown = start(false, false, true)
	local first = LIST .. "_2fAda"
	eq(call(shown, LIST, "Accessible.GetRoleName", {}), "table") eq(call(shown, first, "Accessible.GetRoleName", {}), "table row")
	eq(get(shown, first, "Accessible", "Name"), "Ada Lind") eq(get(shown, first, "Accessible", "ChildCount"), "1")
	local cell = call(shown, first, "Accessible.GetChildAtIndex", { 0 }):match("([^/]*/[^/]*)%]$") or ""
	eq(call(shown, cell, "Accessible.GetRoleName", {}), "table cell") eq(get(shown, cell, "Accessible", "Name"), "Ada")
	eq(get(shown, cell, "Accessible", "Parent"), "[:1.7 " .. BASE .. first .. "]")
	eq(has_state(shown, first, 22), true, "selectable") eq(has_state(shown, cell, 22), false, "selectable")
	eq(get(shown, LIST, "Table", "NRows"), "12") eq(get(shown, LIST, "Table", "NColumns"), "1")
	eq(call(shown, LIST, "Table.GetAccessibleAt", { 0, 0 }), "[:1.7 " .. BASE .. cell .. "]")
	eq(get(shown, cell, "TableCell", "Position"), "[0 0]") eq(get(shown, cell, "TableCell", "Table"), "[:1.7 " .. BASE .. LIST .. "]")
	local column = LIST .. "_231"
	eq(call(shown, LIST, "Table.GetColumnDescription", { 0 }), "First name") eq(call(shown, LIST, "Table.GetColumnDescription", { 1 }), "")
	eq(call(shown, LIST, "Table.GetColumnHeader", { 0 }), "[:1.7 " .. BASE .. column .. "]")
	eq(call(shown, LIST, "Table.GetColumnHeader", { 7 }), "[ /org/a11y/atspi/null]")
	eq(call(shown, cell, "TableCell.GetColumnHeaderCells", {}), "[[:1.7 " .. BASE .. column .. "]]")
	eq(call(shown, column, "Accessible.GetRoleName", {}), "table column header") eq(get(shown, column, "Accessible", "Name"), "First name")
	eq(get(shown, column, "Accessible", "Parent"), "[:1.7 " .. BASE .. LIST .. "]")
	eq(call(shown, LIST, "Table.AddRowSelection", { 10 }), "true") eq(call(shown, LIST, "Table.GetSelectedRows", {}), "[10]")
	eq(call(shown, LIST, "Table.IsRowSelected", { 10 }), "true") eq(call(shown, LIST, "Table.IsRowSelected", { 9 }), "false")
	-- One that isn't made is a row as well.
	eq(call(shown, FAR, "Accessible.GetRoleName", {}), "table row") eq(get(shown, FAR, "Accessible", "ChildCount"), "0")
	eq(call(shown, FAR, "Accessible.GetAttributes", {}):find("[posinset 11]", 1, true) ~= nil, true)
	-- Under the pointer is the cell, where a list has only the item.
	local ui = shown.trial.ui
	local node = ui.hub.by_path["/people/Ada/first"] or error("no cell", 0)
	eq(meanings.new(ui):at(node.sx + 2, node.sy + 2), "/people/Ada/first")
	local plain_list = start(false).trial.ui
	eq(meanings.new(plain_list):at(node.sx + 2, node.sy + 2), "/people/Ada")
end
--: is_function(T.a_table_has_rows_of_cells, {}, {})

function T.pressing()
	local shown = start(false)
	eq(call(shown, "1/_2fGo", "Action.DoAction", { 0 }), "true")
	eq(call(shown, "1/_2fStop", "Action.DoAction", { 0 }), "false")
	eq(table.concat(shown.pressed, " "), "Go")
	eq(call(shown, "1/_2fGo", "Component.GrabFocus", {}), "true")
	eq(shown.trial.ui.hub.focus, "/Go")
	eq(call(shown, "1/_2fStop", "Component.GrabFocus", {}), "false")
end
--: is_function(T.pressing, {}, {})

function T.what_is_chosen()
	local shown = start(false)
	eq(call(shown, LIST, "Selection.SelectChild", { 10 }), "true")
	eq(call(shown, LIST, "Selection.SelectChild", { 1 }), "true")
	eq(get(shown, LIST, "Selection", "NSelectedChildren"), "2")
	eq(call(shown, LIST, "Selection.GetSelectedChild", { 1 }), "[:1.7 " .. BASE .. FAR .. "]")
	eq(call(shown, LIST, "Selection.DeselectChild", { 10 }), "true")
	eq(get(shown, LIST, "Selection", "NSelectedChildren"), "1")
	eq(call(shown, LIST, "Selection.SelectAll", {}), "true")
	eq(shown.choice.count, 12)
end
--: is_function(T.what_is_chosen, {}, {})

function T.text_by_characters_words_and_lines()
	local shown = start(false)
	shown.trial:press("textbox", "Find")
	shown.trial:type("Zoë läuft weg")
	eq(call(shown, FIELD, "Text.GetText", { 0, -1 }), "Zoë läuft weg")
	eq(get(shown, FIELD, "Text", "CharacterCount"), "13") eq(get(shown, FIELD, "Text", "CaretOffset"), "13")
	eq(call(shown, FIELD, "Text.GetStringAtOffset", { 2, 0 }), "ë 2 3")
	eq(call(shown, FIELD, "Text.GetStringAtOffset", { 5, 1 }), "läuft  4 10")
	eq(call(shown, FIELD, "Text.GetStringAtOffset", { 3, 1 }), "Zoë  0 4")
	eq(call(shown, FIELD, "Text.GetStringAtOffset", { 5, 3 }), "Zoë läuft weg 0 13")
	eq(call(shown, FIELD, "Text.SetSelection", { 0, 0, 4 }), "true")
	eq(call(shown, FIELD, "Text.GetSelection", { 0 }), "0 4")
	eq(call(shown, FIELD, "EditableText.DeleteText", { 0, 4 }), "true")
	eq(shown.field.on:text(), "läuft weg")
end
--: is_function(T.text_by_characters_words_and_lines, {}, {})

function T.a_password_is_not_told()
	local shown = start(true, true)
	shown.trial:press("textbox", "Find")
	told(shown)
	shown.trial:type("ab")
	local all = told(shown)
	eq(all:find("TextChanged insert 0 ••", 1, true) ~= nil, true, all)
	eq(call(shown, FIELD, "Text.GetText", { 0, -1 }), "••")
	eq(call(shown, FIELD, "Text.GetCharacterAtOffset", { 0 }), "8226")
	eq(call(shown, FIELD, "Accessible.GetRoleName", {}), "password text")
end
--: is_function(T.a_password_is_not_told, {}, {})

function T.what_happens_is_told_to_who_listens()
	local shown = start(true)
	shown.trial:press("textbox", "Find")
	eq(told(shown):find("StateChanged focused 1 ", 1, true) ~= nil, true)
	shown.trial:type("ab")
	eq(told(shown), "TextCaretMoved  2 , TextChanged insert 0 ab")
	-- The focus is said to be on the active item. Only what somebody asked about is told of beyond that.
	shown.trial:key("tab") shown.trial:key("tab")
	eq(told(shown), "StateChanged focused 0 , StateChanged focused 1 ")
	eq(has_state(shown, LIST .. "_2fBert", 23), false)
	eq(get(shown, LIST, "Selection", "NSelectedChildren"), "0")
	shown.trial:key("down")
	eq(told(shown), "SelectionChanged  0 , StateChanged focused 0 , StateChanged focused 1 , StateChanged selected 1 ")
end
--: is_function(T.what_happens_is_told_to_who_listens, {}, {})

function T.how_something_went_is_read_out_wherever_the_focus_is()
	local shown = start(true, false, false, true)
	told(shown)
	-- 1: when there is a moment, 2: at once.
	shown.texts.status = "Taken back"
	shown.said:wrote("texts")
	eq(told(shown):match("Announcement[^,]*"), "Announcement  1 Taken back")
	eq(told(shown):match("Announcement[^,]*"), nil, "only once")
	shown.texts.alert = "Refused"
	shown.said:wrote("texts")
	eq(told(shown):match("Announcement[^,]*"), "Announcement  2 Refused")
	shown.texts.alert = ""
	shown.said:wrote("texts")
	eq(told(shown):match("Announcement[^,]*"), nil, "nothing is said when it goes")
end
--: is_function(T.how_something_went_is_read_out_wherever_the_focus_is, {}, {})

function T.how_far_something_is()
	local shown = start(true, false, false, true)
	local DONE = "1/_2fdone"
	shown.texts.done = "0.25"
	shown.said:wrote("texts")
	told(shown)
	eq(call(shown, DONE, "Accessible.GetRoleName", {}), "progress bar") eq(get(shown, DONE, "Accessible", "Name"), "Being stored")
	eq(get(shown, DONE, "Value", "CurrentValue"), "0.25") eq(get(shown, DONE, "Value", "MaximumValue"), "1")
	shown.texts.done = "0.5"
	shown.said:wrote("texts")
	eq(told(shown):match("PropertyChange accessible%-value[^,]*"), "PropertyChange accessible-value 0 ")
	eq(get(shown, DONE, "Value", "CurrentValue"), "0.5")
	shown.said:wrote("texts")
	eq(told(shown):match("accessible%-value"), nil, "only when it's something else")
end
--: is_function(T.how_far_something_is, {}, {})

function T.nothing_is_told_while_nobody_listens()
	local shown = start(false)
	shown.trial:press("textbox", "Find")
	shown.trial:type("ab")
	eq(told(shown), "")
end
--: is_function(T.nothing_is_told_while_nobody_listens, {}, {})

-- A table that draws its cells itself (ui.grid_shown).
function T.cells_that_are_only_drawn()
	local values = {}
	--: is(values, List(List(tables.Value)))
	for i = 1, 300 do values[i] = { "name " .. i, i } end
	local columns = tables.columns({ "Name", "Count" }, false)
	local ready = {}
	--: is(ready, List(Function({}, {})))
	local tools = { now_ms = function() return 0 end, wake = function(go) ready[#ready + 1] = go end }
	--: is(tools, results.Tools)
	local read_rows = function(asked, told)
		--: is(asked, tables.Asked)
		--: is(told, results.Told(tables.Rows))
		local place, rows = asked.place, {}
		--: is(rows, List(tables.Row))
		local key = tonumber(place.key or "") or 1
		local first = place.is == "last" and 300 - asked.count + 1 or place.is == "after" and key + 1 or place.is == "before" and key - asked.count or key
		local last = math.min(300, place.is == "before" and key - 1 or first + asked.count - 1)
		first = math.max(1, first)
		for i = first, last do rows[#rows + 1] = { key = ("%d"):format(i), at = i, number = nil, values = values[i] or {} } end
		local found = { rows = rows, from = (first - 1) / 300, to = last / 300, is_first = first == 1, is_last = last == 300 } --: is(found, tables.Rows)
		told(results.done(found))
		return results.steps().running
	end
	--: is_function(read_rows, { tables.Asked, results.Told(tables.Rows) }, { results.Running })
	local count_rows = function(_, told)
		--: is(told, results.Told(Number))
		told(results.done(300))
		return results.steps().running
	end
	local own = { name = "Fruit", columns = columns, kinds = {}, removes = false, read_rows = read_rows, count_rows = count_rows }
	--: is(own, tables.Table)
	local grid, kept = grids.new({ tools = tools, table = own }), keeping.new(nil)
	local person = { rtl = false, style = function() return style end } --: is(person, elements.Person)
	local part = shown_grids.new(grid, { person = person, kept = kept, name = "Fruit", colors = function() return { ink = 0xff000000, ground = 0xffffffff, solid = 0xffffffff, accent = 0xff0000ff } end })
	local trial = trials.new({ person = person, glyphs = support.glyphs(), memory = support.memory, kept = kept, root = function() return part:element("table") end, w = 400, h = 200, clock = { now = 0 } })
	for _ = 1, 5 do trial:wait(20) end
	trial:key("tab") trial:key("down") trial:key("end", "ctrl")
	for _ = 1, 3 do trial:wait(20) end
	local meaning = meanings.new(trial.ui)
	local id = meaning:focus() or ""
	local about = meaning:about(id)
	local above, index = meaning:parent(id)
	eq(about and about.is.name, "300", "the active cell")
	eq(about and about.is.selected, true, "it's chosen")
	eq(index, 600, "the last of all")
	eq(meaning:child(above or "", 599), (id:gsub("##2#", "##1#")), "the one before it")
	eq(meaning:child(above or "", 1), nil, "the first isn't here")
	local box = about and about.box
	eq(box and meaning:at(box.x + 2, box.y + 2), id, "what is there")
	local l = loop()
	local reader = atspi.new(l.conn, "Test")
	reader:add(trial.ui, "Fruit")
	local server = l.conn.server or error("nothing answers")
	local path = BASE .. "1/" .. id:gsub("[^A-Za-z0-9]", function(c) return ("_%02x"):format(c:byte() or 0) end)
	local function get(interface, name)
		--: is(interface, String)
		--: is(name, String)
		local answer = server({ path = path, interface = "org.freedesktop.DBus.Properties", member = "Get", body = { v.text(SPI .. interface), v.text(name) }, sender = nil })
		return plain(answer.body[1])
	end
	--: is_function(get, { String, String }, { String })
	eq(get("TableCell", "Position") .. get("Accessible", "Name"), "[299 1]300", "what a client hears")
	path = path:match("^(.*)_23_23") or ""
	eq(get("Table", "NRows") .. " " .. get("Table", "NColumns"), "300 2", "how large it is")
end
--: is_function(T.cells_that_are_only_drawn, {}, {})

return T
