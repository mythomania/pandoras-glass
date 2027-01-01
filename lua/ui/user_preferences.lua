-- Creates UserPreferences (ui.elements).
local elements = require("ui.elements")
local fonts = require("text.fonts")
local text_layout = require("text.layout")

local M = {}

-- The user's choice for a kind of text. fonts: nil for the default. size_factor: scales the text.
--: ScaledFonts = { fonts = Optional(text_layout.LayoutFonts), size_factor = Number }

-- text_scale: the text scale of the user.
-- get_fonts_with_weight(weight): returns the default fonts in a weight from 100 to 900 other than 400. Without this function, style sheets
-- can't use weights, because these would only be visible in pages.
-- find_fonts_of_family(family): returns the fonts for "fixed" (monospace) or for a family name, or nil.
-- get_font_choice(family): called each time, because the choice can change. family: "fixed", or nil for other text.
function M.new(default_fonts, text_scale, is_right_to_left, get_fonts_with_weight, find_fonts_of_family, get_font_choice)
	--: is(get_font_choice, Optional(Function({ Optional(String) }, { Optional(ScaledFonts) })))
	--: is(default_fonts, text_layout.LayoutFonts)
	--: is(text_scale, Number)
	--: is(is_right_to_left, Boolean)
	--: is(get_fonts_with_weight, Optional(Function({ Number }, { text_layout.LayoutFonts })))
	--: is(find_fonts_of_family, Optional(Function({ String }, { Optional(text_layout.LayoutFonts) })))
	--: returns(elements.UserPreferences)
	-- A text is laid out again if it gets a different style object, so return the same one for the same style.
	local styles = {} --: is(styles, Map(text_layout.LayoutFonts, Map(Number, text_layout.TextStyle)))
	local function get_style(fonts, size)
		--: is(fonts, text_layout.LayoutFonts); is(size, Number)
		--: returns(text_layout.TextStyle)
		local styles_by_size = styles[fonts] or {} --: is(styles_by_size, Map(Number, text_layout.TextStyle))
		local style = styles_by_size[size] or { fonts = fonts, size = size * text_scale } --: is(style, text_layout.TextStyle)
		styles_by_size[size] = style
		styles[fonts] = styles_by_size
		return style
	end
	return { is_right_to_left = is_right_to_left, em_px = 16 * text_scale, has_font_weights = get_fonts_with_weight ~= nil, find_text_style_in_font = find_fonts_of_family and function(size, font_family)
		--: is(size, Number)
		--: is(font_family, String)
		local font_choice = font_family == "fixed" and get_font_choice and get_font_choice(font_family) or nil
		local fonts = font_choice and font_choice.fonts or find_fonts_of_family(font_family)
		return fonts and get_style(fonts, size * (font_choice and font_choice.size_factor or 1))
	end or nil, get_text_style = function(size, weight)
		local wanted, font_choice = weight or 400, get_font_choice and get_font_choice(nil)
		local fonts = font_choice and font_choice.fonts or default_fonts
		if wanted ~= 400 then
			if not get_fonts_with_weight then error(("there are no fonts for text of weight %d"):format(wanted), 0) end
			fonts = get_fonts_with_weight(wanted)
		end
		return get_style(fonts, size * (font_choice and font_choice.size_factor or 1))
	end }
end

return M
