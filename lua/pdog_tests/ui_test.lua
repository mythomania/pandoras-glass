-- The layer (lua/ui/): elements, focus, controls, views and what is kept by name.
local handed = require("pdog_tests.handed")
local arrange = require("ui.layout_functions")
local bars = require("ui.bar")
local behaviors = require("ui.behaviors")
local changes = require("object_store.change_tracking")
local controls = require("ui.control")
local elements = require("ui.elements")
local fields = require("ui.text_field")
local images = require("text.glyphs")
local inputs = require("ui.input")
local keeping = require("ui.persistent_state")
local layouts = require("text.layout")
local lists = require("ui.list")
local looks = require("ui.style_sheets")
local compared = require("ui.compared")
local text_commands = require("ui.text_commands")
local meanings = require("ui.meaning")
local editors = require("text.editor")
local memory = require("bind.memory")
local pieces = require("text.piece_tree")
local texts = require("text.edit")
local tree = require("ui.element_tree")
local typing = require("ui.text_field_renderer")
local trials = require("ui.test_window")

local support = ... or error("lua/pdog_tests/run.lua runs this", 0)
--: is(support, handed.Support)

local part = elements.create_part
local INK = 0xff000000
local glyphs = support.glyphs()

local function eq(got, want, what)
	--: is(what, Optional(String))
	--: returns()
	if got ~= want then error((what or "") .. ": expected " .. tostring(want) .. ", got " .. tostring(got), 2) end
end

local styles = {}
--: is(styles, Map(Number, layouts.TextStyle))
local function person(rtl)
	--: is(rtl, Boolean)
	--: returns(elements.UserPreferences)
	return { is_right_to_left = rtl, get_text_style = function(size)
		local style = styles[size] or support.style(size)
		styles[size] = style
		return style
	end }
end
local body = person(false).get_text_style(16)

--: Root = Function({ String }, { elements.Element })
local function start(root, kept, w, h, rtl)
	--: is(root, Root)
	--: is(kept, Optional(keeping.UiState))
	--: is(w, Optional(Number))
	--: is(h, Optional(Number))
	--: is(rtl, Optional(Boolean))
	--: returns(trials.Trial)
	return trials.new({ person = person(rtl or false), glyphs = glyphs, memory = support.memory, kept = kept or keeping.new(nil),
		root = root, w = w or 300, h = h or 400, clock = { now = 0 } })
end

local function words(text)
	--: is(text, String)
	--: returns(elements.Element)
	return { discriminator = "text", text = text, style = body, color = INK }
end

local function box(list, w, h, _, status)
	list:fill(0, 0, w, h, status.is_pressed and 0xff0000ff or status.is_focused and 0xff00ff00 or status.is_hovered and 0xffff0000 or 0xffcccccc)
end
--: is(box, elements.DrawFunction)

local COLUMN = arrange.create_column_layout(4)
local function column(children)
	--: is(children, List(elements.Element))
	--: returns(elements.Element)
	return { discriminator = "group", layout_manager = COLUMN, children = children }
end

local function control(key, is)
	--: is(key, String)
	--: is(is, controls.ControlProperties)
	--: returns(elements.Element)
	return { discriminator = "drawing", key = key, draw = box, draw_arguments = {}, width = 80, height = 20, control = is }
end

local function field_element(key, field, done)
	--: is(key, String)
	--: is(field, fields.Field)
	--: is(done, Optional(Function({ String }, {})))
	--: returns(elements.Element)
	return { discriminator = "text", key = key, text = field.edited_text:text(), style = body, color = INK, editor = typing.wear(field, body),
		editor_revision = field:get_edit_revision(), selection_color = 0xff8888ff, caret_color = 0xffff0000,
		control = typing.edit({ name = key, field = field, on_editing_ended = done }) }
end

local function zero()
	--: returns(Number)
	return 0
end

-- count items called b1, b2 and so on, of heights that can be set later.
--: Boxes = { root = Root, set = Function({ String, Number }, {}) }
local function boxes(count, kept, place)
	--: is(count, Number)
	--: is(kept, keeping.UiState)
	--: is(place, Optional(String))
	--: returns(Boxes)
	local heights, noted = {}, changes.new()
	--: is(heights, Map(String, Number))
	local source = {
		count_items = function() return count end,
		find_key_at = function(i) return "b" .. i end,
		find_index_of = function(key) return tonumber(key:sub(2)) or 1, true end,
		get_name = function(key) return key end,
	}
	--: is(source, controls.ItemSource)
	local function item(key)
		--: is(key, String)
		--: returns(elements.Element)
		noted:read(key)
		if heights[key] == -1 then error("broken", 0) end
		return { discriminator = "drawing", draw = box, draw_arguments = {}, width = 0, height = heights[key] or 40 }
	end
	local view = { discriminator = "view", key = "v", item_source = source, create_item_element = item, scrolling_layout = arrange.scrolling_list_layout,
		scroll_position = place and kept:get_scroll_position(place) }
	--: is(view, elements.ViewElement)
	local made = { root = function() return view end, set = function(key, height)
		heights[key] = height
		noted:record_change(key)
	end }
	--: is(made, Boxes)
	return made
end

-- The first item seen, and where it starts.
local function top(t)
	--: is(t, trials.Trial)
	--: returns(Optional(String))
	local view = t.ui.hub.by_path["/v"]
	local first = view and view.nodes[1]
	return first and first.key .. " " .. first.y
end

local T = {}

function T.a_button_by_mouse_and_keyboard()
	--: returns()
	local pressed, off = 0, false
	local noted = changes.new()
	local t = start(function()
		noted:read("off")
		return column({ control("b", behaviors.create_button_control({ name = "Go", is_disabled = off, press = function() pressed = pressed + 1 end })) })
	end)
	t:press("button", "Go") eq(pressed, 1, "mouse")
	eq(t.ui.hub.focus, "/b") t:key("space") t:key("enter") eq(pressed, 3, "keys")
	t.input:key({ key_name = "enter", is_shift_pressed = false, is_ctrl_pressed = false, is_alt_pressed = false, is_super_pressed = false, is_repeat = true, time_ms = 0 })
	eq(pressed, 3, "a held key")
	t.input:down(10, 10, "left", { device = "mouse", shift = false, ctrl = false, time = t.clock.now })
	eq(t.ui.hub.pressed, "/b")
	t.input:move(200, 200) eq(t.ui.hub.pressed, nil, "away from it")
	t.input:up(200, 200) t:settle() eq(pressed, 3, "let go elsewhere")
	off = true
	noted:record_change("off") t:settle()
	t:press("button", "Go") t:key("enter") eq(pressed, 3, "disabled")
end

function T.a_text_drawn_larger_covers_a_button()
	--: returns()
	local pressed, larger, noted = 0, 1.5, changes.new()
	local t = start(function()
		noted:read("larger")
		return column({ control("b", behaviors.create_button_control({ name = "Go", press = function() pressed = pressed + 1 end })),
			{ discriminator = "group", key = "over", layout_manager = COLUMN, effects = { scale = larger }, children = { words("Some words") } } })
	end)
	local function press()
		--: returns()
		t.input:down(40, 4, "left", { device = "mouse", shift = false, ctrl = false, time = t.clock.now })
		t.input:up(40, 4)
		t:settle()
	end
	press() eq(pressed, 1, "beside it")
	larger = 4
	noted:record_change("larger") t:settle()
	press() eq(pressed, 1, "behind it")
end

function T.tab_goes_through_what_can_be_used()
	--: returns()
	local kept = keeping.new(nil)
	local field = kept:get_text_field("f", { now_ms = zero })
	local function none()
		--: returns()
	end
	local t = start(function()
		return column({
			control("a", behaviors.create_button_control({ name = "a", press = none })),
			control("off", behaviors.create_button_control({ name = "off", press = none, is_disabled = true })),
			field_element("f", field),
			control("c", behaviors.create_checkbox_control({ name = "c", checked_state = "true", set_checked = none })),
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

-- As in browsers: from where the focus was, though it can't be used any more.
function T.tab_goes_on_from_what_was_disabled()
	--: returns()
	local off = false
	local noted = changes.new()
	local t = start(function()
		noted:read("off")
		local all = {}
		--: is(all, List(elements.Element))
		for i, name in ipairs({ "a", "b", "c" }) do
			all[i] = control(name, behaviors.create_button_control({ name = name, is_disabled = off and name == "b", press = function()
				off = true
				noted:record_change("off")
			end }))
		end
		return column(all)
	end)
	for _, one in ipairs({ { "", "/c" }, { "shift", "/a" } }) do
		off = false noted:record_change("off") t:settle()
		t:press("button", "b") t:key("tab", one[1]) eq(t.ui.hub.focus, one[2])
	end
end

-- Something was typed into it, some of that chosen, copied, cut and pasted.
function T.a_text_field()
	--: returns()
	local kept, saved = keeping.new(nil), {}
	--: is(saved, List(String))
	local field = kept:get_text_field("f", { text = "one", now_ms = zero,
		on_text_changed = function(text) saved[#saved + 1] = text() end })
	local t = start(function() return column({ field_element("f", field) }) end, kept)
	t:key("tab") t:type(" two")
	eq(field.edited_text:text(), "one two") eq(saved[#saved], "one two") eq(#saved, 4)
	t:key("left", "ctrl shift") t:key("c", "ctrl") eq(t.copied.clipboard, "two")
	t:key("x", "ctrl") eq(field.edited_text:text(), "one ")
	t:key("v", "ctrl") t:key("v", "ctrl") eq(field.edited_text:text(), "one twotwo")
	t:key("z", "ctrl") eq(field.edited_text:text(), "one two")
	t:key("z", "ctrl shift") eq(field.edited_text:text(), "one twotwo")
	t:double("textbox", "f") eq(field.edited_text:selected_text(), "twotwo", "a word") eq(t.copied.primary, "twotwo")
end

-- One that is there for reading only: chosen and copied from, but not changed, and what would change it is left to others.
function T.a_text_that_cant_be_changed()
	--: returns()
	local kept = keeping.new(nil)
	local field = kept:get_text_field("f", { text = "one two", can_change = false, now_ms = zero })
	local t = start(function() return column({ field_element("f", field) }) end, kept)
	t:key("tab") eq(t:key("left", "ctrl shift"), true) t:key("c", "ctrl") eq(t.copied.clipboard, "two")
	t.copied.clipboard = "three"
	t:key("x", "ctrl") t:key("v", "ctrl") eq(t.copied.clipboard, "three")
	for _, key in ipairs({ "backspace", "delete", "enter" }) do eq(t:key(key), false, key) end
	t:type("x") eq(field.edited_text:text(), "one two") eq(#field.edited_text.undo_stack, 0)
	field:let_change(true) t:settle()
	t:type("x") eq(field.edited_text:text(), "one x")
	kept:get_text_field("f", { can_change = false, now_ms = zero }) t:settle()
	eq(t:key("z", "ctrl"), false) eq(field.edited_text:text(), "one x")
end

function T.selecting_with_the_mouse_is_shown()
	--: returns()
	local kept = keeping.new(nil)
	local field = kept:get_text_field("f", { text = "some words", now_ms = zero })
	local t = start(function() return column({ field_element("f", field) }) end, kept)
	local mouse = { device = "mouse", shift = false, ctrl = false, time = 0 }
	--: is(mouse, inputs.How)
	t.input:down(1, 10, "left", mouse) t:settle()
	local stamp = field.stamp
	t.input:move(60, 10)
	assert(field.stamp > stamp, "told that it is another")
	t:settle()
	t.input:up(60, 10) t:settle()
	assert(((field.edited_text:selected_text() or ""):find("^some")))
	-- The middle button puts it where one presses.
	typing.get_editor(field):move_end(false)
	t.input:down(290, 10, "middle", mouse) t:settle()
	eq(field.edited_text:text(), "some words" .. (t.copied.primary or "nothing"))
end

-- The caret is seen at the end of a text longer than the field, and a press there hits what one sees.
function T.a_long_text_slides()
	--: returns()
	for _, rtl in ipairs({ false, true }) do
		local kept = keeping.new(nil)
		local field = kept:get_text_field("f", { text = ("long "):rep(30), now_ms = zero })
		local t = start(function() return column({ field_element("f", field) }) end, kept, 200, 60, rtl)
		t:key("tab")
		local node, x = t:need("textbox", "f"), typing.get_editor(field):caret_rect()
		assert(x and x - tree.slide_of(node) <= 200 and x - tree.slide_of(node) >= 0, "the caret is seen")
		assert(tree.slide_of(node) > 100)
		t:press_at(node.sx + 198, node.sy + 8)
		assert(field.edited_text.caret > 140, "caret " .. field.edited_text.caret)
		t:key("home") eq(tree.slide_of(node), 0, "back to the start")
	end
end

function T.a_password_is_kept_from_everybody()
	--: returns()
	local kept = keeping.new(nil)
	local field = kept:get_text_field("f", { password = true, now_ms = zero })
	local t = start(function() return column({ field_element("f", field) }) end, kept)
	t:key("tab") t:type("secret") t:key("a", "ctrl") t:key("c", "ctrl")
	eq(field.edited_text:text(), "secret") eq(t.copied.clipboard, "")
	local is = t:need("textbox", "f").el.control
	eq(is and is.value_text, "")
	eq(kept:create_saved_state().text_fields.f, nil)
end

-- Code: line numbers beside it, what the keys and actions do to its lines, and several carets.
function T.a_text_of_code()
	--: returns()
	local kept = keeping.new(nil)
	local field = kept:get_text_field("f", { text = "one(\n\ttwo)\n", multiline = true, now_ms = zero })
	field:write_as({ line = "--", block_comment_markers = nil, indent = nil })
	local t = start(function()
		local el = field_element("f", field)
		if el.discriminator == "text" then el.line_number_color = INK else error("a field is a text", 0) end
		return column({ el, field_element("g", kept:get_text_field("g", { now_ms = zero })) })
	end, kept)
	t:key("tab")
	local node = t:need("textbox", "f")
	assert(tree.slide_of(node) < -16, "room for the numbers")
	t:key("home", "ctrl")
	t:key("/", "ctrl") eq(field:text(), "-- one(\n\ttwo)\n")
	t:key("z", "ctrl") eq(field:text(), "one(\n\ttwo)\n")
	t:key("tab") eq(field:text(), "\tone(\n\ttwo)\n") t:key("tab", "shift")
	t:key("down", "ctrl alt") t:type("x") eq(field:text(), "xone(\nx\ttwo)\n") eq(#field.edited_text.selected, 2)
	t:key("escape") eq(#field.edited_text.selected, 1)
	t:key("z", "ctrl") eq(field:text(), "one(\n\ttwo)\n")
	field.edited_text:select(3, 3) field:touched() t:settle()
	eq(#typing.get_editor(field):visible(0, 100).pair, 2)
	for _, action in ipairs(typing.actions(field)) do
		if action.id == "go_to_bracket" then action.run() eq(field.edited_text.caret, 9) end
		if action.id == "move_lines_up" then
			action.run()
			eq(field:text(), "\ttwo)\none(\n")
		end
	end
	-- A press with Alt adds a caret where it is, beside the numbers' room.
	field.edited_text:select(0, 0) field:touched() t:settle()
	t:press_at(node.sx - tree.slide_of(node) + 1, node.sy + 25, { alt = true })
	eq(#field.edited_text.selected, 2) eq(field.edited_text.caret, 6)
	t:key("tab", "ctrl") t:type("y") eq(field:text(), "\ttwo)\none(\n", "Ctrl+Tab leaves it")
end

-- What a screen reader gets of a comparison, which is only drawn.
function T.a_comparison_is_said()
	--: returns()
	local kept, lines = keeping.new(nil), {} --: is(lines, List(String))
	for i = 1, 30 do lines[i] = ("line %d\n"):format(i) end
	local before = table.concat(lines)
	lines[2] = "new\nnewer\n"
	table.remove(lines, 29)
	local field = kept:get_text_field("f", { text = table.concat(lines), multiline = true, now_ms = zero })
	field.edited_text:select(0, 0)
	field:compare(pieces.from_text(before), nil, nil)
	local t = start(function() return column({ field_element("f", field) }) end, kept, 300, 2000)
	local said = meanings.new(t.ui)
	local id = t:need("textbox", "f").path
	local function all()
		--: returns(String)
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

-- Two texts, of which one is edited at a time.
function T.swapping_the_sides()
	--: returns()
	local kept, told = keeping.new(nil), 0
	local one = kept:get_text_field("one", { text = "a\nb\nc\n", multiline = true, now_ms = zero })
	local other = kept:get_text_field("other", { text = "a\nx\ny\nc\n", multiline = true, now_ms = zero })
	local own = compared.new(one, other, { ignores_space = false }, function() return nil end, function() told = told + 1 end)
	local function run(id)
		--: is(id, String)
		--: returns()
		for _, action in ipairs(typing.actions(own.field)) do if action.id == id then action.run() return end end
		error("no action " .. id)
	end
	typing.wear(one, body) typing.wear(other, body)
	one.edited_text:select(4, 4) one.edited_text:type_text("1")
	-- The base can change while it isn't shown.
	other.edited_text:replace(0, 1, "A", "type", 1, 1)
	local regions = one.comparison and one.comparison.regions or {}
	local region = regions[1]
	eq(#regions, 1) eq(region and region.before_end_byte, 8)
	run("swap_sides")
	eq(own.field, other) eq(told, 1) eq(one.comparison, nil) eq(other.is_focus_requested, true)
	eq(other.edited_text.caret, 6 - 1) eq(one.edited_text:text(), "a\nb\n1c\n") eq(other.edited_text:text(), "A\nx\ny\nc\n")
	other.edited_text:undo() eq(other.edited_text:text(), "a\nx\ny\nc\n")
	other.edited_text:select(3, 3) run("revert_change") eq(other.edited_text:text(), "a\nb\n1c\n")
	run("swap_sides") one.edited_text:undo() eq(one.edited_text:text(), "a\nb\nc\n")
	own:close() eq(one.comparison, nil)
end

-- What an edit does never depends on what is folded, and nothing that it changed is hidden afterwards.
function T.folds_change_no_edit()
	--: returns()
	local kept, lines, edits_of = keeping.new(nil), {}, 0 --: is(lines, List(String))
	for i = 1, 60 do lines[i] = ("\tline %d (a) b\n"):format(i) end
	local before = table.concat(lines)
	lines[30] = "other\n"
	local text = table.concat(lines)
	local places = {} --: is(places, List(List(Number)))
	local field = kept:get_text_field("f", { text = text, multiline = true, now_ms = zero })
	field.edited_text:select(#text, #text)
	field:compare(pieces.from_text(before), nil, nil)
	local comparison = field.comparison or error("compared")
	local region = comparison.regions[1] or error("a change")
	comparison.on:select(region.from_after, region.from_after)
	local first, second = comparison:folds()[1] or error("a fold"), comparison:folds()[2] or error("another")
	places = { { first.to }, { second.from - 1 }, { second.from - 5 }, { first.to, second.from - 1 }, { first.to + 3, first.to + 20, second.from - 3 } }
	local function run(command, at, is_wide, is_compared)
		--: is(command, text_commands.Command); is(at, List(Number)); is(is_wide, Boolean); is(is_compared, Boolean)
		--: returns(fields.Field, editors.Editor)
		local one = kept:get_text_field("g" .. edits_of, { text = text, multiline = true, now_ms = zero })
		edits_of = edits_of + 1
		one:write_as({ line = "--", block_comment_markers = nil, indent = nil })
		if is_compared then one:compare(pieces.from_text(before), nil, nil) end
		local all = {} --: is(all, List(texts.Selection))
		for i, caret in ipairs(at) do all[i] = { anchor = is_wide and caret - 3 or caret, caret = caret, affinity = "down", goal = nil } end
		one.edited_text:select_several(all)
		local ed = typing.wear(one, body)
		ed:set_width(400) ed:set_visible_range(0, 3000)
		if is_compared then assert(ed.virtualized_layout and #ed.virtualized_layout.rows > 1, "something is folded") end
		command.run(ed, one, nil)
		ed:set_visible_range(0, 3000)
		return one, ed
	end
	local commands = {} --: is(commands, List(text_commands.Command))
	for _, one in ipairs(text_commands.list) do if one.changes and not one.compares then commands[#commands + 1] = one end end
	local function by_hand(id, go)
		--: is(id, String); is(go, Function({ fields.Field }, {}))
		--: returns()
		commands[#commands + 1] = { id = id, keys = {}, changes = true, lines = true, code = false, compares = false, swaps = false, label = nil, run = function(_, one) go(one) return true end }
	end
	by_hand("typing", function(one) one.edited_text:type_text("x") end) by_hand("pasting", function(one) one.edited_text:paste("some\nlines\n") end)
	local changed = 0
	for _, command in ipairs(commands) do
		for _, at in ipairs(places) do
			for _, is_wide in ipairs({ false, true }) do
				local what = command.id .. " at " .. table.concat(at, ",") .. (is_wide and " with a selection" or "")
				local plain = run(command, at, is_wide, false)
				local folded, shown = run(command, at, is_wide, true)
				eq(folded.edited_text:text(), plain.edited_text:text(), what)
				eq(folded.edited_text.caret, plain.edited_text.caret, what)
				if folded.edited_text:text() ~= text then changed = changed + 1 end
				local parts, regions = shown.virtualized_layout, folded.comparison and folded.comparison.regions or {}
				for _, one in ipairs(regions) do assert(parts and not parts:is_hidden(one.from_after), "hidden: " .. what) end
			end
		end
	end
	assert(changed > 100, "edits: " .. changed)
end

-- The same for code that is folded.
function T.code_folds_change_no_edit()
	--: returns()
	local kept, count, changed = keeping.new(nil), 0, 0
	local text = "if a then\n\tb()\n\tif c then\n\t\td(1)\n\tend\nend\n\nfor i do\n\te()\nend\nf()\n"
	local function run(command, at, is_wide, is_folded)
		--: is(command, text_commands.Command); is(at, List(Number)); is(is_wide, Boolean); is(is_folded, Boolean)
		--: returns(fields.Field, editors.Editor)
		count = count + 1
		local one = kept:get_text_field("c" .. count, { text = text, multiline = true, now_ms = zero })
		one:write_as({ line = "--", block_comment_markers = nil, indent = nil })
		local folding = one.folding or error("it's code")
		if is_folded then folding:fold_all() end
		local all = {} --: is(all, List(texts.Selection))
		for i, caret in ipairs(at) do all[i] = { anchor = is_wide and caret - 3 or caret, caret = caret, affinity = "down", goal = nil } end
		one.edited_text:select_several(all)
		local ed = typing.wear(one, body)
		ed:set_width(400) ed:set_visible_range(0, 3000)
		command.run(ed, one, nil)
		ed:set_visible_range(0, 3000)
		return one, ed
	end
	local first, last = (text:find("then", 1, true) or 0) + 3, (text:find("do", 1, true) or 0) + 1
	for _, command in ipairs(text_commands.list) do
		if command.changes and not command.compares then
			for _, at in ipairs({ { first }, { last }, { first, last }, { (text:find("\nend", 1, true) or 0) + 4 }, { (text:find("for", 1, true) or 0) + 2, #text - 1 }, { #text } }) do
				for _, is_wide in ipairs({ false, true }) do
					local what = command.id .. " at " .. table.concat(at, ",") .. (is_wide and " with a selection" or "")
					local plain = run(command, at, is_wide, false)
					local folded, shown = run(command, at, is_wide, true)
					local now, from = folded.edited_text:text(), 0
					eq(now, plain.edited_text:text(), what) eq(folded.edited_text.caret, plain.edited_text.caret, what)
					if now ~= text then
						changed = changed + 1
						while now:byte(from + 1) == text:byte(from + 1) do from = from + 1 end
						assert(shown.virtualized_layout and not shown.virtualized_layout:is_hidden(math.min(from, #now)), "hidden: " .. what)
					end
				end
			end
		end
	end
	assert(changed > 100, "edits: " .. changed)
end

-- The base is beside the text where there is room, and can be selected and copied.
function T.copying_from_the_base()
	--: returns()
	local kept = keeping.new(nil)
	local field = kept:get_text_field("f", { text = "one\nnew\nthree\n", multiline = true, now_ms = zero })
	field:compare(pieces.from_text("one\nold\nthree\n"), nil, nil)
	local t = start(function() return column({ field_element("f", field) }) end, kept, 1800, 200)
	local node = t:need("textbox", "f")
	local parts = typing.get_editor(field).virtualized_layout
	local high = parts and parts.line_height or 0
	t:drag(node.sx + 15, node.sy + high * 1.5, node.sx + 400, node.sy + high * 1.5)
	local is = node.el.control
	eq(is and is.get_copied_text and is.get_copied_text(false), "old")
	eq(is and is.get_copied_text and is.get_copied_text(true), "old") eq(field.edited_text:text(), "one\nnew\nthree\n")
end

-- A text of several lines in a view: the caret stays in sight, keys move by lines, and what isn't seen isn't drawn.
function T.a_text_of_several_lines()
	--: returns()
	local kept = keeping.new(nil)
	local field = kept:get_text_field("f", { text = ("a line\n"):rep(5000), multiline = true, now_ms = zero })
	local source = { count_items = function() return 1 end, find_key_at = function() return "text" end,
		find_index_of = function() return 1, true end, get_name = function() return "" end }
	--: is(source, controls.ItemSource)
	local bar = bars.new()
	local function item()
		--: returns(elements.Element)
		return field_element("f", field)
	end
	local view = { discriminator = "view", key = "v", item_source = source, create_item_element = item, scrolling_layout = arrange.single_item_layout, scroll_bar_state = bar }
	--: is(view, elements.ViewElement)
	local t = start(function() return view end, kept)
	t:key("tab")
	local node = t:need("textbox", "f")
	eq(bar.visible_end, 1, "the caret is at the end, and seen")
	assert(node.list and #node.list.operations < 100, "drawn: " .. (node.list and #node.list.operations or 0))
	t:key("page_up") t:key("page_up")
	local _, y = typing.get_editor(field):caret_rect()
	assert(y and node.sy + y >= 0 and node.sy + y < 400, "it is seen")
	assert(bar.visible_end < 1)
	t:wheel(100, 100, -1e6) eq(bar.visible_start, 0, "a wheel leaves the caret behind")
	t:type("x") assert(bar.visible_start > 0.9, "typing goes back to it")
	t:key("home", "ctrl") eq(bar.visible_start, 0)
	t:key("enter") eq(field.edited_text:text():sub(1, 2), "\na") t:key("up") eq(field.edited_text.caret, 0)
	-- Down to the last line, seen all the way.
	for _ = 1, 40 do
		t:key("down")
		_, y = typing.get_editor(field):caret_rect()
		assert(y and node.sy + y >= 0 and node.sy + y <= 400 - 16)
	end
	-- With less text than room, a press below it still goes to it.
	field.edited_text:set_text("short") field:touched() t:settle()
	t:press_at(100, 390) eq(field.edited_text.caret, 5)
end

-- Items that come later: something stands for them, and nothing seen moves when they come.
function T.items_that_are_not_here_yet()
	--: returns()
	local here, noted, asked = 100, changes.new(), {}
	--: is(asked, Map(Number, Boolean))
	local source = { count_items = function() return 1000 end, find_key_at = function(i)
		noted:read("")
		if i <= here then return "k" .. i end
		asked[i] = true
		return nil
	end, find_index_of = function(key) return tonumber(key:sub(2)) or 1, true end, get_name = function(key) return key end }
	--: is(source, controls.ItemSource)
	local function item()
		--: returns(elements.Element)
		return { discriminator = "drawing", draw = box, draw_arguments = {}, width = 0, height = 40 }
	end
	local function waiting(index)
		--: is(index, String)
		--: returns(elements.Element)
		return words("item " .. index .. " is on its way")
	end
	local view = { discriminator = "view", key = "v", item_source = source, create_item_element = item, create_placeholder = waiting, scrolling_layout = arrange.scrolling_list_layout }
	--: is(view, elements.ViewElement)
	local t = start(function() return view end)
	eq(next(asked), nil)
	t:wheel(100, 100, 39 * 100) t:wheel(100, 100, 95)
	local node = t.ui.hub.by_path["/v"] or error("no view", 0)
	local seen = node.seen
	assert(asked[101] and not asked[300], "only what is seen is asked for")
	local first, y = node.nodes[1], (node.nodes[1] or { y = 0 }).y
	here = 1000
	noted:record_change("") t:settle()
	eq(node.nodes[1], first) eq((node.nodes[1] or { y = 1 }).y, y)
	for _, child in ipairs(node.nodes) do eq(child.key:sub(1, 1), "k") end
	-- Where only absent ones are seen, it holds on to the index.
	here = 100 noted:record_change("") t:settle()
	t:wheel(100, 100, 4000)
	local index = seen and seen.first
	here = 1000 noted:record_change("") t:settle()
	eq(seen and seen.first, index)
end

function T.sizes_that_come_later_move_nothing_that_is_seen()
	--: returns()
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

function T.a_part_that_fails_keeps_what_it_showed()
	--: returns()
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

function T.a_trial_finds_names_used_twice_and_what_wasnt_noted()
	--: returns()
	local ok, why = pcall(function()
		start(function() return column({ part("a", words, "x"), part("a", words, "y") }) end)
	end)
	eq(ok, false) assert((why or ""):find("two elements are called /a", 1, true), why or "")
	local text = "before"
	local function shows()
		--: returns(elements.Element)
		return words(text)
	end
	local t = start(function() return column({ part("p", shows) }) end)
	text = "after"
	ok, why = pcall(function()
		t:settle()
	end)
	eq(ok, false) assert((why or ""):find("not shown: ", 1, true), why or "")
end

-- Two UIs show the same place, or each its own; only the program says which.
function T.places_shared_or_not()
	--: returns()
	local kept = keeping.new(nil)
	local one = start(boxes(1000, kept, "where").root, kept:get_scoped_state("one"))
	one:wheel(100, 100, 1234)
	local other = start(boxes(1000, kept, "where").root, kept:get_scoped_state("other"), 300, 200)
	eq(top(other), top(one), "it starts where the other is")
	other:wheel(100, 100, 500) one:settle()
	eq(top(one), top(other), "and they go along")
	local second = start(boxes(1000, kept:get_scoped_state("second"), "where").root, kept:get_scoped_state("second"))
	eq(top(second), "b1 0", "a second view starts fresh")
	second:wheel(100, 100, 77) one:settle()
	eq(top(one), top(other)) eq(top(second), "b2 -37")
end

function T.what_is_chosen_shared_or_not()
	--: returns()
	local kept = keeping.new(nil)
	local source = { count_items = function() return 5 end, find_key_at = function(i) return "k" .. i end,
		find_index_of = function(key) return tonumber(key:sub(2)) or 1, true end, get_name = function(key) return key end }
	--: is(source, controls.ItemSource)
	local function ui(in_kept, name)
		--: is(in_kept, keeping.UiState)
		--: is(name, String)
		local choice = in_kept:get_list_selection("songs")
		local list = lists.new({ name = "List", item_source = source, source_queries = in_kept:get_item_query_queue():create_queries_for_source(source), list_selection = choice,
			open_items = function() end })
		local function row(key)
			--: is(key, String)
			--: returns(elements.Element)
			return { discriminator = "drawing", key = "row", draw = box, draw_arguments = { choice:is_key_selected(key) and 1 or 0 },
				width = 0, height = 20, control = list:get_option_control(key) }
		end
		return start(function()
			return { discriminator = "view", key = "v", item_source = source, create_item_element = row, scrolling_layout = arrange.scrolling_list_layout, control = list:get_list_control() }
		end, kept:get_scoped_state(name)), choice
	end
	local one, choice = ui(kept, "one")
	local other = ui(kept, "other")
	local second, its_own = ui(kept:get_scoped_state("second"), "second")
	one:press("option", "k3") other:settle() second:settle()
	other:key("tab") other:key("down", "shift") one:settle()
	eq(choice.selected_count, 2) eq(choice.active_key, "k4") eq(its_own.selected_count, 0) eq(its_own.active_key, nil)
	local saved = keeping.new(kept:create_saved_state())
	eq(saved:get_list_selection("songs").active_key, "k4")
	local focus, by_key = saved:get_scoped_state("one"):get_focus(), saved:get_scoped_state("other"):get_focus()
	eq(focus and focus.path, "/v") eq(focus and focus.is_focused_by_keyboard, false) eq(by_key and by_key.is_focused_by_keyboard, true)
end

-- What a view makes while it is measured must not make those around it forget that they are.
function T.beside_a_view_as_high_as_its_items()
	--: returns()
	local source = { count_items = function() return 2 end, find_key_at = function(i) return ({ "a", "b" })[i] end, find_index_of = function(key) return key == "b" and 2 or 1, true end,
		get_name = function(key) return key end }
	--: is(source, controls.ItemSource)
	local high, told = 20, changes.new()
	local function item()
		--: returns(elements.Element)
		return words("item")
	end
	local bar, inner_bar = bars.new(), bars.new()
	local function grower()
		--: returns(elements.Element)
		told:read("high")
		return { discriminator = "drawing", draw = box, draw_arguments = {}, width = 0, height = high }
	end
	local column = arrange.create_column_layout(0)
	local t = start(function()
		return elements.create_single_element_view({ discriminator = "group", layout_manager = column, children = { elements.create_part("grower", grower, ""),
			{ discriminator = "view", key = "v", item_source = source, create_item_element = item, scrolling_layout = arrange.scrolling_list_layout, scroll_bar_state = inner_bar, should_fit_content = true } } }, arrange.scrolling_list_layout, bar, false)
	end)
	local below = t.ui.hub.by_path["/all/all/v"] or error("no view", 0)
	eq(below.y, 20)
	high = 50
	told:record_change("high")
	t:settle()
	eq(below.y, 50)
end

-- What is below something that gets higher stays where it is in the window, wherever it was scrolled to, and also if all of it is one thing.
function T.what_is_above_a_view_moves_nothing_in_it()
	--: returns()
	local high, told, sheet = 20, changes.new(), looks.create_style_sheet({})
	local function above()
		--: returns(elements.Element)
		told:read("high")
		return { discriminator = "drawing", draw = box, draw_arguments = {}, width = 0, height = high }
	end
	for _, most in ipairs({ 100, 1000 }) do
		high = 20
		local more = 0
		local function item()
			--: returns(elements.Element)
			told:read("item")
			return { discriminator = "drawing", draw = box, draw_arguments = {}, width = 0, height = most + more }
		end
		local source = { count_items = function() return 1 end, find_key_at = function() return "all" end, find_index_of = function() return 1, true end, get_name = function(key) return key end }
		--: is(source, controls.ItemSource)
		local column = arrange.create_column_layout(0, { 0, 1 })
		local t = start(function()
			told:read("all")
			return { discriminator = "group", layout_manager = column, children = { elements.create_part("above", above, ""),
				{ discriminator = "view", key = "v", item_source = source, create_item_element = item, scrolling_layout = arrange.scrolling_list_layout, anchored_style_sheet = sheet } } }
		end)
		local function y_of()
			--: returns(Number)
			local view = t.ui.hub.by_path["/v"]
			local one = view and view.nodes[1]
			return one and one.sy or error("nothing is there", 0)
		end
		local function set(to)
			--: is(to, Number)
			--: returns()
			high = to
			told:record_change("high") told:record_change("all") t:settle()
		end
		eq(y_of(), 20)
		high = 30 told:record_change("high") t:settle()
		eq(y_of(), 30, "only another look of what is above")
		high = 20 told:record_change("high") t:settle()
		eq(y_of(), 20)
		set(50) eq(y_of(), 20, "it grows")
		more = 14 told:record_change("item") t:settle()
		more = 0 told:record_change("item") t:settle()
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
		told:record_change("high") t:settle()
		eq(y_of(), 30, "another size")
	end
end

-- As :hover and :active of a page: what is held down and all around it, even where nothing happens.
-- As a result of a query does, which is asked for when it's read, and may be there at once.
function T.what_grows_in_a_view_after_it_changed_while_it_was_filled()
	--: returns()
	local change, count, is_asked, bar, inner_bar = changes.new(), 0, false, bars.new(), bars.new()
	local source = { count_items = function()
		change:read("")
		if is_asked then
			is_asked, count = false, 1
			change:record_change("")
		end
		return count
	end, find_key_at = function(i) return ("k%d"):format(i) end, find_index_of = function(key) return tonumber(key:sub(2)) or 1, true end, get_name = function(key) return key end }
	--: is(source, controls.ItemSource)
	local function item()
		--: returns(elements.Element)
		return { discriminator = "drawing", width = 0, height = 20, draw = box, draw_arguments = {} }
	end
	local inner = { discriminator = "view", key = "v", item_source = source, create_item_element = item, scrolling_layout = arrange.scrolling_list_layout, scroll_bar_state = inner_bar, should_fit_content = true }
	--: is(inner, elements.Element)
	local t = start(function() return elements.create_single_element_view(column({ column({ inner }) }), arrange.scrolling_list_layout, bar, true) end)
	local function high()
		--: returns(Number)
		local view = t.ui.root.nodes[1] or error("no view", 0)
		return view.h
	end
	eq(high(), 0)
	is_asked = true
	change:record_change("") t:settle()
	eq(count, 1)
	for n = 2, 4 do
		count = n
		change:record_change("") t:settle()
		eq(high(), n * 20, "with " .. n)
	end
end

function T.what_is_held_down()
	--: returns()
	local function felt(key, text)
		--: is(key, String); is(text, String)
		--: returns(elements.Element)
		return { discriminator = "group", key = key, is_hover_tracked = true, layout_manager = COLUMN, children = { words(text) } }
	end
	local t = start(function()
		return { discriminator = "group", key = "all", is_hover_tracked = true, layout_manager = COLUMN, children = { felt("title", "Title"),
			{ discriminator = "group", key = "row", control = { role = "button", name = "Row", press = function() end }, layout_manager = COLUMN, children = { felt("first", "First"), felt("second", "Second") } } } }
	end)
	local state = t.ui.hub.state
	local function so(want, what)
		--: is(want, String)
		--: is(what, String)
		--: returns()
		local out = {}
		--: is(out, List(String))
		for _, name in ipairs({ "/all", "/all/title", "/all/row", "/all/row/first", "/all/row/second" }) do
			out[#out + 1] = (state:is_hovered(name) and "h" or "-") .. (state:is_pressed(name) and "p" or "-")
		end
		eq(table.concat(out, " "), want, what)
	end
	local function middle(path)
		--: is(path, String)
		--: returns(Number, Number)
		local node = t.ui.hub.by_path[path] or error("no " .. path, 0)
		return node.sx + 5, node.sy + node.h / 2
	end
	local function down(path)
		--: is(path, String)
		--: returns()
		local x, y = middle(path)
		t.input:move(x, y)
		t.input:down(x, y, "left", { device = "mouse", shift = false, ctrl = false, time = t.clock.now })
	end
	down("/all/title") so("hp hp -- -- --", "a text that does nothing")
	eq(t.ui.hub.pressed, nil, "nothing happens there")
	t.input:up(middle("/all/title")) so("h- h- -- -- --", "let go")
	down("/all/row/first") so("hp -- hp hp --", "a part of what is pressed")
	eq(t.ui.hub.pressed, "/all/row")
	t.input:cancel() so("h- -- h- h- --", "taken away")
end

return T
