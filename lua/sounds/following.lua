-- following.changes(runner, call, is_beginning, nudge) -> a function for SoundDevices.follow: a program that goes on running and writes something whenever something changed. What it writes
-- isn't read, as whoever hears of a change looks anyway.
--
--   is_beginning(output): whether what it has written so far says that it hears from now on
--   nudge: for a program that says nothing until something changes: another command, which counts as a change. It is run until the program has heard of it. nil if it says so itself
--   Changes that come together are told once, after TOGETHER_MS
--
-- following.look(runner, steps, call, fail, next): running.look, for a program of a sound server: "not now" if there is no server, as it can be there again later
local commands = require("commands.running")
local results = require("results")
local running = require("repositories.running")
local sound_devices = require("sounds.sound_devices")
local words = require("commands.words")

local M = {}

local TOGETHER_MS, AGAIN_MS, NUDGE_MS = 50, 2000, 100

function M.changes(runner, call, is_beginning, nudge)
	--: is(runner, running.Runner)
	--: is(call, words.Call)
	--: is(is_beginning, Function({ String }, { Boolean }))
	--: is(nudge, Optional(words.Call))
	local tools = runner.tools
	return function(follower)
		--: is(follower, results.Follower(sound_devices.SomethingChanged))
		local steady, is_stopped, has_been, run = results.steady(follower), false, false, nil
		--: is(run, Optional(commands.Run))
		local function tell() steady.heard({}) end
		local again = function() end
		again = function()
			if is_stopped then return end
			local begun, is_started, said = "", false, ""
			local own, why = runner.program:run(call, { directory = runner.place, environment = runner.environment, input = nil, network = nil, notes_files = nil }, { output = function(bytes)
				if is_stopped then return end
				if is_started then return tools.wake(tell, tools.now_ms() + TOGETHER_MS) end
				begun = begun .. bytes
				if not is_beginning(begun) then return end
				is_started, begun = true, ""
				steady.started({ can_have_missed_some = has_been })
				has_been = true
			end, said = function(bytes) said = (said .. bytes):sub(-1000) end, ended = function()
				if is_stopped then return end
				tools.wake(tell, nil)
				steady.interrupted(said ~= "" and said:gsub("%s+$", "") or "the sound server has ended")
				tools.wake(again, tools.now_ms() + AGAIN_MS)
			end })
			run = own
			local function poke()
				if is_stopped or is_started or run ~= own or not nudge then return end
				local function later() tools.wake(poke, tools.now_ms() + NUDGE_MS) end
				running.look(runner, results.steps(), nudge, later, later)
			end
			if own then poke() end
			if not own then
				tools.wake(function() if not is_stopped then steady.interrupted(why or "it can't be started") end end, tools.now_ms())
				tools.wake(again, tools.now_ms() + AGAIN_MS)
			end
		end
		again()
		return { stop = function()
			is_stopped = true
			tools.wake(again, nil)
			tools.wake(tell, nil)
			local own = run
			if own then own:stop() end
		end }
	end
end
--: is_function(M.changes, { running.Runner, words.Call, Function({ String }, { Boolean }), Optional(words.Call) }, { Function({ results.Follower(sound_devices.SomethingChanged) }, { results.Running }) })

-- What pw-dump, pw-link and pw-metadata say, pw-cli, wpctl, and pactl (seen with PipeWire 1.6.11, WirePlumber 0.5.19, PulseAudio 17.0)
local ABSENT = { "can't connect: ", "failed to connect: ", "Could not connect to PipeWire", "Connection failure: " }

function M.look(runner, steps, call, fail, next_)
	--: is(runner, running.Runner)
	--: is(steps, results.Steps)
	--: is(call, words.Call)
	--: is(fail, Function({ results.Trouble }, {}))
	--: is(next_, Function({ String }, {}))
	running.look(runner, steps, call, function(trouble)
		local why = trouble.is == "failed" and trouble.why or ""
		for _, one in ipairs(ABSENT) do if why:find(one, 1, true) then return fail({ is = "not now", why = "there is no sound server: " .. why, again_in_ms = nil }) end end
		fail(trouble)
	end, next_)
end
--: is_function(M.look, { running.Runner, results.Steps, words.Call, Function({ results.Trouble }, {}), Function({ String }, {}) }, {})

return M
