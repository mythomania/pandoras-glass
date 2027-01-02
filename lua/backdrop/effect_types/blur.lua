local filters = require("draw.filter")
local kinds = require("backdrop.effect_interface")

local function filter_of(effect)
	--: is(effect, kinds.Effect)
	--: returns(filters.BlurFilter)
	local method = "gaussian" --: is(method, filters.BlurMethod)
	if effect.method == "box" then method = "box" elseif effect.method == "dual" then method = "dual" end
	return { discriminator = "blur", standard_deviation = effect.values.radius or 16, method = method, pass_count = effect.values.passes }
end

local kind = { id = "blur", label = "Blur", methods = { "gaussian", "box", "dual" }, values = {
	{ name = "radius", least = 0, most = 200, first = 16, is_whole = false, about = "Blur radius, in logical pixels. Default: 16." },
	{ name = "passes", least = 1, most = 8, first = nil, is_whole = true, about = "Blur: number of box or dual passes. Default: chosen by the radius." },
}, reach = function(effect) return filters.calculate_reach(filter_of(effect)) end, lens = nil, draw = function(on, content, box, effect, edge) on:filtered_group(content, box, filter_of(effect), edge) end,
	css = function(effect) return ("blur(%spx)"):format(effect.values.radius or 16) end }
--: is(kind, kinds.Kind)

local M = {}
M.effect_type = kind

return M
