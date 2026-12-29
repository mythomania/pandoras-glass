-- Binary packets as the documents about SSH write them (RFC 4251, section 5), and what lua/net/from_specifications/extract.lua makes of them.
--
--   packets.read(text) -> a Description: { numbers, packets, after }. numbers: all "#define"s. packets: the fields of each, by name. after: which others the
--     text names after it, in their order
--   packets.write(fields, values, others) -> bytes. others: by a type that isn't one of RFC 4251, what reads and writes it
--   packets.take(fields, bytes, others) -> values, or nil if it's too short
--   packets.type(fields, others) -> a record
-- A field is only there if its flag is set in "flags", which write works out itself. Fields that are repeated become "each", a list of records.
local json = require("web.json")
local types = require("net.types")

local M = {}

--: local Json = json.Json
--: Values = Map(String, Json)
--: Field = { type = String, name = String, flag = Optional(String) }
--: Fields = { all = List(Field), each = Optional(List(Field)) }
--: Description = { numbers = Map(String, Number), packets = Map(String, Fields), after = Map(String, List(String)) }
--: Other = { type = types.Type, write = Function({ Json }, { String }), take = Function({ String, Number }, { Optional(Json), Number }) }
--: Others = Map(String, Other)

local NONE = {}
--: is(NONE, Values)

function M.read(text)
	--: is(text, String)
	local numbers, packets, after = {}, {}, {}
	--: is(numbers, Map(String, Number)); is(packets, Map(String, Fields)); is(after, Map(String, List(String)))
	local now, into = nil, nil
	--: is(now, Optional(Fields)); is(into, Optional(List(Field)))
	for line in (text .. "\n"):gmatch("([^\n]*)\n") do
		--: is(line, String)
		local name, value = line:match("^([%w_]+) = (%w+)$")
		if name and value then numbers[name] = tonumber(value) or 0
		elseif line:find("^%S") and not line:find("^#") then
			local all = {}
			--: is(all, List(Field))
			local own = { all = all, each = nil }
			--: is(own, Fields)
			local names, rest = line:match("^(.-) %-> (.*)$")
			local list = {}
			--: is(list, List(String))
			for one in (rest or ""):gmatch("%S+") do list[#list + 1] = one end
			for one in (names or line):gmatch("%S+") do
				packets[one], after[one] = own, list
				now = packets[one]
			end
			into = now and now.all
		elseif line:find("repeated:", 1, true) and now then
			now.each = {}
			into = now.each
		else
			local kind, called, flag = line:match("^%s+(%S+) (%S+) if (%S+)$")
			if not kind then kind, called = line:match("^%s+(%S+) (%S+)$") end
			if kind and called and into then into[#into + 1] = { type = kind, name = called, flag = flag } end
		end
	end
	return { numbers = numbers, packets = packets, after = after }
end
--: is_function(M.read, { String }, { Description })

local function number(value, size)
	--: is(value, Number)
	--: is(size, Number)
	local parts = {}
	--: is(parts, List(String))
	for i = size - 1, 0, -1 do parts[#parts + 1] = string.char(math.floor(value / 256 ^ i) % 256) end
	return table.concat(parts)
end
local function number_at(bytes, at, size)
	--: is(bytes, String)
	--: is(at, Number)
	--: is(size, Number)
	if at + size - 1 > #bytes then return nil end
	local value = 0
	for i = at, at + size - 1 do value = value * 256 + (bytes:byte(i) or 0) end
	return value
end
--: is_function(number_at, { String, Number, Number }, { Optional(Number) })
M.number, M.number_at = number, number_at
local SIZES = { byte = 1, uint32 = 4, uint64 = 8 }
--: is(SIZES, Map(String, Number))

local function one(kind, value, others)
	--: is(kind, String)
	--: is(value, Optional(Json))
	--: is(others, Others)
	local size, other = SIZES[kind], others[kind]
	if size then return number(type(value) == "number" and value or 0, size) end
	if other then return other.write(value == nil and { is = "object", fields = NONE } or value) end
	if kind == "boolean" then return value == true and "\1" or "\0" end
	local text = type(value) == "string" and value or ""
	return number(#text, 4) .. text
end
--: is_function(one, { String, Optional(Json), Others }, { String })

function M.write(fields, values, others)
	--: is(fields, List(Field))
	--: is(values, Values)
	--: is(others, Others)
	local parts = {}
	--: is(parts, List(String))
	for _, field in ipairs(fields) do parts[#parts + 1] = one(field.type, values[field.name], others) end
	return table.concat(parts)
end
--: is_function(M.write, { List(Field), Values, Others }, { String })

local function take_one(kind, bytes, at, others)
	--: is(kind, String)
	--: is(bytes, String)
	--: is(at, Number)
	--: is(others, Others)
	local size, other = SIZES[kind], others[kind]
	if size then return number_at(bytes, at, size), at + size end
	if other then return other.take(bytes, at) end
	if kind == "boolean" then return number_at(bytes, at, 1) ~= 0, at + 1 end
	local length = number_at(bytes, at, 4)
	if not length or at + 3 + length > #bytes then return nil, at end
	return bytes:sub(at + 4, at + 3 + length), at + 4 + length
end
--: is_function(take_one, { String, String, Number, Others }, { Optional(Json), Number })
M.take_one = take_one

function M.take(fields, bytes, others)
	--: is(fields, Fields)
	--: is(bytes, String)
	--: is(others, Others)
	local values, at = {}, 1
	--: is(values, Values)
	for _, field in ipairs(fields.all) do
		local value, stop = take_one(field.type, bytes, at, others)
		-- Later versions of a protocol have more at the end, and earlier ones less.
		if value == nil then return at > #bytes and values or nil end
		values[field.name], at = value, stop
	end
	local each = fields.each
	if each then
		local items = {}
		--: is(items, List(Json))
		while at <= #bytes do
			local own = {}
			--: is(own, Values)
			for _, field in ipairs(each) do
				local value, stop = take_one(field.type, bytes, at, others)
				if value == nil then return nil end
				own[field.name], at = value, stop
			end
			items[#items + 1] = { is = "object", fields = own }
		end
		values.each = { is = "list", items = items }
	end
	return values
end
--: is_function(M.take, { Fields, String, Others }, { Optional(Values) })

function M.type(fields, others)
	--: is(fields, List(Field))
	--: is(others, Others)
	local list = {}
	--: is(list, List(types.Field))
	for _, field in ipairs(fields) do
		local other = others[field.type]
		local own = { is = "bytes" }
		--: is(own, types.Type)
		if other then own = other.type elseif SIZES[field.type] then own = { is = "number", is_whole = true, least = 0, most = 256 ^ (SIZES[field.type] or 4) - 1 } elseif field.type == "boolean" then own = { is = "boolean" } end
		list[#list + 1] = { name = field.name, type = own, is_required = not other and not field.flag }
	end
	return { is = "record", fields = list, others = nil }
end
--: is_function(M.type, { List(Field), Others }, { types.Record })

return M
