-- A chooser (ui.chooser) for a color: from a palette, any other color, or a color from the screen.
local choosers = require("ui.chooser")
local style_sheets = require("ui.style_sheets")

local M = {}

--: NamedColor = { label = String, color = Number }
-- Receives the color that the dialog shows at the moment, or nil if the user has canceled.
--: ColorPreviewCallback = Function({ Optional(Number) }, {})
-- Opens the color dialog of the system with the current color, the callback for previews, and the one for the result.
--: ColorDialog = Function({ Number, ColorPreviewCallback, Function({ Number }, {}) }, {})
--: ScreenColorPicker = Function({ Function({ Number }, {}) }, {})
-- get_color: returns the color as 0xAARRGGBB, 0 for none, or nil if one of the other choices is set. set_color: called with the color that
-- the user has chosen.
-- list_other_choices: returns the choices before the colors, such as "None".
--: ColorChooserOptions = { id = String, label = String, get_color = Function({}, { Optional(Number) }), set_color = Function({ Number }, {}), list_other_choices = Function({}, { List(choosers.ChooserChoice) }), select_other_choice = Function({ String }, {}), palette = List(NamedColor),
--:   prompt_for_text = Function({ String, String, Function({ Optional(String) }, {}), Function({ String }, {}) }, {}), open_color_dialog = Optional(ColorDialog), pick_screen_color = Optional(ScreenColorPicker), preview_color = Optional(ColorPreviewCallback), show_message = Function({ String }, {}) }
--: is_data_type(ColorChooserOptions)

function M.create_color_chooser(options)
	--: is(options, ColorChooserOptions)
	--: returns(choosers.Chooser)
	local function trying(color)
		--: is(color, Optional(Number))
		local tries = options.preview_color
		if tries then tries(color) end
	end
	--: is(trying, ColorPreviewCallback)
	return { id = options.id, label = options.label, get_color = function() return options.get_color() or 0 end, get_value_text = function() return nil end, is_always_visible = function() return false end, list_groups = function()
		local other_choices, current_color = options.list_other_choices(), options.get_color()
		local is_known = current_color == nil or current_color == 0
		for _, named_color in ipairs(options.palette) do
			other_choices[#other_choices + 1] = { id = style_sheets.format_hex_color(named_color.color), label = named_color.label, sample_color = named_color.color, is_checked = named_color.color == current_color }
			is_known = is_known or named_color.color == current_color
		end
		if current_color and not is_known then other_choices[#other_choices + 1] = { id = style_sheets.format_hex_color(current_color), label = style_sheets.format_hex_color(current_color), sample_color = current_color, is_checked = true } end
		local actions = { { id = "other", label = "Other…", is_checked = false } } --: is(actions, List(choosers.ChooserChoice))
		if options.pick_screen_color then actions[2] = { id = "pick", label = "Pick from screen", is_checked = false } end
		return { { label = "", discriminator = "one", choices = other_choices }, { label = "", discriminator = "do", choices = actions } }
	end, select_choice = function(choice_id)
		for _, named_color in ipairs(options.palette) do if style_sheets.format_hex_color(named_color.color) == choice_id then return options.set_color(named_color.color) end end
		local pick_color, open_color_dialog, current_color = options.pick_screen_color, options.open_color_dialog, options.get_color()
		if choice_id == "pick" and pick_color then return pick_color(options.set_color) end
		if choice_id ~= "other" then
			-- The current color, if the palette doesn't contain it.
			if style_sheets.parse_hex_color(choice_id) then return end
			return options.select_other_choice(choice_id)
		end
		local initial_color = current_color and current_color ~= 0 and current_color or 0xffffffff
		if open_color_dialog then return open_color_dialog(initial_color, trying, options.set_color) end
		options.prompt_for_text(options.label .. ", such as #e5484d or #e5484d80", style_sheets.format_hex_color(initial_color), function(text) trying(text and style_sheets.parse_hex_color(text) or nil) end, function(text)
			local color = style_sheets.parse_hex_color(text)
			if color then return options.set_color(color) end
			trying(nil)
			options.show_message("“" .. text .. "” isn't a color.")
		end)
	end }
end

return M
