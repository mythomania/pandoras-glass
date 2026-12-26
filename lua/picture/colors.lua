-- What the colors of a picture are on a screen of sRGB, by the ICC profile that says what they are in the picture.
--
--   colors(profile, memory) -> Change, or nil and why: "it's sRGB already" is nil without a reason
--   Change: { curves, matrix, out, is_gray, known }: from 0 to 255 to light, by a curve for each color; the light by the matrix to that of sRGB; and
--     this back by `out`, whose index is the light from 0 to STEPS
--   apply(change, r, g, b) -> r, g, b: whole numbers from 0 to 255
--   of(change, color) -> color: the same for 0xRRGGBB, and faster for photos. known: two numbers for each color that it remembers: 1 more
--     than the color, and what it becomes
--
-- Profiles with a matrix and curves, as those of cameras, phones and screens, and for gray. Those with tables (printers, some scanners)
-- and for CMYK aren't. What sRGB can't show is cut off. The format: ICC.1:2022 (https://www.color.org/specification/ICC.1-2022-05.pdf),
-- 7.2 (header), 9.2 (tags), 10.6 (curv), 10.18 (para), 10.31 (XYZ).
local bit = require("bit")
local memories = require("bind.memory")

local floor, max, min = math.floor, math.max, math.min
local band, bxor, rshift = bit.band, bit.bxor, bit.rshift
-- How many colors a Change remembers: a power of 2.
local KEPT = 2 ^ 15

local STEPS = 4095
-- From XYZ, as profiles have it (for a white of D50), to the light of sRGB: the inverse of the colorants of sRGB adapted to D50 by Bradford's
-- method, which are in every sRGB profile (0.43607 0.38515 0.14307, 0.22249 0.71687 0.06061, 0.01392 0.09708 0.71410).
local TO_SRGB = { 3.13406, -1.61729, -0.49070, -0.97877, 1.91628, 0.03345, 0.07195, -0.22897, 1.40526 }

--: Curve = Function({ Number }, { Number })
--: Change = { curves = List(memories.Doubles), matrix = List(Number), out = memories.Bytes, is_gray = Boolean, known = memories.UInt32s }

local function u16(s, at)
	--: is(s, String)
	local a, b = s:byte(at + 1, at + 2)
	if not a or not b then error("its color profile is incomplete", 0) end
	return a * 256 + b
end
local function u32(s, at) return u16(s, at) * 65536 + u16(s, at + 2) end
--: is_function(u32, { String, Number }, { Number })
-- 16 bits before the point and 16 after it, with a sign.
local function fixed(s, at)
	--: is(s, String)
	--: is(at, Number)
	local v = u32(s, at)
	return (v >= 2 ^ 31 and v - 2 ^ 32 or v) / 65536
end

local function curve(s)
	--: is(s, String)
	local kind = s:sub(1, 4)
	if kind == "curv" then
		local count = u32(s, 8)
		if count == 0 then return function(x) return x end end
		if count == 1 then
			local gamma = u16(s, 12) / 256
			return function(x) return x ^ gamma end
		end
		if #s < 12 + count * 2 then error("its color profile is incomplete", 0) end
		return function(x)
			local at = x * (count - 1)
			local below = min(floor(at), count - 2)
			local a, b = u16(s, 12 + below * 2), u16(s, 14 + below * 2)
			return (a + (b - a) * (at - below)) / 65535
		end
	elseif kind == "para" then
		local which, p = u16(s, 8), {}
		--: is(p, List(Number))
		local counts = { [0] = 1, 3, 4, 5, 7 }
		local count = counts[which]
		if not count then error("its color profile has an unknown type of curve", 0) end
		for i = 1, count do p[i] = fixed(s, 8 + i * 4) end
		local g, a, b, c, d, e, f = p[1] or 1, p[2] or 1, p[3] or 0, p[4] or 0, p[5] or 0, p[6] or 0, p[7] or 0
		if which == 0 then
			return function(x) return x ^ g end
		elseif which < 3 then
			-- Below -b/a it's 0, or c.
			return function(x) return a * x + b >= 0 and (a * x + b) ^ g + c or c end
		else
			return function(x) return x >= d and max(0, a * x + b) ^ g + e or c * x + f end
		end
	end
	error("its color profile has an unknown type of curve", 0)
end
--: is_function(curve, { String }, { Curve })

-- The light of sRGB from 0 to 1 as it's stored (IEC 61966-2-1).
local function store(x) return x <= 0.0031308 and 12.92 * x or 1.055 * x ^ (1 / 2.4) - 0.055 end

local function byte_of(map, light)
	--: is(map, Change)
	--: is(light, Number)
	return map.out:get(light > 0 and (light < 1 and floor(light * STEPS + 0.5) or STEPS) or 0)
end
--: is_function(byte_of, { Change, Number }, { Number })

local function apply(map, r, g, b)
	--: is(map, Change)
	--: is(r, Number)
	--: is(g, Number)
	--: is(b, Number)
	local curves, m = map.curves, map.matrix
	local first = curves[1]
	if not first then return r, g, b end
	if map.is_gray then
		local v = byte_of(map, first:get(r))
		return v, v, v
	end
	local red, green, blue = first:get(r), (curves[2] or first):get(g), (curves[3] or first):get(b)
	return byte_of(map, red * (m[1] or 0) + green * (m[2] or 0) + blue * (m[3] or 0)),
		byte_of(map, red * (m[4] or 0) + green * (m[5] or 0) + blue * (m[6] or 0)),
		byte_of(map, red * (m[7] or 0) + green * (m[8] or 0) + blue * (m[9] or 0))
end
--: is_function(apply, { Change, Number, Number, Number }, { Number, Number, Number })

-- The same for 0xRRGGBB. Photos have the same colors again and again, near each other, so the last ones are kept.
local function of(map, color)
	--: is(map, Change)
	--: is(color, Number)
	local slot = band(bxor(color, rshift(color, 9)), KEPT - 1)
	local known = map.known
	if known:get(slot * 2) == color + 1 then return known:get(slot * 2 + 1) end
	local r, g, b = apply(map, rshift(color, 16), band(rshift(color, 8), 255), band(color, 255))
	local new = r * 65536 + g * 256 + b
	known:set(slot * 2, color + 1)
	known:set(slot * 2 + 1, new)
	return new
end
--: is_function(of, { Change, Number }, { Number })

-- Whether nobody sees a difference.
local function changes_nothing(map)
	--: is(map, Change)
	for r = 0, 255, 51 do
		for g = 0, 255, 51 do
			for b = 0, 255, 51 do
				local x, y, z = apply(map, r, g, b)
				if map.is_gray then y, z = g, b end
				if max(math.abs(x - r), math.abs(y - g), math.abs(z - b)) > 1 then return false end
			end
		end
	end
	return true
end
--: is_function(changes_nothing, { Change }, { Boolean })

local function read(profile, memory)
	--: is(profile, String)
	--: is(memory, memories.Memory)
	if profile:sub(37, 40) ~= "acsp" then error("its color profile is invalid", 0) end
	local space, between = profile:sub(17, 20), profile:sub(21, 24)
	local is_gray = space == "GRAY"
	if space ~= "RGB " and not is_gray then error("its color profile is for " .. space:gsub("[^%w]", ""), 0) end
	local tags = {}
	--: is(tags, Map(String, String))
	for i = 0, min(u32(profile, 128), 200) - 1 do
		local at = 132 + i * 12
		local from, size = u32(profile, at + 4), u32(profile, at + 8)
		tags[profile:sub(at + 1, at + 4)] = profile:sub(from + 1, from + size)
	end
	local out = memory.Bytes(STEPS + 1)
	for i = 0, STEPS do out:set(i, floor(store(i / STEPS) * 255 + 0.5)) end
	local names, matrix, curves = is_gray and { "k" } or { "r", "g", "b" }, {}, {}
	--: is(matrix, List(Number))
	--: is(curves, List(memories.Doubles))
	for i, name in ipairs(names) do
		local own = tags[name .. "TRC"]
		if not own then error(tags.A2B0 and "its color profile uses lookup tables, which aren't supported" or "its color profile has no curves", 0) end
		local light, values = curve(own), memory.Doubles(256)
		for v = 0, 255 do
			local x = light(v / 255)
			-- What isn't a number, or endless.
			values:set(v, x == x and max(-1, min(2, x)) or 0)
		end
		curves[i] = values
		if not is_gray then
			local xyz = tags[name .. "XYZ"]
			if between ~= "XYZ " or not xyz or xyz:sub(1, 4) ~= "XYZ " then error("its color profile has no primary colors", 0) end
			local x, y, z = fixed(xyz, 8), fixed(xyz, 12), fixed(xyz, 16)
			for row = 0, 2 do
				matrix[row * 3 + i] = (TO_SRGB[row * 3 + 1] or 0) * x + (TO_SRGB[row * 3 + 2] or 0) * y + (TO_SRGB[row * 3 + 3] or 0) * z
			end
		end
	end
	return { curves = curves, matrix = matrix, out = out, is_gray = is_gray, known = memory.UInt32s(KEPT * 2) }
end
--: is_function(read, { String, memories.Memory }, { Change })

local function colors(profile, memory)
	--: is(profile, String)
	--: is(memory, memories.Memory)
	local map, why = attempt(function() return read(profile, memory) end)
	if not map then return nil, why end
	if changes_nothing(map) then return nil end
	return map
end
--: is_function(colors, { String, memories.Memory }, { Optional(Change), Optional(String) })

-- Where in one of the profile's curves this light is, from 0 to 1. Curves never fall.
local function place(own, light)
	--: is(own, memories.Doubles); is(light, Number)
	local low, high = 0, 255
	while high - low > 1 do
		local middle = floor((low + high) / 2)
		if own:get(middle) <= light then low = middle else high = middle end
	end
	local a, b = own:get(low), own:get(high)
	return (low + (b > a and max(0, min(1, (light - a) / (b - a))) or 0)) / 255
end
--: is_function(place, { memories.Doubles, Number }, { Number })
local function light_of(value) return value <= 0.04045 and value / 12.92 or ((value + 0.055) / 1.055) ^ 2.4 end

-- The other way: the values in the colors of the profile, from 0 to 1, for 0xRRGGBB of sRGB. Colors that it doesn't have become the nearest value of each channel.
local function into(map, color)
	--: is(map, Change); is(color, Number)
	local r, g, b = rshift(color, 16) % 256 / 255, band(rshift(color, 8), 255) / 255, band(color, 255) / 255
	local curves, m = map.curves, map.matrix
	local red, green, blue = curves[1], curves[2], curves[3]
	if map.is_gray or not red or not green or not blue then return r, g, b end
	r, g, b = light_of(r), light_of(g), light_of(b)
	local m1, m2, m3, m4, m5, m6, m7, m8, m9 = m[1] or 0, m[2] or 0, m[3] or 0, m[4] or 0, m[5] or 0, m[6] or 0, m[7] or 0, m[8] or 0, m[9] or 0
	-- Cramer's rule.
	local c1, c2, c3 = m5 * m9 - m6 * m8, m6 * m7 - m4 * m9, m4 * m8 - m5 * m7
	local all = m1 * c1 + m2 * c2 + m3 * c3
	if all == 0 then return r, g, b end
	return place(red, (r * c1 + g * (m3 * m8 - m2 * m9) + b * (m2 * m6 - m3 * m5)) / all),
		place(green, (r * c2 + g * (m1 * m9 - m3 * m7) + b * (m3 * m4 - m1 * m6)) / all),
		place(blue, (r * c3 + g * (m2 * m7 - m1 * m8) + b * (m1 * m5 - m2 * m4)) / all)
end
--: is_function(into, { Change, Number }, { Number, Number, Number })

return { colors = colors, apply = apply, of = of, into = into }
