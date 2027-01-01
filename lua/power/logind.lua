-- logind.find({ tools, service, close, name, uptime_ms }, told) -> a Running: tells the power.power_control.Computer that this runs on, by the logind of systemd (or elogind, which says the same).
--
--   service: org.freedesktop.login1 on the bus of the system, as a dbus.service Service. close(descriptor): closes one. name: of this program, for whoever wants to know who keeps the computer awake
--   uptime_ms(): since the computer was started, with the time that it slept, such as from /proc/uptime. tools.now_ms has to leave that out
--
-- Whether it can sleep is asked once. Somebody can be asked for a password before it does something. What only delays it, such as a program that saves its files, isn't in the way.
local results_from_bus_calls = require("services.results_from_bus_calls")
local calls = require("dbus.calls")
local computers = require("power.power_control")
local libc = require("c.libc")
local manager = require("dbus.made.org_freedesktop_login1_Manager")
local problems = require("dbus.call_errors")
local results = require("results")
local services = require("dbus.service")

local M = {}

--: Options = { tools = results.EventLoop, service = services.Service, close = Function({ libc.Descriptor }, {}), name = String, uptime_ms = Function({}, { Number }) }

local PATH = "/org/freedesktop/login1"
local OPTIONS = { timeout_ms = results_from_bus_calls.CALL_TIMEOUT_MS }
--: is(OPTIONS, services.CallOptions)
-- With time for a password.
local PATIENT = { timeout_ms = 300000, may_ask = true }
--: is(PATIENT, services.CallOptions)
-- Uptimes have hundredths of seconds.
local SHORTEST_SLEEP_MS = 50

function M.find(options, told)
	--: is(options, Options)
	--: is(told, results.ResultCallback(computers.Computer))
	--: returns(results.Operation)
	local tools, object = options.tools, options.service.object(PATH)

	-- what: "sleep" or "shutdown"
	local function unless_kept(steps, what, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(what, String)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({}, {}))
		--: returns()
		results_from_bus_calls.run_call(steps, false, function(done) return manager.call.ListInhibitors(object, OPTIONS, done) end, fail, function(answer)
			local who = {} --: is(who, List(String))
			for _, one in ipairs(answer.inhibitors) do
				if one.item4 == "block" and (":" .. one.item1 .. ":"):find(":" .. what .. ":", 1, true) then who[#who + 1] = one.item2 .. (one.item3 ~= "" and ": " .. one.item3 or "") end
			end
			if #who > 0 then return fail({ discriminator = "not now", error_message = table.concat(who, "; "), retry_after_ms = nil }) end
			next_()
		end)
	end

	local function ending(start)
		--: is(start, Function({ Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}) }, { Function({}, {}) }))
		--: returns(Function({ results.ResultCallback(results.NoValue) }, { results.Operation }))
		return function(hear)
			--: is(hear, results.ResultCallback(results.NoValue))
			local steps = results.create_operation_sequence()
			unless_kept(steps, "shutdown", hear, function() results_from_bus_calls.run_call(steps, true, start, hear, function() hear(results.success_without_value) end) end)
			return steps.operation
		end
	end

	local function sleeping(start)
		--: is(start, Function({ Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}) }, { Function({}, {}) }))
		--: returns(Function({ results.ResultCallback(results.NoValue) }, { results.Operation }))
		return function(hear)
			--: is(hear, results.ResultCallback(results.NoValue))
			local steps, is_over = results.create_operation_sequence(), false
			local stop = function() end
			local function finish(result)
				--: is(result, results.Result(results.NoValue))
				--: returns()
				if is_over then return end
				is_over = true
				stop()
				hear(result)
			end
			unless_kept(steps, "sleep", finish, function()
				local slept, has_begun = options.uptime_ms() - tools.now_ms(), false
				stop = manager.hear.PrepareForSleep(object, function(signal)
					if not signal then return finish({ discriminator = "unclear", error_message = "logind is gone" }) end
					if signal.start then has_begun = true
					elseif has_begun then
						-- logind says the same if the kernel refused.
						if options.uptime_ms() - tools.now_ms() - slept < SHORTEST_SLEEP_MS then return finish(results.failed("it didn't go to sleep, or woke up at once")) end
						finish(results.success_without_value)
					end
				end)
				results_from_bus_calls.run_call(steps, true, start, finish, function()
					if is_over then return end
					steps.set_current_operation({ cancel = function() finish({ discriminator = "unclear", error_message = "it's on its way to sleep" }) end })
				end)
			end)
			return steps.operation
		end
	end

	local function keep_awake(why, hear)
		--: is(why, String)
		--: is(hear, results.ResultCallback(computers.Hold))
		--: returns(results.Operation)
		local steps = results.create_operation_sequence()
		results_from_bus_calls.run_call(steps, true, function(done) return manager.call.Inhibit(object, "idle:sleep:shutdown", options.name, why, "block", OPTIONS, done) end, hear, function(answer)
			local is_held = true
			local hold = { let_go = function(gone)
				--: is(gone, results.ResultCallback(results.NoValue))
				if is_held then options.close(answer.pipe_fd) end
				is_held = false
				return results.deliver_later(tools, gone, results.success_without_value)
			end }
			--: is(hold, computers.Hold)
			hear(results.success(hold))
		end)
		return steps.operation
	end

	local function follow(follower)
		--: is(follower, results.EventListener(computers.Happening))
		--: returns(results.Operation)
		local steady, is_first = results.create_order_enforcing_listener(follower), true
		local sleeps = manager.hear.PrepareForSleep(object, function(signal) if signal then steady.on_event(signal.start and "goes to sleep" or "woke up") end end)
		local turns_off = manager.hear.PrepareForShutdown(object, function(signal) if signal and signal.start then steady.on_event("turns off") end end)
		local there = object.subscribe_to_availability(function(is_there)
			if not is_there then return steady.on_interrupted("logind isn't there") end
			steady.on_started({ can_have_missed_events = not is_first })
			is_first = false
		end)
		return { cancel = function()
			sleeps()
			turns_off()
			there()
		end }
	end

	local steps = results.create_operation_sequence()
	results_from_bus_calls.run_call(steps, false, function(done) return manager.call.CanSuspend(object, OPTIONS, done) end, told, function(suspend)
		results_from_bus_calls.run_call(steps, false, function(done) return manager.call.CanHibernate(object, OPTIONS, done) end, told, function(hibernate)
			-- "challenge": with a password. "na": the computer can't. "no": this user may not
			local function can(result)
				--: is(result, String)
				--: returns(Boolean)
				return result == "yes" or result == "challenge"
			end
			local computer = { turn_off = ending(function(done) return manager.call.PowerOff(object, true, PATIENT, done) end), restart = ending(function(done) return manager.call.Reboot(object, true, PATIENT, done) end),
				sleep = can(suspend.result) and sleeping(function(done) return manager.call.Suspend(object, true, PATIENT, done) end) or nil,
				hibernate = can(hibernate.result) and sleeping(function(done) return manager.call.Hibernate(object, true, PATIENT, done) end) or nil, keep_awake = keep_awake, follow = follow }
			--: is(computer, computers.Computer)
			told(results.success(computer))
		end)
	end)
	return steps.operation
end

return M
