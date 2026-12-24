-- A List and a Map with numbers as keys are the same type to the checker, and a Set is a Map to it in some places. In
-- JavaScript they are an array, a Map and a Set. So where one goes to a place that is meant for another, that is refused.
--
-- flows(c): looks at each place in the file where a value goes, and refuses with c.refuse. c: the state of lower.lua
local shapes = require("javascript.shapes")
local tree = require("javascript.tree")
local strip, each = tree.strip, tree.each

local NAMES = { list = "a List", map = "a Map", set = "a Set" }

-- What of a type can be a list, map or set, and all that is a table or function.
local function parts_of(type)
	local found, tables, functions = {}, {}, {}
	local members = shapes.members(type)
	-- A parameter of which only a OneOf is demanded
	for _, bound in ipairs(#members == 0 and type.kind == "var" and type.upper or {}) do
		for _, one in ipairs(bound.kind == "union" and shapes.members(bound) or {}) do
			members[#members + 1] = one
		end
	end
	for _, one in ipairs(members) do
		local shape = shapes.shape(one)
		if NAMES[shape] then
			found[shape] = true
		end
		if one.kind == "table" then
			tables[#tables + 1] = one.bound or one
		elseif one.kind == "function" then
			functions[#functions + 1] = one
		end
	end
	return found, tables, functions
end

local function read(entry)
	return entry and (entry.get or entry.set)
end

-- The two shapes that don't go together where a value of the one type goes to a place of the other, or nil.
local function mix(value, place, seen)
	if not value or not place or value == place or seen[value] and seen[value][place] then
		return nil
	end
	seen[value] = seen[value] or {}
	seen[value][place] = true
	local of_value, values, given = parts_of(value)
	local of_place, places, wanted = parts_of(place)
	if next(of_place) then
		for shape in pairs(of_value) do
			if not of_place[shape] then
				return shape, (next(of_place))
			end
		end
	end
	for _, one in ipairs(values) do
		for _, other in ipairs(places) do
			-- Types with a name are equal only to themselves, and are looked at where they are made.
			if one ~= other and not (one.name and one.name == other.name) then
				local is, should = nil, nil
				if one.index and other.index then
					is, should = mix(read(one.index.value), read(other.index.value), seen)
				end
				for key, entry in pairs(other.fields) do
					if not is and one.fields[key] then
						is, should = mix(read(one.fields[key]), read(entry), seen)
					end
				end
				if is then
					return is, should
				end
			end
		end
	end
	for _, one in ipairs(given) do
		for _, other in ipairs(wanted) do
			for index = 1, #other.params do
				local is, should = mix(other.params[index], one.params[index], seen)
				if is then
					return is, should
				end
			end
			for index = 1, #other.results do
				local is, should = mix(one.results[index], other.results[index], seen)
				if is then
					return is, should
				end
			end
		end
	end
end

return function(c)
	local facts = c.facts
	local function goes(node, type, place)
		local is, should = mix(type, place, {})
		if is then
			c.refuse(node, "other_table", NAMES[is], NAMES[should])
		end
	end
	-- node: the value. What a table literal becomes is decided by its place, only what is in it isn't.
	local function put(node, place)
		node = strip(node)
		if place and node.type ~= "Table" and node.type ~= "Nil" then
			goes(node, c.type_of(node), place)
		end
	end
	local function results_go(call, places, from)
		local results = facts.results(call) or {}
		for index = 2, #results do
			if places[from + index - 1] then
				goes(call, results[index], places[from + index - 1])
			end
		end
	end
	local function put_all(nodes, places)
		for index, node in ipairs(nodes) do
			put(node, places[index])
			local last = index == #nodes and node
			if last and (last.type == "Call" or last.type == "MethodCall") then
				results_go(last, places, index)
			end
		end
	end

	local current
	local function visit(node)
		if node.type == "Function" then
			local outer = current
			current = facts.function_type(node)
			-- What arrives in a parameter, and what the function says of it
			for index, id in ipairs(node.params) do
				local type = current and current.params[index]
				if type and facts.stated(id) then
					goes(id, type, facts.stated(id))
				end
			end
			each(node.body, function(one) return visit(one) end)
			current = outer
			return false
		elseif node.type == "Local" then
			local places = {}
			for index, id in ipairs(node.names) do
				places[index] = facts.stated(id)
			end
			put_all(node.values, places)
		elseif node.type == "Assign" then
			local places = {}
			for index, target in ipairs(node.targets) do
				local id = c.id_of(target)
				places[index] = id and (facts.stated(id) or facts.held(id)[1]) or not id and strip(target).type == "Index" and c.place_of(strip(target)) or nil
			end
			put_all(node.values, places)
		elseif node.type == "Return" and current then
			put_all(node.values, current.results)
		elseif (node.type == "Call" or node.type == "MethodCall") and not c.called_name(node) then
			local func = c.function_at(node)
			local places = {}
			local skip = node.type == "MethodCall" and 1 or 0
			for index = 1, func and #func.params - skip or 0 do
				places[index] = func.params[index + skip]
			end
			put_all(node.args, places)
		elseif node.type == "Table" and facts.wanted(node) then
			local _, tables = parts_of(facts.wanted(node))
			for index, item in ipairs(node.items) do
				local key = item.key and strip(item.key).type == "String" and strip(item.key).value or not item.key and index
				local place = #tables == 1 and (read(tables[1].fields[key]) or tables[1].index and read(tables[1].index.value))
				put(item.value, place or nil)
			end
		end
		return true
	end
	each(facts.chunk.body, visit)
end
