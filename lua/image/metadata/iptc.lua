-- IPTC metadata as IIM (Information Interchange Model, 4.2) has it.
--
--   read(bytes) -> its fields: Map from the number of a field of the second record to its texts
--   without_pictures(bytes, leave) -> IIM without previews and large unknown fields; leave(what) is called for these. Only records 1 and 2 are kept, which describe the image
--   entries(fields) -> all of them (metadata.entries)
local byte_functions = require("image.metadata.bytes")
local metadata_entries = require("image.metadata.entries")

local M = {}

--: IptcFields = Map(Number, List(String))

local FIELD_NAMES = { [3] = "Object type", [4] = "Object attribute", [5] = "Title", [7] = "Edit status", [10] = "Urgency", [12] = "Subject", [15] = "Category", [20] = "Supplemental categories", [22] = "Fixture", [25] = "Keywords", [26] = "Location code", [27] = "Location name", [30] = "Release date", [35] = "Release time", [37] = "Expiration date", [38] = "Expiration time",
	[40] = "Special instructions", [55] = "Date created", [60] = "Time created", [62] = "Date digitized", [63] = "Time digitized", [65] = "Program", [70] = "Program version", [75] = "Object cycle", [80] = "Author", [85] = "Author's position", [90] = "City", [92] = "Location in city", [95] = "State or province", [100] = "Country code", [101] = "Country",
	[103] = "Reference", [105] = "Headline", [110] = "Credit", [115] = "Source", [116] = "Copyright", [118] = "Contact", [120] = "Description", [122] = "Description writer", [221] = "Prefs", [228] = "Document notes" } --: is(FIELD_NAMES, Map(Number, String))
local MAX_FIELDS = 5000

-- 2:200 to 2:202 contain a preview. LARGE: bytes; larger unknown fields may contain one, too.
local PREVIEW_FIELDS, MAX_UNCHECKED_BYTES = { [200] = true, [201] = true, [202] = true }, 1000 --: is(PREVIEW_FIELDS, Set(Number))

-- take(record, field, from, size, begins): called for each field. from, size: its data. begins: where its header starts.
local function read_each_field(s, callback)
	--: is(s, String); is(callback, Function({ Number, Number, Number, Number, Number }, {}))
	--: returns()
	local position = 1
	for _ = 1, MAX_FIELDS do
		if position + 4 > #s or s:byte(position) ~= 0x1C then break end
		local header_position, record, field_number, byte_count = position, s:byte(position + 1) or 0, s:byte(position + 2) or 0, byte_functions.read_unsigned_integer(s, position + 3, 2, false)
		position = position + 5
		-- Above that, these two bytes say how many bytes the size has.
		if byte_count >= 0x8000 then
			local size_bytes = byte_count - 0x8000
			if size_bytes > 4 then error("a field is damaged", 0) end
			byte_count, position = byte_functions.read_unsigned_integer(s, position, size_bytes, false), position + size_bytes
		end
		if position + byte_count - 1 > #s then error("a field is damaged", 0) end
		callback(record, field_number, position, byte_count, header_position)
		position = position + byte_count
	end
end

function M.parse_iptc(s)
	--: is(s, String)
	--: returns(IptcFields)
	local fields = {} --: is(fields, IptcFields)
	read_each_field(s, function(record, field_number, data_position, byte_count)
		if record ~= 2 or field_number == 0 then return end
		local texts = fields[field_number] or {} --: is(texts, List(String))
		texts[#texts + 1] = PREVIEW_FIELDS[field_number] and byte_count .. " bytes" or byte_functions.utf8_from_utf8_or_latin1((byte_functions.read_byte_range(s, data_position, byte_count):gsub("%z+$", "")))
		fields[field_number] = texts
	end)
	return fields
end

function M.remove_pictures(s, report_removed)
	--: is(s, String); is(report_removed, Function({ String }, {}))
	--: returns(String)
	local parts = {} --: is(parts, List(String))
	read_each_field(s, function(record, field_number, data_position, byte_count, header_position)
		if record == 2 and PREVIEW_FIELDS[field_number] or record > 2 then return report_removed("preview") end
		local data = byte_functions.read_byte_range(s, data_position, byte_count)
		if byte_count > MAX_UNCHECKED_BYTES and (record ~= 2 or not FIELD_NAMES[field_number] or byte_functions.has_encoded_data(data) or data:find("[%z\1-\8\14-\31]")) then return report_removed("unknown data") end
		parts[#parts + 1] = s:sub(header_position, data_position + byte_count - 1)
	end)
	return table.concat(parts)
end

function M.list_entries(fields)
	--: is(fields, IptcFields)
	--: returns(List(metadata_entries.MetadataEntry))
	local field_numbers, entries = {}, {} --: is(field_numbers, List(Number)); is(entries, List(metadata_entries.MetadataEntry))
	for field_number in pairs(fields) do field_numbers[#field_numbers + 1] = field_number end
	table.sort(field_numbers)
	for _, field_number in ipairs(field_numbers) do metadata_entries.add_text(entries, FIELD_NAMES[field_number] or "Field 2:" .. field_number, table.concat(fields[field_number] or {}, ", ")) end
	return entries
end

return M
