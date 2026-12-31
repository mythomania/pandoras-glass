-- Draws the rounded corners and the border of a window without a title bar.
--
--   edged(of) -> the `edge` of ui.window's options. of(): color: of the border, nil: none; round: the corner radius in logical pixels, if the window draws its own corners. Both are
--     read while drawing, so the window has to be redrawn after a change.
local elements = require("ui.elements")

--: Of = Function({}, { Optional(Number), Number })

local OVER = { measure_intrinsic_widths = function(children) return children.get_child(1):measure_intrinsic_widths() end, place_children = function(children, room)
	for i = 1, children.count do
		children.get_child(i):measure(room.width, room.height)
		children.get_child(i):set_position(0, 0)
	end
	return room.width, room.height or 0
end } --: is(OVER, elements.LayoutManager)

local function line(list, w, h, args) list:round_rect(0, 0, w, h, args[2] or 0, 0, 1, args[1] or 0) end
--: is(line, elements.DrawFunction)

return function(of)
	--: is(of, Of)
	-- is_free: the window draws its own corners; has_none: the desktop draws no border around it.
	local function frame(root, is_free, has_none)
		--: is(root, elements.Element); is(is_free, Boolean); is(has_none, Boolean)
		--: returns(elements.Element)
		local color, round = of()
		if not is_free then round = 0 end
		local children = { root } --: is(children, List(elements.Element))
		if color and has_none then children[2] = { discriminator = "drawing", width = 0, height = 0, draw = line, draw_arguments = { color, round } } end
		return { discriminator = "group", layout_manager = OVER, children = children, clip_border = round > 0 and { border_width_px = 0, corner_radius_px = round } or nil }
	end
	return frame
end
