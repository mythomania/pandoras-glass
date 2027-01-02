-- Supplies the controls of one source without those that another one supplies, such as the recently used ones that aren't in the main row.
local condition_variables = require("condition_variable")
local coroutine_tasks = require("coroutine_tasks")
local failures = require("failures")
local user_interface_control_sources = require("controls.user_interface_control_source")

local M = {}

--: ExcludingControlSourceDependencies = {
--:   filtered_control_source = user_interface_control_sources.UserInterfaceControlSource, excluded_control_source = user_interface_control_sources.UserInterfaceControlSource,
--:   create_condition_variable = Function({}, { condition_variables.ConditionVariable }),
--: }
--: is_data_type(ExcludingControlSourceDependencies)
--: extends(ExcludingControlSourceDependencies, condition_variables.ConditionVariableDependency)

function M.create_excluding_control_source(dependencies)
	--: is(dependencies, ExcludingControlSourceDependencies)
	--: returns(user_interface_control_sources.UserInterfaceControlSource)
	local filtered_control_source, excluded_control_source = dependencies.filtered_control_source, dependencies.excluded_control_source
	local either_source_change, are_sources_followed = dependencies.create_condition_variable(), false
	local function read_snapshot()
		--: returns(user_interface_control_sources.ControlSourceSnapshot, Nil)
		--: returns(Nil, failures.AccessRevoked)
		local filtered_snapshot, filtered_error = filtered_control_source.read_control_source_snapshot()
		if not filtered_snapshot then return nil, filtered_error end
		local excluded_snapshot, excluded_error = excluded_control_source.read_control_source_snapshot()
		if not excluded_snapshot then return nil, excluded_error end
		local is_excluded, remaining_control_ids = {}, {} --: is(is_excluded, Map(String, Boolean)); is(remaining_control_ids, List(String))
		for _, control_id in ipairs(excluded_snapshot.supplied_control_ids) do is_excluded[control_id] = true end
		for _, control_id in ipairs(filtered_snapshot.supplied_control_ids) do
			if not is_excluded[control_id] then remaining_control_ids[#remaining_control_ids + 1] = control_id end
		end
		return { control_source_state_id = table.concat(remaining_control_ids, " "), supplied_control_ids = remaining_control_ids }, nil
	end
	-- One task for each source, however often somebody waits: a wait that the other source ended would stay behind.
	local function follow_source(followed_control_source)
		--: is(followed_control_source, user_interface_control_sources.UserInterfaceControlSource)
		--: returns()
		coroutine_tasks.start_task(function()
			local followed_snapshot = followed_control_source.read_control_source_snapshot()
			local known_state_id = followed_snapshot and followed_snapshot.control_source_state_id
			while known_state_id do
				known_state_id = followed_control_source.await_control_source_change(known_state_id)
				either_source_change.resume_waiting_tasks()
			end
		end)
	end
	return {
		read_control_source_snapshot = read_snapshot,
		await_control_source_change = function(known_control_source_state_id)
			if not are_sources_followed then
				are_sources_followed = true
				follow_source(filtered_control_source)
				follow_source(excluded_control_source)
			end
			while true do
				local snapshot, read_error = read_snapshot()
				if not snapshot then return nil, read_error end
				if snapshot.control_source_state_id ~= known_control_source_state_id then return snapshot.control_source_state_id, nil end
				either_source_change.wait_for_change()
			end
		end,
	}
end

return M
