-- One of a few values that an action needs, chosen in the search window.
--
--   choosing.listed(title, help, param, got) -> the list for pdog.command_palette. param: with its choices. got(value): that of the one that was picked
local finders = require("pdog.command_palette")
local invoking = require("actions.action")
local json = require("web.json")
local palettes = require("ui.palette")

local M = {}

function M.create_choice_list(title, help, param, got)
	--: is(title, String); is(help, String); is(param, invoking.ActionParameter); is(got, Function({ json.Json }, {}))
	--: returns(finders.SearchableList)
	local choices, typed = param.choices or {}, param.list_choices_for_input
	local function item(key, one)
		--: is(key, String); is(one, invoking.ParameterChoice)
		--: returns(palettes.PaletteItem)
		local value = one.value
		local out = { key = key, label = one.label, secondary_text = one.secondary_text, run = function() got(value) end } --: is(out, palettes.PaletteItem)
		return out
	end
	return { title = title, help = help, nothing = function(words) return "No results for “" .. words .. "”" end, ask = function(words, add)
		--: is(words, String); is(add, Function({ List(palettes.PaletteItem) }, {}))
		local out = {} --: is(out, List(palettes.PaletteItem))
		for _, one in ipairs(typed and typed(words) or {}) do out[#out + 1] = item("typed " .. one.label, one) end
		for i, one in ipairs(choices) do if finders.matches(one.label .. " " .. (one.secondary_text or ""), words) then out[#out + 1] = item("choice " .. i, one) end end
		add(out)
		return nil
	end }
end

return M
