-- What a finished file gives to others is decided by that file and those it requires, and not by who uses it. A variable
-- that is left when a whole file is done can't be generic, as it stands for one place that all users share. So it gets the
-- type that the file itself gives it: rule 2 of the monomorphism restriction in the Haskell 2010 report, 4.5.5. OCaml
-- refuses such a file instead. Here a file is only refused where another one adds something that it doesn't tell of.
--
-- Of the solutions of the constraints, that is the least one for what others can read: the union of the lower bounds
-- (Pottier, "Simplifying Subtyping Constraints", 1996; what `coalesce` gives in Simple-sub). If nothing is known to arrive,
-- it is the type that the file demands. What others only hand in keeps its demands, the greatest solution.
--
-- closing(types) -> close(result, named_types, path): the type of what the file returns; those that other files can name
--   Each variable of the file that they reach gets `closed`: "read" if others can read it, or else "given"; `file`; and
--   found_in: the `of` of what it was found in, or { within = that } if it is a part of a function there. Each table gets
--   closed = true. See `constrain` for what follows
local deep = require("deep")
local in_order = require("in_order")

return function(types)
	local NIL, BOOLEAN = types.NIL, types.BOOLEAN

	-- Whether all of a type is written there, without variables.
	local is_ground
	is_ground = deep(function(type)
		if type.class then
			return true
		elseif type.kind == "var" or type.kind == "poly" or type.open or type.kind == "function" and (type.forms or type.is_library) then
			return false
		end
		local result = true
		types.each_part(type, function(part)
			result = result and is_ground(part)
		end)
		return result
	end)
	types.is_ground = is_ground

	-- Whether a type without variables surely is all that is demanded. seen: the variables that it was compared with
	local fits
	fits = deep(function(type, demand, seen)
		local kind = demand.kind
		if kind == "var" then
			for _, one in ipairs(seen[demand] and {} or demand.upper) do
				seen[demand] = true
				if not fits(type, one, seen) then
					return false
				end
			end
			return true
		elseif type.kind == "union" then
			for _, member in ipairs(type.members) do
				-- Only Numbers can be compared, or only Strings.
				if kind == "ordered" or not fits(member, demand, {}) then
					return false
				end
			end
			return true
		elseif kind == "split" then
			local passes = types.passes(type, demand.test)
			return (passes == false or fits(type, demand.yes, seen)) and (passes == true or fits(type, demand.no, seen))
		end
		for _, member in ipairs(kind == "union" and demand.members or {}) do
			if fits(type, member, seen) then
				return true
			end
		end
		return kind == "top" or kind == "some" and type ~= NIL or type == demand
			or kind == "ordered" and (type == types.NUMBER or type == types.STRING) and (demand.base or type) == type or type.kind == "literal" and type.base == demand
			or type.kind == "table" and kind == "table" and demand.declared and types.extends(type, demand)
	end)

	-- Calls visit(demand) for all that is demanded of what gets to a variable, if only of some of it.
	local each_demand
	each_demand = deep(function(demand, visit, seen)
		if seen[demand] then
			return
		end
		seen[demand] = true
		visit(demand)
		for _, one in ipairs(demand.kind == "var" and demand.upper or demand.kind == "union" and not demand.name and demand.members
			or demand.kind == "split" and { demand.yes, demand.no } or {}) do
			each_demand(one, visit, seen)
		end
	end)

	-- What a variable that others can read and write has to get, or nil if that is known.
	local function default(variable)
		local is_known, has_boolean = false, false
		local look
		local seen = {}
		look = deep(function(one)
			for _, lower in ipairs(seen[one] and {} or one.lower) do
				seen[one] = true
				if lower.kind == "var" then
					look(lower)
				else
					is_known = is_known or lower ~= NIL
					has_boolean = has_boolean or lower.kind == "literal" and lower.base == BOOLEAN
				end
			end
		end)
		look(variable)
		if is_known and not has_boolean then
			return nil
		end
		-- `false` is written for a Boolean, as in TypeScript, which widens literals of what can be assigned.
		local found = has_boolean and fits(BOOLEAN, variable, {}) and BOOLEAN or nil
		each_demand(variable, function(type)
			local kind = type.kind
			if kind == "ordered" and type.base then
				type, kind = type.base, "prim"
			end
			if not is_known and not found and (kind == "prim" or kind == "union" or kind == "literal"
				or kind == "table" and (type.declared or type.class or type.index) or kind == "function" and not type.direct) then
				found = is_ground(type) and fits(type, variable, {}) and type or nil
			end
		end, {})
		return found
	end

	-- Whether all that is known of a key is that it is a Number.
	local function is_number(key, seen)
		if seen[key] then
			return true
		end
		seen[key] = true
		for _, lower in ipairs(key.kind == "var" and key.lower or {}) do
			if not is_number(lower, seen) then
				return false
			end
		end
		return key.kind == "var" and #key.lower > 0 or key == types.NUMBER or key.kind == "literal" and key.base == types.NUMBER
	end

	return function(result, named_types, path)
		-- direct: the variables that others read. What only flows into one of them is judged there.
		-- given: { variable, of, is_known }[], those that others hand something in for, to be followed when the rest is done.
		local readable, writable, direct, reached, given = {}, {}, {}, {}, {}
		-- What demands lead to of a variable that others also read: nothing gets there that isn't known already.
		local known = { [true] = {}, [false] = {} }
		local reach
		reach = deep(function(type, is_read, of, is_known, is_bound)
			local seen = is_read and readable or writable
			direct[type] = direct[type] or is_read and not is_bound and not is_known
			if seen[type] or type.closed or type.declared or is_known and known[is_read][type] then
				return
			end
			seen = is_known and known[is_read] or seen
			seen[type] = true
			of = type.of or of
			if type.kind == "poly" then
				return reach(type.body, is_read, of, is_known)
			elseif type.kind == "var" or type.kind == "ordered" then
				if type.level == 0 and not reached[type] then
					reached[type] = true
					reached[#reached + 1] = type
				end
				type.found_in = of
				if not is_read then
					given[#given + 1] = { type, of, is_known }
					return
				end
				for _, bound in ipairs(type.lower or {}) do
					-- One that is generic is read as a copy, which nothing arrives in later.
					reach(bound, true, of, is_known, bound.kind == "var" and type.level == 0)
				end
				for _, item in in_order(type.items or {}) do
					reach(item, true, of, is_known)
				end
				return
			elseif type.kind == "table" and type.open then
				-- What is handed in is one that others have got from here, so nothing in it is new.
				is_known = is_known or not is_read
				type.found_in = of
				if type.level == 0 and not reached[type] then
					reached[type] = true
					reached[#reached + 1] = type
				end
				local function part(entry, key)
					local here = { table = type, key = key }
					for _, one in ipairs({ entry.get or NIL, entry.value or NIL }) do
						reach(one, is_read, here, is_known)
					end
					if entry.set then
						reach(entry.set, not is_read, here, is_known)
					end
				end
				for key, entry in in_order(type.fields) do
					part(entry, key)
				end
				if type.index then
					part(type.index.key)
					part(type.index.value)
				end
			end
			if type.kind ~= "table" or not type.open then
				local inside = type.kind == "function" and of and not of.within and { within = of } or of
				types.each_part(type, function(part, flips)
					reach(part, is_read ~= flips, inside, is_known)
				end)
			elseif type.instances or type.class then
				reach(type.instances or type.class, is_read, of, is_known)
			end
		end)
		local function reach_given()
			while #given > 0 do
				local type, of, is_known = unpack(table.remove(given), 1, 3)
				is_known = is_known or direct[type]
				for _, bound in ipairs(type.upper or {}) do
					-- Only what has this type arrives, and that has all of its fields already.
					is_known = is_known or bound.kind == "table" and bound.open or bound.kind ~= "var" and is_ground(bound)
				end
				for _, bound in ipairs(type.upper or {}) do
					reach(bound, false, of, is_known)
				end
				for _, item in in_order(type.items or {}) do
					reach(item, false, of, is_known)
				end
			end
		end
		reach(result, true)
		reach_given()
		-- Of what isn't reached by now no other file ever has a value, but it can write code for one.
		for _, type in ipairs(named_types) do
			reach(type, true, nil, true)
		end
		reach_given()
		for _, one in ipairs(reached) do
			-- A bound between two variables is kept at one of them. From now on it is needed at the lower one.
			for index, lower in ipairs(one.kind == "var" and one.lower or {}) do
				if lower.kind == "var" and lower.level == 0 and not lower.closed and not lower.seen_upper[one] then
					lower.seen_upper[one] = true
					lower.upper[#lower.upper + 1], lower.upper_from[#lower.upper + 1] = one, one.lower_from[index]
				end
			end
		end
		-- What is compared with a Number has to be one.
		local is_changed = false
		for _, one in ipairs(reached) do
			is_changed = is_changed or one.kind == "ordered" and not one.base
		end
		while is_changed do
			is_changed = false
			for _, one in ipairs(reached) do
				local orders = {}
				each_demand(one, function(demand)
					orders[#orders + 1] = demand.kind == "ordered" and not demand.base and demand or nil
				end, {})
				local type = one.kind == "var" and orders[1] and default(one)
				for _, order in ipairs((type == types.NUMBER or type == types.STRING) and orders or {}) do
					order.base, is_changed = type, true
				end
			end
		end
		for _, one in ipairs(reached) do
			local type = one.kind == "var" and direct[one] and writable[one] and not one.is_wrong and default(one)
			if type then
				types.constrain(type, one, { kind = "value", file = path, node = one.of and (one.of.node or one.of.table.node) })
			end
		end
		for _, one in ipairs(reached) do
			one.closed = one.kind == "table" or direct[one] and "read" or "given"
			one.file, one.splits, one.reads = path, nil, nil
			if one.kind == "table" and one.index and not one.class and not one.shape then
				-- Other files mustn't decide it, as they could disagree.
				one.shape = is_number(one.index.key.get, {}) and "list" or "map"
			end
		end
	end
end
