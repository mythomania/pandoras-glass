-- A row of buttons with text or signs, such as the most used actions of a window, or the tools for editing it. It doesn't know what they do.
--
--   buttons.row(options) -> an element. Options: label, buttons, person, colors (ui.marking_menu's), run(id): one was pressed. over(hint): the pointer is over one with this hint (also its label, if only a sign is seen), or no longer over one (nil)
--     room: how wide the row can be (logical pixels), and fits(count): called while it's laid out if only the first `count` buttons have room, so that the caller can leave the others out; nil: any width
--     shows: what a button with a sign shows: "icon" (the sign alone, which is the same width whatever the label says), "label" or "icon_and_label"; nil: "icon". One without a sign shows its label
--   Button: id, label. hint: its keys, nil: none. about: what it does, if the label doesn't say it. is_on: whether it's the current one of several; nil: it isn't one of several. is_destructive: in the colors' `danger`
--     sign: one of ui.icons', for an action that everybody knows by it
local layout_functions = require("ui.layout_functions")
local behaviors = require("ui.behaviors")
local control_height = require("ui.control_height")
local controls = require("ui.control")
local elements = require("ui.elements")
local marking_menu = require("ui.marking_menu")
local icons = require("ui.icons")

local M = {}

local max = math.max

--: ButtonDescription = {
--:   description = Optional(String), is_destructive = Optional(Boolean), id = String, label = String, shortcut_text = Optional(String),
--:   is_checked = Optional(Boolean), icon_name = Optional(String),
--: }
--: ButtonRowOptions = {
--:   label = String, buttons = List(ButtonDescription), user_preferences = elements.UserPreferences, colors = marking_menu.ControlColors, on_button_pressed = Function({ String }, {}),
--:   on_hint_changed = Function({ Optional(String) }, {}), max_width_px = Optional(Number), on_visible_count_changed = Optional(Function({ Number }, {})),
--:   button_content = Optional(String),
--: }
--: extends(ButtonRowOptions, marking_menu.ButtonAppearance)

-- Logical pixels: the size of the letters, and the space beside them; the space beside a sign that stands alone.
local FONT_SIZE_PX, HORIZONTAL_PADDING_PX, ICON_PADDING_PX = 14, 10, 5

-- args: the fill, the line, the roundness, the fill under the pointer, the color of the focus.
local function draw_button_background(list, w, h, args, status)
	list:round_rect(0, 0, w, h, args[3] or 0, status.is_hovered and args[4] or args[1], 1, args[2])
	if status.is_focused and status.is_focused_by_keyboard then list:round_rect(2, 2, w - 4, h - 4, max(0, (args[3] or 0) - 2), nil, 1.5, args[5]) end
end
--: is(draw_button_background, elements.DrawFunction)

local TEXT_BUTTON_LAYOUT = { measure_intrinsic_widths = function(children)
	local _, width = children.get_child(2):measure_intrinsic_widths()
	return width + 2 * HORIZONTAL_PADDING_PX, width + 2 * HORIZONTAL_PADDING_PX
end, place_children = function(children)
	local text = children.get_child(2)
	local _, width = text:measure_intrinsic_widths()
	local _, h = text:measure(width, nil)
	local height, top = control_height.get_height_and_content_top(h)
	text:set_position(HORIZONTAL_PADDING_PX, top)
	children.get_child(1):measure(width + 2 * HORIZONTAL_PADDING_PX, height)
	children.get_child(1):set_position(0, 0)
	return width + 2 * HORIZONTAL_PADDING_PX, height
end } --: is(TEXT_BUTTON_LAYOUT, elements.LayoutManager)
local ICON_SIZE_PX = icons.ICON_SIZE_PX
local ICON_BUTTON_LAYOUT = { measure_intrinsic_widths = function() return ICON_SIZE_PX + 2 * ICON_PADDING_PX, ICON_SIZE_PX + 2 * ICON_PADDING_PX end, place_children = function(children)
	local width, height, top = ICON_SIZE_PX + 2 * ICON_PADDING_PX, control_height.get_height_and_content_top(ICON_SIZE_PX)
	children.get_child(2):measure(ICON_SIZE_PX, ICON_SIZE_PX)
	children.get_child(2):set_position(ICON_PADDING_PX, top)
	children.get_child(1):measure(width, height)
	children.get_child(1):set_position(0, 0)
	return width, height
end } --: is(ICON_BUTTON_LAYOUT, elements.LayoutManager)
local GAP_PX = 3
local ROW_LAYOUT, ICON_AND_TEXT_LAYOUT = layout_functions.create_row_layout(GAP_PX), layout_functions.create_row_layout(6)
-- As ROW, but no wider than this. What doesn't fit is only cut off until the caller has left it out.
local function create_limited_row_layout(room, fits)
	--: is(room, Number); is(fits, Function({ Number }, {}))
	--: returns(elements.LayoutManager)
	return { measure_intrinsic_widths = function(children)
		local narrow, width = ROW_LAYOUT.measure_intrinsic_widths(children)
		return math.min(room, narrow), math.min(room, width)
	end, place_children = function(children, within)
		local x, height, count = 0, 0, 0
		for i = 1, children.count do
			local child = children.get_child(i)
			local _, own = child:measure_intrinsic_widths()
			local w, h = child:measure(own, nil)
			child:set_position(x, 0)
			if x + w <= room then count, height = i, max(height, h) end
			x = x + w + GAP_PX
		end
		if count < children.count then fits(count) end
		return math.min(room, within.width, x - GAP_PX), height
	end }
end

function M.create_button_row(o)
	--: is(o, ButtonRowOptions)
	--: returns(elements.Element)
	local colors, children, shows = o.colors, {}, o.button_content or "icon" --: is(children, List(elements.Element))
	for i, button in ipairs(o.buttons) do
		local id, hint, is_on = button.id, button.shortcut_text, button.is_checked
		local ink, halo = colors.text_color, colors.text_halo
		if button.is_destructive then ink, halo = colors.destructive_text_color, colors.destructive_text_halo end
		local name = button.icon_name
		local sign = name and shows ~= "label" and icons.create_icon_element(name, ink, halo and halo.color or 0) or nil
		local is_alone = sign ~= nil and shows == "icon"
		if is_alone then hint = button.label .. (hint and " · " .. hint or "") end
		if button.description then hint = (hint and hint .. "\n" or "") .. button.description end
		local is = behaviors.create_button_control({ name = button.label, press = function() o.on_button_pressed(id) end }) --: is(is, controls.ControlProperties)
		is.cursor_shape = "pointer"
		if is_on ~= nil then is.role, is.checked_state = "radio", tostring(is_on) end
		if hint then
			is.on_pointer_enter = function() o.on_hint_changed(hint) end
			is.on_pointer_leave = function() o.on_hint_changed(nil) end
		end
		local text = { discriminator = "text", text = button.label, style = o.user_preferences.get_text_style(FONT_SIZE_PX), color = ink, text_halo = halo, is_single_line = true } --: is(text, elements.Element)
		local content = text --: is(content, elements.Element)
		if sign and is_alone then content = sign
		elseif sign then
			local both = { sign, text } --: is(both, List(elements.Element))
			content = { discriminator = "group", layout_manager = ICON_AND_TEXT_LAYOUT, children = both }
		end
		children[i] = { discriminator = "group", key = id, control = is, layout_manager = is_alone and ICON_BUTTON_LAYOUT or TEXT_BUTTON_LAYOUT, children = {
			{ discriminator = "drawing", width = 0, height = 0, draw = draw_button_background, draw_arguments = { is_on and colors.active_background_color or colors.background_color, is_on and (colors.active_border_color or colors.text_color) or colors.border_color, colors.corner_radius_px, colors.active_background_color, colors.text_color }, background_corner_radius = colors.corner_radius_px },
			content } }
	end
	local room, fits = o.max_width_px, o.on_visible_count_changed
	return { discriminator = "group", key = o.label, control = { role = "toolbar", name = o.label }, layout_manager = room and fits and create_limited_row_layout(room, fits) or ROW_LAYOUT, children = children }
end

return M
