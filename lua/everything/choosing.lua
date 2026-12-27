-- One of a few values that an action needs, chosen in the search window.
--
--   choosing.listed(title, help, param, got) -> the list for everything.finder. param: with its choices. got(value): that of the one that was picked
local finders = require("everything.finder")
local invoking = require("actions.invoking")
local json = require("web.json")
local palettes = require("ui.palette")

local M = {}

function M.listed(title, help, param, got)
	--: is(title, String); is(help, String); is(param, invoking.Param); is(got, Function({ json.Json }, {}))
	local choices, typed = param.choices or {}, param.typed
	local function item(key, one)
		--: is(key, String); is(one, invoking.Choice)
		local value = one.value
		local out = { key = key, label = one.label, note = one.note, run = function() got(value) end } --: is(out, palettes.Item)
		return out
	end
	--: is_function(item, { String, invoking.Choice }, { palettes.Item })
	return { title = title, help = help, nothing = function(words) return "No results for “" .. words .. "”" end, ask = function(words, add)
		--: is(words, String); is(add, Function({ List(palettes.Item) }, {}))
		local out = {} --: is(out, List(palettes.Item))
		for _, one in ipairs(typed and typed(words) or {}) do out[#out + 1] = item("typed " .. one.label, one) end
		for i, one in ipairs(choices) do if finders.matches(one.label .. " " .. (one.note or ""), words) then out[#out + 1] = item("choice " .. i, one) end end
		add(out)
		return nil
	end }
end
--: is_function(M.listed, { String, String, invoking.Param, Function({ json.Json }, {}) }, { finders.Listed })

return M
