-- A function that returns in several ways: a line for each, `returns(Song, Nil)` and `returns(Nil, String)`. This is a union of tuples beside the inference, which
-- only sees one type for each place, that of all lines together. So nothing here gets into a variable or a bound.
--
-- A line is a pack of types.lua, and the pack of all lines together has them as `lines`. Where a call gives its results to locals, what a test says of one of these rules out
-- lines, and what is left says what the others are: occurrence typing with tuples (Tobin-Hochstadt and Felleisen, "Logical Types for Untyped Languages", ICFP 2010).
-- That needs values that tell the lines apart, so any two lines have a place where no value fits both.
--
-- lines(types) -> { together, find_same, only, line_of }
--   together(list) -> the types at each place, of all lines
--   find_same(list) -> two lines that no value tells apart, or nil
--   only(list, place, test, passes) -> the lines that are left if what is at this place passes the test, or doesn't
--   line_of(pack, list) -> the line that these values have to be, as far as is known of them; or nil, and whether more than one could be
return function(types)
	local NIL = types.NIL

	local function members_of(type)
		return type.kind == "union" and type.members or { type }
	end

	-- One type for all in the list
	local function either(list)
		local found, seen, has_nil = {}, {}, false
		for _, type in ipairs(list) do
			has_nil = has_nil or type == NIL or type.base ~= nil and type.kind == "union"
			local own = type.kind == "union" and type.base or type
			if own ~= NIL and not seen[own] then
				seen[own], found[#found + 1] = true, own
			end
		end
		local whole = #found == 0 and NIL or #found == 1 and found[1] or types.union(found)
		return has_nil and types.optional(whole) or whole
	end

	local function together(list)
		local result = {}
		for place = 1, #list[1] do
			local at_place = {}
			for index, line in ipairs(list) do
				at_place[index] = line[place]
			end
			result[place] = either(at_place)
		end
		return result
	end

	local KINDS = { Number = "number", String = "string", Boolean = "boolean" }
	-- What `type` gives for each value of a type that isn't a union, or nil if that isn't known
	local function kind_of(type)
		if type.kind == "literal" then
			return KINDS[type.base.name]
		elseif type.kind == "prim" then
			return KINDS[type.plain]
		end
		return (type.kind == "nil" or type.kind == "table" or type.kind == "function") and type.kind or nil
	end
	-- Whether no value is of both
	local function are_apart(first, second)
		for _, one in ipairs(members_of(first)) do
			for _, other in ipairs(members_of(second)) do
				local kind, other_kind = kind_of(one), kind_of(other)
				local is_told = kind and other_kind and kind ~= other_kind
					or one.kind == "literal" and other.kind == "literal" and one.value ~= other.value
				if kind == "table" and other_kind == "table" then
					for key, entry in pairs(one.fields) do
						local there = other.fields[key]
						is_told = is_told or entry.tag and there and there.tag and entry.tag ~= there.tag
					end
				end
				if not is_told then
					return false
				end
			end
		end
		return true
	end

	local function find_same(list)
		for index, line in ipairs(list) do
			for before = 1, index - 1 do
				local is_told = false
				for place, type in ipairs(line) do
					is_told = is_told or are_apart(list[before][place], type)
				end
				if not is_told then
					return before, index
				end
			end
		end
	end

	-- What is left of a type, or nil if nothing is
	local function left_of(type, test, passes)
		local left, is_same = {}, true
		for _, member in ipairs(members_of(type)) do
			if member == types.BOOLEAN and test.kind == "truthy" then
				left[#left + 1], is_same = types.literal(passes), false
			elseif types.passes(member, test) ~= not passes then
				left[#left + 1] = member
			else
				is_same = false
			end
		end
		return is_same and type or #left > 0 and either(left) or nil
	end

	local function only(list, place, test, passes)
		local result = {}
		for _, line in ipairs(list) do
			local left = left_of(line[place], test, passes)
			if left == line[place] then
				result[#result + 1] = line
			elseif left then
				local own = { unpack(line) }
				own[place] = left
				result[#result + 1] = own
			end
		end
		return result
	end

	-- Whether a value of the one can be meant for the other. It is compared with that afterwards, so a wrong guess is an error, and nothing unsound.
	local function can_be(type, wanted, seen)
		if type.kind == "var" then
			for _, lower in ipairs(seen[type] and {} or type.lower) do
				seen[type] = true
				if not can_be(lower, wanted, seen) then
					return false
				end
			end
			return true
		end
		for _, member in ipairs(members_of(type)) do
			local fits = false
			for _, one in ipairs(members_of(wanted)) do
				local is_new = member.kind == "table" and one.kind == "table" and member.open
				-- A variable that is wanted can still be anything.
				fits = fits or is_new or one.kind == "var" or member.kind == "var" and can_be(member, wanted, seen) or types.is_a(member, one) ~= false
			end
			if not fits then
				return false
			end
		end
		return true
	end

	local function line_of(pack, list)
		local found
		for _, line in ipairs(list) do
			local fits = #pack <= #line
			for place, wanted in ipairs(line) do
				fits = fits and can_be(types.at(pack, place), wanted, {})
			end
			if fits and found then
				return nil, true
			end
			found = found or fits and line or nil
		end
		return found, false
	end

	return { together = together, find_same = find_same, only = only, line_of = line_of }
end
