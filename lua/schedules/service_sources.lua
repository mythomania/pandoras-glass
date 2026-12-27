-- What a list of services (schedules.listed_services) is handed of one init system: its services with how each is now, and what changes about them.
--
--   Source:
--     list(told): all services that it knows, also those that don't run, each as it is now
--     follow(follower): those that are new or other than before, and the names of those that are gone. After `started` with can_have_missed_some, list again.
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

--: local Running = results.Running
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
--: Source = {
--:   list = results.ReadOnly(Function({ results.Told(List(Seen)) }, { Running })),
--:   follow = Optional(results.ReadOnly(Function({ results.Follower(Seens) }, { Running }))),
--: }
-- stop: ends following it; nil: it isn't followed
--: Known = {
--:   seen = Seen,
--:   stop = Optional(Function({}, {})),
--: }

-- How many are asked at the same time: each can be a program that is started for it.
local AT_ONCE = 8

function M.of_services(services)
	--: is(services, schedules.Services)
	local known = {} --: is(known, Map(String, Known))
	local followers = {} --: is(followers, List(results.Follower(Seens)))

	local function tell(seen)
		--: is(seen, Seen)
		for _, follower in ipairs({ unpack(followers) }) do follower.heard({ seen = { seen }, gone = {} }) end
	end
	--: is_function(tell, { Seen }, {})

	local again = function(_) end --: is(again, Function({ String }, {}))
	-- The service, with whose changes this asks again how it is.
	local function wrap(service)
		--: is(service, schedules.Service)
		local name = service.name
		local function after(act)
			--: is(act, Function({ results.Told(results.Nothing) }, { Running }))
			return function(told)
				--: is(told, results.Told(results.Nothing))
				return act(function(result)
					told(result)
					again(name)
				end)
			end
		end
		--: is_function(after, { Function({ results.Told(results.Nothing) }, { Running }) }, { Function({ results.Told(results.Nothing) }, { Running }) })
		local at_start = service.at_start
		local own = { name = name, about = service.about, find_state = service.find_state, start = after(service.start), stop = after(service.stop), restart = after(service.restart),
			at_start = at_start and { find_whether = at_start.find_whether, change = function(whether, told)
				--: is(whether, Boolean); is(told, results.Told(results.Nothing))
				return at_start.change(whether, function(result)
					told(result)
					again(name)
				end)
			end } or nil, follow = service.follow }
		--: is(own, schedules.Service)
		return own
	end
	--: is_function(wrap, { schedules.Service }, { schedules.Service })

	-- How a service is now. One that can't be asked is there all the same, with nothing known of it.
	local function look(service, done)
		--: is(service, schedules.Service); is(done, Function({ Seen }, {}))
		service.find_state(function(found)
			local state = found.is == "done" and found.value or nil
			local seen = { service = service, phase = state and state.is_now or nil, since_unix_seconds = state and state.since_unix_seconds or nil, starts = nil } --: is(seen, Seen)
			local at_start = service.at_start
			if not at_start then return done(seen) end
			at_start.find_whether(function(whether)
				if whether.is == "done" then seen.starts = whether.value else end
				done(seen)
			end)
		end)
	end
	--: is_function(look, { schedules.Service, Function({ Seen }, {}) }, {})

	local function is_same(one, other)
		--: is(one, Seen); is(other, Seen)
		return one.phase == other.phase and one.starts == other.starts
	end
	--: is_function(is_same, { Seen, Seen }, { Boolean })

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
		local follow = own.seen.service.follow
		if own.stop or not follow then return end
		local running = follow({ started = function() end, interrupted = function() end, heard = function(state)
			local before = own.seen
			if before.phase == state.is_now then return end
			own.seen = { service = before.service, phase = state.is_now, since_unix_seconds = state.since_unix_seconds, starts = before.starts }
			tell(own.seen)
		end })
		own.stop = running.stop
	end
	--: is_function(hear, { Known }, {})
	local function leave(own)
		--: is(own, Known)
		local stop = own.stop
		own.stop = nil
		if stop then stop() end
	end
	--: is_function(leave, { Known }, {})

	local own = { list = function(told)
		--: is(told, results.Told(List(Seen)))
		local is_over, steps = false, results.steps()
		steps.now(services.list(function(listed)
			if is_over then return end
			if listed.is ~= "done" then
				is_over = true
				return told(listed)
			end
			local all, at, left = listed.value, 1, #listed.value
			local seens = {} --: is(seens, List(Seen))
			local function finish()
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
				told(results.done(seens))
			end
			--: is_function(finish, {}, {})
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
		return { stop = function()
			if is_over then return end
			is_over = true
			steps.running.stop()
			told({ is = "stopped" })
		end }
	end, follow = function(follower)
		--: is(follower, results.Follower(Seens))
		followers[#followers + 1] = follower
		follower.started({ can_have_missed_some = false })
		if #followers == 1 then for _, one in pairs(known) do hear(one) end end
		return { stop = function()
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
--: is_function(M.of_services, { schedules.Services }, { Source })

return M
