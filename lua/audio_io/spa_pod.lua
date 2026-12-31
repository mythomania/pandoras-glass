-- Encodes and decodes the values in PipeWire's messages: SPA's "plain old data" (POD, spa/pod/pod.h of PipeWire 1.6).
--
-- A POD consists of its size, its type and its content, padded with zeros to a multiple of 8 bytes. Numbers are in native byte order, which is little-endian on all architectures that this app supports.
local char, floor = string.char, math.floor

local M = {}

-- SPA_TYPE_None, SPA_TYPE_Id and so on
local NONE, ID, INT, LONG, STRING, STRUCT = 1, 3, 4, 5, 8, 14

function M.encode_uint32(value)
	--: is(value, Number)
	--: returns(String)
	value = value % 4294967296
	return char(value % 256, floor(value / 256) % 256, floor(value / 65536) % 256, floor(value / 16777216))
end
function M.decode_uint32(bytes, position)
	--: is(bytes, String); is(position, Number)
	--: returns(Number)
	local a, b, c, d = bytes:byte(position, position + 3)
	if not (a and b and c and d) then error("a message is incomplete") end
	return a + b * 256 + c * 65536 + d * 16777216
end

local function encode_pod(pod_type, content)
	--: is(pod_type, Number); is(content, String)
	--: returns(String)
	return M.encode_uint32(#content) .. M.encode_uint32(pod_type) .. content .. ("\0"):rep(-#content % 8)
end

function M.encode_int(value)
	--: is(value, Number)
	--: returns(String)
	return encode_pod(INT, M.encode_uint32(value))
end
function M.encode_text(text)
	--: is(text, String)
	--: returns(String)
	return encode_pod(STRING, text .. "\0")
end
function M.encode_struct(encoded_fields)
	--: is(encoded_fields, List(String))
	--: returns(String)
	return encode_pod(STRUCT, table.concat(encoded_fields))
end
-- spa_dict as protocol-native writes it: a struct with the number of entries and then each key and value.
function M.encode_dictionary(value_by_key)
	--: is(value_by_key, Map(String, String))
	--: returns(String)
	local encoded_entries, entry_count = {}, 0 --: is(encoded_entries, List(String))
	for key, value in pairs(value_by_key) do
		entry_count = entry_count + 1
		encoded_entries[entry_count] = M.encode_text(key) .. M.encode_text(value)
	end
	return M.encode_struct({ M.encode_int(entry_count), table.concat(encoded_entries) })
end

-- Reads values in their order. Every method raises an error if the next value has another type.
local Reader = {}
Reader.__index = Reader

-- Moves past the next value and returns the position, size and type of its content. expected_type: nil for any.
function Reader:take_value(expected_type)
	--: is(expected_type, Optional(Number))
	--: returns(Number, Number, Number)
	local bytes, position = self.bytes, self.position
	local content_size, pod_type = M.decode_uint32(bytes, position), M.decode_uint32(bytes, position + 4)
	if expected_type and pod_type ~= expected_type or position + 8 + content_size - 1 > self.end_position then error("a message isn't as the protocol says") end
	self.position = position + 8 + content_size + (-content_size % 8)
	return position + 8, content_size, pod_type
end

function Reader:skip_value()
	--: returns()
	self:take_value(nil)
end
-- Accepts an Int or an Id.
function Reader:read_int()
	--: returns(Number)
	local pod_position = self.position
	local content_position, content_size, pod_type = self:take_value(nil)
	if pod_type ~= INT and pod_type ~= ID or content_size < 4 then error("a message has no number at " .. pod_position) end
	local value = M.decode_uint32(self.bytes, content_position)
	return value >= 2147483648 and pod_type == INT and value - 4294967296 or value
end
-- Exact up to 2^53, and never negative.
function Reader:read_long()
	--: returns(Number)
	local content_position, content_size = self:take_value(LONG)
	if content_size < 8 then error("a message isn't as the protocol says") end
	return M.decode_uint32(self.bytes, content_position) + M.decode_uint32(self.bytes, content_position + 4) * 4294967296
end
-- Returns nil for None.
function Reader:read_text()
	--: returns(Optional(String))
	local content_position, content_size, pod_type = self:take_value(nil)
	if pod_type == NONE then return nil end
	if pod_type ~= STRING or content_size < 1 then error("a message has no text where one belongs") end
	return self.bytes:sub(content_position, content_position + content_size - 2)
end
-- Returns a Reader for the fields.
function Reader:read_struct()
	--: returns(Reader)
	local content_position, content_size = self:take_value(STRUCT)
	return setmetatable({ bytes = self.bytes, position = content_position, end_position = content_position + content_size - 1 }, Reader)
end
-- Entries without a value are left out.
function Reader:read_dictionary()
	--: returns(Map(String, String))
	local fields, value_by_key = self:read_struct(), {} --: is(value_by_key, Map(String, String))
	for _ = 1, fields:read_int() do
		local key, value = fields:read_text(), fields:read_text()
		if key and value then value_by_key[key] = value end
	end
	return value_by_key
end

function M.create_reader(bytes)
	--: is(bytes, String)
	--: returns(Reader)
	return setmetatable({ bytes = bytes, position = 1, end_position = #bytes }, Reader)
end

return M
