-- A compact control for settings with a few choices each, such as the order and the filter of a list: a button that shows the current
-- value, and a panel with the choices. It doesn't know what the settings mean. A viewer defines them, and the presentation decides where
-- they are displayed.
local layout_functions = require("ui.layout_functions")
local scroll_bars = require("ui.bar")
local behaviors = require("ui.behaviors")
local control_height = require("ui.control_height")
local controls = require("ui.control")
local display_lists = require("draw.display_list")
local elements = require("ui.elements")
local single_element_views = require("ui.single_element_view")
local text_fields = require("ui.text_field")
local marking_menu = require("ui.marking_menu")
local icons = require("ui.icons")
local text_field_renderer = require("ui.text_field_renderer")

local M = {}

local floor, max, min = math.floor, math.max, math.min

-- sample_color: displayed beside the label. icon_name: from ui.icons, displayed before the label in a "do" group, and alone on a segment.
-- shortcut_text: displayed with the label while the pointer is over the segment.
--: ChooserChoice = {
--:   is_destructive = Optional(Boolean), sample_color = Optional(Number), id = String, label = String, secondary_text = Optional(String),
--:   is_checked = Boolean, icon_name = Optional(String), shortcut_text = Optional(String),
--: }
-- discriminator: "one": exactly one choice is set. "any": any number of choices is set. "do": the choices are actions.
-- is_segmented: for a "one" group whose choices should always be visible. Instead of the button, there are joined segments with the icons
-- of the choices, followed by a segment that opens the panel. With more than MAX_SEGMENT_COUNT choices, with a choice without an icon,
-- without enough space, or if ChooserOptions.button_content isn't "icon", the button is displayed as usual.
-- Groups with a label are beside each other, and the others below them. Groups without choices aren't displayed.
--: ChoiceGroup = { label = String, discriminator = OneOf("one", "any", "do"), choices = List(ChooserChoice), is_segmented = Optional(Boolean) }
-- label: that of the action, such as "Sort". get_value_text: returns the current value, such as "Size ↓" or "12 of 340 · images", or nil.
-- is_always_visible: returns whether the button is visible even if the pointer is elsewhere, because the content would be misleading
-- otherwise, for example if files are hidden.
-- clear_value: nil if the setting can't be cleared at the moment. get_color: returns a color that is displayed instead of the icon, or 0.
-- is_icon_only: the button only shows the icon if there is one.
-- text_field: a text that is a part of the setting. list_completions: returns completions for the text, which are listed below the field
-- and reached with Down, like the list of a combobox in ARIA. accept_completion(id): must put the completion into the text and move the
-- focus back to the field. The panel stays open.
-- select_choice(id): called when a choice was pressed.
--: Chooser = {
--:   get_color = Optional(Function({}, { Number })), id = String, label = String, get_value_text = Function({}, { Optional(String) }),
--:   is_always_visible = Function({}, { Boolean }), clear_value = Optional(Function({}, {})), is_icon_only = Optional(Boolean), text_field = Optional(text_fields.Field),
--:   list_completions = Optional(Function({}, { List(ChooserChoice) })), accept_completion = Optional(Function({ String }, {})),
--:   list_groups = Function({}, { List(ChoiceGroup) }), select_choice = Function({ String }, {}),
--: }
--: is_data_type(Chooser)
--: MaxPanelSize = { width = Number, height = Number }
-- toggle_panel: called when the button or a choice of a "do" group was pressed. icon_name: from ui.icons, displayed before the text of the
-- button. button_content: what a button with an icon shows, as in ui.buttons.
-- on_hint_changed(label): the pointer is over something that only shows an icon. nil: it has left it.
-- max_panel_size: in logical pixels. Labeled groups that don't fit beside each other are placed below, and a higher panel scrolls. It
-- requires scroll_bar_state, which the caller keeps while the panel is open. If one of them is nil, the panel is as large as its content.
--: ChooserOptions = {
--:   user_preferences = elements.UserPreferences, colors = marking_menu.ControlColors, is_panel_open = Boolean, toggle_panel = Function({}, {}), icon_name = Optional(String),
--:   button_content = Optional(String), on_hint_changed = Optional(Function({ Optional(String) }, {})), max_button_width_px = Optional(Number),
--:   max_panel_size = Optional(MaxPanelSize), scroll_bar_state = Optional(scroll_bars.ScrollBarState),
--: }
--: is_data_type(ChooserOptions)
--: extends(ChooserOptions, marking_menu.ButtonAppearance)

-- In logical pixels.
local FONT_SIZE_PX, HORIZONTAL_PADDING_PX, ICON_SIZE_PX = 14, 10, icons.ICON_SIZE_PX
-- MAX_SEGMENT_COUNT: a group with more choices isn't displayed as segments. SEGMENT_PADDING_PX, OPENER_PADDING_PX: the space beside the
-- icon of a segment, and beside that of the segment that opens the panel.
local MAX_SEGMENT_COUNT, SEGMENT_PADDING_PX, OPENER_PADDING_PX = icons.MAX_SEGMENT_COUNT, 5, 2

local function draw_button_background(display_list, width, height, args, status)
	display_list:round_rect(0, 0, width, height, args[3] or 0, status.is_hovered and args[4] or args[1], 1, args[2])
	if status.is_focused and status.is_focused_by_keyboard then display_list:round_rect(2, 2, width - 4, height - 4, max(0, (args[3] or 0) - 2), nil, 1.5, args[5]) end
end
--: is(draw_button_background, elements.DrawFunction)
local function draw_panel_background(display_list, width, height, args) display_list:round_rect(0, 0, width, height, args[3] or 0, args[1], 1, args[2]) end
--: is(draw_panel_background, elements.DrawFunction)
local function draw_row_background(display_list, width, height, args, status)
	if status.is_hovered then display_list:round_rect(0, 0, width, height, args[1] or 0, args[2]) end
	if status.is_focused and status.is_focused_by_keyboard then display_list:round_rect(1, 1, width - 2, height - 2, args[1] or 0, nil, 1.5, args[3]) end
end
--: is(draw_row_background, elements.DrawFunction)
local function draw_separator(display_list, width, height, args) display_list:fill(0, floor(height / 2), width, 1, args[1] or 0) end
--: is(draw_separator, elements.DrawFunction)

-- Marks the current choice of a "one" group. args: the color, and that of the outline or 0.
local function draw_dot(display_list, width, height, args)
	if (args[2] or 0) ~= 0 then display_list:round_rect(width / 2 - 4.5, height / 2 - 4.5, 9, 9, 4.5, args[2]) end
	display_list:round_rect(width / 2 - 3, height / 2 - 3, 6, 6, 3, args[1])
end
--: is(draw_dot, elements.DrawFunction)
-- Returns the icon with this name, or an empty space of the same size.
local function create_icon_or_space(name, color, halo)
	--: is(name, String); is(color, Number); is(halo, Optional(display_lists.Halo))
	--: returns(elements.Element)
	local outline = halo and halo.color or 0
	if name == "dot" then return { discriminator = "drawing", width = ICON_SIZE_PX, height = ICON_SIZE_PX, draw = draw_dot, draw_arguments = { color, outline } } end
	return icons.create_icon_element(name, color, outline) or { discriminator = "drawing", width = ICON_SIZE_PX, height = ICON_SIZE_PX, draw = function() end, draw_arguments = {} }
end

-- A round color sample. Half of a translucent color is drawn opaque. Without a color, the sample is crossed out. args: the color, that of
-- the line around it, and that of the line around both.
local COLOR_SAMPLE_SIZE_PX = 14
local function draw_color_sample(display_list, width, height, args)
	local radius, color, outline_color, halo_color = COLOR_SAMPLE_SIZE_PX / 2, args[1] or 0, args[2] or 0, args[3] or 0
	local x, y = width / 2 - radius, height / 2 - radius
	if halo_color ~= 0 then display_list:round_rect(x - 1, y - 1, 2 * radius + 2, 2 * radius + 2, radius + 1, nil, 1, halo_color) end
	if color >= 2 ^ 24 then
		display_list:round_rect(x, y, 2 * radius, 2 * radius, radius, color)
		if color < 255 * 2 ^ 24 then display_list:shape({ x = x, y = y, width = radius, height = 2 * radius, corners = { radius, radius, 0, 0, 0, 0, radius, radius } }, color % 2 ^ 24 + 255 * 2 ^ 24) end
	end
	display_list:round_rect(x, y, 2 * radius, 2 * radius, radius, nil, 1, outline_color)
	if color < 2 ^ 24 then display_list:stroke({ x + 0.3 * radius, y + 1.7 * radius, x + 1.7 * radius, y + 0.3 * radius }, 1.5, outline_color) end
end
--: is(draw_color_sample, elements.DrawFunction)
local function create_color_sample(color, colors)
	--: is(color, Number); is(colors, marking_menu.ControlColors)
	--: returns(elements.Element)
	return { discriminator = "drawing", width = COLOR_SAMPLE_SIZE_PX, height = COLOR_SAMPLE_SIZE_PX, draw = draw_color_sample, draw_arguments = { color, colors.secondary_text_color, colors.text_halo and colors.text_halo.color or 0 } }
end

-- Returns a layout that places the second child with padding on the first.
local function create_padding_layout(horizontal_padding_px, vertical_padding_px)
	--: is(horizontal_padding_px, Number); is(vertical_padding_px, Number)
	--: returns(elements.LayoutManager)
	return { measure_intrinsic_widths = function(children)
		local narrow, width = children.get_child(2):measure_intrinsic_widths()
		return narrow + 2 * horizontal_padding_px, width + 2 * horizontal_padding_px
	end, place_children = function(children, available_space)
		local inner = children.get_child(2)
		local width, height = inner:measure(max(1, available_space.width - 2 * horizontal_padding_px), nil)
		inner:set_position(horizontal_padding_px, vertical_padding_px)
		children.get_child(1):measure(max(available_space.width, width + 2 * horizontal_padding_px), height + 2 * vertical_padding_px)
		children.get_child(1):set_position(0, 0)
		return max(available_space.width, width + 2 * horizontal_padding_px), height + 2 * vertical_padding_px
	end }
end
-- Returns the same for elements of a toolbar.
local function create_toolbar_padding_layout(across)
	--: is(across, Number)
	--: returns(elements.LayoutManager)
	return { measure_intrinsic_widths = function(children)
		local narrow, width = children.get_child(2):measure_intrinsic_widths()
		return narrow + 2 * across, width + 2 * across
	end, place_children = function(children, available_space)
		local inner = children.get_child(2)
		local width, content_height = inner:measure(max(1, available_space.width - 2 * across), nil)
		local height, top = control_height.get_height_and_content_top(content_height)
		inner:set_position(across, top)
		children.get_child(1):measure(max(available_space.width, width + 2 * across), height)
		children.get_child(1):set_position(0, 0)
		return max(available_space.width, width + 2 * across), height
	end }
end
-- ICON_BUTTON_LAYOUT: for a button that only shows an icon.
local ICON_BUTTON_LAYOUT, TEXT_BUTTON_LAYOUT, CLEAR_BUTTON_LAYOUT, ROW_LAYOUT, PANEL_LAYOUT = create_toolbar_padding_layout(SEGMENT_PADDING_PX), create_toolbar_padding_layout(HORIZONTAL_PADDING_PX), create_toolbar_padding_layout(7), create_padding_layout(6, 4), create_padding_layout(HORIZONTAL_PADDING_PX, HORIZONTAL_PADDING_PX)

-- Places groups beside each other, aligned at the top. If there isn't enough space, the rest starts a new line. In logical pixels.
local GROUP_COLUMN_GAP_PX, GROUP_ROW_GAP_PX = 12, 10
local GROUP_COLUMNS_LAYOUT = { measure_intrinsic_widths = function(children)
	local narrow, width = 0, 0
	for i = 1, children.count do
		local _, b = children.get_child(i):measure_intrinsic_widths()
		narrow, width = max(narrow, b), width + b
	end
	return narrow, width + (children.count - 1) * GROUP_COLUMN_GAP_PX
end, place_children = function(children, available_space)
	local x, y, height = 0, 0, 0
	for i = 1, children.count do
		local child = children.get_child(i)
		local _, width = child:measure_intrinsic_widths()
		if x > 0 and x + width > available_space.width then x, y, height = 0, y + height + GROUP_ROW_GAP_PX, 0 end
		local _, child_height = child:measure(width, nil)
		child:set_position(available_space.is_right_to_left and available_space.width - x - width or x, y)
		x, height = x + width + GROUP_COLUMN_GAP_PX, max(height, child_height)
	end
	return available_space.width, y + height
end } --: is(GROUP_COLUMNS_LAYOUT, elements.LayoutManager)
local ROW_CONTENT_LAYOUT, BUTTON_CONTENT_LAYOUT, CLEARABLE_BUTTON_LAYOUT, GROUP_LAYOUT, PANEL_CONTENT_LAYOUT = layout_functions.create_row_layout(8, { [2] = 1 }), layout_functions.create_row_layout(6), layout_functions.create_row_layout(3), layout_functions.create_column_layout(1), layout_functions.create_column_layout(2)

-- Returns a layout that places an icon with this padding on the first child.
local function create_segment_layout(horizontal_padding_px)
	--: is(horizontal_padding_px, Number)
	--: returns(elements.LayoutManager)
	local width, height, top = ICON_SIZE_PX + 2 * horizontal_padding_px, control_height.get_height_and_content_top(ICON_SIZE_PX)
	return { measure_intrinsic_widths = function() return width, width end, place_children = function(children)
		children.get_child(2):measure(ICON_SIZE_PX, ICON_SIZE_PX)
		children.get_child(2):set_position(horizontal_padding_px, top)
		children.get_child(1):measure(width, height)
		children.get_child(1):set_position(0, 0)
		return width, height
	end }
end
local SEGMENT_LAYOUT, OPENER_LAYOUT, SEGMENT_ROW_LAYOUT, SEGMENTED_BUTTON_LAYOUT = create_segment_layout(SEGMENT_PADDING_PX), create_segment_layout(OPENER_PADDING_PX), layout_functions.create_row_layout(0), create_padding_layout(0, 0)
-- The background of a segment, which marks the current choice, and otherwise only appears under the pointer. args: 1 if it's the current
-- one, the corner radius, the fill and line colors for that, the fill color under the pointer, and the color of the focus.
local function draw_segment_background(display_list, width, height, args, status)
	local corner_radius = max(0, (args[2] or 0) - 2)
	if args[1] == 1 then display_list:round_rect(2, 2, width - 4, height - 4, corner_radius, args[3], 1, args[4])
	elseif status.is_hovered then display_list:round_rect(2, 2, width - 4, height - 4, corner_radius, args[5]) end
	if status.is_focused and status.is_focused_by_keyboard then display_list:round_rect(2, 2, width - 4, height - 4, corner_radius, nil, 1.5, args[6]) end
end
--: is(draw_segment_background, elements.DrawFunction)

-- Returns the group that is displayed as segments, or nil.
local function find_segmented_group(chooser, options)
	--: is(chooser, Chooser); is(options, ChooserOptions)
	--: returns(Optional(ChoiceGroup))
	if (options.button_content or "icon") ~= "icon" then return nil end
	local max_button_width_px = options.max_button_width_px
	for _, group in ipairs(chooser.list_groups()) do
		if group.is_segmented and group.discriminator == "one" then
			local count = #group.choices
			if count < 2 or count > MAX_SEGMENT_COUNT or max_button_width_px and count * (ICON_SIZE_PX + 2 * SEGMENT_PADDING_PX) + ICON_SIZE_PX + 2 * OPENER_PADDING_PX > max_button_width_px then return nil end
			for _, choice in ipairs(group.choices) do if not icons.ICONS[choice.icon_name or ""] then return nil end end
			return group
		end
	end
	return nil
end

local function create_segments(chooser, group, options)
	--: is(chooser, Chooser); is(group, ChoiceGroup); is(options, ChooserOptions)
	--: returns(elements.Element)
	local colors, on_hint_changed, segments = options.colors, options.on_hint_changed, {} --: is(segments, List(elements.Element))
	local function add_hint(control, hint)
		--: is(control, controls.ControlProperties); is(hint, String)
		--: returns(controls.ControlProperties)
		control.cursor_shape = "pointer"
		if on_hint_changed then
			control.on_pointer_enter = function() on_hint_changed(hint) end
			control.on_pointer_leave = function() on_hint_changed(nil) end
		end
		return control
	end
	for i, choice in ipairs(group.choices) do
		local id, hint = choice.id, choice.shortcut_text
		local control = add_hint(behaviors.create_button_control({ name = choice.label, press = function() chooser.select_choice(id) end }), hint and choice.label .. " · " .. hint or choice.label)
		control.role, control.checked_state = "radio", choice.is_checked and "true" or "false"
		segments[i] = { discriminator = "group", key = id, control = control, layout_manager = SEGMENT_LAYOUT, children = { { discriminator = "drawing", width = 0, height = 0, draw = draw_segment_background, draw_arguments = { choice.is_checked and 1 or 0, colors.corner_radius_px, colors.active_background_color, colors.active_border_color or colors.text_color, colors.active_background_color, colors.text_color } },
			create_icon_or_space(choice.icon_name or "", colors.text_color, colors.text_halo) } }
	end
	local name = chooser.label .. " options"
	local opener_control = add_hint(behaviors.create_button_control({ name = name, press = options.toggle_panel }), name)
	opener_control.is_expanded = options.is_panel_open
	segments[#segments + 1] = { discriminator = "group", key = "open", control = opener_control, layout_manager = OPENER_LAYOUT, children = { { discriminator = "drawing", width = 0, height = 0, draw = draw_segment_background, draw_arguments = { 0, colors.corner_radius_px, colors.active_background_color, colors.border_color, colors.active_background_color, colors.text_color } }, create_icon_or_space("more_choices", colors.secondary_text_color, colors.text_halo) } }
	return { discriminator = "group", key = "segments", layout_manager = SEGMENTED_BUTTON_LAYOUT, children = { { discriminator = "drawing", width = 0, height = 0, draw = draw_panel_background, draw_arguments = { colors.background_color, colors.border_color, colors.corner_radius_px }, background_corner_radius = colors.corner_radius_px },
		{ discriminator = "group", key = "choices", control = { role = "radiogroup", name = group.label ~= "" and group.label or chooser.label }, layout_manager = SEGMENT_ROW_LAYOUT, children = segments } } }
end

function M.create_chooser_button(chooser, options)
	--: is(chooser, Chooser); is(options, ChooserOptions)
	--: returns(elements.Element)
	local colors, value_text, clear_value, button_content, on_hint_changed = options.colors, chooser.get_value_text(), chooser.clear_value, options.button_content or "icon", options.on_hint_changed
	local args = { colors.background_color, colors.border_color, colors.corner_radius_px, colors.active_background_color, colors.text_color }
	local group = find_segmented_group(chooser, options)
	local button_element = nil --: is(button_element, Optional(elements.Element))
	if group then
		button_element = create_segments(chooser, group, options)
	else
		local name = value_text and chooser.label .. ": " .. value_text or chooser.label
		local control = behaviors.create_button_control({ name = name, press = options.toggle_panel }) --: is(control, controls.ControlProperties)
		control.is_expanded, control.cursor_shape = options.is_panel_open, "pointer"
		local get_color, icon_name = chooser.get_color, button_content ~= "label" and options.icon_name or nil --: is(icon_name, Optional(String))
		-- If every choice has an icon, that of the current one says more than that of the chooser.
		for _, choice_group in ipairs(chooser.list_groups()) do
			if choice_group.is_segmented and button_content ~= "label" then for _, choice in ipairs(choice_group.choices) do if choice.is_checked and choice.icon_name then icon_name = choice.icon_name end end end
		end
		local is_alone = chooser.is_icon_only == true and (get_color ~= nil or icon_name ~= nil and button_content == "icon")
		local content = {} --: is(content, List(elements.Element))
		if get_color then content[1] = create_color_sample(get_color(), colors) elseif icon_name then content[1] = create_icon_or_space(icon_name, is_alone and colors.text_color or colors.secondary_text_color, colors.text_halo) end
		if not is_alone then content[#content + 1] = { discriminator = "text", text = value_text or chooser.label, style = options.user_preferences.get_text_style(FONT_SIZE_PX), color = colors.text_color, text_halo = colors.text_halo } end
		if is_alone and on_hint_changed then
			control.on_pointer_enter = function() on_hint_changed(name) end
			control.on_pointer_leave = function() on_hint_changed(nil) end
		end
		button_element = { discriminator = "group", key = "open", control = control, layout_manager = is_alone and ICON_BUTTON_LAYOUT or TEXT_BUTTON_LAYOUT, children = { { discriminator = "drawing", width = 0, height = 0, draw = draw_button_background, draw_arguments = args, background_corner_radius = colors.corner_radius_px },
			{ discriminator = "group", layout_manager = BUTTON_CONTENT_LAYOUT, children = content } } }
	end
	if not clear_value or not chooser.is_always_visible() then return button_element end
	local clear_control = behaviors.create_button_control({ name = "Remove " .. chooser.label:lower(), press = clear_value }) --: is(clear_control, controls.ControlProperties)
	clear_control.cursor_shape = "pointer"
	return { discriminator = "group", key = "both", layout_manager = CLEARABLE_BUTTON_LAYOUT, children = { button_element, { discriminator = "group", key = "clear", control = clear_control, layout_manager = CLEAR_BUTTON_LAYOUT, children = { { discriminator = "drawing", width = 0, height = 0, draw = draw_button_background, draw_arguments = args, background_corner_radius = colors.corner_radius_px }, create_icon_or_space("clear", colors.text_color, colors.text_halo) } } } }
end

local function create_choice_row(chooser, group, choice, options)
	--: is(chooser, Chooser); is(group, ChoiceGroup); is(choice, ChooserChoice); is(options, ChooserOptions)
	--: returns(elements.Element)
	local colors = options.colors
	local control = behaviors.create_button_control({ name = choice.label, press = function()
		chooser.select_choice(choice.id)
		if group.discriminator == "do" then options.toggle_panel() end
	end }) --: is(control, controls.ControlProperties)
	control.cursor_shape = "pointer"
	if group.discriminator ~= "do" then control.role, control.checked_state = group.discriminator == "one" and "radio" or "checkbox", choice.is_checked and "true" or "false" end
	if group.discriminator == "any" then control.set_checked = function() chooser.select_choice(choice.id) end end
	local text_color, halo = colors.text_color, colors.text_halo
	if choice.is_destructive then text_color, halo = colors.destructive_text_color, colors.destructive_text_halo end
	local icon_name = choice.is_checked and (group.discriminator == "one" and "dot" or "tick") or "none"
	if group.discriminator == "do" then icon_name = choice.icon_name or "none" end
	local children = { create_icon_or_space(icon_name, text_color, halo),
		{ discriminator = "text", text = choice.label, style = options.user_preferences.get_text_style(FONT_SIZE_PX), color = text_color, text_halo = halo } } --: is(children, List(elements.Element))
	local secondary_text, color = choice.secondary_text, choice.sample_color
	local icon = children[1]
	if color and icon then children[1] = { discriminator = "group", layout_manager = BUTTON_CONTENT_LAYOUT, children = { icon, create_color_sample(color, colors) } } end
	if secondary_text then children[#children + 1] = { discriminator = "text", text = secondary_text, style = options.user_preferences.get_text_style(FONT_SIZE_PX - 2), color = colors.secondary_text_color, text_halo = colors.text_halo } end
	return { discriminator = "group", key = choice.id, control = control, layout_manager = ROW_LAYOUT, children = { { discriminator = "drawing", width = 0, height = 0, draw = draw_row_background, draw_arguments = { colors.corner_radius_px, colors.active_background_color, colors.text_color } }, { discriminator = "group", layout_manager = ROW_CONTENT_LAYOUT, children = children } } }
end

-- The scroll bar of the panel. In logical pixels.
local THUMB_WIDTH_PX, MIN_THUMB_LENGTH_PX, THUMB_MARGIN_PX = 4, 24, 3
-- args: the visible range from 0 to 1, and the color.
local function draw_thumb(display_list, width, height, args)
	local visible_start, visible_end = args[1] or 0, args[2] or 1
	if visible_end - visible_start >= 1 then return end
	local start, size = scroll_bars.compute_thumb_extent(visible_start, visible_end, height, MIN_THUMB_LENGTH_PX)
	display_list:round_rect(0, start, width, size, width / 2, args[3])
end
--: is(draw_thumb, elements.DrawFunction)

-- Layouts for a panel with a maximum size, by size. Their children are the background, the view with the content, and the thumb, which is
-- in the padding beside the content.
local bounded_panel_layouts = {} --: is(bounded_panel_layouts, Map(String, elements.LayoutManager))
local function get_bounded_panel_layout(max_panel_size)
	--: is(max_panel_size, MaxPanelSize)
	--: returns(elements.LayoutManager)
	local size_key = max_panel_size.width .. " " .. max_panel_size.height
	local cached_layout = bounded_panel_layouts[size_key]
	if cached_layout then return cached_layout end
	local layout_manager = { measure_intrinsic_widths = function(children)
		local narrow, width = children.get_child(2):measure_intrinsic_widths()
		return min(narrow + 2 * HORIZONTAL_PADDING_PX, max_panel_size.width), min(width + 2 * HORIZONTAL_PADDING_PX, max_panel_size.width)
	end, place_children = function(children, available_space)
		local content, thumb = children.get_child(2), children.get_child(3)
		local content_width, content_height = content:measure(max(1, min(available_space.width, max_panel_size.width) - 2 * HORIZONTAL_PADDING_PX), max(1, max_panel_size.height - 2 * HORIZONTAL_PADDING_PX))
		content:set_position(HORIZONTAL_PADDING_PX, HORIZONTAL_PADDING_PX)
		local width, height = content_width + 2 * HORIZONTAL_PADDING_PX, content_height + 2 * HORIZONTAL_PADDING_PX
		children.get_child(1):measure(width, height)
		children.get_child(1):set_position(0, 0)
		thumb:measure(THUMB_WIDTH_PX, content_height)
		thumb:set_position(available_space.is_right_to_left and THUMB_MARGIN_PX or width - THUMB_WIDTH_PX - THUMB_MARGIN_PX, HORIZONTAL_PADDING_PX)
		return width, height
	end } --: is(layout_manager, elements.LayoutManager)
	bounded_panel_layouts[size_key] = layout_manager
	return layout_manager
end

function M.create_chooser_panel(chooser, options)
	--: is(chooser, Chooser); is(options, ChooserOptions)
	--: returns(elements.Element)
	local colors, columns, children, field = options.colors, {}, {}, chooser.text_field
	--: is(columns, List(elements.Element)); is(children, List(elements.Element))
	if field then
		local style = options.user_preferences.get_text_style(FONT_SIZE_PX + 1)
		local editor = text_field_renderer.prepare_editor(field, style)
		children[1] = { discriminator = "group", key = "text", layout_manager = ROW_LAYOUT, children = { { discriminator = "drawing", width = 0, height = 0, draw = draw_panel_background, draw_arguments = { 0, colors.secondary_text_color, colors.corner_radius_px } },
			{ discriminator = "text", key = "field", text = field.edited_text:text(), style = style, color = colors.text_color, text_halo = colors.text_halo, editor = editor, editor_revision = field:get_edit_revision(), selection_color = colors.selected_text_background_color, selection_outline_color = colors.selected_text_outline_color, caret_color = colors.text_color, control = text_field_renderer.create_text_field_control({ accessible_name = chooser.label, text_field = field }) } } }
	end
	local list_completions, accept_completion = chooser.list_completions, chooser.accept_completion
	local completions = field and list_completions and accept_completion and list_completions() or {}
	if accept_completion and #completions > 0 then
		local rows = {} --: is(rows, List(elements.Element))
		for i, choice in ipairs(completions) do
			local control = behaviors.create_button_control({ name = choice.secondary_text and choice.label .. ", " .. choice.secondary_text or choice.label, press = function() accept_completion(choice.id) end }) --: is(control, controls.ControlProperties)
			control.role, control.cursor_shape = "option", "pointer"
			local children = { create_icon_or_space("none", colors.text_color, colors.text_halo), { discriminator = "text", text = choice.label, style = options.user_preferences.get_text_style(FONT_SIZE_PX), color = colors.text_color, text_halo = colors.text_halo } } --: is(children, List(elements.Element))
			local secondary_text = choice.secondary_text
			if secondary_text then children[#children + 1] = { discriminator = "text", text = secondary_text, style = options.user_preferences.get_text_style(FONT_SIZE_PX - 2), color = colors.secondary_text_color, text_halo = colors.text_halo } end
			rows[i] = { discriminator = "group", key = choice.id, control = control, layout_manager = ROW_LAYOUT, children = { { discriminator = "drawing", width = 0, height = 0, draw = draw_row_background, draw_arguments = { colors.corner_radius_px, colors.active_background_color, colors.text_color } }, { discriminator = "group", layout_manager = ROW_CONTENT_LAYOUT, children = children } } }
		end
		children[#children + 1] = { discriminator = "group", key = "fills", control = { role = "listbox", name = "Suggestions" }, layout_manager = GROUP_LAYOUT, children = rows }
	end
	local groups = chooser.list_groups()
	for _, group in ipairs(groups) do
		if group.label == "" or #group.choices == 0 then continue end
		local rows = { { discriminator = "text", text = group.label, style = options.user_preferences.get_text_style(FONT_SIZE_PX - 2), color = colors.secondary_text_color, text_halo = colors.text_halo } } --: is(rows, List(elements.Element))
		for i, choice in ipairs(group.choices) do rows[i + 1] = create_choice_row(chooser, group, choice, options) end
		columns[#columns + 1] = { discriminator = "group", key = group.label, control = { role = "group", name = group.label }, layout_manager = GROUP_LAYOUT, children = rows }
	end
	if #columns > 0 then children[#children + 1] = { discriminator = "group", key = "columns", layout_manager = GROUP_COLUMNS_LAYOUT, children = columns } end
	for i, group in ipairs(groups) do
		if group.label ~= "" or #group.choices == 0 then continue end
		if #children > 0 then children[#children + 1] = { discriminator = "drawing", width = 0, height = 9, draw = draw_separator, draw_arguments = { colors.border_color } } end
		local rows = {} --: is(rows, List(elements.Element))
		for j, choice in ipairs(group.choices) do rows[j] = create_choice_row(chooser, group, choice, options) end
		children[#children + 1] = { discriminator = "group", key = "group " .. i, control = { role = "group", name = chooser.label }, layout_manager = GROUP_LAYOUT, children = rows }
	end
	local background = { discriminator = "drawing", width = 0, height = 0, draw = draw_panel_background, draw_arguments = { colors.background_color, colors.border_color, colors.corner_radius_px * 1.5 }, background_corner_radius = colors.corner_radius_px * 1.5 } --: is(background, elements.Element)
	local content = { discriminator = "group", key = "all", layout_manager = PANEL_CONTENT_LAYOUT, children = children } --: is(content, elements.Element)
	local max_panel_size, bar = options.max_panel_size, options.scroll_bar_state
	if not max_panel_size or not bar then return { discriminator = "group", key = "panel", layout_manager = PANEL_LAYOUT, children = { background, content } } end
	local thumb_color = colors.secondary_text_color
	local scroll_bar_part = elements.create_part("bar", function()
		local visible_start, visible_end = bar:get_visible_range()
		return { discriminator = "drawing", width = THUMB_WIDTH_PX, height = 0, draw = draw_thumb, draw_arguments = { visible_start, visible_end, thumb_color }, control = behaviors.create_scroll_bar_control({ name = chooser.label, scroll_bar_state = bar, min_thumb_length_px = MIN_THUMB_LENGTH_PX, on_track_press = function(fraction)
			bar:scroll_to_fraction(fraction)
			return true
		end }) }
	end)
	return { discriminator = "group", key = "panel", layout_manager = get_bounded_panel_layout(max_panel_size), children = { background, single_element_views.create_single_element_view(content, layout_functions.scrolling_list_layout, bar, true), scroll_bar_part } }
end

return M
