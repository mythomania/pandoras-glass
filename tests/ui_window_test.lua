-- A UI in a window (ui.window), on the tests' own compositor, which draws no title bar.
local arrange = require("ui.arrange")
local behaviors = require("ui.behaviors")
local elements = require("ui.elements")
local images = require("text.glyphs")
local keeping = require("ui.kept")
local layouts = require("text.layout")
local persons = require("ui.person")
local shows = require("ui.window")
local windows = require("window.window")
local wire = require("window.wire")

--: Request = { payload = String }
--: Compositor = { waiting = Optional(Function({ Number }, { Boolean })), now = Number, surface = Number, open = Method({ Size }, { windows.Window }), event = Method({ Number, Number, String }, {}), id = Method({ String }, { Number }), find = Method({ String, Number }, { Optional(Request) }), frame = Method({}, {}), release = Method({}, {}) }
--: Size = { width = Number, height = Number }
--: Globals = { globals = Map(String, Number) }
--: Support = { style = Function({ Number }, { layouts.Wanted }), glyphs = Function({}, { images.M }), compositor = { new = Function({ Globals }, { Compositor }) } }
local support = ... or error("tests/run.lua runs this", 0)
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
	local function press(x, y)
		--: is(x, Number)
		--: is(y, Number)
		point(x, y)
		for down = 1, 0, -1 do
			comp:event(comp:id("wl_pointer"), 3, u32(42) .. u32(0) .. u32(0x110) .. u32(down))
			comp:event(comp:id("wl_pointer"), 5, "")
		end
	end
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
	local system = { now_ms = function() return comp.now end, glyphs = support.glyphs(),
		open_window = function() return comp:open({ width = 300, height = 200 }), nil end }
	--: is(system, shows.System)
	local shown, closed = shows.new(system), 0
	local ok = shown:open({ title = "Test", person = persons.new(support.style(16).fonts, 1, false), kept = keeping.new(nil),
		root = function() return button end, frame = frame, paused = function() paused = paused + 1 end,
		closed = function() closed = closed + 1 end, log = function(message) error(message, 0) end })
	shown:run()
	assert(ok and pressed == 1 and paused == 0 and closed == 1 and at == #steps)
end

return T
