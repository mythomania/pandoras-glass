-- Tasks: coroutines that can wait for a callback, so that a function can return an answer that arrives later. While one waits, others run.
local M = {}

-- resume_task(): continues the task where it waits. pause_task(): is called within the task.
--: CoroutineTask = { resume_task = Function({}, {}), pause_task = Function({}, {}) }

local running_task = nil --: is(running_task, Optional(CoroutineTask))

-- Runs body(), which can wait, and returns once it waits for the first time or has finished. An error in body is raised by whoever runs it
-- at that moment: the caller of start_task(), or of the callback that it waited for.
function M.start_task(body)
	--: is(body, Function({}, {}))
	--: returns()
	local task = { resume_task = function() end, pause_task = function() end } --: is(task, CoroutineTask)
	local run_until_pause = create_step_function(function(pause)
		task.pause_task = pause
		body()
	end)
	task.resume_task = function()
		local previous_task = running_task
		running_task = task
		local is_ok, error_message = pcall(function()
			run_until_pause()
			return true
		end)
		running_task = previous_task
		if not is_ok then error(error_message, 0) end
	end
	task.resume_task()
end

-- Calls begin(continue) and waits until continue(value) is called, during that call or later. Returns the value. Only the first call counts.
-- Raises an error outside of a task.
function M.await(begin)
	--: is(begin, Function({ Function({ T }, {}) }, {}))
	--: returns(T)
	local task = running_task
	if not task then error("only a task can wait: see start_task", 2) end
	local answer, is_waiting = nil, false --: is(answer, Optional({ awaited_value = T }))
	begin(function(value)
		if answer then return end
		answer = { awaited_value = value }
		if is_waiting then task.resume_task() end
	end)
	if not answer then
		is_waiting = true
		task.pause_task()
	end
	if not answer then error("a task can't wait inside another coroutine or a callback of Lua's library", 2) end
	return answer.awaited_value
end

return M
