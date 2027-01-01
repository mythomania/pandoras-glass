local layout_functions = require("ui.layout_functions")
local behaviors = require("ui.behaviors")
local elements = require("ui.elements")

local M = {}

--: WrapInTitleBarFunction = Function({ elements.Element, Function({}, {}), String }, { elements.Element })

local function draw_bar_background(display_list, width, height) display_list:fill(0, 0, width, height, 0xffdfe3ea) end
--: is(draw_bar_background, elements.DrawFunction)

local function draw_close_button(display_list, width, height, _, status)
	if status.is_hovered then display_list:fill(0, 0, width, height, 0xffc3c9d4) end
	local x, y = width / 2, height / 2
	display_list:stroke({ x - 5, y - 5, x + 5, y + 5 }, 1.5, 0xff20242b)
	display_list:stroke({ x - 5, y + 5, x + 5, y - 5 }, 1.5, 0xff20242b)
end
--: is(draw_close_button, elements.DrawFunction)

local WINDOW_LAYOUT, BAR_LAYOUT, BACKGROUND_LAYOUT = layout_functions.create_column_layout(0, { 0, 1 }), layout_functions.create_row_layout(0, { 1 }), layout_functions.create_padded_layout(0, 0)

-- Returns a function that adds a title bar with a close button to the content of a window, for compositors that don't draw one. It receives
-- the content, a function that closes the window, and the title.
function M.create_title_bar_wrapper(user_preferences)
	--: is(user_preferences, elements.UserPreferences)
	--: returns(WrapInTitleBarFunction)
	local style = user_preferences.get_text_style(13)
	local function wrap_in_title_bar(content, close, title)
		return { discriminator = "group", layout_manager = WINDOW_LAYOUT, children = {
			{ discriminator = "group", layout_manager = BACKGROUND_LAYOUT, control = { role = "title bar", name = title }, children = {
				{ discriminator = "drawing", width = 0, height = 0, draw = draw_bar_background, draw_arguments = {} },
				{ discriminator = "group", layout_manager = BAR_LAYOUT, children = {
					{ discriminator = "text", text = "   " .. title, style = style, color = 0xff20242b },
					{ discriminator = "drawing", key = "close window", draw = draw_close_button, draw_arguments = {}, width = 42, height = 34,
						control = behaviors.create_button_control({ name = "Close", press = close, should_preserve_focus = true }) },
				} },
			} },
			content,
		} }
	end
	--: is(wrap_in_title_bar, WrapInTitleBarFunction)
	return wrap_in_title_bar
end

return M
