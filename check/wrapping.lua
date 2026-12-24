-- What a caretaker and a membrane can take, by types of core.lua: the conditions of the rule for `Wrap` there.
--
-- Whatever goes through a membrane gets a wrapper, if anything in it can be called. At runtime nothing knows types, so
-- the library tells an object from data by whether it has a function or a class, and a list of objects from one of data
-- by what is in it. A membrane is refused for each type where that could be wrong.
local wrapping = {}

local ipairs = ipairs

-- The type of the function that is under a key, or nothing.
function wrapping.function_at(named, key)
	local part = named.parts[key]
	local found = part and part.type
	found = found and found.kind == "Optional" and found.of or found
	return found and found.kind == "Function" and found or nil
end

-- Whether nothing in values of this type can be called.
local function is_data(found, seen)
	local kind = found.kind
	if kind == "Optional" then
		return is_data(found.of, seen)
	elseif kind == "Map" then
		return is_data(found.key, seen) and is_data(found.value, seen)
	elseif kind == "OneOf" then
		for _, case in ipairs(found.cases) do
			if not is_data(case, seen) then
				return false
			end
		end
		return true
	elseif kind ~= "Named" then
		return kind == "Number" or kind == "String" or kind == "Boolean"
	elseif #found.keys == 0 then
		return false
	end
	seen = seen or {}
	if not seen[found] then
		seen[found] = true
		for _, key in ipairs(found.keys) do
			local part = found.parts[key]
			if part.how == "method" or part.how ~= "tag" and not is_data(part.type, seen) then
				return false
			end
		end
	end
	return true
end
wrapping.is_data = is_data

-- Whether every value of a declared type has a function.
local function is_object(named)
	for _, key in ipairs(named.keys) do
		local part = named.parts[key]
		if part.how ~= "tag" and part.type.kind == "Function" then
			return true
		end
	end
	return false
end

-- Returns nothing if all values of a type can go through a membrane, or what can't: a type, and the declared type and
-- key where it is, if it isn't `found` itself. given: nobody but the receiver has it, so a list can be copied
local function cannot_cross(found, seen, given)
	local kind = found.kind
	local inner
	if is_data(found) or seen[found] then
		return nil
	elseif kind == "Optional" then
		return cannot_cross(found.of, seen, given)
	elseif kind == "Map" and given and found.value.kind ~= "Function" then
		inner = { found.key, found.value }
	elseif kind == "OneOf" then
		inner = found.cases
	elseif kind == "Function" then
		for _, list in ipairs({ found.params, found.results }) do
			for _, one in ipairs(list) do
				local problem, named, key = cannot_cross(one, seen)
				if problem then
					return problem, named, key
				end
			end
		end
		return nil
	elseif kind ~= "Named" or not is_object(found) then
		return found
	end
	for _, one in ipairs(inner or {}) do
		local problem, named, key = cannot_cross(one, seen)
		if problem then
			return problem, named, key
		end
	end
	if kind ~= "Named" then
		return nil
	end
	seen[found], seen[#seen + 1] = true, found
	for _, key in ipairs(found.keys) do
		local part = found.parts[key]
		local marks = part.given or {}
		for _, which in ipairs(part.how == "tag" and {} or part.how == "field" and { "type" } or { "params", "results" }) do
			for index, one in ipairs(which == "type" and { part.type } or part.type[which]) do
				local problem, named, where = cannot_cross(one, seen, marks[which] and marks[which][index])
				if problem then
					return problem, named or found, where or key
				end
			end
		end
	end
	return nil
end

-- Why a type can't be wrapped, or nothing: "type", it is no declared type; "none", its values may have no function;
-- "inside", type, declared type, key: this can't go through, and where it is.
-- objects?: an empty table, which gets each declared type whose values are wrapped, if there is no problem
function wrapping.problem(found, way, objects)
	if found.kind == "Parameter" then
		return (not found.needs or found.needs == "any") and "type" or nil
	elseif found.kind ~= "Named" or found.stands_for then
		return "type"
	elseif not is_object(found) then
		return "none"
	elseif way == "membrane" then
		local problem, named, key = cannot_cross(found, objects or {})
		if problem then
			return "inside", problem, named, key
		end
	elseif objects then
		objects[1] = found
	end
	return nil
end

-- The type of `self` in a function that stands for a method of `named`: a type of its own, with the same parts, that
-- only `self` has. The object can be of a type that has more than `named` shows, so nothing else can be handed on.
-- node: the function. known: { [node] = type }, those of its file. While the file is learned, its own types get their
-- parts bit by bit, so these are read from there each time.
function wrapping.self_type(known, node, named)
	local own = known[node]
	if not own or own.stands_for ~= named then
		own = setmetatable({ kind = "Named", name = named.name, stands_for = named }, { __index = function(_, key)
			return (key == "keys" or key == "parts") and named[key] or nil
		end })
		known[node] = own
	end
	return own
end

return wrapping
