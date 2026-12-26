-- What is behind a window, blurred by the compositor where one can see through it: by ext-background-effect-v1 (wayland-protocols, staging) or, as KWin had it before, by org_kde_kwin_blur
-- (plasma-wayland-protocols).
--
--   blur.new({ conn, compositor, told }) -> a Blur, or nil if the compositor has none. told(can): whether it can, whenever that is another one. It can say so and still not blur: Hyprland does if
--     its settings say that nothing is blurred
--   blur:set(surface, w, h, round) -> whether that is another one than before: from its next commit on, that part of the surface, with round corners; logical pixels. w nil: nothing of it
--   blur:leave(): the surface goes, and another one can come
local connection = require("wayland.connection")
local wire = require("wayland.wire")

local u32, read_u32 = wire.u32, wire.read_u32
local ceil, floor, min, sqrt = math.ceil, math.floor, math.min, math.sqrt

local M = {}

local EXT, KDE = "ext_background_effect_manager_v1", "org_kde_kwin_blur_manager"

--: Options = { conn = connection.Connection, compositor = Number, told = Function({ Boolean }, {}) }
--: Blur = { conn = connection.Connection, compositor = Number, manager = Number, is_kde = Boolean, effect = Optional(Number), can = Boolean, last = Optional(String), set = Method({ Number, Optional(Number), Number, Number }, { Boolean }), leave = Method({}, {}) }

local Blur = {}
Blur.__index = Blur

function M.new(o)
	--: is(o, Options)
	local conn = o.conn
	local ext, kde = conn:global(EXT), conn:global(KDE)
	local global = ext or kde
	if not global then return nil end
	local self = setmetatable({ conn = conn, compositor = o.compositor, manager = (conn:bind(global, 1)), is_kde = ext == nil, effect = nil, last = nil, can = ext == nil }, Blur)
	if ext then
		conn:adopt(self.manager, function(opcode, m)
			--: is(m, String)
			if opcode ~= 0 then return end -- capabilities
			local can = read_u32(m, 0) % 2 == 1
			if can == self.can then return end
			self.can = can
			o.told(can)
		end)
	end
	return self
end
--: is_function(M.new, { Options }, { Optional(Blur) })

-- A region is made of rectangles, so round corners are a row for each pixel.
local function region_of(self, w, h, round)
	--: is(self, Blur)
	--: is(w, Number); is(h, Number); is(round, Number)
	local conn = self.conn
	local region = conn:new_id()
	conn:send(self.compositor, 1, u32(region)) -- create_region
	local rows = floor(min(round, w / 2, h / 2))
	local function add(x, y, wide, high) if wide > 0 and high > 0 then conn:send(region, 1, u32(x) .. u32(y) .. u32(wide) .. u32(high)) end end
	--: is_function(add, { Number, Number, Number, Number }, {})
	for i = 0, rows - 1 do
		local off = rows - i - 0.5
		local in_by = ceil(rows - sqrt(rows * rows - off * off))
		add(in_by, i, w - 2 * in_by, 1)
		add(in_by, h - 1 - i, w - 2 * in_by, 1)
	end
	add(0, rows, w, h - 2 * rows)
	return region
end
--: is_function(region_of, { Blur, Number, Number, Number }, { Number })

function Blur:set(surface, w, h, round)
	--: is(surface, Number)
	--: is(w, Optional(Number)); is(h, Number); is(round, Number)
	local conn, now = self.conn, w and ("%g %g %g"):format(w, h, round) or ""
	if now == self.last then return false end
	self.last = now
	if not w and self.is_kde then
		local before = self.effect
		if not before then return false end
		conn:send(self.manager, 1, u32(surface)) -- unset
		conn:destroy(before, 2)
		self.effect = nil
		return true
	end
	-- One that asks for nothing to be blurred isn't the same as one that doesn't ask: Hyprland blurs those as its settings say.
	local effect = self.effect
	if not effect then
		effect = conn:new_id()
		conn:send(self.manager, self.is_kde and 0 or 1, u32(effect) .. u32(surface)) -- create, get_background_effect
		conn:adopt(effect, function() end)
		self.effect = effect
	end
	local region = region_of(self, floor(w or 0), floor(h), round)
	conn:send(effect, 1, u32(region)) -- set_region, set_blur_region
	if self.is_kde then conn:send(effect, 0) end -- commit
	conn:destroy(region, 0)
	return true
end
--: is_function(Blur.set, { Blur, Number, Optional(Number), Number, Number }, { Boolean })

function Blur:leave()
	local effect = self.effect
	if effect then self.conn:destroy(effect, self.is_kde and 2 or 0) end
	self.effect, self.last = nil, nil
end

return M
