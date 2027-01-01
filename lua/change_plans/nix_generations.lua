-- Lists the generations of a Nix profile: numbered links next to it, one for each time that it was changed.
local nix_env = require("commands.made.nix-env").itself
local results = require("results")
local command_queue = require("repositories.command_queue")
local rfc3339 = require("services.rfc3339")

local M = {}

--: Generation = { number = Number, made_at_unix_seconds = Optional(Number), is_current = Boolean }

-- Calls callback(generations), the newest first. The list is empty if the profile doesn't exist.
-- runner: Runs nix-env. Its environment needs TZ=UTC, because nix-env prints local times.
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
			if generation_number and date and time then generations[#generations + 1] = { number = generation_number, made_at_unix_seconds = rfc3339.unix_seconds_from_timestamp(date .. "T" .. time .. "Z"), is_current = remaining_text ~= nil and remaining_text:find("(current)", 1, true) ~= nil } end
		end
		table.sort(generations, function(a, b) return a.number > b.number end)
		callback(generations)
	end)
end

-- Returns whether this error output of Nix means that another Nix process has locked the database. For command_queue.Runner.
function M.is_lock_error(message)
	--: is(message, String)
	--: returns(Boolean)
	return message:find("database is locked", 1, true) ~= nil or message:find("is busy", 1, true) ~= nil
end

return M
