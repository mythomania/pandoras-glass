-- One window of Windows with a picture in it, as windows.window and windows.popup both are: how large it is, what was drawn, and when the next can be.
--
--   pane(sys, looks, above, title) -> pane, or nil and why. sys: a System, with all windows of the program, and what each does when screens or bars change; looks: of win.h's WIN_FRAMED and so on, added up; above: a pane that it lies over, or nil
--   pane.window, pane.number: the win_window and its number. pane.x, pane.y, pane.w, pane.h: its place on the screen; pane.scale, pane.state: as win_window_about has them. They are
--     what they were at the last pane:look()
--   pane:put(x, y, w, h). pane:look() -> whether it has another size than before
--   pane:ready(), pane:show(list, changed), as window.window has them. pane:framed(): the screen can take the next one
--   pane.shown: the list that it showed last, or nil
--   pane:close()
local bit = require("bit")
local partial_redraw = require("draw.partial_redraw")
local images = require("text.glyphs")
local lists = require("draw.display_list")
local desks = require("windows.window_events")
local memories = require("bind.memory")
local passings = require("windows.data_exchange")
local raster = require("draw.raster")
local region = require("draw.region")
local texts_of = require("windows.buffer_strings")
local turns_of = require("windows.event_loop")
local win = require("c.win")
local windows = require("window.window")

--: System = { c = win.Library, memory = memories.Memory, turns = turns_of.M, desk = desks.Desk, passing = passings.M, glyphs = images.GlyphImages, windows = Map(windows.Window, Function({}, {})), now_ms = Function({}, { Number }), log = Function({ String }, {}) }

local Pane = {}
Pane.__index = Pane

local function whole(n)
	--: is(n, Number)
	--: returns(Number)
	return math.floor(n + 0.5)
end

function Pane:look()
	local c, about = self.sys.c, self.about
	if self.is_closed or not c.win_window_about(self.window, about) then return false end
	self.x, self.y, self.outer_w, self.outer_h, self.scale, self.state = about:get(0), about:get(1), about:get(6), about:get(7), about:get(8), about:get(9)
	local w, h = about:get(2), about:get(3)
	-- One that is minimized has none.
	if self.state == 1 or w < 1 or h < 1 or w == self.w and h == self.h then return false end
	self.w, self.h, self.surface, self.is_drawn = w, h, nil, false
	return true
end

function Pane:put(x, y, w, h)
	--: is(x, Number); is(y, Number); is(w, Number); is(h, Number)
	--: returns()
	self.sys.c.win_window_put(self.window, whole(x), whole(y), math.max(1, whole(w)), math.max(1, whole(h)))
end

function Pane:ready() return not self.is_pending and not self.is_closed end

function Pane:framed() self.is_pending = false end

function Pane:show(list, changed)
	--: is(list, lists.DisplayList); is(changed, List(region.PixelBounds))
	--: returns()
	if self.is_closed then return end
	if self.is_pending then error("a frame can only be shown when ready() is true", 0) end
	local c, surface, w, h = self.sys.c, self.surface, self.w, self.h
	local rects = region.clip_to_size(changed, w, h)
	if not surface then
		surface = raster.create_surface(self.sys.memory, w, h)
		self.surface = surface
		rects = region.clip_to_size({ { 0, 0, w, h } }, w, h)
	end
	partial_redraw.redraw_rectangles(surface, list, rects, self.scale, self.sys.glyphs, self.is_translucent)
	for _, r in ipairs(rects) do
		local ok, code = c.win_window_draw(self.window, surface.pixels, w, h, r[1], r[2], r[3], r[4])
		if not ok then self.sys.log("cannot show a picture: " .. texts_of(c, self.sys.memory).why(code)) end
	end
	if c.win_window_present(self.window) then self.is_pending = true end
	self.is_drawn, self.shown = true, list
end

function Pane:close()
	if self.is_closed then return end
	self.is_closed = true
	self.sys.desk.own(self.number, nil)
	self.sys.c.win_window_close(self.window)
end

return function(sys, looks, above, title)
	--: is(sys, System); is(looks, Number); is(above, Optional(Pane)); is(title, String)
	local c = sys.c
	local window, code = c.win_window_open(looks, above and above.window, title)
	if not window then return nil, "Windows opens no window: " .. texts_of(c, sys.memory).why(code) end
	local self = setmetatable({ sys = sys, window = window, number = c.win_window_number(window), about = sys.memory.Doubles(c.WIN_WINDOW_ABOUT), x = 0, y = 0, w = 0, h = 0, outer_w = 0, outer_h = 0,
		scale = 1, state = 0, surface = nil, shown = nil, is_translucent = bit.band(looks, c.WIN_CLEAR) ~= 0, is_drawn = false, is_pending = false, is_closed = false }, Pane)
	--: is(self, Pane)
	--: is(self.shown, Optional(lists.DisplayList))
	self:look()
	return self
end
