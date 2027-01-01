-- Reads what an ICC profile (ICC.1) says about itself, and embeds profiles in PNG files.
local byte_functions = require("image.metadata.bytes")

local png_chunks = require("draw.png_chunk")

local M = {}

local MAX_TAGS, ENGLISH_LANGUAGE_CODE = 200, "en"

-- find_profile_name(profile): Returns the description of the profile, or nil.
function M.find_profile_name(profile)
	--: is(profile, String)
	--: returns(Optional(String))
	local read_unsigned_integer, read_byte_range = byte_functions.read_unsigned_integer, byte_functions.read_byte_range
	local worked, name = pcall(function()
		for i = 0, math.min(MAX_TAGS, read_unsigned_integer(profile, 129, 4, false)) - 1 do
			local entry_position = 133 + i * 12
			if profile:sub(entry_position, entry_position + 3) ~= "desc" then continue end
			local tag_position = read_unsigned_integer(profile, entry_position + 4, 4, false) + 1
			local tag_type = read_byte_range(profile, tag_position, 4)
			if tag_type == "desc" then return byte_functions.utf8_from_utf8_or_latin1((read_byte_range(profile, tag_position + 12, read_unsigned_integer(profile, tag_position + 8, 4, false)):gsub("%z.*$", ""))) end
			if tag_type ~= "mluc" then return nil end
			-- There is one text for each language.
			local first_text = nil --: is(first_text, Optional(String))
			for record_index = 0, math.min(MAX_TAGS, read_unsigned_integer(profile, tag_position + 8, 4, false)) - 1 do
				local record_position = tag_position + 16 + record_index * 12
				local text = byte_functions.utf8_from_utf16(read_byte_range(profile, tag_position + read_unsigned_integer(profile, record_position + 8, 4, false), read_unsigned_integer(profile, record_position + 4, 4, false)), false):gsub("%z+$", "")
				if read_byte_range(profile, record_position, 2) == ENGLISH_LANGUAGE_CODE then return text end
				first_text = first_text or text
			end
			return first_text
		end
		return nil
	end)
	if not worked then name = nil end
	return name
end

-- get_color_space(profile): Returns the color space of the image data that the profile is for, such as "RGB", "GRAY" or "CMYK".
function M.get_color_space(profile)
	--: is(profile, String)
	--: returns(String)
	return (profile:sub(17, 20):gsub("%s+$", ""))
end

-- create_png_profile_chunk(profile): Returns an iCCP chunk (PNG third edition, 11.3.2.3). The profile is in stored blocks, without
-- compression (RFC 1950 and 1951).
function M.create_png_profile_chunk(profile)
	--: is(profile, String)
	--: returns(png_chunks.PngChunk)
	local adler_low, adler_high, parts = 1, 0, {} --: is(parts, List(String))
	for i = 1, #profile do
		adler_low = (adler_low + (profile:byte(i) or 0)) % 65521
		adler_high = (adler_high + adler_low) % 65521
	end
	for position = 1, #profile, 65535 do
		local part = profile:sub(position, position + 65534)
		parts[#parts + 1] = (position + 65535 > #profile and "\1" or "\0") .. byte_functions.bytes_from_unsigned_integer(#part, 2, true) .. byte_functions.bytes_from_unsigned_integer(65535 - #part, 2, true) .. part
	end
	return { chunk_type = "iCCP", data = "ICC profile\0\0\120\1" .. table.concat(parts) .. byte_functions.bytes_from_unsigned_integer(adler_high, 2, false) .. byte_functions.bytes_from_unsigned_integer(adler_low, 2, false) }
end

return M
