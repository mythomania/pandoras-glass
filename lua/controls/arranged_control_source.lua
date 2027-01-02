-- Supplies the controls that a person has put into one area, or its defaults while they haven't changed it.
local control_arrangement_stores = require("controls.control_arrangement_store")
local user_interface_control_sources = require("controls.user_interface_control_source")

local M = {}

function M.create_arranged_control_source(dependencies)
	--: is(dependencies, control_arrangement_stores.ControlArrangementDependency)
	--: returns(user_interface_control_sources.UserInterfaceControlSource)
	local control_arrangement_store = dependencies.control_arrangement_store
	return {
		read_control_source_snapshot = function()
			local stored_arrangement, read_error = control_arrangement_store.read_control_arrangement()
			if not stored_arrangement then return nil, read_error end
			return { control_source_state_id = stored_arrangement.control_arrangement_state_id, supplied_control_ids = stored_arrangement.arranged_control_ids or dependencies.default_arranged_control_ids }, nil
		end,
		await_control_source_change = function(known_control_source_state_id) return control_arrangement_store.await_control_arrangement_change(known_control_source_state_id) end,
	}
end

return M
