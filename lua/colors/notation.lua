-- The ways to write a color as text. Another one is another entry in `all`.
--
--   notation.all -> { { id, label, write(color) }, ... }; color: 0xAARRGGBB, not premultiplied
--   notation.by_id(id) -> the one with this id, or the first one
local M = {}

--: Notation = { id = String, label = String, write = Function({ Number }, { String }) }

local floor, max, min = math.floor, math.max, math.min

local function parts(color)
	--: is(color, Number)
	return floor(color / 2 ^ 16) % 256, floor(color / 2 ^ 8) % 256, floor(color) % 256, floor(color / 2 ^ 24) % 256
end
--: is_function(parts, { Number }, { Number, Number, Number, Number })

local DIGITS = { "0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "a", "b", "c", "d", "e", "f" } --: is(DIGITS, List(String))
local function two(byte) return (DIGITS[floor(byte / 16) + 1] or "") .. (DIGITS[byte % 16 + 1] or "") end
--: is_function(two, { Number }, { String })
-- With one decimal place, if it needs one.
local function tenths(v) return tostring(floor(v * 10 + 0.5) / 10) end
--: is_function(tenths, { Number }, { String })

-- CSS writes the alpha from 0 to 1. Two digits are enough to get back to the same byte for most, three for all.
local function share(alpha)
	--: is(alpha, Number)
	for digits = 0, 2 do
		local by = 10 ^ digits
		local rounded = floor(alpha / 255 * by + 0.5) / by
		if floor(rounded * 255 + 0.5) == alpha then return tostring(rounded) end
	end
	return tostring(floor(alpha / 255 * 1000 + 0.5) / 1000)
end
--: is_function(share, { Number }, { String })

local function hsl(r, g, b)
	--: is(r, Number); is(g, Number); is(b, Number)
	local most, least = max(r, g, b) / 255, min(r, g, b) / 255
	local spread, light, hue = most - least, (most + least) / 2, 0
	if spread == 0 then return 0, 0, light * 100 end
	if most == r / 255 then hue = (g - b) / 255 / spread % 6 elseif most == g / 255 then hue = (b - r) / 255 / spread + 2 else hue = (r - g) / 255 / spread + 4 end
	return hue * 60, spread / (1 - math.abs(2 * light - 1)) * 100, light * 100
end
--: is_function(hsl, { Number, Number, Number }, { Number, Number, Number })

M.all = {
	{ id = "hex", label = "#rrggbbaa", write = function(color)
		local r, g, b, a = parts(color)
		return "#" .. two(r) .. two(g) .. two(b) .. two(a)
	end },
	{ id = "hex_opaque", label = "#rrggbb", write = function(color)
		local r, g, b = parts(color)
		return "#" .. two(r) .. two(g) .. two(b)
	end },
	{ id = "rgb", label = "rgb()", write = function(color)
		local r, g, b, a = parts(color)
		return a == 255 and ("rgb(%d %d %d)"):format(r, g, b) or ("rgb(%d %d %d / %s)"):format(r, g, b, share(a))
	end },
	{ id = "hsl", label = "hsl()", write = function(color)
		local r, g, b, a = parts(color)
		local hue, strength, light = hsl(r, g, b)
		local text = "hsl(" .. tenths(hue) .. " " .. tenths(strength) .. "% " .. tenths(light) .. "%"
		return text .. (a == 255 and ")" or " / " .. share(a) .. ")")
	end },
}
--: is(M.all, List(Notation))

function M.by_id(id)
	--: is(id, Optional(String))
	local first = M.all[1]
	for _, one in ipairs(M.all) do if one.id == id then return one end end
	if not first then error("there are no notations", 0) end
	return first
end
--: is_function(M.by_id, { Optional(String) }, { Notation })

return M
