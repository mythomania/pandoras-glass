-- One of a few values that an action needs, chosen in the search window.
--
--   choosing.listed(title, help, choices, got) -> the list for everything.finder. got(value): that of the one that was picked
local finders = require("everything.finder")
local invoking = require("actions.invoking")
local palettes = require("ui.palette")

local M = {}

function M.listed(title, help, choices, got)
	--: is(title, String); is(help, String); is(choices, List(invoking.Choice)); is(got, Function({ String }, {}))
	local all = {} --: is(all, List(palettes.Item))
	for i, one in ipairs(choices) do
		local value = one.value
		all[i] = { key = "choice " .. value, label = one.label, note = one.note, run = function() got(value) end }
	end
	return { title = title, help = help, nothing = function(words) return "Nothing with “" .. words .. "”" end, ask = function(words, add)
		--: is(words, String); is(add, Function({ List(palettes.Item) }, {}))
		local out = {} --: is(out, List(palettes.Item))
		for _, one in ipairs(all) do if finders.matches(one.label .. " " .. (one.note or ""), words) then out[#out + 1] = one end end
		add(out)
		return nil
	end }
end
--: is_function(M.listed, { String, String, List(invoking.Choice), Function({ String }, {}) }, { finders.Listed })

return M
