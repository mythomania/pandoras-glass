-- What systemd says of one service, as a schedules.service.Service: schedules.systemd_services lists them one by one, and schedules.systemd_service_source all at once, with what changes.
--
--   systemd_service.new(tools, service) -> { units, of }. service: org.freedesktop.systemd1, as for processes.systemd_units. units: the processes.systemd_units of it.
--     of(listed) -> the Service of a unit that `units.list` told, or that is described as it tells them
--   systemd_service.phase_of(active, sub) -> the schedules.service Phase of a unit's ActiveState and SubState; nil: for a state that systemd has and this doesn't know
--   systemd_service.starts(file_state) -> whether a unit with this UnitFileState is started by itself; nil: nobody can choose that
--
-- at_start: whether it's enabled. That it is, systemd keeps as a link in a folder for that; where that can't be written, as in NixOS, changing it fails.
local calls = require("dbus.made.org_freedesktop_systemd1_Manager")
local results = require("results")
local schedules = require("schedules.service")
local services = require("dbus.service")
local systemd_units = require("processes.systemd_units")

local PHASES = { active = "running", reloading = "running", refreshing = "running", activating = "starting", deactivating = "ending", failed = "failed", inactive = "stopped", maintenance = "ending" }
--: is(PHASES, Map(String, schedules.Phase))
-- systemctl(1), is-enabled. All others can't be changed: nobody said where such a one belongs, or somebody forbids it.
local CHOSEN = { enabled = true, disabled = false }
--: is(CHOSEN, Map(String, Boolean))
-- systemd.exec(5), "Process Exit Codes": org.freedesktop.systemd1(5), Result
local WHY = { ["oom-kill"] = "the computer had no memory left", ["start-limit-hit"] = "it ended too often", timeout = "it took too long", watchdog = "it hung", signal = "it was ended by a signal", ["core-dump"] = "it crashed", resources = "it couldn't be started" }
--: is(WHY, Map(String, String))

local M = {}

function M.phase_of(active, sub)
	--: is(active, String); is(sub, String)
	--: returns(Optional(schedules.Phase))
	local now = PHASES[active]
	if now and sub:find("^auto%-restart") then return "waits to try again" end
	return now
end

function M.starts(file_state)
	--: is(file_state, Optional(String))
	--: returns(Optional(Boolean))
	return CHOSEN[file_state or ""]
end

local function state_of(both)
	--: is(both, systemd_units.UnitAndServiceProperties)
	--: returns(Optional(schedules.ServiceState), Optional(String))
	local unit, service = both.unit, both.service
	local result, restarts, now = service.Result, service.NRestarts, M.phase_of(unit.ActiveState or "", unit.SubState or "")
	if not now then return nil, "systemd says that it's " .. (unit.ActiveState or "nothing") end
	local why = nil --: is(why, Optional(String))
	if result and result ~= "success" then
		why = WHY[result] or result
		if result == "exit-code" then why = ("it ended with %d"):format(service.ExecMainStatus or 0) end
	elseif unit.LoadState and unit.LoadState ~= "loaded" then why = unit.LoadState == "masked" and "it was forbidden" or unit.LoadError and unit.LoadError.item2 or unit.LoadState end
	-- One that isn't started again isn't counted by systemd.
	return { is_now = now, why = why, since_unix_seconds = systemd_units.seconds(unit.StateChangeTimestamp), failures = restarts and { discriminator = "counted", count = restarts + (now == "failed" and 1 or 0) } or { discriminator = "nobody counts" } }
end

function M.new(tools, service)
	--: is(tools, results.EventLoop)
	--: is(service, services.Service)
	local units = systemd_units.new(tools, service)

	local function service_of(listed)
		--: is(listed, systemd_units.UnitSummary)
		--: returns(schedules.Service)
		local name, chosen = listed.name, CHOSEN[listed.file_state or ""]
		local function doing(how)
			--: is(how, systemd_units.JobKind)
			--: returns(Function({ results.ResultCallback(results.NoValue) }, { results.Operation }))
			return function(told)
				--: is(told, results.ResultCallback(results.NoValue))
				local steps = results.create_operation_sequence()
				units.run_job(steps, how, name, function(trouble)
					if trouble.discriminator ~= "failed" then return told(trouble) end
					-- The job only knows that it didn't work.
					units.look_service(steps, name, function() told(trouble) end, function(both)
						local state = state_of(both)
						told(results.failed(state and state.why or trouble.error_message))
					end)
				end, function() told(results.success_without_value) end)
				return steps.operation
			end
		end
		local own = { name = name:gsub("%.service$", ""), about = listed.description, find_state = function(told)
			local steps = results.create_operation_sequence()
			units.look_service(steps, name, told, function(both)
				local state, why = state_of(both)
				if state then told(results.success(state)) else told(results.failed(why or "its state is unknown")) end
			end)
			return steps.operation
		end, start = doing("start"), stop = doing("stop"), restart = doing("restart"), at_start = chosen ~= nil and { find_whether = function(told)
			local steps = results.create_operation_sequence()
			units.read_unit_properties(steps, name, told, function(unit) told(results.success(unit.UnitFileState == "enabled")) end)
			return steps.operation
		end, change = function(whether, told)
			--: is(whether, Boolean)
			--: is(told, results.ResultCallback(results.NoValue))
			local steps = results.create_operation_sequence()
			local function reload() units.call(steps, function(to, options, done) return calls.call.Reload(to, options, done) end, told, function() told(results.success_without_value) end) end
			if whether then units.call(steps, function(to, options, done) return calls.call.EnableUnitFiles(to, { name }, false, false, options, done) end, told, reload)
			else units.call(steps, function(to, options, done) return calls.call.DisableUnitFiles(to, { name }, false, options, done) end, told, reload) end
			return steps.operation
		end } or nil, follow = function(follower)
			--: is(follower, results.EventListener(schedules.ServiceState))
			local steady, is_first, last = results.create_order_enforcing_listener(follower), true, nil
			--: is(last, Optional(String))
			local stop = units.follow(name, function(both, why)
				if not both then
					last = nil
					return steady.on_interrupted(why or "it no longer exists")
				end
				local state, unknown = state_of(both)
				if not state then
					last = nil
					return steady.on_interrupted(unknown or "its state is unknown")
				end
				steady.on_started({ can_have_missed_events = not is_first })
				is_first = false
				-- Most of what changes about a unit isn't in its state.
				local text = ("%s %s %s"):format(state.is_now, state.failures.discriminator == "counted" and state.failures.count or 0, state.why or "")
				if text ~= last then
					last = text
					steady.on_event(state)
				end
			end)
			return { cancel = stop }
		end }
		--: is(own, schedules.Service)
		return own
	end

	return { units = units, of = service_of }
end

return M
