-- What the person who uses the UI asked for (ui.elements' Person).
local elements = require("ui.elements")
local fonts = require("text.fonts")
local layouts = require("text.layout")

local M = {}

-- list: from text.fonts; scale: how much larger than usual the person wants text. weighted(weight): the same fonts for text of
-- another weight than 400 (100 to 900). Without it a look can't ask for one, as it would be seen in a page only.
-- lettered(letters): fonts in which text is "fixed", or those of a family; nil if there are none.
function M.new(list, scale, rtl, weighted, lettered)
	--: is(list, layouts.Fonts)
	--: is(scale, Number)
	--: is(rtl, Boolean)
	--: is(weighted, Optional(Function({ Number }, { layouts.Fonts })))
	--: is(lettered, Optional(Function({ String }, { Optional(layouts.Fonts) })))
	local styles, by_letters = {}, {}
	--: is(by_letters, Map(String, Map(Number, layouts.Wanted)))
	--: is(styles, Map(Number, Map(Number, layouts.Wanted)))
	return { rtl = rtl, has_weights = weighted ~= nil, lettered = lettered and function(size, letters)
		--: is(size, Number)
		--: is(letters, String)
		local by = by_letters[letters] or {}
		by_letters[letters] = by
		local known = by[size]
		if known then return known end
		local fonts = lettered(letters)
		if not fonts then return nil end
		local style = { fonts = fonts, size = size * scale }
		--: is(style, layouts.Wanted)
		by[size] = style
		return style
	end or nil, style = function(size, weight)
		local wanted = weight or 400
		local by = styles[wanted] or {}
		--: is(by, Map(Number, layouts.Wanted))
		styles[wanted] = by
		local known = by[size]
		if known then return known end
		local fonts = list
		if wanted ~= 400 then
			if not weighted then error(("there are no fonts for text of weight %d"):format(wanted), 0) end
			fonts = weighted(wanted)
		end
		-- One for each size, as a text with another style object is laid out anew.
		local style = { fonts = fonts, size = size * scale }
		--: is(style, layouts.Wanted)
		by[size] = style
		return style
	end }
end
--: is_function(M.new, { layouts.Fonts, Number, Boolean, Optional(Function({ Number }, { layouts.Fonts })), Optional(Function({ String }, { Optional(layouts.Fonts) })) }, { elements.Person })

return M
