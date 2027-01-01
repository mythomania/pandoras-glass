-- Runs long calculations in this process without blocking the event loop.
local results = require("results")

local M = {}


local SLICE_MS = 4

-- Calls calculate(yield), which returns the result and calls yield() regularly. If it raises an error, the operation fails.
function M.run_in_slices(event_loop, calculate, callback)
	--: is(event_loop, results.EventLoop)
	--: is(calculate, Function({ Function({}, {}) }, { T }))
	--: is(callback, results.ResultCallback(T))
	--: returns(results.Operation)
	local result, is_canceled = nil, false
	--: is(result, Optional(results.Success(T)))
	local continue_calculation = create_step_function(function(yield) result = results.success(calculate(yield)) end)
	local function run_slice()
		--: returns()
		if is_canceled then return callback({ discriminator = "stopped" }) end
		local slice_end_ms, is_done = event_loop.now_ms() + SLICE_MS, false
		local has_succeeded, error_message = pcall(function()
			repeat is_done = continue_calculation() until is_done or event_loop.now_ms() >= slice_end_ms
		end)
		if not has_succeeded then return callback(results.failed(error_message)) end
		if not is_done then return event_loop.schedule(run_slice, event_loop.now_ms()) end
		callback(result or results.failed("nothing was made"))
	end
	event_loop.schedule(run_slice, event_loop.now_ms())
	return { cancel = function() is_canceled = true end }
end

return M
