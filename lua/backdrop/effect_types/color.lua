local kinds = require("backdrop.effect_interface")

local kind = { id = "color", label = "Color", methods = nil, values = {
	{ name = "brightness", least = 0, most = 4, first = 1, is_whole = false, about = "Color: 1 is unchanged." },
	{ name = "contrast", least = 0, most = 4, first = 1, is_whole = false, about = "Color: 1 is unchanged." },
	{ name = "saturation", least = 0, most = 4, first = 1, is_whole = false, about = "Color: 1 is unchanged, 0 is gray." },
}, reach = function(_) return 0 end, lens = nil, draw = function(on, content, box, effect, edge)
	local values = effect.values
	on:filtered_group(content, box, { discriminator = "color", brightness = values.brightness or 1, contrast = values.contrast or 1, saturation = values.saturation or 1 }, edge)
end, css = function(effect)
	local values = effect.values
	return ("brightness(%s) contrast(%s) saturate(%s)"):format(values.brightness or 1, values.contrast or 1, values.saturation or 1)
end }
--: is(kind, kinds.Kind)

local M = {}
M.effect_type = kind

return M
