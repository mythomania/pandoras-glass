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
local images = require("text.glyphs")
local inputs = require("ui.input")
local keeping = require("ui.persistent_state")
local memory = require("bind.memory")
local raster = require("draw.raster")
local tree = require("ui.element_tree")

local M = {}

-- clock: { now }, for programs that need a clock before the trial exists; their now_ms reads it.
--: Clock = { now = Number }
--: Options = {
--:   person = elements.UserPreferences, glyphs = images.M, memory = memory.Memory, kept = keeping.UiState,
--:   root = Function({ String }, { elements.Element }), w = Number, h = Number, scale = Optional(Number), clock = Clock,
--:   came = Optional(Function({}, { Boolean })), opens = Optional(Boolean),
--: }
--: How = { shift = Optional(Boolean), ctrl = Optional(Boolean), alt = Optional(Boolean), touch = Optional(Boolean) }

local Trial = {}
Trial.__index = Trial

function M.new(o)
	--: is(o, Options)
	--: returns(Trial)
	local scale, clock = o.scale or 1, o.clock
	local ui = tree.new({ opens = o.opens, person = o.person, kept = o.kept, root = o.root, w = o.w, h = o.h,
		scale = scale })
	ui:resize(o.w, o.h, scale)
	local copied = { clipboard = "", primary = "" }
	--: is(copied, Map(String, String))
	local input = inputs.new(ui, function() return clock.now end, {
		set = function(which, text) copied[which] = text end,
		get = function(which, fn) fn(copied[which]) end,
	})
	local self = setmetatable({ ui = ui, input = input, clock = clock, copied = copied, came = o.came, glyphs = o.glyphs,
		surface = raster.create_surface(o.memory, math.ceil(o.w * scale), math.ceil(o.h * scale)) }, Trial)
	self:settle()
	return self
end

local function show(self)
	--: is(self, Trial)
	--: returns()
	self.ui.hub.kept:get_timer_queue():run_due_timers(self.clock.now)
	local function draw()
		local list, changed = self.ui:frame()
		if list then partial_redraw.redraw_rectangles(self.surface, list, changed, self.ui.hub.scale, self.glyphs, false) end
	end
	draw()
	self.input:hover()
	draw()
	local wrong = self.ui:take_errors()
	for _, missed in ipairs(self.ui:missed()) do wrong[#wrong + 1] = "not shown: " .. missed end
	if #wrong > 0 then error(table.concat(wrong, "\n"), 0) end
end

function Trial:settle()
	show(self)
	while self.came and self.came() do show(self) end
end

function Trial:point(x, y)
	--: is(x, Number)
	--: is(y, Number)
	--: returns()
	self.input:move(x, y)
	self:settle()
end

function Trial:wait(ms)
	--: is(ms, Number)
	--: returns()
	self.clock.now = self.clock.now + ms
	self:settle()
end

local function search(node, role, name, seen)
	--: is(node, tree.Node)
	--: is(role, String)
	--: is(name, String)
	--: is(seen, List(String))
	--: returns(Optional(tree.Node))
	if node.y == -math.huge then return nil end
	local is = node.el.control
	if is then
		if is.role == role and is.name == name then return node end
		seen[#seen + 1] = is.role .. " " .. (is.name or "")
	end
	for _, child in ipairs(node.nodes) do
		local found = search(child, role, name, seen)
		if found then return found end
	end
	return nil
end

function Trial:find(role, name)
	--: is(role, String)
	--: is(name, String)
	--: returns(Optional(tree.Node))
	return search(self.ui.root, role, name, {})
end

function Trial:need(role, name)
	--: is(role, String)
	--: is(name, String)
	local seen = {}
	--: is(seen, List(String))
	return search(self.ui.root, role, name, seen)
		or error("there is no " .. role .. " " .. name .. " but: " .. table.concat(seen, ", "), 0)
end

function Trial:press_at(x, y, how)
	--: is(x, Number)
	--: is(y, Number)
	--: is(how, Optional(How))
	--: returns()
	local with = { device = how and how.touch and "touch" or "mouse", shift = how and how.shift or false,
		ctrl = how and how.ctrl or false, alt = how and how.alt or false, time = self.clock.now }
	--: is(with, inputs.How)
	self.input:down(x, y, "left", with)
	self:settle()
	self.input:up(x, y)
	self:settle()
end

function Trial:drag(x, y, to_x, to_y)
	--: is(x, Number)
	--: is(y, Number)
	--: is(to_x, Number)
	--: is(to_y, Number)
	--: returns()
	self.clock.now = self.clock.now + 1000
	local how = { device = "mouse", shift = false, ctrl = false, time = self.clock.now }
	--: is(how, inputs.How)
	self.input:down(x, y, "left", how)
	self:settle()
	self.input:move(to_x, to_y)
	self:settle()
	self.input:up(to_x, to_y)
	self:settle()
end

function Trial:press(role, name, how)
	--: is(role, String)
	--: is(name, String)
	--: is(how, Optional(How))
	--: returns()
	local node = self:need(role, name)
	-- Enough time passes that this doesn't count as a double click.
	self.clock.now = self.clock.now + 1000
	self:press_at(node.sx + node.w / 2, node.sy + node.h / 2, how)
end

function Trial:double(role, name)
	--: is(role, String)
	--: is(name, String)
	--: returns()
	local node = self:need(role, name)
	local x, y = node.sx + node.w / 2, node.sy + node.h / 2
	self.clock.now = self.clock.now + 1000
	self:press_at(x, y)
	self:press_at(x, y)
end

local function send(self, key, text, shift, ctrl, alt)
	--: is(self, Trial)
	--: is(key, String)
	--: is(text, Optional(String))
	--: is(shift, Boolean)
	--: is(ctrl, Boolean)
	--: is(alt, Boolean)
	--: returns(Boolean)
	local e = { key_name = key, text = text, is_shift_pressed = shift, is_ctrl_pressed = ctrl, is_alt_pressed = alt, is_super_pressed = false, is_repeat = false, time_ms = self.clock.now }
	--: is(e, controls.Key)
	local took = self.input:key(e)
	self:settle()
	return took
end

-- mods: "ctrl", "alt", "shift", or several of them, such as "ctrl shift"
function Trial:key(key, mods)
	--: is(key, String)
	--: is(mods, Optional(String))
	--: returns(Boolean)
	local held = mods or ""
	local ctrl, shift, alt = held:find("ctrl", 1, true) ~= nil, held:find("shift", 1, true) ~= nil, held:find("alt", 1, true) ~= nil
	local text = key == "space" and " " or #key == 1 and not ctrl and not alt and key or nil
	return send(self, key, text, shift, ctrl, alt)
end

function Trial:type(text)
	--: is(text, String)
	--: returns()
	for c in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
		send(self, c, c, false, false, false)
	end
end

function Trial:wheel(x, y, dy, dx, mods)
	--: is(x, Number)
	--: is(y, Number)
	--: is(dy, Number)
	--: is(dx, Optional(Number))
	--: is(mods, Optional(String))
	--: returns(Boolean)
	local moved = self.input:wheel(x, y, dy, dx, mods == "ctrl")
	self:settle()
	return moved
end

M.Trial = Trial

return M
