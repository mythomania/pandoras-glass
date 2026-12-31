-- The blend functions of W3C Compositing and Blending. Their components are from 0 to 1, not premultiplied, in sRGB without linearization.
local min, max, abs, sqrt = math.min, math.max, math.abs, math.sqrt

--: BlendMode = OneOf(
--:   "normal", "multiply", "screen", "overlay", "darken", "lighten", "color_dodge", "color_burn", "hard_light", "soft_light",
--:   "difference", "exclusion", "hue", "saturation", "color", "luminosity")
-- (backdrop, source) -> result, for one component.
--: SeparableBlendFunction = Function({ Number, Number }, { Number })
-- (backdrop red, green, blue, source red, green, blue) -> red, green, blue.
--: NonSeparableBlendFunction = Function({ Number, Number, Number, Number, Number, Number }, { Number, Number, Number })

local M = {}

local function hard_light(backdrop, source)
	if source <= 0.5 then return backdrop * 2 * source end
	local doubled_source = 2 * source - 1
	return backdrop + doubled_source - backdrop * doubled_source
end
--: is(hard_light, SeparableBlendFunction)
M.separable_functions_by_mode = {
	multiply = function(backdrop, source) return backdrop * source end,
	screen = function(backdrop, source) return backdrop + source - backdrop * source end,
	overlay = function(backdrop, source) return hard_light(source, backdrop) end,
	darken = function(backdrop, source) return min(backdrop, source) end,
	lighten = function(backdrop, source) return max(backdrop, source) end,
	color_dodge = function(backdrop, source)
		if backdrop == 0 then return 0 end
		if source >= 1 then return 1 end
		return min(1, backdrop / (1 - source))
	end,
	color_burn = function(backdrop, source)
		if backdrop >= 1 then return 1 end
		if source <= 0 then return 0 end
		return 1 - min(1, (1 - backdrop) / source)
	end,
	hard_light = hard_light,
	soft_light = function(backdrop, source)
		if source <= 0.5 then return backdrop - (1 - 2 * source) * backdrop * (1 - backdrop) end
		local curve = backdrop <= 0.25 and ((16 * backdrop - 12) * backdrop + 4) * backdrop or sqrt(backdrop)
		return backdrop + (2 * source - 1) * (curve - backdrop)
	end,
	difference = function(backdrop, source) return abs(backdrop - source) end,
	exclusion = function(backdrop, source) return backdrop + source - 2 * backdrop * source end,
}
--: is(M.separable_functions_by_mode, Map(String, SeparableBlendFunction))

local function calculate_luminosity(red, green, blue) return 0.3 * red + 0.59 * green + 0.11 * blue end
local function clip_color(red, green, blue)
	local luminosity = calculate_luminosity(red, green, blue)
	local lowest, highest = min(red, green, blue), max(red, green, blue)
	if lowest < 0 then
		red, green, blue = luminosity + (red - luminosity) * luminosity / (luminosity - lowest), luminosity + (green - luminosity) * luminosity / (luminosity - lowest), luminosity + (blue - luminosity) * luminosity / (luminosity - lowest)
	end
	if highest > 1 then
		red, green, blue = luminosity + (red - luminosity) * (1 - luminosity) / (highest - luminosity), luminosity + (green - luminosity) * (1 - luminosity) / (highest - luminosity), luminosity + (blue - luminosity) * (1 - luminosity) / (highest - luminosity)
	end
	return red, green, blue
end
local function set_luminosity(red, green, blue, luminosity)
	local change = luminosity - calculate_luminosity(red, green, blue)
	return clip_color(red + change, green + change, blue + change)
end
local function calculate_saturation(red, green, blue) return max(red, green, blue) - min(red, green, blue) end
local function scale_component(component, lowest, highest, saturation) return component >= highest and saturation or (component - lowest) * saturation / (highest - lowest) end
-- Scales the components so that the highest is `saturation` and the lowest is 0.
local function set_saturation(red, green, blue, saturation)
	local lowest, highest = min(red, green, blue), max(red, green, blue)
	if highest <= lowest then return 0, 0, 0 end
	return scale_component(red, lowest, highest, saturation), scale_component(green, lowest, highest, saturation), scale_component(blue, lowest, highest, saturation)
end
M.non_separable_functions_by_mode = {
	hue = function(backdrop_red, backdrop_green, backdrop_blue, source_red, source_green, source_blue)
		local red, green, blue = set_saturation(source_red, source_green, source_blue, calculate_saturation(backdrop_red, backdrop_green, backdrop_blue))
		return set_luminosity(red, green, blue, calculate_luminosity(backdrop_red, backdrop_green, backdrop_blue))
	end,
	saturation = function(backdrop_red, backdrop_green, backdrop_blue, source_red, source_green, source_blue)
		local red, green, blue = set_saturation(backdrop_red, backdrop_green, backdrop_blue, calculate_saturation(source_red, source_green, source_blue))
		return set_luminosity(red, green, blue, calculate_luminosity(backdrop_red, backdrop_green, backdrop_blue))
	end,
	color = function(backdrop_red, backdrop_green, backdrop_blue, source_red, source_green, source_blue) return set_luminosity(source_red, source_green, source_blue, calculate_luminosity(backdrop_red, backdrop_green, backdrop_blue)) end,
	luminosity = function(backdrop_red, backdrop_green, backdrop_blue, source_red, source_green, source_blue) return set_luminosity(backdrop_red, backdrop_green, backdrop_blue, calculate_luminosity(source_red, source_green, source_blue)) end,
}

--: is(M.non_separable_functions_by_mode, Map(String, NonSeparableBlendFunction))

return M
