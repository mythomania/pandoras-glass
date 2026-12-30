-- A title bar with a close button, for windows whose compositor doesn't draw one. title_bar(person) -> for ui.window's option frame.
local arrange = require("ui.layout_functions")
local behaviors = require("ui.behaviors")
local elements = require("ui.elements")

local function plate(list, w, h) list:fill(0, 0, w, h, 0xffdfe3ea) end
--: is(plate, elements.Draw)

local function cross(list, w, h, _, status)
	if status.hovered then list:fill(0, 0, w, h, 0xffc3c9d4) end
	local x, y = w / 2, h / 2
	list:stroke({ x - 5, y - 5, x + 5, y + 5 }, 1.5, 0xff20242b)
	list:stroke({ x - 5, y + 5, x + 5, y - 5 }, 1.5, 0xff20242b)
end
--: is(cross, elements.Draw)

local FRAME, BAR, ON = arrange.column(0, { 0, 1 }), arrange.row(0, { 1 }), arrange.padded_with_background(0, 0)

return function(person)
	--: is(person, elements.Person)
	local style = person.style(13)
	local function frame(program, close, title)
		--: is(program, elements.Element); is(close, Function({}, {})); is(title, String)
		--: returns(elements.Element)
		return { discriminator = "group", arrange = FRAME, children = {
			{ discriminator = "group", arrange = ON, is = { role = "title bar", name = title }, children = {
				{ discriminator = "drawing", w = 0, h = 0, draw = plate, args = {} },
				{ discriminator = "group", arrange = BAR, children = {
					{ discriminator = "text", text = "   " .. title, style = style, color = 0xff20242b },
					{ discriminator = "drawing", key = "close window", draw = cross, args = {}, w = 42, h = 34,
						is = behaviors.button({ name = "Close", press = close, stays = true }) },
				} },
			} },
			program,
		} }
	end
	return frame
end
