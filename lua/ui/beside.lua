-- Controls that belong to what a window shows, but stand beside it, as something at its edge can be had better there, and nothing of it is covered. Where there is no room, as at the edge of the
-- screen, they lie on the edge instead. They come when the pointer is over the thing or somebody asks for them, and stay while it is on the way to them or on them (WCAG 1.4.13).
--
--   beside.new({ controls, open, told }) -> beside. controls(): which there are now
--     open(control, pointer) -> a ui.near for it, or nil
--     told(what, key, x, y): of the pointer on a control: "enter" and "leave"; and on one that is `raw`: "press", then "drag" once it has moved a little and "move" from then on, and at the end "drop", or "click" if it hasn't moved
--   Control: key. side: "top", "right", "bottom", "left", or a corner such as "top_right". at: the box in the window that `side` is meant of, instead of all of it (logical pixels). make: what it is. is_kept: it stays wherever the pointer is
--   beside:over(is_over): whether the pointer is over the thing. beside:hide(): until it comes in again. beside:call(): shows them without a pointer
--   beside:event(e) -> whether it was for one of them. beside:moved(): the window has another size. beside:near(key)
--   beside:run(): opens and closes what is due. show(), is_drawn(), next_ms(), close(): of all of them
local elements = require("ui.elements")
local nears = require("ui.near")
local windows = require("window.window")

local M = {}

local abs, max, min = math.abs, math.max, math.min

-- Until they come and go (ms), so that a pointer that only crosses the window calls none, and that one gets to them. How far the pointer moves until it drags (logical pixels).
local COME_MS, GO_MS, SLOP = 180, 500, 4

--: Box = { x = Number, y = Number, w = Number, h = Number }
--: Control = { key = String, side = String, at = Optional(Box), make = Function({ String }, { elements.Element }), raw = Boolean, is_kept = Boolean }
--: Told = Function({ String, String, Number, Number }, {})
--: Open = Function({ Control, nears.Pointer }, { Optional(nears.Near) })
--: Options = { controls = Function({}, { List(Control) }), open = Open, told = Told, now_ms = Function({}, { Number }) }
--: One = { near = nears.Near, side = String }
--: Pressed = { key = String, x = Number, y = Number, is_dragged = Boolean }

local Beside = {}
Beside.__index = Beside

function M.new(o)
	--: is(o, Options)
	local self = setmetatable({ o = o, all = {}, is_over = false, on = nil, since = 0, is_called = false, is_hidden = false, pressed = nil, are_shown = false }, Beside)
	--: is(self.all, Map(String, One)); is(self.on, Optional(String)); is(self.since, Number); is(self.pressed, Optional(Pressed))
	return self
end

local function wants(self) return not self.is_hidden and (self.is_over or self.on ~= nil or self.is_called or self.pressed ~= nil) end
--: is_function(wants, { Beside }, { Boolean })

function Beside:over(is_over)
	--: is(is_over, Boolean)
	if self.is_over == is_over then return end
	self.is_over, self.since = is_over, self.o.now_ms()
	if is_over then self.is_hidden = false end
end

function Beside:hide() self.is_hidden, self.is_called, self.are_shown = true, false, false end

function Beside:call() self.is_hidden, self.is_called, self.are_shown = false, true, true end

function Beside:near(key)
	--: is(key, String)
	local one = self.all[key]
	return one and one.near or nil
end
--: is_function(Beside.near, { Beside, String }, { Optional(nears.Near) })

local function pointer_of(self, key)
	--: is(self, Beside)
	--: is(key, String)
	return function(what, x, y, e)
		--: is(e, windows.Event)
		local pressed = self.pressed
		if what == "enter" or what == "leave" then
			if what == "enter" then self.on, self.since = key, self.o.now_ms()
			elseif self.on == key then self.on, self.since = nil, self.o.now_ms() end
			self.o.told(what, key, x, y)
		end
		local is_raw = false
		for _, one in ipairs(self.o.controls()) do if one.key == key then is_raw = one.raw end end
		if not is_raw then return false end
		if what == "press" and e.type == "pointer_button" and e.button == 1 then
			local new = { key = key, x = x, y = y, is_dragged = false } --: is(new, Pressed)
			self.pressed = new
			self.o.told("press", key, x, y)
			return true
		elseif what == "press" then return true
		elseif what == "move" and pressed then
			if not pressed.is_dragged then
				if max(abs(x - pressed.x), abs(y - pressed.y)) < SLOP then return true end
				pressed.is_dragged = true
				self.o.told("drag", pressed.key, pressed.x, pressed.y)
			end
			-- Whoever was told may have given it to the system.
			if self.pressed then self.o.told("move", pressed.key, x, y) end
			return true
		elseif what == "release" and pressed then
			self.pressed = nil
			self.o.told(pressed.is_dragged and "drop" or "click", pressed.key, x, y)
			return true
		end
		return false
	end
end
--: is_function(pointer_of, { Beside, String }, { nears.Pointer })

-- The system has the pointer from here on.
function Beside:let_go() self.pressed, self.on = nil, nil end

function Beside:event(e)
	--: is(e, windows.Event)
	for _, one in pairs(self.all) do
		if one.near:event(e) then return true end
	end
	return false
end

function Beside:moved()
	for _, one in pairs(self.all) do one.near:close() end
	self.all = {}
end

function Beside:run()
	local wanted, waited = wants(self), self.o.now_ms() - self.since
	if wanted ~= self.are_shown and waited >= (wanted and COME_MS or GO_MS) then self.are_shown = wanted end
	local still = {} --: is(still, Set(String))
	for _, control in ipairs(self.o.controls()) do
		if self.are_shown or control.is_kept then
			still[control.key] = true
			local there = self.all[control.key]
			if there and (there.side ~= control.side or there.near.gone) then
				there.near:close()
				there = nil
			end
			if not there then
				local near = self.o.open(control, pointer_of(self, control.key))
				if near then
					local one = { near = near, side = control.side } --: is(one, One)
					self.all[control.key] = one
				end
			end
		end
	end
	for key, one in pairs(self.all) do
		if not still[key] then
			one.near:close()
			self.all[key] = nil
			if self.on == key then self.on = nil end
		end
	end
end

function Beside:show()
	self:run()
	for _, one in pairs(self.all) do one.near:show() end
end

function Beside:is_drawn()
	for _, one in pairs(self.all) do if not one.near:is_drawn() then return false end end
	return true
end

function Beside:next_ms()
	local least = nil --: is(least, Optional(Number))
	local wanted = wants(self)
	if wanted ~= self.are_shown then least = max(0, self.since + (wanted and COME_MS or GO_MS) - self.o.now_ms()) end
	for _, one in pairs(self.all) do
		local other = one.near:next_ms()
		if other then least = min(least or other, other) end
	end
	return least
end
--: is_function(Beside.next_ms, { Beside }, { Optional(Number) })

function Beside:close() self:moved() end

M.Beside = Beside

return M
