-- What is above the others: menus, selects and dialogs, in examples/controls.lua.
local elements = require("ui.elements")
local images = require("text.glyphs")
local keeping = require("ui.kept")
local layouts = require("text.layout")
local meanings = require("ui.meaning")
local memory = require("bind.memory")
local tree = require("ui.tree")
local trials = require("ui.trial")

--: Program = { root = Function({ String }, { elements.Element }), kept = keeping.Kept, out = Function({}, { Saved }) }
--: Values = { wrap = Boolean, size = String, number = String, naming = Boolean }
--: Saved = { values = Values, ui = keeping.Saved }
--: Options = { person = elements.Person, now_ms = Function({}, { Number }), saved = Optional(Saved) }
--: Support = { style = Function({ Number }, { layouts.Wanted }), glyphs = Function({}, { images.M }), memory = memory.Memory, example = Function({ String }, { Function({ Options }, { Program }) }), through_text = Function({ Saved }, { Saved }) }
local support = ... or error("tests/run.lua runs this", 0)
--: is(support, Support)

local styles, glyphs = {}, support.glyphs()
--: is(styles, Map(Number, layouts.Wanted))

local function eq(got, want, what)
	--: is(what, Optional(String))
	if got ~= want then error((what or "") .. ": expected " .. tostring(want) .. ", got " .. tostring(got), 2) end
end

--: Started = { trial = trials.Trial, program = Program }
local function start(saved, rtl)
	--: is(saved, Optional(Saved))
	--: is(rtl, Optional(Boolean))
	local clock = { now = 0 }
	--: is(clock, trials.Clock)
	local person = { rtl = rtl or false, style = function(size)
		local style = styles[size] or support.style(size)
		styles[size] = style
		return style
	end }
	--: is(person, elements.Person)
	local program = support.example("controls")({ person = person, now_ms = function() return clock.now end, saved = saved })
	return { program = program, trial = trials.new({ person = person, glyphs = glyphs, memory = support.memory, kept = program.kept,
		root = program.root, w = 700, h = 500, clock = clock }) }
end
--: is_function(start, { Optional(Saved), Optional(Boolean) }, { Started })

local function last(t)
	--: is(t, trials.Trial)
	local node = t.ui.hub.by_path["/last"]
	while node and node.el.kind ~= "text" do node = node.nodes[1] end
	local el = node and node.el
	return el and el.kind == "text" and el.text or ""
end
--: is_function(last, { trials.Trial }, { String })

-- The name of what has the focus.
local function focus(t)
	--: is(t, trials.Trial)
	local path = t.ui.hub.focus
	local node = path and t.ui.hub.by_path[path]
	local is = node and node.el.is
	return is and is.role .. " " .. (is.name or "") or "nobody"
end
--: is_function(focus, { trials.Trial }, { String })

local T = {}

-- ARIA Authoring Practices, menu button and menu.
function T.a_menu_by_keys()
	local t = start().trial
	t:key("tab")
	eq(focus(t), "button File")
	t:key("enter") eq(focus(t), "menuitem New")
	t:key("up") eq(focus(t), "menuitem Print", "round the end")
	t:key("home") eq(focus(t), "menuitem New")
	t:key("escape") eq(focus(t), "button File") eq(t:find("menu", "File"), nil)
	t:key("up") eq(focus(t), "menuitem Print", "up opens it with the last one")
	-- It has the focus, but does nothing.
	t:key("enter") eq(focus(t), "menuitem Print") eq(last(t), "Nothing yet")
	t:key("home") t:key("enter")
	eq(last(t), "New") eq(focus(t), "button File")
end

function T.a_submenu_by_keys()
	local t = start().trial
	t:key("tab") t:key("enter") t:key("down")
	t:key("right") eq(focus(t), "menuitem As text")
	t:key("left") eq(focus(t), "menuitem Share")
	t:key("enter") t:key("escape") eq(focus(t), "menuitem Share", "one menu for each Escape")
	t:key("right") t:key("down") t:key("enter")
	eq(last(t), "As picture") eq(focus(t), "button File") eq(t:find("menu", "File"), nil)
	-- From right to left it is the other way round.
	t = start(nil, true).trial
	t:key("tab") t:key("enter") t:key("down")
	t:key("left") eq(focus(t), "menuitem As text")
	local sub, item = t:need("menu", "Share"), t:need("menuitem", "Share")
	eq(sub.sx < item.sx, true, "it opens to the left")
end

function T.letters_and_space_in_a_menu()
	local started = start()
	local t = started.trial
	t:key("tab") t:key("enter")
	t:key("w") eq(focus(t), "menuitemcheckbox Wrap")
	t.clock.now = t.clock.now + 2000
	t:key("space") eq(t:need("menuitemcheckbox", "Wrap").el.is ~= nil, true) eq(focus(t), "menuitemcheckbox Wrap", "it stays open")
	eq(started.program.out().values.wrap, false)
	t:key("enter") eq(started.program.out().values.wrap, true) eq(t:find("menu", "File"), nil)
	-- Tab leaves it, and goes on from its button.
	t:key("enter") t:key("tab")
	eq(t:find("menu", "File"), nil) eq(focus(t), "combobox Size")
end

function T.a_menu_by_pointer()
	local t = start().trial
	t:press("button", "File")
	t:press("menuitem", "Share")
	t:press("menuitem", "By mail")
	eq(last(t), "By mail") eq(t:find("menu", "File"), nil)
	-- In this example a press beside it only closes it.
	t:press("button", "File")
	local box = t:need("checkbox", "Wrap")
	t:press_at(box.sx + 5, box.sy + 5)
	eq(t:find("menu", "File"), nil) eq(last(t), "By mail")
	t:press_at(box.sx + 5, box.sy + 5)
	eq(last(t), "Wrap is off")
end

-- The middle of an item.
local function middle(t, name)
	--: is(t, trials.Trial)
	--: is(name, String)
	local node = t:need("menuitem", name)
	return node.sx + node.w / 2, node.sy + node.h / 2
end

function T.a_submenu_opens_by_resting()
	local t = start().trial
	t:press("button", "File")
	t:point(middle(t, "Share")) t:wait(249) eq(t:find("menu", "Share"), nil)
	local x, y = middle(t, "Share")
	t:point(x + 1, y) t:wait(1) eq(t:find("menu", "Share") ~= nil, true, "moving in the item doesn't begin anew")
	eq(focus(t), "menuitem Share", "nothing in it is active")
	-- A click then was meant to open it, however often.
	t:press("menuitem", "Share") t:press("menuitem", "Share") eq(t:find("menu", "Share") ~= nil, true)
	-- Escape closes it, and only it, while the pointer stays. It isn't opened again by a pointer that trembles.
	t:key("escape") eq(t:find("menu", "Share"), nil) eq(focus(t), "menuitem Share")
	t:point(x, y) t:wait(1000) eq(t:find("menu", "Share"), nil)
	t:key("right") eq(focus(t), "menuitem As text") t:key("escape")
	-- Gone before the time is over.
	t:point(middle(t, "New")) t:point(x, y) t:wait(200) t:point(middle(t, "New")) t:wait(1000)
	eq(t:find("menu", "Share"), nil) eq(focus(t), "menuitem New")
	t:point(x, y) t:wait(200) t.input:leave() t:wait(1000) eq(t:find("menu", "Share"), nil)
	-- By a click it opens at once.
	t:press("menuitem", "Share") eq(t:find("menu", "Share") ~= nil, true)
	t:key("down") eq(t:find("menu", "Share"), nil, "another item is active")
end

-- As it was closed on purpose, only who goes away and comes back opens it again by resting.
function T.a_submenu_closed_by_a_key_stays_closed()
	for _, way in ipairs({ "in it and back", "by keys", "in it" }) do
		local t = start().trial
		t:press("button", "File")
		local x, y = middle(t, "Share")
		t:point(x, y) t:wait(300)
		if way == "by keys" then t:key("right") eq(focus(t), "menuitem As text")
		else
			t:point(middle(t, "As text"))
			if way == "in it and back" then t:point(x, y) end
		end
		t:key("escape") eq(t:find("menu", "Share"), nil) t:need("menu", "File")
		local at_x, at_y = t.input.x, t.input.y
		t:point(at_x + 1, at_y) t:wait(1000) eq(t:find("menu", "Share"), nil, way)
		t:point(at_x, at_y + 1) t:wait(1000) eq(t:find("menu", "Share"), nil, way)
		t:point(middle(t, "New")) t:wait(1000) t:point(x, y) t:wait(300) eq(t:find("menu", "Share") ~= nil, true, way .. ", then away and back")
	end
end

-- The conditions of the rules that are met, as a number: 0 for none.
local function met(t, role, name)
	--: is(t, trials.Trial)
	--: is(role, String)
	--: is(name, String)
	local function drawn(node)
		--: is(node, tree.Node)
		local el = node.el
		if el.kind == "drawing" then return el.args[1] or 0 end
		for _, one in ipairs(node.nodes) do
			local mask = drawn(one)
			if mask then return mask end
		end
		return nil
	end
	--: is_function(drawn, { tree.Node }, { Optional(Number) })
	return drawn(t:need(role, name)) or 0
end
--: is_function(met, { trials.Trial, String, String }, { Number })

-- In the look of the example, { open = true } is the first condition of an item.
function T.what_opens_something_shows_that_it_is_open()
	local t = start().trial
	t:press("button", "File")
	local before = met(t, "menuitem", "Share") % 2
	t:press("menuitem", "Share")
	eq(before, 0) eq(met(t, "menuitem", "Share") % 2, 1) eq(met(t, "menuitem", "New") % 2, 0)
	t:key("right") eq(focus(t), "menuitem As text") eq(met(t, "menuitem", "Share") % 2, 1, "also with the keys in its submenu")
	eq(met(t, "menuitem", "As text") % 2, 0)
	t:key("escape") eq(met(t, "menuitem", "Share") % 2, 0)
end

function T.resting_on_another_item_closes_a_submenu()
	local t = start().trial
	t:press("button", "File") t:press("menuitem", "Share")
	t:point(middle(t, "By mail")) eq(focus(t), "menuitem By mail")
	t:point(middle(t, "Share")) eq(focus(t), "menuitem Share", "nothing in it is active any more")
	t:point(middle(t, "New")) t:wait(249) eq(t:find("menu", "Share") ~= nil, true) eq(focus(t), "menuitem Share")
	t:wait(1) eq(t:find("menu", "Share"), nil) eq(focus(t), "menuitem New")
	-- Outside of both, it stays.
	t:press("menuitem", "Share")
	t:point(middle(t, "New")) t:point(1, 1) t:wait(1000) eq(t:find("menu", "Share") ~= nil, true)
	-- Pressing another closes it at once.
	t:press("menuitem", "Share") t:press("menuitem", "New") eq(t:find("menu", "File"), nil) eq(last(t), "New")
end

-- From Share to the last item of its submenu, over the item below it, slowly.
local function across(t, steps)
	--: is(t, trials.Trial)
	--: is(steps, Number)
	t:press("button", "File") t:press("menuitem", "Share")
	local sub = t:need("menu", "Share")
	local x, y = middle(t, "Share")
	local to_x, to_y = sub.sx + (sub.sx > x and 4 or sub.w - 4), sub.sy + sub.h - 4
	local crossed = false
	for i = 1, steps do
		t:point(x + (to_x - x) * i / steps, y + (to_y - y) * i / steps)
		t:wait(200)
		local over = t.ui.hub.hovered
		local node = over and t.ui.hub.by_path[over]
		local is = node and node.el.is
		crossed = crossed or is ~= nil and is.name ~= "Share" and sub.path ~= (over or ""):sub(1, #sub.path)
		eq(t:find("menu", "Share") ~= nil, true, "at step " .. i)
	end
	eq(crossed, true, "it went over another item")
end

function T.the_way_into_a_submenu_can_cross_other_items()
	across(start().trial, 12)
	local t = start(nil, true).trial
	across(t, 12)
	eq(t:need("menu", "Share").sx < t:need("menuitem", "Share").sx, true)
	-- Who stops on the way is resting there.
	t = start().trial
	t:press("button", "File") t:press("menuitem", "Share")
	local x, y = middle(t, "Share")
	local _, below = middle(t, "Print")
	t:point(x, y) t:point(x + 20, below) t:wait(250) eq(t:find("menu", "Share"), nil)
end

function T.a_finger_or_a_screen_reader_closes_a_submenu()
	local t = start().trial
	t:press("button", "File", { touch = true })
	t:press("menuitem", "Share", { touch = true }) eq(t:find("menu", "Share") ~= nil, true)
	t:press("menuitem", "Share", { touch = true }) eq(t:find("menu", "Share"), nil) eq(focus(t), "menuitem Share")
	eq(t:find("menu", "File") ~= nil, true)
	local meaning = meanings.new(t.ui)
	local path = t:need("menuitem", "Share").path
	eq(meaning:press(path), true) t:settle() eq(focus(t), "menuitem As text", "who can't point is brought to the first item")
	eq(meaning:press(path), true) t:settle() eq(t:find("menu", "Share"), nil) eq(focus(t), "menuitem Share")
end

function T.a_context_menu()
	local t = start().trial
	local place = t:need("group", "A place")
	t.input:down(place.sx + 50, place.sy + 10, "right", { device = "mouse", shift = false, ctrl = false, time = t.clock.now })
	t:settle()
	local menu = t:need("menu", "A place")
	eq(menu.sx, place.sx + 50) eq(menu.sy, place.sy + 10)
	t:press("menuitem", "Leave it")
	eq(last(t), "Leave it")
	eq(focus(t), "group A place", "the keys go to where it was opened")
	t:key("f10", "shift") eq(focus(t), "menuitem Look at it")
	t:key("escape") eq(focus(t), "group A place")
	t:key("menu") eq(focus(t), "menuitem Look at it")
end

-- ARIA Authoring Practices, select-only combobox.
function T.a_select_by_keys()
	local started = start()
	local t = started.trial
	t:key("tab") t:key("tab")
	eq(focus(t), "combobox Size")
	t:key("down") eq(focus(t), "listbox Size") eq(started.program.out().values.size, "Medium", "opening it changes nothing")
	t:key("down") t:key("escape")
	eq(started.program.out().values.size, "Medium") eq(focus(t), "combobox Size")
	t:key("enter") t:key("down") t:key("enter")
	eq(last(t), "Size is Large") eq(focus(t), "combobox Size")
	t:key("s") eq(focus(t), "listbox Size") t:key("enter") eq(last(t), "Size is Small")
	-- Tab takes it, and goes on.
	t:key("space") t:key("end") t:key("tab")
	eq(last(t), "Size is Large") eq(focus(t), "combobox Number")
end

function T.a_long_select()
	local t = start().trial
	t:press("combobox", "Number")
	local list = t:need("listbox", "Number")
	eq(list.h <= 240, true, "it has the room that it was given")
	-- What is chosen is in view.
	local item = t:need("option", "50")
	eq(item.sy >= list.sy and item.sy + item.h <= list.sy + list.h, true)
	t:key("1") t:key("9") t:key("7")
	t:press("option", "197")
	eq(last(t), "Number is 197") eq(t:find("listbox", "Number"), nil)
end

function T.a_dialog()
	local started = start()
	local t = started.trial
	t:press("button", "Rename…")
	eq(focus(t), "textbox Name", "its first control has the focus")
	-- Tab stays inside, in both directions.
	t:key("tab") eq(focus(t), "button Cancel")
	t:key("tab") t:key("tab") eq(focus(t), "textbox Name")
	t:key("tab", "shift") eq(focus(t), "button Rename")
	-- Nothing outside can be used.
	local box = t:need("checkbox", "Wrap")
	t:press_at(box.sx + 5, box.sy + 5)
	eq(started.program.out().values.wrap, true) eq(focus(t), "button Rename")
	eq(#t.input:at(box.sx + 5, box.sy + 5), 0)
	t:key("escape")
	eq(t:find("dialog", "Rename"), nil) eq(focus(t), "button Rename…")
	t:key("enter") t:type("d") t:press("button", "Rename")
	eq(last(t), "It is called “Untitledd”")
end

-- A half-typed name in an open dialog is still there after a restart.
function T.an_open_dialog_is_kept()
	local started = start()
	started.trial:press("button", "Rename…")
	started.trial:type(" two")
	started = start(support.through_text(started.program.out()))
	local t = started.trial
	eq(focus(t), "textbox Name")
	t:type("!")
	t:press("button", "Rename")
	eq(last(t), "It is called “Untitled two!”")
	eq(focus(t), "button Rename…")
end

-- What this program kept before it was a description.
function T.an_older_state()
	local started = start()
	started.trial:press("button", "Rename…")
	local saved = support.through_text(started.program.out())
	for _, focus in pairs(saved.ui.focus) do focus.path = "/naming/Rename…/dialog/Rename/Cancel" end
	eq(focus(start(saved).trial), "button Cancel")
end

-- What is too large or too far to the side is moved to where there is room.
function T.where_there_is_room()
	local t = start().trial
	t.ui:resize(700, 180, 1)
	t:settle()
	t:press("button", "File")
	local menu = t:need("menu", "File")
	eq(menu.sy >= 0 and menu.sy + menu.h <= 180, true)
	eq(t:need("menuitem", "New").sy >= 0, true)
end

return T
