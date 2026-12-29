-- A UI in a window (ui.window), on the tests' own compositor, which draws no title bar.
local arrange = require("ui.arrange")
local behaviors = require("ui.behaviors")
local elements = require("ui.elements")
local images = require("text.glyphs")
local keeping = require("ui.kept")
local keyboards = require("input.keyboard")
local layouts = require("text.layout")
local paints = require("draw.paint")
local persons = require("ui.person")
local memory = require("bind.memory")
local plane_page = require("everything_tests.page.plane")
local planes = require("ui.plane")
local shown = require("ui.shown")
local shows = require("ui.window")
local trials = require("ui.trial")
local windows = require("window.window")
local wire = require("wayland.wire")

--: Request = { payload = String }
--: Compositor = { waiting = Optional(Function({ Number }, { Boolean })), now = Number, surface = Number, open = Method({ Size }, { windows.Window }), event = Method({ Number, Number, String, Optional(List(String)) }, {}), id = Method({ String }, { Number }), find = Method({ String, Number }, { Optional(Request) }), frame = Method({}, {}), release = Method({}, {}) }
--: Size = { width = Number, height = Number, read_keymap = Optional(Function({ String }, { Optional(keyboards.Kb), Optional(String) })) }
--: Globals = { globals = Map(String, Number) }
--: Support = { style = Function({ Number }, { layouts.Wanted }), glyphs = Function({}, { images.M }), memory = memory.Memory, compositor = { new = Function({ Globals }, { Compositor }) } }
local support = ... or error("lua/everything_tests/run.lua runs this", 0)
--: is(support, Support)

local u32 = wire.u32

local function box(list, w, h) list:fill(0, 0, w, h, 0xff336699) end
--: is(box, elements.Draw)

local T = {}

local function plain(list, w, h) list:fill(0, 0, w, h, 0xffdddddd) end
--: is(plain, elements.Draw)

-- 34 px high, with a button at its end.
local down, across = arrange.column(0, { 0, 1 }), arrange.row(0, { 1 })
local function frame(program, close)
	return { kind = "group", arrange = down, children = {
		{ kind = "group", arrange = across, is = { role = "title bar" }, children = {
			{ kind = "drawing", draw = plain, args = {}, w = 0, h = 34 },
			{ kind = "drawing", key = "close", draw = box, args = {}, w = 34, h = 34,
				is = behaviors.button({ name = "Close", press = close, stays = true }) },
		} },
		program,
	} }
end
--: is_function(frame, { elements.Element, Function({}, {}) }, { elements.Element })

function T.a_title_bar_where_the_compositor_draws_none()
	local comp = support.compositor.new({ globals = { wl_seat = 8 } })
	local pressed, paused = 0, 0
	local button = { kind = "drawing", key = "b", draw = box, args = {}, w = 0, h = 0,
		is = behaviors.button({ name = "Go", press = function() pressed = pressed + 1 end }) }
	--: is(button, elements.Element)
	local function point(x, y)
		--: is(x, Number)
		--: is(y, Number)
		comp:event(comp:id("wl_pointer"), 2, u32(0) .. u32(x * 256) .. u32(y * 256))
		comp:event(comp:id("wl_pointer"), 5, "")
	end
	--: is_function(point, { Number, Number }, {})
	local function press(x, y)
		--: is(x, Number)
		--: is(y, Number)
		point(x, y)
		for down = 1, 0, -1 do
			comp:event(comp:id("wl_pointer"), 3, u32(42) .. u32(0) .. u32(0x110) .. u32(down))
			comp:event(comp:id("wl_pointer"), 5, "")
		end
	end
	--: is_function(press, { Number, Number }, {})
	local steps = {
		function() comp:event(comp:id("wl_seat"), 0, u32(1)) end,
		function() comp:event(comp:id("wl_pointer"), 0, u32(7) .. u32(comp.surface) .. u32(0) .. u32(0)) end,
		function() press(100, 100) end,
		function()
			assert(pressed == 1, "the program's button")
			press(40, 15)
		end,
		function()
			assert(comp:find("xdg_toplevel", 5), "moved by its title bar")
			press(299, 199)
		end,
		function()
			assert(comp:find("xdg_toplevel", 6), "resized by its corner")
			press(275, 15)
		end,
	}
	--: is(steps, List(Function({}, {})))
	local at = 0
	comp.waiting = function()
		comp:frame()
		comp:release()
		at = at + 1
		local step = steps[at] or error("the window is still open", 0)
		step()
		return true
	end
	--: is_function(comp.waiting, {}, { Boolean })
	local system = { now_ms = function() return comp.now end,
		open_window = function() return comp:open({ width = 300, height = 200 }), nil end }
	--: is(system, shows.System)
	local shown, closed = shows.new(system), 0
	local ok = shown:open({ title = "Test", person = persons.new(support.style(16).fonts, 1, false), kept = keeping.new(nil),
		root = function() return button end, frame = frame, paused = function() paused = paused + 1 end,
		closed = function() closed = closed + 1 end, log = function(message) error(message, 0) end })
	shown:run()
	assert(ok and pressed == 1 and paused == 0 and closed == 1 and at == #steps)
end
--: is_function(T.a_title_bar_where_the_compositor_draws_none, {}, {})

local KEYMAP = [=[
xkb_keymap {
	xkb_keycodes { <SHIFT> = 50; <CTRL> = 37; };
	xkb_types { type "ONE_LEVEL" { modifiers = none; level_name[1] = "Any"; }; };
	xkb_compat { };
	xkb_symbols {
		key <SHIFT> { type = "ONE_LEVEL", [ Shift_L ] };
		key <CTRL> { type = "ONE_LEVEL", [ Control_L ] };
		modifier_map Shift { <SHIFT> };
		modifier_map Control { <CTRL> };
	};
};
]=]

function T.a_wheel_with_ctrl_and_shift()
	local comp = support.compositor.new({ globals = { wl_seat = 8 } })
	local kept, picture = keeping.new(nil), { px = support.memory.UInt32s(1), w = 1, h = 1 }
	--: is(picture, paints.Image)
	local plane = kept:plane("map")
	local model = { area = function() return "" end, give = function() end, list = plane_page.list(kept), plane = plane, turned = function() return 0 end, turn = function() end, w = 1200, h = 1800 }
	--: is(model, plane_page.Model)
	local function wheel(axis, steps)
		--: is(axis, Number)
		--: is(steps, Number)
		comp:event(comp:id("wl_pointer"), 9, u32(axis) .. u32(steps * 120))
		comp:event(comp:id("wl_pointer"), 4, u32(0) .. u32(axis) .. u32(steps * 15 * 256))
		comp:event(comp:id("wl_pointer"), 5, "")
	end
	--: is_function(wheel, { Number, Number }, {})
	local function hold(mask)
		--: is(mask, Number)
		comp:event(comp:id("wl_keyboard"), 4, u32(5) .. u32(mask) .. u32(0) .. u32(0) .. u32(0))
	end
	--: is_function(hold, { Number }, {})
	local before, place = 0, kept:place("/map/all")
	local function x() return place:out().x or 0 end
	--: is_function(x, {}, { Number })
	local function y() return place:out().offset end
	--: is_function(y, {}, { Number })
	local was_x, was_y = 0, 0
	local steps = {
		function() comp:event(comp:id("wl_seat"), 0, u32(3)) end,
		function()
			comp:event(comp:id("wl_keyboard"), 0, u32(1) .. u32(#KEYMAP + 1), { KEYMAP .. "\0" })
			comp:event(comp:id("wl_keyboard"), 1, u32(3) .. u32(comp.surface) .. u32(0))
			comp:event(comp:id("wl_pointer"), 0, u32(7) .. u32(comp.surface) .. u32(150 * 256) .. u32(750 * 256))
			comp:event(comp:id("wl_pointer"), 5, "")
		end,
		function()
			before = plane:shows()
			hold(4)
			for _ = 1, 6 do wheel(0, -1) end
		end,
		function()
			assert(plane:shows() > 2 * before, "ctrl makes it larger")
			was_x, was_y = x(), y()
			hold(1)
			wheel(0, 1)
		end,
		function()
			assert(x() < was_x and y() == was_y, "shift goes to the side")
			was_x = x()
			hold(0)
			wheel(0, 1)
		end,
		function()
			assert(x() == was_x and y() < was_y, "down")
			wheel(1, -1)
		end,
		function()
			assert(x() > was_x, "a wheel for that")
			comp:event(comp:id("xdg_toplevel"), 1, "")
		end,
	}
	--: is(steps, List(Function({}, {})))
	local at = 0
	comp.waiting = function()
		-- As long as something is still to be drawn.
		comp.now = comp.now + 1000
		comp:frame()
		comp:release()
		at = at + 1
		local step = steps[at] or error("the window is still open", 0)
		step()
		return true
	end
	--: is_function(comp.waiting, {}, { Boolean })
	local person = persons.new(support.style(16).fonts, 1, false)
	local system = { now_ms = function() return comp.now end, open_window = function()
		return comp:open({ width = 300, height = 800, read_keymap = function(text) return keyboards.from_text(text, function() return nil end) end }), nil
	end }
	--: is(system, shows.System)
	local all = shows.new(system)
	all:open({ title = "Test", person = person, kept = kept, frame = frame, paused = function() end, closed = function() end, log = function(message) error(message, 0) end,
		root = shown.new({ person = person, kept = kept, page = function() return plane_page.page(model) end, pictures = function() return picture end }) })
	all:run()
	assert(at == #steps)
end
--: is_function(T.a_wheel_with_ctrl_and_shift, {}, {})

-- In a window somebody has the focus from the start: who asks for it, else who had it the last time, else the first of what the page is about.
function T.who_has_the_focus_when_a_window_opens()
	local function focus(prepare, opens)
		--: is(prepare, Function({ keeping.Kept, planes.Plane }, {}))
		--: is(opens, Boolean)
		local kept = keeping.new(nil)
		local plane, list, clock = kept:plane("map"), plane_page.list(kept), { now = 0 }
		--: is(clock, trials.Clock)
		local model = { area = function() return "" end, give = function() end, list = list, plane = plane, turned = function() return 0 end, turn = function() end, w = 1200, h = 1800 }
		--: is(model, plane_page.Model)
		prepare(kept, plane)
		local picture = { px = support.memory.UInt32s(1), w = 1, h = 1 }
		--: is(picture, paints.Image)
		local person = persons.new(support.style(16).fonts, 1, false)
		local t = trials.new({ person = person, glyphs = support.glyphs(), memory = support.memory, kept = kept, w = 700, h = 700, clock = clock, opens = opens,
			root = shown.new({ person = person, kept = kept, page = function() return plane_page.page(model) end, pictures = function() return picture end }) })
		return t.ui.hub.focus or "nobody"
	end
	--: is_function(focus, { Function({ keeping.Kept, planes.Plane }, {}), Boolean }, { String })
	local function nothing() end
	--: is_function(nothing, {}, {})
	assert(focus(nothing, true) == "/map/all", focus(nothing, true))
	assert(focus(nothing, false) == "nobody", "a browser gives it to nobody")
	local function before(kept)
		--: is(kept, keeping.Kept)
		kept:set_focus("/actions/whole", false)
	end
	--: is_function(before, { keeping.Kept }, {})
	assert(focus(before, true) == "/actions/whole", "as it was")
	local function asks(kept, plane)
		--: is(kept, keeping.Kept)
		--: is(plane, planes.Plane)
		before(kept)
		plane:ask()
	end
	--: is_function(asks, { keeping.Kept, planes.Plane }, {})
	assert(focus(asks, true) == "/map/all", "who asks")
end
--: is_function(T.who_has_the_focus_when_a_window_opens, {}, {})

return T
