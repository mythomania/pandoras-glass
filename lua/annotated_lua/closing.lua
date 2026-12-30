-- What a finished file gives to others is decided by that file and those it requires, and not by who uses it. A variable
-- that is left when a whole file is done can't be generic, as it stands for one place that all users share. So it gets the
-- type that the file itself gives it: rule 2 of the monomorphism restriction in the Haskell 2010 report, 4.5.5. OCaml
-- refuses such a file instead. Here a file is only refused where another one adds something that it doesn't tell of.
--
-- Of the solutions of the constraints, that is the least one for what others can read: the union of the lower bounds
-- (Pottier, "Simplifying Subtyping Constraints", 1996; what `coalesce` gives in Simple-sub). If nothing is known to arrive,
-- it is the type that the file demands. What others only hand in keeps its demands, the greatest solution.
--
-- closing(types) -> close(result, named_types, path, chunk): the type of what the file returns; those that other files can name; its tree
--   Each function and scheme that they reach gets is_finished = true.
--   Each variable of the file that they reach gets `closed`: "read" if others can read it, or else "given"; `file`; and
--   found_in: the `of` of what it was found in, or { within = that } if it is a part of a function there. Each table gets
--   closed = true. See `constrain` for what follows
local deep = require("annotated_lua.deep")
local in_order = require("annotated_lua.in_order")

return function(types)
	local NIL = types.NIL

	-- Whether all of a type is written there, without variables.
	-- seen?: those that were looked at
	local is_ground
	is_ground = deep(function(type, seen)
		seen, type = seen or {}, type.view_of or type
		if type.class or seen[type] then
			return true
		elseif type.kind == "var" or type.kind == "poly" or type.open or type.is_library then
			return false
		end
		local result = true
		seen[type] = true
		types.each_part(type, function(part)
			result = result and is_ground(part, seen)
		end)
		return result
	end)
	types.is_ground = is_ground

	-- Whether a type without variables surely is all that is demanded. seen: the variables that it was compared with.
	-- orders: { [ordered] = base }: what its members so far were compared as
	local fits
	fits = deep(function(type, demand, seen, orders)
		local kind = demand.kind
		if kind == "var" then
			for _, one in ipairs(seen[demand] and {} or demand.upper) do
				seen[demand] = true
				if not fits(type, one, seen, orders) then
					return false
				end
			end
			return true
		elseif type.kind == "union" then
			for _, member in ipairs(type.members) do
				if not fits(member, demand, {}, orders) then
					return false
				end
			end
			return true
		elseif kind == "split" then
			local passes = types.passes(type, demand.test)
			return (passes == false or fits(type, demand.yes, seen, orders))
				and (passes == true or fits(type, demand.no, seen, orders))
		elseif kind == "ordered" then
			-- Only Numbers can be compared, or only Strings.
			local own = type.kind == "prim" and types.base_of(type) or type
			local base = demand.base or orders[demand] or own
			orders[demand] = base
			return base == own and (own == types.NUMBER or own == types.STRING)
		end
		for _, member in ipairs(demand.members or {}) do
			if fits(type, member, seen, orders) then
				return true
			end
		end
		return types.is_a(type, demand)
	end)

	-- What a variable that others can read and write has to get, or nil if that is known.
	local function default(variable)
		local is_known, base = false, nil
		local look
		local seen = {}
		look = deep(function(one)
			for _, lower in ipairs(seen[one] and {} or one.lower) do
				seen[one] = true
				if lower.kind == "var" then
					look(lower)
				else
					is_known = is_known or lower ~= NIL
					base = base or lower.kind == "literal" and lower.base
				end
			end
		end)
		look(variable)
		-- `false` is written for a Boolean and "idle" for a String, as in TypeScript, which widens the literals of what can be
		-- assigned. What has to stay one text has a type that says so.
		local found = base and fits(base, variable, {}, {}) and base
		types.demands(variable, function(type)
			local kind = type.kind
			if kind == "ordered" and type.base then
				type, kind = type.base, "prim"
			end
			if not is_known and not found and (kind == "prim" or kind == "union" or kind == "literal" or kind == "function"
				or type.declared or type.class or type.index) then
				found = is_ground(type) and fits(type, variable, {}, {}) and type
			end
		end, nil, true)
		return found
	end

	-- Calls visit(type) for all that others get as it is, and not as a copy that a scheme makes for each use.
	local function each_shared(roots, visit)
		local seen, walk = {}, nil
		-- generic: what is copied here
		walk = deep(function(type, generic)
			if seen[type] or type.closed or generic and generic[type] then
				return
			end
			seen[type] = true
			visit(type)
			local function walk_part(part)
				walk(part, type.kind == "poly" and type.generic or generic)
			end
			for _, bounds in ipairs({ type.lower or {}, type.upper or {} }) do
				for index = 1, #bounds do
					walk_part(bounds[index])
				end
			end
			types.each_part(type, walk_part)
		end)
		for _, type in ipairs(roots) do
			walk(type)
		end
	end

	return function(result, named_types, path, chunk)
		-- A class that is made in a function is a new one for each call, but others can name it, and there is only one name. So it
		-- is one for all, unless it depends on what is only known in a call.
		for _, type in ipairs(named_types) do
			local depends = not type.class
			each_shared({ type }, function(part)
				depends = depends or part.kind == "param" and part.level > 0
			end)
			if not depends then
				types.adjust(type, 0)
			end
		end
		-- What is of a call all the same, but isn't copied.
		local shared = {}
		each_shared({ result, unpack(named_types) }, function(type)
			shared[type] = type.level and type.level > 0 and type.kind ~= "poly" or nil
		end)
		-- direct: the variables that others read. What only flows into one of them is judged there.
		-- given: { variable, of, is_known }[], those that others hand something in for, to be followed when the rest is done.
		local readable, writable, direct, reached, given = {}, {}, {}, {}, {}
		-- What demands lead to of a variable that others also read: nothing gets there that isn't known already.
		local known = { [true] = {}, [false] = {} }
		-- finished: functions and schemes. tails: `rest`s that others hand something in for
		local finished, tails, is_late = {}, {}, false
		local reach
		reach = deep(function(type, is_read, of, is_known)
			type = type.view_of or type
			local seen = is_read and readable or writable
			direct[type] = direct[type] or is_read and not is_known
			if seen[type] or type.closed or is_known and known[is_read][type] then
				return
			end
			seen = is_known and known[is_read] or seen
			seen[type] = true
			of = type.of or of
			if type.kind == "var" or type.kind == "ordered" then
				if type.level == 0 or shared[type] then
					reached[#reached + 1] = type
				end
				type.found_in = is_late and type.found_in or of
				if not is_read then
					if type.items then
						tails[#tails + 1] = { type, of, is_known }
					end
					given[#given + 1] = { type, of, is_known }
					return
				end
				for _, bound in ipairs(type.lower or {}) do
					reach(bound, true, of, is_known)
				end
				for _, item in in_order(type.items or {}) do
					reach(item, true, of, is_known)
				end
				-- What is at a place that nobody has asked for yet, see types.at.
				for _, one in ipairs(type.packs or {}) do
					for index = 1, #one.pack do
						reach(one.pack[index], true, of, is_known)
					end
					if one.pack.rest then
						reach(one.pack.rest, true, of, is_known)
					end
				end
				return
			elseif type.open then
				-- What is handed in is one that others have got from here, so nothing in it is new.
				is_known = is_known or not is_read
				type.found_in = of
				if type.level == 0 or shared[type] then
					reached[#reached + 1] = type
				end
				local function part(entry, key)
					local here = { table = type, key = key }
					for _, one in ipairs({ entry.get or NIL, entry.value }) do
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
				if type.class then
					reach(type.class, is_read, of, is_known)
				end
				return
			end
			if type.kind == "function" or type.kind == "poly" then
				finished[#finished + 1] = type
			end
			local inside = type.kind == "function" and of and not of.within and { within = of } or of
			types.each_part(type, function(part, flips)
				reach(part, is_read ~= flips, inside, is_known)
			end)
		end)
		local function reach_given()
			while #given > 0 do
				local type, of, is_known = unpack(table.remove(given), 1, 3)
				is_known = is_known or direct[type]
				for _, bound in ipairs(type.upper or {}) do
					-- Only what has this type arrives, and that has all of its fields already.
					is_known = is_known or is_ground(bound)
				end
				for _, bound in ipairs(type.upper or {}) do
					reach(bound, false, of, is_known)
				end
			end
		end
		-- A bound between two variables is kept at one of them. From now on it is needed at the lower one, and what arrives there gets to the upper one, so that is
		-- followed as any other bound. kept: how many of `reached` have theirs at the lower one
		local kept = 0
		local function follow()
			reach_given()
			while kept < #reached do
				kept = kept + 1
				local one = reached[kept]
				for index, lower in ipairs(one.lower or {}) do
					if lower.kind == "var" and lower.level == 0 and not lower.closed and not lower.seen_upper[one] then
						types.grow(lower, "seen_upper")[one] = true
						local upper = types.grow(lower, "upper")
						upper[#upper + 1], types.grow(lower, "upper_from")[#upper + 1] = one, one.lower_from[index]
						if one.lower_if and one.lower_if[index] then
							lower.upper_if = lower.upper_if or {}
							lower.upper_if[#upper] = one.lower_if[index]
						end
						if writable[lower] then
							reach(one, false, lower.found_in, direct[lower])
						end
						if known[false][lower] then
							reach(one, false, lower.found_in, true)
						end
					end
				end
				reach_given()
			end
		end
		reach(result, true)
		-- Of what isn't reached by now no other file ever has a value, but it can write code for one.
		for _, type in ipairs(named_types) do
			reach(type, true, nil, true)
		end
		follow()
		for _, one in ipairs(reached) do
			local type = one.kind == "var" and direct[one] and writable[one] and default(one)
			if type then
				types.constrain(type, one, { kind = "value", file = path, node = one.of and one.of.node or chunk })
			end
		end
		-- What functions that others hand in return arrives there, too. That says nothing about what it has to be, so it comes
		-- after the defaults.
		is_late = true
		while #tails > 0 do
			local type, of, is_known = unpack(table.remove(tails), 1, 3)
			for _, item in in_order(type.items) do
				reach(item, false, of, is_known)
			end
			follow()
		end
		for _, one in ipairs(finished) do
			one.is_finished = true
		end
		for _, one in ipairs(reached) do
			one.closed = direct[one] and "read" or "given"
			one.file, one.splits, one.reads = path, nil, nil
			if one.index and not one.class and not one.shape then
				-- Other files mustn't decide it, as they could disagree.
				one.shape = types.is_number(one.index.key.get) and "list" or "map"
			end
		end
	end
end
