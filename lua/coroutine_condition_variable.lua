-- Implements condition_variable with tasks (lua/coroutine_tasks.lua).
local condition_variables = require("condition_variable")
local coroutine_tasks = require("coroutine_tasks")

local M = {}

function M.create_condition_variable()
	--: returns(condition_variables.ConditionVariable)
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
