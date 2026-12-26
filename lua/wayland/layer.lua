-- A surface that is pinned to the screen, by wlr-layer-shell (zwlr_layer_shell_v1, https://wayland.app/protocols/wlr-layer-shell-unstable-v1). The compositors of wlroots, KWin, Hyprland, niri and
-- COSMIC have it, and Mutter doesn't.
--
--   layer.problem(global, where) -> why a window can't be there, or nil. global: that of layer.INTERFACE, nil if there is none
--   layer.new({ conn, manager, version, surface, name, output }, pinned, w, h, heard) -> layer
--     manager: the bound global, at version. surface, output: their ids; output: nil for the one in use. name: what kind of thing it is, by which people have rules in their compositor
--     w, h: how large it should be, in logical pixels, where the edges don't say it. heard(w, h): with each configure; nothing is shown before the first. heard(nil, nil): it's over
--   layer:change(pinned, w, h) -> whether it can without a new surface; with the next commit, which is the caller's. The screen has to be the same
--   layer:adopt(popup): an xdg_popup without a parent belongs to it
--   layer:close(): before the surface is destroyed
local connection = require("wayland.connection")
local places = require("window.places")
local wire = require("wayland.wire")

local ceil, max = math.ceil, math.max
local u32, read_u32 = wire.u32, wire.read_u32

local M = {}

M.INTERFACE = "zwlr_layer_shell_v1"

--: Place = { conn = connection.Connection, manager = Number, version = Number, surface = Number, name = String, output = Optional(Number) }
--: Heard = Function({ Optional(Number), Optional(Number) }, {})

local LEVELS = { ["behind all"] = 0, ["behind windows"] = 1, ["above windows"] = 2, ["above all"] = 3 } --: is(LEVELS, Map(String, Number))
local KEYBOARDS = { never = 0, all = 1, ["when clicked"] = 2 } --: is(KEYBOARDS, Map(String, Number))
-- Since when there is keyboard interactivity on demand, and since when the level can change.
local ON_DEMAND, LEVEL_CHANGES = 4, 2

local Layer = {}
Layer.__index = Layer

function M.problem(global, where)
	--: is(global, Optional(wire.Global))
	--: is(where, places.Where)
	if where.is == "ordinary" then return nil end
	if not global then return "this desktop has no way to pin something to the screen" end
	if where.keyboard == "when clicked" and global.version < ON_DEMAND then return "this desktop gives something that is pinned the keyboard never or all the time, and not when it's clicked" end
	return places.problem(where)
end
--: is_function(M.problem, { Optional(wire.Global), places.Where }, { Optional(String) })

-- Tells all but the level, which is different at the beginning.
local function tell(self, where, w, h)
	--: is(self, Layer)
	--: is(where, places.Pinned)
	--: is(w, Number); is(h, Number)
	local conn, id, edges, gaps, room = self.place.conn, self.id, where.edges, where.gaps, where.room
	-- 0: as long as there is room, which is only allowed between two edges.
	local wide = edges.left and edges.right and 0 or max(1, ceil(w))
	local high = edges.top and edges.bottom and 0 or max(1, ceil(h))
	local zone = 0
	if room.is == "ignores" then zone = -1
	elseif room.is == "keeps free" then
		local edge = places.kept_edge(where)
		zone = ceil(room.size or (edge == "top" or edge == "bottom") and high or wide)
	else zone = 0 end
	self.w, self.h = wide, high
	conn:send(id, 0, u32(wide) .. u32(high)) -- set_size
	conn:send(id, 1, u32((edges.top and 1 or 0) + (edges.bottom and 2 or 0) + (edges.left and 4 or 0) + (edges.right and 8 or 0))) -- set_anchor
	conn:send(id, 2, u32(zone)) -- set_exclusive_zone
	conn:send(id, 3, gaps and u32(ceil(gaps.top)) .. u32(ceil(gaps.right)) .. u32(ceil(gaps.bottom)) .. u32(ceil(gaps.left)) or u32(0):rep(4)) -- set_margin
	conn:send(id, 4, u32(KEYBOARDS[where.keyboard] ?? 0)) -- set_keyboard_interactivity
end

function M.new(place, where, w, h, heard)
	--: is(place, Place)
	--: is(where, places.Pinned)
	--: is(w, Number); is(h, Number)
	--: is(heard, Heard)
	local conn = place.conn
	local id = conn:new_id()
	conn:send(place.manager, 0, u32(id) .. u32(place.surface) .. u32(place.output or 0) .. u32(LEVELS[where.level] ?? 2) .. wire.string(place.name)) -- get_layer_surface
	local self = setmetatable({ place = place, id = id, level = where.level, w = w, h = h }, Layer)
	--: is(self.level, String)
	conn:adopt(id, function(opcode, m)
		if opcode == 0 then
			conn:send(id, 6, m:sub(1, 4)) -- ack_configure
			local wide, high = read_u32(m, 4), read_u32(m, 8)
			heard(wide > 0 and wide or max(1, self.w), high > 0 and high or max(1, self.h))
		elseif opcode == 1 then heard(nil, nil) end
	end)
	tell(self, where, w, h)
	return self
end
--: is_function(M.new, { Place, places.Pinned, Number, Number, Heard }, { Layer })

function Layer:change(where, w, h)
	--: is(where, places.Pinned)
	--: is(w, Number); is(h, Number)
	if where.level ~= self.level then
		if self.place.version < LEVEL_CHANGES then return false end
		self.level = where.level
		self.place.conn:send(self.id, 8, u32(LEVELS[where.level] ?? 2)) -- set_layer
	end
	tell(self, where, w, h)
	return true
end

function Layer:adopt(popup)
	--: is(popup, Number)
	self.place.conn:send(self.id, 5, u32(popup)) -- get_popup
end

function Layer:close() self.place.conn:destroy(self.id, 7) end

M.Layer = Layer

return M
