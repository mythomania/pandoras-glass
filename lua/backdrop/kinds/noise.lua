local kinds = require("backdrop.kind")

local kind = { id = "noise", label = "Noise", methods = nil, values = { { name = "amount", least = 0, most = 1, first = 0.04, is_whole = false, about = "Noise: how strong it is. Not set: 0.04." } }, reach = function(_) return 0 end, lens = nil,
	draw = function(on, content, box, effect, edge) on:filter(content, box, { kind = "noise", amount = effect.values.amount or 0.04 }, edge) end, css = nil }
--: is(kind, kinds.Kind)

local M = {}
M.kind = kind

return M
