-- Pins a toplevel to the screen through its tag (xdg-toplevel-tag, https://wayland.app/protocols/xdg-toplevel-tag-v1), for GNOME, where the extension in data/gnome/pinning@pdog reads it.
--
--   tagged.BUS_NAME: this name is owned on the session bus while the extension runs
--   tagged.new({ conn, manager, toplevel }, pinned, w, h) -> tagged: call it before the first commit of the surface. Its size is configured as for any toplevel. manager: the bound global of tagged.INTERFACE
--   tagged:change(pinned, w, h): the screen can't be changed
local connection = require("wayland.connection")
local json = require("web.json")
local places = require("window.window_role")
local wire = require("wayland.wire_format")

local ceil, max = math.ceil, math.max
local u32 = wire.u32

local M = {}

M.INTERFACE = "xdg_toplevel_tag_manager_v1"
M.BUS_NAME = "pdog.Pinning"

--: On = { conn = connection.Connection, manager = Number, toplevel = Number }

local NO_GAPS = { top = 0, right = 0, bottom = 0, left = 0 } --: is(NO_GAPS, places.EdgeGaps)

local function text_of(where, w, h)
	--: is(where, places.PinnedWindow)
	--: is(w, Number); is(h, Number)
	--: returns(String)
	local e, g, room, screen = where.edges, where.gaps or NO_GAPS, where.reserved_space_mode, where.screen
	local size = room.discriminator == "keeps free" and room.reserved_size or nil
	return ('pinned {"level":"%s","edges":{"top":%s,"right":%s,"bottom":%s,"left":%s},"gaps":{"top":%d,"right":%d,"bottom":%d,"left":%d},"width":%d,"height":%d,"room":{"is":"%s"%s},"keyboard":"%s"%s}'):format(
		where.level, tostring(e.top), tostring(e.right), tostring(e.bottom), tostring(e.left), ceil(g.top), ceil(g.right), ceil(g.bottom), ceil(g.left), max(1, ceil(w)), max(1, ceil(h)),
		room.discriminator, size and (',"size":%d'):format(ceil(size)) or "", where.keyboard_focus_mode, screen and ',"screen":' .. json.serialize_text(screen) or "")
end

local Tagged = {}
Tagged.__index = Tagged

function M.new(on, where, w, h)
	--: is(on, On)
	--: is(where, places.PinnedWindow)
	--: is(w, Number); is(h, Number)
	--: returns(Tagged)
	local self = setmetatable({ on = on }, Tagged)
	self:change(where, w, h)
	return self
end

function Tagged:change(where, w, h)
	--: is(where, places.PinnedWindow)
	--: is(w, Number); is(h, Number)
	--: returns()
	local on = self.on
	on.conn:send(on.manager, 1, u32(on.toplevel) .. wire.string(text_of(where, w, h))) -- set_toplevel_tag
end

M.Tagged = Tagged

return M
