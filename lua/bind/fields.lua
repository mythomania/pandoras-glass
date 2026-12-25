-- Finds a field of an object of C's by its path, as functions of their own read and write it: docs/c.md, "Fields of C's
-- objects". Data only: where it is, and what has to be asked. core.reader and core.writer do it.
--
-- fields.find(record, path, about, is_address) -> a Field, or nil and why. path: "time_base.num". A number in it is the place in an
--   array: "data.0". The last part can begin with "set_". about(record, field) -> what claims say
--   that an address in a field leads to: "one", the field with the number of elements, "string", or nil
--   is_address: an array or struct at the end isn't gone into, and it's about where it is
-- fields.names(record, about, is_left_out) -> the paths of all that can be read in an object, for whoever wants every function
--   there is. is_left_out: has the structs to which no path leads through an address, as they are objects themselves
--
-- An access, such as "int32_t +40>+8#4", is the type of a value and how to get to it from the address of the object: add 40 bytes, take the
-- address that is there, add 8, and 4 times the index that Lua gave. Without a type it's the place itself: " +40"
local expressions = require("bind.expressions")

--: local Type = expressions.Type
--: local Record = expressions.Record
--: Index = { count = Number, length = String }
--   How many elements an array has, or, with an address, the access that gives the number
--: Field = { record = Record, type = Type, access = String, indexes = List(Index), is_set = Boolean, is_optional = Boolean,
--:     length = String, keys = List(String), at = Number }
--   record: of the object. type: at the end. is_optional: an address on the way can be NULL. length: the access that gives
--     the number of elements that the address at the end leads to, or "". keys: under which claims about the last field are
--: About = Function({ Record, String }, { Optional(String) })
--: Found = { type = Type, offset = Number, at = Number, is_bits = Boolean }

local resolve = expressions.resolve

local fields = {}

-- The type of a value for LuaJIT, or "".
local function value_type(type)
	--: is(type, Type)
	local target = resolve(type)
	if target.kind == "boolean" then
		-- As a number, as nobody knows what is in it.
		return "uint8_t"
	elseif target.kind == "integer" or target.kind == "enum" then
		return (target.unsigned and "uint" or "int") .. target.size * 8 .. "_t"
	elseif target.kind == "float" then
		return target.size == 4 and "float" or target.size == 8 and "double" or ""
	end
	return target.kind == "pointer" and "void *" or ""
end

-- A field of a struct, also of one without a name inside of it.
local function field_of(record, name)
	--: is(record, Record); is(name, String)
	for _, field in ipairs(record.fields) do
		local inner = resolve(field.type).record
		if field.name == name then
			local found = { type = field.type, offset = field.offset, at = field.at, is_bits = field.bits ~= nil }
			--: is(found, Found)
			return found
		elseif not field.name and inner and resolve(field.type).kind == "record" then
			local found = field_of(inner, name)
			if found then
				found.offset = found.offset + field.offset
				return found
			end
		end
	end
	return nil
end

local function size_of(type)
	--: is(type, Type)
	local target = resolve(type)
	local record = target.record
	if target.kind == "array" then
		local to = target.to
		return (target.count or 0) * (to and size_of(to) or 0)
	elseif target.kind == "record" then
		return record and record.is_complete and record.size or 0
	end
	return target.size
end
--: is_function(size_of, { Type }, { Number })

local function parts_of(path)
	--: is(path, String)
	local parts = {}
	--: is(parts, List(String))
	for part in path:gmatch("[^.]+") do
		parts[#parts + 1] = part
	end
	return parts
end

local function walk(start, parts, about, is_address)
	--: is(start, Record); is(parts, List(String)); is(about, About); is(is_address, Boolean)
	local found = { record = start, type = { kind = "void", size = 0, unsigned = false, variadic = false, const = false }, access = "",
		indexes = {}, is_set = false, is_optional = false, length = "", keys = {}, at = 0 }
	--: is(found, Field)
	local record, path, offset, at = start, "", 0, 1
	--: is(record, Optional(Record))
	local function add_offset()
		path, offset = path .. (offset > 0 and "+" .. offset or ""), 0
	end
	while at <= #parts do
		local name = parts[at] or ""
		local own = record
		local field = own and field_of(own, name)
		if not own or not field or field.is_bits then
			return nil, field and "`" .. name .. "` is only some bits" or "there's no field " .. name
		end
		local before, before_offset = path, offset
		offset, found.at = offset + field.offset, field.at
		found.keys = { own.tag .. "/" .. name }
		local type = field.type
		at = at + 1
		local is_indexed = false
		while resolve(type).kind == "array" and not (is_address and at > #parts) do
			local array = resolve(type)
			local to, count = array.to, array.count or 0
			local index = tonumber(parts[at] or "")
			if not to or size_of(to) == 0 then
				return nil, "nobody knows how large an element of `" .. name .. "` is"
			elseif index then
				if index >= count then
					return nil, "`" .. name .. "` has " .. count .. " elements"
				end
				offset, at = offset + index * size_of(to), at + 1
			else
				if is_indexed then
					return nil, "an array of arrays isn't built"
				end
				is_indexed = true
				add_offset()
				path = path .. "#" .. size_of(to)
				found.indexes[#found.indexes + 1] = { count = count, length = "" }
			end
			type = to
		end
		record = nil
		local target = resolve(type)
		if target.kind == "pointer" then
			local to = target.to
			local pointed = to and resolve(to)
			local what = about(own, name)
			local length = ""
			if what and what ~= "one" and what ~= "string" then
				-- The number of elements is beside the address. If there are several addresses, so are the numbers.
				local counter = field_of(own, what)
				local counted = counter and resolve(counter.type)
				local to_number = counted and counted.kind == "array" and counted.to or nil
				local step = to_number and is_indexed and "#" .. size_of(to_number) or ""
				local number = counter and value_type(to_number or counter.type) or ""
				if not counter or not number:find("int") or (step ~= "") ~= (is_indexed) then
					return nil, "`" .. what .. "` isn't the number of elements of `" .. name .. "`"
				end
				length = number .. " " .. before .. "+" .. before_offset + counter.offset .. step
			end
			local is_list = length ~= "" and pointed ~= nil and (pointed.kind == "pointer" or pointed.kind == "record")
			local is_last = at > #parts
			if to and pointed and is_list then
				if is_indexed or #found.indexes > 0 then
					return nil, "a list in an array isn't built"
				end
				add_offset()
				path, found.is_optional = path .. ">#" .. size_of(to), true
				found.indexes[1] = { count = 0, length = length }
				type, target = to, pointed
				if size_of(to) == 0 then
					return nil, "nobody knows how large an element of `" .. name .. "` is"
				end
			end
			if target.kind == "record" then
				record = target.record
			elseif not is_last then
				local inner = target.to and resolve(target.to)
				if not is_list and what ~= "one" then
					return nil, "nothing says that `" .. name .. "` leads to one struct: is_one(...)"
				end
				add_offset()
				path, found.is_optional = path .. ">", true
				record = inner and inner.record
			elseif not is_list then
				found.length = length
			end
		elseif target.kind == "record" then
			record = target.record
		end
		found.type = type
	end
	add_offset()
	local type = value_type(found.type)
	if is_address and (resolve(found.type).kind == "array" or resolve(found.type).kind == "record") then
		type = ""
	elseif type == "" then
		return nil, "it isn't a value that Lua can be given"
	end
	found.access = type .. " " .. path
	return found, nil
end

function fields.find(record, path, about, is_address)
	--: is(record, Record); is(path, String); is(about, About); is(is_address, Boolean)
	local parts = parts_of(path)
	local found, why = walk(record, parts, about, is_address)
	local last = (parts[#parts] or ""):match("^set_(.+)$")
	if not found and last then
		parts[#parts] = last
		found, why = walk(record, parts, about, false)
		if found then
			found.is_set = true
			if #found.indexes > 0 or found.is_optional or found.access:find("^void") then
				return nil, "writing is only built for numbers in the object itself"
			end
		end
	end
	return found, why
end
--: is_function(fields.find, { Record, String, About, Boolean }, { Optional(Field), Optional(String) })

function fields.names(record, about, is_left_out)
	--: is(record, Record); is(about, About); is(is_left_out, Map(Record, String))
	local names = {}
	--: is(names, List(String))
	local inside = {}
	--: is(inside, Map(Record, Boolean))
	-- Through arrays and addresses of which claims say what is there, but not into structs that are objects themselves, or
	-- back into one on the way.
	local function add(own, prefix)
		--: is(own, Record); is(prefix, String)
		inside[own] = true
		for _, field in ipairs(own.fields) do
			local target, name = resolve(field.type), field.name
			while target.kind == "array" and target.to do
				target = resolve(target.to)
			end
			local is_pointer = target.kind == "pointer"
			local is_claimed = is_pointer and name ~= nil and about(own, name) ~= nil
			while is_claimed and target.kind == "pointer" and target.to do
				target = resolve(target.to)
			end
			local inner = target.record
			if target.kind == "record" and inner then
				if not inside[inner] and not (is_pointer and is_left_out[inner]) then
					add(inner, name and prefix .. name .. "." or prefix)
				end
			elseif name and not name:find("^_") and (is_claimed or not is_pointer) then
				names[#names + 1] = prefix .. name
			end
		end
		inside[own] = nil
	end
	add(record, "")
	return names
end

return fields
