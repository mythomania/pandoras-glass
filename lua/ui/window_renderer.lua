-- Shows a page (ui.page_description) in a window, styled by its style sheet. ui.page creates HTML and CSS from the same description.
-- ui.window_styles and ui.style_sheet_css each implement the properties of style sheets, so a change to one usually needs the same change
-- in the other.
local layout_functions = require("ui.layout_functions")
local changes = require("object_store.change_tracking")
local scroll_bars = require("ui.bar")
local behaviors = require("ui.behaviors")
local display_lists = require("draw.display_list")
local window_styles = require("ui.window_styles")
local code_colors = require("ui.code_colors")
local controls = require("ui.control")
local elements = require("ui.elements")
local field_search = require("ui.field_search")
local text_fields = require("ui.text_field")
local object_fit = require("ui.object_fit")
local harfbuzz = require("text.harfbuzz")
local persistent_state = require("ui.persistent_state")
local style_sheets = require("ui.style_sheets")
local control_symbols = require("ui.control_symbols")
local menus = require("ui.menu")
local pixel_images = require("draw.pixel_image")
local radios = require("ui.radios")
local search_bars = require("ui.search")
local selects = require("ui.select")
local zoomable_planes = require("ui.zoomable_plane")
local text_operations = require("unicode.text_operations")
local page_descriptions = require("ui.page_description")
local toolbars = require("ui.toolbar")
local element_trees = require("ui.element_tree")
local text_field_renderer = require("ui.text_field_renderer")


local M = {}

-- The shortcuts that open the search bar (ui.search) if nothing else uses them.
local SEARCH_MODES_BY_SHORTCUT = { ["ctrl+f"] = "find", ["ctrl+h"] = "replace", ["ctrl+g"] = "line" } --: is(SEARCH_MODES_BY_SHORTCUT, Map(String, text_fields.SearchMode))

local max, min, huge = math.max, math.min, math.huge

-- draw(list, width, height, visible_box, pixels_per_unit): draws what is available so far of the image, scaled to width and height.
-- visible_box: the part that is visible. changes: reports "" when draw() would draw something different.
--: LargeImage = { changes = changes.Changes, draw = Method({ display_lists.DisplayList, Number, Number, controls.Box, Number }, {}) }
-- A view of a document that a page can contain.
-- create_element(key, should_fit_content): returns its element. should_fit_content: make it only as high as its content.
-- scroll_bar_state: the scroll bar that shows its position.
-- searchable_content: what Ctrl+F searches, unless a button or the menu of the page uses this shortcut. nil: it can't be searched.
-- has_fixed_size: it always has the same size and never scrolls, so it has no scroll bar.
--: DocumentView = {
--:   create_element = Method({ String, Boolean }, { elements.Element }), scroll_bar_state = scroll_bars.ScrollBarState, searchable_content = Optional(search_bars.SearchableContent),
--:   has_fixed_size = Optional(Boolean),
--: }
-- get_page: returns the page. It's called again when something that it has read has changed.
-- ui_state: that of the window.
-- find_picture: returns the image with a name. find_large_image: the same for the image of a plane that is only loaded where it's visible,
-- such as one of image.large_image.
-- open_link: called when the user follows a link.
--: WindowRendererOptions = {
--:   find_large_image = Optional(Function({ String }, { Optional(LargeImage) })), user_preferences = elements.UserPreferences, ui_state = persistent_state.UiState,
--:   get_page = Function({}, { page_descriptions.Page }), find_picture = Optional(Function({ String }, { Optional(pixel_images.PixelImage) })),
--:   get_document_view = Optional(Function({ String }, { DocumentView })), open_link = Optional(Function({ String }, {})),
--: }

--: local Ink = window_styles.InheritedTextStyle
--: local Near = window_styles.StyleContext
--: local Dress = window_styles.PreparedStyleSheet
--: local Worn = window_styles.ElementStyle
--: ElementSurroundings = { backdrop = Optional(elements.GroupBackdrop), inherited_text_style = Ink, path = String, style_context = Optional(Near) }

-- What is kept of a table when the page is described again. context_signature: what else its rows depend on. revealed_scroll_request_id:
-- the last scroll request that was carried out.
--: CachedTable = {
--:   page_element = page_descriptions.TableElement, column_names_key = String, style_rule = style_sheets.StyleRule, prepared_style_sheet = Dress, inherited_text_style = Ink, style_context = Optional(Near), context_signature = String,
--:   scroll_bar_state = scroll_bars.ScrollBarState, create_view = Function({ String }, { elements.Element }), create_scroll_bar_thumb = Function({ String }, { elements.Element }),
--:   menu = menus.Menu, menu_element = elements.Element, context_menu_row_key = Optional(String), revealed_scroll_request_id = Optional(Number),
--: }
-- What is kept of a menu when the page is described again. list_page_items: returns the current items.
--: CachedMenu = { menu = menus.Menu, list_page_items = Function({}, { List(page_descriptions.MenuItem) }) }
-- What is kept of a control that selects one option. create_option_element: creates the element of an option. It's replaced by a new
-- function when any option may have changed.
--: CachedSelect = {
--:   page_element = page_descriptions.SingleChoiceElement, select = selects.Select, radio_group = radios.RadioGroup, scroll_bar_state = scroll_bars.ScrollBarState,
--:   create_option_element = Function({ String }, { elements.Element }), prepared_style_sheet = Dress, inherited_text_style = Ink, style_context = Near, selected_key = Optional(String),
--: }

-- A picture as it was last provided. The same name can stand for a different picture later.
--: CachedPicture = { image = pixel_images.PixelImage, draw = elements.DrawFunction }
--: CachedPlanePicture = { large_image = Optional(LargeImage), image = Optional(pixel_images.PixelImage), draw = elements.DrawFunction }

-- What is kept of a plane when the page is described again. context_signature: what else its marks depend on. content_layout: the layout
-- for the positions in placement_signature.
--: CachedPlane = {
--:   page_element = page_descriptions.PlaneElement, prepared_style_sheet = Dress, inherited_text_style = Ink, context_signature = String, style_context = Near, placement_signature = String, content_layout = elements.LayoutManager,
--:   horizontal_scroll_bar_state = scroll_bars.ScrollBarState, scrolling_layout = elements.ScrollingLayout, compute_content_size = window_styles.ComputeContentSizeFunction, create_content = Function({ String }, { elements.Element }),
--: }

-- In logical pixels.
local MIN_THUMB_SIZE_PX, SCROLL_BAR_WIDTH_PX = 28, window_styles.SCROLL_BAR_WIDTH_PX
-- In heights of the text: the minimum and preferred width of a text field or a select button, and the heights of a multiline field, of an
-- open list of options, and of a table that isn't the main element of the page.
local MIN_FIELD_WIDTH_EM, FIELD_WIDTH_EM, MULTILINE_FIELD_HEIGHT_EM, MAX_OPTION_LIST_HEIGHT_EM, MAX_TABLE_HEIGHT_EM = 3, 12, 10, 15, 20
-- The space between a text and its icon.
local ICON_GAP_EM = 0.5
local CHECKBOX_SIZE_EM = 1.125
local SLIDER_HEIGHT_EM = 1.5
-- Smaller than the height of the meter's element, which is the same as that of a slider.
local METER_THICKNESS_EM = 0.375

local NO_STYLE_RULE = {}
--: is(NO_STYLE_RULE, style_sheets.StyleRule)
local NO_STYLE_NAMES = window_styles.NO_STYLE_NAMES
-- Returns a layout for an element that is placed on a plane and scaled around its center. Gives its only child this size, centered in the
-- available space.
local function create_centered_layout(child_width, child_height)
	--: is(child_width, Number); is(child_height, Number)
	--: returns(elements.LayoutManager)
	return { measure_intrinsic_widths = function() return 0, 0 end, place_children = function(children, room)
		local height = room.height or 0
		for i = 1, children.count do
			children.get_child(i):measure(child_width, child_height)
			children.get_child(i):set_position((room.width - child_width) / 2, (height - child_height) / 2)
		end
		return room.width, height
	end }
end
-- Every child fills the available space.
local FILL_LAYOUT = { measure_intrinsic_widths = function() return 0, 0 end, place_children = function(children, room)
	for i = 1, children.count do
		children.get_child(i):measure(room.width, room.height)
		children.get_child(i):set_position(0, 0)
	end
	return room.width, room.height or 0
end } --: is(FILL_LAYOUT, elements.LayoutManager)
local BLACK = style_sheets.create_color("ink", 0xff000000)

-- Draws the thumb of a scroll bar. args: its start, its end, and the text color.
local function draw_vertical_thumb(list, w, h, args, status)
	local from, to = args[1] or 0, args[2] or 1
	if to - from >= 1 then return end
	local y, size = scroll_bars.compute_thumb_extent(from, to, h, MIN_THUMB_SIZE_PX)
	if (args[4] or 0) > 0 then list:round_rect(2, y - 1, w - 4, size + 2, 5, window_styles.apply_opacity(args[4] or 0, 0.5)) end
	list:round_rect(3, y, w - 6, size, 4, window_styles.apply_opacity(args[3] or 0, status.is_pressed and 0.6 or status.is_hovered and 0.45 or 0.3))
end
--: is(draw_vertical_thumb, elements.DrawFunction)
local function draw_horizontal_thumb(list, w, h, args, status)
	local from, to = args[1] or 0, args[2] or 1
	if to - from >= 1 then return end
	local x, size = scroll_bars.compute_thumb_extent(from, to, w, MIN_THUMB_SIZE_PX)
	if (args[4] or 0) > 0 then list:round_rect(x - 1, 2, size + 2, h - 4, 5, window_styles.apply_opacity(args[4] or 0, 0.5)) end
	list:round_rect(x, 3, size, h - 6, 4, window_styles.apply_opacity(args[3] or 0, status.is_pressed and 0.6 or status.is_hovered and 0.45 or 0.3))
end
--: is(draw_horizontal_thumb, elements.DrawFunction)

-- HEADER_AND_MAIN_LAYOUT: for the header of a page and the rest below it.
local HEADER_AND_MAIN_LAYOUT, SINGLE_ROW_LAYOUT, UNPADDED_LAYOUT = layout_functions.create_column_layout(0, { 0, 1 }), layout_functions.create_column_layout(0, { 1 }), layout_functions.create_padded_layout(0, 0)

-- Returns the layout for a document that scrolls by itself, with its scroll bar beside it. max_height: nil for the available height.
local function create_scrolling_document_layout(max_height)
	--: is(max_height, Optional(Number))
	--: returns(elements.LayoutManager)
	return {
		measure_intrinsic_widths = function() return SCROLL_BAR_WIDTH_PX, MAX_TABLE_HEIGHT_EM * 16 end,
		place_children = function(children, available_space)
			--: is(children, elements.LayoutChildren); is(available_space, elements.AvailableSpace)
			local child, bar, h = children.get_child(1), children.get_child(2), available_space.height or 0
			local _, height = child:measure(max(0, available_space.width - SCROLL_BAR_WIDTH_PX), max_height or h)
			if max_height then h = height end
			child:set_position(available_space.is_right_to_left and SCROLL_BAR_WIDTH_PX or 0, 0)
			bar:measure(SCROLL_BAR_WIDTH_PX, h)
			bar:set_position(available_space.is_right_to_left and 0 or available_space.width - SCROLL_BAR_WIDTH_PX, 0)
			return available_space.width, h
		end,
	}
end
local FULL_HEIGHT_DOCUMENT_LAYOUT, INLINE_DOCUMENT_LAYOUT, FIXED_SIZE_DOCUMENT_LAYOUT = create_scrolling_document_layout(nil), create_scrolling_document_layout(MAX_TABLE_HEIGHT_EM * 16), layout_functions.create_padded_layout(0, 0)

-- Draws a symbol in a box. A symbol without corners is a dot. halo_color: the color of the line around it, 0 for none.
local function draw_symbol(display_list, symbol, width, height, color, halo_color)
	--: is(display_list, display_lists.DisplayList)
	--: is(symbol, control_symbols.ControlSymbol)
	--: is(width, Number)
	--: is(height, Number)
	--: is(color, Number)
	--: is(halo_color, Number)
	--: returns()
	if #symbol.points == 0 then return display_list:round_rect(width / 4, height / 4, width / 2, height / 2, min(width, height) / 4, color, 0, 0) end
	local contour = {}
	--: is(contour, harfbuzz.Contour)
	local around = {} --: is(around, List(Number))
	for i, point in ipairs(symbol.points) do
		contour[i] = { point[1] * width, point[2] * height, 1 }
		around[2 * i - 1], around[2 * i] = point[1] * width, point[2] * height
	end
	if halo_color > 0 then
		around[#around + 1], around[#around + 2] = around[1], around[2]
		display_list:stroke(around, 2, halo_color)
	end
	display_list:shape({ path = { contour } }, color)
end

local function draw_nothing() end
--: is(draw_nothing, elements.DrawFunction)
local function create_empty_element()
	--: returns(elements.Element)
	return { discriminator = "drawing", width = 0, height = 0, draw = draw_nothing, draw_arguments = {} }
end

-- Returns the shortcut of a key event in the format of page descriptions, such as "ctrl+shift+z".
local function format_shortcut(event)
	--: is(event, controls.Key)
	--: returns(String)
	return (event.is_ctrl_pressed and "ctrl+" or "") .. (event.is_alt_pressed and "alt+" or "") .. (event.is_shift_pressed and "shift+" or "") .. (event.is_super_pressed and "super+" or "") .. (event.key_name or "")
end

local function contains(names, name)
	--: is(names, Optional(List(String)))
	--: is(name, String)
	--: returns(Boolean)
	for _, other in ipairs(names or NO_STYLE_NAMES) do
		if other == name then return true end
	end
	return false
end

-- Returns the first button that matches, also inside of other elements.
local function find_button(page_elements, matches)
	--: is(page_elements, List(page_descriptions.PageElement))
	--: is(matches, Function({ page_descriptions.ButtonElement }, { Boolean }))
	--: returns(Optional(page_descriptions.ButtonElement))
	for _, page_element in ipairs(page_elements) do
		if page_element.discriminator == "button" then
			if matches(page_element) then return page_element end
		elseif page_element.discriminator == "group" then
			local button = find_button(page_element.children, matches)
			if button then return button end
		elseif page_element.discriminator == "unfold" then
			local button = page_element.is_open and find_button({ page_element.content }, matches) or nil
			if button then return button end
		else
			-- A table can have any number of rows, and most of them don't exist.
		end
	end
	return nil
end

-- Returns whether Tab stops at an element inside.
local function contains_focusable_element(page_element)
	--: is(page_element, page_descriptions.PageElement)
	--: returns(Boolean)
	if page_element.discriminator == "group" then
		if page_element.list_menu_items then return true end
		for _, child in ipairs(page_element.children) do
			if contains_focusable_element(child) then return true end
		end
		return false
	end
	return page_element.discriminator ~= "heading" and page_element.discriminator ~= "text" and page_element.discriminator ~= "picture"
end

-- Returns a layout that places elements on one line, vertically centered, with a gap between them in logical pixels. If there isn't enough
-- space, the element at shrinking_index gets narrower. The element at end_aligned_index is at the end of the line.
local function create_line_layout(gap, shrinking_index, end_aligned_index)
	--: is(gap, Number)
	--: is(shrinking_index, Number)
	--: is(end_aligned_index, Optional(Number))
	--: returns(elements.LayoutManager)
	local arrangement = {
		measure_intrinsic_widths = function(children)
			local a, b = 0, 0
			for i = 1, children.count do
				local least, width = children.get_child(i):measure_intrinsic_widths()
				a, b = a + (i == shrinking_index and least or width), b + width
			end
			local gaps = max(0, children.count - 1) * gap
			return a + gaps, b + gaps
		end,
		place_children = function(children, room)
			local widths, heights, taken, height = {}, {}, max(0, children.count - 1) * gap, 0
			--: is(widths, List(Number))
			--: is(heights, List(Number))
			for i = 1, children.count do
				local _, width = children.get_child(i):measure_intrinsic_widths()
				widths[i] = width
				if i ~= shrinking_index then taken = taken + width end
			end
			local least, width = 0, 0
			if shrinking_index <= children.count then least, width = children.get_child(shrinking_index):measure_intrinsic_widths() end
			widths[shrinking_index] = max(least, min(width, room.width - taken))
			for i = 1, children.count do
				local got, h = children.get_child(i):measure(widths[i] or 0, nil)
				widths[i], heights[i], height = got, h, max(height, h)
			end
			local x, all = 0, max(room.height or 0, height)
			for i = 1, children.count do
				local w = widths[i] or 0
				if i == end_aligned_index then x = max(x, room.width - w) end
				children.get_child(i):set_position(room.is_right_to_left and room.width - x - w or x, (all - (heights[i] or 0)) / 2)
				x = x + w + gap
			end
			return room.width, all
		end,
	}
	--: is(arrangement, elements.LayoutManager)
	return arrangement
end

function M.new(options)
	--: is(options, WindowRendererOptions)
	--: returns(Function({ String }, { elements.Element }))
	local user_preferences, is_right_to_left, item_query_queue = options.user_preferences, options.user_preferences.is_right_to_left, options.ui_state:get_item_query_queue()
	local styler = window_styles.new({ user_preferences = user_preferences, interaction_state = options.ui_state:get_interaction_state(), find_picture = options.find_picture })
	local em_px, get_element_style, evaluate_conditions, derive_text_style, get_resolved_rule, create_box, create_text_element = styler.em_px, styler.get_element_style, styler.evaluate_conditions, styler.derive_text_style, styler.get_resolved_rule, styler.create_box, styler.create_text_element
	local cached_tables, scrolling_layouts, main_table_layouts, cached_menus, cached_selects, scroll_bar_states, line_layouts, symbol_draw_functions, cached_pictures, cached_planes, cached_plane_pictures = {}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {}
	--: is(cached_plane_pictures, Map(String, CachedPlanePicture))
	--: is(cached_planes, Map(String, CachedPlane))
	--: is(cached_tables, Map(String, CachedTable))
	--: is(scrolling_layouts, Map(style_sheets.StyleRule, elements.ScrollingLayout))
	--: is(main_table_layouts, Map(style_sheets.StyleRule, elements.LayoutManager))
	--: is(cached_menus, Map(String, CachedMenu))
	--: is(cached_selects, Map(String, CachedSelect))
	--: is(scroll_bar_states, Map(String, scroll_bars.ScrollBarState))
	--: is(line_layouts, Map(String, elements.LayoutManager))
	--: is(symbol_draw_functions, Map(String, elements.DrawFunction))
	--: is(cached_pictures, Map(String, CachedPicture))

	-- Returns what the conditions of a style rule can ask about an element.
	local function create_style_context(kind, style_rule, surroundings, path, is_disabled, state_names)
		--: is(kind, String)
		--: is(style_rule, Optional(style_sheets.StyleRule))
		--: is(surroundings, ElementSurroundings)
		--: is(path, String)
		--: is(is_disabled, Optional(Boolean))
		--: is(state_names, Optional(List(String)))
		--: returns(Near)
		return { element_kind = kind, style_name = style_rule and style_rule.name, path = path, is_selected_or_checked = false, is_open = false, is_disabled = is_disabled or false, state_names = state_names, parent_context = surroundings.style_context }
	end

	-- Returns the same layout object for the same arguments.
	local function get_line_layout(gap, shrinking_index, end_aligned_index)
		--: is(gap, Number)
		--: is(shrinking_index, Number)
		--: is(end_aligned_index, Optional(Number))
		--: returns(elements.LayoutManager)
		local name = gap .. " " .. shrinking_index .. " " .. (end_aligned_index or 0)
		local made = line_layouts[name] or create_line_layout(gap, shrinking_index, end_aligned_index)
		line_layouts[name] = made
		return made
	end

	-- Returns the function that draws a symbol (ui.control_symbols) in a square. Its arguments are the color of the symbol, and that of its
	-- halo or 0.
	local function get_symbol_draw_function(name)
		--: is(name, String)
		--: returns(elements.DrawFunction)
		local known = symbol_draw_functions[name]
		if known then return known end
		local symbol = control_symbols.get_symbol(name, is_right_to_left)
		local function draw(list, w, h, args)
			draw_symbol(list, symbol, w, h, args[1] or 0, args[2] or 0)
		end
		--: is(draw, elements.DrawFunction)
		symbol_draw_functions[name] = draw
		return draw
	end

	-- name: nil reserves the space of a symbol without drawing one.
	local function create_symbol_element(name, text_style)
		--: is(name, Optional(String))
		--: is(text_style, Ink)
		--: returns(elements.Element)
		local size = control_symbols.get_symbol(name or "tick", is_right_to_left).size_em * text_style.font_size_rem * em_px
		return { discriminator = "drawing", width = size, height = size, draw = name and get_symbol_draw_function(name) or draw_nothing, draw_arguments = { text_style.text_color.value, text_style.text_halo and text_style.text_halo.color or 0 } }
	end

	-- Pictures ---------------------------------------------------------------------------------------

	-- Draws a picture as large as it fits.
	local function get_picture_draw_function(name)
		--: is(name, String)
		--: returns(elements.DrawFunction)
		local image, cached_picture = styler.find_picture(name) or error("nobody handed over the picture " .. name, 0), cached_pictures[name]
		if cached_picture and cached_picture.image == image then return cached_picture.draw end
		local function draw(list, w, h, corners)
			local x, y, width, height = object_fit.compute_image_rect("fit", image.width, image.height, w, h, 1)
			local round = #corners > 0
			local into = round and display_lists.new() or list
			into:shape({ x = x, y = y, width = width, height = height }, { discriminator = "image", image = image, x = x, y = y, width = width, height = height })
			if round then list:group(into, { clip_shape = { x = 0, y = 0, width = w, height = h, corners = corners } }) end
		end
		--: is(draw, elements.DrawFunction)
		cached_pictures[name] = { image = image, draw = draw }
		return draw
	end

	-- style_rule: nil for the picture of a button or a link.
	local function create_picture_element(prepared_style_sheet, surroundings, name, accessible_name, style_rule, state_names, key)
		--: is(prepared_style_sheet, Dress)
		--: is(surroundings, ElementSurroundings)
		--: is(name, String)
		--: is(accessible_name, String)
		--: is(style_rule, Optional(style_sheets.StyleRule))
		--: is(state_names, Optional(List(String)))
		--: is(key, String)
		--: returns(elements.Element)
		local element_style = get_element_style(prepared_style_sheet, "picture", style_rule)
		local active_conditions, deferred_conditions = evaluate_conditions(element_style, create_style_context("picture", style_rule, surroundings, surroundings.path .. "/" .. element_trees.path_component_from_key(key), false, state_names))
		local image = styler.find_picture(name) or error("nobody handed over the picture " .. name, 0)
		return styler.create_picture_box(element_style, active_conditions, deferred_conditions, derive_text_style(surroundings.inherited_text_style, get_resolved_rule(element_style, active_conditions)), { key = key, width = image.width, height = image.height,
			control = accessible_name ~= "" and { role = "img", name = accessible_name } or nil,
			draw_picture = get_picture_draw_function(name) })
	end

	-- Texts ------------------------------------------------------------------------------------------

	-- Returns a text element. If the style rule has properties for a box, the text is inside of one.
	local function create_styled_text_element(prepared_style_sheet, surroundings, kind, style_rule, state_names, key, text, control, font_family)
		--: is(prepared_style_sheet, Dress)
		--: is(surroundings, ElementSurroundings)
		--: is(kind, String)
		--: is(style_rule, Optional(style_sheets.StyleRule))
		--: is(state_names, Optional(List(String)))
		--: is(key, String)
		--: is(text, String)
		--: is(control, Optional(controls.ControlProperties)); is(font_family, Optional(String))
		--: returns(elements.Element)
		local element_style = get_element_style(prepared_style_sheet, kind, style_rule)
		local active_conditions, deferred_conditions = 0, 0
		if #element_style.conditional_rule.conditions > 0 then
			active_conditions, deferred_conditions = evaluate_conditions(element_style, create_style_context(kind, style_rule, surroundings, surroundings.path .. "/" .. element_trees.path_component_from_key(key), false, state_names))
		end
		local text_style = derive_text_style(surroundings.inherited_text_style, get_resolved_rule(element_style, active_conditions))
		if text == "" and not element_style.needs_box and not element_style.is_hover_tracked then
			-- As in browsers, a paragraph without text has no height.
			return { discriminator = "group", key = key, control = control, layout_manager = UNPADDED_LAYOUT, children = {} }
		end
		if not element_style.needs_box and not element_style.is_hover_tracked then return create_text_element(text, text_style, key, control, font_family) end
		local children = {}
		--: is(children, List(elements.Element))
		if text ~= "" then children[1] = create_text_element(text, text_style, nil, nil, font_family) end
		return create_box(element_style, active_conditions, deferred_conditions, text_style, { key = key, control = control, child_style_names = NO_STYLE_NAMES, children = children })
	end

	-- An element that can be pressed, with a text, an optional picture before the text, and an optional symbol after it.
	--: PressableOptions = {
	--:   key = Optional(String), text = String, picture_name = Optional(String), symbol_name = Optional(String), control = controls.ControlProperties,
	--:   overlay_element = Optional(elements.Element),
	--: }
	local function create_pressable_element(prepared_style_sheet, surroundings, element_style, active_conditions, deferred_conditions, pressable_options)
		--: is(prepared_style_sheet, Dress)
		--: is(surroundings, ElementSurroundings)
		--: is(element_style, Worn)
		--: is(active_conditions, Number)
		--: is(deferred_conditions, Number)
		--: is(pressable_options, PressableOptions)
		--: returns(elements.Element)
		local text_style, children, names, picture = surroundings.inherited_text_style, {}, {}, pressable_options.picture_name
		--: is(children, List(elements.Element))
		--: is(names, List(String))
		if picture then children[1], names[1] = create_picture_element(prepared_style_sheet, surroundings, picture, "", nil, nil, "picture"), "picture" end
		children[#children + 1], names[#names + 1] = create_text_element(pressable_options.text, text_style, nil, nil), "text"
		if pressable_options.symbol_name then children[#children + 1], names[#names + 1] = create_symbol_element(pressable_options.symbol_name, text_style), "mark" end
		if not picture or not get_resolved_rule(element_style, active_conditions).layout then
			if #children > 1 then
				children = { { discriminator = "group", layout_manager = get_line_layout(ICON_GAP_EM * text_style.font_size_rem * em_px, picture and 2 or 1, pressable_options.symbol_name and #children or nil), children = children } }
			end
			names = NO_STYLE_NAMES
		end
		children[#children + 1] = pressable_options.overlay_element
		-- Browsers center the text of a button vertically, but not that of a link.
		return create_box(element_style, active_conditions, deferred_conditions, text_style, { key = pressable_options.key, control = pressable_options.control, child_style_names = names, is_vertically_centered = picture ~= nil or pressable_options.control.role ~= "link", has_opaque_content = picture ~= nil, children = children })
	end

	-- Scrolling --------------------------------------------------------------------------------------

	local function get_scroll_bar_state(path)
		--: is(path, String)
		--: returns(scroll_bars.ScrollBarState)
		local bar = scroll_bar_states[path] or scroll_bars.new()
		scroll_bar_states[path] = bar
		return bar
	end

	-- Functions that create the thumb of a scroll bar, by path. The thumb is a part of its own, because it changes with each scroll step.
	local scroll_bar_thumb_functions = {}
	--: is(scroll_bar_thumb_functions, Map(String, Function({ String }, { elements.Element })))
	local function create_scroll_bar_thumb(name, scroll_bar_state, text_style, path, is_horizontal)
		--: is(is_horizontal, Optional(Boolean))
		--: is(name, String)
		--: is(scroll_bar_state, scroll_bars.ScrollBarState)
		--: is(text_style, Ink)
		--: is(path, String)
		--: returns(elements.Element)
		local sort = path .. "\n" .. name .. "\n" .. text_style.text_color.value .. (is_horizontal and " across " or " ") .. (text_style.text_halo and text_style.text_halo.color or 0)
		local known = scroll_bar_thumb_functions[sort]
		if known then return elements.create_part(is_horizontal and "across" or "bar", known) end
		local function make()
			--: returns(elements.Element)
			local from, to = scroll_bar_state:get_visible_range()
			return { discriminator = "drawing", draw = is_horizontal and draw_horizontal_thumb or draw_vertical_thumb, draw_arguments = { from, to, text_style.text_color.value, text_style.text_halo and text_style.text_halo.color or 0 }, width = is_horizontal and 0 or SCROLL_BAR_WIDTH_PX, height = is_horizontal and SCROLL_BAR_WIDTH_PX or 0,
				control = behaviors.create_scroll_bar_control({ is_horizontal = is_horizontal, name = name, scroll_bar_state = scroll_bar_state, min_thumb_length_px = MIN_THUMB_SIZE_PX, on_track_press = function(at)
					scroll_bar_state:scroll_to_fraction(at)
					return true
				end }) }
		end
		scroll_bar_thumb_functions[sort] = make
		return elements.create_part(is_horizontal and "across" or "bar", make)
	end

	-- The properties of a style rule that apply to the scrolled content. The others apply to the box around it.
	local inner_styles = {}
	--: is(inner_styles, Map(style_sheets.StyleRule, Worn))
	local function get_inner_style(prepared_style_sheet, rule)
		--: is(prepared_style_sheet, Dress)
		--: is(rule, style_sheets.StyleRule)
		--: returns(Worn)
		local element_style = inner_styles[rule]
		if element_style then return element_style end
		local made = get_element_style(prepared_style_sheet, "inside", { layout = rule.layout, padding_inline_rem = rule.padding_inline_rem, padding_block_rem = rule.padding_block_rem, padding_inline_start_rem = rule.padding_inline_start_rem, padding_inline_end_rem = rule.padding_inline_end_rem,
			padding_top_rem = rule.padding_top_rem, padding_bottom_rem = rule.padding_bottom_rem })
		inner_styles[rule] = made
		return made
	end

	-- Menus ------------------------------------------------------------------------------------------

	local function create_menu_items(items)
		--: is(items, List(page_descriptions.MenuItem))
		--: returns(List(menus.MenuItem))
		local menu_items = {}
		--: is(menu_items, List(menus.MenuItem))
		for i, item in ipairs(items) do
			local submenu_items = item.list_submenu_items
			menu_items[i] = { state_names = item.state_names, key = item.key, name = item.text, run = item.press, checked_state = item.checked_state, is_disabled = item.is_disabled, has_separator_above = item.has_separator_above,
				list_submenu_items = submenu_items and function() return create_menu_items(submenu_items()) end or nil }
		end
		return menu_items
	end

	-- Returns the menu of the element at a path, and updates its items.
	local function get_menu(path, name, items)
		--: is(path, String)
		--: is(name, String)
		--: is(items, Function({}, { List(page_descriptions.MenuItem) }))
		--: returns(menus.Menu)
		local menu = cached_menus[path]
		if not menu then
			local function now()
				--: returns(List(menus.MenuItem))
				local cached_menu = cached_menus[path]
				return create_menu_items(cached_menu and cached_menu.list_page_items() or {})
			end
			menu = { menu = menus.new({ name = name, item_query_queue = item_query_queue, timer_queue = options.ui_state:get_timer_queue(), is_right_to_left = is_right_to_left, list_items = now }), list_page_items = items }
			--: is(menu, CachedMenu)
		end
		menu.list_page_items, menu.menu.o.name = items, name
		cached_menus[path] = menu
		return menu.menu
	end

	-- Returns the element of an item of a menu or a list of options. symbol_name: "" only reserves the space.
	-- font_family: nil for the font of the other elements. is_single_line: cut off text that doesn't fit, for items that all have the same
	-- height.
	local function create_item_element(prepared_style_sheet, surroundings, path, key, text, symbol_name, control, is_disabled, is_checked, overlay_element, font_family, is_single_line, state_names)
		--: is(state_names, Optional(List(String)))
		--: is(is_single_line, Boolean)
		--: is(font_family, Optional(String))
		--: is(prepared_style_sheet, Dress)
		--: is(surroundings, ElementSurroundings)
		--: is(path, String)
		--: is(key, String)
		--: is(text, String)
		--: is(symbol_name, Optional(String))
		--: is(control, controls.ControlProperties)
		--: is(is_disabled, Boolean)
		--: is(is_checked, Boolean)
		--: is(overlay_element, Optional(elements.Element))
		--: returns(elements.Element)
		local element_style, style_context = get_element_style(prepared_style_sheet, "item", nil), create_style_context("item", nil, surroundings, path .. "/" .. element_trees.path_component_from_key(key), is_disabled, state_names)
		style_context.is_selected_or_checked, style_context.is_open = is_checked, overlay_element ~= nil
		local active_conditions, deferred_conditions = evaluate_conditions(element_style, style_context)
		local text_style = derive_text_style(surroundings.inherited_text_style, get_resolved_rule(element_style, active_conditions))
		local children = { { discriminator = "text", text = text, style = styler.get_layout_text_style(text_style, font_family), color = text_style.text_color.value, text_halo = text_style.text_halo, should_fill_width = true, is_single_line = is_single_line } }
		--: is(children, List(elements.Element))
		if symbol_name then
			children[2] = create_symbol_element(symbol_name ~= "" and symbol_name or nil, text_style)
			children = { { discriminator = "group", layout_manager = get_line_layout(ICON_GAP_EM * text_style.font_size_rem * em_px, 1, 2), children = children } }
		end
		children[#children + 1] = overlay_element
		return create_box(element_style, active_conditions, deferred_conditions, text_style, { key = key, control = control, child_style_names = NO_STYLE_NAMES, is_vertically_centered = true, children = children })
	end

	-- Returns the element of an open menu, which is above everything else. path: that of the element that the menu belongs to.
	local function create_menu_element(prepared_style_sheet, surroundings, menu, path)
		--: is(prepared_style_sheet, Dress)
		--: is(surroundings, ElementSurroundings)
		--: is(menu, menus.Menu)
		--: is(path, String)
		--: returns(elements.Element)
		path = path .. "/menu"
		local element_style, style_context = get_element_style(prepared_style_sheet, "menu", nil), create_style_context("menu", nil, surroundings, path, false, nil)
		local active_conditions, deferred_conditions = evaluate_conditions(element_style, style_context)
		local rule = get_resolved_rule(element_style, active_conditions)
		local inside, children, names = { inherited_text_style = derive_text_style(surroundings.inherited_text_style, rule), path = path .. "/all/all", style_context = style_context }, {}, {}
		--: is(inside, ElementSurroundings)
		--: is(children, List(elements.Element))
		--: is(names, List(String))
		for _, item in ipairs(menu.items()) do
			if item.has_separator_above then
				local other_element_style = get_element_style(prepared_style_sheet, "separator", nil)
				local bits, may_be = evaluate_conditions(other_element_style, create_style_context("separator", nil, inside, "", false, nil))
				local text_style = derive_text_style(inside.inherited_text_style, get_resolved_rule(other_element_style, bits))
				children[#children + 1], names[#names + 1] = create_box(other_element_style, bits, may_be, text_style, { key = "before " .. item.key, control = { role = "separator" }, child_style_names = NO_STYLE_NAMES, children = {} }), "separator"
			end
			local sub = item.list_submenu_items and menu:get_submenu(item)
			local below = sub and sub:get_open_state() and create_menu_element(prepared_style_sheet, inside, sub, inside.path .. "/" .. element_trees.path_component_from_key(item.key)) or nil
			local mark = sub and "beside" or item.checked_state and (item.checked_state == "true" and "tick" or "") or nil
			children[#children + 1], names[#names + 1] = create_item_element(prepared_style_sheet, inside, inside.path, item.key, item.name, mark, menu:get_item_control(item),
				item.is_disabled or false, item.checked_state == "true", below, nil, false, item.state_names), "item"
		end
		local _, x, y = menu:get_open_state()
		local function away()
			menu:close()
			return false
		end
		local bar = get_scroll_bar_state(path)
		return styler.create_scrolling_box(element_style, active_conditions, deferred_conditions, inside.inherited_text_style, { key = "menu", control = menu:get_menu_control(), is_blending_isolated = prepared_style_sheet.has_blend_modes, has_side_padding = false, is_limited_to_available_width = true, scroll_bar_state = bar,
			scroll_bar_thumb = create_scroll_bar_thumb(menu.o.name, bar, inside.inherited_text_style, path),
			scrolling_view = elements.create_single_element_view(create_box(get_inner_style(prepared_style_sheet, rule), 0, 0, inside.inherited_text_style, { child_style_names = names, children = children }), layout_functions.scrolling_list_layout, bar, true),
			-- A press outside of the menu only closes it.
			overlay = { measure_and_place = menu.parent_menu and layout_functions.place_beside or x and y and layout_functions.create_placement_at_point(x, y) or layout_functions.place_below, on_outside_press = not menu.parent_menu and away or nil } })
	end

	-- Fields and choices -----------------------------------------------------------------------------

	--: SearchableSection = { accessible_name = String, document_name = Optional(String), searchable_content = search_bars.SearchableContent }
	local search_bar, field_searches = search_bars.new(options.ui_state), weak_map() --: is(field_searches, Map(text_fields.Field, search_bars.SearchableContent))
	local function get_field_search(field)
		--: is(field, text_fields.Field)
		--: returns(search_bars.SearchableContent)
		local searchable_content = field_searches[field]
		if searchable_content then return searchable_content end
		local new = field_search.new(field, options.ui_state:get_timer_queue()) --: is(new, search_bars.SearchableContent)
		field_searches[field] = new
		return new
	end
	local function open_field_search(accessible_name, field, mode)
		--: is(accessible_name, String); is(field, text_fields.Field); is(mode, text_fields.SearchMode)
		--: returns()
		search_bar:open(accessible_name, get_field_search(field), mode)
	end

	local function create_field_element(prepared_style_sheet, surroundings, page_element, fills_page)
		--: is(prepared_style_sheet, Dress)
		--: is(surroundings, ElementSurroundings)
		--: is(page_element, page_descriptions.FieldElement)
		--: is(fills_page, Boolean)
		--: returns(elements.Element)
		local field, path = page_element.text_field, surroundings.path .. "/" .. element_trees.path_component_from_key(page_element.key)
		local several = field.edited_text.multiline
		local element_style = get_element_style(prepared_style_sheet, "field", page_element.style_rule)
		local active_conditions, deferred_conditions = evaluate_conditions(element_style, create_style_context("field", page_element.style_rule, surroundings, path .. (several and "/all/all" or "") .. "/field", false, page_element.state_names))
		local rule = get_resolved_rule(element_style, active_conditions)
		local text_style = derive_text_style(surroundings.inherited_text_style, rule)
		local style = styler.get_layout_text_style(text_style, page_element.font_family, page_element.tab_width, page_element.should_indent_wrapped_lines)
		local editor = text_field_renderer.prepare_editor(field, style)
		if several and not field.edited_text.password then field.open_search = function(how) open_field_search(page_element.accessible_name, field, how) end end
		local selection, selection_line = style_sheets.compute_selection_colors(text_style.text_color.value, text_style.text_halo and text_style.text_halo.color)
		if rule.selected_text_background_color then selection, selection_line = rule.selected_text_background_color.value, rule.selected_text_outline_color and rule.selected_text_outline_color.value or nil end
		-- Only lines that don't wrap need a horizontal scroll bar.
		local across = several and page_element.display_options and not page_element.display_options.should_wrap_lines and get_scroll_bar_state(path .. "/across") or nil
		local text = { discriminator = "text", key = "field", text = several and "" or field.edited_text:text(), style = style, color = text_style.text_color.value, text_halo = text_style.text_halo, editor = editor,
			editor_revision = field:get_edit_revision(), highlight_revision = field:get_highlight_revision(), highlight_colors = field.live_highlighting and (page_element.highlight_colors or code_colors.get_syntax_colors(text_style.text_color.value)) or nil, selection_color = selection, selection_outline_color = selection_line, caret_color = field:is_editable() and text_style.text_color.value or nil, horizontal_scroll_bar = across, display_options = several and page_element.display_options or nil, line_number_color = several and page_element.has_line_numbers and window_styles.apply_opacity(text_style.text_color.value, 0.6) or nil,
			control = text_field_renderer.create_text_field_control({ accessible_name = page_element.accessible_name, text_field = field, on_editing_ended = page_element.on_editing_ended }) }
		--: is(text, elements.Element)
		local own = { style.size * MIN_FIELD_WIDTH_EM, style.size * FIELD_WIDTH_EM }
		if not several then
			return create_box(element_style, active_conditions, deferred_conditions, text_style, { key = page_element.key, child_style_names = NO_STYLE_NAMES, is_vertically_centered = true, is_merged_with_inner_control = true, intrinsic_widths = own, children = { text } })
		end
		local bar = get_scroll_bar_state(path)
		return styler.create_scrolling_box(element_style, active_conditions, deferred_conditions, text_style, { key = page_element.key, is_merged_with_inner_control = true, intrinsic_widths = own, has_side_padding = false, scroll_bar_state = bar, default_height = not fills_page and style.size * MULTILINE_FIELD_HEIGHT_EM or nil,
			scrolling_view = elements.create_single_element_view(create_box(get_inner_style(prepared_style_sheet, rule), 0, 0, text_style, { child_style_names = NO_STYLE_NAMES, children = { text } }), layout_functions.single_item_layout, bar, false, fills_page and prepared_style_sheet.style_sheet or nil),
			scroll_bar_thumb = create_scroll_bar_thumb(page_element.accessible_name, bar, text_style, path), bottom_scroll_bar_thumb = across and create_scroll_bar_thumb(page_element.accessible_name, across, text_style, path, true) })
	end

	-- Returns the box of a checkbox or radio button. symbol_name: nil if it isn't checked. path: that of the control it belongs to.
	local function create_tick_box(prepared_style_sheet, surroundings, path, symbol_name, is_disabled, is_checked, state_names)
		--: is(prepared_style_sheet, Dress)
		--: is(surroundings, ElementSurroundings)
		--: is(path, String)
		--: is(symbol_name, Optional(String))
		--: is(is_disabled, Boolean)
		--: is(is_checked, Boolean)
		--: is(state_names, List(String))
		--: returns(elements.Element)
		local element_style, style_context = get_element_style(prepared_style_sheet, "box", nil), create_style_context("box", nil, surroundings, path, is_disabled, state_names)
		style_context.is_selected_or_checked = is_checked
		local active_conditions, deferred_conditions = evaluate_conditions(element_style, style_context)
		local text_style = derive_text_style(surroundings.inherited_text_style, get_resolved_rule(element_style, active_conditions))
		local size = CHECKBOX_SIZE_EM * text_style.font_size_rem * em_px
		return styler.create_square_box(element_style, active_conditions, deferred_conditions, text_style, size, { discriminator = "drawing", width = 0, height = 0, draw = symbol_name and get_symbol_draw_function(symbol_name) or draw_nothing, draw_arguments = { text_style.text_color.value, text_style.text_halo and text_style.text_halo.color or 0 } })
	end

	-- A checkbox or radio button with its label.
	--: CheckboxOptions = {
	--:   key = String, text = String, style_rule = Optional(style_sheets.StyleRule), state_names = List(String), symbol_name = Optional(String), is_checked = Boolean,
	--:   is_disabled = Boolean, control = controls.ControlProperties,
	--: }
	local function create_checkbox_element(prepared_style_sheet, surroundings, checkbox_options)
		--: is(prepared_style_sheet, Dress)
		--: is(surroundings, ElementSurroundings)
		--: is(checkbox_options, CheckboxOptions)
		--: returns(elements.Element)
		local element_style, path = get_element_style(prepared_style_sheet, "check", checkbox_options.style_rule), surroundings.path .. "/" .. element_trees.path_component_from_key(checkbox_options.key)
		local style_context = create_style_context("check", checkbox_options.style_rule, surroundings, path, checkbox_options.is_disabled, checkbox_options.state_names)
		style_context.is_selected_or_checked = checkbox_options.is_checked
		local active_conditions, deferred_conditions = evaluate_conditions(element_style, style_context)
		local rule = get_resolved_rule(element_style, active_conditions)
		local inside = { inherited_text_style = derive_text_style(surroundings.inherited_text_style, rule), path = path, style_context = style_context }
		--: is(inside, ElementSurroundings)
		local children, names = { create_tick_box(prepared_style_sheet, inside, path, checkbox_options.symbol_name, checkbox_options.is_disabled, checkbox_options.is_checked, checkbox_options.state_names), create_text_element(checkbox_options.text, inside.inherited_text_style, nil, nil) }, { "box", "text" }
		--: is(children, List(elements.Element))
		--: is(names, List(String))
		if not rule.layout then
			children, names = { { discriminator = "group", layout_manager = get_line_layout(ICON_GAP_EM * inside.inherited_text_style.font_size_rem * em_px, 2, nil), children = children } }, NO_STYLE_NAMES
		end
		return create_box(element_style, active_conditions, deferred_conditions, inside.inherited_text_style, { key = checkbox_options.key, control = checkbox_options.control, child_style_names = names, is_vertically_centered = true, children = children })
	end

	local slider_layouts = {} --: is(slider_layouts, Map(Number, elements.LayoutManager))
	local function get_slider_layout(size)
		--: is(size, Number)
		--: returns(elements.LayoutManager)
		local known = slider_layouts[size]
		if known then return known end
		local layout_manager = { measure_intrinsic_widths = function() return MIN_FIELD_WIDTH_EM * size, FIELD_WIDTH_EM * size end, place_children = function(children, room)
			local height = SLIDER_HEIGHT_EM * size
			children.get_child(1):measure(room.width, height)
			children.get_child(1):set_position(0, 0)
			return room.width, height
		end } --: is(layout_manager, elements.LayoutManager)
		slider_layouts[size] = layout_manager
		return layout_manager
	end
	local function create_slider_element(prepared_style_sheet, surroundings, page_element)
		--: is(prepared_style_sheet, Dress); is(surroundings, ElementSurroundings); is(page_element, page_descriptions.SliderElement)
		--: returns(elements.Element)
		local path = surroundings.path .. "/" .. element_trees.path_component_from_key(page_element.key)
		local element_style = get_element_style(prepared_style_sheet, "range", page_element.style_rule)
		local active_conditions, deferred_conditions = evaluate_conditions(element_style, create_style_context("range", page_element.style_rule, surroundings, path, page_element.is_disabled or false, page_element.state_names))
		local text_style = derive_text_style(surroundings.inherited_text_style, get_resolved_rule(element_style, active_conditions))
		local size, set_value, value = text_style.font_size_rem * em_px, page_element.set_value, page_element.value
		local control = { role = "slider", name = page_element.accessible_name, value_text = page_element.value_text, is_disabled = page_element.is_disabled, is_focusable = true, cursor_shape = "pointer", on_pointer_input = function(p)
			if page_element.is_disabled or p.discriminator ~= "press" and p.discriminator ~= "move" and p.discriminator ~= "release" or p.discriminator == "press" and p.button ~= "left" then return false end
			if p.discriminator ~= "move" or p.button == "left" then set_value(toolbars.value_from_pointer_input(p), p.discriminator ~= "release") end
			return true
		end, on_key = function(e)
			local by = e.key_name == "left" and (is_right_to_left and 0.01 or -0.01) or e.key_name == "right" and (is_right_to_left and -0.01 or 0.01) or nil
			local to = e.key_name == "home" and 0 or e.key_name == "end" and 1 or by and max(0, min(1, value + by))
			if page_element.is_disabled or not to or e.is_ctrl_pressed or e.is_alt_pressed or e.is_shift_pressed then return false end
			set_value(to, false)
			return true
		end } --: is(control, controls.ControlProperties)
		local color, wave, live = text_style.text_color.value, page_element.waveform, page_element.get_live_value
		local drawing = { discriminator = "drawing", width = 0, height = 0, draw = wave and toolbars.get_waveform_draw_function(wave) or toolbars.draw_slider, draw_arguments = { value, color, window_styles.apply_opacity(color, 0.3), text_style.text_halo and text_style.text_halo.color or 0 } } --: is(drawing, elements.Element)
		if live then drawing = toolbars.create_live_slider_drawing(live, wave, { color, window_styles.apply_opacity(color, 0.3), text_style.text_halo and text_style.text_halo.color or 0 }) end
		return create_box(element_style, active_conditions, deferred_conditions, text_style, { key = page_element.key, control = control, child_style_names = NO_STYLE_NAMES, is_vertically_centered = true, intrinsic_widths = { size * MIN_FIELD_WIDTH_EM, size * FIELD_WIDTH_EM }, children = { { discriminator = "group", layout_manager = get_slider_layout(size), children = { drawing } } } })
	end

	-- args: the value, its color, the color of the rest, that of the outline or 0, and the thickness of the bar.
	local function draw_meter(list, w, h, args)
		local value, color, line, outline, thick = args[1] or 0, args[2] or 0, args[3] or 0, args[4] or 0, args[5] or 0
		local y, filled = h / 2 - thick / 2, w * max(0, min(1, value))
		if outline ~= 0 then list:round_rect(-1.5, y - 1.5, w + 3, thick + 3, thick / 2 + 1.5, outline) end
		list:round_rect(0, y, w, thick, thick / 2, line)
		-- A value that is too small for round ends must still be visible.
		if filled > 0 then list:round_rect(is_right_to_left and w - max(thick, filled) or 0, y, max(thick, filled), thick, thick / 2, color) end
	end
	--: is(draw_meter, elements.DrawFunction)
	-- Has the same height as a slider, so that lines with one or the other have the same height. It can't be pressed or focused.
	local function create_meter_element(prepared_style_sheet, surroundings, page_element)
		--: is(prepared_style_sheet, Dress); is(surroundings, ElementSurroundings); is(page_element, page_descriptions.MeterElement)
		--: returns(elements.Element)
		local path = surroundings.path .. "/" .. element_trees.path_component_from_key(page_element.key)
		local element_style = get_element_style(prepared_style_sheet, "meter", page_element.style_rule)
		local active_conditions, deferred_conditions = evaluate_conditions(element_style, create_style_context("meter", page_element.style_rule, surroundings, path, false, page_element.state_names))
		local text_style = derive_text_style(surroundings.inherited_text_style, get_resolved_rule(element_style, active_conditions))
		local size, color = text_style.font_size_rem * em_px, text_style.text_color.value
		local control = { role = "meter", name = page_element.accessible_name, value_text = tostring(max(0, min(1, page_element.value))) } --: is(control, controls.ControlProperties)
		local drawing = { discriminator = "drawing", width = 0, height = 0, draw = draw_meter, draw_arguments = { page_element.value, color, window_styles.apply_opacity(color, 0.3), text_style.text_halo and text_style.text_halo.color or 0, METER_THICKNESS_EM * size } } --: is(drawing, elements.Element)
		return create_box(element_style, active_conditions, deferred_conditions, text_style, { key = page_element.key, control = control, child_style_names = NO_STYLE_NAMES, is_vertically_centered = true, intrinsic_widths = { size * MIN_FIELD_WIDTH_EM, size * FIELD_WIDTH_EM }, children = { { discriminator = "group", layout_manager = get_slider_layout(size), children = { drawing } } } })
	end

	-- Layouts for a text and a symbol. The text gets the space that the symbol doesn't need, and is cut off if it doesn't fit.
	local select_button_layouts = {}
	--: is(select_button_layouts, Map(Number, elements.LayoutManager))
	local function get_select_button_layout(size)
		--: is(size, Number)
		--: returns(elements.LayoutManager)
		local known = select_button_layouts[size]
		if known then return known end
		local apart = 2 * control_symbols.get_symbol("down", is_right_to_left).size_em * size
		local layout_manager = { measure_intrinsic_widths = function() return apart, apart end, place_children = function(children, room)
			local text, mark = children.get_child(1), children.get_child(2)
			local width = max(0, room.width - apart)
			local _, height = text:measure(width, nil)
			local mw, mh = mark:measure(apart, nil)
			text:set_position(is_right_to_left and apart or 0, 0)
			mark:set_position(is_right_to_left and 0 or room.width - mw, (height - mh) / 2)
			return room.width, height
		end }
		--: is(layout_manager, elements.LayoutManager)
		select_button_layouts[size] = layout_manager
		return layout_manager
	end

	local function create_choice_element(prepared_style_sheet, surroundings, page_element)
		--: is(prepared_style_sheet, Dress)
		--: is(surroundings, ElementSurroundings)
		--: is(page_element, page_descriptions.SingleChoiceElement)
		--: returns(elements.Element)
		local path, source = surroundings.path .. "/" .. element_trees.path_component_from_key(page_element.key), page_element.item_source
		local spread = page_descriptions.shows_all_options(page_element, prepared_style_sheet.style_sheet)
		local kind = spread and "choices" or "one_of"
		local element_style, style_context = get_element_style(prepared_style_sheet, kind, page_element.style_rule), create_style_context(kind, page_element.style_rule, surroundings, path, page_element.is_disabled, page_element.state_names)
		local cached = cached_selects[path]
		style_context.is_open = cached ~= nil and not spread and cached.select:is_open()
		local active_conditions, deferred_conditions = evaluate_conditions(element_style, style_context)
		local rule = get_resolved_rule(element_style, active_conditions)
		local inside = { inherited_text_style = derive_text_style(surroundings.inherited_text_style, rule), path = path, style_context = style_context }
		--: is(inside, ElementSurroundings)
		if not cached then
			local function now()
				--: returns(page_descriptions.SingleChoiceElement)
				local one = cached_selects[path]
				return one and one.page_element or page_element
			end
			-- These functions read the current source and value each time.
			local whole = { count_items = function() return now().item_source.count_items() end, find_key_at = function(i) return now().item_source.find_key_at(i) end,
				find_index_of = function(key) return now().item_source.find_index_of(key) end, get_name = function(key) return now().item_source.get_name(key) end, get_font_family = function(key)
					local letters = now().item_source.get_font_family
					return letters and letters(key) or nil
				end }
			--: is(whole, controls.ItemSource)
			local cached_select = { page_element = page_element, radio_group = radios.new(), scroll_bar_state = scroll_bars.new(), create_option_element = function() return create_empty_element() end, prepared_style_sheet = prepared_style_sheet, inherited_text_style = inside.inherited_text_style, style_context = style_context, selected_key = nil,
				select = selects.new({ name = page_element.accessible_name, item_source = whole, source_queries = item_query_queue:create_queries_for_source(whole), get_selected_key = function() return now().selected_key end,
					on_key_selected = function(key) now().set_selected_key(key) end, is_disabled = function() return now().is_disabled == true end }) }
			--: is(cached_select, CachedSelect)
			cached_selects[path] = cached_select
			cached = cached_selects[path]
		end
		cached.page_element, cached.select.o.name = page_element, page_element.accessible_name
		if spread then
			local o = { name = page_element.accessible_name, source = source, selected_key = page_element.selected_key, on_value_changed = page_element.set_selected_key, disabled = page_element.is_disabled, is_right_to_left = is_right_to_left }
			--: is(o, radios.RadioGroupOptions)
			local children, names = {}, {}
			--: is(children, List(elements.Element))
			--: is(names, List(String))
			for i = 1, source.count_items() do
				local key = source.find_key_at(i)
				if key then
					local chosen = page_element.selected_key == key
					children[#children + 1], names[#names + 1] = create_checkbox_element(prepared_style_sheet, inside, { key = key, text = source.get_name(key), style_rule = nil, state_names = { "one" }, symbol_name = chosen and "dot" or nil,
						is_checked = chosen, is_disabled = page_element.is_disabled or false, control = cached.radio_group:get_radio_control(o, key) }), "check"
				end
			end
			return create_box(element_style, active_conditions, deferred_conditions, inside.inherited_text_style, { key = page_element.key, control = cached.radio_group:get_group_control(o), child_style_names = names, should_keep_content_height = true, children = children })
		end
		local text_style, select = inside.inherited_text_style, cached.select
		local shows = { discriminator = "text", text = page_element.selected_key and source.get_name(page_element.selected_key) or "", style = styler.get_layout_text_style(text_style, page_element.selected_key and source.get_font_family and source.get_font_family(page_element.selected_key) or nil), color = text_style.text_color.value, text_halo = text_style.text_halo, should_fill_width = true, is_single_line = true }
		--: is(shows, elements.Element)
		local children = { { discriminator = "group", layout_manager = get_select_button_layout(text_style.font_size_rem * em_px), children = { shows, create_symbol_element("down", text_style) } } }
		--: is(children, List(elements.Element))
		if select:is_open() then
			local over = path .. "/options"
			local menu, menu_near = get_element_style(prepared_style_sheet, "menu", nil), create_style_context("menu", nil, inside, over, false, nil)
			local bits, may_be = evaluate_conditions(menu, menu_near)
			local menu_rule = get_resolved_rule(menu, bits)
			local within = { inherited_text_style = derive_text_style(text_style, menu_rule), path = over, style_context = menu_near }
			--: is(within, ElementSurroundings)
			if cached.prepared_style_sheet ~= prepared_style_sheet or cached.inherited_text_style ~= within.inherited_text_style or cached.selected_key ~= page_element.selected_key or cached.style_context.element_kind ~= "menu" then
				cached.prepared_style_sheet, cached.inherited_text_style, cached.style_context, cached.selected_key = prepared_style_sheet, within.inherited_text_style, menu_near, page_element.selected_key
				cached.create_option_element = function(key)
					local option_control = select:get_option_control(key)
					local element = create_item_element(prepared_style_sheet, within, over .. "/view", key, select.source.get_name(key), option_control.is_selected and "tick" or "", option_control, false, option_control.is_selected == true, nil, select.source.get_font_family and select.source.get_font_family(key) or nil, true)
					element.key = nil
					return element
				end
			end
			local fill = scrolling_layouts[menu_rule] or layout_functions.create_scrolling_grid_layout(nil, 0, (menu_rule.padding_top_rem or menu_rule.padding_block_rem or 0) * em_px, (menu_rule.padding_bottom_rem or menu_rule.padding_block_rem or 0) * em_px)
			scrolling_layouts[menu_rule] = fill
			children[2] = styler.create_scrolling_box(menu, bits, may_be, within.inherited_text_style, { key = "options", has_side_padding = true, scroll_bar_state = cached.scroll_bar_state, max_height = MAX_OPTION_LIST_HEIGHT_EM * em_px,
				scrolling_view = { discriminator = "view", key = "view", item_source = select.source, create_item_element = cached.create_option_element, scrolling_layout = fill, scroll_bar_state = cached.scroll_bar_state, should_fit_content = true,
					control = select:get_list_control() }, scroll_bar_thumb = create_scroll_bar_thumb(page_element.accessible_name, cached.scroll_bar_state, within.inherited_text_style, over),
				overlay = { measure_and_place = layout_functions.place_below, on_outside_press = function()
					select:close()
					return false
				end } })
		end
		return create_box(element_style, active_conditions, deferred_conditions, text_style, { key = page_element.key, control = select:get_button_control(), child_style_names = NO_STYLE_NAMES, is_vertically_centered = true, children = children,
			intrinsic_widths = { text_style.font_size_rem * em_px * MIN_FIELD_WIDTH_EM, text_style.font_size_rem * em_px * FIELD_WIDTH_EM }, reserved_width = 2 * control_symbols.get_symbol("down", is_right_to_left).size_em * text_style.font_size_rem * em_px })
	end

	-- Planes -----------------------------------------------------------------------------------------

	-- Returns the element with the picture of a plane, as large as the available space.
	local function create_plane_picture(page_element)
		--: is(page_element, page_descriptions.PlaneElement)
		--: returns(elements.Element)
		local name = page_element.picture_name
		if not name then return create_empty_element() end
		local large, cached_plane_picture = options.find_large_image and options.find_large_image(name), cached_plane_pictures[name]
		local image = not large and (styler.find_picture(name) or error("nobody handed over the picture " .. name, 0)) or nil
		if not cached_plane_picture or cached_plane_picture.large_image ~= large or cached_plane_picture.image ~= image then
			local function draw(list, w, h, _, status)
				local seen, scale = status.visible_box, status.pixels_per_unit
				if large and seen and scale then large:draw(list, w, h, seen, scale)
				elseif image then list:shape({ x = 0, y = 0, width = w, height = h }, { discriminator = "image", image = image, x = 0, y = 0, width = w, height = h }) end
			end
			--: is(draw, elements.DrawFunction)
			cached_plane_picture = { large_image = large, image = image, draw = draw }
			--: is(cached_plane_picture, CachedPlanePicture)
			cached_plane_pictures[name] = cached_plane_picture
		end
		local version = 0
		if large then
			large.changes:read("")
			version = large.changes.version
		end
		return { discriminator = "drawing", width = 0, height = 0, needs_visible_box = large ~= nil, draw_arguments = { version }, draw = cached_plane_picture.draw }
	end

	-- Returns a text that is different if rows and marks have to be created again for another reason than what they read: the state of the
	-- elements around them.
	local function compute_context_signature(context)
		--: is(context, Optional(Near))
		--: returns(String)
		local out = ""
		while context do
			out = out .. context.element_kind .. " " .. (context.style_name or "") .. (context.is_disabled and " off" or "") .. " " .. table.concat(context.state_names or NO_STYLE_NAMES, " ") .. "/"
			context = context.parent_context
		end
		return out
	end

	-- Returns the element with the picture and the marks of a plane. path: that of the whole plane.
	local function create_plane_content(plane, path)
		--: is(plane, CachedPlane)
		--: is(path, String)
		--: returns(elements.Element)
		local page_element, prepared_style_sheet, list = plane.page_element, plane.prepared_style_sheet, plane.page_element.list_box
		local children, places, area = { create_plane_picture(page_element) }, {}, page_element.plane_view:get_visible_selected_area()
		--: is(children, List(elements.Element))
		--: is(places, List(zoomable_planes.PlaneArea))
		local overlay = page_element.overlay
		if overlay then children[2], places[1] = { discriminator = "drawing", key = "over", width = 0, height = 0, draw = overlay.draw, draw_arguments = { overlay.version }, needs_visible_box = overlay.needs_visible_box }, { x = 0, y = 0, width = page_element.content_width, height = page_element.content_height } end
		local scale = page_element.placed_elements and page_element.placed_elements[1] and page_element.plane_view:get_scale() or 1
		for _, placed_element in ipairs(page_element.placed_elements or {}) do
			local inside = { placed_element.element } --: is(inside, List(elements.Element))
			-- An empty element covers the one behind it (ui.input), so that the pointer is over the plane.
			if not placed_element.takes_pointer then inside[2] = { discriminator = "group", key = "cover", is_hover_tracked = true, layout_manager = FILL_LAYOUT, children = {} } end
			-- Lay it out at 100 % and scale the result, so that zooming doesn't change how text wraps.
			local whole = { discriminator = "group", key = "whole", layout_manager = FILL_LAYOUT, clip_border = { border_width_px = 0, corner_radius_px = 0 }, effects = scale ~= 1 and { scale = scale } or nil, children = inside } --: is(whole, elements.Element)
			children[#children + 1], places[#places + 1] = { discriminator = "group", key = "held " .. placed_element.key, layout_manager = create_centered_layout(placed_element.width, placed_element.height), should_block_key_propagation = true, children = { whole } }, { x = placed_element.x, y = placed_element.y, width = placed_element.width, height = placed_element.height }
		end
		for _, mark in ipairs(page_element.marks or {}) do
			local element_style = get_element_style(prepared_style_sheet, "mark", mark.style_rule)
			local style_context = { element_kind = "mark", style_name = mark.style_rule and mark.style_rule.name, path = path .. "/" .. element_trees.path_component_from_key(mark.key), is_selected_or_checked = list ~= nil and list.list_options.list_selection:is_key_selected(mark.key), is_open = false,
				is_disabled = false, state_names = mark.state_names, parent_context = plane.style_context }
			--: is(style_context, Near)
			local active_conditions, deferred_conditions = evaluate_conditions(element_style, style_context)
			local text_style, written, inside = derive_text_style(plane.inherited_text_style, get_resolved_rule(element_style, active_conditions)), mark.text, {} --: is(inside, List(elements.Element))
			if written and written ~= "" then inside[1] = { discriminator = "text", text = written, style = styler.get_layout_text_style(text_style, nil), color = text_style.text_color.value, text_halo = text_style.text_halo, should_fill_width = true, is_single_line = true } end
			children[#children + 1], places[#places + 1] = create_box(element_style, active_conditions, deferred_conditions, text_style, { key = mark.key, child_style_names = NO_STYLE_NAMES, children = inside }),
				{ x = mark.x, y = mark.y, width = mark.width, height = mark.height }
		end
		if area then
			local element_style = get_element_style(prepared_style_sheet, "draft", nil)
			local active_conditions, deferred_conditions = evaluate_conditions(element_style, { element_kind = "draft", path = path .. "/draft", is_selected_or_checked = false, is_open = false, is_disabled = false, parent_context = plane.style_context })
			children[#children + 1], places[#places + 1] = create_box(element_style, active_conditions, deferred_conditions, derive_text_style(plane.inherited_text_style, get_resolved_rule(element_style, active_conditions)), { child_style_names = NO_STYLE_NAMES, children = {} }), area
		end
		local texts = {}
		--: is(texts, List(String))
		for i, at in ipairs(places) do texts[i] = ("%g %g %g %g"):format(at.x, at.y, at.width, at.height) end
		local text = table.concat(texts, "\n")
		-- Only create a new layout if the positions have changed.
		if plane.placement_signature ~= text then plane.placement_signature, plane.content_layout = text, layout_functions.create_plane_content_layout(places, page_element.content_width, page_element.content_height) end
		return { discriminator = "group", layout_manager = plane.content_layout, children = children }
	end

	-- Returns a text that identifies the positions of the elements on a plane.
	local function describe_placed_elements(placed_elements)
		--: is(placed_elements, Optional(List(zoomable_planes.PlacedElement)))
		--: returns(String)
		local parts = {} --: is(parts, List(String))
		for i, placed_element in ipairs(placed_elements or {}) do parts[i] = ("%s\0%g %g %g %g %s"):format(placed_element.key, placed_element.x, placed_element.y, placed_element.width, placed_element.height, placed_element.takes_pointer and "1" or "0") end
		return table.concat(parts, "\0")
	end

	-- Returns a text that identifies the positions and the appearance of marks.
	local function describe_marks(marks)
		--: is(marks, Optional(List(zoomable_planes.PlaneMark)))
		--: returns(String)
		local parts = {}
		--: is(parts, List(String))
		for i, mark in ipairs(marks or {}) do
			parts[i] = ("%s\0%s\0%s\0%g %g %g %g\0%s"):format(mark.key, mark.style_rule and mark.style_rule.name or "", table.concat(mark.state_names or NO_STYLE_NAMES, " "), mark.x, mark.y, mark.width, mark.height, mark.text or "")
		end
		return table.concat(parts, "\0")
	end

	-- Style rules of planes with their picture layers. The same list always gives the same rule, because other caches use rules as keys.
	local plane_style_rules = weak_map() --: is(plane_style_rules, Map(List(style_sheets.PictureLayer), style_sheets.StyleRule))
	local function get_plane_style_rule(page_element)
		--: is(page_element, page_descriptions.PlaneElement)
		--: returns(Optional(style_sheets.StyleRule))
		local fills = page_element.background_images
		if not fills or #fills == 0 then return page_element.style_rule end
		local rule = plane_style_rules[fills]
		if rule then return rule end
		local behind = {} --: is(behind, List(style_sheets.BackgroundLayer))
		for i, picture in ipairs(fills) do behind[i] = picture end
		local new = style_sheets.merge_rules(page_element.style_rule, { background_layers = behind })
		new.name = page_element.style_rule and page_element.style_rule.name
		plane_style_rules[fills] = new
		return new
	end

	local function create_plane_element(prepared_style_sheet, surroundings, page_element, fills_page)
		--: is(prepared_style_sheet, Dress)
		--: is(surroundings, ElementSurroundings)
		--: is(page_element, page_descriptions.PlaneElement)
		--: is(fills_page, Boolean)
		--: returns(elements.Element)
		local element_style, path = get_element_style(prepared_style_sheet, "plane", get_plane_style_rule(page_element)), surroundings.path .. "/" .. element_trees.path_component_from_key(page_element.key)
		local style_context = create_style_context("plane", page_element.style_rule, surroundings, path, false, page_element.state_names)
		local active_conditions, deferred_conditions = evaluate_conditions(element_style, style_context)
		local text_style, bar, cached, context_signature, given = derive_text_style(surroundings.inherited_text_style, get_resolved_rule(element_style, active_conditions)), get_scroll_bar_state(path), cached_planes[path], compute_context_signature(style_context), describe_marks(page_element.marks) .. (page_element.overlay and "\0\0" .. page_element.overlay.version or "") .. (page_element.placed_elements and "\0\0\0" .. describe_placed_elements(page_element.placed_elements) or "")
		if not cached or cached.page_element.plane_view ~= page_element.plane_view or cached.page_element.content_width ~= page_element.content_width or cached.page_element.content_height ~= page_element.content_height or cached.page_element.picture_name ~= page_element.picture_name or cached.page_element.list_box ~= page_element.list_box or cached.prepared_style_sheet ~= prepared_style_sheet
			or cached.inherited_text_style ~= text_style or cached.context_signature ~= context_signature then
			local plane, w, h, across = page_element.plane_view, page_element.content_width, page_element.content_height, cached and cached.horizontal_scroll_bar_state or scroll_bars.new()
			local cached_plane = { page_element = page_element, prepared_style_sheet = prepared_style_sheet, inherited_text_style = text_style, context_signature = context_signature, style_context = style_context, placement_signature = "", content_layout = layout_functions.create_plane_content_layout({}, w, h), horizontal_scroll_bar_state = across,
				scrolling_layout = layout_functions.scrolling_list_layout, compute_content_size = function(width, height) return plane:compute_scaled_size(w, h, { width = width, height = height }) end, create_content = create_empty_element }
			--: is(cached_plane, CachedPlane)
			cached_plane.scrolling_layout = layout_functions.create_plane_layout(plane, w, h, across, path .. "/all", function() return cached_plane.page_element end)
			cached_plane.create_content = function() return create_plane_content(cached_plane, path .. "/all/all") end
			cached_planes[path] = cached_plane
			cached = cached_planes[path]
		end
		cached.page_element, cached.style_context = page_element, style_context
		local view = elements.create_single_element_view(elements.create_part("all", cached.create_content, given), cached.scrolling_layout, bar, false)
		if view.discriminator == "view" then view.control, view.reports_content_height = page_element.plane_view:get_control(page_element), true else end
		local em_of = styler.get_layout_text_style(text_style).size
		return styler.create_scrolling_box(element_style, active_conditions, deferred_conditions, text_style, { key = page_element.key, is_merged_with_inner_control = true, is_focusable = true, has_side_padding = false, scroll_bar_state = bar, default_height = not fills_page and MULTILINE_FIELD_HEIGHT_EM * em_of or nil,
			intrinsic_widths = { 0, MAX_TABLE_HEIGHT_EM * em_px }, scrolling_view = view, scroll_bar_thumb = create_scroll_bar_thumb(page_element.accessible_name, bar, text_style, path),
			horizontal_scrolling = { has_overlaid_scroll_bars = page_element.plane_view.resizable_window ~= nil or page_element.plane_view.default_fit_mode ~= "whole", compute_content_size = cached.compute_content_size, scroll_bar_thumb = create_scroll_bar_thumb(page_element.accessible_name, cached.horizontal_scroll_bar_state, text_style, path, true) } })
	end

	local document_names_by_path = {}
	--: is(document_names_by_path, Map(String, String))
	-- Returns the documents and texts of a page that can be searched.
	local function list_searchable_sections(page)
		--: is(page, page_descriptions.Page)
		--: returns(List(SearchableSection))
		local documents, searchable_sections = options.get_document_view, {}
		--: is(searchable_sections, List(SearchableSection))
		local function look(all)
			--: is(all, List(page_descriptions.PageElement))
			--: returns()
			for _, el in ipairs(all) do
				if el.discriminator == "document" then
					local searched = documents and documents(el.document_name).searchable_content
					if searched then searchable_sections[#searchable_sections + 1] = { accessible_name = el.accessible_name, document_name = el.document_name, searchable_content = searched } end
				elseif el.discriminator == "field" then
					if el.text_field.edited_text.multiline and not el.text_field.edited_text.password then searchable_sections[#searchable_sections + 1] = { accessible_name = el.accessible_name, searchable_content = get_field_search(el.text_field) } end
				elseif el.discriminator == "group" then look(el.children)
				elseif el.discriminator == "unfold" then if el.is_open then look({ el.content }) end
				else end
			end
		end
		look({ page.main_element })
		if page.sidebar then look({ page.sidebar }) end
		look(page.header_elements)
		return searchable_sections
	end

	-- Returns the page, with the search bar while something in the page is being searched.
	local function get_page_with_search_bar()
		--: returns(page_descriptions.Page)
		local page = options.get_page()
		local bar = search_bar:create_search_bar(page.style_sheet)
		if not bar then return page end
		local is_there = false
		for _, searchable_section in ipairs(list_searchable_sections(page)) do is_there = is_there or searchable_section.searchable_content == search_bar.searchable_content end
		if not is_there then return page end
		local top = {}
		--: is(top, List(page_descriptions.PageElement))
		for i, header_element in ipairs(page.header_elements) do top[i] = header_element end
		top[#top + 1] = bar
		return { list_menu_items = page.list_menu_items, title = page.title, style_sheet = page.style_sheet, header_elements = top, main_element = page.main_element, sidebar = page.sidebar, dialogs = page.dialogs }
	end

	-- Opens the search bar for what is already being searched, or else for the document with the focus, or else for the first document.
	-- Returns whether there is one that can be searched. A text field with the focus opens the search bar itself (ui.text_commands).
	local function open_search(mode)
		--: is(mode, text_fields.SearchMode)
		--: returns(Boolean)
		local searchable_sections, at = list_searchable_sections(options.get_page()), options.ui_state:get_interaction_state().focused_path
		local searchable_section = searchable_sections[1]
		for _, el in ipairs(searchable_sections) do
			for path, name in pairs(document_names_by_path) do if name == el.document_name and at and text_operations.starts(at, path .. "/") then searchable_section = el end end
			if el.searchable_content == search_bar.searchable_content then searchable_section = el break end
		end
		if not searchable_section or mode ~= "find" and not searchable_section.searchable_content.editable_content then return false end
		search_bar:open(searchable_section.accessible_name, searchable_section.searchable_content, mode)
		return true
	end

	local function create_document_element(surroundings, page_element, fills_page)
		--: is(surroundings, ElementSurroundings); is(page_element, page_descriptions.DocumentElement); is(fills_page, Boolean)
		--: returns(elements.Element)
		local documents = options.get_document_view
		if not documents then error("nobody has said what the document " .. page_element.document_name .. " is", 0) end
		if page_element.style_rule then error("the document " .. page_element.document_name .. " looks as it says itself, not as a look does", 0) end
		local document_view, path = documents(page_element.document_name), surroundings.path .. "/" .. element_trees.path_component_from_key(page_element.key)
		document_names_by_path[path] = page_element.document_name
		if document_view.has_fixed_size then return { discriminator = "group", key = page_element.key, layout_manager = FIXED_SIZE_DOCUMENT_LAYOUT, children = { document_view:create_element("document", false) } } end
		return { discriminator = "group", key = page_element.key, layout_manager = fills_page and FULL_HEIGHT_DOCUMENT_LAYOUT or INLINE_DOCUMENT_LAYOUT, clip_border = { border_width_px = 0, corner_radius_px = 0 }, children = { document_view:create_element("document", not fills_page), create_scroll_bar_thumb(page_element.accessible_name, document_view.scroll_bar_state, surroundings.inherited_text_style, path) } }
	end

	-- Tables -----------------------------------------------------------------------------------------

	local create_page_element

	-- Returns the element of a table cell.
	local function create_cell_element(prepared_style_sheet, surroundings, cell, role)
		--: is(prepared_style_sheet, Dress)
		--: is(surroundings, ElementSurroundings)
		--: is(cell, page_descriptions.TableCell)
		--: is(role, String)
		--: returns(elements.Element)
		local name, page_element = cell.style_rule.name or "", cell.page_element
		if not page_element then
			local text = cell.text or ""
			return create_styled_text_element(prepared_style_sheet, surroundings, "cell", cell.style_rule, cell.state_names, name, text, { role = role, name = text })
		end
		local element_style, path = get_element_style(prepared_style_sheet, "cell", cell.style_rule), surroundings.path .. "/" .. element_trees.path_component_from_key(name)
		local style_context = create_style_context("cell", cell.style_rule, surroundings, path, false, cell.state_names)
		local active_conditions, deferred_conditions = evaluate_conditions(element_style, style_context)
		local text_style = derive_text_style(surroundings.inherited_text_style, get_resolved_rule(element_style, active_conditions))
		local within = { inherited_text_style = text_style, path = path, style_context = style_context }
		--: is(within, ElementSurroundings)
		local inside = create_page_element(prepared_style_sheet, within, page_element)
		if not element_style.needs_box and not element_style.is_hover_tracked then
			return { discriminator = "group", key = name, control = { role = role }, layout_manager = UNPADDED_LAYOUT, children = { inside } }
		end
		return create_box(element_style, active_conditions, deferred_conditions, text_style, { key = name, control = { role = role }, child_style_names = NO_STYLE_NAMES, children = { inside } })
	end

	-- path: that of the table's view.
	local function create_row_element(cached, path, id)
		--: is(cached, CachedTable)
		--: is(path, String)
		--: is(id, String)
		--: returns(elements.Element)
		local page_element, prepared_style_sheet = cached.page_element, cached.prepared_style_sheet
		local list, states = page_element.list_box, page_element.get_row_state_names
		local element_style = get_element_style(prepared_style_sheet, "row", page_element.row_style_rule)
		path = path .. "/" .. element_trees.path_component_from_key(id)
		local style_context = { element_kind = "row", style_name = page_element.row_style_rule and page_element.row_style_rule.name, path = path, is_selected_or_checked = list ~= nil and list.list_options.list_selection:is_key_selected(id), is_open = false, is_disabled = false,
			state_names = states and states(id), parent_context = cached.style_context }
		--: is(style_context, Near)
		local active_conditions, deferred_conditions = evaluate_conditions(element_style, style_context)
		local around, children, names = { inherited_text_style = derive_text_style(cached.inherited_text_style, get_resolved_rule(element_style, active_conditions)), path = path, style_context = style_context }, {}, {}
		--: is(around, ElementSurroundings)
		--: is(children, List(elements.Element))
		--: is(names, List(String))
		for i, cell in ipairs(page_element.create_row_cells(id, false)) do
			children[i], names[i] = create_cell_element(prepared_style_sheet, around, cell, list and "gridcell" or "cell"), cell.style_rule.name or ""
		end
		local control = list and list:get_row_control(id) or { role = "row", name = page_element.item_source.get_name(id) }
		--: is(control, controls.ControlProperties)
		if list and page_element.list_menu_items then
			local choice, menu = list.list_options.list_selection, cached.menu
			control.open_context_menu = function(p)
				-- As in file managers, a context menu outside of the selection is for the item under the pointer.
				if not choice:is_key_selected(id) then choice:set_selected_keys_and_activate_first({ id }) end
				cached.context_menu_row_key = id
				menu:open_at(p.x, p.y)
			end
			if menu:get_open_state() and cached.context_menu_row_key == id then children[#children + 1] = cached.menu_element end
		end
		return create_box(element_style, active_conditions, deferred_conditions, around.inherited_text_style, { control = control, child_style_names = names, children = children })
	end

	local function get_scrolling_layout(rule)
		--: is(rule, style_sheets.StyleRule)
		--: returns(elements.ScrollingLayout)
		local scrolling_layout, layout = scrolling_layouts[rule], rule.layout
		if scrolling_layout then return scrolling_layout end
		local top, bottom, fill = (rule.padding_top_rem or rule.padding_block_rem or 0) * em_px, (rule.padding_bottom_rem or rule.padding_block_rem or 0) * em_px, nil
		--: is(fill, Optional(elements.ScrollingLayout))
		if not layout then fill = layout_functions.create_scrolling_grid_layout(nil, 0, top, bottom)
		elseif layout.discriminator == "tiles" then fill = layout_functions.create_scrolling_grid_layout(layout.min_column_width_rem * em_px, (layout.gap_rem or 0) * em_px, top, bottom)
		elseif layout.discriminator == "down" then fill = layout_functions.create_scrolling_grid_layout(nil, (layout.gap_rem or 0) * em_px, top, bottom)
		else error("the lines of a table can be arranged as down or tiles, not as " .. layout.discriminator, 0) end
		scrolling_layouts[rule] = fill
		return fill
	end

	-- is_main: the table fills the page below the header.
	local function create_table_element(prepared_style_sheet, surroundings, page_element, is_main)
		--: is(prepared_style_sheet, Dress)
		--: is(surroundings, ElementSurroundings)
		--: is(page_element, page_descriptions.TableElement)
		--: is(is_main, Boolean)
		--: returns(elements.Element)
		local element_style, path = get_element_style(prepared_style_sheet, "table", page_element.style_rule), surroundings.path .. "/" .. element_trees.path_component_from_key(page_element.key)
		local style_context = create_style_context("table", page_element.style_rule, surroundings, path, false, page_element.state_names)
		local active_conditions, deferred_conditions = evaluate_conditions(element_style, style_context)
		local rule = get_resolved_rule(element_style, active_conditions)

		local text_style, context_signature, cached = derive_text_style(surroundings.inherited_text_style, rule), compute_context_signature(style_context), cached_tables[path]
		local bar = cached and cached.scroll_bar_state or scroll_bars.new()
		local scrolled = false
		if not is_main and not page_element.list_box then
			local from, to = bar:get_visible_range()
			scrolled = to - from < 1
		end
		local names = {}
		--: is(names, List(String))
		for i, column in ipairs(page_element.columns) do names[i] = column.name end
		local columns = table.concat(names, "\0")
		if not cached or cached.column_names_key ~= columns or cached.page_element.create_row_cells ~= page_element.create_row_cells or cached.page_element.row_style_rule ~= page_element.row_style_rule or cached.page_element.list_box ~= page_element.list_box or cached.prepared_style_sheet ~= prepared_style_sheet or cached.inherited_text_style ~= text_style
			or cached.context_signature ~= context_signature or cached.page_element.content_key ~= page_element.content_key or cached.page_element.item_source ~= page_element.item_source or cached.style_rule ~= rule then
			if is_main then style_sheets.validate_rule("main", element_style.conditional_rule.rule) end
			local menu = get_menu(path, page_element.accessible_name, function()
				local now = cached_tables[path]
				local items = now and now.page_element.list_menu_items
				return items and items() or {}
			end)
			local inside = path .. "/" .. element_trees.path_component_from_key(page_element.content_key or "rows")
			local function item(id)
				--: is(id, String)
				--: returns(elements.Element)
				local now = cached_tables[path]
				return now and create_row_element(now, inside, id) or create_text_element("", text_style, nil, nil)
			end
			-- A part, so that only this part is created again when another item becomes active.
			local list, fill = page_element.list_box, get_scrolling_layout(rule)
			local function view()
				--: returns(elements.Element)
				local control = list and list:get_grid_control() or { role = "table", name = page_element.accessible_name }
				--: is(control, controls.ControlProperties)
				control.column_names = names
				-- Gray is visible on every background on which text with a halo is readable.
				local line, halo = text_style.text_color.value, text_style.text_halo and text_style.text_halo.color
				local frame = list and list:create_selection_frame(halo and 0x50808080 or line % 2 ^ 24 + 0x28 * 2 ^ 24, line, halo)
				if frame then frame.can_start_in_items = not (rule.layout and rule.layout.discriminator == "tiles") end
				control.selection_frame = frame
				-- A scroll request that came together with other content, such as when undo ends a search.
				local now = cached_tables[path]
				if now then
					control.should_reveal_active_item = now.revealed_scroll_request_id ~= nil and control.scroll_request_id ~= nil and now.revealed_scroll_request_id ~= control.scroll_request_id
					now.revealed_scroll_request_id = control.scroll_request_id
				end
				return { discriminator = "view", key = page_element.content_key or "rows", item_source = page_element.item_source, create_item_element = item, scrolling_layout = fill, scroll_bar_state = bar, should_fit_content = not is_main, reports_content_height = is_main,
					anchored_style_sheet = is_main and prepared_style_sheet.style_sheet or nil,
					control = control }
			end
			local cached_table = { page_element = page_element, column_names_key = columns, style_rule = rule, prepared_style_sheet = prepared_style_sheet, inherited_text_style = text_style, style_context = style_context, context_signature = context_signature, scroll_bar_state = bar, menu = menu, create_view = view,
				create_scroll_bar_thumb = function() return create_empty_element() end, context_menu_row_key = cached and cached.context_menu_row_key, revealed_scroll_request_id = cached and cached.revealed_scroll_request_id,
				menu_element = elements.create_part("menu", function() return create_menu_element(prepared_style_sheet, surroundings, menu, inside) end) }
			--: is(cached_table, CachedTable)
			cached_tables[path] = cached_table
			cached = cached_tables[path]
		end
		cached.page_element, cached.style_context = page_element, style_context
		local part, thumb = elements.create_part("", cached.create_view), create_scroll_bar_thumb(page_element.accessible_name, bar, text_style, path)
		part.key = nil
		if not is_main then
			return styler.create_scrolling_box(element_style, active_conditions, deferred_conditions, text_style, { key = page_element.key, has_side_padding = true, scroll_bar_state = bar, max_height = MAX_TABLE_HEIGHT_EM * em_px, scrolling_view = part, scroll_bar_thumb = thumb,
				intrinsic_widths = { 0, MAX_TABLE_HEIGHT_EM * em_px }, is_focusable = scrolled,
				-- If nothing inside can have the focus, it has to be focusable itself so that keys can scroll it.
				control = scrolled and { role = "group", name = page_element.accessible_name, is_focusable = true, key_scroll_bar = bar } or nil })
		end
		local arranged = main_table_layouts[rule] or styler.get_main_area_layout(element_style, active_conditions)
		main_table_layouts[rule] = arranged
		local children = { part, thumb }
		--: is(children, List(elements.Element))
		return styler.create_main_area(element_style, active_conditions, deferred_conditions, text_style, page_element.key, children, arranged)
	end

	-- Those with others in them ------------------------------------------------------------------------

	local function create_child_elements(prepared_style_sheet, surroundings, page_elements)
		--: is(prepared_style_sheet, Dress)
		--: is(surroundings, ElementSurroundings)
		--: is(page_elements, List(page_descriptions.PageElement))
		--: returns(List(elements.Element), List(String))
		local children, names = {}, {}
		--: is(children, List(elements.Element))
		--: is(names, List(String))
		for i, child in ipairs(page_elements) do
			children[i], names[i] = create_page_element(prepared_style_sheet, surroundings, child), child.style_rule and child.style_rule.name or child.discriminator
		end
		return children, names
	end

	-- Returns a group whose children are arranged by its style rule.
	local function create_group_element(prepared_style_sheet, surroundings, kind, page_element)
		--: is(prepared_style_sheet, Dress)
		--: is(surroundings, ElementSurroundings)
		--: is(kind, String)
		--: is(page_element, page_descriptions.GroupElement)
		--: returns(elements.Element)
		local element_style, path, items = get_element_style(prepared_style_sheet, kind, page_element.style_rule), surroundings.path .. (page_element.key ~= "" and "/" .. element_trees.path_component_from_key(page_element.key) or ""), page_element.list_menu_items
		local style_context = create_style_context(kind, page_element.style_rule, surroundings, path, false, page_element.state_names)
		local active_conditions, deferred_conditions = evaluate_conditions(element_style, style_context)
		local rule = get_resolved_rule(element_style, active_conditions)
		local text_style, control = derive_text_style(surroundings.inherited_text_style, rule), page_element.accessible_name and { role = "group", name = page_element.accessible_name } or nil
		--: is(control, Optional(controls.ControlProperties))
		local above = nil
		--: is(above, Optional(elements.Element))
		if items then
			if page_element.key == "" then error("a group with a menu needs a key", 0) end
			local menu = get_menu(path, page_element.accessible_name or "", items)
			control = { role = "group", name = page_element.accessible_name, is_focusable = true, open_context_menu = function(p) menu:open_at(p.x, p.y) end }
			if menu:get_open_state() then above = create_menu_element(prepared_style_sheet, surroundings, menu, path) end
		end
		local key = page_element.key ~= "" and page_element.key or nil
		if not rule.max_height_rem then
			local children, names = create_child_elements(prepared_style_sheet, { inherited_text_style = text_style, path = path, style_context = style_context }, page_element.children)
			children[#children + 1] = above
			return create_box(element_style, active_conditions, deferred_conditions, text_style, { key = key, control = control, child_style_names = names, children = children, is_focusable = items and not element_style.has_custom_focus_style, is_drawn_last = kind == "top", is_blending_isolated = kind == "top" and prepared_style_sheet.has_blend_modes,
				backdrop = kind == "top" and surroundings.backdrop or nil })
		end
		local bar, stops = get_scroll_bar_state(path), false
		for _, child in ipairs(page_element.children) do stops = stops or contains_focusable_element(child) end
		local from, to = bar:get_visible_range()
		if not stops and not control and to - from < 1 then control = { role = "group", name = page_element.accessible_name } end
		if not stops and control and to - from < 1 then control.is_focusable, control.key_scroll_bar = true, bar end
		local children, names = create_child_elements(prepared_style_sheet, { inherited_text_style = text_style, path = path .. "/all/all", style_context = style_context }, page_element.children)
		return styler.create_scrolling_box(element_style, active_conditions, deferred_conditions, text_style, { key = key, control = control, has_side_padding = false, scroll_bar_state = bar, is_focusable = control ~= nil and control.is_focusable == true, popup_element = above,
			scrolling_view = elements.create_single_element_view(create_box(get_inner_style(prepared_style_sheet, rule), 0, 0, text_style, { child_style_names = names, children = children }), layout_functions.scrolling_list_layout, bar, true),
			scroll_bar_thumb = create_scroll_bar_thumb(page_element.accessible_name or "", bar, text_style, path) })
	end

	local function create_disclosure_element(prepared_style_sheet, surroundings, page_element)
		--: is(prepared_style_sheet, Dress)
		--: is(surroundings, ElementSurroundings)
		--: is(page_element, page_descriptions.DisclosureElement)
		--: returns(elements.Element)
		local element_style, path = get_element_style(prepared_style_sheet, "unfold", page_element.style_rule), surroundings.path .. "/" .. element_trees.path_component_from_key(page_element.key)
		local style_context = create_style_context("unfold", page_element.style_rule, surroundings, path, false, page_element.state_names)
		style_context.is_open = page_element.is_open
		local active_conditions, deferred_conditions = evaluate_conditions(element_style, style_context)
		local inside = { inherited_text_style = derive_text_style(surroundings.inherited_text_style, get_resolved_rule(element_style, active_conditions)), path = path, style_context = style_context }
		--: is(inside, ElementSurroundings)
		local summary, about_summary = get_element_style(prepared_style_sheet, "summary", nil), create_style_context("summary", nil, inside, path .. "/summary", false, nil)
		about_summary.is_open = page_element.is_open
		local bits, may_be = evaluate_conditions(summary, about_summary)
		local text_style = derive_text_style(inside.inherited_text_style, get_resolved_rule(summary, bits))
		local children = { create_box(summary, bits, may_be, text_style, { key = "summary", child_style_names = NO_STYLE_NAMES, is_vertically_centered = true,
			control = behaviors.create_disclosure_control({ name = page_element.text, is_open = page_element.is_open, set_open = page_element.set_open }),
			children = { { discriminator = "group", layout_manager = get_line_layout(ICON_GAP_EM * text_style.font_size_rem * em_px, 2, nil), children = { create_symbol_element(page_element.is_open and "down" or "beside", text_style), create_text_element(page_element.text, text_style, nil, nil) } } } }) }
		--: is(children, List(elements.Element))
		if page_element.is_open then children[2] = create_page_element(prepared_style_sheet, inside, page_element.content) end
		return create_box(element_style, active_conditions, deferred_conditions, inside.inherited_text_style, { key = page_element.key, child_style_names = page_element.is_open and { "summary", "inside" } or { "summary" }, children = children })
	end

	-- Returns the dialog with this key if it's open.
	local function find_open_dialog(key)
		--: is(key, String)
		--: returns(Optional(page_descriptions.DialogElement))
		for _, dialog in ipairs(get_page_with_search_bar().dialogs or {}) do
			if dialog.key == key and dialog.is_open then return dialog end
		end
		return nil
	end

	-- Returns what the page passes on to the elements inside.
	local function create_page_surroundings(prepared_style_sheet)
		--: is(prepared_style_sheet, Dress)
		--: returns(ElementSurroundings, Worn, Number, Number)
		local element_style = get_element_style(prepared_style_sheet, "page", nil)
		local style_context = { element_kind = "page", style_name = nil, path = "", is_selected_or_checked = false, is_open = false, is_disabled = false, state_names = nil, parent_context = nil }
		--: is(style_context, Near)
		local active_conditions, deferred_conditions = evaluate_conditions(element_style, style_context)
		local text_style = derive_text_style(styler.get_inherited_text_style(1, BLACK, 400, "start"), get_resolved_rule(element_style, active_conditions))
		return { backdrop = element_style.has_background and { draw = element_style.draw_background, draw_arguments = { active_conditions, deferred_conditions, text_style.text_color.value, 0 } } or nil, inherited_text_style = text_style, path = "", style_context = style_context }, element_style, active_conditions, deferred_conditions
	end

	-- path: that of the element around it.
	local function create_dialog_element(prepared_style_sheet, path, page_element)
		--: is(prepared_style_sheet, Dress)
		--: is(path, String)
		--: is(page_element, page_descriptions.DialogElement)
		--: returns(elements.Element)
		-- In a page, a dialog comes after all other elements, wherever it was opened from.
		local page_surroundings = create_page_surroundings(prepared_style_sheet)
		path = path .. "/" .. element_trees.path_component_from_key(page_element.key)
		local element_style = get_element_style(prepared_style_sheet, "dialog", page_element.style_rule)
		local style_context = create_style_context("dialog", page_element.style_rule, page_surroundings, path, false, page_element.state_names)
		local active_conditions, deferred_conditions = evaluate_conditions(element_style, style_context)
		local rule = get_resolved_rule(element_style, active_conditions)
		local text_style, bar = derive_text_style(page_surroundings.inherited_text_style, rule), get_scroll_bar_state(path)
		local surroundings = { inherited_text_style = text_style, path = path .. "/all/all", style_context = style_context }
		--: is(surroundings, ElementSurroundings)
		local children, names = create_child_elements(prepared_style_sheet, surroundings, page_element.children)
		return styler.create_scrolling_box(element_style, active_conditions, deferred_conditions, text_style, { key = page_element.key, has_side_padding = false, is_limited_to_available_width = true, scroll_bar_state = bar, control = behaviors.create_dialog_control({ name = page_element.accessible_name, close = page_element.close }),
			scrolling_view = elements.create_single_element_view(create_box(get_inner_style(prepared_style_sheet, rule), 0, 0, text_style, { child_style_names = names, children = children }), layout_functions.scrolling_list_layout, bar, true),
			scroll_bar_thumb = create_scroll_bar_thumb(page_element.accessible_name, bar, text_style, path), is_blending_isolated = prepared_style_sheet.has_blend_modes, overlay = { measure_and_place = layout_functions.place_centered, on_outside_press = nil } })
	end

	-- Returns the first button that opens the dialog with this key.
	local function find_dialog_opener(key)
		--: is(key, String)
		--: returns(Optional(page_descriptions.ButtonElement))
		local page = get_page_with_search_bar()
		local all = {}
		--: is(all, List(page_descriptions.PageElement))
		for i, header_element in ipairs(page.header_elements) do all[i] = header_element end
		all[#all + 1] = page.main_element
		if page.sidebar then all[#all + 1] = page.sidebar end
		return find_button(all, function(el) return el.opened_dialog_key == key end)
	end

	local function create_button_element(prepared_style_sheet, surroundings, page_element)
		--: is(prepared_style_sheet, Dress)
		--: is(surroundings, ElementSurroundings)
		--: is(page_element, page_descriptions.ButtonElement)
		--: returns(elements.Element)
		local element_style, path, name, items, press = get_element_style(prepared_style_sheet, "button", page_element.style_rule), surroundings.path .. "/" .. element_trees.path_component_from_key(page_element.key), page_element.accessible_name or page_element.text, page_element.list_menu_items, page_element.press
		local style_context, menu = create_style_context("button", page_element.style_rule, surroundings, path, page_element.is_disabled, page_element.state_names), items and get_menu(path, name, items) or nil
		style_context.is_open = menu ~= nil and menu:get_open_state()
		local active_conditions, deferred_conditions = evaluate_conditions(element_style, style_context)
		local inside = { inherited_text_style = derive_text_style(surroundings.inherited_text_style, get_resolved_rule(element_style, active_conditions)), path = path, style_context = style_context }
		--: is(inside, ElementSurroundings)
		if menu then
			local button_control = menu:get_button_control()
			button_control.is_disabled = page_element.is_disabled
			return create_pressable_element(prepared_style_sheet, inside, element_style, active_conditions, deferred_conditions, { key = page_element.key, text = page_element.text, picture_name = page_element.picture_name, symbol_name = "down", control = button_control,
				-- In a page, the menu is beside the button and not inside of it.
				overlay_element = menu:get_open_state() and create_menu_element(prepared_style_sheet, surroundings, menu, path) or nil })
		end
		local dialog, above = page_element.opened_dialog_key and find_open_dialog(page_element.opened_dialog_key), nil
		--: is(above, Optional(elements.Element))
		if dialog then
			local first = find_dialog_opener(dialog.key)
			if first and first.key == page_element.key then above = create_dialog_element(prepared_style_sheet, path, dialog) end
		end
		return create_pressable_element(prepared_style_sheet, inside, element_style, active_conditions, deferred_conditions, { key = page_element.key, text = page_element.text, picture_name = page_element.picture_name, overlay_element = above,
			control = behaviors.create_button_control({ name = name, is_disabled = page_element.is_disabled, press = function() if press then press() end end }) })
	end

	function create_page_element(prepared_style_sheet, surroundings, page_element)
		--: is(prepared_style_sheet, Dress)
		--: is(surroundings, ElementSurroundings)
		--: is(page_element, page_descriptions.PageElement)
		--: returns(elements.Element)
		if page_element.discriminator == "heading" then
			return create_styled_text_element(prepared_style_sheet, surroundings, "heading", page_element.style_rule, page_element.state_names, page_element.key, page_element.text, { role = "heading", name = page_element.text })
		elseif page_element.discriminator == "text" then
			local role = page_element.progress and "progressbar" or page_element.live_region_politeness
			return create_styled_text_element(prepared_style_sheet, surroundings, "text", page_element.style_rule, page_element.state_names, page_element.key, page_element.text, role and { role = role, name = page_element.progress and page_element.accessible_name or page_element.text, value_text = page_element.progress and tostring(page_element.progress) or nil } or nil, page_element.font_family)
		elseif page_element.discriminator == "picture" then
			return create_picture_element(prepared_style_sheet, surroundings, page_element.picture_name, page_element.alternative_text, page_element.style_rule, page_element.state_names, page_element.key)
		elseif page_element.discriminator == "link" then
			local element_style, path, target_url, open = get_element_style(prepared_style_sheet, "link", page_element.style_rule), surroundings.path .. "/" .. element_trees.path_component_from_key(page_element.key), page_element.target_url, options.open_link
			if not page_descriptions.is_allowed_link_url(target_url) then error("a link can't lead to " .. target_url, 0) end
			local style_context = create_style_context("link", page_element.style_rule, surroundings, path, false, page_element.state_names)
			local active_conditions, deferred_conditions = evaluate_conditions(element_style, style_context)
			return create_pressable_element(prepared_style_sheet, { inherited_text_style = derive_text_style(surroundings.inherited_text_style, get_resolved_rule(element_style, active_conditions)), path = path, style_context = style_context }, element_style, active_conditions, deferred_conditions, { key = page_element.key, text = page_element.text,
				picture_name = page_element.picture_name, control = behaviors.create_link_control({ name = page_element.accessible_name or page_element.text, follow = function() if open then open(target_url) end end }) })
		elseif page_element.discriminator == "button" then
			return create_button_element(prepared_style_sheet, surroundings, page_element)
		elseif page_element.discriminator == "field" then
			return create_field_element(prepared_style_sheet, surroundings, page_element, false)
		elseif page_element.discriminator == "check" then
			local states = { page_element.checked_state == "mixed" and "mixed" or nil }
			--: is(states, List(String))
			for _, state in ipairs(page_element.state_names or {}) do states[#states + 1] = state end
			return create_checkbox_element(prepared_style_sheet, surroundings, { key = page_element.key, text = page_element.text, style_rule = page_element.style_rule, state_names = states, is_checked = page_element.checked_state == "true", is_disabled = page_element.is_disabled or false,
				symbol_name = page_element.checked_state == "true" and "tick" or page_element.checked_state == "mixed" and "dash" or nil,
				control = behaviors.create_checkbox_control({ name = page_element.accessible_name or page_element.text, checked_state = page_element.checked_state, set_checked = page_element.set_checked, is_disabled = page_element.is_disabled }) })
		elseif page_element.discriminator == "one_of" then
			return create_choice_element(prepared_style_sheet, surroundings, page_element)
		elseif page_element.discriminator == "range" then
			return create_slider_element(prepared_style_sheet, surroundings, page_element)
		elseif page_element.discriminator == "meter" then
			return create_meter_element(prepared_style_sheet, surroundings, page_element)
		elseif page_element.discriminator == "unfold" then
			return create_disclosure_element(prepared_style_sheet, surroundings, page_element)
		elseif page_element.discriminator == "group" then
			return create_group_element(prepared_style_sheet, surroundings, "group", page_element)
		elseif page_element.discriminator == "plane" then
			return create_plane_element(prepared_style_sheet, surroundings, page_element, false)
		elseif page_element.discriminator == "document" then return create_document_element(surroundings, page_element, false)
		else
			return create_table_element(prepared_style_sheet, surroundings, page_element, false)
		end
	end

	-- The page ---------------------------------------------------------------------------------------

	-- Reads the page and returns it with its prepared style sheet, for the elements inside.
	-- path: that of the elements around the page.
	local function resolve_page(path)
		--: is(path, String)
		local page = get_page_with_search_bar()
		local style_sheet = styler.prepare_style_sheet(page.style_sheet)
		local page_surroundings, element_style, active_conditions, deferred_conditions = create_page_surroundings(style_sheet)
		page_surroundings.path = path
		return { page = page, dress = style_sheet, worn = element_style, mask = active_conditions, may = deferred_conditions, around = page_surroundings }
	end

	-- A main element that isn't a table scrolls as a whole, so it's the only item of a view.
	local SINGLE_ITEM_SOURCE = { count_items = function() return 1 end, find_key_at = function() return "all" end, find_index_of = function(key) return 1, key == "all" end,
		get_name = function() return "" end }
	--: is(SINGLE_ITEM_SOURCE, controls.ItemSource)
	local main_scroll_bar_state = scroll_bars.new()
	local function create_main_element()
		--: returns(elements.Element)
		local page = resolve_page("/main/all/all")
		return create_page_element(page.dress, page.around, page.page.main_element)
	end
	local function create_sidebar_element()
		--: returns(elements.Element)
		local page = resolve_page("/side/all/all")
		return page.page.sidebar and create_page_element(page.dress, page.around, page.page.sidebar) or { discriminator = "group", layout_manager = UNPADDED_LAYOUT, children = {} }
	end
	local sidebar_scroll_bar_state, sidebar_layout = scroll_bars.new(), layout_functions.create_sidebar_layout(22 * em_px, 48 * em_px)
	local main_area_layout = styler.get_main_area_layout(get_element_style(styler.prepare_style_sheet({}), "inside", nil), 0)

	local root_element = elements.create_part("", function()
		local p = resolve_page("")
		local page, dress, main, text_style = p.page, p.dress, p.page.main_element, p.around.inherited_text_style
		local children = { create_group_element(dress, p.around, "top", { discriminator = "group", key = "", children = page.header_elements }) }
		--: is(children, List(elements.Element))
		if main.discriminator == "table" then children[2] = create_table_element(dress, p.around, main, true)
		elseif main.discriminator == "field" and main.text_field.edited_text.multiline then
			-- If the main element is rotated or enlarged, the parts that extend beyond its box must not cover the header.
			children[2] = { discriminator = "group", layout_manager = SINGLE_ROW_LAYOUT, clip_border = { border_width_px = 0, corner_radius_px = 0 }, children = { create_field_element(dress, p.around, main, true) } }
		elseif main.discriminator == "plane" then
			children[2] = { discriminator = "group", layout_manager = SINGLE_ROW_LAYOUT, clip_border = { border_width_px = 0, corner_radius_px = 0 }, children = { create_plane_element(dress, p.around, main, true) } }
		elseif main.discriminator == "document" then children[2] = create_document_element(p.around, main, true)
		else
			children[2] = { discriminator = "group", key = "main", layout_manager = main_area_layout, children = {
				{ discriminator = "view", key = "all", item_source = SINGLE_ITEM_SOURCE, create_item_element = create_main_element, scrolling_layout = layout_functions.scrolling_list_layout, scroll_bar_state = main_scroll_bar_state, anchored_style_sheet = dress.style_sheet },
				create_scroll_bar_thumb(page.title, main_scroll_bar_state, text_style, "main"),
			} }
		end
		local about = children[2]
		if about and about.discriminator == "group" then about.has_initial_focus = true else end
		local side = page_descriptions.get_sidebar(page)
		local only = side and #side.children == 1 and not side.style_rule and side.children[1] or nil
		if only and only.discriminator == "table" then
			children[3] = { discriminator = "group", key = "side", layout_manager = SINGLE_ROW_LAYOUT, clip_border = { border_width_px = 0, corner_radius_px = 0 }, children = { create_table_element(dress, p.around, only, true) } }
		else end
		if side and not children[3] then
			children[3] = { discriminator = "group", key = "side", layout_manager = main_area_layout, clip_border = { border_width_px = 0, corner_radius_px = 0 }, children = {
				{ discriminator = "view", key = "all", item_source = SINGLE_ITEM_SOURCE, create_item_element = create_sidebar_element, scrolling_layout = layout_functions.scrolling_list_layout, scroll_bar_state = sidebar_scroll_bar_state, anchored_style_sheet = dress.style_sheet },
				create_scroll_bar_thumb(side.accessible_name or page.title, sidebar_scroll_bar_state, text_style, "side"),
			} }
		end
		local all = { { discriminator = "group", layout_manager = side and sidebar_layout or HEADER_AND_MAIN_LAYOUT, children = children } }
		--: is(all, List(elements.Element))
		for _, dialog in ipairs(page.dialogs or {}) do
			if dialog.is_open and not find_dialog_opener(dialog.key) then all[#all + 1] = create_dialog_element(dress, "", dialog) end
		end
		return create_box(p.worn, p.mask, p.may, text_style, { child_style_names = NO_STYLE_NAMES, children = all,
			control = { role = "group", name = page.title, on_key = function(e)
				local keys = format_shortcut(e)
				local function ok(button_element)
					--: is(button_element, page_descriptions.ButtonElement)
					--: returns(Boolean)
					return contains(button_element.shortcuts, keys)
				end
				local button_element = find_button(page.header_elements, ok) or find_button({ main, side }, ok)
				for _, item in ipairs(not button_element and page.list_menu_items and page.list_menu_items() or {}) do
					if contains(item.shortcuts, keys) then
						if item.press and not item.is_disabled and not e.is_repeat then item.press() end
						return true
					end
				end
				local mode = SEARCH_MODES_BY_SHORTCUT[keys or ""]
				if not button_element then return mode ~= nil and open_search(mode) end
				if button_element.press and not button_element.is_disabled and not e.is_repeat then button_element.press() end
				return true
			end } })
	end)
	root_element.key, root_element.is_page_root = nil, true
	-- Created again only when the page is described again, and not when the pointer moves, because the view keeps its scroll position for
	-- the same style sheet (elements.ViewElement.anchored_style_sheet).
	return function()
		get_page_with_search_bar()
		return root_element
	end
end

return M
