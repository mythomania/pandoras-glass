-- following.changes(runner, call, is_beginning, nudge) -> a function for SoundDevices.follow: a program that goes on running and writes something whenever something changed. What it writes
-- isn't read, as whoever hears of a change looks anyway.
--
--   is_beginning(output): whether what it has written so far says that it hears from now on
--   nudge: for a program that says nothing until something changes: another command, which counts as a change. It is run until the program has heard of it. nil if it says so itself
--   Changes that come together are told once, after TOGETHER_MS
--
-- following.look(runner, steps, call, fail, next): running.look, for a program of a sound server: "not now" if there is no server, as it can be there again later
local commands = require("commands.process_runner")
local results = require("results")
local running = require("repositories.command_queue")
local sound_devices = require("audio_io.sound_devices")
local words = require("commands.argument_list")

local M = {}

local TOGETHER_MS, AGAIN_MS, NUDGE_MS = 50, 2000, 100

function M.changes(runner, call, is_beginning, nudge)
	--: is(runner, running.Runner)
	--: is(call, words.Call)
	--: is(is_beginning, Function({ String }, { Boolean }))
	--: is(nudge, Optional(words.Call))
	--: returns(Function({ results.EventListener(sound_devices.SomethingChanged) }, { results.Operation }))
	local tools = runner.event_loop
	return function(follower)
		--: is(follower, results.EventListener(sound_devices.SomethingChanged))
		local steady, is_stopped, has_been, run = results.create_order_enforcing_listener(follower), false, false, nil
		--: is(run, Optional(commands.RunningProcess))
		local function tell() steady.on_event({}) end
		local again = function() end
		again = function()
			if is_stopped then return end
			local begun, is_started, said = "", false, ""
			local own, why = runner.program:run(call, { process_working_directory = runner.working_directory, environment = runner.environment, accepts_input = nil, allows_network = nil, records_file_changes = nil }, { on_output = function(bytes)
				if is_stopped then return end
				if is_started then return tools.schedule(tell, tools.now_ms() + TOGETHER_MS) end
				begun = begun .. bytes
				if not is_beginning(begun) then return end
				is_started, begun = true, ""
				steady.on_started({ can_have_missed_events = has_been })
				has_been = true
			end, on_stderr = function(bytes) said = (said .. bytes):sub(-1000) end, on_exit = function()
				if is_stopped then return end
				tools.schedule(tell, nil)
				steady.on_interrupted(said ~= "" and said:gsub("%s+$", "") or "the sound server has ended")
				tools.schedule(again, tools.now_ms() + AGAIN_MS)
			end })
			run = own
			local function poke()
				if is_stopped or is_started or run ~= own or not nudge then return end
				local function later() tools.schedule(poke, tools.now_ms() + NUDGE_MS) end
				running.run_read_only(runner, results.create_operation_sequence(), nudge, later, later)
			end
			if own then poke() end
			if not own then
				tools.schedule(function() if not is_stopped then steady.on_interrupted(why or "it can't be started") end end, tools.now_ms())
				tools.schedule(again, tools.now_ms() + AGAIN_MS)
			end
		end
		again()
		return { cancel = function()
			is_stopped = true
			tools.schedule(again, nil)
			tools.schedule(tell, nil)
			local own = run
			if own then own:stop() end
		end }
	end
end

-- What pw-dump, pw-link and pw-metadata say, pw-cli, wpctl, and pactl (seen with PipeWire 1.6.11, WirePlumber 0.5.19, PulseAudio 17.0)
local ABSENT = { "can't connect: ", "failed to connect: ", "Could not connect to PipeWire", "Connection failure: " }

function M.run_read_only(runner, steps, call, fail, next_)
	--: is(runner, running.Runner)
	--: is(steps, results.OperationSequence)
	--: is(call, words.Call)
	--: is(fail, Function({ results.ErrorResult }, {}))
	--: is(next_, Function({ String }, {}))
	--: returns()
	running.run_read_only(runner, steps, call, function(trouble)
		local why = trouble.discriminator == "failed" and trouble.error_message or ""
		for _, one in ipairs(ABSENT) do if why:find(one, 1, true) then return fail({ discriminator = "not now", error_message = "there is no sound server: " .. why, retry_after_ms = nil }) end end
		fail(trouble)
	end, next_)
end

return M
