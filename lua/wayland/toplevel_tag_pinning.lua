-- Pins a toplevel to the screen through its tag (https://wayland.app/protocols/xdg-toplevel-tag-v1), for GNOME, where the extension in
-- data/gnome/pinning@pdog reads it.
local connections = require("wayland.connection")
local json = require("web.json")
local window_roles = require("window.window_role")
local wire = require("wayland.wire_format")

local ceil, max = math.ceil, math.max
local u32 = wire.u32

local M = {}

M.INTERFACE = "xdg_toplevel_tag_manager_v1"
-- The extension owns this name on the session bus while it runs.
M.BUS_NAME = "pdog.Pinning"

local NO_GAPS = { top = 0, right = 0, bottom = 0, left = 0 } --: is(NO_GAPS, window_roles.EdgeGaps)

-- The tag is a format that the extension parses.
local function format_tag(window_role, width, height)
	--: is(window_role, window_roles.PinnedWindow); is(width, Number); is(height, Number)
	--: returns(String)
	local edges, gaps, screen_name = window_role.edges, window_role.gaps or NO_GAPS, window_role.screen
	local reserved_space = window_role.reserved_space_mode
	local reserved_size = reserved_space.discriminator == "keeps free" and reserved_space.reserved_size or nil
	return ('pinned {"level":"%s","edges":{"top":%s,"right":%s,"bottom":%s,"left":%s},'):format(window_role.level, tostring(edges.top),
			tostring(edges.right), tostring(edges.bottom), tostring(edges.left))
		.. ('"gaps":{"top":%d,"right":%d,"bottom":%d,"left":%d},'):format(ceil(gaps.top), ceil(gaps.right), ceil(gaps.bottom), ceil(gaps.left))
		.. ('"width":%d,"height":%d,"room":{"is":"%s"%s},'):format(max(1, ceil(width)), max(1, ceil(height)), reserved_space.discriminator,
			reserved_size and (',"size":%d'):format(ceil(reserved_size)) or "")
		.. ('"keyboard":"%s"%s}'):format(window_role.keyboard_focus_mode, screen_name and ',"screen":' .. json.serialize_text(screen_name) or "")
end

-- Sets the tag, or changes it later. Call this for the first time before the first commit of the surface. The screen can't be changed
-- afterward. The size is configured as for any toplevel.
-- manager_id: The bound global of INTERFACE.
function M.set_pinned_tag(connection, manager_id, toplevel_id, window_role, width, height)
	--: is(connection, connections.Connection); is(manager_id, Number); is(toplevel_id, Number); is(window_role, window_roles.PinnedWindow)
	--: is(width, Number); is(height, Number)
	--: returns()
	connection:send(manager_id, 1, u32(toplevel_id) .. wire.string(format_tag(window_role, width, height))) -- set_toplevel_tag
end

return M
