-- The user's preferences for the UI (ui.elements' Person).
local elements = require("ui.elements")
local fonts = require("text.fonts")
local text_layout = require("text.layout")

local M = {}

-- What the user has chosen for a text: fonts, or nil for those that there would be, and a factor for the size.
--: FontChoice = { fonts = Optional(text_layout.Fonts), size_factor = Number }

-- list: from text.fonts; scale: the user's text scale. weighted(weight): the same fonts in a
-- weight other than 400 (100 to 900). Without it, looks can't use weights, because they would only be visible in a page.
-- lettered(letters): the fonts for "fixed" (monospace) or for the name of a family; nil if there are none.
-- chosen(letters): asked each time, since it can change while the person is used. letters: "fixed", or nil for other text
function M.new(default_fonts, text_scale, is_right_to_left, get_fonts_with_weight, find_fonts_of_family, get_font_choice)
	--: is(get_font_choice, Optional(Function({ Optional(String) }, { Optional(FontChoice) })))
	--: is(default_fonts, text_layout.Fonts)
	--: is(text_scale, Number)
	--: is(is_right_to_left, Boolean)
	--: is(get_fonts_with_weight, Optional(Function({ Number }, { text_layout.Fonts })))
	--: is(find_fonts_of_family, Optional(Function({ String }, { Optional(text_layout.Fonts) })))
	--: returns(elements.UserPreferences)
	-- Text is laid out again if it gets another style object.
	local styles = {} --: is(styles, Map(text_layout.Fonts, Map(Number, text_layout.TextStyle)))
	local function style_of(fonts, size)
		--: is(fonts, text_layout.Fonts); is(size, Number)
		--: returns(text_layout.TextStyle)
		local by = styles[fonts] or {} --: is(by, Map(Number, text_layout.TextStyle))
		local style = by[size] or { fonts = fonts, size = size * text_scale } --: is(style, text_layout.TextStyle)
		by[size] = style
		styles[fonts] = by
		return style
	end
	return { is_right_to_left = is_right_to_left, em_px = 16 * text_scale, has_font_weights = get_fonts_with_weight ~= nil, find_text_style_in_font = find_fonts_of_family and function(size, letters)
		--: is(size, Number)
		--: is(letters, String)
		local own = letters == "fixed" and get_font_choice and get_font_choice(letters) or nil
		local fonts = own and own.fonts or find_fonts_of_family(letters)
		return fonts and style_of(fonts, size * (own and own.size_factor or 1))
	end or nil, get_text_style = function(size, weight)
		local wanted, own = weight or 400, get_font_choice and get_font_choice(nil)
		local fonts = own and own.fonts or default_fonts
		if wanted ~= 400 then
			if not get_fonts_with_weight then error(("there are no fonts for text of weight %d"):format(wanted), 0) end
			fonts = get_fonts_with_weight(wanted)
		end
		return style_of(fonts, size * (own and own.size_factor or 1))
	end }
end

return M
