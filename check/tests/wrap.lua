-- `caretaker` and `membrane` of docs/types.md, with `finally` and `texts`. At runtime nothing knows types: what is
-- found out here by looking at values is right because check/wrapping.lua lets only types through where it is.
local error, getmetatable, next, pcall, select, setmetatable, tostring, type =
	error, getmetatable, next, pcall, select, setmetatable, tostring, type

-- In the metatable of what stands for an object: that object, the one below all of these, and something that lives as
-- long as it does. Of a `self`, also ask(name, function), which gives nothing for what the caretaker's table has.
local OF, BARE, ASK, KEEPS = {}, {}, {}, {}

local function note(value, key)
	local shared = type(value) == "table" and getmetatable(value)
	return shared and shared[key]
end

-- convert(value, side) for each of `count` values. LuaJIT compiles it for up to 3.
local function each(convert, side, count, value, ...)
	if count == 0 then
		return
	elseif count == 1 then
		return (convert(value, side))
	elseif count == 2 then
		return convert(value, side), (convert((...), side))
	elseif count == 3 then
		local second, third = ...
		return convert(value, side), convert(second, side), (convert(third, side))
	end
	return convert(value, side), each(convert, side, count - 1, ...)
end

local function has_functions(value)
	local shared = getmetatable(value)
	if shared and shared.__index then
		return true
	end
	for _, item in next, value do
		if type(item) == "function" then
			return true
		end
	end
	return false
end

-- Stands for an object: a function under a name is ask(name, function), all else is read(name) and write(name, value).
local function new_face(object, ask, read, write)
	local bare, made, made_for = note(object, BARE) or object, {}, {}
	return setmetatable({}, { [OF] = object, [BARE] = bare, __index = function(_, name)
		-- Not `object[name]`, as that would go through the `around` of another one.
		if type(bare[name]) ~= "function" then
			return read(name)
		end
		local func = object[name]
		if made_for[name] ~= func then
			made[name], made_for[name] = ask(name, func), func
		end
		return made[name]
	end, __newindex = function(_, name, value)
		write(name, value)
	end })
end

-- make(name), made only once for each name, as LuaJIT compiles no function that makes a closure.
local function kept(make)
	local made = {}
	return function(name)
		local one = made[name]
		if not one then
			one = make(name)
			made[name] = one
		end
		return one
	end
end

-- around(is_inward, name, call, ...). is_deep: whether what comes through gets a face too
local function boundary(object, around, special, is_deep)
	-- beyond[side][value]: what stands on the other side for a value of this one. The object's own side is `true`.
	local beyond = { [true] = setmetatable({}, { __mode = "kv" }), [false] = setmetatable({}, { __mode = "kv" }) }
	local new_object, guarded, passed

	local function pair(side, value, other)
		beyond[side][value], beyond[not side][other] = other, value
	end

	local function cross(value, side)
		local kind = type(value)
		if kind ~= "table" and kind ~= "function" then
			return value
		end
		local other = beyond[side][value]
		if other or not is_deep then
			return other or value
		elseif kind == "function" then
			other = guarded(side, "a function", value, cross)
			pair(side, value, other)
			return other
		elseif has_functions(value) then
			return new_object(side, value)
		end
		for key, item in next, value do
			if type(key) == "table" and has_functions(key) or type(item) == "table" and has_functions(item) then
				other = {}
				for one, of in next, value do
					other[cross(one, side)] = cross(of, side)
				end
				return other
			end
		end
		return value
	end

	-- A function of `side` as the other can call it. into(value, not side): for its arguments
	function passed(side, func, into)
		local function back(...)
			return each(cross, side, select("#", ...), ...)
		end
		return function(...)
			return back(func(each(into, not side, select("#", ...), ...)))
		end
	end

	-- The same, with `around`.
	function guarded(side, name, func, into)
		local call = passed(side, func, into)
		local own = special[name]
		return own and function(...)
			return own(call, ...)
		end or function(...)
			return around(side, name, call, ...)
		end
	end

	local function stand_in(side, value, below, ask_first)
		local made = new_face(below, function(name, func)
			-- What the table of that other one has is code of its side, so it gets what it knows there.
			return ask_first(name, func) or passed(not side, value[name], cross)
		end, function(name)
			return below[name]
		end, function(name, given)
			below[name] = given
		end)
		local shared = getmetatable(made)
		shared[KEEPS], shared[ASK] = value, ask_first
		pair(not side, value, made)
		return made
	end

	function new_object(side, inner)
		local self, face
		local function read(name)
			return inner[name]
		end
		local function write(name, value)
			inner[name] = value
		end
		local function ask(name, func)
			return not special[name] and function(...)
				return around(side, name, func, ...)
			end
		end
		self = new_face(inner, function(name, func)
			return ask(name, func) or function(...)
				return special[name](func, ...)
			end
		end, read, write)
		getmetatable(self)[ASK] = ask

		-- The `self` of another boundary around this face, for the inside: it asks that one first, and has the object's
		-- own fields.
		local function seen_from_inside(value)
			local of, ask_first = note(value, OF), note(value, ASK)
			local below = of == face and self or of and ask_first and seen_from_inside(of)
			return below and (beyond[not side][value] or stand_in(side, value, below, ask_first))
		end
		local function into(value)
			if value == face then
				return self
			end
			return seen_from_inside(value) or cross(value, not side)
		end
		local reading, assigning = kept(function(name)
			return function()
				return cross(inner[name], side)
			end
		end), kept(function(name)
			return function(given)
				inner[name] = cross(given, not side)
			end
		end)
		face = new_face(inner, function(name, func)
			return guarded(side, name, func, into)
		end, function(name)
			return around(side, name, reading(name))
		end, function(name, value)
			around(side, name .. " =", assigning(name), value)
		end)
		getmetatable(self)[KEEPS] = face
		beyond[side][self] = face
		pair(side, inner, face)
		return face
	end

	return new_object(true, object)
end

local library = {}

function library.caretaker(object, around, special)
	return boundary(object, function(_, ...)
		return around(...)
	end, special or {}, false)
end

function library.membrane(object, around)
	return boundary(object, around, {}, true)
end

local function ended(after, what, good, ...)
	if good then
		after(what)
		return ...
	end
	local why = ...
	after(what, type(why) == "string" and why or "an error without a text")
	error(why, 0)
end

-- What call(...) gives. Then, or when that raised an error, which goes on, calls after(what, why?).
function library.finally(after, what, call, ...)
	return ended(after, what, pcall(call, ...))
end

function library.texts(...)
	-- Whether a `nil` at the end was passed or left out is nothing that a program can know.
	local list, count = {}, select("#", ...)
	while count > 0 and select(count, ...) == nil do
		count = count - 1
	end
	for index = 1, count do
		local value = select(index, ...)
		local kind = type(value)
		list[index] = (kind == "table" or kind == "function") and kind or tostring(value)
	end
	return list
end

return library
