-- Fingers on a touchscreen (wl_touch). docs/screens.md, "Fingers, and popups",
-- has the reasons.
--
--   touch(find, modifiers, emit) -> touch
--     find(surface) -> the window.surface of a wl_surface and its popup, nil for
--       the window; or nothing if it is none of the program's
--     modifiers() -> shift, ctrl, alt, super
--     emit(event): takes the window's touch events
--   touch:event(opcode, payload): of the wl_touch
--   touch:cancel(): no more events come for the fingers there are
local popups = require("window.popup")
local surfaces = require("window.surface")
local wire = require("window.wire")

local read_u32, read_i32, read_fixed = wire.read_u32, wire.read_i32, wire.read_fixed

--: local Surface = surfaces.Surface
--: local Popup = popups.Popup
--: Down = { type = "touch_down", id = Number, x = Number, y = Number, time = Number, shift = Boolean, ctrl = Boolean, alt = Boolean, super = Boolean, popup = Optional(Popup) }
--: Up = { type = "touch_up", id = Number, x = Number, y = Number, time = Number, shift = Boolean, ctrl = Boolean, alt = Boolean, super = Boolean, popup = Optional(Popup) }
--: Move = { type = "touch_move", id = Number, x = Number, y = Number, time = Number, popup = Optional(Popup) }
--: Cancel = { type = "touch_cancel", id = Number, popup = Optional(Popup) }
--: Event = OneOf(Down, Up, Move, Cancel)
-- x, y: logical pixels of its surface; told: whether its touch_down was emitted;
-- up: whether it is gone, which may not have been emitted yet.
--: Finger = { id = Number, surface = Surface, popup = Optional(Popup), x = Number, y = Number, told = Boolean, up = Boolean }
--: Waiting = { finger = Finger, event = Event }

local Touch = {}
Touch.__index = Touch

-- wl_touch's milliseconds go around after 2^32; these don't.
function Touch:at(time)
	local last = self.last
	self.last = last and last + (time - last + 2 ^ 31) % 2 ^ 32 - 2 ^ 31 or time
	return self.last
end

local function gone(finger)
	--: is(finger, Finger)
	return finger.popup ~= nil and finger.popup.closed
end

function Touch:wait(finger, event)
	--: is(finger, Finger)
	--: is(event, Event)
	local waiting = { finger = finger, event = event }
	--: is(waiting, Waiting)
	self.waiting[#self.waiting + 1] = waiting
end

-- Emits what belongs together.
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

function Touch:cancel()
	self.waiting = {}
	local ids = {}
	for id in pairs(self.fingers) do ids[#ids + 1] = id end
	table.sort(ids)
	for _, id in ipairs(ids) do
		local finger = self.fingers[id]
		if finger and finger.told and not gone(finger) then
			local event = { type = "touch_cancel", id = id, popup = finger.popup }
			--: is(event, Cancel)
			self.emit(event)
		end
	end
	self.fingers = {}
end

function Touch:event(opcode, m)
	if opcode == 0 then -- down
		local id, time = read_i32(m, 12), self:at(read_u32(m, 4))
		-- The number of a finger that went may be used again within the group.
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
		self:wait(finger, { type = "touch_down", id = id, x = finger.x * surface.scale, y = finger.y * surface.scale,
			time = time, shift = shift, ctrl = ctrl, alt = alt, super = super, popup = popup })
	elseif opcode == 1 then -- up
		local time, finger = self:at(read_u32(m, 4)), self.fingers[read_i32(m, 8)]
		if not finger then return end
		finger.up = true
		local scale = finger.surface.scale
		local shift, ctrl, alt, super = self.modifiers()
		self:wait(finger, { type = "touch_up", id = finger.id, x = finger.x * scale, y = finger.y * scale, time = time,
			shift = shift, ctrl = ctrl, alt = alt, super = super, popup = finger.popup })
		-- After the last, some compositors send no frame.
		for _, other in pairs(self.fingers) do
			if not other.up and not gone(other) then return end
		end
		self:frame()
	elseif opcode == 2 then -- motion
		local time, finger = self:at(read_u32(m, 0)), self.fingers[read_i32(m, 4)]
		if not finger then return end
		finger.x, finger.y = read_fixed(m, 8), read_fixed(m, 12)
		local scale = finger.surface.scale
		self:wait(finger, { type = "touch_move", id = finger.id, x = finger.x * scale, y = finger.y * scale, time = time,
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
