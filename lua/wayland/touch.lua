-- Turns the events of a wl_touch into the window's touch events. docs/screens.md, "Fingers, and popups", has the reasons.
local data_exchange = require("window.data_exchange")
local popups = require("wayland.popup")
local surfaces = require("wayland.surface")
local windows = require("window.window")
local wire = require("wayland.wire_format")

local read_u32, read_i32, read_fixed = wire.read_u32, wire.read_i32, wire.read_fixed

--: TouchEvent = OneOf(windows.TouchDownEvent, windows.TouchUpEvent, windows.TouchMoveEvent, windows.TouchCancelEvent)
-- x, y: Logical pixels in its surface.
-- is_reported: Whether its touch_down was emitted.
-- is_released: Whether it has been lifted. The touch_up may not have been emitted yet.
--: TouchPoint = {
--:   id = Number, surface = surfaces.Surface, popup = Optional(popups.Popup), x = Number, y = Number, is_reported = Boolean,
--:   is_released = Boolean,
--: }
--: QueuedTouchEvent = { touch_point = TouchPoint, event = TouchEvent }
-- find_surface: Receives the id of a wl_surface. Returns the surface and its popup, without a popup for the window, or nil if it doesn't
-- belong to the program.
--: TouchHandlerOptions = {
--:   find_surface = Function({ Number }, { Optional(surfaces.Surface), Optional(popups.Popup) }),
--:   get_pressed_modifiers = Function({}, { data_exchange.PressedModifiers }), emit = Function({ TouchEvent }, {}),
--: }
--: is_data_type(TouchHandlerOptions)

local TouchHandler = {}
TouchHandler.__index = TouchHandler

-- The milliseconds of wl_touch wrap around after 2^32. Those of the window's events don't.
function TouchHandler:unwrap_time(time_ms)
	--: is(time_ms, Number)
	--: returns(Number)
	local last = self.last_time_ms
	local unwrapped = last and last + (time_ms - last + 2 ^ 31) % 2 ^ 32 - 2 ^ 31 or time_ms
	self.last_time_ms = unwrapped
	return unwrapped
end

local function is_on_closed_popup(touch_point)
	--: is(touch_point, TouchPoint)
	--: returns(Boolean)
	return touch_point.popup ~= nil and touch_point.popup.is_popup_closed
end

-- Events are queued until the end of their frame.
function TouchHandler:queue_event(touch_point, event)
	--: is(touch_point, TouchPoint); is(event, TouchEvent)
	--: returns()
	local queued = { touch_point = touch_point, event = event } --: is(queued, QueuedTouchEvent)
	self.queued_events[#self.queued_events + 1] = queued
end

function TouchHandler:emit_queued_events()
	--: returns()
	local queued_events = self.queued_events
	self.queued_events = {}
	for _, queued in ipairs(queued_events) do
		local touch_point = queued.touch_point
		if not is_on_closed_popup(touch_point) then self.options.emit(queued.event) end
		touch_point.is_reported = true
		if touch_point.is_released then self.touch_points[touch_point.id] = nil end
	end
end

-- Returns whether a finger is on the window or an open popup.
function TouchHandler:has_touching_finger()
	--: returns(Boolean)
	for _, touch_point in pairs(self.touch_points) do
		if not touch_point.is_released and not is_on_closed_popup(touch_point) then return true end
	end
	return false
end

-- Ends all touches with touch_cancel events.
function TouchHandler:cancel()
	--: returns()
	self.queued_events = {}
	local ids = {} --: is(ids, List(Number))
	for id in pairs(self.touch_points) do ids[#ids + 1] = id end
	table.sort(ids)
	for _, id in ipairs(ids) do
		local touch_point = self.touch_points[id]
		if touch_point and touch_point.is_reported and not is_on_closed_popup(touch_point) then
			local event = { discriminator = "touch_cancel", id = id, popup = touch_point.popup } --: is(event, windows.TouchCancelEvent)
			self.options.emit(event)
		end
	end
	self.touch_points = {}
end

function TouchHandler:handle_touch_event(opcode, payload)
	--: is(opcode, Number); is(payload, String)
	--: returns()
	if opcode == 0 then -- down
		local id, time_ms = read_i32(payload, 12), self:unwrap_time(read_u32(payload, 4))
		-- The id of a lifted finger can be reused within the same frame.
		if self.touch_points[id] then
			self:emit_queued_events()
			self.touch_points[id] = nil
		end
		local surface, popup = self.options.find_surface(read_u32(payload, 8))
		if not surface then return end
		local touch_point = { id = id, surface = surface, popup = popup, x = read_fixed(payload, 16), y = read_fixed(payload, 20),
			is_reported = false, is_released = false }
		--: is(touch_point, TouchPoint)
		self.touch_points[id] = touch_point
		local pressed = self.options.get_pressed_modifiers()
		self:queue_event(touch_point, { discriminator = "touch_down", id = id, x = touch_point.x * surface.scale,
			y = touch_point.y * surface.scale, time_ms = time_ms, is_shift_pressed = pressed.is_shift_pressed,
			is_ctrl_pressed = pressed.is_ctrl_pressed, is_alt_pressed = pressed.is_alt_pressed, is_super_pressed = pressed.is_super_pressed,
			popup = popup })
	elseif opcode == 1 then -- up
		local time_ms, touch_point = self:unwrap_time(read_u32(payload, 4)), self.touch_points[read_i32(payload, 8)]
		if not touch_point then return end
		touch_point.is_released = true
		local scale, pressed = touch_point.surface.scale, self.options.get_pressed_modifiers()
		self:queue_event(touch_point, { discriminator = "touch_up", id = touch_point.id, x = touch_point.x * scale, y = touch_point.y * scale,
			time_ms = time_ms, is_shift_pressed = pressed.is_shift_pressed, is_ctrl_pressed = pressed.is_ctrl_pressed,
			is_alt_pressed = pressed.is_alt_pressed, is_super_pressed = pressed.is_super_pressed, popup = touch_point.popup })
		-- Some compositors send no frame after the last finger was lifted.
		if not self:has_touching_finger() then self:emit_queued_events() end
	elseif opcode == 2 then -- motion
		local time_ms, touch_point = self:unwrap_time(read_u32(payload, 0)), self.touch_points[read_i32(payload, 4)]
		if not touch_point then return end
		touch_point.x, touch_point.y = read_fixed(payload, 8), read_fixed(payload, 12)
		local scale = touch_point.surface.scale
		self:queue_event(touch_point, { discriminator = "touch_move", id = touch_point.id, x = touch_point.x * scale,
			y = touch_point.y * scale, time_ms = time_ms, popup = touch_point.popup })
	elseif opcode == 3 then -- frame
		self:emit_queued_events()
	elseif opcode == 4 then -- cancel
		self:cancel()
	end
end

return function(options)
	--: is(options, TouchHandlerOptions)
	--: returns(TouchHandler)
	local self = setmetatable({ options = options, touch_points = {}, queued_events = {}, last_time_ms = nil }, TouchHandler)
	--: is(self.touch_points, Map(Number, TouchPoint)); is(self.queued_events, List(QueuedTouchEvent)); is(self.last_time_ms, Optional(Number))
	return self
end
