-- A row of buttons with text or icons, such as the most common actions of a window or the tools for editing. It doesn't know what they do.
local layout_functions = require("ui.layout_functions")
local behaviors = require("ui.behaviors")
local control_height = require("ui.control_height")
local controls = require("ui.control")
local elements = require("ui.elements")
local marking_menu = require("ui.marking_menu")
local icons = require("ui.icons")

local M = {}

local max = math.max

-- description: what the button does, if the label isn't sufficient. shortcut_text: the keys of the action. is_checked: whether it's the
-- current one of several, nil if it isn't one of several. icon_name: from ui.icons. is_button_disabled: it can't be used at the moment.
--: ButtonDescription = {
--:   description = Optional(String), is_destructive = Optional(Boolean), id = String, label = String, shortcut_text = Optional(String),
--:   is_checked = Optional(Boolean), icon_name = Optional(String), is_button_disabled = Optional(Boolean),
--: }
-- on_hint_changed(hint): the pointer is over a button with this hint, which includes the label if only the icon is visible. nil: it has
-- left the button.
-- max_width_px: nil for any width. on_visible_count_changed(count): called during layout if only this many buttons fit, so that the caller
-- can leave out the others.
-- button_content: what a button with an icon shows: "icon", which has the same width for any label, "label" or "icon_and_label". nil:
-- "icon". A button without an icon always shows its label.
--: SingleButtonOptions = {
--:   user_preferences = elements.UserPreferences, colors = marking_menu.ControlColors, on_button_pressed = Function({ String }, {}), on_hint_changed = Function({ Optional(String) }, {}),
--:   button_content = Optional(String),
--: }
--: is_data_type(SingleButtonOptions)
--: extends(SingleButtonOptions, marking_menu.ButtonAppearance)
--: ButtonRowOptions = {
--:   label = String, buttons = List(ButtonDescription), user_preferences = elements.UserPreferences, colors = marking_menu.ControlColors, on_button_pressed = Function({ String }, {}),
--:   on_hint_changed = Function({ Optional(String) }, {}), max_width_px = Optional(Number), on_visible_count_changed = Optional(Function({ Number }, {})),
--:   button_content = Optional(String),
--: }
--: is_data_type(ButtonRowOptions)
--: extends(ButtonRowOptions, SingleButtonOptions)

-- In logical pixels. ICON_PADDING_PX: the space beside an icon without text.
local FONT_SIZE_PX, HORIZONTAL_PADDING_PX, ICON_PADDING_PX = 14, 10, 5
local DISABLED_OPACITY = 0.4

-- args: the fill color, the line color, the corner radius, the fill color under the pointer, and the color of the focus.
local function draw_button_background(display_list, width, height, args, status)
	display_list:round_rect(0, 0, width, height, args[3] or 0, status.is_hovered and args[4] or args[1], 1, args[2])
	if status.is_focused and status.is_focused_by_keyboard then display_list:round_rect(2, 2, width - 4, height - 4, max(0, (args[3] or 0) - 2), nil, 1.5, args[5]) end
end
--: is(draw_button_background, elements.DrawFunction)

local TEXT_BUTTON_LAYOUT = { measure_intrinsic_widths = function(children)
	local _, width = children.get_child(2):measure_intrinsic_widths()
	return width + 2 * HORIZONTAL_PADDING_PX, width + 2 * HORIZONTAL_PADDING_PX
end, place_children = function(children)
	local text = children.get_child(2)
	local _, width = text:measure_intrinsic_widths()
	local _, text_height = text:measure(width, nil)
	local height, top = control_height.get_height_and_content_top(text_height)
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
-- Like ROW, but with a maximum width. Buttons that don't fit are cut off until the caller leaves them out.
local function create_limited_row_layout(max_width_px, on_visible_count_changed)
	--: is(max_width_px, Number); is(on_visible_count_changed, Function({ Number }, {}))
	--: returns(elements.LayoutManager)
	return { measure_intrinsic_widths = function(children)
		local narrow, width = ROW_LAYOUT.measure_intrinsic_widths(children)
		return math.min(max_width_px, narrow), math.min(max_width_px, width)
	end, place_children = function(children, available_space)
		local x, height, count = 0, 0, 0
		for i = 1, children.count do
			local child = children.get_child(i)
			local _, preferred_width = child:measure_intrinsic_widths()
			local width, child_height = child:measure(preferred_width, nil)
			child:set_position(x, 0)
			if x + width <= max_width_px then count, height = i, max(height, child_height) end
			x = x + width + GAP_PX
		end
		if count < children.count then on_visible_count_changed(count) end
		return math.min(max_width_px, available_space.width, x - GAP_PX), height
	end }
end

-- args: a color. Returns it with the opacity of what can't be used at the moment.
local function with_disabled_opacity(color)
	--: is(color, Number)
	--: returns(Number)
	local alpha = math.floor(color / 0x1000000)
	return math.floor(alpha * DISABLED_OPACITY + 0.5) * 0x1000000 + color % 0x1000000
end

function M.create_button(button, options)
	--: is(button, ButtonDescription); is(options, SingleButtonOptions)
	--: returns(elements.GroupElement)
	local colors, button_content = options.colors, options.button_content or "icon"
	local id, hint, is_checked = button.id, button.shortcut_text, button.is_checked
	local text_color, halo = colors.text_color, colors.text_halo
	if button.is_destructive then text_color, halo = colors.destructive_text_color, colors.destructive_text_halo end
	if button.is_button_disabled then text_color, halo = with_disabled_opacity(text_color), nil end
	local name = button.icon_name
	local icon = name and button_content ~= "label" and icons.create_icon_element(name, text_color, halo and halo.color or 0) or nil
	local is_alone = icon ~= nil and button_content == "icon"
	if is_alone then hint = button.label .. (hint and " · " .. hint or "") end
	if button.description then hint = (hint and hint .. "\n" or "") .. button.description end
	local control = behaviors.create_button_control({ name = button.label, is_disabled = button.is_button_disabled, press = function() options.on_button_pressed(id) end }) --: is(control, controls.ControlProperties)
	if not button.is_button_disabled then control.cursor_shape = "pointer" end
	if is_checked ~= nil then control.role, control.checked_state = "radio", is_checked and "true" or "false" end
	if hint then
		control.on_pointer_enter = function() options.on_hint_changed(hint) end
		control.on_pointer_leave = function() options.on_hint_changed(nil) end
	end
	local text = { discriminator = "text", text = button.label, style = options.user_preferences.get_text_style(FONT_SIZE_PX), color = text_color, text_halo = halo, is_single_line = true } --: is(text, elements.Element)
	local content = text --: is(content, elements.Element)
	if icon and is_alone then content = icon
	elseif icon then
		local icon_and_text = { icon, text } --: is(icon_and_text, List(elements.Element))
		content = { discriminator = "group", layout_manager = ICON_AND_TEXT_LAYOUT, children = icon_and_text }
	end
	return { discriminator = "group", key = id, control = control, layout_manager = is_alone and ICON_BUTTON_LAYOUT or TEXT_BUTTON_LAYOUT, children = {
		{ discriminator = "drawing", width = 0, height = 0, draw = draw_button_background, draw_arguments = { is_checked and colors.active_background_color or colors.background_color, is_checked and (colors.active_border_color or colors.text_color) or colors.border_color, colors.corner_radius_px, colors.active_background_color, colors.text_color }, background_corner_radius = colors.corner_radius_px },
		content } }
end

function M.create_button_row(options)
	--: is(options, ButtonRowOptions)
	--: returns(elements.Element)
	local children = {} --: is(children, List(elements.Element))
	for i, button in ipairs(options.buttons) do children[i] = M.create_button(button, options) end
	local max_width_px, on_visible_count_changed = options.max_width_px, options.on_visible_count_changed
	return { discriminator = "group", key = options.label, control = { role = "toolbar", name = options.label }, layout_manager = max_width_px and on_visible_count_changed and create_limited_row_layout(max_width_px, on_visible_count_changed) or ROW_LAYOUT, children = children }
end

return M
