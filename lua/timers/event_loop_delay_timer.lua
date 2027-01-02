-- The timer of the program's event loop, which exists once.
local coroutine_tasks = require("coroutine_tasks")
local delay_timers = require("timers.delay_timer")
local results = require("results")

local M = {}

--: EventLoopDelayTimerDependencies = { program_event_loop = results.EventLoop }

function M.create_event_loop_delay_timer(dependencies)
	--: is(dependencies, EventLoopDelayTimerDependencies)
	--: returns(delay_timers.DelayTimer)
	local event_loop = dependencies.program_event_loop
	return { wait_for_duration = function(duration_ms)
		coroutine_tasks.await(function(continue)
			--: is(continue, Function({ Boolean }, {}))
			event_loop.schedule(function() continue(true) end, event_loop.now_ms() + duration_ms)
		end)
		return true, nil
	end }
end

return M
