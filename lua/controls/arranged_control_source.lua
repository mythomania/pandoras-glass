-- Supplies the controls that a person has put into one area, or its defaults while they haven't changed it.
local control_arrangement_stores = require("controls.control_arrangement_store")
local user_interface_control_sources = require("controls.user_interface_control_source")
local user_interface_controls = require("controls.user_interface_control")

local M = {}

-- find_user_interface_control(id): nil if there is no such control (any more). It's left out then, but stays in the arrangement.
--: ArrangedControlSourceDependencies = {
--:   control_arrangement_store = control_arrangement_stores.ControlArrangementStore, default_arranged_control_ids = List(String),
--:   find_user_interface_control = Function({ String }, { Optional(user_interface_controls.UserInterfaceControl) }),
--: }
--: is_data_type(ArrangedControlSourceDependencies)
--: extends(ArrangedControlSourceDependencies, control_arrangement_stores.ControlArrangementDependency)

function M.create_arranged_control_source(dependencies)
	--: is(dependencies, ArrangedControlSourceDependencies)
	--: returns(user_interface_control_sources.UserInterfaceControlSource)
	local control_arrangement_store = dependencies.control_arrangement_store
	return {
		read_control_source_snapshot = function()
			local stored_arrangement, read_error = control_arrangement_store.read_control_arrangement()
			if not stored_arrangement then return nil, read_error end
			local supplied_controls = {} --: is(supplied_controls, List(user_interface_controls.UserInterfaceControl))
			for _, control_id in ipairs(stored_arrangement.arranged_control_ids or dependencies.default_arranged_control_ids) do
				supplied_controls[#supplied_controls + 1] = dependencies.find_user_interface_control(control_id)
			end
			return { control_source_state_id = stored_arrangement.control_arrangement_state_id, supplied_user_interface_controls = supplied_controls }, nil
		end,
		await_control_source_change = function(known_control_source_state_id) return control_arrangement_store.await_control_arrangement_change(known_control_source_state_id) end,
	}
end

return M
