-- What is selected is recognized over anything, and its letters stay readable (ui.highlight).
local code_colors = require("ui.code_colors")
local highlights = require("ui.highlight")
local declared = require("data.declared")
local declared_settings = require("pdog.settings_schema")
local shipped = require("pdog.default_configuration")
local T = {}

function T.over_any_color()
	local look = declared.read(declared_settings.read, { { appearance = { discriminator = "object", fields = shipped.default_appearance } } }, {}).appearance
	for _, name in ipairs({ "light", "dark" }) do
		local own = look[name].colors
		local c = { ink = own.text.value, pale = own.secondary_text.value }
		local found = highlights.create_highlight(c.ink, own.background.value, own.accent.value)
		assert(found.background_color >= 0xff000000 and found.outline_color >= 0xff000000, "it's opaque")
		assert(highlights.compute_contrast(c.ink, found.background_color) >= highlights.MIN_TEXT_CONTRAST and highlights.compute_contrast(c.pale, found.background_color) >= 4.5, name .. ": letters")
		for what, color in pairs(code_colors.get_syntax_colors(c.ink)) do assert(highlights.compute_contrast(color, found.background_color) >= highlights.MIN_SYNTAX_COLOR_CONTRAST, name .. ": " .. what) end
		for r = 0, 255, 15 do for g = 0, 255, 15 do for b = 0, 255, 15 do
			local behind = r * 65536 + g * 256 + b
			assert(math.max(highlights.compute_contrast(found.background_color, behind), highlights.compute_contrast(found.outline_color, behind)) >= 3, ("%s: over #%06x"):format(name, behind))
		end end end
	end
end

return T
