-- Lets tasks (lua/coroutine_tasks.lua) wait until something has changed.

-- wait_for_change(): Returns once resume_waiting_tasks() has been called. Check what the task waits for before and after that.
--: ConditionVariable = { wait_for_change = Function({}, {}), resume_waiting_tasks = Function({}, {}) }
-- What a constructor needs to be given to create condition variables.
--: ConditionVariableDependency = { create_condition_variable = Function({}, { ConditionVariable }) }

return {}
