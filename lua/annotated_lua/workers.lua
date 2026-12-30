-- Checks files in several processes at once, so that their results are kept before one process checks them all.
--
-- Nothing that is printed comes from here: each process checks the files that it is told and keeps the results as any
-- run does, and whoever started them finds them kept, or checks a file itself. So an order that is wrong, a process
-- that fails or a file that two of them check can only cost time.
--
-- workers(started, count, paths, requires_of): started: of starting.lua, see `start_workers` there. paths: the files to
--   check. requires_of(path) -> the paths that it seems to require: more or fewer than it does are both allowed
-- A process is told a file once those that it seems to require are done, so it finds them kept and walks that one alone.
--: StartedWorkers = { send = Function({ Number, String }, {}), receive = Function({}, { Optional(Number), Optional(String) }), stop = Function({}, {}) }
local function check_all(started, count, paths, requires_of)
	--: is(started, StartedWorkers); is(count, Number); is(paths, List(String))
	--: is(requires_of, Function({ String }, { List(String) }))
	--: returns()
	-- order: all files that are reached. needs[path]: how many that it requires aren't done. after[path]: those that require it
	local order, needs, after = {}, {}, {}
	--: is(order, List(String)); is(needs, Map(String, Number)); is(after, Map(String, List(String)))
	for _, path in ipairs(paths) do
		if not needs[path] then
			needs[path], order[#order + 1] = 0, path
		end
	end
	local at = 1
	local path = order[at]
	while path do
		local seen = {} --: is(seen, Set(String))
		for _, other in ipairs(requires_of(path)) do
			if other ~= path and not seen[other] then
				seen[other] = true
				if not needs[other] then
					needs[other], order[#order + 1] = 0, other
				end
				needs[path] = (needs[path] or 0) + 1
				local waiting = after[other] or {}
				waiting[#waiting + 1] = path
				after[other] = waiting
			end
		end
		at = at + 1
		path = order[at]
	end

	-- ready: those that can be told, from `first` on. given[path]: it was told to a process
	local ready, first, given, left = {}, 1, {}, #order
	--: is(ready, List(String)); is(given, Set(String))
	for _, path in ipairs(order) do
		if needs[path] == 0 then
			ready[#ready + 1] = path
		end
	end
	-- idle: the processes that wait. doing[index]: the file that one checks
	local idle, doing, busy, next_stuck = {}, {}, 0, 1
	--: is(idle, List(Number)); is(doing, Map(Number, String))
	for index = count, 1, -1 do
		idle[#idle + 1] = index
	end
	local function tell()
		while #idle > 0 and left > 0 do
			local path = ready[first]
			if path then
				first = first + 1
			elseif busy == 0 then
				-- The files that are left seem to require each other. Whoever gets one walks what it needs.
				path = order[next_stuck]
				while path and given[path] do
					next_stuck = next_stuck + 1
					path = order[next_stuck]
				end
			else
				return
			end
			if not path then
				return
			end
			local index = not given[path] and idle[#idle]
			if index then
				given[path], left = true, left - 1
				idle[#idle] = nil
				doing[index], busy = path, busy + 1
				started.send(index, path)
			end
		end
	end
	tell()
	while busy > 0 do
		local index, text = started.receive()
		if not index then
			break
		end
		local path = doing[index]
		if path then
			doing[index], busy = nil, busy - 1
			for _, other in ipairs(after[path] or {}) do
				local still = (needs[other] or 0) - 1
				needs[other] = still
				if still == 0 and not given[other] then
					ready[#ready + 1] = other
				end
			end
		end
		-- One that has ended says nothing, and gets no more.
		if text ~= "" then
			idle[#idle + 1] = index
		end
		tell()
	end
	started.stop()
end
return check_all
