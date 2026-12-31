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
local types = require("dbus.signature_types")
local wire = require("dbus.marshaling")

local M = {}

--: local Whole = wire.Integer64
--: local Descriptor = libc.Descriptor
--: NumberValue = { discriminator = "number", number = Number }
--: WholeValue = { discriminator = "whole", whole = Whole }
--: TextValue = { discriminator = "text", text = String }
--: FlagValue = { discriminator = "flag", flag = Boolean }
--: BytesValue = { discriminator = "bytes", bytes = String }
--: HandleValue = { discriminator = "handle", handle = Descriptor }
--: ItemsValue = { discriminator = "items", items = List(Value) }
--: Variant = { discriminator = "variant", signature = String, value = Value }
--: Value = OneOf(NumberValue, WholeValue, TextValue, FlagValue, BytesValue, HandleValue, ItemsValue, Variant)

function M.number(n)
	--: is(n, Number)
	--: returns(NumberValue)
	return { discriminator = "number", number = n }
end
function M.integer64(n)
	--: is(n, Whole)
	--: returns(WholeValue)
	return { discriminator = "whole", whole = n }
end
function M.text(s)
	--: is(s, String)
	--: returns(TextValue)
	return { discriminator = "text", text = s }
end
function M.flag(b)
	--: is(b, Boolean)
	--: returns(FlagValue)
	return { discriminator = "flag", flag = b }
end
function M.bytes(s)
	--: is(s, String)
	--: returns(BytesValue)
	return { discriminator = "bytes", bytes = s }
end
function M.handle(fd)
	--: is(fd, Descriptor)
	--: returns(HandleValue)
	return { discriminator = "handle", handle = fd }
end
function M.items(list)
	--: is(list, List(Value))
	--: returns(ItemsValue)
	return { discriminator = "items", items = list }
end
function M.variant(signature, value)
	--: is(signature, String); is(value, Value)
	--: returns(Variant)
	return { discriminator = "variant", signature = signature, value = value }
end

function M.as_number(v)
	--: is(v, Optional(Value))
	--: returns(Optional(Number))
	return v and v.discriminator == "number" and v.number or nil
end
function M.as_whole(v)
	--: is(v, Optional(Value))
	--: returns(Optional(Whole))
	if not v then return nil end
	if v.discriminator == "whole" then return v.whole end
	if v.discriminator == "number" then return v.number end
	return nil
end
function M.as_text(v)
	--: is(v, Optional(Value))
	--: returns(Optional(String))
	return v and v.discriminator == "text" and v.text or nil
end
function M.as_flag(v)
	--: is(v, Optional(Value))
	--: returns(Optional(Boolean))
	if v and v.discriminator == "flag" then return v.flag end
	return nil
end
function M.as_bytes(v)
	--: is(v, Optional(Value))
	--: returns(Optional(String))
	return v and v.discriminator == "bytes" and v.bytes or nil
end
function M.as_items(v)
	--: is(v, Optional(Value))
	--: returns(Optional(List(Value)))
	return v and v.discriminator == "items" and v.items or nil
end
-- Returns the value in a variant.
function M.as_variant_value(v)
	--: is(v, Optional(Value))
	--: returns(Optional(Value))
	return v and v.discriminator == "variant" and v.value or nil
end

function M.find_value(variants, key)
	--: is(variants, Map(String, Variant))
	--: is(key, String)
	--: returns(Optional(Value))
	local found = variants[key]
	return found and found.value or nil
end

local read_value

function M.read_variant(from)
	--: is(from, wire.Reader)
	--: returns(Variant)
	-- Each step inside another has at least a variant or an array between them, and the specification allows 64.
	from.depth = from.depth + 1
	if from.depth > 64 then error("too many variants in each other", 0) end
	local signature = from:g()
	local one, why = types.parse_single_type(signature)
	if not one then error(why or "", 0) end
	local value = read_value(from, one)
	from.depth = from.depth - 1
	return M.variant(signature, value)
end

function read_value(from, wanted)
	--: is(from, wire.Reader)
	--: is(wanted, types.Type)
	--: returns(Value)
	local code = wanted.code
	if code == "y" then return M.number(from:y()) end
	if code == "n" then return M.number(from:n()) end
	if code == "q" then return M.number(from:q()) end
	if code == "i" then return M.number(from:i()) end
	if code == "u" then return M.number(from:u()) end
	if code == "d" then return M.number(from:d()) end
	if code == "x" then return M.integer64(from:x()) end
	if code == "t" then return M.integer64(from:t()) end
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
M.read = read_value

local function write_value(to, wanted, value)
	--: is(to, wire.Writer)
	--: is(wanted, types.Type)
	--: is(value, Value)
	--: returns()
	local code = wanted.code
	if value.discriminator == "number" then
		local number = value.number
		if code == "y" then return to:y(number) end
		if code == "n" then return to:n(number) end
		if code == "q" then return to:q(number) end
		if code == "i" then return to:i(number) end
		if code == "u" then return to:u(number) end
		if code == "d" then return to:d(number) end
		if code == "x" then return to:x(number) end
		if code == "t" then return to:t(number) end
	elseif value.discriminator == "whole" then
		if code == "x" then return to:x(value.whole) end
		if code == "t" then return to:t(value.whole) end
	elseif value.discriminator == "text" then
		if code == "s" then return to:s(value.text) end
		if code == "o" then return to:o(value.text) end
		if code == "g" then return to:g(value.text) end
	elseif value.discriminator == "flag" then
		if code == "b" then return to:b(value.flag) end
	elseif value.discriminator == "handle" then
		if code == "h" then return to:h(value.handle) end
	elseif value.discriminator == "bytes" then
		if wanted.text == "ay" then return to:ay(value.bytes) end
	elseif value.discriminator == "variant" then
		if code == "v" then return M.write_variant(to, value) end
	elseif value.discriminator == "items" then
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
	error(("a value of the kind %s can't be sent as %s"):format(value.discriminator, wanted.text), 0)
end
M.write = write_value

function M.write_variant(to, variant)
	--: is(to, wire.Writer)
	--: is(variant, Variant)
	--: returns()
	local one, why = types.parse_single_type(variant.signature)
	if not one then error(why or "", 0) end
	to:g(variant.signature)
	write_value(to, one, variant.value)
end

return M
