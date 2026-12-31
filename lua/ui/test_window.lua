-- Runs a UI without a window, for tests of programs. Tests use it like a user would, by the positions and names
-- of elements. After each step it checks that the UI shows what it should (tree's missed) and that no errors
-- occurred, and raises an error otherwise, so tests don't have to do that.
--
--   trial.new(options) -> trial. After each call, everything it triggered has been processed.
--   trial:press(role, name, how), trial:double(role, name): presses the center of the element with this role and name
--   trial:press_at(x, y, how), trial:key(key, mods), trial:type(text), trial:wheel(x, y, dy, dx, mods)
--   trial:drag(x, y, to_x, to_y): with the mouse, in a single move
--   trial:find(role, name) -> node, or nil; trial:need(role, name) -> node, or an error that lists the existing elements
--   trial:point(x, y): moves the mouse there; trial:wait(ms)
--   trial:settle(): has to be called after changes that weren't made through the trial
--   options.opens: whether it behaves like an opening window (tree's opens); in a browser, nothing gets the initial focus
--   options.came() -> whether something arrived from outside: called after each step, until it returns false
--   trial.clock.now: the time (ms), which only advances through the trial. trial.clipboard, trial.primary: what was copied
local controls = require("ui.control")
local partial_redraw = require("draw.partial_redraw")
local elements = require("ui.elements")
local glyphs = require("text.glyphs")
local input_handlers = require("ui.input")
local persistent_state = require("ui.persistent_state")
local memory = require("bind.memory")
local raster_painter = require("draw.raster")
local element_tree = require("ui.element_tree")

local M = {}

-- clock: { now }, for programs that need a clock before the trial exists; their now_ms reads it.
--: TestClock = { now_ms = Number }
--: TestWindowOptions = {
--:   person = elements.UserPreferences, glyphs = glyphs.M, memory = memory.Memory, ui_state = persistent_state.UiState,
--:   create_root_element = Function({ String }, { elements.Element }), width = Number, height = Number, scale = Optional(Number), clock = TestClock,
--:   process_external_input = Optional(Function({}, { Boolean })), should_focus_first_element = Optional(Boolean),
--: }
--: PressModifiers = { is_shift_pressed = Optional(Boolean), is_ctrl_pressed = Optional(Boolean), is_alt_pressed = Optional(Boolean), is_touch = Optional(Boolean) }

local TestWindow = {}
TestWindow.__index = TestWindow

function M.new(options)
	--: is(options, TestWindowOptions)
	--: returns(TestWindow)
	local scale, clock = options.scale or 1, options.clock
	local ui = element_tree.new({ should_focus_first_element = options.should_focus_first_element, person = options.person, ui_state = options.ui_state, create_root_element = options.create_root_element, width = options.width, height = options.height,
		scale = scale })
	ui:resize(options.width, options.height, scale)
	local copied = { clipboard = "", primary = "" }
	--: is(copied, Map(String, String))
	local input = input_handlers.new(ui, function() return clock.now_ms end, {
		set_text = function(which, text) copied[which] = text end,
		read_text = function(which, fn) fn(copied[which]) end,
	})
	local self = setmetatable({ ui = ui, input = input, clock = clock, copied = copied, came = options.process_external_input, glyphs = options.glyphs,
		surface = raster_painter.create_surface(options.memory, math.ceil(options.width * scale), math.ceil(options.height * scale)) }, TestWindow)
	self:process_pending_changes()
	return self
end

local function show(self)
	--: is(self, TestWindow)
	--: returns()
	self.ui.tree_state.ui_state:get_timer_queue():run_due_timers(self.clock.now_ms)
	local function draw()
		local list, changed = self.ui:create_frame()
		if list then partial_redraw.redraw_rectangles(self.surface, list, changed, self.ui.tree_state.scale, self.glyphs, false) end
	end
	draw()
	self.input:update_hover()
	draw()
	local wrong = self.ui:take_errors()
	for _, missed in ipairs(self.ui:list_missed_changes()) do wrong[#wrong + 1] = "not shown: " .. missed end
	if #wrong > 0 then error(table.concat(wrong, "\n"), 0) end
end

function TestWindow:process_pending_changes()
	--: returns()
	show(self)
	while self.came and self.came() do show(self) end
end

function TestWindow:move_pointer(x, y)
	--: is(x, Number)
	--: is(y, Number)
	--: returns()
	self.input:move_pointer(x, y)
	self:process_pending_changes()
end

function TestWindow:advance_time(ms)
	--: is(ms, Number)
	--: returns()
	self.clock.now_ms = self.clock.now_ms + ms
	self:process_pending_changes()
end

local function search(node, role, name, seen)
	--: is(node, element_tree.Node)
	--: is(role, String)
	--: is(name, String)
	--: is(seen, List(String))
	--: returns(Optional(element_tree.Node))
	if node.y == -math.huge then return nil end
	local is = node.element.control
	if is then
		if is.role == role and is.name == name then return node end
		seen[#seen + 1] = is.role .. " " .. (is.name or "")
	end
	for _, child in ipairs(node.children) do
		local found = search(child, role, name, seen)
		if found then return found end
	end
	return nil
end

function TestWindow:find_node(role, name)
	--: is(role, String)
	--: is(name, String)
	--: returns(Optional(element_tree.Node))
	return search(self.ui.root, role, name, {})
end

function TestWindow:get_node(role, name)
	--: is(role, String)
	--: is(name, String)
	--: returns(element_tree.Node)
	local seen = {}
	--: is(seen, List(String))
	return search(self.ui.root, role, name, seen)
		or error("there is no " .. role .. " " .. name .. " but: " .. table.concat(seen, ", "), 0)
end

function TestWindow:press_at(x, y, modifiers)
	--: is(x, Number)
	--: is(y, Number)
	--: is(modifiers, Optional(PressModifiers))
	--: returns()
	local with = { device = modifiers and modifiers.is_touch and "touch" or "mouse", is_shift_pressed = modifiers and modifiers.is_shift_pressed or false,
		is_ctrl_pressed = modifiers and modifiers.is_ctrl_pressed or false, is_alt_pressed = modifiers and modifiers.is_alt_pressed or false, time_ms = self.clock.now_ms }
	--: is(with, input_handlers.PointerModifiers)
	self.input:press_button(x, y, "left", with)
	self:process_pending_changes()
	self.input:release_button(x, y)
	self:process_pending_changes()
end

function TestWindow:drag(x, y, to_x, to_y)
	--: is(x, Number)
	--: is(y, Number)
	--: is(to_x, Number)
	--: is(to_y, Number)
	--: returns()
	self.clock.now_ms = self.clock.now_ms + 1000
	local how = { device = "mouse", is_shift_pressed = false, is_ctrl_pressed = false, time_ms = self.clock.now_ms }
	--: is(how, input_handlers.PointerModifiers)
	self.input:press_button(x, y, "left", how)
	self:process_pending_changes()
	self.input:move_pointer(to_x, to_y)
	self:process_pending_changes()
	self.input:release_button(to_x, to_y)
	self:process_pending_changes()
end

function TestWindow:press_element(role, name, modifiers)
	--: is(role, String)
	--: is(name, String)
	--: is(modifiers, Optional(PressModifiers))
	--: returns()
	local node = self:get_node(role, name)
	-- Enough time passes that this doesn't count as a double click.
	self.clock.now_ms = self.clock.now_ms + 1000
	self:press_at(node.drawn_x + node.width / 2, node.drawn_y + node.height / 2, modifiers)
end

function TestWindow:double_press_element(role, name)
	--: is(role, String)
	--: is(name, String)
	--: returns()
	local node = self:get_node(role, name)
	local x, y = node.drawn_x + node.width / 2, node.drawn_y + node.height / 2
	self.clock.now_ms = self.clock.now_ms + 1000
	self:press_at(x, y)
	self:press_at(x, y)
end

local function send(self, key, text, shift, ctrl, alt)
	--: is(self, TestWindow)
	--: is(key, String)
	--: is(text, Optional(String))
	--: is(shift, Boolean)
	--: is(ctrl, Boolean)
	--: is(alt, Boolean)
	--: returns(Boolean)
	local e = { key_name = key, text = text, is_shift_pressed = shift, is_ctrl_pressed = ctrl, is_alt_pressed = alt, is_super_pressed = false, is_repeat = false, time_ms = self.clock.now_ms }
	--: is(e, controls.Key)
	local took = self.input:press_key(e)
	self:process_pending_changes()
	return took
end

-- mods: "ctrl", "alt", "shift", or several of them, such as "ctrl shift"
function TestWindow:press_key(key, modifier_names)
	--: is(key, String)
	--: is(modifier_names, Optional(String))
	--: returns(Boolean)
	local held = modifier_names or ""
	local ctrl, shift, alt = held:find("ctrl", 1, true) ~= nil, held:find("shift", 1, true) ~= nil, held:find("alt", 1, true) ~= nil
	local text = key == "space" and " " or #key == 1 and not ctrl and not alt and key or nil
	return send(self, key, text, shift, ctrl, alt)
end

function TestWindow:type_text(text)
	--: is(text, String)
	--: returns()
	for c in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
		send(self, c, c, false, false, false)
	end
end

function TestWindow:scroll_wheel(x, y, dy, dx, modifier_names)
	--: is(x, Number)
	--: is(y, Number)
	--: is(dy, Number)
	--: is(dx, Optional(Number))
	--: is(modifier_names, Optional(String))
	--: returns(Boolean)
	local moved = self.input:scroll_wheel(x, y, dy, dx, modifier_names == "ctrl")
	self:process_pending_changes()
	return moved
end

M.TestWindow = TestWindow

return M
