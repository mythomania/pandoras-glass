-- Draws the rounded corners and the border of a window without a title bar.
local elements = require("ui.elements")

local M = {}

-- Returns the color of the border or nil for none, and the corner radius in logical pixels for windows that draw their own corners. It's
-- called while the UI is described, so the window has to be updated after a change.
--: GetBorderFunction = Function({}, { Optional(Number), Number })
-- The state of a window without a title bar.
-- can_blur: the compositor can blur what is behind the window. draws_own_corners: the window doesn't touch anything, so its corners can be
-- round. has_no_desktop_border: the desktop doesn't draw a border around it.
--: UndecoratedWindowState = { can_blur = Boolean, draws_own_corners = Boolean, has_no_desktop_border = Boolean }
-- Receives the content of the window.
--: WrapInBorderFunction = Function({ elements.Element, UndecoratedWindowState }, { elements.Element })

local FULL_SIZE_LAYOUT = { measure_intrinsic_widths = function(children) return children.get_child(1):measure_intrinsic_widths() end, place_children = function(children, available_space)
	for i = 1, children.count do
		children.get_child(i):measure(available_space.width, available_space.height)
		children.get_child(i):set_position(0, 0)
	end
	return available_space.width, available_space.height or 0
end } --: is(FULL_SIZE_LAYOUT, elements.LayoutManager)

local function draw_border(display_list, width, height, args) display_list:round_rect(0, 0, width, height, args[2] or 0, 0, 1, args[1] or 0) end
--: is(draw_border, elements.DrawFunction)

function M.create_border_wrapper(get_border)
	--: is(get_border, GetBorderFunction)
	--: returns(WrapInBorderFunction)
	local function wrap_in_border(root, window_state)
		local border_color, corner_radius_px = get_border()
		if not window_state.draws_own_corners then corner_radius_px = 0 end
		local children = { root } --: is(children, List(elements.Element))
		if border_color and window_state.has_no_desktop_border then children[2] = { discriminator = "drawing", width = 0, height = 0, draw = draw_border, draw_arguments = { border_color, corner_radius_px } } end
		return { discriminator = "group", layout_manager = FULL_SIZE_LAYOUT, children = children, clip_border = corner_radius_px > 0 and { border_width_px = 0, corner_radius_px = corner_radius_px } or nil }
	end
	--: is(wrap_in_border, WrapInBorderFunction)
	return wrap_in_border
end

return M
