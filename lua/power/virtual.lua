-- virtual_computer(tools, conversation) -> the power.computer.Computer that is a virtual machine of QEMU. conversation: of running.qmp
--
-- QEMU presses the power button, and what is in the machine decides what comes of it: a machine without a system that knows the button never turns off, and stopping only stops
-- waiting. It has no button for sleep, so that isn't there, but it says when the machine sleeps. Restarting is turning off, waiting, and turning on, so that programs in it are asked first, as
-- everywhere: QEMU's own reset doesn't do that. One that was started to stay after it's off (-no-shutdown) stays, any other is gone.
local computers = require("power.computer")
local qmp = require("running.qmp")
local results = require("results")

local HAPPENINGS = { SUSPEND = "goes to sleep", SUSPEND_DISK = "goes to sleep", WAKEUP = "woke up", POWERDOWN = "turns off" }
--: is(HAPPENINGS, Map(String, computers.Happening))

return function(tools, conversation)
	--: is(tools, results.Tools)
	--: is(conversation, qmp.Conversation)
	-- Presses the button, and next once it's off.
	local function press(steps, told, next_)
		--: is(steps, results.Steps)
		--: is(told, results.Told(results.Nothing))
		--: is(next_, Function({}, {}))
		local is_over, was_pressed = false, false
		local stop_following = function() end
		local function finish(f)
			--: is(f, Function({}, {}))
			if is_over then return end
			is_over = true
			stop_following()
			f()
		end
		stop_following = conversation.follow(function(event) if event == "SHUTDOWN" and was_pressed then finish(next_) end end,
			function() if was_pressed then finish(next_) end end)
		was_pressed = true
		conversation.ask(steps, "system_powerdown", {}, true, function(trouble) finish(function() told(trouble) end) end, function()
			steps.now({ stop = function() finish(function() told({ is = "unclear", why = "the button was pressed, and it may still turn off" }) end) end })
		end)
	end
	--: is_function(press, { results.Steps, results.Told(results.Nothing), Function({}, {}) }, {})

	return { turn_off = function(told)
		--: is(told, results.Told(results.Nothing))
		local steps = results.steps()
		-- One that sleeps doesn't hear the button.
		press(steps, told, function() told(results.nothing) end)
		return steps.running
	end, restart = function(told)
		--: is(told, results.Told(results.Nothing))
		local steps = results.steps()
		local function set(whether, fail, next_)
			--: is(whether, String)
			--: is(fail, results.Told(results.Nothing))
			--: is(next_, Function({}, {}))
			conversation.ask(steps, "set-action", { shutdown = whether }, true, fail, function() next_() end)
		end
		--: is_function(set, { String, results.Told(results.Nothing), Function({}, {}) }, {})
		set("pause", told, function()
			press(steps, function(result)
				-- As before, or it would stay once somebody turns it off.
				conversation.ask(results.steps(), "set-action", { shutdown = "poweroff" }, true, function() end, function() end)
				told(result)
			end, function()
				conversation.ask(steps, "system_reset", {}, true, told, function()
					set("poweroff", told, function() conversation.ask(steps, "cont", {}, true, told, function() told(results.nothing) end) end)
				end)
			end)
		end)
		return steps.running
	end, sleep = nil, hibernate = nil, keep_awake = nil, follow = function(follower)
		--: is(follower, results.Follower(computers.Happening))
		local steady, is_stopped, is_first = results.steady(follower), false, true
		local again = function() end
		local function fail(why)
			--: is(why, String)
			if is_stopped then return end
			steady.interrupted(why)
			tools.wake(again, tools.now_ms() + 1000)
		end
		local stop = conversation.follow(function(event)
			local what = HAPPENINGS[event]
			if what then steady.heard(what) end
		end, fail)
		again = function()
			conversation.ask(results.steps(), "query-status", {}, false, function(trouble) fail(results.why(trouble)) end, function()
				if is_stopped then return end
				steady.started({ can_have_missed_some = not is_first })
				is_first = false
			end)
		end
		again()
		return { stop = function()
			is_stopped = true
			stop()
			tools.wake(again, nil)
		end }
	end }
end
