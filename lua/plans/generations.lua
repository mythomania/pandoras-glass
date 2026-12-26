-- What Nix keeps of a profile: numbered links beside it, one for each time that it was changed.
--
--   generations.list(runner, profile, steps, fail, next): next(List(Generation)), the newest first; none if there is no such profile. runner: of nix-env, with TZ=UTC in its
--     environment, as it tells local times. profile: its path
--   Generation: { number, made_at_unix_seconds, is_current }
--   generations.is_busy(said) -> whether Nix failed because another one was at it. For runners
local nix_env = require("commands.made.nix-env").itself
local results = require("results")
local running = require("repositories.running")
local times = require("services.times")

local M = {}

--: Generation = { number = Number, made_at_unix_seconds = Optional(Number), is_current = Boolean }

function M.list(runner, profile, steps, fail, next_)
	--: is(runner, running.Runner)
	--: is(profile, String)
	--: is(steps, results.Steps)
	--: is(fail, Function({ results.Trouble }, {}))
	--: is(next_, Function({ List(Generation) }, {}))
	running.look(runner, steps, nix_env.call({ nix_env.raw("--profile"), nix_env.raw(profile), nix_env.list_generations() }), fail, function(output)
		local all = {} --: is(all, List(Generation))
		for line in output:gmatch("[^\n]+") do
			local number, day, time, rest = line:match("^%s*(%d+)%s+(%d+%-%d+%-%d+) (%d+:%d+:%d+)(.*)$")
			local own = tonumber(number or "")
			if own and day and time then all[#all + 1] = { number = own, made_at_unix_seconds = times.seconds(day .. "T" .. time .. "Z"), is_current = rest ~= nil and rest:find("(current)", 1, true) ~= nil } end
		end
		table.sort(all, function(a, b) return a.number > b.number end)
		next_(all)
	end)
end
--: is_function(M.list, { running.Runner, String, results.Steps, Function({ results.Trouble }, {}), Function({ List(Generation) }, {}) }, {})

function M.is_busy(said)
	--: is(said, String)
	return said:find("database is locked", 1, true) ~= nil or said:find("is busy", 1, true) ~= nil
end
--: is_function(M.is_busy, { String }, { Boolean })

return M
