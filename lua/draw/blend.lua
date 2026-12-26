-- How the color of what is drawn and of what is behind it make a new one: the
-- blend functions of the W3C's Compositing and Blending, on components from 0
-- to 1 that aren't premultiplied, in sRGB as they are.
--
--   blend.separable[mode](cb, cs) -> c, for each component by itself; cb: of what
--     is behind; blend.whole[mode](rb, gb, bb, rs, gs, bs) -> r, g, b
local min, max, abs, sqrt = math.min, math.max, math.abs, math.sqrt

--: Separable = Function({ Number, Number }, { Number })
--: Whole = Function({ Number, Number, Number, Number, Number, Number }, { Number, Number, Number })

local M = {}

-- Separable blend functions B(Cb, Cs) on unpremultiplied components.
local function hard_light(cb, cs)
	if cs <= 0.5 then return cb * 2 * cs end
	local s = 2 * cs - 1
	return cb + s - cb * s
end
--: is(hard_light, Separable)
M.separable = {
	multiply = function(cb, cs) return cb * cs end,
	screen = function(cb, cs) return cb + cs - cb * cs end,
	overlay = function(cb, cs) return hard_light(cs, cb) end,
	darken = function(cb, cs) return min(cb, cs) end,
	lighten = function(cb, cs) return max(cb, cs) end,
	color_dodge = function(cb, cs)
		if cb == 0 then return 0 end
		if cs >= 1 then return 1 end
		return min(1, cb / (1 - cs))
	end,
	color_burn = function(cb, cs)
		if cb >= 1 then return 1 end
		if cs <= 0 then return 0 end
		return 1 - min(1, (1 - cb) / cs)
	end,
	hard_light = hard_light,
	soft_light = function(cb, cs)
		if cs <= 0.5 then return cb - (1 - 2 * cs) * cb * (1 - cb) end
		local d = cb <= 0.25 and ((16 * cb - 12) * cb + 4) * cb or sqrt(cb)
		return cb + (2 * cs - 1) * (d - cb)
	end,
	difference = function(cb, cs) return abs(cb - cs) end,
	exclusion = function(cb, cs) return cb + cs - 2 * cb * cs end,
}
--: is(M.separable, Map(String, Separable))

-- Non-separable modes on unpremultiplied colors.
local function lum(r, g, b) return 0.3 * r + 0.59 * g + 0.11 * b end
local function clip_color(r, g, b)
	local l = lum(r, g, b)
	local n, x = min(r, g, b), max(r, g, b)
	if n < 0 then
		r, g, b = l + (r - l) * l / (l - n), l + (g - l) * l / (l - n), l + (b - l) * l / (l - n)
	end
	if x > 1 then
		r, g, b = l + (r - l) * (1 - l) / (x - l), l + (g - l) * (1 - l) / (x - l), l + (b - l) * (1 - l) / (x - l)
	end
	return r, g, b
end
local function set_lum(r, g, b, l)
	local d = l - lum(r, g, b)
	return clip_color(r + d, g + d, b + d)
end
local function sat(r, g, b) return max(r, g, b) - min(r, g, b) end
local function spread(v, lowest, highest, s) return v >= highest and s or (v - lowest) * s / (highest - lowest) end
-- The components spread so that the highest is s and the lowest 0.
local function set_sat(r, g, b, s)
	local lowest, highest = min(r, g, b), max(r, g, b)
	if highest <= lowest then return 0, 0, 0 end
	return spread(r, lowest, highest, s), spread(g, lowest, highest, s), spread(b, lowest, highest, s)
end
M.whole = {
	hue = function(br, bg, bb, sr, sg, sb)
		local r, g, b = set_sat(sr, sg, sb, sat(br, bg, bb))
		return set_lum(r, g, b, lum(br, bg, bb))
	end,
	saturation = function(br, bg, bb, sr, sg, sb)
		local r, g, b = set_sat(br, bg, bb, sat(sr, sg, sb))
		return set_lum(r, g, b, lum(br, bg, bb))
	end,
	color = function(br, bg, bb, sr, sg, sb) return set_lum(sr, sg, sb, lum(br, bg, bb)) end,
	luminosity = function(br, bg, bb, sr, sg, sb) return set_lum(br, bg, bb, lum(sr, sg, sb)) end,
}

--: is(M.whole, Map(String, Whole))

return M
