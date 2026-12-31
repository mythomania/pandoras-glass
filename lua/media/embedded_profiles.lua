-- Reads and writes the metadata inside of image files that affects how they are shown: ICC profiles and the EXIF orientation.
local M = {}

local floor = math.floor

local function encode_uint32(value)
	--: is(value, Number)
	--: returns(String)
	return string.char(floor(value / 2 ^ 24) % 256, floor(value / 65536) % 256, floor(value / 256) % 256, value % 256)
end
-- The type s15Fixed16Number.
local function encode_fixed(value)
	--: is(value, Number)
	--: returns(String)
	return encode_uint32(floor(value * 65536 + 0.5) % 2 ^ 32)
end
local function encode_numbers(type_signature, ...)
	--: is(type_signature, String)
	--: is(..., Number)
	--: returns(String)
	local parts = { type_signature .. "\0\0\0\0" } --: is(parts, List(String))
	for _, number in ipairs({ ... }) do parts[#parts + 1] = encode_fixed(number) end
	return table.concat(parts)
end
local function encode_text(text)
	--: is(text, String)
	--: returns(String)
	return "mluc\0\0\0\0" .. encode_uint32(1) .. encode_uint32(12) .. "enUS" .. encode_uint32(#text * 2) .. encode_uint32(28) .. text:gsub(".", "\0%0")
end

local srgb_profile = nil --: is(srgb_profile, Optional(String))
-- Returns an ICC profile (ICC.1:2022) of sRGB, for programs that need one as the source or destination of a conversion.
function M.create_srgb_profile()
	--: returns(String)
	local cached_profile = srgb_profile
	if cached_profile then return cached_profile end
	-- The transfer function of IEC 61966-2-1 to linear light: ((x + 0.055) / 1.055) ^ 2.4 above 0.04045, otherwise x / 12.92.
	local curve = "para\0\0\0\0\0\3\0\0" .. encode_fixed(2.4) .. encode_fixed(1 / 1.055) .. encode_fixed(0.055 / 1.055) .. encode_fixed(1 / 12.92) .. encode_fixed(0.04045)
	local white_point = encode_numbers("XYZ ", 0.9642, 1, 0.8249)
	-- Adapted to D50 with the Bradford method, as in lua/image/colors.lua.
	local tags = { { "desc", encode_text("sRGB") }, { "cprt", encode_text("No copyright, use freely") }, { "wtpt", white_point }, { "rXYZ", encode_numbers("XYZ ", 0.43607, 0.22249, 0.01392) }, { "gXYZ", encode_numbers("XYZ ", 0.38515, 0.71687, 0.09708) },
		{ "bXYZ", encode_numbers("XYZ ", 0.14307, 0.06061, 0.71410) }, { "rTRC", curve }, { "gTRC", curve }, { "bTRC", curve } } --: is(tags, List(List(String)))
	local tag_table, contents, offset = {}, {}, 128 + 4 + #tags * 12
	--: is(tag_table, List(String))
	--: is(contents, List(String))
	for i, tag in ipairs(tags) do
		local content = tag[2] or ""
		tag_table[i] = (tag[1] or "") .. encode_uint32(offset) .. encode_uint32(#content)
		contents[i] = content .. ("\0"):rep(-#content % 4)
		offset = offset + #content + -#content % 4
	end
	local header = encode_uint32(offset) .. "\0\0\0\0" .. "\4\48\0\0" .. "mntrRGB XYZ " .. "\7\232\0\1\0\1\0\0\0\0\0\0" .. "acsp" .. ("\0"):rep(24) .. ("\0"):rep(4) .. encode_fixed(0.9642) .. encode_fixed(1) .. encode_fixed(0.8249)
	local profile = header .. ("\0"):rep(128 - #header) .. encode_uint32(#tags) .. table.concat(tag_table) .. table.concat(contents)
	srgb_profile = profile
	return profile
end

local SPACES = { ["RGB "] = true, GRAY = true, CMYK = true } --: is(SPACES, Set(String))
-- Returns whether the bytes start like an ICC profile for RGB, gray or CMYK images.
function M.is_image_profile(profile)
	--: is(profile, String)
	--: returns(Boolean)
	return profile:sub(37, 40) == "acsp" and SPACES[profile:sub(17, 20)] == true
end

-- Returns the EXIF data (a TIFF structure, EXIF 2.3) with the orientation set to normal, for images that have already been rotated.
function M.reset_exif_orientation(exif)
	--: is(exif, String)
	--: returns(String)
	local is_little_endian = exif:sub(1, 2) == "II"
	if not is_little_endian and exif:sub(1, 2) ~= "MM" then return exif end
	local function read_integer(offset, byte_count)
		--: is(offset, Number); is(byte_count, Number)
		--: returns(Number)
		local value = 0
		for i = 1, byte_count do value = value * 256 + (exif:byte(is_little_endian and offset + 1 + byte_count - i or offset + i) or 0) end
		return value
	end
	-- The first directory describes the image, and the second one its thumbnail.
	local offset = read_integer(4, 4)
	for _ = 1, 2 do
		if offset < 8 or offset + 2 > #exif then break end
		local entry_count = read_integer(offset, 2)
		for i = 0, entry_count - 1 do
			local entry_offset = offset + 2 + i * 12
			-- Tag 0x0112 (Orientation) with one SHORT.
			if entry_offset + 12 <= #exif and read_integer(entry_offset, 2) == 274 and read_integer(entry_offset + 2, 2) == 3 then exif = exif:sub(1, entry_offset + 8) .. (is_little_endian and "\1\0" or "\0\1") .. exif:sub(entry_offset + 11) end
		end
		offset = read_integer(offset + 2 + entry_count * 12, 4)
	end
	return exif
end

return M
