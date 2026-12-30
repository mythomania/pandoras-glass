-- Something that this program calculates itself, a few milliseconds at a time, so that everything else goes on meanwhile.
--
--   slices.run(tools, calculate, told) -> a Running: calculate(pause) gives the value, and calls pause() again and again. What it raises is told as "failed"
local results = require("results")

local M = {}


local SLICE_MS = 4

function M.run(tools, calculate, told)
	--: is(tools, results.EventLoop)
	--: is(calculate, Function({ Function({}, {}) }, { T }))
	--: is(told, results.ResultCallback(T))
	--: returns(results.Operation)
	local made, is_stopped = nil, false
	--: is(made, Optional(results.Success(T)))
	local go_on = create_step_function(function(pause) made = results.success(calculate(pause)) end)
	local function slice()
		--: returns()
		if is_stopped then return told({ discriminator = "stopped" }) end
		local until_ms, is_done = tools.now_ms() + SLICE_MS, false
		local ran, why = pcall(function()
			repeat is_done = go_on() until is_done or tools.now_ms() >= until_ms
		end)
		if not ran then return told(results.failed(why)) end
		if not is_done then return tools.schedule(slice, tools.now_ms()) end
		told(made or results.failed("nothing was made"))
	end
	tools.schedule(slice, tools.now_ms())
	return { cancel = function() is_stopped = true end }
end

return M
