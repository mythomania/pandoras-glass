-- Which program has the window with the focus (wlr-foreign-toplevel-management-unstable-v1, version 1): Sway, Hyprland and other compositors based on wlroots tell every program.
--
--   front.new(conn) -> program() -> the app id of that window's program, or nil: none has it, or it has no app id. nil instead of the function: this compositor doesn't have the protocol
local connections = require("wayland.connection")
local wire = require("wayland.wire_format")

local M = {}

local MANAGER = "zwlr_foreign_toplevel_manager_v1"
-- Events of a zwlr_foreign_toplevel_handle_v1, its request destroy, and the state of the window that has the focus.
local APP_ID, STATE, DONE, CLOSED = 1, 4, 5, 6
local DESTROY = 7
local ACTIVATED = 2

function M.watch_focused_app_id(connection)
	--: is(connection, connections.Connection)
	--: returns(Optional(Function({}, { Optional(String) })))
	local global = connection:find_global(MANAGER)
	if not global then return nil end
	local active, name = nil, nil --: is(active, Optional(Number)); is(name, Optional(String))
	connection:bind(global, 1, function(opcode, payload)
		if opcode ~= 0 then return end
		local id = wire.read_u32(payload, 0)
		local own, is_active = nil, false --: is(own, Optional(String))
		connection:set_event_handler(id, function(event, data)
			if event == APP_ID then own = wire.read_string(data, 0)
			elseif event == STATE then
				is_active = false
				for at = 4, wire.read_u32(data, 0), 4 do is_active = is_active or wire.read_u32(data, at) == ACTIVATED end
			elseif event == DONE then
				-- Whichever window gets the focus may be told of before the one that loses it.
				if is_active then active, name = id, own elseif active == id then active, name = nil, nil end
			elseif event == CLOSED then
				if active == id then active, name = nil, nil end
				connection:destroy(id, DESTROY)
			end
		end)
	end)
	return function() return name ~= "" and name or nil end
end

return M
