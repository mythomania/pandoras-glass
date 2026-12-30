-- systemd_programs(tools, service) -> the processes.running_program.RunningPrograms that systemd started and looks after, each with all its processes, however they were started:
-- services, and scopes, which are what somebody else started and handed over, such as a desktop's programs. service: org.freedesktop.systemd1, as for processes.systemd_units
--
-- A service is this one only as long as it isn't started again. Asking a service to end ends it for good, also one that is otherwise started again. One that doesn't is ended by systemd itself after a
-- while. That systemd pauses the whole group is exact, unlike what processes.processes does.
local manager = require("dbus.made.org_freedesktop_systemd1_Manager")
local results = require("results")
local running = require("processes.running_program")
local services = require("dbus.service")
local systemd_units = require("processes.systemd_units")
local unit_made = require("dbus.made.org_freedesktop_systemd1_Unit")
local wire = require("dbus.marshaling")

--: Known = { name = String, invocation = String }
-- signal(7)
local KILL = 9

return function(tools, service)
	--: is(tools, results.EventLoop)
	--: is(service, services.Service)
	local units = systemd_units.new(tools, service)
	local knowns = weak_map() --: is(knowns, Map(running.RunningProgram, Known))

	local function use_of(processor, memory, read, written)
		--: is(processor, Optional(wire.Integer64))
		--: is(memory, Optional(wire.Integer64))
		--: is(read, Optional(wire.Integer64))
		--: is(written, Optional(wire.Integer64))
		--: returns(results.Result(running.Use))
		local nanoseconds, bytes = systemd_units.number(processor), systemd_units.number(memory)
		if not bytes then return results.failed("systemd doesn't measure this one") end
		local use = { processor_seconds = nanoseconds and nanoseconds / 1e9, memory_bytes = bytes, read_bytes = systemd_units.number(read), written_bytes = systemd_units.number(written) } --: is(use, running.Use)
		return results.success(use)
	end

	local function program_of(unit, name, invocation)
		--: is(unit, unit_made.Properties)
		--: is(name, String)
		--: is(invocation, String)
		--: returns(running.RunningProgram)
		-- next(nil) if it isn't there any more
		local function look(steps, fail, next_)
			--: is(steps, results.OperationSequence)
			--: is(fail, Function({ results.ErrorResult }, {}))
			--: is(next_, Function({ Optional(unit_made.Properties) }, {}))
			--: returns()
			units.read_unit_properties(steps, name, fail, function(now)
				if now.InvocationID ~= invocation or now.ActiveState == "inactive" or now.ActiveState == "failed" then return next_(nil) end
				next_(now)
			end)
		end
		local function ending(told, begun)
			--: is(told, results.ResultCallback(results.NoValue))
			--: is(begun, Optional(Function({ results.OperationSequence }, {})))
			--: returns(results.Operation)
			local steps = results.create_operation_sequence()
			look(steps, told, function(now)
				if not now then return told(results.success_without_value) end
				local function stop() units.run_job(steps, "stop", name, told, function() told(results.success_without_value) end, begun and function() begun(results.create_operation_sequence()) end) end
				if now.FreezerState == "running" then return stop() end
				units.call(steps, function(to, options, done) return manager.call.ThawUnit(to, name, options, done) end, told, stop)
			end)
			return steps.operation
		end
		-- Freezing what is frozen is an error to systemd.
		local function changing(from, change)
			--: is(from, String)
			--: is(change, Function({ results.OperationSequence, results.ResultCallback(results.NoValue) }, {}))
			--: returns(Function({ results.ResultCallback(results.NoValue) }, { results.Operation }))
			return function(told)
				--: is(told, results.ResultCallback(results.NoValue))
				local steps = results.create_operation_sequence()
				look(steps, told, function(now)
					if not now then return told(results.failed("it has ended")) end
					if now.FreezerState ~= from then return told(results.success_without_value) end
					change(steps, told)
				end)
				return steps.operation
			end
		end

		local program = { name = name:gsub("%.service$", ""):gsub("%.scope$", ""), command = nil, started_at_unix_seconds = systemd_units.seconds(unit.InactiveExitTimestamp), find_state = function(told)
			local steps = results.create_operation_sequence()
			look(steps, told, function(now)
				local state = "ended" --: is(state, running.State)
				if now then state = now.FreezerState == "running" and "running" or "paused" end
				told(results.success(state))
			end)
			return steps.operation
		end, measure = function(told)
			local steps = results.create_operation_sequence()
			look(steps, told, function(now)
				if not now then return told(results.failed("it has ended")) end
				if name:find("%.service$") then
					return units.look_service(steps, name, told, function(both)
						local own = both.service
						told(use_of(own.CPUUsageNSec, own.MemoryCurrent, own.IOReadBytes, own.IOWriteBytes))
					end)
				end
				units.look_scope(steps, name, told, function(own) told(use_of(own.CPUUsageNSec, own.MemoryCurrent, own.IOReadBytes, own.IOWriteBytes)) end)
			end)
			return steps.operation
		end, pausing = unit.CanFreeze and { pause = changing("running", function(steps, told)
			units.call(steps, function(to, options, done) return manager.call.FreezeUnit(to, name, options, done) end, told, function() told(results.success_without_value) end)
		end), go_on = changing("frozen", function(steps, told)
			units.call(steps, function(to, options, done) return manager.call.ThawUnit(to, name, options, done) end, told, function() told(results.success_without_value) end)
		end) } or nil, ask_to_end = function(told) return ending(told, nil) end, end_now = function(told)
			-- Stopped as well, or systemd starts it again.
			return ending(told, function(steps)
				units.call(steps, function(to, options, done) return manager.call.KillUnit(to, name, "all", KILL, options, done) end, function() end, function() end)
			end)
		end, is_same_as = function(other)
			local theirs = knowns[other]
			return theirs ~= nil and theirs.name == name and theirs.invocation == invocation
		end }
		--: is(program, running.RunningProgram)
		knowns[program] = { name = name, invocation = invocation }
		return program
	end

	return { list = function(told)
		--: is(told, results.ResultCallback(List(running.RunningProgram)))
		local steps, names, all = results.create_operation_sequence(), {}, {}
		--: is(names, List(String)); is(all, List(running.RunningProgram))
		local function next_one()
			--: returns()
			local name = table.remove(names, 1)
			if not name then return told(results.success(all)) end
			units.read_unit_properties(steps, name, told, function(unit)
				local invocation, id = unit.InvocationID, unit.Id
				-- One that did its work and counts as active without a process (RemainAfterExit) doesn't run.
				if id == name and invocation and (unit.ActiveState == "active" or unit.ActiveState == "deactivating" or unit.ActiveState == "activating") and unit.SubState ~= "exited" and unit.SubState ~= "auto-restart" then all[#all + 1] = program_of(unit, name, invocation) end
				next_one()
			end)
		end
		units.list_loaded(steps, { "*.service", "*.scope" }, told, function(found)
			for _, one in ipairs(found) do if one.item4 ~= "inactive" and one.item4 ~= "failed" and one.item5 ~= "exited" then names[#names + 1] = one.item1 end end
			next_one()
		end)
		return steps.operation
	end }
end
