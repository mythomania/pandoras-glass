-- A title bar with a close button, for windows whose compositor doesn't draw one. title_bar(person) -> for ui.window's option frame.
local arrange = require("ui.layout_functions")
local behaviors = require("ui.behaviors")
local elements = require("ui.elements")

local function plate(list, w, h) list:fill(0, 0, w, h, 0xffdfe3ea) end
--: is(plate, elements.DrawFunction)

local function cross(list, w, h, _, status)
	if status.is_hovered then list:fill(0, 0, w, h, 0xffc3c9d4) end
	local x, y = w / 2, h / 2
	list:stroke({ x - 5, y - 5, x + 5, y + 5 }, 1.5, 0xff20242b)
	list:stroke({ x - 5, y + 5, x + 5, y - 5 }, 1.5, 0xff20242b)
end
--: is(cross, elements.DrawFunction)

local FRAME, BAR, ON = arrange.create_column_layout(0, { 0, 1 }), arrange.create_row_layout(0, { 1 }), arrange.create_padded_layout(0, 0)

return function(person)
	--: is(person, elements.UserPreferences)
	local style = person.get_text_style(13)
	local function frame(program, close, title)
		--: is(program, elements.Element); is(close, Function({}, {})); is(title, String)
		--: returns(elements.Element)
		return { discriminator = "group", layout_manager = FRAME, children = {
			{ discriminator = "group", layout_manager = ON, control = { role = "title bar", name = title }, children = {
				{ discriminator = "drawing", width = 0, height = 0, draw = plate, draw_arguments = {} },
				{ discriminator = "group", layout_manager = BAR, children = {
					{ discriminator = "text", text = "   " .. title, style = style, color = 0xff20242b },
					{ discriminator = "drawing", key = "close window", draw = cross, draw_arguments = {}, width = 42, height = 34,
						control = behaviors.create_button_control({ name = "Close", press = close, should_preserve_focus = true }) },
				} },
			} },
			program,
		} }
	end
	return frame
end
