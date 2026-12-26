-- The user's preferences for the UI (ui.elements' Person).
local elements = require("ui.elements")
local fonts = require("text.fonts")
local layouts = require("text.layout")

local M = {}

-- What the user has chosen for a text: fonts, or nil for those that there would be, and a factor for the size.
--: Chosen = { fonts = Optional(layouts.Fonts), size = Number }

-- list: from text.fonts; scale: the user's text scale. weighted(weight): the same fonts in a
-- weight other than 400 (100 to 900). Without it, looks can't use weights, because they would only be visible in a page.
-- lettered(letters): the fonts for "fixed" (monospace) or for the name of a family; nil if there are none.
-- chosen(letters): asked each time, since it can change while the person is used. letters: "fixed", or nil for other text
function M.new(list, scale, rtl, weighted, lettered, chosen)
	--: is(chosen, Optional(Function({ Optional(String) }, { Optional(Chosen) })))
	--: is(list, layouts.Fonts)
	--: is(scale, Number)
	--: is(rtl, Boolean)
	--: is(weighted, Optional(Function({ Number }, { layouts.Fonts })))
	--: is(lettered, Optional(Function({ String }, { Optional(layouts.Fonts) })))
	-- Text is laid out again if it gets another style object.
	local styles = {} --: is(styles, Map(layouts.Fonts, Map(Number, layouts.Wanted)))
	local function style_of(fonts, size)
		--: is(fonts, layouts.Fonts); is(size, Number)
		local by = styles[fonts] or {} --: is(by, Map(Number, layouts.Wanted))
		styles[fonts] = by
		local style = by[size] or { fonts = fonts, size = size * scale } --: is(style, layouts.Wanted)
		by[size] = style
		return style
	end
	--: is_function(style_of, { layouts.Fonts, Number }, { layouts.Wanted })
	return { rtl = rtl, em = 16 * scale, has_weights = weighted ~= nil, lettered = lettered and function(size, letters)
		--: is(size, Number)
		--: is(letters, String)
		local own = letters == "fixed" and chosen and chosen(letters) or nil
		local fonts = own and own.fonts or lettered(letters)
		return fonts and style_of(fonts, size * (own and own.size or 1))
	end or nil, style = function(size, weight)
		local wanted, own = weight or 400, chosen and chosen(nil)
		local fonts = own and own.fonts or list
		if wanted ~= 400 then
			if not weighted then error(("there are no fonts for text of weight %d"):format(wanted), 0) end
			fonts = weighted(wanted)
		end
		return style_of(fonts, size * (own and own.size or 1))
	end }
end
--: is_function(M.new, { layouts.Fonts, Number, Boolean, Optional(Function({ Number }, { layouts.Fonts })), Optional(Function({ String }, { Optional(layouts.Fonts) })), Optional(Function({ Optional(String) }, { Optional(Chosen) })) }, { elements.Person })

return M
