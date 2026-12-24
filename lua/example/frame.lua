-- A title bar with a cross, for windows whose compositor draws none. frame(person, title) -> for ui.window's option frame.
local arrange = require("ui.arrange")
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

local FRAME, BAR, ON = arrange.column(0, { 0, 1 }), arrange.row(0, { 1 }), arrange.behind(0, 0)

return function(person, title)
	--: is(person, elements.Person)
	--: is(title, String)
	local style = person.style(13)
	local function frame(program, close)
		return { kind = "group", arrange = FRAME, children = {
			{ kind = "group", arrange = ON, is = { role = "title bar", name = title }, children = {
				{ kind = "drawing", w = 0, h = 0, draw = plate, args = {} },
				{ kind = "group", arrange = BAR, children = {
					{ kind = "text", text = "   " .. title, style = style, color = 0xff20242b },
					{ kind = "drawing", key = "close window", draw = cross, args = {}, w = 42, h = 34,
						is = behaviors.button({ name = "Close", press = close, stays = true }) },
				} },
			} },
			program,
		} }
	end
	--: is_function(frame, { elements.Element, Function({}, {}) }, { elements.Element })
	return frame
end
