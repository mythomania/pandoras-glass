local filters = require("draw.filter")
local kinds = require("backdrop.kind")

local function filter_of(effect)
	--: is(effect, kinds.Effect)
	return { kind = "blur", radius = effect.values.radius or 16, method = effect.method or "gaussian", passes = effect.values.passes }
end
--: is_function(filter_of, { kinds.Effect }, { filters.Blur })

local kind = { id = "blur", label = "Blur", methods = { "gaussian", "box", "dual" }, values = {
	{ name = "radius", least = 0, most = 200, first = 16, is_whole = false, about = "Blur: how strong it is, in logical pixels. Not set: 16." },
	{ name = "passes", least = 1, most = 8, first = nil, is_whole = true, about = "Blur: how often box or dual is applied. Not set: as fits the radius." },
}, reach = function(effect) return filters.reach(filter_of(effect)) end, lens = nil, draw = function(on, content, box, effect, edge) on:filter(content, box, filter_of(effect), edge) end,
	css = function(effect) return ("blur(%spx)"):format(effect.values.radius or 16) end }
--: is(kind, kinds.Kind)

local M = {}
M.kind = kind

return M
