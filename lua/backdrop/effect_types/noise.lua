local kinds = require("backdrop.effect_interface")

local USUAL = 0.04

local kind = { id = "noise", label = "Noise", methods = nil, values = { { name = "amount", least = 0, most = 1, first = USUAL, is_whole = false, about = "Noise strength. Default: 0.04." } }, reach = function(_) return 0 end, lens = nil,
	draw = function(on, content, box, effect, edge) on:filtered_group(content, box, { discriminator = "noise", peak_to_peak_amplitude = effect.values.amount or USUAL }, edge) end, css = nil }
--: is(kind, kinds.Kind)

local M = {}
M.effect_type, M.USUAL = kind, USUAL

return M
