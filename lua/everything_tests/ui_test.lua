-- The layer (lua/ui/): elements, focus, controls, views and what is kept by name.
local arrange = require("ui.arrange")
local bars = require("ui.bar")
local behaviors = require("ui.behaviors")
local changes = require("things.changes")
local controls = require("ui.control")
local elements = require("ui.elements")
local fields = require("ui.field")
local images = require("text.glyphs")
local inputs = require("ui.input")
local keeping = require("ui.kept")
local layouts = require("text.layout")
local lists = require("ui.list")
local looks = require("ui.looks")
local compared = require("ui.compared")
local text_commands = require("ui.text_commands")
local meanings = require("ui.meaning")
local editors = require("text.editor")
local memory = require("bind.memory")
local pieces = require("text.pieces")
local texts = require("text.edit")
local tree = require("ui.tree")
local typing = require("ui.typing")
local trials = require("ui.trial")

--: Support = { style = Function({ Number }, { layouts.Wanted }), glyphs = Function({}, { images.M }), memory = memory.Memory }
local support = ... or error("lua/everything_tests/run.lua runs this", 0)
--: is(support, Support)

local part = elements.part
local INK = 0xff000000
local glyphs = support.glyphs()

local function eq(got, want, what)
	--: is(what, Optional(String))
	if got ~= want then error((what or "") .. ": expected " .. tostring(want) .. ", got " .. tostring(got), 2) end
end

local styles = {}
--: is(styles, Map(Number, layouts.Wanted))
local function person(rtl)
	--: is(rtl, Boolean)
	return { rtl = rtl, style = function(size)
		local style = styles[size] or support.style(size)
		styles[size] = style
		return style
	end }
end
--: is_function(person, { Boolean }, { elements.Person })
local body = person(false).style(16)

--: Root = Function({ String }, { elements.Element })
local function start(root, kept, w, h, rtl)
	--: is(root, Root)
	--: is(kept, Optional(keeping.Kept))
	--: is(w, Optional(Number))
	--: is(h, Optional(Number))
	--: is(rtl, Optional(Boolean))
	return trials.new({ person = person(rtl or false), glyphs = glyphs, memory = support.memory, kept = kept or keeping.new(nil),
		root = root, w = w or 300, h = h or 400, clock = { now = 0 } })
end
--: is_function(start, { Root, Optional(keeping.Kept), Optional(Number), Optional(Number), Optional(Boolean) }, { trials.Trial })

local function words(text)
	--: is(text, String)
	return { kind = "text", text = text, style = body, color = INK }
end
--: is_function(words, { String }, { elements.Element })

local function box(list, w, h, _, status)
	list:fill(0, 0, w, h, status.pressed and 0xff0000ff or status.focused and 0xff00ff00 or status.hovered and 0xffff0000 or 0xffcccccc)
end
--: is(box, elements.Draw)

local COLUMN = arrange.column(4)
local function column(children)
	--: is(children, List(elements.Element))
	return { kind = "group", arrange = COLUMN, children = children }
end
--: is_function(column, { List(elements.Element) }, { elements.Element })

local function control(key, is)
	--: is(key, String)
	--: is(is, controls.Is)
	return { kind = "drawing", key = key, draw = box, args = {}, w = 80, h = 20, is = is }
end
--: is_function(control, { String, controls.Is }, { elements.Element })

local function field_element(key, field, done)
	--: is(key, String)
	--: is(field, fields.Field)
	--: is(done, Optional(Function({ String }, {})))
	return { kind = "text", key = key, text = field.on:text(), style = body, color = INK, editor = typing.wear(field, body),
		stamp = field:shown(), selection = 0xff8888ff, caret = 0xffff0000,
		is = typing.edit({ name = key, field = field, done = done }) }
end
--: is_function(field_element, { String, fields.Field, Optional(Function({ String }, {})) }, { elements.Element })

local function zero() return 0 end
--: is_function(zero, {}, { Number })

-- count items called b1, b2 and so on, of heights that can be set later.
--: Boxes = { root = Root, set = Function({ String, Number }, {}) }
local function boxes(count, kept, place)
	--: is(count, Number)
	--: is(kept, keeping.Kept)
	--: is(place, Optional(String))
	local heights, noted = {}, changes.new()
	--: is(heights, Map(String, Number))
	local source = {
		count = function() return count end,
		key_at = function(i) return "b" .. i end,
		index_of = function(key) return tonumber(key:sub(2)) or 1, true end,
		name = function(key) return key end,
	}
	--: is(source, controls.Source)
	local function item(key)
		noted:read(key)
		if heights[key] == -1 then error("broken", 0) end
		return { kind = "drawing", draw = box, args = {}, w = 0, h = heights[key] or 40 }
	end
	--: is_function(item, { String }, { elements.Element })
	local view = { kind = "view", key = "v", source = source, item = item, fill = arrange.lines,
		place = place and kept:place(place) }
	--: is(view, elements.View)
	local made = { root = function() return view end, set = function(key, height)
		heights[key] = height
		noted:wrote(key)
	end }
	--: is(made, Boxes)
	return made
end
--: is_function(boxes, { Number, keeping.Kept, Optional(String) }, { Boxes })

-- The first item seen, and where it starts.
local function top(t)
	--: is(t, trials.Trial)
	local view = t.ui.hub.by_path["/v"]
	local first = view and view.nodes[1]
	return first and first.key .. " " .. first.y
end
--: is_function(top, { trials.Trial }, { Optional(String) })

local T = {}

function T.a_button_by_mouse_and_keyboard()
	local pressed, off = 0, false
	local noted = changes.new()
	local t = start(function()
		noted:read("off")
		return column({ control("b", behaviors.button({ name = "Go", disabled = off, press = function() pressed = pressed + 1 end })) })
	end)
	t:press("button", "Go") eq(pressed, 1, "mouse")
	eq(t.ui.hub.focus, "/b") t:key("space") t:key("enter") eq(pressed, 3, "keys")
	t.input:key({ key = "enter", shift = false, ctrl = false, alt = false, super = false, again = true, time = 0 })
	eq(pressed, 3, "a held key")
	t.input:down(10, 10, "left", { device = "mouse", shift = false, ctrl = false, time = t.clock.now })
	eq(t.ui.hub.pressed, "/b")
	t.input:move(200, 200) eq(t.ui.hub.pressed, nil, "away from it")
	t.input:up(200, 200) t:settle() eq(pressed, 3, "let go elsewhere")
	off = true
	noted:wrote("off") t:settle()
	t:press("button", "Go") t:key("enter") eq(pressed, 3, "disabled")
end
--: is_function(T.a_button_by_mouse_and_keyboard, {}, {})

function T.a_text_drawn_larger_covers_a_button()
	local pressed, larger, noted = 0, 1.5, changes.new()
	local t = start(function()
		noted:read("larger")
		return column({ control("b", behaviors.button({ name = "Go", press = function() pressed = pressed + 1 end })),
			{ kind = "group", key = "over", arrange = COLUMN, as = { scaled = larger }, children = { words("Some words") } } })
	end)
	local function press()
		t.input:down(40, 4, "left", { device = "mouse", shift = false, ctrl = false, time = t.clock.now })
		t.input:up(40, 4)
		t:settle()
	end
	--: is_function(press, {}, {})
	press() eq(pressed, 1, "beside it")
	larger = 4
	noted:wrote("larger") t:settle()
	press() eq(pressed, 1, "behind it")
end
--: is_function(T.a_text_drawn_larger_covers_a_button, {}, {})

function T.tab_goes_through_what_can_be_used()
	local kept = keeping.new(nil)
	local field = kept:field("f", { now_ms = zero })
	local function none() end
	--: is_function(none, {}, {})
	local t = start(function()
		return column({
			control("a", behaviors.button({ name = "a", press = none })),
			control("off", behaviors.button({ name = "off", press = none, disabled = true })),
			field_element("f", field),
			control("c", behaviors.checkbox({ name = "c", checked = "true", set = none })),
		})
	end, kept)
	local seen = {}
	--: is(seen, List(String))
	for _ = 1, 4 do
		t:key("tab")
		seen[#seen + 1] = t.ui.hub.focus or ""
	end
	eq(table.concat(seen, " "), "/a /f /c /a")
	eq(t.ui.hub.by_key, true)
	t:key("tab", "shift") eq(t.ui.hub.focus, "/c")
	t:press("button", "a") eq(t.ui.hub.by_key, false)
end
--: is_function(T.tab_goes_through_what_can_be_used, {}, {})

-- As in browsers: from where the focus was, though it can't be used any more.
function T.tab_goes_on_from_what_was_disabled()
	local off = false
	local noted = changes.new()
	local t = start(function()
		noted:read("off")
		local all = {}
		--: is(all, List(elements.Element))
		for i, name in ipairs({ "a", "b", "c" }) do
			all[i] = control(name, behaviors.button({ name = name, disabled = off and name == "b", press = function()
				off = true
				noted:wrote("off")
			end }))
		end
		return column(all)
	end)
	for _, one in ipairs({ { "", "/c" }, { "shift", "/a" } }) do
		off = false noted:wrote("off") t:settle()
		t:press("button", "b") t:key("tab", one[1]) eq(t.ui.hub.focus, one[2])
	end
end
--: is_function(T.tab_goes_on_from_what_was_disabled, {}, {})

-- Something was typed into it, some of that chosen, copied, cut and pasted.
function T.a_text_field()
	local kept, saved = keeping.new(nil), {}
	--: is(saved, List(String))
	local field = kept:field("f", { text = "one", now_ms = zero,
		changed = function(text) saved[#saved + 1] = text() end })
	local t = start(function() return column({ field_element("f", field) }) end, kept)
	t:key("tab") t:type(" two")
	eq(field.on:text(), "one two") eq(saved[#saved], "one two") eq(#saved, 4)
	t:key("left", "ctrl shift") t:key("c", "ctrl") eq(t.copied.clipboard, "two")
	t:key("x", "ctrl") eq(field.on:text(), "one ")
	t:key("v", "ctrl") t:key("v", "ctrl") eq(field.on:text(), "one twotwo")
	t:key("z", "ctrl") eq(field.on:text(), "one two")
	t:key("z", "ctrl shift") eq(field.on:text(), "one twotwo")
	t:double("textbox", "f") eq(field.on:selected_text(), "twotwo", "a word") eq(t.copied.primary, "twotwo")
end
--: is_function(T.a_text_field, {}, {})

-- One that is there for reading only: chosen and copied from, but not changed, and what would change it is left to others.
function T.a_text_that_cant_be_changed()
	local kept = keeping.new(nil)
	local field = kept:field("f", { text = "one two", can_change = false, now_ms = zero })
	local t = start(function() return column({ field_element("f", field) }) end, kept)
	t:key("tab") eq(t:key("left", "ctrl shift"), true) t:key("c", "ctrl") eq(t.copied.clipboard, "two")
	t.copied.clipboard = "three"
	t:key("x", "ctrl") t:key("v", "ctrl") eq(t.copied.clipboard, "three")
	for _, key in ipairs({ "backspace", "delete", "enter" }) do eq(t:key(key), false, key) end
	t:type("x") eq(field.on:text(), "one two") eq(#field.on.done, 0)
	field:let_change(true) t:settle()
	t:type("x") eq(field.on:text(), "one x")
	kept:field("f", { can_change = false, now_ms = zero }) t:settle()
	eq(t:key("z", "ctrl"), false) eq(field.on:text(), "one x")
end
--: is_function(T.a_text_that_cant_be_changed, {}, {})

function T.selecting_with_the_mouse_is_shown()
	local kept = keeping.new(nil)
	local field = kept:field("f", { text = "some words", now_ms = zero })
	local t = start(function() return column({ field_element("f", field) }) end, kept)
	local mouse = { device = "mouse", shift = false, ctrl = false, time = 0 }
	--: is(mouse, inputs.How)
	t.input:down(1, 10, "left", mouse) t:settle()
	local stamp = field.stamp
	t.input:move(60, 10)
	assert(field.stamp > stamp, "told that it is another")
	t:settle()
	t.input:up(60, 10) t:settle()
	assert((field.on:selected_text() or ""):find("^some"))
	-- The middle button puts it where one presses.
	typing.of(field):move_end(false)
	t.input:down(290, 10, "middle", mouse) t:settle()
	eq(field.on:text(), "some words" .. (t.copied.primary or "nothing"))
end
--: is_function(T.selecting_with_the_mouse_is_shown, {}, {})

-- The caret is seen at the end of a text longer than the field, and a press there hits what one sees.
function T.a_long_text_slides()
	for _, rtl in ipairs({ false, true }) do
		local kept = keeping.new(nil)
		local field = kept:field("f", { text = ("long "):rep(30), now_ms = zero })
		local t = start(function() return column({ field_element("f", field) }) end, kept, 200, 60, rtl)
		t:key("tab")
		local node, x = t:need("textbox", "f"), typing.of(field):caret_rect()
		assert(x and x - tree.slide_of(node) <= 200 and x - tree.slide_of(node) >= 0, "the caret is seen")
		assert(tree.slide_of(node) > 100)
		t:press_at(node.sx + 198, node.sy + 8)
		assert(field.on.caret > 140, "caret " .. field.on.caret)
		t:key("home") eq(tree.slide_of(node), 0, "back to the start")
	end
end
--: is_function(T.a_long_text_slides, {}, {})

function T.a_password_is_kept_from_everybody()
	local kept = keeping.new(nil)
	local field = kept:field("f", { password = true, now_ms = zero })
	local t = start(function() return column({ field_element("f", field) }) end, kept)
	t:key("tab") t:type("secret") t:key("a", "ctrl") t:key("c", "ctrl")
	eq(field.on:text(), "secret") eq(t.copied.clipboard, "")
	local is = t:need("textbox", "f").el.is
	eq(is and is.value, "")
	eq(kept:out().fields.f, nil)
end
--: is_function(T.a_password_is_kept_from_everybody, {}, {})

-- Code: line numbers beside it, what the keys and actions do to its lines, and several carets.
function T.a_text_of_code()
	local kept = keeping.new(nil)
	local field = kept:field("f", { text = "one(\n\ttwo)\n", multiline = true, now_ms = zero })
	field:write_as({ line = "--", around = nil, indent = nil })
	local t = start(function()
		local el = field_element("f", field)
		if el.kind == "text" then el.numbers = INK else error("a field is a text", 0) end
		return column({ el, field_element("g", kept:field("g", { now_ms = zero })) })
	end, kept)
	t:key("tab")
	local node = t:need("textbox", "f")
	assert(tree.slide_of(node) < -16, "room for the numbers")
	t:key("home", "ctrl")
	t:key("/", "ctrl") eq(field:text(), "-- one(\n\ttwo)\n")
	t:key("z", "ctrl") eq(field:text(), "one(\n\ttwo)\n")
	t:key("tab") eq(field:text(), "\tone(\n\ttwo)\n") t:key("tab", "shift")
	t:key("down", "ctrl alt") t:type("x") eq(field:text(), "xone(\nx\ttwo)\n") eq(#field.on.selected, 2)
	t:key("escape") eq(#field.on.selected, 1)
	t:key("z", "ctrl") eq(field:text(), "one(\n\ttwo)\n")
	field.on:select(3, 3) field:touched() t:settle()
	eq(#typing.of(field):visible(0, 100).pair, 2)
	for _, action in ipairs(typing.actions(field)) do
		if action.id == "go_to_bracket" then action.run() eq(field.on.caret, 9) end
		if action.id == "move_lines_up" then
			action.run()
			eq(field:text(), "\ttwo)\none(\n")
		end
	end
	-- A press with Alt adds a caret where it is, beside the numbers' room.
	field.on:select(0, 0) field:touched() t:settle()
	t:press_at(node.sx - tree.slide_of(node) + 1, node.sy + 25, { alt = true })
	eq(#field.on.selected, 2) eq(field.on.caret, 6)
	t:key("tab", "ctrl") t:type("y") eq(field:text(), "\ttwo)\none(\n", "Ctrl+Tab leaves it")
end
--: is_function(T.a_text_of_code, {}, {})

-- What a screen reader gets of a comparison, which is only drawn.
function T.a_comparison_is_said()
	local kept, lines = keeping.new(nil), {} --: is(lines, List(String))
	for i = 1, 30 do lines[i] = ("line %d\n"):format(i) end
	local before = table.concat(lines)
	lines[2] = "new\nnewer\n"
	table.remove(lines, 29)
	local field = kept:field("f", { text = table.concat(lines), multiline = true, now_ms = zero })
	field.on:select(0, 0)
	field:compare(pieces.of(before), nil, nil)
	local t = start(function() return column({ field_element("f", field) }) end, kept, 300, 2000)
	local said = meanings.new(t.ui)
	local id = t:need("textbox", "f").path
	local function all()
		local about, out = said:about(id), {} --: is(out, List(String))
		for i = 1, about and about.count or 0 do
			local child = said:child(id, i)
			local one = child and said:about(child)
			local parent, index = said:parent(child or "")
			eq(parent, id) eq(index, i)
			out[i] = one and one.is.role .. " " .. (one.is.name or "") or "none"
		end
		return table.concat(out, "|")
	end
	--: is_function(all, {}, { String })
	eq(all(), "deletion Removed before line 2: line 2|insertion Added lines 2 to 3|button 20 unchanged lines, lines 7 to 26|deletion Removed before line 30: line 29")
	local fold = said:child(id, 3) or ""
	local about = said:about(fold)
	local box = about and about.box
	assert(box and said:at(box.x + 20, box.y + 5) == fold, "it is where it is drawn")
	assert(said:press(fold)) t:settle()
	eq(all(), "deletion Removed before line 2: line 2|insertion Added lines 2 to 3|deletion Removed before line 30: line 29")
	field:compare(nil, nil, nil) t:settle()
	eq(all(), "")
end
--: is_function(T.a_comparison_is_said, {}, {})

-- Two texts, of which one is edited at a time.
function T.swapping_the_sides()
	local kept, told = keeping.new(nil), 0
	local one = kept:field("one", { text = "a\nb\nc\n", multiline = true, now_ms = zero })
	local other = kept:field("other", { text = "a\nx\ny\nc\n", multiline = true, now_ms = zero })
	local own = compared.new(one, other, { ignores_space = false }, function() return nil end, function() told = told + 1 end)
	local function run(id)
		for _, action in ipairs(typing.actions(own.field)) do if action.id == id then action.run() return end end
		error("no action " .. id)
	end
	--: is_function(run, { String }, {})
	typing.wear(one, body) typing.wear(other, body)
	one.on:select(4, 4) one.on:type("1")
	-- The base can change while it isn't shown.
	other.on:replace(0, 1, "A", "type", 1, 1)
	local regions = one.comparison and one.comparison.regions or {}
	local region = regions[1]
	eq(#regions, 1) eq(region and region.to_before, 8)
	run("swap_sides")
	eq(own.field, other) eq(told, 1) eq(one.comparison, nil) eq(other.asks, true)
	eq(other.on.caret, 6 - 1) eq(one.on:text(), "a\nb\n1c\n") eq(other.on:text(), "A\nx\ny\nc\n")
	other.on:undo() eq(other.on:text(), "a\nx\ny\nc\n")
	other.on:select(3, 3) run("revert_change") eq(other.on:text(), "a\nb\n1c\n")
	run("swap_sides") one.on:undo() eq(one.on:text(), "a\nb\nc\n")
	own:close() eq(one.comparison, nil)
end
--: is_function(T.swapping_the_sides, {}, {})

-- What an edit does never depends on what is folded, and nothing that it changed is hidden afterwards.
function T.folds_change_no_edit()
	local kept, lines, edits_of = keeping.new(nil), {}, 0 --: is(lines, List(String))
	for i = 1, 60 do lines[i] = ("\tline %d (a) b\n"):format(i) end
	local before = table.concat(lines)
	lines[30] = "other\n"
	local text = table.concat(lines)
	local places = {} --: is(places, List(List(Number)))
	local field = kept:field("f", { text = text, multiline = true, now_ms = zero })
	field.on:select(#text, #text)
	field:compare(pieces.of(before), nil, nil)
	local comparison = field.comparison or error("compared")
	local region = comparison.regions[1] or error("a change")
	comparison.on:select(region.from_after, region.from_after)
	local first, second = comparison:folds()[1] or error("a fold"), comparison:folds()[2] or error("another")
	places = { { first.to }, { second.from - 1 }, { second.from - 5 }, { first.to, second.from - 1 }, { first.to + 3, first.to + 20, second.from - 3 } }
	local function run(command, at, is_wide, is_compared)
		--: is(command, text_commands.Command); is(at, List(Number)); is(is_wide, Boolean); is(is_compared, Boolean)
		local one = kept:field("g" .. edits_of, { text = text, multiline = true, now_ms = zero })
		edits_of = edits_of + 1
		one:write_as({ line = "--", around = nil, indent = nil })
		if is_compared then one:compare(pieces.of(before), nil, nil) end
		local all = {} --: is(all, List(texts.Selection))
		for i, caret in ipairs(at) do all[i] = { anchor = is_wide and caret - 3 or caret, caret = caret, affinity = "down", goal = nil } end
		one.on:select_several(all)
		local ed = typing.wear(one, body)
		ed:set_width(400) ed:show(0, 3000)
		if is_compared then assert(ed.parts and #ed.parts.rows > 1, "something is folded") end
		command.run(ed, one, nil)
		ed:show(0, 3000)
		return one, ed
	end
	--: is_function(run, { text_commands.Command, List(Number), Boolean, Boolean }, { fields.Field, editors.Editor })
	local commands = {} --: is(commands, List(text_commands.Command))
	for _, one in ipairs(text_commands.list) do if one.changes and not one.compares then commands[#commands + 1] = one end end
	local function by_hand(id, go)
		--: is(id, String); is(go, Function({ fields.Field }, {}))
		commands[#commands + 1] = { id = id, keys = {}, changes = true, lines = true, code = false, compares = false, swaps = false, label = nil, run = function(_, one) go(one) return true end }
	end
	--: is_function(by_hand, { String, Function({ fields.Field }, {}) }, {})
	by_hand("typing", function(one) one.on:type("x") end) by_hand("pasting", function(one) one.on:paste("some\nlines\n") end)
	local changed = 0
	for _, command in ipairs(commands) do
		for _, at in ipairs(places) do
			for _, is_wide in ipairs({ false, true }) do
				local what = command.id .. " at " .. table.concat(at, ",") .. (is_wide and " with a selection" or "")
				local plain = run(command, at, is_wide, false)
				local folded, shown = run(command, at, is_wide, true)
				eq(folded.on:text(), plain.on:text(), what)
				eq(folded.on.caret, plain.on.caret, what)
				if folded.on:text() ~= text then changed = changed + 1 end
				local parts, regions = shown.parts, folded.comparison and folded.comparison.regions or {}
				for _, one in ipairs(regions) do assert(parts and not parts:is_hidden(one.from_after), "hidden: " .. what) end
			end
		end
	end
	assert(changed > 100, "edits: " .. changed)
end
--: is_function(T.folds_change_no_edit, {}, {})

-- The same for code that is folded.
function T.code_folds_change_no_edit()
	local kept, count, changed = keeping.new(nil), 0, 0
	local text = "if a then\n\tb()\n\tif c then\n\t\td(1)\n\tend\nend\n\nfor i do\n\te()\nend\nf()\n"
	local function run(command, at, is_wide, is_folded)
		--: is(command, text_commands.Command); is(at, List(Number)); is(is_wide, Boolean); is(is_folded, Boolean)
		count = count + 1
		local one = kept:field("c" .. count, { text = text, multiline = true, now_ms = zero })
		one:write_as({ line = "--", around = nil, indent = nil })
		local folding = one.folding or error("it's code")
		if is_folded then folding:fold_all() end
		local all = {} --: is(all, List(texts.Selection))
		for i, caret in ipairs(at) do all[i] = { anchor = is_wide and caret - 3 or caret, caret = caret, affinity = "down", goal = nil } end
		one.on:select_several(all)
		local ed = typing.wear(one, body)
		ed:set_width(400) ed:show(0, 3000)
		command.run(ed, one, nil)
		ed:show(0, 3000)
		return one, ed
	end
	--: is_function(run, { text_commands.Command, List(Number), Boolean, Boolean }, { fields.Field, editors.Editor })
	local first, last = (text:find("then", 1, true) or 0) + 3, (text:find("do", 1, true) or 0) + 1
	for _, command in ipairs(text_commands.list) do
		if command.changes and not command.compares then
			for _, at in ipairs({ { first }, { last }, { first, last }, { (text:find("\nend", 1, true) or 0) + 4 }, { (text:find("for", 1, true) or 0) + 2, #text - 1 }, { #text } }) do
				for _, is_wide in ipairs({ false, true }) do
					local what = command.id .. " at " .. table.concat(at, ",") .. (is_wide and " with a selection" or "")
					local plain = run(command, at, is_wide, false)
					local folded, shown = run(command, at, is_wide, true)
					local now, from = folded.on:text(), 0
					eq(now, plain.on:text(), what) eq(folded.on.caret, plain.on.caret, what)
					if now ~= text then
						changed = changed + 1
						while now:byte(from + 1) == text:byte(from + 1) do from = from + 1 end
						assert(shown.parts and not shown.parts:is_hidden(math.min(from, #now)), "hidden: " .. what)
					end
				end
			end
		end
	end
	assert(changed > 100, "edits: " .. changed)
end
--: is_function(T.code_folds_change_no_edit, {}, {})

-- The base is beside the text where there is room, and can be selected and copied.
function T.copying_from_the_base()
	local kept = keeping.new(nil)
	local field = kept:field("f", { text = "one\nnew\nthree\n", multiline = true, now_ms = zero })
	field:compare(pieces.of("one\nold\nthree\n"), nil, nil)
	local t = start(function() return column({ field_element("f", field) }) end, kept, 1800, 200)
	local node = t:need("textbox", "f")
	local parts = typing.of(field).parts
	local high = parts and parts.line_height or 0
	t:drag(node.sx + 15, node.sy + high * 1.5, node.sx + 400, node.sy + high * 1.5)
	local is = node.el.is
	eq(is and is.copy and is.copy(false), "old")
	eq(is and is.copy and is.copy(true), "old") eq(field.on:text(), "one\nnew\nthree\n")
end
--: is_function(T.copying_from_the_base, {}, {})

-- A text of several lines in a view: the caret stays in sight, keys move by lines, and what isn't seen isn't drawn.
function T.a_text_of_several_lines()
	local kept = keeping.new(nil)
	local field = kept:field("f", { text = ("a line\n"):rep(5000), multiline = true, now_ms = zero })
	local source = { count = function() return 1 end, key_at = function() return "text" end,
		index_of = function() return 1, true end, name = function() return "" end }
	--: is(source, controls.Source)
	local bar = bars.new()
	local function item() return field_element("f", field) end
	--: is_function(item, { String }, { elements.Element })
	local view = { kind = "view", key = "v", source = source, item = item, fill = arrange.whole, bar = bar }
	--: is(view, elements.View)
	local t = start(function() return view end, kept)
	t:key("tab")
	local node = t:need("textbox", "f")
	eq(bar.to, 1, "the caret is at the end, and seen")
	assert(node.list and #node.list.ops < 100, "drawn: " .. (node.list and #node.list.ops or 0))
	t:key("page_up") t:key("page_up")
	local _, y = typing.of(field):caret_rect()
	assert(y and node.sy + y >= 0 and node.sy + y < 400, "it is seen")
	assert(bar.to < 1)
	t:wheel(100, 100, -1e6) eq(bar.from, 0, "a wheel leaves the caret behind")
	t:type("x") assert(bar.from > 0.9, "typing goes back to it")
	t:key("home", "ctrl") eq(bar.from, 0)
	t:key("enter") eq(field.on:text():sub(1, 2), "\na") t:key("up") eq(field.on.caret, 0)
	-- Down to the last line, seen all the way.
	for _ = 1, 40 do
		t:key("down")
		_, y = typing.of(field):caret_rect()
		assert(y and node.sy + y >= 0 and node.sy + y <= 400 - 16)
	end
	-- With less text than room, a press below it still goes to it.
	field.on:set_text("short") field:touched() t:settle()
	t:press_at(100, 390) eq(field.on.caret, 5)
end
--: is_function(T.a_text_of_several_lines, {}, {})

-- Items that come later: something stands for them, and nothing seen moves when they come.
function T.items_that_are_not_here_yet()
	local here, noted, asked = 100, changes.new(), {}
	--: is(asked, Map(Number, Boolean))
	local source = { count = function() return 1000 end, key_at = function(i)
		noted:read("")
		if i <= here then return "k" .. i end
		asked[i] = true
		return nil
	end, index_of = function(key) return tonumber(key:sub(2)) or 1, true end, name = function(key) return key end }
	--: is(source, controls.Source)
	local function item() return { kind = "drawing", draw = box, args = {}, w = 0, h = 40 } end
	--: is_function(item, { String }, { elements.Element })
	local function waiting(index) return words("item " .. index .. " is on its way") end
	--: is_function(waiting, { String }, { elements.Element })
	local view = { kind = "view", key = "v", source = source, item = item, waiting = waiting, fill = arrange.lines }
	--: is(view, elements.View)
	local t = start(function() return view end)
	eq(next(asked), nil)
	t:wheel(100, 100, 39 * 100) t:wheel(100, 100, 95)
	local node = t.ui.hub.by_path["/v"] or error("no view", 0)
	local seen = node.seen
	assert(asked[101] and not asked[300], "only what is seen is asked for")
	local first, y = node.nodes[1], (node.nodes[1] or { y = 0 }).y
	here = 1000
	noted:wrote("") t:settle()
	eq(node.nodes[1], first) eq((node.nodes[1] or { y = 1 }).y, y)
	for _, child in ipairs(node.nodes) do eq(child.key:sub(1, 1), "k") end
	-- Where only absent ones are seen, it holds on to the index.
	here = 100 noted:wrote("") t:settle()
	t:wheel(100, 100, 4000)
	local index = seen and seen.first
	here = 1000 noted:wrote("") t:settle()
	eq(seen and seen.first, index)
end
--: is_function(T.items_that_are_not_here_yet, {}, {})

function T.sizes_that_come_later_move_nothing_that_is_seen()
	local kept = keeping.new(nil)
	local made = boxes(1000, kept)
	local t = start(made.root, kept)
	t:wheel(100, 100, 4010)
	eq(top(t), "b101 -10")
	for i = 60, 101 do made.set("b" .. i, 170) end
	t:settle()
	eq(top(t), "b101 -140", "b102 is still where it was")
	for _ = 1, 100 do
		local view = t.ui.hub.by_path["/v"]
		local first = view and view.nodes[1]
		assert(first)
		local before = first.sy
		t:wheel(100, 100, -30)
		if first.parent then eq(first.sy, before + 30, "scrolling back up") end
	end
end
--: is_function(T.sizes_that_come_later_move_nothing_that_is_seen, {}, {})

function T.a_part_that_fails_keeps_what_it_showed()
	local kept = keeping.new(nil)
	local made = boxes(1000, kept)
	local t = start(made.root, kept)
	made.set("b3", -1) made.set("b2", 60)
	t.ui:update()
	eq(#t.ui:take_errors(), 1)
	local b3 = t.ui.hub.by_path["/v/b3"]
	eq(b3 and b3.y, 100, "below the one that is higher now") eq(b3 and b3.h, 40)
	made.set("b3", 50) t:settle()
	eq(b3 and b3.h, 50)
end
--: is_function(T.a_part_that_fails_keeps_what_it_showed, {}, {})

function T.a_trial_finds_names_used_twice_and_what_wasnt_noted()
	local ok, why = attempt(function()
		start(function() return column({ part("a", words, "x"), part("a", words, "y") }) end)
		return true
	end)
	eq(ok, nil) assert((why or ""):find("two elements are called /a", 1, true), why)
	local text = "before"
	local function shows() return words(text) end
	--: is_function(shows, { String }, { elements.Element })
	local t = start(function() return column({ part("p", shows) }) end)
	text = "after"
	ok, why = attempt(function()
		t:settle()
		return true
	end)
	eq(ok, nil) assert((why or ""):find("not shown: ", 1, true), why)
end
--: is_function(T.a_trial_finds_names_used_twice_and_what_wasnt_noted, {}, {})

-- Two UIs show the same place, or each its own; only the program says which.
function T.places_shared_or_not()
	local kept = keeping.new(nil)
	local one = start(boxes(1000, kept, "where").root, kept:under("one"))
	one:wheel(100, 100, 1234)
	local other = start(boxes(1000, kept, "where").root, kept:under("other"), 300, 200)
	eq(top(other), top(one), "it starts where the other is")
	other:wheel(100, 100, 500) one:settle()
	eq(top(one), top(other), "and they go along")
	local second = start(boxes(1000, kept:under("second"), "where").root, kept:under("second"))
	eq(top(second), "b1 0", "a second view starts fresh")
	second:wheel(100, 100, 77) one:settle()
	eq(top(one), top(other)) eq(top(second), "b2 -37")
end
--: is_function(T.places_shared_or_not, {}, {})

function T.what_is_chosen_shared_or_not()
	local kept = keeping.new(nil)
	local source = { count = function() return 5 end, key_at = function(i) return "k" .. i end,
		index_of = function(key) return tonumber(key:sub(2)) or 1, true end, name = function(key) return key end }
	--: is(source, controls.Source)
	local function ui(in_kept, name)
		--: is(in_kept, keeping.Kept)
		--: is(name, String)
		local choice = in_kept:choice("songs")
		local list = lists.new({ name = "List", source = source, asked = in_kept:asking():of(source), choice = choice,
			open = function() end })
		local function row(key)
			return { kind = "drawing", key = "row", draw = box, args = { choice:has(key) and 1 or 0 },
				w = 0, h = 20, is = list:option(key) }
		end
		--: is_function(row, { String }, { elements.Element })
		return start(function()
			return { kind = "view", key = "v", source = source, item = row, fill = arrange.lines, is = list:is() }
		end, kept:under(name)), choice
	end
	local one, choice = ui(kept, "one")
	local other = ui(kept, "other")
	local second, its_own = ui(kept:under("second"), "second")
	one:press("option", "k3") other:settle() second:settle()
	other:key("tab") other:key("down", "shift") one:settle()
	eq(choice.count, 2) eq(choice.active, "k4") eq(its_own.count, 0) eq(its_own.active, nil)
	local saved = keeping.new(kept:out())
	eq(saved:choice("songs").active, "k4")
	local focus, by_key = saved:under("one"):focus(), saved:under("other"):focus()
	eq(focus and focus.path, "/v") eq(focus and focus.by_key, false) eq(by_key and by_key.by_key, true)
end
--: is_function(T.what_is_chosen_shared_or_not, {}, {})

-- What a view makes while it is measured must not make those around it forget that they are.
function T.beside_a_view_as_high_as_its_items()
	local source = { count = function() return 2 end, key_at = function(i) return ({ "a", "b" })[i] end, index_of = function(key) return key == "b" and 2 or 1, true end,
		name = function(key) return key end }
	--: is(source, controls.Source)
	local high, told = 20, changes.new()
	local function item() return words("item") end
	--: is_function(item, { String }, { elements.Element })
	local bar, inner_bar = bars.new(), bars.new()
	local function grower()
		told:read("high")
		return { kind = "drawing", draw = box, args = {}, w = 0, h = high }
	end
	--: is_function(grower, { String }, { elements.Element })
	local column = arrange.column(0)
	local t = start(function()
		return elements.only({ kind = "group", arrange = column, children = { elements.part("grower", grower, ""),
			{ kind = "view", key = "v", source = source, item = item, fill = arrange.lines, bar = inner_bar, grows = true } } }, arrange.lines, bar, false)
	end)
	local below = t.ui.hub.by_path["/all/all/v"] or error("no view", 0)
	eq(below.y, 20)
	high = 50
	told:wrote("high")
	t:settle()
	eq(below.y, 50)
end
--: is_function(T.beside_a_view_as_high_as_its_items, {}, {})

-- What is below something that gets higher stays where it is in the window, wherever it was scrolled to, and also if all of it is one thing.
function T.what_is_above_a_view_moves_nothing_in_it()
	local high, told, sheet = 20, changes.new(), looks.sheet({})
	local function above()
		told:read("high")
		return { kind = "drawing", draw = box, args = {}, w = 0, h = high }
	end
	--: is_function(above, { String }, { elements.Element })
	for _, most in ipairs({ 100, 1000 }) do
		high = 20
		local more = 0
		local function item()
			told:read("item")
			return { kind = "drawing", draw = box, args = {}, w = 0, h = most + more }
		end
		--: is_function(item, { String }, { elements.Element })
		local source = { count = function() return 1 end, key_at = function() return "all" end, index_of = function() return 1, true end, name = function(key) return key end }
		--: is(source, controls.Source)
		local column = arrange.column(0, { 0, 1 })
		local t = start(function()
			told:read("all")
			return { kind = "group", arrange = column, children = { elements.part("above", above, ""),
				{ kind = "view", key = "v", source = source, item = item, fill = arrange.lines, holds = sheet } } }
		end)
		local function y_of()
			local view = t.ui.hub.by_path["/v"]
			local one = view and view.nodes[1]
			return one and one.sy or error("nothing is there", 0)
		end
		--: is_function(y_of, {}, { Number })
		local function set(to)
			--: is(to, Number)
			high = to
			told:wrote("high") told:wrote("all") t:settle()
		end
		--: is_function(set, { Number }, {})
		eq(y_of(), 20)
		high = 30 told:wrote("high") t:settle()
		eq(y_of(), 30, "only another look of what is above")
		high = 20 told:wrote("high") t:settle()
		eq(y_of(), 20)
		set(50) eq(y_of(), 20, "it grows")
		more = 14 told:wrote("item") t:settle()
		more = 0 told:wrote("item") t:settle()
		eq(y_of(), 20, "what was higher for a while took none of the room below")
		set(20) eq(y_of(), 20, "and is as before")
		set(50)
		t:wheel(100, 200, -100) eq(y_of(), 50, "scrolled up while it is higher")
		set(20) eq(y_of(), 50, "with room above")
		if most == 1000 then
			t:wheel(100, 200, 40) eq(y_of(), 10)
			t:wheel(100, 200, -100) eq(y_of(), 20, "that room is gone")
			t:wheel(100, 200, 5000) eq(y_of(), -600, "at the end")
			set(60) eq(y_of(), -600) set(10) eq(y_of(), -600)
		end
		-- Whoever makes the window larger or smaller sees it start below that.
		t:wheel(100, 200, -5000)
		high = 30
		t.ui:resize(300, 300, 1)
		told:wrote("high") t:settle()
		eq(y_of(), 30, "another size")
	end
end
--: is_function(T.what_is_above_a_view_moves_nothing_in_it, {}, {})

-- As :hover and :active of a page: what is held down and all around it, even where nothing happens.
-- As a result of a query does, which is asked for when it's read, and may be there at once.
function T.what_grows_in_a_view_after_it_changed_while_it_was_filled()
	local change, count, is_asked, bar, inner_bar = changes.new(), 0, false, bars.new(), bars.new()
	local source = { count = function()
		change:read("")
		if is_asked then
			is_asked, count = false, 1
			change:wrote("")
		end
		return count
	end, key_at = function(i) return ("k%d"):format(i) end, index_of = function(key) return tonumber(key:sub(2)) or 1, true end, name = function(key) return key end }
	--: is(source, controls.Source)
	local function item() return { kind = "drawing", w = 0, h = 20, draw = box, args = {} } end
	--: is_function(item, { String }, { elements.Element })
	local inner = { kind = "view", key = "v", source = source, item = item, fill = arrange.lines, bar = inner_bar, grows = true }
	--: is(inner, elements.Element)
	local t = start(function() return elements.only(column({ column({ inner }) }), arrange.lines, bar, true) end)
	local function high()
		local view = t.ui.root.nodes[1] or error("no view", 0)
		return view.h
	end
	--: is_function(high, {}, { Number })
	eq(high(), 0)
	is_asked = true
	change:wrote("") t:settle()
	eq(count, 1)
	for n = 2, 4 do
		count = n
		change:wrote("") t:settle()
		eq(high(), n * 20, "with " .. n)
	end
end
--: is_function(T.what_grows_in_a_view_after_it_changed_while_it_was_filled, {}, {})

function T.what_is_held_down()
	local function felt(key, text)
		return { kind = "group", key = key, felt = true, arrange = COLUMN, children = { words(text) } }
	end
	--: is_function(felt, { String, String }, { elements.Element })
	local t = start(function()
		return { kind = "group", key = "all", felt = true, arrange = COLUMN, children = { felt("title", "Title"),
			{ kind = "group", key = "row", is = { role = "button", name = "Row", press = function() end }, arrange = COLUMN, children = { felt("first", "First"), felt("second", "Second") } } } }
	end)
	local state = t.ui.hub.state
	local function so(want, what)
		--: is(want, String)
		--: is(what, String)
		local out = {}
		--: is(out, List(String))
		for _, name in ipairs({ "/all", "/all/title", "/all/row", "/all/row/first", "/all/row/second" }) do
			out[#out + 1] = (state:hovered(name) and "h" or "-") .. (state:pressed(name) and "p" or "-")
		end
		eq(table.concat(out, " "), want, what)
	end
	--: is_function(so, { String, String }, {})
	local function middle(path)
		--: is(path, String)
		local node = t.ui.hub.by_path[path] or error("no " .. path, 0)
		return node.sx + 5, node.sy + node.h / 2
	end
	--: is_function(middle, { String }, { Number, Number })
	local function down(path)
		--: is(path, String)
		local x, y = middle(path)
		t.input:move(x, y)
		t.input:down(x, y, "left", { device = "mouse", shift = false, ctrl = false, time = t.clock.now })
	end
	--: is_function(down, { String }, {})
	down("/all/title") so("hp hp -- -- --", "a text that does nothing")
	eq(t.ui.hub.pressed, nil, "nothing happens there")
	t.input:up(middle("/all/title")) so("h- h- -- -- --", "let go")
	down("/all/row/first") so("hp -- hp hp --", "a part of what is pressed")
	eq(t.ui.hub.pressed, "/all/row")
	t.input:cancel() so("h- -- h- h- --", "taken away")
end
--: is_function(T.what_is_held_down, {}, {})

return T
