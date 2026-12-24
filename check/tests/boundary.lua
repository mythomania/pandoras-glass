-- `Wrap` for the interpreter of the core. Unlike tests/wrap.lua, this goes by the types, as the sketch of a
-- proof in docs/types.md does. So a difference shows where the library takes data for an object or the other way around.
--
-- boundary(tools) -> { wrap(from, way, around, special) -> record, read(part) }. tools: NONE,
--   apply(func, args, count), view(record, named)
-- A function made here is { native = function(args) -> results, or nothing and the error }. A part made here has
-- get() -> value, or nothing and the error, and set(value) -> error?
local wrapping = require("wrapping")
local core = require("core")

return function(tools)
	local NONE, apply = tools.NONE, tools.apply

	local function whole(record)
		return record.whole or record
	end

	local function read(part)
		if part.tag then
			return part.tag
		elseif part.get then
			return part.get()
		end
		return part.value
	end

	local function put(part, value)
		if part.set then
			return part.set(value)
		end
		part.value = value
		return nil
	end

	local function native(called, func)
		return { params = called.params, native = func }
	end

	-- The type of a function that a part is, for a method with the instance first; and the function.
	local function function_of(full, key, part)
		if part.method then
			local shown = full.named.parts[key].type
			return core.func({ full.named, unpack(shown.params) }, shown.results), part.method
		end
		return wrapping.function_at(full.named, key)
	end

	-- A record with the parts of `full`, whose functions are made by make(key, type, function, record).
	local function new_face(full, make, get, set)
		local face = { id = {}, named = full.named, parts = {}, has_metatable = true, of = full }
		for key, part in pairs(full.parts) do
			local called, func = function_of(full, key, part)
			local cache = {}
			local function wrapped(value)
				cache[value] = cache[value] or make(key, called, value, face)
				return cache[value]
			end
			if part.method then
				face.parts[key] = { method = wrapped(func), self = face }
			elseif part.tag then
				face.parts[key] = part
			else
				local shown = full.named.parts[key].type
				face.parts[key] = { get = function()
					if called then
						local value, failed = read(part)
						if value == nil then
							return nil, failed
						elseif value ~= NONE then
							return value.some and { some = wrapped(value.some) } or wrapped(value)
						end
					end
					return get(key, part, shown)
				end, set = function(value)
					return set(key, part, shown, value)
				end }
			end
		end
		return face
	end

	local function read_direct(_, part)
		return read(part)
	end
	local function put_direct(_, part, _, value)
		return put(part, value)
	end

	local function wrap(from, way, around, special)
		-- beyond[side][record's id or function]: what stands on the other side for a value of this one
		local beyond = { [true] = {}, [false] = {} }
		local is_deep = way == "membrane"
		local cross, new_object

		-- Calls `around` for a function of `side`: with name, a function of Lists, and arguments.
		local function ask(side, name, func, args)
			local given = { name, { native = function(inner)
				local list, why = func(inner[1].list)
				if not list then
					return nil, why
				end
				return { { list = list } }
			end }, { list = args } }
			if is_deep then
				table.insert(given, 1, side)
			end
			local results, failed = apply(around, given, 1)
			if not results then
				return nil, failed
			end
			return results[1].list
		end

		local function cross_all(types, values, side)
			local list = {}
			for index, value in ipairs(values) do
				list[index] = types[index] and cross(types[index], value, side) or value
			end
			return list
		end

		-- What calls a function of `side` from the other. into(type, value): for its arguments
		local function passed(called, func, side, into)
			return function(args)
				local given = {}
				for index, value in ipairs(args) do
					given[index] = into(called.params[index], value)
				end
				local results, failed = apply(func, given, #called.results)
				if not results then
					return nil, failed
				end
				return cross_all(called.results, results, side)
			end
		end

		function cross(wanted, value, side)
			local kind = wanted.kind
			if kind == "Optional" then
				return value == NONE and NONE or { some = cross(wanted.of, value.some, side) }
			elseif kind == "Map" then
				if not is_deep or wrapping.is_data(wanted) then
					return value
				end
				local map = {}
				for _, entry in ipairs(value.map) do
					if entry.value ~= nil then
						map[#map + 1] = { key = cross(wanted.key, entry.key, side), value = cross(wanted.value, entry.value, side) }
					end
				end
				return { map = map }
			elseif kind == "OneOf" then
				local record = cross(value.case, value.record, side)
				return record == value.record and value or { case = value.case, record = record }
			elseif kind == "Function" then
				local known = beyond[side][value]
				if not known and is_deep then
					local call = passed(wanted, value, side, function(shown, given)
						return cross(shown, given, not side)
					end)
					known = native(wanted, function(args)
						return ask(side, "a function", call, args)
					end)
					beyond[side][value], beyond[not side][known] = known, value
				end
				return known or value
			elseif kind ~= "Named" or wrapping.is_data(wanted) then
				return value
			end
			local full = whole(value)
			local other = beyond[side][full.id] or is_deep and new_object(side, full)
			return other and tools.view(other, wanted) or value
		end

		-- The object `full` of `side`, for the other.
		function new_object(side, full)
			local self, face
			local function asked(key, called, func)
				return not special[key] and native(called, function(args)
					return ask(side, key, function(given)
						return apply(func, given, #called.results)
					end, args)
				end) or nil
			end
			local function instead(key, called, call)
				return native(called, function(args)
					return apply(special[key], { native(called, call), unpack(args, 1, #args) }, #called.results)
				end)
			end
			self = new_face(full, function(key, called, func)
				return asked(key, called, func) or instead(key, called, function(args)
					return apply(func, args, #called.results)
				end)
			end, read_direct, put_direct)
			self.asked = asked

			local function seen_from_inside(value)
				local below = value.of and (value.of.id == face.id and self or value.asked and seen_from_inside(value.of))
				if not below then
					return nil
				end
				local made = beyond[not side][value.id]
				if not made then
					made = new_face(below, function(key, called, func)
						return value.asked(key, called, func) or native(called, function(args)
							local part = value.parts[key]
							local own = part.method or read(part)
							return passed(called, own.some or own, not side, function(shown, given)
								return cross(shown, given, side)
							end)(args)
						end)
					end, read_direct, put_direct)
					made.asked = value.asked
					beyond[not side][value.id], beyond[side][made.id] = made, value
				end
				return made
			end

			face = new_face(full, function(key, called, func, own_face)
				face = own_face
				local call = passed(called, func, side, function(shown, given)
					if type(given) == "table" and given.id then
						local record = whole(given)
						local inner = record.id == face.id and self or seen_from_inside(record)
						if inner then
							return tools.view(inner, shown)
						end
					end
					return cross(shown, given, not side)
				end)
				return special[key] and instead(key, called, call) or native(called, function(args)
					return ask(side, key, call, args)
				end)
			end, function(key, part, shown)
				local results, failed = ask(side, key, function()
					local value, why = read(part)
					if value == nil then
						return nil, why
					end
					return { cross(shown, value, side) }
				end, {})
				if not results then
					return nil, failed
				end
				return results[1]
			end, function(key, part, shown, value)
				local results, failed = ask(side, key .. " =", function(given)
					local why = put(part, cross(shown, given[1], not side))
					if why then
						return nil, why
					end
					return {}
				end, { value })
				return not results and failed or nil
			end)
			beyond[side][full.id], beyond[side][self.id], beyond[not side][face.id] = face, face, full
			return face
		end

		return tools.view(new_object(true, whole(from)), from.named)
	end

	return { wrap = wrap, read = read }
end
