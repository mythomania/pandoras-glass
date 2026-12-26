-- logind.find({ tools, service, close, name, uptime_ms }, told) -> a Running: tells the power.computer.Computer that this runs on, by the logind of systemd (or elogind, which says the same).
--
--   service: org.freedesktop.login1 on the bus of the system, as a dbus.service Service. close(descriptor): closes one. name: of this program, for whoever wants to know who keeps the computer awake
--   uptime_ms(): since the computer was started, with the time that it slept, such as from /proc/uptime. tools.now_ms has to leave that out
--
-- Whether it can sleep is asked once. Somebody can be asked for a password before it does something. What only delays it, such as a program that saves its files, isn't in the way.
local bus_outcomes = require("services.bus_outcomes")
local calls = require("dbus.calls")
local computers = require("power.computer")
local libc = require("c.libc")
local manager = require("dbus.made.org_freedesktop_login1_Manager")
local problems = require("dbus.problems")
local results = require("results")
local services = require("dbus.service")

local M = {}

--: Options = { tools = results.Tools, service = services.Service, close = Function({ libc.Descriptor }, {}), name = String, uptime_ms = Function({}, { Number }) }

local PATH = "/org/freedesktop/login1"
local OPTIONS = { within = bus_outcomes.WITHIN_MS }
--: is(OPTIONS, services.Options)
-- With time for a password.
local PATIENT = { within = 300000, may_ask = true }
--: is(PATIENT, services.Options)
-- Uptimes have hundredths of seconds.
local SHORTEST_SLEEP_MS = 50

function M.find(options, told)
	--: is(options, Options)
	--: is(told, results.Told(computers.Computer))
	local tools, object = options.tools, options.service.object(PATH)

	-- what: "sleep" or "shutdown"
	local function unless_kept(steps, what, fail, next_)
		--: is(steps, results.Steps)
		--: is(what, String)
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({}, {}))
		bus_outcomes.ask(steps, false, function(done) return manager.call.ListInhibitors(object, OPTIONS, done) end, fail, function(answer)
			local who = {} --: is(who, List(String))
			for _, one in ipairs(answer.inhibitors) do
				if one.item4 == "block" and (":" .. one.item1 .. ":"):find(":" .. what .. ":", 1, true) then who[#who + 1] = one.item2 .. (one.item3 ~= "" and ": " .. one.item3 or "") end
			end
			if #who > 0 then return fail({ is = "not now", why = table.concat(who, "; "), again_in_ms = nil }) end
			next_()
		end)
	end
	--: is_function(unless_kept, { results.Steps, String, Function({ results.Trouble }, {}), Function({}, {}) }, {})

	local function ending(start)
		--: is(start, Function({ Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}) }, { Function({}, {}) }))
		return function(hear)
			--: is(hear, results.Told(results.Nothing))
			local steps = results.steps()
			unless_kept(steps, "shutdown", hear, function() bus_outcomes.ask(steps, true, start, hear, function() hear(results.nothing) end) end)
			return steps.running
		end
	end
	--: is_function(ending, { Function({ Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}) }, { Function({}, {}) }) }, { Function({ results.Told(results.Nothing) }, { results.Running }) })

	local function sleeping(start)
		--: is(start, Function({ Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}) }, { Function({}, {}) }))
		return function(hear)
			--: is(hear, results.Told(results.Nothing))
			local steps, is_over = results.steps(), false
			local stop = function() end
			local function finish(result)
				--: is(result, results.Result(results.Nothing))
				if is_over then return end
				is_over = true
				stop()
				hear(result)
			end
			--: is_function(finish, { results.Result(results.Nothing) }, {})
			unless_kept(steps, "sleep", finish, function()
				local slept, has_begun = options.uptime_ms() - tools.now_ms(), false
				stop = manager.hear.PrepareForSleep(object, function(signal)
					if not signal then return finish({ is = "unclear", why = "logind is gone" }) end
					if signal.start then has_begun = true
					elseif has_begun then
						-- logind says the same if the kernel refused.
						if options.uptime_ms() - tools.now_ms() - slept < SHORTEST_SLEEP_MS then return finish(results.failed("it didn't go to sleep, or woke up at once")) end
						finish(results.nothing)
					end
				end)
				bus_outcomes.ask(steps, true, start, finish, function()
					if is_over then return end
					steps.now({ stop = function() finish({ is = "unclear", why = "it's on its way to sleep" }) end })
				end)
			end)
			return steps.running
		end
	end
	--: is_function(sleeping, { Function({ Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}) }, { Function({}, {}) }) }, { Function({ results.Told(results.Nothing) }, { results.Running }) })

	local function keep_awake(why, hear)
		--: is(why, String)
		--: is(hear, results.Told(computers.Hold))
		local steps = results.steps()
		bus_outcomes.ask(steps, true, function(done) return manager.call.Inhibit(object, "idle:sleep:shutdown", options.name, why, "block", OPTIONS, done) end, hear, function(answer)
			local is_held = true
			local hold = { let_go = function(gone)
				--: is(gone, results.Told(results.Nothing))
				if is_held then options.close(answer.pipe_fd) end
				is_held = false
				return results.later(tools, gone, results.nothing)
			end }
			--: is(hold, computers.Hold)
			hear(results.done(hold))
		end)
		return steps.running
	end
	--: is_function(keep_awake, { String, results.Told(computers.Hold) }, { results.Running })

	local function follow(follower)
		--: is(follower, results.Follower(computers.Happening))
		local steady, is_first = results.steady(follower), true
		local sleeps = manager.hear.PrepareForSleep(object, function(signal) if signal then steady.heard(signal.start and "goes to sleep" or "woke up") end end)
		local turns_off = manager.hear.PrepareForShutdown(object, function(signal) if signal and signal.start then steady.heard("turns off") end end)
		local there = object.there(function(is_there)
			if not is_there then return steady.interrupted("logind isn't there") end
			steady.started({ can_have_missed_some = not is_first })
			is_first = false
		end)
		return { stop = function()
			sleeps()
			turns_off()
			there()
		end }
	end
	--: is_function(follow, { results.Follower(computers.Happening) }, { results.Running })

	local steps = results.steps()
	bus_outcomes.ask(steps, false, function(done) return manager.call.CanSuspend(object, OPTIONS, done) end, told, function(suspend)
		bus_outcomes.ask(steps, false, function(done) return manager.call.CanHibernate(object, OPTIONS, done) end, told, function(hibernate)
			-- "challenge": with a password. "na": the computer can't. "no": this user may not
			local function can(result)
				--: is(result, String)
				return result == "yes" or result == "challenge"
			end
			local computer = { turn_off = ending(function(done) return manager.call.PowerOff(object, true, PATIENT, done) end), restart = ending(function(done) return manager.call.Reboot(object, true, PATIENT, done) end),
				sleep = can(suspend.result) and sleeping(function(done) return manager.call.Suspend(object, true, PATIENT, done) end) or nil,
				hibernate = can(hibernate.result) and sleeping(function(done) return manager.call.Hibernate(object, true, PATIENT, done) end) or nil, keep_awake = keep_awake, follow = follow }
			--: is(computer, computers.Computer)
			told(results.done(computer))
		end)
	end)
	return steps.running
end
--: is_function(M.find, { Options, results.Told(computers.Computer) }, { results.Running })

return M
