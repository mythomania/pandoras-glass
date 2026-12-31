-- Draws the rounded corners and the border of a window without a title bar.
--
--   edged(of) -> the `edge` of ui.window's options. of(): color: of the border, nil: none; round: the corner radius in logical pixels, if the window draws its own corners. Both are
--     read while drawing, so the window has to be redrawn after a change.
local elements = require("ui.elements")

local M = {}

--: GetBorderFunction = Function({}, { Optional(Number), Number })
--: WrapInBorderFunction = Function({ elements.Element, Boolean, Boolean }, { elements.Element })

local FULL_SIZE_LAYOUT = { measure_intrinsic_widths = function(children) return children.get_child(1):measure_intrinsic_widths() end, place_children = function(children, room)
	for i = 1, children.count do
		children.get_child(i):measure(room.width, room.height)
		children.get_child(i):set_position(0, 0)
	end
	return room.width, room.height or 0
end } --: is(FULL_SIZE_LAYOUT, elements.LayoutManager)

local function draw_border(list, w, h, args) list:round_rect(0, 0, w, h, args[2] or 0, 0, 1, args[1] or 0) end
--: is(draw_border, elements.DrawFunction)

function M.create_border_wrapper(get_border)
	--: is(get_border, GetBorderFunction)
	--: returns(WrapInBorderFunction)
	-- draws_own_corners: the window draws its own corners; has_no_desktop_border: the desktop draws no border around it.
	local function wrap_in_border(root, draws_own_corners, has_no_desktop_border)
		local border_color, corner_radius_px = get_border()
		if not draws_own_corners then corner_radius_px = 0 end
		local children = { root } --: is(children, List(elements.Element))
		if border_color and has_no_desktop_border then children[2] = { discriminator = "drawing", width = 0, height = 0, draw = draw_border, draw_arguments = { border_color, corner_radius_px } } end
		return { discriminator = "group", layout_manager = FULL_SIZE_LAYOUT, children = children, clip_border = corner_radius_px > 0 and { border_width_px = 0, corner_radius_px = corner_radius_px } or nil }
	end
	--: is(wrap_in_border, WrapInBorderFunction)
	return wrap_in_border
end

return M
