-- IPTC metadata as IIM (Information Interchange Model, 4.2) has it.
--
--   read(bytes) -> its fields: Map from the number of a field of the second record to its texts
--   without_pictures(bytes, leave) -> IIM without previews and large unknown fields; leave(what) is called for these. Only records 1 and 2 are kept, which describe the image
--   entries(fields) -> all of them (metadata.entries)
local bytes = require("image.metadata.bytes")
local entries = require("image.metadata.entries")

local M = {}

--: Fields = Map(Number, List(String))

local NAMES = { [3] = "Object type", [4] = "Object attribute", [5] = "Title", [7] = "Edit status", [10] = "Urgency", [12] = "Subject", [15] = "Category", [20] = "Supplemental categories", [22] = "Fixture", [25] = "Keywords", [26] = "Location code", [27] = "Location name", [30] = "Release date", [35] = "Release time", [37] = "Expiration date", [38] = "Expiration time",
	[40] = "Special instructions", [55] = "Date created", [60] = "Time created", [62] = "Date digitized", [63] = "Time digitized", [65] = "Program", [70] = "Program version", [75] = "Object cycle", [80] = "Author", [85] = "Author's position", [90] = "City", [92] = "Location in city", [95] = "State or province", [100] = "Country code", [101] = "Country",
	[103] = "Reference", [105] = "Headline", [110] = "Credit", [115] = "Source", [116] = "Copyright", [118] = "Contact", [120] = "Description", [122] = "Description writer", [221] = "Prefs", [228] = "Document notes" } --: is(NAMES, Map(Number, String))
local MOST = 5000

-- 2:200 to 2:202 contain a preview. LARGE: bytes; larger unknown fields may contain one, too.
local PREVIEWS, LARGE = { [200] = true, [201] = true, [202] = true }, 1000 --: is(PREVIEWS, Set(Number))

-- take(record, field, from, size, begins): called for each field. from, size: its data. begins: where its header starts.
local function each(s, take)
	--: is(s, String); is(take, Function({ Number, Number, Number, Number, Number }, {}))
	--: returns()
	local position = 1
	for _ = 1, MOST do
		if position + 4 > #s or s:byte(position) ~= 0x1C then break end
		local begins, record, field, size = position, s:byte(position + 1) or 0, s:byte(position + 2) or 0, bytes.number(s, position + 3, 2, false)
		position = position + 5
		-- Above that, these two bytes say how many bytes the size has.
		if size >= 0x8000 then
			local width = size - 0x8000
			if width > 4 then error("a field is damaged", 0) end
			size, position = bytes.number(s, position, width, false), position + width
		end
		if position + size - 1 > #s then error("a field is damaged", 0) end
		take(record, field, position, size, begins)
		position = position + size
	end
end

function M.read(s)
	--: is(s, String)
	--: returns(Fields)
	local out = {} --: is(out, Fields)
	each(s, function(record, field, from, size)
		if record ~= 2 or field == 0 then return end
		local list = out[field] or {} --: is(list, List(String))
		list[#list + 1] = PREVIEWS[field] and size .. " bytes" or bytes.text((bytes.read_byte_range(s, from, size):gsub("%z+$", "")))
		out[field] = list
	end)
	return out
end

function M.without_pictures(s, leave)
	--: is(s, String); is(leave, Function({ String }, {}))
	--: returns(String)
	local parts = {} --: is(parts, List(String))
	each(s, function(record, field, from, size, begins)
		if record == 2 and PREVIEWS[field] or record > 2 then return leave("preview") end
		local data = bytes.read_byte_range(s, from, size)
		if size > LARGE and (record ~= 2 or not NAMES[field] or bytes.has_data(data) or data:find("[%z\1-\8\14-\31]")) then return leave("unknown data") end
		parts[#parts + 1] = s:sub(begins, from + size - 1)
	end)
	return table.concat(parts)
end

function M.entries(fields)
	--: is(fields, Fields)
	--: returns(List(entries.Entry))
	local numbers, out = {}, {} --: is(numbers, List(Number)); is(out, List(entries.Entry))
	for one in pairs(fields) do numbers[#numbers + 1] = one end
	table.sort(numbers)
	for _, number in ipairs(numbers) do entries.add_text(out, NAMES[number] or "Field 2:" .. number, table.concat(fields[number] or {}, ", ")) end
	return out
end

return M
