-- What Nix keeps of a profile: numbered links beside it, one for each time that it was changed.
--
--   generations.list(runner, profile, steps, fail, next): next(List(Generation)), the newest first; none if there is no such profile. runner: of nix-env, with TZ=UTC in its
--     environment, as it tells local times. profile: its path
--   Generation: { number, made_at_unix_seconds, is_current }
--   generations.is_busy(said) -> whether Nix failed because another one was at it. For runners
local nix_env = require("commands.made.nix-env").itself
local results = require("results")
local command_queue = require("repositories.command_queue")
local times = require("services.times")

local M = {}

--: Generation = { number = Number, made_at_unix_seconds = Optional(Number), is_current = Boolean }

function M.list_generations(runner, profile_path, operation_sequence, on_failure, callback)
	--: is(runner, command_queue.Runner)
	--: is(profile_path, String)
	--: is(operation_sequence, results.OperationSequence)
	--: is(on_failure, Function({ results.ErrorResult }, {}))
	--: is(callback, Function({ List(Generation) }, {}))
	--: returns()
	command_queue.run_read_only(runner, operation_sequence, nix_env.call({ nix_env.raw("--profile"), nix_env.raw(profile_path), nix_env.list_generations() }), on_failure, function(output)
		local generations = {} --: is(generations, List(Generation))
		for line in output:gmatch("[^\n]+") do
			local number_text, date, time, remaining_text = line:match("^%s*(%d+)%s+(%d+%-%d+%-%d+) (%d+:%d+:%d+)(.*)$")
			local generation_number = tonumber(number_text or "")
			if generation_number and date and time then generations[#generations + 1] = { number = generation_number, made_at_unix_seconds = times.seconds(date .. "T" .. time .. "Z"), is_current = remaining_text ~= nil and remaining_text:find("(current)", 1, true) ~= nil } end
		end
		table.sort(generations, function(a, b) return a.number > b.number end)
		callback(generations)
	end)
end

function M.is_lock_error(message)
	--: is(message, String)
	--: returns(Boolean)
	return message:find("database is locked", 1, true) ~= nil or message:find("is busy", 1, true) ~= nil
end

return M
