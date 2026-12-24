-- What the person who uses the UI asked for (ui.elements' Person).
local elements = require("ui.elements")
local fonts = require("text.fonts")
local layouts = require("text.layout")

local M = {}

-- list: from text.fonts; scale: how much larger than usual the person wants text.
function M.new(list, scale, rtl)
	--: is(list, layouts.Fonts)
	--: is(scale, Number)
	--: is(rtl, Boolean)
	local styles = {}
	--: is(styles, Map(Number, layouts.Wanted))
	return { rtl = rtl, style = function(size)
		-- One for each size, as a text with another style object is laid out anew.
		local style = styles[size] or { fonts = list, size = size * scale }
		--: is(style, layouts.Wanted)
		styles[size] = style
		return style
	end }
end
--: is_function(M.new, { layouts.Fonts, Number, Boolean }, { elements.Person })

return M
