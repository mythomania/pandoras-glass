-- The fonts of the settings, as far as a browser can use them (docs/fonts.md): by name, if they're installed on the device that shows the page.
--
--   fonts.put(style, font, code_font): for all that is in the element that has this style. The rules of ui.styles read the variables
local browsers = require("web.browser")
local choices = require("text.font_choice")
local json = require("web.json")

local M = {}

-- These aren't names of fonts, so they aren't quoted.
local GENERIC = { ["sans-serif"] = true, serif = true, monospace = true, ["system-ui"] = true, cursive = true, fantasy = true, math = true, emoji = true } --: is(GENERIC, Set(String))

local function families(choice, usual)
	--: is(choice, Optional(choices.Choice)); is(usual, String)
	local out = {} --: is(out, List(String))
	local function add(name)
		--: is(name, Optional(String))
		-- A browser can't use a file of the computer.
		if name and not name:find("^~?/") then out[#out + 1] = GENERIC[name] and name or json.any_text(name) end
	end
	add(choice and choice.family)
	for _, name in ipairs(choice and choice.fallback or {}) do add(name) end
	if #out == 0 then return "" end
	return table.concat(out, ", ") .. ", " .. usual
end
--: is_function(families, { Optional(choices.Choice), String }, { String })

local function tagged(all)
	--: is(all, Optional(Map(String, Number)))
	local out = {} --: is(out, List(String))
	for tag, value in pairs(all or {}) do out[#out + 1] = json.any_text(tag) .. " " .. value end
	table.sort(out)
	return table.concat(out, ", ")
end
--: is_function(tagged, { Optional(Map(String, Number)) }, { String })

function M.put(style, font, code_font)
	--: is(style, browsers.Style); is(font, Optional(choices.Choice)); is(code_font, Optional(choices.Choice))
	local size, code_size = font and font.size or 1, code_font and code_font.size or 1
	-- Without a value, what is set outside of the element applies.
	local function put(name, value, is_usual)
		--: is(name, String); is(value, String); is(is_usual, Boolean)
		if is_usual then style.removeProperty(name) else style.setProperty(name, value) end
	end
	local own = families(font, "system-ui, sans-serif")
	put("font-family", own, own == "")
	put("font-weight", tostring(font and font.weight or 400), not (font and font.weight))
	local features, axes = tagged(font and font.features), tagged(font and font.axes)
	put("font-feature-settings", features, features == "")
	put("font-variation-settings", axes, axes == "")
	put("font-size", size .. "rem", size == 1)
	put("--font-size", tostring(size), size == 1)
	put("--code-size", tostring(code_size), code_size == 1)
	put("--code-ratio", tostring(code_size / size), code_size == size)
	local code = families(code_font, "ui-monospace, monospace")
	put("--code-font", code, code == "")
	put("--code-weight", tostring(code_font and code_font.weight or 400), false)
	local code_features, code_axes = tagged(code_font and code_font.features), tagged(code_font and code_font.axes)
	put("--code-features", code_features ~= "" and code_features or "normal", false)
	put("--code-axes", code_axes ~= "" and code_axes or "normal", false)
end
--: is_function(M.put, { browsers.Style, Optional(choices.Choice), Optional(choices.Choice) }, {})

return M
