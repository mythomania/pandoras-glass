-- Something that this program calculates itself, a few milliseconds at a time, so that everything else goes on meanwhile.
--
--   slices.run(tools, calculate, told) -> a Running: calculate(pause) gives the value, and calls pause() again and again. What it raises is told as "failed"
local results = require("results")

local M = {}

--: Pause = Function({}, {})

local SLICE_MS = 4

function M.run(tools, calculate, told)
	--: is(tools, results.Tools)
	--: is(calculate, Function({ Pause }, { T }))
	--: is(told, results.Told(T))
	local made, is_stopped = nil, false
	--: is(made, Optional(results.Done(T)))
	local go_on = in_pieces(function(pause) made = results.done(calculate(pause)) end)
	local function slice()
		if is_stopped then return told({ is = "stopped" }) end
		local until_ms, is_done = tools.now_ms() + SLICE_MS, false
		local ran, why = attempt(function()
			repeat is_done = go_on() until is_done or tools.now_ms() >= until_ms
			return true
		end)
		if not ran then return told(results.failed(why or "it can't be calculated")) end
		if not is_done then return tools.wake(slice, tools.now_ms()) end
		told(made or results.failed("nothing was made"))
	end
	--: is_function(slice, {}, {})
	tools.wake(slice, tools.now_ms())
	return { stop = function() is_stopped = true end }
end
--: is_function(M.run, { results.Tools, Function({ Pause }, { T }), results.Told(T) }, { results.Running })

return M
