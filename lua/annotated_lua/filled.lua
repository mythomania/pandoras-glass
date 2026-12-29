-- A table is filled, then put somewhere, and after that not changed through the name it was filled by: docs/types.md, "Filled first".
--
-- filled(chunk, names, found, report): report(node, put, name, is_earlier) for changes that come too late: for none only if there is
--   none. names: the result of lua/annotated_lua/names.lua; found: that of scan.lua. node: what is assigned to, or the call of a library
--   function that changes its table. put: where it was put before that: an Index that was assigned to, a Table, or a call of
--   `table.insert`. name: the Name of the local. is_earlier: an earlier round of a loop did so
--
-- Each function is looked at by itself, for the locals that it declares and that can be a table made there. What is known of them at
-- one place, on any way to it, is a state:
--   made: { [local] = true }: it may be a table that this function has made      put: { [local] = place }: where that may be by now
--   near: { [local] = { [other local] = true } }: they may be the same table
--   from: { [local] = { [local] = true } }: it may still be the table that the other one was at the start of the round of a loop
-- A loop is walked once, and `from` says what one round means for the next. Two locals that its assignments connect are near each
-- other from its start. As LuaJIT allows 200 locals, a state is never large, and the work grows like the program.
local children = require("annotated_lua.syntax").children
local deep = require("annotated_lua.deep")

-- The functions of the library that change a table: which argument that is
local CHANGING = { insert = 1, move = 5, remove = 1, sort = 1 }

local function strip(node)
	while node.type == "Paren" or node.type == "Chain" do
		node = node.expr
	end
	return node
end

return function(chunk, names, found, report)
	local declarations, locals, handed = names.declarations, found.locals, found.handed
	-- live: the locals that are looked at, in the order of the source, `count` of them. position: where each is in it
	local live, count, position = {}, 0, {}
	-- nil where nothing gets
	local state
	-- The innermost loop: { ends, exits, changed, count }. ends: the states at the end of a round; exits: at each `break`.
	-- changed: { [local] = { node, name } }: a change of the table that it was at the start of a round
	local loop
	local reported = {}

	-- Those that are ever given a table, or what another one has that is
	local can_be_made = {}
	do
		local to, waiting = {}, {}
		for _, one in ipairs(handed) do
			to[one.from] = to[one.from] or {}
			table.insert(to[one.from], one.to)
		end
		for index, one in ipairs(found.made) do
			waiting[index] = one
		end
		while #waiting > 0 do
			local one = table.remove(waiting)
			if not can_be_made[one] then
				can_be_made[one] = true
				for _, other in ipairs(to[one] or {}) do
					waiting[#waiting + 1] = other
				end
			end
		end
	end

	-- States --------------------------------------------------------------------------------------------------------------

	local function new_state()
		return { made = {}, put = {}, near = {}, from = {} }
	end
	-- Adds what is known on another way. Only the first `most` locals still exist.
	local function add(to, other, most)
		for index = 1, most do
			local one = live[index]
			to.made[one] = to.made[one] or other.made[one]
			to.put[one] = to.put[one] or other.put[one]
			for _, field in ipairs({ "near", "from" }) do
				local set = other[field][one]
				if set then
					to[field][one] = to[field][one] or {}
					for index_ = 1, most do
						if set[live[index_]] then to[field][one][live[index_]] = true end
					end
				end
			end
		end
	end
	-- What is known where these ways meet, or nil if there is none.
	local function meet(states, most)
		local result = #states > 0 and new_state() or nil
		for _, one in ipairs(states) do
			add(result, one, most)
		end
		return result
	end
	local function copy(of)
		return of and meet({ of }, count)
	end
	local function join(one, other)
		if one ~= other then
			state.near[one][other], state.near[other][one] = true, true
		end
	end
	local function too_late(change, place, is_earlier)
		if not reported[change.node] then
			reported[change.node] = true
			report(change.node, place, change.name, is_earlier)
		end
	end
	-- node: what changes the table of a local, which is called there by `name`
	local function change(one, node, name)
		local now = { node = node, name = name }
		if state.put[one] then
			too_late(now, state.put[one], false)
		end
		for origin in pairs(state.from[one]) do
			loop.changed[origin] = loop.changed[origin] or now
		end
	end
	local function put(one, place)
		if state.made[one] then
			state.put[one] = state.put[one] or place
			for other in pairs(state.near[one]) do
				state.put[other] = state.put[other] or state.made[other] and place or nil
			end
		end
	end

	-- What the value of an expression may be: a list of locals, and whether it may be a table that is made there
	local function sources(node, list)
		node = strip(node)
		local kind = node.type
		if kind == "Name" then
			local one = declarations[node]
			if position[one] then
				list[#list + 1] = one
			end
			return list, false
		elseif kind == "Table" then
			return list, true
		elseif kind == "Call" and node.callee.type == "Name" and declarations[node.callee] == "setmetatable" and node.args[1] then
			return sources(node.args[1], list)
		elseif kind == "Binary" and node.op == "and" then
			return sources(node.right, list)
		elseif kind == "Binary" and (node.op == "or" or node.op == "??") then
			local _, is_first = sources(node.left, list)
			local _, is_second = sources(node.right, list)
			return list, is_first or is_second
		elseif kind == "Ternary" then
			local _, is_first = sources(node.yes, list)
			local _, is_second = sources(node.no, list)
			return list, is_first or is_second
		end
		return list, false
	end
	-- Gives locals their values, all at once. values[index]: what `sources` found, or nil for what is no table made here
	local function give(targets, values)
		local given = {}
		for index, one in ipairs(targets) do
			local value = values[index] or { list = {}, is_new = false }
			local now = { made = value.is_new, put = nil, near = {}, from = {}, is_of = {} }
			for _, source in ipairs(value.list) do
				now.made, now.put = now.made or state.made[source], now.put or state.put[source]
				now.is_of[source], now.near[source] = true, true
				for other in pairs(state.near[source]) do now.near[other] = true end
				for origin in pairs(state.from[source]) do now.from[origin] = true end
			end
			given[index] = now
		end
		for _, one in ipairs(targets) do
			for other in pairs(state.near[one]) do
				state.near[other][one] = nil
			end
			state.near[one] = {}
		end
		local is_target = {}
		for index, one in ipairs(targets) do
			is_target[one] = true
			state.made[one], state.put[one], state.from[one] = given[index].made or nil, given[index].put, given[index].from
		end
		for index, one in ipairs(targets) do
			for other in pairs(given[index].near) do
				if not is_target[other] then join(one, other) end
			end
			for index_ = 1, index - 1 do
				for source in pairs(given[index_].is_of) do
					if given[index].near[source] then join(one, targets[index_]) end
				end
			end
		end
	end

	-- Paths -----------------------------------------------------------------------------------------------------------------

	-- Those locals that the assignments in a loop connect can be the same table at its start, and what one of them was before it.
	local function join_connected(node)
		local above = {}
		local function top(one)
			while above[one] do
				one = above[one]
			end
			return one
		end
		local low, high = 1, #handed
		while low <= high do
			local middle = math.floor((low + high) / 2)
			if handed[middle].at < node.from then low = middle + 1 else high = middle - 1 end
		end
		while handed[low] and handed[low].at <= node.to do
			local first, second = top(handed[low].from), top(handed[low].to)
			if first ~= second then
				above[first] = second
			end
			low = low + 1
		end
		-- { of, near }: the locals of each group, and what one of them was near before
		local groups = {}
		for index = 1, next(above) and count or 0 do
			local one = live[index]
			local group = groups[top(one)] or { of = {}, near = {} }
			groups[top(one)] = group
			group.of[#group.of + 1], group.near[one] = one, true
			for other in pairs(state.near[one]) do
				group.near[other] = true
			end
		end
		for index = 1, count do
			local group = groups[top(live[index])]
			for other in pairs(group and #group.of > 1 and group.near or {}) do
				join(live[index], other)
			end
		end
	end
	-- ends_before, ends_after: whether it can end before the first round, and after one, without a `break`
	local function loop_over(node, ends_before, ends_after, run)
		local before, outer = state, loop
		local own = { ends = {}, exits = {}, changed = {}, count = count }
		loop = own
		if before then
			state = copy(before)
			for index = 1, count do
				state.from[live[index]] = { [live[index]] = true }
			end
			for _, one in ipairs(found.assigned[node]) do
				if position[one] then
					state.made[one] = true
				end
			end
			join_connected(node)
		end
		run()
		own.ends[#own.ends + 1] = state
		loop, state = outer, before
		if not before then
			return
		end
		local last = meet(own.ends, count)
		-- was_put: where the table of a local was put by a round before; origins[local]: what it can have been at the start of any
		local was_put, origins, waiting = {}, {}, {}
		for index = 1, last and count or 0 do
			waiting[index] = last.put[live[index]] and live[index] or nil
			if waiting[index] == nil then waiting[index] = false end
		end
		while #waiting > 0 do
			local one = table.remove(waiting)
			if one and not was_put[one] then
				was_put[one] = last.put[one]
				if own.changed[one] then
					too_late(own.changed[one], last.put[one], true)
				end
				for index = 1, count do
					local other = live[index]
					if last.from[other][one] and last.made[other] and not last.put[other] then
						last.put[other] = last.put[one]
						waiting[#waiting + 1] = other
					end
				end
			end
		end
		local function origins_of(one)
			if not origins[one] then
				local all, list = { [one] = true }, { one }
				for _, origin in ipairs(list) do
					for other in pairs(last and last.from[origin] or {}) do
						if not all[other] then
							all[other], list[#list + 1] = true, other
						end
					end
				end
				origins[one] = {}
				for _, origin in ipairs(list) do
					for other in pairs(before.from[origin]) do origins[one][other] = true end
				end
			end
			return origins[one]
		end
		for index = 1, outer and count or 0 do
			local late = own.changed[live[index]]
			for origin in pairs(late and origins_of(live[index]) or {}) do
				outer.changed[origin] = outer.changed[origin] or late
			end
		end
		local exits = own.exits
		if ends_after then
			exits[#exits + 1] = last
		end
		for number, exit in ipairs(exits) do
			exit = meet({ exit }, count)
			exits[number] = exit
			for index = 1, count do
				local one, from = live[index], {}
				for origin in pairs(exit.from[one]) do
					exit.put[one] = exit.put[one] or exit.made[one] and was_put[origin] or nil
					for other in pairs(origins_of(origin)) do from[other] = true end
				end
				exit.from[one] = from
			end
		end
		if ends_before then
			exits[#exits + 1] = before
		end
		state = meet(exits, count)
	end
	-- Runs each instead of the others.
	local function branches(list)
		local before, ends = state, {}
		for _, run in ipairs(list) do
			state = copy(before)
			run()
			ends[#ends + 1] = state
		end
		state = meet(ends, count)
	end

	-- Expressions ---------------------------------------------------------------------------------------------------------

	-- What an Index is a part of
	local function root_of(node)
		node = strip(node)
		while node.type == "Index" do
			node = strip(node.object)
		end
		return node
	end
	-- What a value is put into is changed first: which of two parts of one assignment comes first is not defined.
	local function changes(object, node)
		local name = root_of(object)
		local one = name.type == "Name" and declarations[name]
		if state and position[one] then
			change(one, node, name)
		end
	end
	local function puts(value, object, place)
		local root = object and declarations[root_of(object)]
		for _, one in ipairs(state and sources(value, {}) or {}) do
			-- What a table is put into itself can be changed through it.
			if one ~= root then
				put(one, place)
			end
		end
	end

	local expression, block, func

	-- node -> the name of the function of the library `table` that it calls, or nil
	local function table_function(node)
		local callee = node.type == "Call" and node.callee
		if callee and callee.type == "Name" and locals[declarations[callee]] and locals[declarations[callee]].count == 0 then
			callee = locals[declarations[callee]].value
		end
		return callee and callee.type == "Index" and callee.object.type == "Name" and declarations[callee.object] == "table"
			and callee.key.value or nil
	end
	local function each(list)
		for _, node in ipairs(list) do
			expression(node)
		end
	end
	expression = deep(function(node)
		local kind = node.type
		if kind == "Function" then
			return func(node)
		elseif kind == "Ternary" then
			expression(node.test)
			return branches({ function() expression(node.yes) end, function() expression(node.no) end })
		end
		for _, field in ipairs(children[kind]) do
			local value = node[field]
			if value and value.type then
				expression(value)
			elseif value then
				each(value)
			end
		end
		if kind == "Item" then
			puts(node.value, nil, node)
		elseif kind == "Call" then
			local called = table_function(node)
			local changed = called and (node.args[CHANGING[called] or 0] or called == "move" and node.args[1])
			if changed then
				changes(changed, node)
				if called == "insert" and #node.args > 1 then
					puts(node.args[#node.args], changed, node)
				end
			end
		end
	end)

	-- Statements ----------------------------------------------------------------------------------------------------------

	local function declare(id)
		if can_be_made[id] and not locals[id].is_assigned_inside then
			count = count + 1
			live[count], position[id] = id, count
			if state then
				state.made[id], state.put[id], state.near[id], state.from[id] = nil, nil, {}, {}
			end
		end
	end
	-- Gives the locals among the targets their values. to: declarations, or false for another target
	local function assign_locals(to, values)
		local targets, given = {}, {}
		for index, one in ipairs(to) do
			if state and position[one] then
				local list, is_new = {}, false
				if values[index] then
					list, is_new = sources(values[index], {})
				end
				targets[#targets + 1], given[#given + 1] = one, { list = list, is_new = is_new }
			end
		end
		if #targets > 0 then
			give(targets, given)
		end
	end
	-- targets are given their values, all at once: which part of an assignment comes first is not defined, so a change in it isn't late.
	local function assign(targets, values)
		local to = {}
		for index, target in ipairs(targets) do
			target = strip(target)
			to[index] = target.type == "Name" and declarations[target] or false
			if target.type == "Index" then
				changes(target.object, target)
			end
		end
		for index, target in ipairs(targets) do
			target = strip(target)
			if target.type == "Index" and values[index] then
				puts(values[index], target.object, target)
			end
		end
		assign_locals(to, values)
	end

	local statement_of = {}
	local function nothing() end
	function statement_of.Local(node)
		each(node.values)
		for _, id in ipairs(node.names) do
			declare(id)
		end
		assign_locals(node.names, node.values)
	end
	function statement_of.LocalFunction(node)
		func(node.func)
	end
	function statement_of.FunctionDecl(node)
		func(node.func)
		assign({ node.target }, {})
	end
	function statement_of.Assign(node)
		each(node.targets)
		each(node.values)
		assign(node.targets, node.values)
	end
	function statement_of.CompoundAssign(node)
		expression(node.target)
		expression(node.value)
		local target = strip(node.target)
		-- What comes of an operator with "=" is never a table made here.
		if target.type == "Index" then changes(target.object, target) end
	end
	function statement_of.CallStatement(node)
		expression(node.call)
	end
	function statement_of.Do(node)
		block(node.body)
	end
	function statement_of.If(node)
		local ends = {}
		for _, clause in ipairs(node.clauses) do
			-- The next test comes after this one, but not after the body.
			expression(clause.test)
			local before = state
			state = copy(before)
			block(clause.body)
			ends[#ends + 1] = state
			state = before
		end
		block(node.orelse or {})
		ends[#ends + 1] = state
		state = meet(ends, count)
	end
	function statement_of.While(node)
		local can_end = strip(node.test).type ~= "True"
		loop_over(node, can_end, can_end, function()
			expression(node.test)
			block(node.body)
		end)
	end
	function statement_of.Repeat(node)
		loop_over(node, false, true, function()
			block(node.body, node.test)
		end)
	end
	function statement_of.NumericFor(node)
		expression(node.start)
		expression(node.limit)
		if node.step then
			expression(node.step)
		end
		loop_over(node, true, true, function() block(node.body) end)
	end
	function statement_of.GenericFor(node)
		each(node.values)
		loop_over(node, true, true, function() block(node.body) end)
	end
	function statement_of.Return(node)
		each(node.values)
		state = nil
	end
	function statement_of.Break()
		loop.exits[#loop.exits + 1] = state
		state = nil
	end
	function statement_of.Continue()
		loop.ends[#loop.ends + 1] = state
		state = nil
	end
	statement_of.Annotation, statement_of.Goto, statement_of.Label = nothing, nothing, nothing

	-- test?: of a Repeat, which sees the locals of its body
	block = deep(function(list, test)
		local before = count
		for _, node in ipairs(list) do
			statement_of[node.type](node)
		end
		if test then
			expression(test)
		end
		if count > before then
			state = state and meet({ state }, before)
			for index = before + 1, count do
				position[live[index]] = nil
			end
			count = before
		end
	end)
	function func(node)
		local outer = { live, count, position, state, loop }
		live, count, position, state, loop = {}, 0, {}, new_state(), nil
		block(node.body)
		live, count, position, state, loop = unpack(outer, 1, 5)
	end
	func({ body = chunk.body })
end
