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
local glyph_modules = require("text.glyphs")
local display_lists = require("draw.display_list")
local window_events = require("windows.window_events")
local memories = require("bind.memory")
local data_exchanges = require("windows.data_exchange")
local raster = require("draw.raster")
local region = require("draw.region")
local buffer_strings = require("windows.buffer_strings")
local event_loops = require("windows.event_loop")
local win = require("c.win")
local windows = require("window.window")

--: NativeWindowSystem = { c = win.Library, memory = memories.Memory, event_loop = event_loops.WindowsEventLoop, monitors = window_events.MonitorList, data_exchange = data_exchanges.DataExchange, glyph_images = glyph_modules.GlyphImages, monitor_change_handlers = Map(windows.Window, Function({}, {})), now_ms = Function({}, { Number }), log = Function({ String }, {}) }

local NativeWindow = {}
NativeWindow.__index = NativeWindow

local function round(value)
	--: is(value, Number)
	--: returns(Number)
	return math.floor(value + 0.5)
end

function NativeWindow:refresh_geometry()
	local c, window_info = self.system.c, self.window_info
	if self.is_closed or not c.win_window_about(self.win_window, window_info) then return false end
	self.x, self.y, self.outer_width, self.outer_height, self.scale, self.show_state = window_info:get(0), window_info:get(1), window_info:get(6), window_info:get(7), window_info:get(8), window_info:get(9)
	local width, height = window_info:get(2), window_info:get(3)
	-- One that is minimized has none.
	if self.show_state == 1 or width < 1 or height < 1 or width == self.width and height == self.height then return false end
	self.width, self.height, self.surface, self.is_drawn = width, height, nil, false
	return true
end

function NativeWindow:move_and_resize(x, y, width, height)
	--: is(x, Number); is(y, Number); is(width, Number); is(height, Number)
	--: returns()
	self.system.c.win_window_put(self.win_window, round(x), round(y), math.max(1, round(width)), math.max(1, round(height)))
end

function NativeWindow:can_draw_frame() return not self.is_frame_pending and not self.is_closed end

function NativeWindow:handle_frame_shown() self.is_frame_pending = false end

function NativeWindow:present_frame(display_list, changed_rects)
	--: is(display_list, display_lists.DisplayList); is(changed_rects, List(region.PixelBounds))
	--: returns()
	if self.is_closed then return end
	if self.is_frame_pending then error("a frame can only be shown when ready() is true", 0) end
	local c, surface, width, height = self.system.c, self.surface, self.width, self.height
	local clipped_rects = region.clip_to_size(changed_rects, width, height)
	if not surface then
		surface = raster.create_surface(self.system.memory, width, height)
		self.surface = surface
		clipped_rects = region.clip_to_size({ { 0, 0, width, height } }, width, height)
	end
	partial_redraw.redraw_rectangles(surface, display_list, clipped_rects, self.scale, self.system.glyph_images, self.is_translucent)
	for _, rect in ipairs(clipped_rects) do
		local has_succeeded, error_code = c.win_window_draw(self.win_window, surface.pixels, width, height, rect[1], rect[2], rect[3], rect[4])
		if not has_succeeded then self.system.log("cannot show a picture: " .. buffer_strings(c, self.system.memory).error_message_from_code(error_code)) end
	end
	if c.win_window_present(self.win_window) then self.is_frame_pending = true end
	self.is_drawn, self.displayed_list = true, display_list
end

function NativeWindow:close()
	if self.is_closed then return end
	self.is_closed = true
	self.system.monitors.set_event_handler(self.window_number, nil)
	self.system.c.win_window_close(self.win_window)
end

return function(system, window_flags, owner_window, title)
	--: is(system, NativeWindowSystem); is(window_flags, Number); is(owner_window, Optional(NativeWindow)); is(title, String)
	local c = system.c
	local win_window, error_code = c.win_window_open(window_flags, owner_window and owner_window.win_window, title)
	if not win_window then return nil, "Windows opens no window: " .. buffer_strings(c, system.memory).error_message_from_code(error_code) end
	local self = setmetatable({ system = system, win_window = win_window, window_number = c.win_window_number(win_window), window_info = system.memory.Doubles(c.WIN_WINDOW_ABOUT), x = 0, y = 0, width = 0, height = 0, outer_width = 0, outer_height = 0,
		scale = 1, show_state = 0, surface = nil, displayed_list = nil, is_translucent = bit.band(window_flags, c.WIN_CLEAR) ~= 0, is_drawn = false, is_frame_pending = false, is_closed = false }, NativeWindow)
	--: is(self, NativeWindow)
	--: is(self.displayed_list, Optional(display_lists.DisplayList))
	self:refresh_geometry()
	return self
end
