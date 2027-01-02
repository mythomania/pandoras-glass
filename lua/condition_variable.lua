-- Lets tasks (lua/coroutine_tasks.lua) wait until something has changed.

-- wait_for_change(): Returns once resume_waiting_tasks() has been called. Check what the task waits for before and after that.
local ConditionVariable = {} --: is_interface(ConditionVariable)
function ConditionVariable.wait_for_change()
	--: returns()
end
function ConditionVariable.resume_waiting_tasks()
	--: returns()
end
-- What a constructor needs to be given to create condition variables.
--: ConditionVariableDependency = { create_condition_variable = Function({}, { ConditionVariable }) }
--: is_data_type(ConditionVariableDependency)

return { ConditionVariable = ConditionVariable }
