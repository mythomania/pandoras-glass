-- virtual_computer(tools, conversation) -> the power.power_control.Computer that is a virtual machine of QEMU. conversation: of processes.qmp
--
-- QEMU presses the power button, and what is in the machine decides what comes of it: a machine without a system that knows the button never turns off, and stopping only stops
-- waiting. It has no button for sleep, so that isn't there, but it says when the machine sleeps. Restarting is turning off, waiting, and turning on, so that programs in it are asked first, as
-- everywhere: QEMU's own reset doesn't do that. One that was started to stay after it's off (-no-shutdown) stays, any other is gone.
local computers = require("power.power_control")
local qmp = require("processes.qmp")
local results = require("results")

local HAPPENINGS = { SUSPEND = "goes to sleep", SUSPEND_DISK = "goes to sleep", WAKEUP = "woke up", POWERDOWN = "turns off" }
--: is(HAPPENINGS, Map(String, computers.Happening))

return function(tools, conversation)
	--: is(tools, results.EventLoop)
	--: is(conversation, qmp.Conversation)
	-- Presses the button, and next once it's off.
	local function press(steps, told, next_)
		--: is(steps, results.OperationSequence)
		--: is(told, results.ResultCallback(results.NoValue))
		--: is(next_, Function({}, {}))
		--: returns()
		local is_over, was_pressed = false, false
		local stop_following = function() end
		local function finish(f)
			--: is(f, Function({}, {}))
			--: returns()
			if is_over then return end
			is_over = true
			stop_following()
			f()
		end
		stop_following = conversation.follow(function(event) if event == "SHUTDOWN" and was_pressed then finish(next_) end end,
			function() if was_pressed then finish(next_) end end)
		was_pressed = true
		conversation.ask(steps, "system_powerdown", {}, true, function(trouble) finish(function() told(trouble) end) end, function()
			steps.set_current_operation({ cancel = function() finish(function() told({ discriminator = "unclear", error_message = "the button was pressed, and it may still turn off" }) end) end })
		end)
	end

	return { turn_off = function(told)
		--: is(told, results.ResultCallback(results.NoValue))
		local steps = results.create_operation_sequence()
		-- One that sleeps doesn't hear the button.
		press(steps, told, function() told(results.success_without_value) end)
		return steps.operation
	end, restart = function(told)
		--: is(told, results.ResultCallback(results.NoValue))
		local steps = results.create_operation_sequence()
		local function set(whether, fail, next_)
			--: is(whether, String)
			--: is(fail, results.ResultCallback(results.NoValue))
			--: is(next_, Function({}, {}))
			--: returns()
			conversation.ask(steps, "set-action", { shutdown = whether }, true, fail, function() next_() end)
		end
		set("pause", told, function()
			press(steps, function(result)
				-- As before, or it would stay once somebody turns it off.
				conversation.ask(results.create_operation_sequence(), "set-action", { shutdown = "poweroff" }, true, function() end, function() end)
				told(result)
			end, function()
				conversation.ask(steps, "system_reset", {}, true, told, function()
					set("poweroff", told, function() conversation.ask(steps, "cont", {}, true, told, function() told(results.success_without_value) end) end)
				end)
			end)
		end)
		return steps.operation
	end, sleep = nil, hibernate = nil, keep_awake = nil, follow = function(follower)
		--: is(follower, results.EventListener(computers.Happening))
		local steady, is_stopped, is_first = results.create_order_enforcing_listener(follower), false, true
		local again = function() end
		local function fail(why)
			--: is(why, String)
			--: returns()
			if is_stopped then return end
			steady.on_interrupted(why)
			tools.schedule(again, tools.now_ms() + 1000)
		end
		local stop = conversation.follow(function(event)
			local what = HAPPENINGS[event]
			if what then steady.on_event(what) end
		end, fail)
		again = function()
			conversation.ask(results.create_operation_sequence(), "query-status", {}, false, function(trouble) fail(results.error_message_from_result(trouble)) end, function()
				if is_stopped then return end
				steady.on_started({ can_have_missed_events = not is_first })
				is_first = false
			end)
		end
		again()
		return { cancel = function()
			is_stopped = true
			stop()
			tools.schedule(again, nil)
		end }
	end }
end
