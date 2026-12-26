-- Lets the compositor blur what is behind a translucent window, through ext-background-effect-v1 (wayland-protocols, staging) or KWin's older org_kde_kwin_blur (plasma-wayland-protocols).
--
--   blur.new({ conn, compositor, told }) -> a Blur, or nil if the compositor doesn't support it. told(can): called when the support changes. The compositor may still not blur anything, such as Hyprland if blur is disabled
--     in its settings
--   blur:set(surface, parts, but) -> whether this is a change: blurs what is behind these parts of the surface, except for the rectangle `but`, from its next commit on. parts nil: no blur
--   blur:another() -> a Blur for another surface of the same connection
--   blur:leave(): the surface is about to be destroyed, and there can be another one
local connection = require("wayland.connection")
local popups = require("window.popup")
local wire = require("wayland.wire")

local u32, read_u32 = wire.u32, wire.read_u32
local ceil, floor, min, sqrt = math.ceil, math.floor, math.min, math.sqrt

local M = {}

local EXT, KDE = "ext_background_effect_manager_v1", "org_kde_kwin_blur_manager"

--: Options = { conn = connection.Connection, compositor = Number, told = Function({ Boolean }, {}) }
--: local Part = popups.Part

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

function Blur:another()
	return setmetatable({ conn = self.conn, compositor = self.compositor, manager = self.manager, is_kde = self.is_kde, effect = nil, last = nil, can = self.can }, Blur)
end
--: is_function(Blur.another, { Blur }, { Blur })

-- Regions consist of rectangles, so rounded corners need one per row of pixels.
local function region_of(self, parts, but)
	--: is(self, Blur)
	--: is(parts, List(Part)); is(but, Optional(popups.Rect))
	local conn = self.conn
	local region = conn:new_id()
	conn:send(self.compositor, 1, u32(region)) -- create_region
	local function add(x, y, wide, high) if wide > 0 and high > 0 then conn:send(region, 1, u32(x) .. u32(y) .. u32(wide) .. u32(high)) end end
	--: is_function(add, { Number, Number, Number, Number }, {})
	for _, one in ipairs(parts) do
		local x, y = ceil(one.x), ceil(one.y)
		local w, h = floor(one.x + one.w) - x, floor(one.y + one.h) - y
		local rows = floor(min(one.round, w / 2, h / 2))
		for i = 0, rows - 1 do
			local off = rows - i - 0.5
			local in_by = ceil(rows - sqrt(rows * rows - off * off))
			add(x + in_by, y + i, w - 2 * in_by, 1)
			add(x + in_by, y + h - 1 - i, w - 2 * in_by, 1)
		end
		add(x, y + rows, w, h - 2 * rows)
	end
	if but then conn:send(region, 2, u32(floor(but.x)) .. u32(floor(but.y)) .. u32(ceil(but.w)) .. u32(ceil(but.h))) end -- subtract
	return region
end
--: is_function(region_of, { Blur, List(Part), Optional(popups.Rect) }, { Number })

function Blur:set(surface, parts, but)
	--: is(surface, Number); is(parts, Optional(List(Part))); is(but, Optional(popups.Rect))
	local conn, now = self.conn, ""
	for _, one in ipairs(parts or {}) do now = now .. ("%g %g %g %g %g "):format(one.x, one.y, one.w, one.h, one.round) end
	if parts and but then now = now .. ("but %g %g %g %g"):format(but.x, but.y, but.w, but.h) end
	if now == self.last then return false end
	self.last = now
	if not parts and self.is_kde then
		local before = self.effect
		if not before then return false end
		conn:send(self.manager, 1, u32(surface)) -- unset
		conn:destroy(before, 2)
		self.effect = nil
		return true
	end
	-- An empty region is different from none: without one, Hyprland blurs the window according to its settings.
	local effect = self.effect
	if not effect then
		effect = conn:new_id()
		conn:send(self.manager, self.is_kde and 0 or 1, u32(effect) .. u32(surface)) -- create, get_background_effect
		conn:adopt(effect, function() end)
		self.effect = effect
	end
	local region = region_of(self, parts or {}, but)
	conn:send(effect, 1, u32(region)) -- set_region, set_blur_region
	if self.is_kde then conn:send(effect, 0) end -- commit
	conn:destroy(region, 0)
	return true
end
--: is_function(Blur.set, { Blur, Number, Optional(List(Part)), Optional(popups.Rect) }, { Boolean })

function Blur:leave()
	local effect = self.effect
	if effect then self.conn:destroy(effect, self.is_kde and 2 or 0) end
	self.effect, self.last = nil, nil
end

M.Blur = Blur

return M
