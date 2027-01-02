-- What a list of services (schedules.listed_services) is handed of one init system: its services with how each is now, and what changes about them.
--
--   Source:
--     list(told): all services that it knows, also those that don't run, each as it is now
--     follow(follower): those that are new or other than before, and the names of those that are gone. After `started` with can_have_missed_events, list again.
--       nil: it can only be listed again. A source hears of changes only while it's followed
--   Seen: service: the schedules.service Service. phase: nil: nobody says. since_unix_seconds: since when it's in that phase; nil: nobody knows.
--     starts: what its at_start says; nil: that can't be chosen, or nobody says
--   Seens: seen: as they are now. gone: the names (service.name) of those that are no longer there
--
--   service_sources.of_services(services) -> the Source of any schedules.service Services: it asks each service how it is, AT_ONCE at a time, and follows each one
--     that can be followed. After something was done to a service through its row, it's asked again, so that a service without `follow` shows what was done.
--     Services that come or go are only seen by listing again: the interface has nothing that tells them.
local results = require("results")
local schedules = require("schedules.service")

local M = {}

--: local Running = results.Operation
--: Seen = {
--:   service = schedules.Service,
--:   phase = Optional(schedules.Phase),
--:   since_unix_seconds = Optional(Number),
--:   starts = Optional(Boolean),
--: }
--: Seens = {
--:   seen = List(Seen),
--:   gone = List(String),
--: }
local Source = {} --: is_interface(Source)
function Source.list(on_services_listed)
	--: is(on_services_listed, results.ResultCallback(List(Seen)))
	--: returns(Running)
end
Source.follow = {} --: is_interface_field(Source.follow, Optional(Function({ results.EventListener(Seens) }, { Running })))
-- stop: ends following it; nil: it isn't followed
--: Known = {
--:   seen = Seen,
--:   stop = Optional(Function({}, {})),
--: }

-- How many are asked at the same time: each can be a program that is started for it.
local AT_ONCE = 8

function M.of_services(services)
	--: is(services, schedules.Services)
	--: returns(Source)
	local known = {} --: is(known, Map(String, Known))
	local followers = {} --: is(followers, List(results.EventListener(Seens)))

	local function tell(seen)
		--: is(seen, Seen)
		--: returns()
		for _, follower in ipairs({ unpack(followers) }) do follower.on_event({ seen = { seen }, gone = {} }) end
	end

	local again = function(_) end --: is(again, Function({ String }, {}))
	-- The service, with whose changes this asks again how it is.
	local function wrap(service)
		--: is(service, schedules.Service)
		--: returns(schedules.Service)
		local name = service.name
		local function after(act)
			--: is(act, Function({ results.ResultCallback(results.NoValue) }, { Running }))
			--: returns(Function({ results.ResultCallback(results.NoValue) }, { Running }))
			return function(told)
				--: is(told, results.ResultCallback(results.NoValue))
				return act(function(result)
					told(result)
					again(name)
				end)
			end
		end
		local at_start = service.at_start
		local own = { name = name, about = service.about, find_state = service.find_state, start = after(service.start), stop = after(service.stop), restart = after(service.restart),
			at_start = at_start and { find_whether = at_start.find_whether, change = function(whether, told)
				--: is(whether, Boolean); is(told, results.ResultCallback(results.NoValue))
				return at_start.change(whether, function(result)
					told(result)
					again(name)
				end)
			end } or nil, follow = service.follow }
		--: is(own, schedules.Service)
		return own
	end

	-- How a service is now. One that can't be asked is there all the same, with nothing known of it.
	local function look(service, done)
		--: is(service, schedules.Service); is(done, Function({ Seen }, {}))
		--: returns()
		service.find_state(function(found)
			local state = found.discriminator == "done" and found.value or nil
			local seen = { service = service, phase = state and state.is_now or nil, since_unix_seconds = state and state.since_unix_seconds or nil, starts = nil } --: is(seen, Seen)
			local at_start = service.at_start
			if not at_start then return done(seen) end
			at_start.find_whether(function(whether)
				if whether.discriminator == "done" then seen.starts = whether.value else end
				done(seen)
			end)
		end)
	end

	local function is_same(one, other)
		--: is(one, Seen); is(other, Seen)
		--: returns(Boolean)
		return one.phase == other.phase and one.starts == other.starts
	end

	again = function(name)
		local own = known[name]
		if not own then return end
		look(own.seen.service, function(seen)
			local now = known[name]
			if now ~= own or is_same(seen, own.seen) then return end
			own.seen = seen
			tell(seen)
		end)
	end

	local function hear(own)
		--: is(own, Known)
		--: returns()
		local follow = own.seen.service.follow
		if own.stop or not follow then return end
		local running = follow({ on_started = function() end, on_interrupted = function() end, on_event = function(state)
			local before = own.seen
			if before.phase == state.is_now then return end
			own.seen = { service = before.service, phase = state.is_now, since_unix_seconds = state.since_unix_seconds, starts = before.starts }
			tell(own.seen)
		end })
		own.stop = running.cancel
	end
	local function leave(own)
		--: is(own, Known)
		--: returns()
		local stop = own.stop
		own.stop = nil
		if stop then stop() end
	end

	local own = { list = function(told)
		--: is(told, results.ResultCallback(List(Seen)))
		local is_over, steps = false, results.create_operation_sequence()
		steps.set_current_operation(services.list(function(listed)
			if is_over then return end
			if listed.discriminator ~= "done" then
				is_over = true
				return told(listed)
			end
			local all, at, left = listed.value, 1, #listed.value
			local seens = {} --: is(seens, List(Seen))
			local function finish()
				--: returns()
				is_over = true
				local there = {} --: is(there, Set(String))
				for _, seen in ipairs(seens) do
					local name = seen.service.name
					there[name] = true
					local before = known[name]
					if before then before.seen = seen else known[name] = { seen = seen, stop = nil } end
				end
				for name, one in pairs(known) do
					if not there[name] then
						leave(one)
						known[name] = nil
					elseif #followers > 0 then hear(one) end
				end
				told(results.success(seens))
			end
			local go_on = function() end
			go_on = function()
				local i, service = at, all[at]
				if not service then return end
				at = at + 1
				look(wrap(service), function(seen)
					if is_over then return end
					seens[i], left = seen, left - 1
					if left == 0 then finish() else go_on() end
				end)
			end
			if left == 0 then return finish() end
			for _ = 1, AT_ONCE do go_on() end
		end))
		return { cancel = function()
			if is_over then return end
			is_over = true
			steps.operation.cancel()
			told({ discriminator = "stopped" })
		end }
	end, follow = function(follower)
		--: is(follower, results.EventListener(Seens))
		followers[#followers + 1] = follower
		follower.on_started({ can_have_missed_events = false })
		if #followers == 1 then for _, one in pairs(known) do hear(one) end end
		return { cancel = function()
			for i, one in ipairs(followers) do
				if one == follower then
					table.remove(followers, i)
					break
				end
			end
			if #followers == 0 then for _, one in pairs(known) do leave(one) end end
		end }
	end }
	--: is(own, Source)
	return own
end

M.Source = Source
M.service_source_function_effects = {
	[Source.list] = { changes_nothing_observable = true },
	[Source.follow] = { changes_nothing_observable = true },
}
--: is(M.service_source_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
