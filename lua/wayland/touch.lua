-- Touches (wl_touch). docs/screens.md, "Fingers, and popups", has the reasons.
--
--   touch(find, modifiers, emit) -> touch
--     find(surface) -> the wayland.surface of a wl_surface, and its popup, or nil for the window; nothing if it doesn't belong to the program
--     modifiers() -> shift, ctrl, alt, super
--     emit(event): receives the window's touch events
--   touch:event(opcode, payload): an event of the wl_touch
--   touch:cancel(): ends all current touches
--   touch:are_down(): whether a finger is on the window or a popup
local popups = require("wayland.popup")
local surfaces = require("wayland.surface")
local windows = require("window.window")
local wire = require("wayland.wire_format")

local read_u32, read_i32, read_fixed = wire.read_u32, wire.read_i32, wire.read_fixed

--: local Surface = surfaces.Surface
--: local Popup = popups.Popup
--: local Down = windows.TouchDownEvent
--: local Up = windows.TouchUpEvent
--: local Move = windows.TouchMoveEvent
--: local Cancel = windows.TouchCancelEvent
--: Event = OneOf(Down, Up, Move, Cancel)
-- x, y: logical pixels in its surface; told: whether its touch_down was emitted;
-- up: whether it has been lifted, which may not have been emitted yet.
--: Finger = { id = Number, surface = Surface, popup = Optional(Popup), x = Number, y = Number, told = Boolean, up = Boolean }
--: Waiting = { finger = Finger, event = Event }

local Touch = {}
Touch.__index = Touch

-- wl_touch's milliseconds wrap around after 2^32; these don't.
function Touch:at(time)
	local last = self.last
	self.last = last and last + (time - last + 2 ^ 31) % 2 ^ 32 - 2 ^ 31 or time
	return self.last
end

local function gone(finger)
	--: is(finger, Finger)
	--: returns(Boolean)
	return finger.popup ~= nil and finger.popup.is_popup_closed
end

function Touch:wait(finger, event)
	--: is(finger, Finger)
	--: is(event, Event)
	--: returns()
	local waiting = { finger = finger, event = event }
	--: is(waiting, Waiting)
	self.waiting[#self.waiting + 1] = waiting
end

-- Emits the events of one frame.
function Touch:frame()
	local waiting = self.waiting
	self.waiting = {}
	for _, w in ipairs(waiting) do
		local finger = w.finger
		if not gone(finger) then self.emit(w.event) end
		finger.told = true
		if finger.up then self.fingers[finger.id] = nil end
	end
end

function Touch:are_down()
	for _, finger in pairs(self.fingers) do
		if not finger.up and not gone(finger) then return true end
	end
	return false
end

function Touch:cancel()
	self.waiting = {}
	local ids = {}
	for id in pairs(self.fingers) do ids[#ids + 1] = id end
	table.sort(ids)
	for _, id in ipairs(ids) do
		local finger = self.fingers[id]
		if finger and finger.told and not gone(finger) then
			local event = { discriminator = "touch_cancel", id = id, popup = finger.popup }
			--: is(event, Cancel)
			self.emit(event)
		end
	end
	self.fingers = {}
end

function Touch:event(opcode, m)
	if opcode == 0 then -- down
		local id, time = read_i32(m, 12), self:at(read_u32(m, 4))
		-- The id of a lifted finger can be reused within the same frame.
		if self.fingers[id] then
			self:frame()
			self.fingers[id] = nil
		end
		local surface, popup = self.find(read_u32(m, 8))
		if not surface then return end
		local finger = { id = id, surface = surface, popup = popup, x = read_fixed(m, 16), y = read_fixed(m, 20), told = false,
			up = false }
		--: is(finger, Finger)
		self.fingers[id] = finger
		local shift, ctrl, alt, super = self.modifiers()
		self:wait(finger, { discriminator = "touch_down", id = id, x = finger.x * surface.scale, y = finger.y * surface.scale,
			time_ms = time, is_shift_pressed = shift, is_ctrl_pressed = ctrl, is_alt_pressed = alt, is_super_pressed = super, popup = popup })
	elseif opcode == 1 then -- up
		local time, finger = self:at(read_u32(m, 4)), self.fingers[read_i32(m, 8)]
		if not finger then return end
		finger.up = true
		local scale = finger.surface.scale
		local shift, ctrl, alt, super = self.modifiers()
		self:wait(finger, { discriminator = "touch_up", id = finger.id, x = finger.x * scale, y = finger.y * scale, time_ms = time,
			is_shift_pressed = shift, is_ctrl_pressed = ctrl, is_alt_pressed = alt, is_super_pressed = super, popup = finger.popup })
		-- Some compositors send no frame after the last finger was lifted.
		for _, other in pairs(self.fingers) do
			if not other.up and not gone(other) then return end
		end
		self:frame()
	elseif opcode == 2 then -- motion
		local time, finger = self:at(read_u32(m, 0)), self.fingers[read_i32(m, 4)]
		if not finger then return end
		finger.x, finger.y = read_fixed(m, 8), read_fixed(m, 12)
		local scale = finger.surface.scale
		self:wait(finger, { discriminator = "touch_move", id = finger.id, x = finger.x * scale, y = finger.y * scale, time_ms = time,
			popup = finger.popup })
	elseif opcode == 3 then
		self:frame()
	elseif opcode == 4 then
		self:cancel()
	end
end

return function(find, modifiers, emit)
	--: is(find, Function({ Number }, { Optional(Surface), Optional(Popup) }))
	--: is(modifiers, Function({}, { Boolean, Boolean, Boolean, Boolean }))
	--: is(emit, Function({ Event }, {}))
	local fingers, waiting = {}, {}
	--: is(fingers, Map(Number, Finger))
	--: is(waiting, List(Waiting))
	return setmetatable({ find = find, modifiers = modifiers, emit = emit, fingers = fingers, waiting = waiting, last = nil },
		Touch)
end
