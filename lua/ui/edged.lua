-- A line around what a window without a title bar shows, for what would run into another of the same color behind it.
--
--   edged(color) -> the `line` of ui.window's options
local elements = require("ui.elements")

local OVER = { widths = function(children) return children.at(1):widths() end, place = function(children, room)
	for i = 1, 2 do
		children.at(i):measure(room.w, room.h)
		children.at(i):put(0, 0)
	end
	return room.w, room.h or 0
end } --: is(OVER, elements.Arrange)

local function line(list, w, h, args)
	local color = args[1] or 0
	list:fill(0, 0, w, 1, color)
	list:fill(0, h - 1, w, 1, color)
	list:fill(0, 1, 1, h - 2, color)
	list:fill(w - 1, 1, 1, h - 2, color)
end
--: is(line, elements.Draw)

return function(color)
	--: is(color, Number)
	local function frame(root)
		--: is(root, elements.Element)
		local children = { root, { kind = "drawing", w = 0, h = 0, draw = line, args = { color } } } --: is(children, List(elements.Element))
		return { kind = "group", arrange = OVER, children = children }
	end
	--: is_function(frame, { elements.Element }, { elements.Element })
	return frame
end
