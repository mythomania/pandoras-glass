-- A row of tabs, as the ARIA Authoring Practices have them: one of them is selected, a press selects another. It doesn't know what they show.
--
--   tab_strip.row(options) -> an element. Options: label, tabs, person, colors (ui.marking_menu's). show(index): that one was pressed. close(index): its close button, or the middle button on it. drag(index): it's dragged away
--     hovered: the index of the tab under the pointer, which alone has a close button besides the selected one; over(index): it's another one now, nil: none
--   Tab: label. is_shown: it's the selected one. is_unsaved: it has changes that aren't saved, marked with a dot before its label
local behaviors = require("ui.behaviors")
local controls = require("ui.control")
local control_height = require("ui.control_height")
local elements = require("ui.elements")
local marking_menu = require("ui.marking_menu")
local layout_functions = require("ui.layout_functions")

local M = {}

local max = math.max

--: Tab = { label = String, is_active = Boolean, is_unsaved = Boolean }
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

-- Logical pixels: the size of the letters and the space around them, the size of the close button, and the space between two tabs. LONGEST: bytes of a label that are shown.
local FONT_SIZE_PX, HORIZONTAL_PADDING_PX, CLOSE_BUTTON_SIZE_PX, GAP_PX, MAX_LABEL_BYTES = 14, 10, 16, 3, 40

-- args: the fill, the line, the roundness, the line under the pointer, the color of the focus. Only the selected tab has the other fill, so the pointer changes the line.
local function draw_tab_background(list, w, h, args, status)
	list:round_rect(0, 0, w, h, args[3] or 0, args[1], 1, status.is_hovered and args[4] or args[2])
	if status.is_focused and status.is_focused_by_keyboard then list:round_rect(2, 2, w - 4, h - 4, max(0, (args[3] or 0) - 2), nil, 1.5, args[5]) end
end
--: is(draw_tab_background, elements.DrawFunction)

-- args: the color of the cross, of its outline (0: none), the fill under the pointer, the roundness.
local function draw_close_button(list, w, h, args, status)
	if status.is_hovered then list:round_rect(0, 0, w, h, args[4] or 0, args[3]) end
	local x, y, color, outline = w / 2, h / 2, args[1] or 0, args[2] or 0
	local one, other = { x - 3.5, y - 3.5, x + 3.5, y + 3.5 }, { x + 3.5, y - 3.5, x - 3.5, y + 3.5 }
	if outline ~= 0 then
		list:stroke(one, 4, outline)
		list:stroke(other, 4, outline)
	end
	list:stroke(one, 1.5, color)
	list:stroke(other, 1.5, color)
end
--: is(draw_close_button, elements.DrawFunction)

-- The plate, the label, and the close button, for which there is room also while it isn't there, so that no tab moves under the pointer.
local TAB_LAYOUT = { measure_intrinsic_widths = function(children)
	local _, width = children.get_child(2):measure_intrinsic_widths()
	return width + 2 * HORIZONTAL_PADDING_PX + CLOSE_BUTTON_SIZE_PX, width + 2 * HORIZONTAL_PADDING_PX + CLOSE_BUTTON_SIZE_PX
end, place_children = function(children)
	local text = children.get_child(2)
	local _, width = text:measure_intrinsic_widths()
	local _, h = text:measure(width, nil)
	local height, top = control_height.get_height_and_content_top(h)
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
	-- Not within a character.
	return (label:sub(1, MAX_LABEL_BYTES):gsub("[\192-\255]?[\128-\191]*$", "")) .. "…"
end

function M.create_tab_strip(o)
	--: is(o, TabStripOptions)
	--: returns(elements.Element)
	local colors, children = o.colors, {} --: is(children, List(elements.Element))
	for i, tab in ipairs(o.tabs) do
		local name = (tab.is_unsaved and "• " or "") .. tab.label
		local is = behaviors.create_button_control({ name = name, press = function() o.on_tab_selected(i) end, should_preserve_focus = true }) --: is(is, controls.ControlProperties)
		is.role, is.is_selected, is.cursor_shape = "tab", tab.is_active, "pointer"
		is.on_pointer_enter = function() o.on_hovered_tab_changed(i) end
		is.on_pointer_leave = function() o.on_hovered_tab_changed(nil) end
		is.on_drag = function(dragged) if dragged.is_start then o.on_tab_dragged(i) end end
		is.on_pointer_input = function(p)
			if p.discriminator ~= "press" or p.button ~= "middle" then return false end
			o.on_tab_closed(i)
			return true
		end
		local parts = {
			{ discriminator = "drawing", width = 0, height = 0, draw = draw_tab_background, draw_arguments = { tab.is_active and colors.active_background_color or colors.background_color, tab.is_active and (colors.active_border_color or colors.text_color) or colors.border_color, colors.corner_radius_px, colors.active_border_color or colors.text_color, colors.text_color }, background_corner_radius = colors.corner_radius_px },
			{ discriminator = "text", text = (tab.is_unsaved and "• " or "") .. shorten_label(tab.label), style = o.user_preferences.get_text_style(FONT_SIZE_PX), color = tab.is_active and colors.text_color or colors.secondary_text_color, text_halo = colors.text_halo, is_single_line = true },
		} --: is(parts, List(elements.Element))
		if tab.is_active or o.hovered_tab_index == i then
			local closes = behaviors.create_button_control({ name = "Close tab", press = function() o.on_tab_closed(i) end, should_preserve_focus = true }) --: is(closes, controls.ControlProperties)
			closes.cursor_shape = "pointer"
			parts[3] = { discriminator = "drawing", key = "close", width = CLOSE_BUTTON_SIZE_PX, height = CLOSE_BUTTON_SIZE_PX, draw = draw_close_button, draw_arguments = { colors.text_color, colors.text_halo and colors.text_halo.color or 0, colors.active_background_color, colors.corner_radius_px }, control = closes }
		end
		children[i] = { discriminator = "group", key = "tab " .. i, control = is, layout_manager = TAB_LAYOUT, children = parts }
	end
	return { discriminator = "group", key = o.label, control = { role = "tablist", name = o.label }, layout_manager = ROW_LAYOUT, children = children }
end

return M
