-- Lets tasks (lua/coroutine_tasks.lua) wait until something has changed.
local coroutine_tasks = require("coroutine_tasks")

local M = {}

-- wait_for_change(): Returns once resume_waiting_tasks() has been called. Check what the task waits for before and after that.
--: ConditionVariable = { wait_for_change = Function({}, {}), resume_waiting_tasks = Function({}, {}) }
-- What a constructor needs to be given to create condition variables.
--: ConditionVariableDependency = { create_condition_variable = Function({}, { ConditionVariable }) }

function M.create_condition_variable()
	--: returns(ConditionVariable)
	local waiting_tasks = {} --: is(waiting_tasks, List(Function({ Boolean }, {})))
	return {
		wait_for_change = function() coroutine_tasks.await(function(continue) waiting_tasks[#waiting_tasks + 1] = continue end) end,
		resume_waiting_tasks = function()
			local resumed_tasks = waiting_tasks
			waiting_tasks = {}
			for _, continue in ipairs(resumed_tasks) do continue(true) end
		end,
	}
end

return M
