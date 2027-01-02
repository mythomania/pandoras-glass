-- A row of tabs, as in the ARIA Authoring Practices. It doesn't know what the tabs contain.
local behaviors = require("ui.behaviors")
local controls = require("ui.control")
local control_height = require("ui.control_height")
local elements = require("ui.elements")
local marking_menu = require("ui.marking_menu")
local layout_functions = require("ui.layout_functions")

local M = {}

local max = math.max

-- is_unsaved: there are unsaved changes, which is shown as a dot before the label.
--: Tab = { label = String, is_active = Boolean, is_unsaved = Boolean }
-- Tabs are identified by their index. on_tab_closed: called for the close button, and for the middle button on a tab. on_tab_dragged: the
-- user has started to drag the tab away.
-- hovered_tab_index: the tab under the pointer. Only this one and the active one have a close button. on_hovered_tab_changed: receives nil
-- if the pointer has left the tabs.
--: TabStripOptions = {
--:   label = String,
--:   tabs = List(Tab),
--:   user_preferences = elements.UserPreferences,
--:   colors = marking_menu.ControlColors,
--:   on_tab_selected = Function({ Number }, {}),
--:   on_tab_closed = Function({ Number }, {}),
--:   on_tab_dragged = Function({ Number }, {}),
--:   hovered_tab_index = Optional(Number),
--:   on_hovered_tab_changed = Function({ Optional(Number) }, {}),
--: }
--: is_data_type(TabStripOptions)

-- In logical pixels, except for MAX_LABEL_BYTES, the maximum length of a label.
local FONT_SIZE_PX, HORIZONTAL_PADDING_PX, CLOSE_BUTTON_SIZE_PX, GAP_PX, MAX_LABEL_BYTES = 14, 10, 16, 3, 40

-- args: the fill color, the line color, the corner radius, the line color under the pointer, and the color of the focus. Only the active
-- tab has another fill color, so the pointer changes the line.
local function draw_tab_background(display_list, width, height, args, status)
	display_list:round_rect(0, 0, width, height, args[3] or 0, args[1], 1, status.is_hovered and args[4] or args[2])
	if status.is_focused and status.is_focused_by_keyboard then display_list:round_rect(2, 2, width - 4, height - 4, max(0, (args[3] or 0) - 2), nil, 1.5, args[5]) end
end
--: is(draw_tab_background, elements.DrawFunction)

-- args: the color of the cross, that of its outline or 0, the fill color under the pointer, and the corner radius.
local function draw_close_button(display_list, width, height, args, status)
	if status.is_hovered then display_list:round_rect(0, 0, width, height, args[4] or 0, args[3]) end
	local x, y, color, outline = width / 2, height / 2, args[1] or 0, args[2] or 0
	local falling_line, rising_line = { x - 3.5, y - 3.5, x + 3.5, y + 3.5 }, { x + 3.5, y - 3.5, x - 3.5, y + 3.5 }
	if outline ~= 0 then
		display_list:stroke(falling_line, 4, outline)
		display_list:stroke(rising_line, 4, outline)
	end
	display_list:stroke(falling_line, 1.5, color)
	display_list:stroke(rising_line, 1.5, color)
end
--: is(draw_close_button, elements.DrawFunction)

-- Places the background, the label and the close button. The space for the button is reserved even if there is none, so that no tab moves
-- under the pointer.
local TAB_LAYOUT = { measure_intrinsic_widths = function(children)
	local _, width = children.get_child(2):measure_intrinsic_widths()
	return width + 2 * HORIZONTAL_PADDING_PX + CLOSE_BUTTON_SIZE_PX, width + 2 * HORIZONTAL_PADDING_PX + CLOSE_BUTTON_SIZE_PX
end, place_children = function(children)
	local text = children.get_child(2)
	local _, width = text:measure_intrinsic_widths()
	local _, text_height = text:measure(width, nil)
	local height, top = control_height.get_height_and_content_top(text_height)
	text:set_position(HORIZONTAL_PADDING_PX, top)
	if children.count > 2 then
		children.get_child(3):measure(CLOSE_BUTTON_SIZE_PX, CLOSE_BUTTON_SIZE_PX)
		children.get_child(3):set_position(HORIZONTAL_PADDING_PX + width + HORIZONTAL_PADDING_PX / 2, (height - CLOSE_BUTTON_SIZE_PX) / 2)
	end
	children.get_child(1):measure(width + 2 * HORIZONTAL_PADDING_PX + CLOSE_BUTTON_SIZE_PX, height)
	children.get_child(1):set_position(0, 0)
	return width + 2 * HORIZONTAL_PADDING_PX + CLOSE_BUTTON_SIZE_PX, height
end } --: is(TAB_LAYOUT, elements.LayoutManager)
local ROW_LAYOUT = layout_functions.create_row_layout(GAP_PX)

local function shorten_label(label)
	--: is(label, String)
	--: returns(String)
	if #label <= MAX_LABEL_BYTES then return label end
	-- Don't cut a character in half.
	return (label:sub(1, MAX_LABEL_BYTES):gsub("[\192-\255]?[\128-\191]*$", "")) .. "…"
end

function M.create_tab_strip(options)
	--: is(options, TabStripOptions)
	--: returns(elements.Element)
	local colors, children = options.colors, {} --: is(children, List(elements.Element))
	for i, tab in ipairs(options.tabs) do
		local name = (tab.is_unsaved and "• " or "") .. tab.label
		local control = behaviors.create_button_control({ name = name, press = function() options.on_tab_selected(i) end, should_preserve_focus = true }) --: is(control, controls.ControlProperties)
		control.role, control.is_selected, control.cursor_shape = "tab", tab.is_active, "pointer"
		control.on_pointer_enter = function() options.on_hovered_tab_changed(i) end
		control.on_pointer_leave = function() options.on_hovered_tab_changed(nil) end
		control.on_drag = function(dragged) if dragged.is_start then options.on_tab_dragged(i) end end
		control.on_pointer_input = function(pointer_input)
			if pointer_input.discriminator ~= "press" or pointer_input.button ~= "middle" then return false end
			options.on_tab_closed(i)
			return true
		end
		local parts = {
			{ discriminator = "drawing", width = 0, height = 0, draw = draw_tab_background, draw_arguments = { tab.is_active and colors.active_background_color or colors.background_color, tab.is_active and (colors.active_border_color or colors.text_color) or colors.border_color, colors.corner_radius_px, colors.active_border_color or colors.text_color, colors.text_color }, background_corner_radius = colors.corner_radius_px },
			{ discriminator = "text", text = (tab.is_unsaved and "• " or "") .. shorten_label(tab.label), style = options.user_preferences.get_text_style(FONT_SIZE_PX), color = tab.is_active and colors.text_color or colors.secondary_text_color, text_halo = colors.text_halo, is_single_line = true },
		} --: is(parts, List(elements.Element))
		if tab.is_active or options.hovered_tab_index == i then
			local closes = behaviors.create_button_control({ name = "Close tab", press = function() options.on_tab_closed(i) end, should_preserve_focus = true }) --: is(closes, controls.ControlProperties)
			closes.cursor_shape = "pointer"
			parts[3] = { discriminator = "drawing", key = "close", width = CLOSE_BUTTON_SIZE_PX, height = CLOSE_BUTTON_SIZE_PX, draw = draw_close_button, draw_arguments = { colors.text_color, colors.text_halo and colors.text_halo.color or 0, colors.active_background_color, colors.corner_radius_px }, control = closes }
		end
		children[i] = { discriminator = "group", key = "tab " .. i, control = control, layout_manager = TAB_LAYOUT, children = parts }
	end
	return { discriminator = "group", key = options.label, control = { role = "tablist", name = options.label }, layout_manager = ROW_LAYOUT, children = children }
end

return M
