-- What a color profile (ICC.1) says about itself.
--
--   name(profile) -> its description, or nil
--   space(profile) -> the colors that it's for, such as "RGB", "GRAY" and "CMYK"
--   chunk(profile) -> for a PNG file (third edition, 11.3.2.3), compressed as blocks that are only stored (RFC 1950 and 1951)
local bytes = require("image.metadata.bytes")

local png_file = require("draw.png_file")

local M = {}

local MOST_TAGS, ENGLISH = 200, "en"

function M.name(s)
	--: is(s, String)
	--: returns(Optional(String))
	local number, part = bytes.number, bytes.read_byte_range
	local worked, name = pcall(function()
		for i = 0, math.min(MOST_TAGS, number(s, 129, 4, false)) - 1 do
			local position = 133 + i * 12
			if s:sub(position, position + 3) ~= "desc" then continue end
			local from = number(s, position + 4, 4, false) + 1
			local kind = part(s, from, 4)
			if kind == "desc" then return bytes.text((part(s, from + 12, number(s, from + 8, 4, false)):gsub("%z.*$", ""))) end
			if kind ~= "mluc" then return nil end
			-- One text for each language.
			local first = nil --: is(first, Optional(String))
			for k = 0, math.min(MOST_TAGS, number(s, from + 8, 4, false)) - 1 do
				local record = from + 16 + k * 12
				local text = bytes.utf16(part(s, from + number(s, record + 8, 4, false), number(s, record + 4, 4, false)), false):gsub("%z+$", "")
				if part(s, record, 2) == ENGLISH then return text end
				first = first or text
			end
			return first
		end
		return nil
	end)
	if not worked then name = nil end
	return name
end

function M.space(s)
	--: is(s, String)
	--: returns(String)
	return (s:sub(17, 20):gsub("%s+$", ""))
end

function M.chunk(profile)
	--: is(profile, String)
	--: returns(png_file.Chunk)
	local a, b, parts = 1, 0, {} --: is(parts, List(String))
	for i = 1, #profile do
		a = (a + (profile:byte(i) or 0)) % 65521
		b = (b + a) % 65521
	end
	for position = 1, #profile, 65535 do
		local part = profile:sub(position, position + 65534)
		parts[#parts + 1] = (position + 65535 > #profile and "\1" or "\0") .. bytes.write(#part, 2, true) .. bytes.write(65535 - #part, 2, true) .. part
	end
	return { chunk_type = "iCCP", data = "ICC profile\0\0\120\1" .. table.concat(parts) .. bytes.write(b, 2, false) .. bytes.write(a, 2, false) }
end

return M
