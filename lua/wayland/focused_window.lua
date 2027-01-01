-- Finds out which program has the focus, with version 1 of wlr-foreign-toplevel-management-unstable-v1, which Sway, Hyprland and other
-- compositors based on wlroots support.
local connections = require("wayland.connection")
local wire = require("wayland.wire_format")

local M = {}

local MANAGER_INTERFACE = "zwlr_foreign_toplevel_manager_v1"
-- Events and a request of zwlr_foreign_toplevel_handle_v1.
local APP_ID_EVENT, STATE_EVENT, DONE_EVENT, CLOSED_EVENT = 1, 4, 5, 6
local DESTROY_REQUEST = 7
-- A value in the array of the event "state".
local ACTIVATED_STATE = 2

-- Returns a function that returns the app id of the focused window, or nil if there is none or if it has no app id. Returns nil if the
-- compositor doesn't support the protocol.
function M.watch_focused_app_id(connection)
	--: is(connection, connections.Connection)
	--: returns(Optional(Function({}, { Optional(String) })))
	local manager_global = connection:find_global(MANAGER_INTERFACE)
	if not manager_global then return nil end
	local focused_id, focused_app_id = nil, nil --: is(focused_id, Optional(Number)); is(focused_app_id, Optional(String))
	connection:bind(manager_global, 1, function(manager_opcode, manager_payload)
		if manager_opcode ~= 0 then return end -- toplevel
		local toplevel_id = wire.read_u32(manager_payload, 0)
		local app_id, is_activated = nil, false --: is(app_id, Optional(String))
		connection:set_event_handler(toplevel_id, function(opcode, payload)
			if opcode == APP_ID_EVENT then
				app_id = wire.read_string(payload, 0)
			elseif opcode == STATE_EVENT then
				is_activated = false
				for offset = 4, wire.read_u32(payload, 0), 4 do
					is_activated = is_activated or wire.read_u32(payload, offset) == ACTIVATED_STATE
				end
			elseif opcode == DONE_EVENT then
				-- The events of the window that gets the focus may come before those of the one that loses it.
				if is_activated then
					focused_id, focused_app_id = toplevel_id, app_id
				elseif focused_id == toplevel_id then
					focused_id, focused_app_id = nil, nil
				end
			elseif opcode == CLOSED_EVENT then
				if focused_id == toplevel_id then focused_id, focused_app_id = nil, nil end
				connection:destroy(toplevel_id, DESTROY_REQUEST)
			end
		end)
	end)
	return function() return focused_app_id ~= "" and focused_app_id or nil end
end

return M
