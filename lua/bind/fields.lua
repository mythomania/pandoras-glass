-- Finds a field of an object of C's by its path, as functions of their own read and write it: docs/c.md, "Fields of C's
-- objects". Data only: where it is, and what has to be asked. core.reader and core.writer do it.
--
-- fields.find(record, path, about, is_address) -> a Field, or nil and why. path: "time_base.num". A number in it is the place in an
--   array: "data.0". The last part can begin with "set_". about(levels) -> what claims say of a field, seen from each struct that it
--   is in without an address between them, the outermost first
--   is_address: an array or struct at the end isn't gone into, and it's about where it is
-- fields.names(record, about, is_left_out) -> the paths of all that can be read in an object, for whoever wants every function
--   there is. is_left_out: has the structs to which no path leads through an address, as they are objects themselves
--
-- fields.inner(record, path) -> a Found: a field by its path from a struct, or nil if there's none, or an address or array on the way
--
-- An access, such as "int32_t +40>+8#4", is the type of a value and how to get to it from the address of the object: add 40 bytes, take the
-- address that is there, add 8, and 4 times the index that Lua gave. Without a type it's the place itself: " +40"
local claims = require("bind.claims")
local expressions = require("bind.expressions")

--: local Type = expressions.Type
--: local Record = expressions.Record
--: local Claim = claims.Claim
--: Index = { count = Number, length = String }
--   How many elements an array has, or, with an address, the access that gives the number
--: Level = { key = String, path = String }
--   A field by its path from a struct. key: the tag of the struct
--: Only = { level = Number, path = String, claim = Claim }
--   Something is only there while the field at `path` has one of some values. level: from which of the structs
--: Said = { leads = String, level = Number, length = String, times = String, less = Number, count = Number, only = List(Only) }
--   leads: "one" struct, a "string", as many elements as the field `length` of that level says: "list", as many as its fields
--     `length` and `times` multiplied, each less `less`: "product", always `count` elements: "fixed", or ""
--: Condition = { access = String, claim = Claim }
--: Within = { record = Record, offset = Number, path = String }
--: Field = { record = Record, type = Type, access = String, indexes = List(Index), is_set = Boolean, is_optional = Boolean,
--:     length = String, times = String, less = Number, count = Number, keys = List(String), at = Number, conditions = List(Condition), is_shared = Boolean, within = List(Within) }
--   record: of the object. type: at the end. is_optional: an address on the way can be NULL. length: the access that gives
--     the number of elements that the address at the end leads to, or "". times: that of a second number, with which it's multiplied
--     after each lost `less`, or "". count: how many there always are, or 0. keys: under which claims about the last field are
--     conditions: what a claim says has to be there for it, the first ones first. An access can lead through what
--     those before it are about. within: the structs around the field, how far it is from where each begins, and its path there. is_shared: it's in a union, and nothing says when it's what the union holds
--: About = Function({ List(Level) }, { Said })
--: Found = { type = Type, offset = Number, at = Number, is_bits = Boolean, is_shared = Boolean }
--: Base = { key = String, path = String, record = Record, access = String, offset = Number }
--   A struct on the way: where it begins, and the path from there to where one is.

local resolve = expressions.resolve

local fields = {}

-- The type of a value for LuaJIT, or "".
function fields.value_type(type)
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
			local found = { type = field.type, offset = field.offset, at = field.at, is_bits = field.bits ~= nil,
				is_shared = record.is_union }
			--: is(found, Found)
			return found
		elseif not field.name and inner and resolve(field.type).kind == "record" then
			local found = field_of(inner, name)
			if found then
				found.offset = found.offset + field.offset
				found.is_shared = found.is_shared or record.is_union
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

function fields.inner(record, path)
	--: is(record, Record); is(path, String)
	local own, offset, found = record, 0, nil
	--: is(own, Optional(Record)); is(found, Optional(Found))
	for _, name in ipairs(parts_of(path)) do
		local index, array = tonumber(name), found and resolve(found.type)
		local to = array and array.kind == "array" and array.to or nil
		if index and found and array and to then
			if index >= (array.count or 0) or size_of(to) == 0 then
				return nil
			end
			offset, found.type = offset + index * size_of(to), to
		else
			found = own and field_of(own, name)
			if not found or found.is_bits then
				return nil
			end
			offset = offset + found.offset
		end
		local type = resolve(found.type)
		own = type.kind == "record" and type.record or nil
	end
	if found then
		found.offset = offset
	end
	return found
end
--: is_function(fields.inner, { Record, String }, { Optional(Found) })

local function walk(start, parts, about, is_address)
	--: is(start, Record); is(parts, List(String)); is(about, About); is(is_address, Boolean)
	local found = { record = start, type = { kind = "void", size = 0, unsigned = false, variadic = false, const = false }, access = "",
		indexes = {}, is_set = false, is_optional = false, length = "", times = "", less = 0, count = 0, keys = {}, at = 0, conditions = {}, is_shared = false, within = {} }
	--: is(found, Field)
	-- The structs around the place that one has reached, up to the last address. shared: from how many of them each union was
	-- entered of which nothing says yet that it holds this.
	local bases, shared = {}, {}
	--: is(bases, List(Base)); is(shared, List(Number))
	local function enter(own, path, offset)
		--: is(own, Record); is(path, String); is(offset, Number)
		local base = { key = own.tag, path = "", record = own, access = path, offset = offset }
		--: is(base, Base)
		bases[#bases + 1] = base
	end
	enter(start, "", 0)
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
		offset, found.at = offset + field.offset, field.at
		if field.is_shared then
			shared[#shared + 1] = #bases
		end
		found.keys, found.within = {}, {}
		local levels = {}
		--: is(levels, List(Level))
		for index, base in ipairs(bases) do
			base.path = base.path .. (base.path ~= "" and "." or "") .. name
			levels[index] = { key = base.key, path = base.path }
			found.keys[index] = base.key .. "/" .. base.path
			-- Of a field in an object itself, which is all that can be written.
			local around = { record = base.record, offset = offset - base.offset, path = base.path }
			--: is(around, Within)
			found.within[index] = around
		end
		-- What has to be asked before this is there, or why that can't be asked.
		local function add_conditions(list)
			--: is(list, List(Only))
			for _, only in ipairs(list) do
				local base = bases[only.level]
				local decides = base and fields.inner(base.record, only.path)
				local number = decides and fields.value_type(decides.type) or ""
				if not base or not decides or not number:find("int") or resolve(decides.type).size > 4 then
					return claims.show(only.claim) .. " isn't about a number that Lua can compare, in the same struct"
				end
				found.conditions[#found.conditions + 1] = { access = number .. " " .. base.access .. "+" .. base.offset + decides.offset, claim = only.claim }
				-- It says nothing about unions that the struct itself is in.
				for at_ = #shared, 1, -1 do
					if (shared[at_] or 0) >= only.level then
						table.remove(shared, at_)
					end
				end
			end
			return nil
		end
		--: is_function(add_conditions, { List(Only) }, { Optional(String) })
		local said = about(levels)
		local trouble = add_conditions(said.only)
		if trouble then
			return nil, trouble
		end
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
				for _, around in ipairs(found.within) do
					around.path = around.path .. "." .. index
				end
				-- What is said about this one element.
				for _, level in ipairs(levels) do
					level.path = level.path .. "." .. index
				end
				local own_said = about(levels)
				trouble = add_conditions(own_said.only)
				if trouble then
					return nil, trouble
				end
				said = own_said.leads ~= "" and own_said or said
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
			local what, length = said.leads, ""
			if #shared > 0 then
				return nil, "nothing says when `" .. name .. "` is what its union holds: is_only_for(" .. name .. ", ..., ...)"
			end
			local counted_from = bases[said.level]
			if what == "list" and counted_from then
				-- The number of elements is beside the address. If there are several addresses, so are the numbers.
				local counter = fields.inner(counted_from.record, said.length)
				local counted = counter and resolve(counter.type)
				local to_number = counted and counted.kind == "array" and counted.to or nil
				local step = to_number and is_indexed and "#" .. size_of(to_number) or ""
				local number = counter and fields.value_type(to_number or counter.type) or ""
				if not counter or not number:find("int") or (step ~= "") ~= (is_indexed) then
					return nil, "`" .. said.length .. "` isn't the number of elements of `" .. name .. "`"
				end
				length = number .. " " .. counted_from.access .. "+" .. counted_from.offset + counter.offset .. step
			end
			if what == "product" and counted_from then
				local accesses = {}
				--: is(accesses, List(String))
				for index, factor in ipairs({ said.length, said.times }) do
					local counter = fields.inner(counted_from.record, factor)
					local number = counter and fields.value_type(counter.type) or ""
					if not counter or not number:find("int") or resolve(counter.type).size > 4 or is_indexed then
						return nil, "`" .. factor .. "` isn't a number that says how many elements `" .. name .. "` has"
					end
					accesses[index] = number .. " " .. counted_from.access .. "+" .. counted_from.offset + counter.offset
				end
				found.times, found.less = accesses[2] or "", said.less
				length = accesses[1] or ""
			elseif what == "fixed" then
				found.count = said.count
			end
			if (what == "product" or what == "fixed") and at <= #parts then
				return nil, "`" .. name .. "` leads to numbers, and not to a struct"
			end
			local is_list = what == "list" and length ~= "" and pointed ~= nil and (pointed.kind == "pointer" or pointed.kind == "record")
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
				record, bases = target.record, {}
			elseif not is_last then
				local inner = target.to and resolve(target.to)
				if not is_list and what ~= "one" then
					return nil, "nothing says that `" .. name .. "` leads to one struct: is_one(...)"
				end
				add_offset()
				path, found.is_optional = path .. ">", true
				record, bases = inner and inner.record, {}
			elseif not is_list then
				found.length = length
			end
		elseif target.kind == "record" then
			record = target.record
		end
		if record then
			enter(record, path, offset)
		end
		found.type = type
	end
	add_offset()
	local type = fields.value_type(found.type)
	if is_address and (resolve(found.type).kind == "array" or resolve(found.type).kind == "record") then
		type = ""
	elseif type == "" then
		return nil, "it isn't a value that Lua can be given"
	end
	found.access, found.is_shared = type .. " " .. path, #shared > 0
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
			elseif found.is_shared then
				return nil, "nothing says when `" .. last .. "` is what its union holds: is_only_for(" .. last .. ", ..., ...)"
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
	local function add(own, prefix, outer)
		--: is(own, Record); is(prefix, String); is(outer, List(Level))
		inside[own] = true
		for _, field in ipairs(own.fields) do
			local target, name = resolve(field.type), field.name
			while target.kind == "array" and target.to do
				target = resolve(target.to)
			end
			local is_pointer = target.kind == "pointer"
			local levels = {}
			--: is(levels, List(Level))
			for index, level in ipairs(outer) do
				levels[index] = { key = level.key, path = level.path .. (name and (level.path ~= "" and "." or "") .. name or "") }
			end
			local is_claimed = is_pointer and name ~= nil and about(levels).leads ~= ""
			-- One element of an array of addresses can have claims of its own.
			local array = resolve(field.type)
			for index = 0, is_pointer and not is_claimed and array.kind == "array" and (array.count or 0) - 1 or -1 do
				local of_one = {}
				--: is(of_one, List(Level))
				for at, level in ipairs(levels) do
					of_one[at] = { key = level.key, path = level.path .. "." .. index }
				end
				if name and about(of_one).leads ~= "" then
					names[#names + 1] = prefix .. name .. "." .. index
				end
			end
			while is_claimed and target.kind == "pointer" and target.to do
				target = resolve(target.to)
			end
			local inner = target.record
			if target.kind == "record" and inner then
				if not inside[inner] and not (is_pointer and is_left_out[inner]) then
					levels = is_claimed and {} or levels
					if name then
						levels[#levels + 1] = { key = inner.tag, path = "" }
					end
					add(inner, name and prefix .. name .. "." or prefix, levels)
				end
			elseif name and not name:find("^_") and (is_claimed or not is_pointer) then
				names[#names + 1] = prefix .. name
			end
		end
		inside[own] = nil
	end
	add(record, "", { { key = record.tag, path = "" } })
	return names
end

return fields
