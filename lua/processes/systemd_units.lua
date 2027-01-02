-- What systemd says of its units and does with them, for the impls of several interfaces: processes.systemd and schedules.systemd.
--
--   systemd_units.new(tools, service) -> the functions below. service: org.freedesktop.systemd1 on a bus, that of the system or that of a user, as a dbus.service Service; whoever has less than all of it gets
--     what they may
--   list(steps, pattern, fail, next): next(list of Listed), with those that are only files; pattern: "*.service". Not those that are only a pattern for others ("getty@.service")
--   list_loaded(steps, patterns, fail, next): next(what ListUnitsByPatterns tells): those that systemd has in memory
--   look(steps, name, fail, next): next(Unit properties)
--   look_service(steps, name, fail, next): next(both). look_scope, look_timer: next(what only a scope or a timer has)
--   run_job(steps, how, name, fail, next): how: "start", "stop" or "restart": next() once that is done. It takes as long as the unit does
--   call(steps, start, fail, next): start(manager, options, done): any other call to the manager that changes something
--   follow(name, tell) -> stop: tell(both, why) whenever anything about it changed
--   seconds(whole): of a time or a duration in microseconds, or nil for what systemd has for "none"
local results_from_bus_calls = require("services.results_from_bus_calls")
local live = require("dbus.mirrored_objects")
local manager = require("dbus.made.org_freedesktop_systemd1_Manager")
local problems = require("dbus.call_errors")
local results = require("results")
local scope_made = require("dbus.made.org_freedesktop_systemd1_Scope")
local service_made = require("dbus.made.org_freedesktop_systemd1_Service")
local services = require("dbus.service")
local timer_made = require("dbus.made.org_freedesktop_systemd1_Timer")
local unit_made = require("dbus.made.org_freedesktop_systemd1_Unit")
local wire = require("dbus.marshaling")

local M = {}

--: UnitSummary = { name = String, description = Optional(String), is_active = Boolean, file_state = Optional(String) }
--: UnitAndServiceProperties = { unit = unit_made.Properties, service = service_made.Properties }
--: JobKind = OneOf("start", "stop", "restart")

local PATH = "/org/freedesktop/systemd1"
local OPTIONS = { timeout_ms = results_from_bus_calls.CALL_TIMEOUT_MS }
--: is(OPTIONS, services.CallOptions)
-- org.freedesktop.systemd1(5), JobRemoved
local WHY = { canceled = "it was canceled by another request", timeout = "it took too long", dependency = "one of its dependencies failed", skipped = "it doesn't apply here", failed = "it failed" }
--: is(WHY, Map(String, String))
-- UINT64_MAX stands for none, and 0 for a time that wasn't yet.
local NONE = 2 ^ 63

function M.number(whole)
	--: is(whole, Optional(wire.Integer64))
	--: returns(Optional(Number))
	local number = whole and tonumber(whole)
	if not number or number >= NONE then return nil end
	return number
end
function M.seconds(whole)
	--: is(whole, Optional(wire.Integer64))
	--: returns(Optional(Number))
	local number = M.number(whole)
	return number and number > 0 and number / 1e6 or nil
end

-- What a generated `follow` tells first, and no more of it.
function M.once(steps, follow, fail, next_)
	--: is(steps, results.OperationSequence)
	--: is(follow, Function({ Function({ Optional(T), Optional(problems.Problem) }, {}) }, { live.MirrorSubscription }))
	--: is(fail, Function({ results.ErrorResult }, {}))
	--: is(next_, Function({ T }, {}))
	--: returns()
	results_from_bus_calls.run_call(steps, false, function(done)
		local stop, is_told = function() end, false
		local own = follow(function(all, problem)
			if is_told then return end
			is_told = true
			stop()
			done(all, problem)
		end)
		stop = own.stop
		return own.stop
	end, fail, next_)
end

function M.new(tools, service)
	--: is(tools, results.EventLoop)
	--: is(service, services.Service)
	local own, object = {}, service.object(PATH)
	-- Without it, it tells nobody of changes.
	local function subscribe() manager.call.Subscribe(object, OPTIONS, function() end) end
	object.subscribe_to_availability(function(is_there) if is_there then subscribe() end end)

	function own.list(steps, pattern, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(pattern, String)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ List(UnitSummary) }, {}))
		--: returns()
		results_from_bus_calls.run_call(steps, false, function(done) return manager.call.ListUnitsByPatterns(object, {}, { pattern }, OPTIONS, done) end, fail, function(loaded)
			results_from_bus_calls.run_call(steps, false, function(done) return manager.call.ListUnitFilesByPatterns(object, {}, { pattern }, OPTIONS, done) end, fail, function(files)
				local all, by_name = {}, {}
				--: is(all, List(UnitSummary)); is(by_name, Map(String, UnitSummary))
				for _, one in ipairs(loaded.units) do
					-- "not-found": only something else has its name in it.
					if one.item3 ~= "not-found" then
						local listed = { name = one.item1, description = one.item2 ~= one.item1 and one.item2 or nil, is_active = one.item4 == "active", file_state = nil } --: is(listed, UnitSummary)
						all[#all + 1], by_name[one.item1] = listed, listed
					end
				end
				for _, one in ipairs(files.unit_files) do
					local name = one.item1:match("[^/]*$") or ""
					local known = by_name[name]
					if known then known.file_state = one.item2
					elseif not name:find("@.", 1, true) and one.item2 ~= "alias" then all[#all + 1] = { name = name, description = nil, is_active = false, file_state = one.item2 } end
				end
				next_(all)
			end)
		end)
	end

	function own.list_loaded(steps, patterns, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(patterns, List(String))
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ List(manager.Struct_ssssssouso) }, {}))
		--: returns()
		results_from_bus_calls.run_call(steps, false, function(done) return manager.call.ListUnitsByPatterns(object, {}, patterns, OPTIONS, done) end, fail, function(loaded) next_(loaded.units) end)
	end

	-- One that isn't loaded is, for that.
	local function find(steps, name, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(name, String)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ services.ObjectProxy }, {}))
		--: returns()
		results_from_bus_calls.run_call(steps, false, function(done) return manager.call.LoadUnit(object, name, OPTIONS, done) end, fail, function(answer) next_(service.object(answer.unit)) end)
	end
	function own.read_unit_properties(steps, name, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(name, String)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ unit_made.Properties }, {}))
		--: returns()
		find(steps, name, fail, function(unit) M.once(steps, function(tell) return unit_made.follow(unit, OPTIONS, tell) end, fail, next_) end)
	end
	function own.look_scope(steps, name, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(name, String)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ scope_made.Properties }, {}))
		--: returns()
		find(steps, name, fail, function(unit) M.once(steps, function(tell) return scope_made.follow(unit, OPTIONS, tell) end, fail, next_) end)
	end
	function own.look_timer(steps, name, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(name, String)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ timer_made.Properties }, {}))
		--: returns()
		find(steps, name, fail, function(unit) M.once(steps, function(tell) return timer_made.follow(unit, OPTIONS, tell) end, fail, next_) end)
	end
	function own.look_service(steps, name, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(name, String)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ UnitAndServiceProperties }, {}))
		--: returns()
		find(steps, name, fail, function(unit)
			M.once(steps, function(tell) return service_made.follow(unit, OPTIONS, tell) end, fail, function(about)
				M.once(steps, function(tell) return unit_made.follow(unit, OPTIONS, tell) end, fail, function(all) next_({ unit = all, service = about }) end)
			end)
		end)
	end

	function own.call(steps, start, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(start, Function({ services.ObjectProxy, services.CallOptions, Function({ Optional(T), Optional(problems.Problem) }, {}) }, { Function({}, {}) }))
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ T }, {}))
		--: returns()
		results_from_bus_calls.run_call(steps, true, function(done) return start(object, OPTIONS, done) end, fail, next_)
	end

	-- begun(): once it's under way.
	function own.run_job(steps, how, name, fail, next_, begun)
		--: is(steps, results.OperationSequence)
		--: is(how, JobKind)
		--: is(name, String)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({}, {}))
		--: is(begun, Optional(Function({}, {})))
		--: returns()
		-- It can end before the answer that says which it is.
		local job, ended, is_over = nil, {}, false
		--: is(job, Optional(String)); is(ended, Map(String, String))
		local stop = function() end
		local function finish(result)
			--: is(result, String)
			--: returns()
			if is_over then return end
			is_over = true
			stop()
			if result == "done" then next_() else fail(results.failed(WHY[result] or result)) end
		end
		stop = manager.hear.JobRemoved(object, function(signal, problem)
			if is_over then return end
			if not signal then
				is_over = true
				return fail(results_from_bus_calls.error_result_from_problem(problem, true))
			end
			ended[signal.job] = signal.result
			if signal.job == job then finish(signal.result) end
		end)
		local function lost(trouble)
			--: is(trouble, results.ErrorResult)
			--: returns()
			is_over = true
			stop()
			fail(trouble)
		end
		local function took(path)
			--: is(path, String)
			--: returns()
			job = path
			local result = ended[path]
			if begun then begun() end
			if result then return finish(result) end
			steps.set_current_operation({ cancel = function() if not is_over then lost({ discriminator = "unclear", error_message = "it goes on, and nobody waits for it any more" }) end end })
		end
		if how == "start" then own.call(steps, function(to, options, done) return manager.call.StartUnit(to, name, "replace", options, done) end, lost, function(answer) took(answer.job) end)
		elseif how == "stop" then own.call(steps, function(to, options, done) return manager.call.StopUnit(to, name, "replace", options, done) end, lost, function(answer) took(answer.job) end)
		else own.call(steps, function(to, options, done) return manager.call.RestartUnit(to, name, "replace", options, done) end, lost, function(answer) took(answer.job) end) end
	end

	function own.follow(name, tell)
		--: is(name, String)
		--: is(tell, Function({ Optional(UnitAndServiceProperties), Optional(String) }, {}))
		--: returns(Function({}, {}))
		local is_stopped, stops, steps = false, {}, results.create_operation_sequence()
		--: is(stops, List(Function({}, {})))
		local begin = function() end
		local function fail(why)
			--: is(why, String)
			--: returns()
			if is_stopped then return end
			for _, one in ipairs(stops) do one() end
			stops = {}
			tell(nil, why)
			tools.schedule(begin, tools.now_ms() + 1000)
		end
		begin = function()
			find(steps, name, function(trouble) fail(results.error_message_from_result(trouble)) end, function(object_of_unit)
				if is_stopped then return end
				local unit, about = nil, nil --: is(unit, Optional(unit_made.Properties)); is(about, Optional(service_made.Properties))
				local function both()
					local one, other = unit, about
					if one and other then tell({ unit = one, service = other }, nil) end
				end
				local first = unit_made.follow(object_of_unit, OPTIONS, function(all, problem)
					if not all then return fail(problem and problem.text or "it no longer exists") end
					unit = all
					both()
				end)
				local second = service_made.follow(object_of_unit, OPTIONS, function(all, problem)
					if not all then return fail(problem and problem.text or "it no longer exists") end
					about = all
					both()
				end)
				stops = { first.stop, second.stop }
			end)
		end
		begin()
		return function()
			is_stopped = true
			tools.schedule(begin, nil)
			steps.operation.cancel()
			for _, one in ipairs(stops) do one() end
		end
	end

	return own
end

return M
