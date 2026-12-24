-- Things that wait for each other: the strongly connected components of a graph, by Tarjan's algorithm. Without
-- recursion, as chains can be long. Where the order of what comes out matters, the caller sorts it.
--
-- groups.all(list, waits) -> { group, ... }, each after all that it waits for. waits: { [item] = item[] }
-- groups.graph() -> graph, one that changes:
--   graph.add(item), graph.remove(item): an item is there as long as it was added more often than removed
--   graph.wait(item, other), graph.unwait(item, other): the same for an edge
--   graph.look_at(item): as if its edges had changed
--   graph.ready() -> { group, ... }: groups that wait for nothing outside of them. Gives each once: those that weren't
--     like that at the last call, and those with an item to look at
--
-- Whether some items are such a group depends on nothing but the edges that start at them. So a new one has an item
-- whose edges have changed, and graph.ready only starts from those.
local groups = {}

-- Goes along the edges from `first`. state = { number, low, stack, on_stack, count }, shared by the calls for a graph.
-- after(waits[item], place) -> the next place in it, and the item there; nothing at the end.
-- found(group) for each group, each after all that it waits for.
-- is_ready: only the first group is wanted, and only if what earlier calls went through doesn't lead to it: `first`
-- leads to that group, so if it isn't in it, it is in none that waits for nothing else, and neither is anything that
-- was passed on the way.
local function search(first, waits, after, state, found, is_ready)
	local number, low, stack, on_stack = state.number, state.low, state.stack, state.on_stack
	local path = {}
	local function enter(item)
		state.count = state.count + 1
		number[item], low[item], on_stack[item] = state.count, state.count, true
		stack[#stack + 1], path[#path + 1] = item, { item }
	end
	local function stop()
		for index = #stack, 1, -1 do
			on_stack[stack[index]], stack[index] = nil, nil
		end
	end
	enter(first)
	while #path > 0 do
		local step = path[#path]
		local item = step[1]
		local place, other = after(waits[item], step[2])
		step[2] = place
		if place == nil then
			path[#path] = nil
			if low[item] == number[item] then
				local group = {}
				repeat
					local member = table.remove(stack)
					on_stack[member] = nil
					group[#group + 1] = member
				until member == item
				found(group)
				if is_ready then
					return stop()
				end
			end
			if #path > 0 then
				local before = path[#path][1]
				low[before] = math.min(low[before], low[item])
			end
		elseif not number[other] then
			enter(other)
		elseif on_stack[other] then
			low[item] = math.min(low[item], number[other])
		elseif is_ready then
			return stop()
		end
	end
end

local function new_state()
	return { number = {}, low = {}, stack = {}, on_stack = {}, count = 0 }
end

local function next_in_list(list, index)
	index = (index or 0) + 1
	if list[index] ~= nil then
		return index, list[index]
	end
	return nil
end

function groups.all(list, waits)
	local result, state = {}, new_state()
	for _, item in ipairs(list) do
		if not state.number[item] then
			search(item, waits, next_in_list, state, function(group)
				result[#result + 1] = group
			end)
		end
	end
	return result
end

local function next_in_set(set, item)
	item = next(set or {}, item)
	return item, item
end

function groups.graph()
	local graph = {}
	local times, waits = {}, {}  -- [item]: how often it is there; { [item] = how often the edge is there }
	local changed, is_changed = {}, {}

	local function look_at(item)
		if not is_changed[item] then
			is_changed[item], changed[#changed + 1] = true, item
		end
	end
	graph.look_at = look_at

	function graph.add(item)
		if not times[item] then
			look_at(item)
		end
		times[item] = (times[item] or 0) + 1
	end
	function graph.remove(item)
		times[item] = times[item] > 1 and times[item] - 1 or nil
	end

	function graph.wait(item, other)
		local own = waits[item] or {}
		waits[item] = own
		if not own[other] then
			look_at(item)
		end
		own[other] = (own[other] or 0) + 1
	end
	function graph.unwait(item, other)
		local own = waits[item]
		own[other] = own[other] > 1 and own[other] - 1 or nil
		if not own[other] then
			look_at(item)
		end
	end

	function graph.ready()
		local result, state, list = {}, new_state(), changed
		changed, is_changed = {}, {}
		for _, item in ipairs(list) do
			if times[item] and not state.number[item] then
				search(item, waits, next_in_set, state, function(group)
					result[#result + 1] = group
				end, true)
			end
		end
		return result
	end
	return graph
end

return groups
