-- What a window without a title bar shows, with the corners and the line around it that keep it apart from what is behind it.
--
--   edged(of) -> the `edge` of ui.window's options. of(): color: of the line, nil: there is none; round: how round the corners are, in logical pixels, where they are the window's own. Both are
--     asked for while it's drawn, so who changed them tells it.
local elements = require("ui.elements")

--: Of = Function({}, { Optional(Number), Number })

local OVER = { widths = function(children) return children.at(1):widths() end, place = function(children, room)
	for i = 1, children.count do
		children.at(i):measure(room.w, room.h)
		children.at(i):put(0, 0)
	end
	return room.w, room.h or 0
end } --: is(OVER, elements.Arrange)

local function line(list, w, h, args) list:round_rect(0, 0, w, h, args[2] or 0, 0, 1, args[1] or 0) end
--: is(line, elements.Draw)

return function(of)
	--: is(of, Of)
	-- is_free: the corners are its own; has_none: the desktop draws nothing around it.
	local function frame(root, is_free, has_none)
		--: is(root, elements.Element); is(is_free, Boolean); is(has_none, Boolean)
		local color, round = of()
		if not is_free then round = 0 end
		local children = { root } --: is(children, List(elements.Element))
		if color and has_none then children[2] = { kind = "drawing", w = 0, h = 0, draw = line, args = { color, round } } end
		return { kind = "group", arrange = OVER, children = children, clip = round > 0 and { border = 0, round = round } or nil }
	end
	--: is_function(frame, { elements.Element, Boolean, Boolean }, { elements.Element })
	return frame
end
