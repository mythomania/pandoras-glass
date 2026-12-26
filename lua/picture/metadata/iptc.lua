-- IPTC metadata as IIM (Information Interchange Model, 4.2) has it.
--
--   read(bytes) -> its fields: Map from the number of a field of the second record to its texts
--   entries(fields) -> all of them (metadata.entries)
local bytes = require("picture.metadata.bytes")
local entries = require("picture.metadata.entries")

local M = {}

--: Fields = Map(Number, List(String))

local NAMES = { [3] = "Object type", [4] = "Object attribute", [5] = "Title", [7] = "Edit status", [10] = "Urgency", [12] = "Subject", [15] = "Category", [20] = "Supplemental categories", [22] = "Fixture", [25] = "Keywords", [26] = "Location code", [27] = "Location name", [30] = "Release date", [35] = "Release time", [37] = "Expiration date", [38] = "Expiration time",
	[40] = "Special instructions", [55] = "Date created", [60] = "Time created", [62] = "Date digitized", [63] = "Time digitized", [65] = "Program", [70] = "Program version", [75] = "Object cycle", [80] = "Author", [85] = "Author's position", [90] = "City", [92] = "Location in city", [95] = "State or province", [100] = "Country code", [101] = "Country",
	[103] = "Reference", [105] = "Headline", [110] = "Credit", [115] = "Source", [116] = "Copyright", [118] = "Contact", [120] = "Description", [122] = "Description writer", [221] = "Prefs", [228] = "Document notes" } --: is(NAMES, Map(Number, String))
local MOST = 5000

function M.read(s)
	--: is(s, String)
	local out, at = {}, 1 --: is(out, Fields)
	for _ = 1, MOST do
		if at + 4 > #s or s:byte(at) ~= 0x1C then break end
		local record, field, size = s:byte(at + 1) or 0, s:byte(at + 2) or 0, bytes.number(s, at + 3, 2, false)
		at = at + 5
		-- Above that, these two bytes say how many bytes the size has.
		if size >= 0x8000 then
			local wide = size - 0x8000
			if wide > 4 then error("a field is damaged", 0) end
			size, at = bytes.number(s, at, wide, false), at + wide
		end
		if record == 2 and field > 0 then
			local list = out[field] or {} --: is(list, List(String))
			out[field] = list
			list[#list + 1] = bytes.text((bytes.part(s, at, size):gsub("%z+$", "")))
		end
		at = at + size
	end
	return out
end
--: is_function(M.read, { String }, { Fields })

function M.entries(fields)
	--: is(fields, Fields)
	local numbers, out = {}, {} --: is(numbers, List(Number)); is(out, List(entries.Entry))
	for one in pairs(fields) do numbers[#numbers + 1] = one end
	table.sort(numbers)
	for _, one in ipairs(numbers) do entries.add(out, NAMES[one] or "Field 2:" .. one, table.concat(fields[one] or {}, ", ")) end
	return out
end
--: is_function(M.entries, { Fields }, { List(entries.Entry) })

return M
