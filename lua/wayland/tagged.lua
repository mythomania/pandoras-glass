-- A toplevel that is pinned to the screen by the tag it has (xdg-toplevel-tag, https://wayland.app/protocols/xdg-toplevel-tag-v1): for GNOME, where the extension in data/gnome/pinning@everything reads it.
--
--   tagged.BUS_NAME: somebody has that name on the session bus as long as the extension runs
--   tagged.new({ conn, manager, toplevel }, pinned, w, h) -> tagged: before the first commit of the surface; its size comes as with any toplevel. manager: the bound global of tagged.INTERFACE
--   tagged:change(pinned, w, h): the screen has to be the same
local connection = require("wayland.connection")
local json = require("web.json")
local places = require("window.places")
local wire = require("wayland.wire")

local ceil, max = math.ceil, math.max
local u32 = wire.u32

local M = {}

M.INTERFACE = "xdg_toplevel_tag_manager_v1"
M.BUS_NAME = "everything.Pinning"

--: On = { conn = connection.Connection, manager = Number, toplevel = Number }

local NO_GAPS = { top = 0, right = 0, bottom = 0, left = 0 } --: is(NO_GAPS, places.Gaps)

local function text_of(where, w, h)
	--: is(where, places.Pinned)
	--: is(w, Number); is(h, Number)
	local e, g, room, screen = where.edges, where.gaps or NO_GAPS, where.room, where.screen
	local size = room.is == "keeps free" and room.size or nil
	return ('pinned {"level":"%s","edges":{"top":%s,"right":%s,"bottom":%s,"left":%s},"gaps":{"top":%d,"right":%d,"bottom":%d,"left":%d},"width":%d,"height":%d,"room":{"is":"%s"%s},"keyboard":"%s"%s}'):format(
		where.level, tostring(e.top), tostring(e.right), tostring(e.bottom), tostring(e.left), ceil(g.top), ceil(g.right), ceil(g.bottom), ceil(g.left), max(1, ceil(w)), max(1, ceil(h)),
		room.is, size and (',"size":%d'):format(ceil(size)) or "", where.keyboard, screen and ',"screen":' .. json.text(screen) or "")
end

local Tagged = {}
Tagged.__index = Tagged

function M.new(on, where, w, h)
	--: is(on, On)
	--: is(where, places.Pinned)
	--: is(w, Number); is(h, Number)
	local self = setmetatable({ on = on }, Tagged)
	self:change(where, w, h)
	return self
end
--: is_function(M.new, { On, places.Pinned, Number, Number }, { Tagged })

function Tagged:change(where, w, h)
	--: is(where, places.Pinned)
	--: is(w, Number); is(h, Number)
	local on = self.on
	on.conn:send(on.manager, 1, u32(on.toplevel) .. wire.string(text_of(where, w, h))) -- set_toplevel_tag
end

M.Tagged = Tagged

return M
