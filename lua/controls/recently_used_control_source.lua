-- Supplies the controls of the actions that a person has used recently, the last used one first. The ID of such a control is that of its action.
local recently_used_actions = require("actions.recently_used_actions")
local user_interface_control_sources = require("controls.user_interface_control_source")

local M = {}

--: RecentlyUsedControlSourceDependencies = { recently_used_actions_reader = recently_used_actions.RecentlyUsedActionsReader }
--: is_data_type(RecentlyUsedControlSourceDependencies)
--: extends(RecentlyUsedControlSourceDependencies, recently_used_actions.RecentlyUsedActionsReaderDependency)

function M.create_recently_used_control_source(dependencies)
	--: is(dependencies, RecentlyUsedControlSourceDependencies)
	--: returns(user_interface_control_sources.UserInterfaceControlSource)
	local recently_used_actions_reader = dependencies.recently_used_actions_reader
	return {
		read_control_source_snapshot = function()
			local recent_actions, read_error = recently_used_actions_reader.read_recently_used_actions()
			if not recent_actions then return nil, read_error end
			return { control_source_state_id = recent_actions.recently_used_actions_state_id, supplied_control_ids = recent_actions.recently_used_action_ids }, nil
		end,
		await_control_source_change = function(known_control_source_state_id) return recently_used_actions_reader.await_recently_used_actions_change(known_control_source_state_id) end,
	}
end

return M
