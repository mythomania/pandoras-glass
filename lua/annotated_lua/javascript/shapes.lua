-- What the values of a type of the checker are, as far as JavaScript has to know it.
--
--   members(type) -> a list of the types that can be there, none of them a variable or a union; and the variable that stands
--     for any other type, if there is one, as in a generic function; and one of which nothing but nil is known to arrive
--   kinds(type) -> { ["nil"], ["true"], ["false"], number, string, table, ["function"], any }: each true or nil
--   shape(type) -> of a table type: "list", "map", "set", "class" (an object of one) or "record"; nil for an empty table of
--     which nothing else is known, and for all other types
local shapes = {}

local KNOWN = { prim = true, table = true, ordered = true, ["function"] = true, literal = true, poly = true }

function shapes.members(type)
	local list, seen, asked, any, empty = {}, {}, {}, nil, nil
	local add
	-- What is demanded of a variable. Where its value goes on to is only asked for its demands, as others arrive there, too.
	local function demanded(one)
		asked[one] = true
		local known = false
		for _, bound in ipairs(one.upper) do
			if KNOWN[bound.kind] or bound.kind == "union" then
				-- What it's a table of is known better from one that arrives.
				if not (bound.kind == "table" and list[1] and list[#list].kind == "table") then
					add(bound)
				end
				known = true
			elseif bound.kind == "var" and not asked[bound] then
				known = demanded(bound) or known
			end
		end
		return known
	end
	function add(one)
		if not one or seen[one] then
			return
		end
		seen[one] = true
		if one.kind == "var" then
			for _, bound in ipairs(one.lower) do
				add(bound)
			end
			local is_parameter = one.of and one.of.node and one.closed == "given" and not one.is_handed_over
			if #one.lower == 1 and one.lower[1].kind == "nil" and #one.upper == 0 then
				empty = one
			end
			if #one.lower == 0 or is_parameter then
				-- Nothing arrives, or it's a parameter, whose callers are only known where they are. What is demanded says what
				-- it is.
				any = not demanded(one) and (not any or any.kind == "some") and one or any
			end
		elseif one.kind == "union" then
			for _, member in ipairs(one.members) do
				add(member)
			end
		elseif one.kind == "poly" then
			add(one.body)
		elseif one.kind == "ordered" then
			if one.base then
				add(one.base)
			else
				any = any or one
			end
		elseif one.kind == "param" then
			any = any and any.kind == "param" and any or one
		elseif one.kind == "top" or one.kind == "some" then
			any = any and any.kind ~= "some" and any or one
		elseif KNOWN[one.kind] or one.kind == "nil" then
			list[#list + 1] = one
		end
	end
	add(type)
	return list, any, empty
end

function shapes.kinds(type)
	local list, any = shapes.members(type)
	local kinds = { any = any ~= nil or #list == 0 or nil }
	-- Of what nothing is known, only what is said to be Some or was tested, and what is compared by < can't be nil.
	kinds["nil"] = kinds.any and not (any and (any.kind == "some" or any.kind == "ordered" or any.of and any.kind == "param"))
		or nil
	for _, one in ipairs(list) do
		if one.kind == "prim" and one.plain == "Boolean" then
			kinds["true"], kinds["false"] = true, true
		elseif one.kind == "prim" then
			kinds[(one.plain or one.name):lower()] = true
		elseif one.kind == "literal" then
			kinds[one.base.name == "String" and "string" or tostring(one.value)] = true
		else
			kinds[one.kind] = true
		end
	end
	return kinds
end

function shapes.shape(type)
	if type.kind ~= "table" then
		return nil
	elseif type.class then
		return "class"
	end
	local one = type.bound or type
	if one.shape then
		return one.shape
	elseif one.declared then
		return one.fields[1] and "list" or "record"
	elseif one.index then
		local kinds = shapes.kinds(one.index.key.get or one.index.key.set)
		return kinds.number and not (kinds.string or kinds.table) and "list" or "map"
	end
	local first = next(one.fields)
	if first == nil then
		return nil
	end
	for key in pairs(one.fields) do
		if not tostring(key):find("^%d+$") then
			return "record"
		end
	end
	return "list"
end

return shapes
