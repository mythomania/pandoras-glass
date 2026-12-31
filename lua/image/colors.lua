-- Converts the colors of an image to sRGB and back, according to the image's ICC profile.
--
-- Supports profiles with a matrix and curves, which cameras, phones and screens use, and grayscale profiles. Doesn't support profiles with
-- lookup tables (printers, some scanners) or for CMYK. Colors that sRGB can't represent are clipped. The format is ICC.1:2022
-- (https://www.color.org/specification/ICC.1-2022-05.pdf), 7.2 (header), 9.2 (tags), 10.6 (curv), 10.18 (para), 10.31 (XYZ).
local bit = require("bit")
local memories = require("bind.memory")

local floor, max, min = math.floor, math.max, math.min
local band, bxor, rshift = bit.band, bit.bxor, bit.rshift
-- How many converted colors a ColorConversion caches. Must be a power of 2.
local CACHED_COLOR_COUNT = 2 ^ 15

local LIGHT_STEPS = 4095
-- Converts XYZ with the white point D50, which profiles use, to linear sRGB. This is the inverse of the sRGB colorants adapted to D50 by
-- Bradford's
-- method, which are in every sRGB profile (0.43607 0.38515 0.14307, 0.22249 0.71687 0.06061, 0.01392 0.09708 0.71410).
local LINEAR_SRGB_FROM_XYZ = { 3.13406, -1.61729, -0.49070, -0.97877, 1.91628, 0.03345, 0.07195, -0.22897, 1.40526 }

--: ToneCurve = Function({ Number }, { Number })
-- tone_curves: For each channel, the linear light of the values 0 to 255.
-- light_matrix: Converts linear light to linear sRGB.
-- srgb_values: The sRGB values for linear light from 0 to LIGHT_STEPS.
-- cached_colors: Two numbers per slot: a color plus 1, and the converted color.
--: ColorConversion = { tone_curves = List(memories.Doubles), light_matrix = List(Number), srgb_values = memories.Bytes, is_gray = Boolean, cached_colors = memories.UInt32s }

local function read_uint16(s, offset)
	--: is(s, String)
	--: returns(Number)
	local a, b = s:byte(offset + 1, offset + 2)
	if not a or not b then error("its color profile is incomplete", 0) end
	return a * 256 + b
end
local function read_uint32(s, offset)
	--: is(s, String); is(offset, Number)
	--: returns(Number)
	return read_uint16(s, offset) * 65536 + read_uint16(s, offset + 2)
end
-- Reads an s15Fixed16Number.
local function read_fixed_point(s, offset)
	--: is(s, String)
	--: is(offset, Number)
	--: returns(Number)
	local v = read_uint32(s, offset)
	return (v >= 2 ^ 31 and v - 2 ^ 32 or v) / 65536
end

local function create_tone_curve(curve_tag)
	--: is(curve_tag, String)
	--: returns(ToneCurve)
	local kind = curve_tag:sub(1, 4)
	if kind == "curv" then
		local count = read_uint32(curve_tag, 8)
		if count == 0 then return function(x) return x end end
		if count == 1 then
			local gamma = read_uint16(curve_tag, 12) / 256
			return function(x) return x ^ gamma end
		end
		if #curve_tag < 12 + count * 2 then error("its color profile is incomplete", 0) end
		return function(x)
			local table_position = x * (count - 1)
			local below = min(floor(table_position), count - 2)
			local a, b = read_uint16(curve_tag, 12 + below * 2), read_uint16(curve_tag, 14 + below * 2)
			return (a + (b - a) * (table_position - below)) / 65535
		end
	elseif kind == "para" then
		local function_type, parameters = read_uint16(curve_tag, 8), {}
		--: is(parameters, List(Number))
		local counts = { [0] = 1, 3, 4, 5, 7 }
		local count = counts[function_type]
		if not count then error("its color profile has an unknown type of curve", 0) end
		for i = 1, count do parameters[i] = read_fixed_point(curve_tag, 8 + i * 4) end
		local g, a, b, c, d, e, f = parameters[1] or 1, parameters[2] or 1, parameters[3] or 0, parameters[4] or 0, parameters[5] or 0, parameters[6] or 0, parameters[7] or 0
		if function_type == 0 then
			return function(x) return x ^ g end
		elseif function_type < 3 then
			-- Below -b/a, the result is 0 or c.
			return function(x) return a * x + b >= 0 and (a * x + b) ^ g + c or c end
		else
			return function(x) return x >= d and max(0, a * x + b) ^ g + e or c * x + f end
		end
	end
	error("its color profile has an unknown type of curve", 0)
end

-- Converts linear light from 0 to 1 to an sRGB value from 0 to 1 (IEC 61966-2-1).
local function srgb_from_linear(x) return x <= 0.0031308 and 12.92 * x or 1.055 * x ^ (1 / 2.4) - 0.055 end

local function srgb_value_from_light(color_conversion, light)
	--: is(color_conversion, ColorConversion)
	--: is(light, Number)
	--: returns(Number)
	return color_conversion.srgb_values:get(light > 0 and (light < 1 and floor(light * LIGHT_STEPS + 0.5) or LIGHT_STEPS) or 0)
end

-- convert_channels(color_conversion, r, g, b): Converts an image color to sRGB. The values are integers from 0 to 255.
local function convert_channels(color_conversion, r, g, b)
	--: is(color_conversion, ColorConversion)
	--: is(r, Number)
	--: is(g, Number)
	--: is(b, Number)
	--: returns(Number, Number, Number)
	local curves, m = color_conversion.tone_curves, color_conversion.light_matrix
	local first = curves[1]
	if not first then return r, g, b end
	if color_conversion.is_gray then
		local v = srgb_value_from_light(color_conversion, first:get(r))
		return v, v, v
	end
	local red, green, blue = first:get(r), (curves[2] or first):get(g), (curves[3] or first):get(b)
	return srgb_value_from_light(color_conversion, red * (m[1] or 0) + green * (m[2] or 0) + blue * (m[3] or 0)),
		srgb_value_from_light(color_conversion, red * (m[4] or 0) + green * (m[5] or 0) + blue * (m[6] or 0)),
		srgb_value_from_light(color_conversion, red * (m[7] or 0) + green * (m[8] or 0) + blue * (m[9] or 0))
end

-- srgb_from_profile_rgb(color_conversion, color): Converts 0xRRGGBB. Faster than convert_channels for photos, because it caches colors, and
-- neighboring pixels often have the same ones.
local function srgb_from_profile_rgb(color_conversion, color)
	--: is(color_conversion, ColorConversion)
	--: is(color, Number)
	--: returns(Number)
	local slot = band(bxor(color, rshift(color, 9)), CACHED_COLOR_COUNT - 1)
	local cached_colors = color_conversion.cached_colors
	if cached_colors:get(slot * 2) == color + 1 then return cached_colors:get(slot * 2 + 1) end
	local r, g, b = convert_channels(color_conversion, rshift(color, 16), band(rshift(color, 8), 255), band(color, 255))
	local converted = r * 65536 + g * 256 + b
	cached_colors:set(slot * 2, color + 1)
	cached_colors:set(slot * 2 + 1, converted)
	return converted
end

-- Returns whether the conversion changes no color visibly.
local function is_identity(color_conversion)
	--: is(color_conversion, ColorConversion)
	--: returns(Boolean)
	for r = 0, 255, 51 do
		for g = 0, 255, 51 do
			for b = 0, 255, 51 do
				local x, y, z = convert_channels(color_conversion, r, g, b)
				if color_conversion.is_gray then y, z = g, b end
				if max(math.abs(x - r), math.abs(y - g), math.abs(z - b)) > 1 then return false end
			end
		end
	end
	return true
end

local function read_profile(profile, memory)
	--: is(profile, String)
	--: is(memory, memories.Memory)
	--: returns(ColorConversion)
	if profile:sub(37, 40) ~= "acsp" then error("its color profile is invalid", 0) end
	local color_space, connection_space = profile:sub(17, 20), profile:sub(21, 24)
	local is_gray = color_space == "GRAY"
	if color_space ~= "RGB " and not is_gray then error("its color profile is for " .. color_space:gsub("[^%w]", ""), 0) end
	local tags = {}
	--: is(tags, Map(String, String))
	for i = 0, min(read_uint32(profile, 128), 200) - 1 do
		local position = 132 + i * 12
		local data_offset, byte_count = read_uint32(profile, position + 4), read_uint32(profile, position + 8)
		tags[profile:sub(position + 1, position + 4)] = profile:sub(data_offset + 1, data_offset + byte_count)
	end
	local srgb_values = memory.Bytes(LIGHT_STEPS + 1)
	for i = 0, LIGHT_STEPS do srgb_values:set(i, floor(srgb_from_linear(i / LIGHT_STEPS) * 255 + 0.5)) end
	local names, matrix, curves = is_gray and { "k" } or { "r", "g", "b" }, {}, {}
	--: is(matrix, List(Number))
	--: is(curves, List(memories.Doubles))
	for i, name in ipairs(names) do
		local curve_tag = tags[name .. "TRC"]
		if not curve_tag then error(tags.A2B0 and "its color profile uses lookup tables, which aren't supported" or "its color profile has no curves", 0) end
		local tone_curve, values = create_tone_curve(curve_tag), memory.Doubles(256)
		for v = 0, 255 do
			local x = tone_curve(v / 255)
			-- Replace NaN, and limit infinite values.
			values:set(v, x == x and max(-1, min(2, x)) or 0)
		end
		curves[i] = values
		if not is_gray then
			local xyz = tags[name .. "XYZ"]
			if connection_space ~= "XYZ " or not xyz or xyz:sub(1, 4) ~= "XYZ " then error("its color profile has no primary colors", 0) end
			local x, y, z = read_fixed_point(xyz, 8), read_fixed_point(xyz, 12), read_fixed_point(xyz, 16)
			for row = 0, 2 do
				matrix[row * 3 + i] = (LINEAR_SRGB_FROM_XYZ[row * 3 + 1] or 0) * x + (LINEAR_SRGB_FROM_XYZ[row * 3 + 2] or 0) * y + (LINEAR_SRGB_FROM_XYZ[row * 3 + 3] or 0) * z
			end
		end
	end
	return { tone_curves = curves, light_matrix = matrix, srgb_values = srgb_values, is_gray = is_gray, cached_colors = memory.UInt32s(CACHED_COLOR_COUNT * 2) }
end

-- create_color_conversion(profile, memory): Returns the ColorConversion for an ICC profile. Returns nil without an error message if the
-- colors are already sRGB, and nil and the error message if the profile isn't supported.
local function create_color_conversion(profile, memory)
	--: is(profile, String)
	--: is(memory, memories.Memory)
	--: returns(Optional(ColorConversion), Optional(String))
	local worked, map_or_why = pcall(function() return read_profile(profile, memory) end)
	if not worked then return nil, map_or_why end
	local color_conversion = map_or_why
	if is_identity(color_conversion) then return nil end
	return color_conversion
end

-- Returns the value from 0 to 1 whose light is closest according to this curve. Requires a curve that never decreases.
local function find_curve_position(curve_values, light)
	--: is(curve_values, memories.Doubles); is(light, Number)
	--: returns(Number)
	local low, high = 0, 255
	while high - low > 1 do
		local middle = floor((low + high) / 2)
		if curve_values:get(middle) <= light then low = middle else high = middle end
	end
	local a, b = curve_values:get(low), curve_values:get(high)
	return (low + (b > a and max(0, min(1, (light - a) / (b - a))) or 0)) / 255
end
local function linear_from_srgb(value) return value <= 0.04045 and value / 12.92 or ((value + 0.055) / 1.055) ^ 2.4 end

-- profile_rgb_from_srgb(color_conversion, color): Converts 0xRRGGBB in sRGB to the color space of the profile. Returns the channels from 0
-- to 1. Colors outside of that space get the nearest value of each channel.
local function profile_rgb_from_srgb(color_conversion, color)
	--: is(color_conversion, ColorConversion); is(color, Number)
	--: returns(Number, Number, Number)
	local r, g, b = rshift(color, 16) % 256 / 255, band(rshift(color, 8), 255) / 255, band(color, 255) / 255
	local curves, m = color_conversion.tone_curves, color_conversion.light_matrix
	local red, green, blue = curves[1], curves[2], curves[3]
	if color_conversion.is_gray or not red or not green or not blue then return r, g, b end
	r, g, b = linear_from_srgb(r), linear_from_srgb(g), linear_from_srgb(b)
	local m1, m2, m3, m4, m5, m6, m7, m8, m9 = m[1] or 0, m[2] or 0, m[3] or 0, m[4] or 0, m[5] or 0, m[6] or 0, m[7] or 0, m[8] or 0, m[9] or 0
	-- Cramer's rule.
	local c1, c2, c3 = m5 * m9 - m6 * m8, m6 * m7 - m4 * m9, m4 * m8 - m5 * m7
	local determinant = m1 * c1 + m2 * c2 + m3 * c3
	if determinant == 0 then return r, g, b end
	return find_curve_position(red, (r * c1 + g * (m3 * m8 - m2 * m9) + b * (m2 * m6 - m3 * m5)) / determinant),
		find_curve_position(green, (r * c2 + g * (m1 * m9 - m3 * m7) + b * (m3 * m4 - m1 * m6)) / determinant),
		find_curve_position(blue, (r * c3 + g * (m2 * m7 - m1 * m8) + b * (m1 * m5 - m2 * m4)) / determinant)
end

return { create_color_conversion = create_color_conversion, convert_channels = convert_channels, srgb_from_profile_rgb = srgb_from_profile_rgb, profile_rgb_from_srgb = profile_rgb_from_srgb }
