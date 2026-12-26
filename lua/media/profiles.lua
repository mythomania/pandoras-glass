-- What files say of their colors and of how they were taken, as the bytes that are inside of them.
--
--   profiles.srgb() -> an ICC profile of sRGB (ICC.1:2022), for programs that need one to know what they come from or go to
--   profiles.is_usable(profile) -> whether it can be one of a picture, by how it begins
--   profiles.turned_right(exif) -> the same EXIF (a TIFF structure, as EXIF 2.3 has it), but saying that the picture is to be seen as it is
local M = {}

local floor = math.floor

local function long(value) return string.char(floor(value / 2 ^ 24) % 256, floor(value / 65536) % 256, floor(value / 256) % 256, value % 256) end
--: is_function(long, { Number }, { String })
-- s15Fixed16Number
local function fixed(value) return long(floor(value * 65536 + 0.5) % 2 ^ 32) end
--: is_function(fixed, { Number }, { String })
local function numbers(kind, ...)
	--: is(kind, String)
	local out = { kind .. "\0\0\0\0" } --: is(out, List(String))
	for _, one in ipairs({ ... }) do out[#out + 1] = fixed(one) end
	return table.concat(out)
end
--: is_function(numbers, { String, Rest(Number) }, { String })
local function said(text)
	--: is(text, String)
	return "mluc\0\0\0\0" .. long(1) .. long(12) .. "enUS" .. long(#text * 2) .. long(28) .. text:gsub(".", "\0%0")
end
--: is_function(said, { String }, { String })

local made = nil --: is(made, Optional(String))
function M.srgb()
	local before = made
	if before then return before end
	-- IEC 61966-2-1: to light, for what is above 0.04045, ((x + 0.055) / 1.055) ^ 2.4, and x / 12.92 below.
	local curve = "para\0\0\0\0\0\3\0\0" .. fixed(2.4) .. fixed(1 / 1.055) .. fixed(0.055 / 1.055) .. fixed(1 / 12.92) .. fixed(0.04045)
	local white = numbers("XYZ ", 0.9642, 1, 0.8249)
	-- Adapted to D50 by Bradford's method, as lua/picture/colors.lua has them.
	local tags = { { "desc", said("sRGB") }, { "cprt", said("No copyright, use freely") }, { "wtpt", white }, { "rXYZ", numbers("XYZ ", 0.43607, 0.22249, 0.01392) }, { "gXYZ", numbers("XYZ ", 0.38515, 0.71687, 0.09708) },
		{ "bXYZ", numbers("XYZ ", 0.14307, 0.06061, 0.71410) }, { "rTRC", curve }, { "gTRC", curve }, { "bTRC", curve } } --: is(tags, List(List(String)))
	local places, contents, at = {}, {}, 128 + 4 + #tags * 12
	--: is(places, List(String))
	--: is(contents, List(String))
	for i, tag in ipairs(tags) do
		local content = tag[2] or ""
		places[i] = (tag[1] or "") .. long(at) .. long(#content)
		contents[i] = content .. ("\0"):rep(-#content % 4)
		at = at + #content + -#content % 4
	end
	local head = long(at) .. "\0\0\0\0" .. "\4\48\0\0" .. "mntrRGB XYZ " .. "\7\232\0\1\0\1\0\0\0\0\0\0" .. "acsp" .. ("\0"):rep(24) .. ("\0"):rep(4) .. fixed(0.9642) .. fixed(1) .. fixed(0.8249)
	local all = head .. ("\0"):rep(128 - #head) .. long(#tags) .. table.concat(places) .. table.concat(contents)
	made = all
	return all
end
--: is_function(M.srgb, {}, { String })

local SPACES = { ["RGB "] = true, GRAY = true, CMYK = true } --: is(SPACES, Set(String))
function M.is_usable(profile)
	--: is(profile, String)
	return profile:sub(37, 40) == "acsp" and SPACES[profile:sub(17, 20)] == true
end
--: is_function(M.is_usable, { String }, { Boolean })

function M.turned_right(exif)
	--: is(exif, String)
	local is_low_first = exif:sub(1, 2) == "II"
	if not is_low_first and exif:sub(1, 2) ~= "MM" then return exif end
	local function number(at, count)
		local value = 0
		for i = 1, count do value = value * 256 + (exif:byte(is_low_first and at + 1 + count - i or at + i) or 0) end
		return value
	end
	--: is_function(number, { Number, Number }, { Number })
	-- That of the picture, and that of the small one of it.
	local at = number(4, 4)
	for _ = 1, 2 do
		if at < 8 or at + 2 > #exif then break end
		local count = number(at, 2)
		for i = 0, count - 1 do
			local own = at + 2 + i * 12
			-- Tag 0x0112, one SHORT.
			if own + 12 <= #exif and number(own, 2) == 274 and number(own + 2, 2) == 3 then exif = exif:sub(1, own + 8) .. (is_low_first and "\1\0" or "\0\1") .. exif:sub(own + 11) end
		end
		at = number(at + 2 + count * 12, 4)
	end
	return exif
end
--: is_function(M.turned_right, { String }, { String })

return M
