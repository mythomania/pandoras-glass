-- A control source that tells object_store.change_tracking of reads and changes, so that what shows it is drawn again when it changes.
local change_tracking = require("object_store.change_tracking")
local coroutine_tasks = require("coroutine_tasks")
local user_interface_control_sources = require("controls.user_interface_control_source")

local M = {}

--: ChangeTrackedControlSourceDependencies = { followed_control_source = user_interface_control_sources.UserInterfaceControlSource }
--: is_data_type(ChangeTrackedControlSourceDependencies)

local TRACKED_KEY = "supplied controls"

function M.create_change_tracked_control_source(dependencies)
	--: is(dependencies, ChangeTrackedControlSourceDependencies)
	--: returns(user_interface_control_sources.UserInterfaceControlSource)
	local followed_control_source, source_changes = dependencies.followed_control_source, change_tracking.create_change_log()
	coroutine_tasks.start_task(function()
		local first_snapshot = followed_control_source.read_control_source_snapshot()
		local known_state_id = first_snapshot and first_snapshot.control_source_state_id
		while known_state_id do
			known_state_id = followed_control_source.await_control_source_change(known_state_id)
			source_changes:record_change(TRACKED_KEY)
		end
	end)
	return {
		read_control_source_snapshot = function()
			source_changes:record_read(TRACKED_KEY)
			return followed_control_source.read_control_source_snapshot()
		end,
		await_control_source_change = function(known_control_source_state_id) return followed_control_source.await_control_source_change(known_control_source_state_id) end,
	}
end

return M
