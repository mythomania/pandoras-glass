-- Encodes and decodes the binary packets of SSH protocols (RFC 4251, section 5) by the descriptions that
-- lua/net/from_specifications/extract.lua writes.
local json = require("web.json")
local types = require("net.service_types")

local M = {}

--: local Json = json.Json
--: FieldValues = Map(String, Json)
-- flag: The field is only present if this bit is set in the field "flags". encode_fields and decode_fields don't handle that: the codec of
-- such a structure has to.
--: PacketField = { type = String, name = String, flag = Optional(String) }
--: PacketFields = { fixed_fields = List(PacketField), repeated_fields = Optional(List(PacketField)) }
-- numbers: The constants that the specification defines. responses_by_packet: The packets that the specification mentions after each
-- packet, in that order.
--: PacketDescriptions = { numbers = Map(String, Number), fields_by_packet = Map(String, PacketFields), responses_by_packet = Map(String, List(String)) }
-- For a field type that RFC 4251 doesn't have. decode(bytes, position): Returns the value, or nil if bytes is too short, and the next
-- position.
--: PacketFieldCodec = { service_type = types.DataType, encode = Function({ Json }, { String }), decode = Function({ String, Number }, { Optional(Json), Number }) }
--: is_data_type(PacketFieldCodec)
--: PacketFieldCodecs = Map(String, PacketFieldCodec)

local NONE = {}
--: is(NONE, FieldValues)

function M.parse_descriptions(text)
	--: is(text, String)
	--: returns(PacketDescriptions)
	local numbers, fields_by_packet, responses_by_packet = {}, {}, {}
	--: is(numbers, Map(String, Number)); is(fields_by_packet, Map(String, PacketFields)); is(responses_by_packet, Map(String, List(String)))
	local current_packet, current_fields = nil, nil
	--: is(current_packet, Optional(PacketFields)); is(current_fields, Optional(List(PacketField)))
	for line in (text .. "\n"):gmatch("([^\n]*)\n") do
		--: is(line, String)
		local name, value = line:match("^([%w_]+) = (%w+)$")
		if name and value then numbers[name] = tonumber(value) or 0
		elseif line:find("^%S") and not line:find("^#") then
			local fixed_fields = {}
			--: is(fixed_fields, List(PacketField))
			local packet = { fixed_fields = fixed_fields, repeated_fields = nil }
			--: is(packet, PacketFields)
			local packet_names, response_names = line:match("^(.-) %-> (.*)$")
			local responses = {}
			--: is(responses, List(String))
			for response in (response_names or ""):gmatch("%S+") do responses[#responses + 1] = response end
			for packet_name in (packet_names or line):gmatch("%S+") do
				fields_by_packet[packet_name], responses_by_packet[packet_name] = packet, responses
				current_packet = fields_by_packet[packet_name]
			end
			current_fields = current_packet and current_packet.fixed_fields
		elseif line:find("repeated:", 1, true) and current_packet then
			current_packet.repeated_fields = {}
			current_fields = current_packet.repeated_fields
		else
			local field_type, field_name, flag = line:match("^%s+(%S+) (%S+) if (%S+)$")
			if not field_type then field_type, field_name = line:match("^%s+(%S+) (%S+)$") end
			if field_type and field_name and current_fields then current_fields[#current_fields + 1] = { type = field_type, name = field_name, flag = flag } end
		end
	end
	return { numbers = numbers, fields_by_packet = fields_by_packet, responses_by_packet = responses_by_packet }
end

local function encode_integer(value, byte_count)
	--: is(value, Number)
	--: is(byte_count, Number)
	--: returns(String)
	local characters = {}
	--: is(characters, List(String))
	for i = byte_count - 1, 0, -1 do characters[#characters + 1] = string.char(math.floor(value / 256 ^ i) % 256) end
	return table.concat(characters)
end
local function decode_integer(bytes, position, byte_count)
	--: is(bytes, String)
	--: is(position, Number)
	--: is(byte_count, Number)
	--: returns(Optional(Number))
	if position + byte_count - 1 > #bytes then return nil end
	local value = 0
	for i = position, position + byte_count - 1 do value = value * 256 + (bytes:byte(i) or 0) end
	return value
end
M.encode_integer, M.decode_integer = encode_integer, decode_integer
local INTEGER_SIZES = { byte = 1, uint32 = 4, uint64 = 8 }
--: is(INTEGER_SIZES, Map(String, Number))

local function encode_field(field_type, value, codecs)
	--: is(field_type, String)
	--: is(value, Optional(Json))
	--: is(codecs, PacketFieldCodecs)
	--: returns(String)
	local size, codec = INTEGER_SIZES[field_type], codecs[field_type]
	if size then return encode_integer(type(value) == "number" and value or 0, size) end
	if codec then return codec.encode(value == nil and { discriminator = "object", fields = NONE } or value) end
	if field_type == "boolean" then return value == true and "\1" or "\0" end
	local text = type(value) == "string" and value or ""
	return encode_integer(#text, 4) .. text
end

function M.encode_fields(fields, values, codecs)
	--: is(fields, List(PacketField))
	--: is(values, FieldValues)
	--: is(codecs, PacketFieldCodecs)
	--: returns(String)
	local encoded_fields = {}
	--: is(encoded_fields, List(String))
	for _, field in ipairs(fields) do encoded_fields[#encoded_fields + 1] = encode_field(field.type, values[field.name], codecs) end
	return table.concat(encoded_fields)
end

local function decode_field(field_type, bytes, position, codecs)
	--: is(field_type, String)
	--: is(bytes, String)
	--: is(position, Number)
	--: is(codecs, PacketFieldCodecs)
	--: returns(Optional(Json), Number)
	local size, codec = INTEGER_SIZES[field_type], codecs[field_type]
	if size then return decode_integer(bytes, position, size), position + size end
	if codec then return codec.decode(bytes, position) end
	if field_type == "boolean" then return decode_integer(bytes, position, 1) ~= 0, position + 1 end
	local length = decode_integer(bytes, position, 4)
	if not length or position + 3 + length > #bytes then return nil, position end
	return bytes:sub(position + 4, position + 3 + length), position + 4 + length
end
M.decode_field = decode_field

-- Returns the values by field name, or nil if bytes is too short. Repeated fields become "each", a list of records.
function M.decode_fields(fields, bytes, codecs)
	--: is(fields, PacketFields)
	--: is(bytes, String)
	--: is(codecs, PacketFieldCodecs)
	--: returns(Optional(FieldValues))
	local values, position = {}, 1
	--: is(values, FieldValues)
	for _, field in ipairs(fields.fixed_fields) do
		local value, next_position = decode_field(field.type, bytes, position, codecs)
		-- Later versions of a protocol append fields, and earlier ones lack them.
		if value == nil then return position > #bytes and values or nil end
		values[field.name], position = value, next_position
	end
	local repeated_fields = fields.repeated_fields
	if repeated_fields then
		local items = {}
		--: is(items, List(Json))
		while position <= #bytes do
			local item = {}
			--: is(item, FieldValues)
			for _, field in ipairs(repeated_fields) do
				local value, next_position = decode_field(field.type, bytes, position, codecs)
				if value == nil then return nil end
				item[field.name], position = value, next_position
			end
			items[#items + 1] = { discriminator = "object", fields = item }
		end
		values.each = { discriminator = "list", items = items }
	end
	return values
end

function M.record_type_from_fields(fields, codecs)
	--: is(fields, List(PacketField))
	--: is(codecs, PacketFieldCodecs)
	--: returns(types.RecordDataType)
	local service_fields = {}
	--: is(service_fields, List(types.Field))
	for _, field in ipairs(fields) do
		local codec = codecs[field.type]
		local service_type = { discriminator = "bytes" }
		--: is(service_type, types.DataType)
		if codec then service_type = codec.service_type elseif INTEGER_SIZES[field.type] then service_type = { discriminator = "number", is_integer = true, min_value = 0, max_value = 256 ^ (INTEGER_SIZES[field.type] or 4) - 1 } elseif field.type == "boolean" then service_type = { discriminator = "boolean" } end
		service_fields[#service_fields + 1] = { name = field.name, data_type = service_type, is_required = not codec and not field.flag }
	end
	return { discriminator = "record", fields = service_fields, additional_fields_type = nil }
end

return M
