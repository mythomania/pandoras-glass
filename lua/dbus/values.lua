-- Values of types that are only known while the program runs: what is in a variant, and everything of a service that nobody wrote
-- code for. Each says what kind it is.
--
--   number(n), whole(n) (64 bits: wire.Whole), text(s) (also paths and signatures), flag(b), bytes(s) (an array of bytes), handle(fd),
--   items(list) (arrays, structs, and an entry of a dictionary as its key and its value) and variant(signature, value) make one
--   as_number and so on -> what is in it, or nil if it's of another kind: others may send anything. as_whole also takes a number
--   get(variants, key) -> the value in the variant that a dictionary of options, a{sv}, has there, or nil
--   read(reader, type), write(writer, type, value): type: types.Type. An error if it doesn't fit
--   read_variant(reader), write_variant(writer, variant)
local libc = require("c.libc")
local types = require("dbus.types")
local wire = require("dbus.wire")

local M = {}

--: local Whole = wire.Whole
--: local Descriptor = libc.Descriptor
--: NumberValue = { type = "number", number = Number }
--: WholeValue = { type = "whole", whole = Whole }
--: TextValue = { type = "text", text = String }
--: FlagValue = { type = "flag", flag = Boolean }
--: BytesValue = { type = "bytes", bytes = String }
--: HandleValue = { type = "handle", handle = Descriptor }
--: ItemsValue = { type = "items", items = List(Value) }
--: Variant = { type = "variant", signature = String, value = Value }
--: Value = OneOf(NumberValue, WholeValue, TextValue, FlagValue, BytesValue, HandleValue, ItemsValue, Variant)

function M.number(n) return { type = "number", number = n } end
--: is_function(M.number, { Number }, { NumberValue })
function M.whole(n) return { type = "whole", whole = n } end
--: is_function(M.whole, { Whole }, { WholeValue })
function M.text(s) return { type = "text", text = s } end
--: is_function(M.text, { String }, { TextValue })
function M.flag(b) return { type = "flag", flag = b } end
--: is_function(M.flag, { Boolean }, { FlagValue })
function M.bytes(s) return { type = "bytes", bytes = s } end
--: is_function(M.bytes, { String }, { BytesValue })
function M.handle(fd) return { type = "handle", handle = fd } end
--: is_function(M.handle, { Descriptor }, { HandleValue })
function M.items(list) return { type = "items", items = list } end
--: is_function(M.items, { List(Value) }, { ItemsValue })
function M.variant(signature, value) return { type = "variant", signature = signature, value = value } end
--: is_function(M.variant, { String, Value }, { Variant })

function M.as_number(v)
	--: is(v, Optional(Value))
	return v and v.type == "number" and v.number or nil
end
function M.as_whole(v)
	--: is(v, Optional(Value))
	if not v then return nil end
	if v.type == "whole" then return v.whole end
	if v.type == "number" then return v.number end
	return nil
end
--: is_function(M.as_whole, { Optional(Value) }, { Optional(Whole) })
function M.as_text(v)
	--: is(v, Optional(Value))
	return v and v.type == "text" and v.text or nil
end
function M.as_flag(v)
	--: is(v, Optional(Value))
	if v and v.type == "flag" then return v.flag end
	return nil
end
function M.as_bytes(v)
	--: is(v, Optional(Value))
	return v and v.type == "bytes" and v.bytes or nil
end
function M.as_items(v)
	--: is(v, Optional(Value))
	return v and v.type == "items" and v.items or nil
end

function M.get(variants, key)
	--: is(variants, Map(String, Variant))
	--: is(key, String)
	local found = variants[key]
	return found and found.value or nil
end
--: is_function(M.get, { Map(String, Variant), String }, { Optional(Value) })

local read_value

function M.read_variant(from)
	--: is(from, wire.Reader)
	-- Each step inside another has at least a variant or an array between them, and the specification allows 64.
	from.depth = from.depth + 1
	if from.depth > 64 then error("too many variants in each other", 0) end
	local signature = from:g()
	local one, why = types.one(signature)
	if not one then error(why or "", 0) end
	local value = read_value(from, one)
	from.depth = from.depth - 1
	return M.variant(signature, value)
end
--: is_function(M.read_variant, { wire.Reader }, { Variant })

function read_value(from, wanted)
	--: is(from, wire.Reader)
	--: is(wanted, types.Type)
	local code = wanted.code
	if code == "y" then return M.number(from:y()) end
	if code == "n" then return M.number(from:n()) end
	if code == "q" then return M.number(from:q()) end
	if code == "i" then return M.number(from:i()) end
	if code == "u" then return M.number(from:u()) end
	if code == "d" then return M.number(from:d()) end
	if code == "x" then return M.whole(from:x()) end
	if code == "t" then return M.whole(from:t()) end
	if code == "b" then return M.flag(from:b()) end
	if code == "s" or code == "o" then return M.text(from:s()) end
	if code == "g" then return M.text(from:g()) end
	if code == "h" then return M.handle(from:h()) end
	if code == "v" then return M.read_variant(from) end
	if code == "a" then
		local item = wanted.of[1]
		if not item then error("an array of nothing", 0) end
		if item.code == "y" then return M.bytes(from:ay()) end
		return M.items(wire.items(from, wire.alignment(item.code), function(reader) return read_value(reader, item) end))
	end
	from:struct()
	local fields = {}
	--: is(fields, List(Value))
	for place, field in ipairs(wanted.of) do fields[place] = read_value(from, field) end
	return M.items(fields)
end
--: is_function(read_value, { wire.Reader, types.Type }, { Value })
M.read = read_value

local function write_value(to, wanted, value)
	--: is(to, wire.Writer)
	--: is(wanted, types.Type)
	--: is(value, Value)
	local code = wanted.code
	if value.type == "number" then
		local number = value.number
		if code == "y" then return to:y(number) end
		if code == "n" then return to:n(number) end
		if code == "q" then return to:q(number) end
		if code == "i" then return to:i(number) end
		if code == "u" then return to:u(number) end
		if code == "d" then return to:d(number) end
		if code == "x" then return to:x(number) end
		if code == "t" then return to:t(number) end
	elseif value.type == "whole" then
		if code == "x" then return to:x(value.whole) end
		if code == "t" then return to:t(value.whole) end
	elseif value.type == "text" then
		if code == "s" then return to:s(value.text) end
		if code == "o" then return to:o(value.text) end
		if code == "g" then return to:g(value.text) end
	elseif value.type == "flag" then
		if code == "b" then return to:b(value.flag) end
	elseif value.type == "handle" then
		if code == "h" then return to:h(value.handle) end
	elseif value.type == "bytes" then
		if wanted.text == "ay" then return to:ay(value.bytes) end
	elseif value.type == "variant" then
		if code == "v" then return M.write_variant(to, value) end
	elseif value.type == "items" then
		local items = value.items
		local item = wanted.of[1]
		if code == "a" and item then
			return wire.write_items(to, wire.alignment(item.code), items, function(writer, one) write_value(writer, item, one) end)
		elseif code == "(" or code == "{" then
			if #items ~= #wanted.of then error(("%s has %d parts, not %d"):format(wanted.text, #wanted.of, #items), 0) end
			to:struct()
			for place, field in ipairs(wanted.of) do
				local one = items[place]
				if one then write_value(to, field, one) end
			end
			return
		end
	end
	error(("a value of the kind %s can't be sent as %s"):format(value.type, wanted.text), 0)
end
--: is_function(write_value, { wire.Writer, types.Type, Value }, {})
M.write = write_value

function M.write_variant(to, variant)
	--: is(to, wire.Writer)
	--: is(variant, Variant)
	local one, why = types.one(variant.signature)
	if not one then error(why or "", 0) end
	to:g(variant.signature)
	write_value(to, one, variant.value)
end
--: is_function(M.write_variant, { wire.Writer, Variant }, {})

return M
