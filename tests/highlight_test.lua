-- What is selected is recognized over anything, and its letters stay readable (ui.highlight).
local code_colors = require("ui.code_colors")
local highlights = require("ui.highlight")
local shipped = require("everything.shipped")
local T = {}

function T.over_any_color()
	for _, name in ipairs({ "light", "dark" }) do
		local c = shipped.look[name].colors
		local found = highlights.of(c.ink, c.paper, c.accent)
		assert(found.fill >= 0xff000000 and found.edge >= 0xff000000, "it's opaque")
		assert(highlights.contrast(c.ink, found.fill) >= highlights.CONTRAST and highlights.contrast(c.pale, found.fill) >= 4.5, name .. ": letters")
		for what, color in pairs(code_colors.on(c.ink)) do assert(highlights.contrast(color, found.fill) >= highlights.COLORED, name .. ": " .. what) end
		for r = 0, 255, 15 do for g = 0, 255, 15 do for b = 0, 255, 15 do
			local behind = r * 65536 + g * 256 + b
			assert(math.max(highlights.contrast(found.fill, behind), highlights.contrast(found.edge, behind)) >= 3, ("%s: over #%06x"):format(name, behind))
		end end end
	end
end

return T
