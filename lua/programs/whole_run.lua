-- Running a program that says with its exit code what became of it, and more on its output than one can throw away because of that.
--
--   whole_run.run(runner, steps, call, how, fail, next): next(ending) with what it said, whatever its code is. fail(Trouble) if it couldn't be started or was ended from
--     outside: unclear if it changes something. runner: a repositories.running Runner. How: { is_change, network }. Whole: { code, output, said }
--   whole_run.expect(runner, steps, call, how, fail, next): the same, but anything else than 0 is a failure, with all that it said
--   whole_run.plain(text): without colors, which are for a terminal, and without lines at the end
local results = require("results")
local running = require("repositories.running")
local words = require("commands.words")

local M = {}

--: How = { is_change = Boolean, network = Optional(Boolean) }
--: Whole = { code = Number, output = String, said = String }

function M.plain(text)
	--: is(text, String)
	return (text:gsub("\27%[[%d;]*m", ""):gsub("%s+$", ""))
end
--: is_function(M.plain, { String }, { String })

function M.run(runner, steps, call, how, fail, next_)
	--: is(runner, running.Runner)
	--: is(steps, results.Steps)
	--: is(call, words.Call)
	--: is(how, How)
	--: is(fail, Function({ results.Trouble }, {}))
	--: is(next_, Function({ Whole }, {}))
	local output, said = {}, {}
	--: is(output, List(String)); is(said, List(String))
	local own, why, refusal = runner.program:run(call, { directory = runner.place, environment = runner.environment, input = nil, network = how.network, notes_files = nil }, {
		output = function(bytes) output[#output + 1] = bytes end, said = function(bytes) said[#said + 1] = bytes end, ended = function(ending)
			local code = ending.code
			if code then return next_({ code = code, output = table.concat(output), said = table.concat(said) }) end
			if how.is_change then return fail({ is = "unclear", why = runner.program.name .. " was ended while it changed something" }) end
			if ending.stopped then return fail({ is = "stopped" }) end
			fail({ is = "not now", why = runner.program.name .. " was ended", again_in_ms = nil })
		end })
	if own then
		local run = own
		return steps.now({ stop = function() run:stop() end })
	end
	local reason = why or "it can't be started"
	runner.tools.wake(function()
		if refusal == "not_now" then fail({ is = "not now", why = reason, again_in_ms = nil }) else fail(results.failed(reason)) end
	end, runner.tools.now_ms())
end
--: is_function(M.run, { running.Runner, results.Steps, words.Call, How, Function({ results.Trouble }, {}), Function({ Whole }, {}) }, {})

function M.expect(runner, steps, call, how, fail, next_)
	--: is(runner, running.Runner)
	--: is(steps, results.Steps)
	--: is(call, words.Call)
	--: is(how, How)
	--: is(fail, Function({ results.Trouble }, {}))
	--: is(next_, Function({ Whole }, {}))
	M.run(runner, steps, call, how, fail, function(whole)
		if whole.code == 0 then return next_(whole) end
		local text = M.plain(whole.said:find("%S") and whole.said or whole.output)
		if runner.is_busy(text) then return fail({ is = "not now", why = text, again_in_ms = nil }) end
		fail(results.failed(text ~= "" and text or ("%s ended with %d"):format(runner.program.name, whole.code)))
	end)
end
--: is_function(M.expect, { running.Runner, results.Steps, words.Call, How, Function({ results.Trouble }, {}), Function({ Whole }, {}) }, {})

return M
