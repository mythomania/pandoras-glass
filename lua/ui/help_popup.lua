-- Displays the help of a text field (ui.field_help) below the word that it's about. It's a separate popup because a window can be smaller
-- than a list of suggestions. The field keeps the focus. Create it once for each window.
local layout_functions = require("ui.layout_functions")
local code_colors = require("ui.code_colors")
local controls = require("ui.control")
local elements = require("ui.elements")
local field_help = require("ui.field_help")
local text_fields = require("ui.text_field")
local markdown_elements = require("ui.markdown_elements")
local marking_menu = require("ui.marking_menu")
local backdrop_renderer = require("backdrop.backdrop_renderer")
local attached_popup = require("ui.attached_popup")
local text_field_renderer = require("ui.text_field_renderer")
local windows = require("window.window")

local M = {}

local floor, max, min = math.floor, math.max, math.min

--: HelpPopupOptions = {
--:   user_preferences = elements.UserPreferences, get_colors = Function({}, { marking_menu.ControlColors }), get_pixels_per_unit = Function({}, { Number }),
--:   open_popup = Function({ Function({ String }, { elements.Element }), attached_popup.AttachedPopupPlacement, Optional(attached_popup.PointerEventCallback) }, { Optional(attached_popup.AttachedPopup) }),
--: }

-- In logical pixels. MAX_LIST_HEIGHT_PX: the maximum height of the items. PADDING_PX: the space around the content.
local TEXT_SIZE_PX, LIST_WIDTH_PX, MAX_TEXT_WIDTH_PX, MAX_LIST_HEIGHT_PX, PADDING_PX = 14, 340, 460, 260, 8

local function draw_popup_background(list, w, h, args) list:round_rect(0, 0, w, h, args[3] or 0, args[1], 1, args[2]) end
--: is(draw_popup_background, elements.DrawFunction)
local function draw_item_background(list, w, h, args, status)
	if args[3] == 1 or status.is_hovered then list:round_rect(0, 0, w, h, args[1] or 0, args[2]) end
	-- The background must not be the only sign of the active item.
	if args[3] == 1 then list:round_rect(0, 3, 3, max(0, h - 6), 1.5, args[4]) end
end
--: is(draw_item_background, elements.DrawFunction)

-- Returns a layout that places the second child with padding on the first. The width is the preferred one within these limits.
local function create_padded_layout(across, down, least, most)
	--: is(across, Number); is(down, Number); is(least, Number); is(most, Number)
	--: returns(elements.LayoutManager)
	return { measure_intrinsic_widths = function(children)
		local _, width = children.get_child(2):measure_intrinsic_widths()
		width = max(least, min(most, width)) + 2 * across
		return width, width
	end, place_children = function(children, room)
		local inner = children.get_child(2)
		local _, height = inner:measure(max(1, room.width - 2 * across), nil)
		inner:set_position(across, down)
		children.get_child(1):measure(room.width, height + 2 * down)
		children.get_child(1):set_position(0, 0)
		return room.width, height + 2 * down
	end }
end
local LIST_LAYOUT, TEXT_LAYOUT, ITEM_LAYOUT = create_padded_layout(PADDING_PX, PADDING_PX, LIST_WIDTH_PX, LIST_WIDTH_PX), create_padded_layout(PADDING_PX, PADDING_PX, 0, MAX_TEXT_WIDTH_PX), create_padded_layout(8, 4, 0, math.huge)
local SECTIONS_LAYOUT, ITEM_LINES_LAYOUT = layout_functions.create_column_layout(6), layout_functions.create_column_layout(1)
-- As high as the items, up to the maximum height.
local LIMITED_HEIGHT_LAYOUT = { measure_intrinsic_widths = function(children) return children.get_child(1):measure_intrinsic_widths() end, place_children = function(children, room)
	local child = children.get_child(1)
	local width, height = child:measure(room.width, MAX_LIST_HEIGHT_PX)
	child:set_position(0, 0)
	return max(width, room.width), height
end } --: is(LIMITED_HEIGHT_LAYOUT, elements.LayoutManager)

local HelpPopup = {}
HelpPopup.__index = HelpPopup

function M.new(options)
	--: is(options, HelpPopupOptions)
	--: returns(HelpPopup)
	local near, help, help_popup_content = nil, nil, nil --: is(near, Optional(attached_popup.AttachedPopup)); is(help, Optional(field_help.Help)); is(help_popup_content, Optional(field_help.HelpPopupContent))
	return setmetatable({ options = options, attached_popup = near, help = help, shown_content = help_popup_content, anchor_key = "" }, HelpPopup)
end

-- The elements of the explanations in the current popup. The popup is described again when the pointer enters it or another item becomes
-- active, so this avoids reading the Markdown each time.
--: ExplanationCache = { text_color = Number, elements_by_markdown = Map(String, List(elements.Element)) }
local function create_popup_element(options, help, popup, read)
	--: is(options, HelpPopupOptions); is(help, field_help.Help); is(popup, field_help.HelpPopupContent); is(read, ExplanationCache)
	--: returns(elements.Element)
	local colors, user_preferences, items = options.get_colors(), options.user_preferences, popup.popup_items
	local function explained(text, size, ink)
		--: is(text, String); is(size, Number); is(ink, Number)
		--: returns(List(elements.Element))
		if read.text_color ~= colors.text_color then read.text_color, read.elements_by_markdown = colors.text_color, {} end
		local new = read.elements_by_markdown[text] or markdown_elements.create_elements(text, { user_preferences = user_preferences, text_size_px = size, text_color = ink, line_color = colors.border_color, text_halo = colors.text_halo, should_fill_width = true, most_bytes = field_help.MAX_EXPLANATION_BYTES })
		read.elements_by_markdown[text] = new
		return new
	end
	local children, explaining, by_kind = {}, {}, code_colors.get_problem_colors(colors.text_color) --: is(children, List(elements.Element)); is(explaining, List(elements.Element))
	for i, text in ipairs(popup.popup_texts) do
		local kind = text.problem_kind
		-- Messages of problems are plain text, and explanations are Markdown.
		if not kind then
			for j, el in ipairs(explained(text.text, TEXT_SIZE_PX, colors.text_color)) do explaining[#explaining + 1] = { discriminator = "group", key = "text " .. i .. " " .. j, layout_manager = ITEM_LINES_LAYOUT, children = { el } } end
			continue
		end
		children[#children + 1] = { discriminator = "text", key = "text " .. i, text = field_help.format_popup_text(text), style = user_preferences.get_text_style(TEXT_SIZE_PX), color = kind and by_kind[kind] or colors.text_color, text_halo = colors.text_halo, should_fill_width = true }
	end
	if #items > 0 then
		local source = { count_items = function() return #items end, find_key_at = function(i) return items[i] and tostring(i) or nil end, find_index_of = function(key)
			local i = tonumber(key) or 1
			return min(i, #items + 1), items[i] ~= nil
		end, get_name = function(key)
			local item = items[tonumber(key) or 0]
			return item and item.label or ""
		end } --: is(source, controls.ItemSource)
		local function item(key)
			--: is(key, String)
			--: returns(elements.Element)
			local i = tonumber(key) or 0
			local popup_item, is_active = items[i], i == popup.active_item_index
			if not popup_item then return { discriminator = "drawing", width = 0, height = 0, draw = draw_popup_background, draw_arguments = {} } end
			local lines, about = { { discriminator = "text", text = popup_item.label, style = user_preferences.get_text_style(TEXT_SIZE_PX), color = colors.text_color, text_halo = colors.text_halo, is_single_line = true } }, popup_item.explanation --: is(lines, List(elements.Element))
			if is_active and about then lines[2] = { discriminator = "group", layout_manager = SECTIONS_LAYOUT, children = explained(about, TEXT_SIZE_PX - 2, colors.secondary_text_color) } end
			return { discriminator = "group", control = { role = "option", name = popup_item.label, is_selected = is_active, cursor_shape = "pointer", should_preserve_focus = true, press = function() help:apply_item(i) end }, layout_manager = ITEM_LAYOUT, children = {
				{ discriminator = "drawing", width = 0, height = 0, draw = draw_item_background, draw_arguments = { colors.corner_radius_px, colors.active_background_color, is_active and 1 or 0, colors.active_border_color or colors.text_color } },
				{ discriminator = "group", layout_manager = ITEM_LINES_LAYOUT, children = lines } } }
		end
		children[#children + 1] = { discriminator = "group", layout_manager = LIMITED_HEIGHT_LAYOUT, children = { { discriminator = "view", key = "items", item_source = source, create_item_element = item, scrolling_layout = layout_functions.scrolling_list_layout, should_fit_content = true,
			control = { role = "listbox", name = popup.kind == "completion" and "Suggestions" or "Fixes", active_item_key = popup.active_item_index > 0 and tostring(popup.active_item_index) or nil, scroll_request_id = popup.active_item_index } } } }
	end
	-- Fixes are next to the problem, however long the explanation is.
	for _, one in ipairs(explaining) do children[#children + 1] = one end
	return { discriminator = "group", layout_manager = #items > 0 and LIST_LAYOUT or TEXT_LAYOUT, children = { { discriminator = "drawing", width = 0, height = 0, draw = draw_popup_background, draw_arguments = { colors.background_color, colors.border_color, colors.corner_radius_px }, background_corner_radius = colors.corner_radius_px }, { discriminator = "group", layout_manager = SECTIONS_LAYOUT, children = children } } }
end

function HelpPopup:close()
	--: returns()
	local near = self.attached_popup
	self.attached_popup, self.shown_content, self.help = nil, nil, nil
	if near then near:close() end
end

-- Must be called before each frame. focused_field: nil if no field has the focus. text_x, text_y: where the text of the field starts. All
-- sizes are in logical pixels.
function HelpPopup:update_popup(focused_field, text_x, text_y, window_width, window_height)
	--: is(focused_field, Optional(text_fields.Field)); is(text_x, Number); is(text_y, Number); is(window_width, Number); is(window_height, Number)
	--: returns()
	local help = focused_field and focused_field.help
	local now, near = help and help.popup, self.attached_popup
	if near and near.is_closed then
		-- The compositor has closed the popup.
		if help and now and now == self.shown_content then help:close_popup() end
		self:close()
		return
	end
	if not focused_field or not help or not now then return near and self:close() end
	local left, top, height = text_field_renderer.get_editor(focused_field):find_caret_position(now.start_byte)
	if not left or not top or not height or text_x + left < 0 or text_x + left > window_width or text_y + top + height < 0 or text_y + top > window_height then
		-- The word was scrolled out of view or is folded.
		if near then self:close() end
		return
	end
	local scale = self.options.get_pixels_per_unit()
	local placement = { anchor_rect = { x = floor((text_x + left) * scale), y = floor((text_y + top) * scale), w = 1, h = max(1, floor(height * scale)) }, anchor = "bottom_left", gravity = "bottom_right", offset_x = 0, offset_y = floor(2 * scale), constraint_adjustments = { "flip_y", "slide_x" } } --: is(placement, attached_popup.AttachedPopupPlacement)
	local at = placement.anchor_rect.x .. " " .. placement.anchor_rect.y
	-- Open a new popup for another kind of content, so that it doesn't appear with the size of the previous one.
	local help_popup_content = self.shown_content
	if near and help_popup_content and (help_popup_content.kind ~= now.kind or help ~= self.help) then
		self:close()
		near = nil
	end
	self.shown_content = now
	if not near then
		local read = { text_color = 0, elements_by_markdown = {} } --: is(read, ExplanationCache)
		local function root()
			--: returns(elements.Element)
			help.changes:read("")
			local popup = help.popup
			if not popup then return { discriminator = "drawing", width = 1, height = 1, draw = function() end, draw_arguments = {} } end
			return create_popup_element(self.options, help, popup, read)
		end
		near = self.options.open_popup(root, placement, function(what)
			if what == "enter" then help:set_popup_hovered(true) elseif what == "leave" then help:set_popup_hovered(false) end
			return false
		end)
		self.attached_popup, self.help, self.anchor_key = near, help, at
	elseif at ~= self.anchor_key then
		near:set_placement(placement)
		self.anchor_key = at
	end
	if near then near:draw_if_changed() end
end

-- Returns whether the event was for this popup.
function HelpPopup:handle_event(event)
	--: is(event, windows.WindowEvent)
	--: returns(Boolean)
	local near = self.attached_popup
	return near ~= nil and near:handle_event(event)
end

function HelpPopup:add_backdrop_areas(backdrop_areas)
	--: is(backdrop_areas, List(backdrop_renderer.BackdropArea))
	--: returns()
	local near = self.attached_popup
	if near then near:add_backdrop_areas(backdrop_areas) end
end

function HelpPopup:is_drawn()
	--: returns(Boolean)
	local near = self.attached_popup
	return not near or near:is_drawn()
end

function HelpPopup:get_ms_until_next_event()
	--: returns(Optional(Number))
	local near = self.attached_popup
	return near and near:get_ms_until_next_event()
end

M.HelpPopup = HelpPopup

return M
