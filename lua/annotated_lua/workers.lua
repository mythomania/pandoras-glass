-- Checks files in several processes at once, so that their results are kept before one process checks them all.
--
-- Nothing that is printed comes from here: each process checks the files that it is told and keeps the results as any
-- run does, and whoever started them finds them kept, or checks a file itself. So an order that is wrong, a process
-- that fails or a file that two of them check can only cost time.
--
-- workers(started, count, paths, requires_of): started: of starting.lua, see `start_workers` there. paths: the files to
--   check. requires_of(path) -> the paths that it seems to require: more or fewer than it does are both allowed
-- A process is told a file once those that it seems to require are done, so it finds them kept and walks that one alone.
return function(started, count, paths, requires_of)
	-- order: all files that are reached. needs[path]: how many that it requires aren't done. after[path]: those that require it
	local order, needs, after = {}, {}, {}
	for _, path in ipairs(paths) do
		if not needs[path] then
			needs[path], order[#order + 1] = 0, path
		end
	end
	local at = 0
	while at < #order do
		at = at + 1
		local path, seen = order[at], {}
		for _, other in ipairs(requires_of(path)) do
			if other ~= path and not seen[other] then
				seen[other] = true
				if not needs[other] then
					needs[other], order[#order + 1] = 0, other
				end
				needs[path] = needs[path] + 1
				after[other] = after[other] or {}
				after[other][#after[other] + 1] = path
			end
		end
	end

	-- ready: those that can be told, from `first` on. given[path]: it was told to a process
	local ready, first, given, left = {}, 1, {}, #order
	for _, path in ipairs(order) do
		if needs[path] == 0 then
			ready[#ready + 1] = path
		end
	end
	-- idle: the processes that wait. doing[index]: the file that one checks
	local idle, doing, busy, next_stuck = {}, {}, 0, 1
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
				while given[order[next_stuck]] do
					next_stuck = next_stuck + 1
				end
				path = order[next_stuck]
			else
				return
			end
			if not given[path] then
				given[path], left = true, left - 1
				local index = table.remove(idle)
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
				needs[other] = needs[other] - 1
				if needs[other] == 0 and not given[other] then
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
