-- Holds the current state of a UI that is described by elements (ui.elements): which elements exist, where they are, and what has to be
-- rebuilt, measured or drawn again. It also draws them. ui.input passes keyboard and pointer events to the elements.
local change_tracking = require("object_store.change_tracking")
local display_lists = require("draw.display_list")
local text_editors = require("text.editor")
local code_colors = require("ui.code_colors")
local controls = require("ui.control")
local elements = require("ui.elements")
local harfbuzz = require("text.harfbuzz")
local persistent_state = require("ui.persistent_state")
local style_sheets = require("ui.style_sheets")
local text_layouts = require("text.layout")
local percent_encoding = require("web.percent_encoding")
local piece_tree = require("text.piece_tree")
local scroll_positions = require("ui.scroll_position")
local item_height_estimates = require("ui.item_height_estimates")
local interaction_states = require("ui.interaction_state")
local text_operations = require("unicode.text_operations")
local regions = require("draw.region")
local shapes = require("draw.shape")

--: extends(text_layouts.TextLayout, display_lists.RecordableTextLayout)

local M = {}

local floor, ceil, max, min, abs, huge = math.floor, math.ceil, math.max, math.min, math.abs, math.huge

local Node = {}
Node.__index = Node

-- width, height: logical pixels. scale: device pixels per logical pixel.
-- ui_state: stores the focus and the scroll positions. Each window has its own.
-- should_focus_first_element: true for a window that has just been opened. Its first focusable element gets the focus and shows it, as if
-- the user had pressed Tab.
--: ElementTreeOptions = {
--:   should_focus_first_element = Optional(Boolean), user_preferences = elements.UserPreferences, ui_state = persistent_state.UiState, create_root_element = Function({ String }, { elements.Element }),
--:   width = Number, height = Number, scale = Number,
--: }
--: is_data_type(ElementTreeOptions)

--: NodesWithSamePath = { older_node = Node, newer_node = Node }
-- The state that all nodes of a UI share.
-- parts_to_rebuild, views_to_fill: the work for the next update.
-- nodes_by_path: the newest node of each path. nodes_with_same_path: elements that may have the same path; update() reports those that
-- still exist.
-- damage_rects: the areas to draw again, in device pixels. damage_rect_count: the number of areas reported since the last frame.
-- is_redraw_needed: whether anything may look different.
-- previous_focus_by_path: for each element that got the focus, the one that had it before.
-- requested_focus_path: the element that requested the focus. path_to_scroll_into_view: the element that got the focus from the keyboard
-- and isn't scrolled into view yet.
-- create_layout_child: returns a node as layouts see it.
-- overlays: the groups that are drawn above everything else, oldest first. opened_modal_overlay: a modal one that is new since the last
-- update.
-- picture_count: the number of groups that are drawn as one picture.
-- nested_ui_contexts_by_path: the parts that have a ui.persistent_state of their own.
-- is_root_or_page_rebuilt: whether the root or the page was rebuilt since the last update. resize_count: how often the UI was resized.
-- page_path: the part with the page. The conditions of a style sheet that depend on the page's width refer to its width.
--: TreeState = {
--:   page_path = Optional(String), nested_ui_contexts_by_path = Map(String, elements.NestedUiContext), should_focus_first_element = Boolean, is_root_or_page_rebuilt = Boolean, resize_count = Number,
--:   picture_count = Number, overlays = List(Node), opened_modal_overlay = Optional(Node), user_preferences = elements.UserPreferences, ui_state = persistent_state.UiState, parts_to_rebuild = List(Node),
--:   views_to_fill = List(Node), nodes_by_path = Map(String, Node), damage_rects = List(regions.PixelBounds), damage_rect_count = Number, is_redraw_needed = Boolean,
--:   scale = Number, focused_path = Optional(String), is_focused_by_keyboard = Boolean, is_window_active = Boolean, hovered_path = Optional(String), pressed_path = Optional(String),
--:   previous_focus_by_path = Map(String, String), errors = List(String), nodes_with_same_path = List(NodesWithSamePath), requested_focus_path = Optional(String), path_to_scroll_into_view = Optional(String),
--:   node_count = Number, long_text_nodes = Set(Node), create_layout_child = Function({ Node }, { elements.LayoutChild }), interaction_state = interaction_states.InteractionState,
--: }

-- The state of a view.
-- nodes_by_item_key: the nodes of the items that currently exist.
-- scroll_anchor: the scroll position. scroll_position: the same, shared with others. scroll_version: the last version of scroll_position
-- that this view has applied.
-- first_index, last_index: the visible items. first_index_before_reveal: the first item that started in the visible area when
-- item_key_to_reveal was set.
-- fill_count: how often the view was filled. needs_fill: it has to be filled again. is_filling: it's being filled right now.
-- item_key_to_reveal: the item to scroll into view.
-- anchored_style_sheet, resize_count_when_sized: the style sheet and the resize_count when the view got its height.
-- max_overscroll_before, max_overscroll_after: as in elements.AvailableSpace.
-- is_content_held_in_place: the view is being placed so that its content doesn't move, even beyond its start or end.
-- is_filled_after_scrolling: it's being filled because the user scrolled.
-- stays_at_end: the user scrolled a text beyond its estimated end. The view stays at the end while the lines there turn out to be higher
-- than estimated.
--: ViewState = {
--:   selection_frame = Optional(DrawnSelectionFrame), item_height_estimates = item_height_estimates.ItemHeightEstimates, measured_width = Number, stays_at_end = Boolean, anchored_style_sheet = Optional(style_sheets.StyleSheet), resize_count_when_sized = Number,
--:   max_overscroll_before = Number, max_overscroll_after = Number, is_content_held_in_place = Boolean, is_filled_after_scrolling = Boolean, nodes_by_item_key = Map(String, Node), scroll_anchor = scroll_positions.ScrollAnchor,
--:   scroll_position = scroll_positions.ScrollPosition, scroll_version = Number, first_index = Number, last_index = Number, first_index_before_reveal = Optional(Number), item_count = Number, fill_count = Number,
--:   needs_fill = Boolean, is_filling = Boolean, item_key_to_reveal = Optional(String),
--: }

-- Paths and names --------------------------------------------------------------

-- The start of the key of an element without a name, followed by its position among its siblings. Such an element isn't part of the paths
-- of the elements inside it. So these keep their identity when an unnamed element is added or removed around them.
local UNNAMED_KEY_PREFIX = "\1"
-- The start of the key of the placeholder for an item that isn't loaded, followed by the item's index.
local PLACEHOLDER_KEY_PREFIX = "\2"

local function path_component_from_key(key)
	--: is(key, String)
	--: returns(String)
	return (key:gsub("[%%/#%c]", function(character) return ("%%%02X"):format(character:byte() or 0) end))
end

local key_from_path_component = percent_encoding.decode

local function is_inside_path(path, outer)
	--: is(path, String)
	--: is(outer, String)
	--: returns(Boolean)
	return path:sub(1, #outer + 1) == outer .. "/"
end

-- Nodes --------------------------------------------------------------------------

-- A selection frame over a view. position: relative to the view.
--: DrawnSelectionFrame = { position = DrawnPosition, display_list = display_lists.DisplayList }
-- Where something was last drawn, in logical pixels.
--: DrawnPosition = { x = Number, y = Number, width = Number, height = Number }
-- The columns when a text is shown beside its base (text.comparison). text_x, end_x: where the text of the base starts and where its column
-- ends. changed_text_x: where the column of the current text starts.
--: BaseTextColumn = { text_x = Number, end_x = Number, changed_text_x = Number }
-- The state of a text element with an editor.
-- drop_byte_offset: where the text that is being dragged over it would be inserted.
-- hidden_start_width: how far the text is scrolled to the left to show the caret. Negative if there are line numbers beside the text.
-- horizontal_scroll_position: how far a text without line wrapping is scrolled sideways. nil if lines are wrapped.
-- first_drawn_y, last_drawn_y: the part of a multiline text that the node's display list contains.
-- shown_caret_revision: the edit revision when the caret was last scrolled into view.
--: TextViewState = {
--:   drop_byte_offset = Optional(Number), hidden_start_width = Number, horizontal_scroll_position = Optional(Number), base_text_column = Optional(BaseTextColumn), first_drawn_y = Number, last_drawn_y = Number,
--:   shown_caret_revision = Optional(Number),
--: }

local function get_text_view_state(node)
	--: is(node, Node)
	--: returns(TextViewState)
	local text_view_state = node.text_view_state
	if not text_view_state then
		text_view_state = { drop_byte_offset = nil, hidden_start_width = 0, horizontal_scroll_position = nil, base_text_column = nil, first_drawn_y = 0, last_drawn_y = 0, shown_caret_revision = nil }
		--: is(text_view_state, TextViewState)
		node.text_view_state = text_view_state
	end
	return text_view_state
end

local function get_overlay_placement(element)
	--: is(element, elements.Element)
	--: returns(Optional(elements.OverlayPlacement))
	if element.discriminator == "group" then return element.overlay end
	return nil
end

-- Returns whether layouts ignore this node, because it's drawn above the others.
local function is_overlay(node)
	--: is(node, Node)
	--: returns(Boolean)
	local child = node.children[1]
	return get_overlay_placement(node.element) ~= nil or node.element.discriminator == "part" and child ~= nil and is_overlay(child)
end

-- Returns the outermost element with a `control`, which can be the node itself.
local function find_outermost_control_element(node)
	--: is(node, Node)
	--: returns(Optional(Node))
	if node.element.control then return node end
	for _, child in ipairs(node.children) do
		local outermost_control_element = find_outermost_control_element(child)
		if outermost_control_element then return outermost_control_element end
	end
	return nil
end

local function is_merged_with_inner_control(element)
	--: is(element, elements.Element)
	--: returns(Boolean)
	return element.discriminator == "group" and element.is_merged_with_inner_control == true
end

local function is_hover_tracked(element)
	--: is(element, elements.Element)
	--: returns(Boolean)
	return element.discriminator == "group" and element.is_hover_tracked == true
end

local function is_node_inside(node, outer)
	--: is(node, Optional(Node))
	--: is(outer, Node)
	--: returns(Boolean)
	while node do
		if node == outer then return true end
		node = node.parent
	end
	return false
end

local function device_rect_from_position(position, scale)
	--: is(position, DrawnPosition)
	--: is(scale, Number)
	--: returns(regions.PixelBounds)
	-- Drawings that aren't aligned to pixels can extend one pixel beyond their box.
	return { floor(position.x * scale) - 2, floor(position.y * scale) - 2, ceil((position.x + position.width) * scale) + 2, ceil((position.y + position.height) * scale) + 2 }
end

-- The maximum number of separate areas to draw again. If there are more, they are combined into one.
local MAX_DAMAGE_RECT_COUNT = 64

-- Marks an area to be drawn again.
local function add_damage(tree_state, position)
	--: is(tree_state, TreeState)
	--: is(position, DrawnPosition)
	--: returns()
	local damage, device_rect = tree_state.damage_rects, device_rect_from_position(position, tree_state.scale)
	tree_state.damage_rect_count, tree_state.is_redraw_needed = tree_state.damage_rect_count + 1, true
	local combined_rect = damage[1]
	if tree_state.damage_rect_count < MAX_DAMAGE_RECT_COUNT or not combined_rect then return regions.add_rect(damage, device_rect) end
	for i = #damage, 1, -1 do
		local damage_rect = damage[i]
		if damage_rect then combined_rect = { min(combined_rect[1], damage_rect[1]), min(combined_rect[2], damage_rect[2]), max(combined_rect[3], damage_rect[3]), max(combined_rect[4], damage_rect[4]) } end
		damage[i] = nil
	end
	damage[1] = { min(combined_rect[1], device_rect[1]), min(combined_rect[2], device_rect[2]), max(combined_rect[3], device_rect[3]), max(combined_rect[4], device_rect[4]) }
end

local function create_empty_node_list()
	local nodes = {}
	--: is(nodes, List(Node))
	return nodes
end

-- path: identifies the element. name: that of the nearest element with a name, which can be the node itself.
local function new_node(tree_state, parent, key, element)
	--: is(tree_state, TreeState)
	--: is(parent, Optional(Node))
	--: is(key, String)
	--: is(element, elements.Element)
	--: returns(Node)
	local parent_name, path, name = parent and parent.name or "", "", ""
	if key:sub(1, 1) == UNNAMED_KEY_PREFIX then
		path, name = (parent and parent.path or "") .. "/#" .. key:sub(2), parent_name
	elseif parent then
		path = parent_name .. "/" .. path_component_from_key(key)
		name = path
	end
	-- x, y: relative to the parent. y is -huge for an item that exists but isn't visible.
	-- measured_for_width, measured_for_height: the available space for which width and height were computed, -1 if unlimited.
	-- min_content_width, max_content_width: -1 if unknown.
	-- drawn_x, drawn_y: the last position in the UI, or in the picture that the node is part of.
	-- Scrolling creates thousands of nodes, and a table with more than 32 fields needs twice as much memory.
	local node = setmetatable({ tree_state = tree_state, parent = parent, key = key, path = path, name = name, element = element, children = create_empty_node_list(),
		x = 0, y = 0, width = 0, height = 0, measured_for_width = -1, measured_for_height = -1, is_size_valid = false, min_content_width = -1, max_content_width = -1, text_layout = nil, display_list = nil,
		change_reader = nil, view_state = nil, text_view_state = nil, drawn_position = nil, picture = nil, clipped_drawings = nil, fill_number = 0, focus_path_before_overlay = nil, drawn_x = -huge, drawn_y = 0, visible_box = nil, visible_box_scale = nil }, Node)
	--: is(node.visible_box, Optional(controls.Box)); is(node.visible_box_scale, Optional(Number))
	local older_node = tree_state.nodes_by_path[path]
	-- Usually, the old node is removed right after this. update() checks that.
	if older_node then tree_state.nodes_with_same_path[#tree_state.nodes_with_same_path + 1] = { older_node = older_node, newer_node = node } end
	tree_state.nodes_by_path[path] = node
	tree_state.node_count = tree_state.node_count + 1
	return node
end

local function get_group_effects(element)
	--: is(element, elements.Element)
	--: returns(Optional(elements.GroupEffects))
	if element.discriminator == "group" then return element.effects end
	return nil
end

local function get_clip_border(element)
	--: is(element, elements.Element)
	--: returns(Optional(elements.ClipBorder))
	if element.discriminator == "group" then return element.clip_border end
	return nil
end

local function fits_its_content(element)
	--: is(element, elements.Element)
	--: returns(Boolean)
	return element.discriminator == "view" and element.should_fit_content == true
end

-- Returns whether the height of the view's items can change the layout around the view.
local function affects_surrounding_layout(element)
	--: is(element, elements.Element)
	--: returns(Boolean)
	return element.discriminator == "view" and (element.should_fit_content or element.reports_content_height) == true
end

-- Marks a view to be filled again.
local function request_fill(node)
	--: is(node, Node)
	--: returns()
	local view_state = node.view_state
	if not view_state or view_state.needs_fill then return end
	view_state.needs_fill = true
	node.tree_state.views_to_fill[#node.tree_state.views_to_fill + 1] = node
end

-- Marks the size of a node as outdated, and those of its ancestors up to the next view whose size doesn't depend on its content.
local function invalidate_size(node)
	--: is(node, Node)
	--: returns()
	node.min_content_width, node.is_size_valid = -1, false
	if get_overlay_placement(node.element) then return end
	-- Continue even if an ancestor is already marked: the marking may have stopped at a view below it.
	local parent = node.parent
	while parent do
		local view_state = parent.view_state
		-- A view that is being filled measures its content anyway, so the sizes of its ancestors stay valid.
		if view_state and view_state.is_filling then return end
		if view_state then
			request_fill(parent)
			if not affects_surrounding_layout(parent.element) then return end
		end
		parent.is_size_valid, parent.min_content_width = false, -1
		if get_overlay_placement(parent.element) then return end
		parent = parent.parent
	end
end

-- Returns the innermost nested UI that contains the element at path, the path of its part, and the rest of the path inside of it.
local function find_nested_ui(tree_state, path)
	--: is(tree_state, TreeState)
	--: is(path, String)
	--: returns(Optional(elements.NestedUiContext), String, String)
	local closest_context, closest_path = nil, "" --: is(closest_context, Optional(elements.NestedUiContext))
	for context_path, context in pairs(tree_state.nested_ui_contexts_by_path) do
		if (not closest_context or #context_path > #closest_path) and text_operations.starts_with(path, context_path .. "/") then closest_context, closest_path = context, context_path end
	end
	return closest_context, closest_path, path:sub(#closest_path + 1)
end

-- Returns whether the element at path may get the focus when it requests it.
local function may_request_focus(tree_state, path)
	--: is(tree_state, TreeState)
	--: is(path, String)
	--: returns(Boolean)
	local guest, context_path = find_nested_ui(tree_state, path)
	return not guest or not guest.is_quiet or tree_state.focused_path ~= nil and text_operations.starts_with(tree_state.focused_path, context_path .. "/")
end

-- Adds a node to the groups that are drawn above everything else, or removes it.
local function set_overlay_listed(node, is_listed)
	--: is(node, Node)
	--: is(is_listed, Boolean)
	--: returns()
	local tree_state, overlays = node.tree_state, {}
	--: is(overlays, List(Node))
	for _, top in ipairs(tree_state.overlays) do
		if top ~= node then overlays[#overlays + 1] = top end
	end
	if is_listed then overlays[#overlays + 1] = node end
	tree_state.overlays = overlays
	local focus, control = tree_state.focused_path, node.element.control
	if is_listed then
		node.focus_path_before_overlay = focus
		if control and control.is_modal then tree_state.opened_modal_overlay = node end
	-- If a submenu closes together with its parent menu, the parent has already restored the focus.
	elseif focus and node.focus_path_before_overlay and tree_state.nodes_by_path[node.focus_path_before_overlay] and is_node_inside(tree_state.nodes_by_path[focus], node) then
		tree_state.previous_focus_by_path[focus] = node.focus_path_before_overlay
	end
end

local function remove_node(node)
	--: is(node, Node)
	--: returns()
	local tree_state, view_state = node.tree_state, node.view_state
	if get_overlay_placement(node.element) then set_overlay_listed(node, false) end
	if get_group_effects(node.element) then tree_state.picture_count = tree_state.picture_count - 1 end
	if node.change_reader then change_tracking.stop_tracking_reads(node.change_reader) end
	if node.drawn_position then add_damage(tree_state, node.drawn_position) end
	local is_last = tree_state.nodes_by_path[node.path] == node
	if is_last then
		tree_state.nodes_by_path[node.path] = nil
		local guest, _, name = find_nested_ui(tree_state, node.path)
		if view_state then
			if guest then guest.discard_state(name) else tree_state.ui_state:release_scroll_position(node.path) end
		end
	end
	tree_state.node_count = tree_state.node_count - 1
	node.parent = nil
	if view_state then
		for _, child in pairs(view_state.nodes_by_item_key) do remove_node(child) end
	else
		for _, child in ipairs(node.children) do remove_node(child) end
	end
	if is_last and node.element.discriminator == "part" then tree_state.nested_ui_contexts_by_path[node.path] = nil end
end

local function get_nested_ui_context(element)
	--: is(element, elements.Element)
	--: returns(Optional(elements.NestedUiContext))
	if element.discriminator == "part" then return element.nested_ui_context end
	return nil
end

local function are_draw_arguments_equal(a, b)
	--: is(a, List(Number))
	--: is(b, List(Number))
	--: returns(Boolean)
	if #a ~= #b then return false end
	for i, value in ipairs(a) do
		if b[i] ~= value then return false end
	end
	return true
end

local apply_element_change

-- Returns the node for an element at this position: the previous node if it has the same kind and name, otherwise a new one.
local function reuse_or_create_node(tree_state, parent, previous_node, key, element)
	--: is(tree_state, TreeState)
	--: is(parent, Optional(Node))
	--: is(previous_node, Optional(Node))
	--: is(key, String)
	--: is(element, elements.Element)
	--: returns(Node)
	if previous_node and previous_node.element.discriminator == element.discriminator and previous_node.key == key and get_nested_ui_context(previous_node.element) == get_nested_ui_context(element) then
		local previous_element = previous_node.element
		if previous_element ~= element then
			previous_node.element = element
			apply_element_change(previous_node, previous_element)
		end
		return previous_node
	end
	if previous_node then remove_node(previous_node) end
	local node = new_node(tree_state, parent, key, element)
	apply_element_change(node, nil)
	return node
end

local function set_children(node, children)
	--: is(node, Node)
	--: is(children, List(elements.Element))
	--: returns()
	local previous_children, nodes, changed = node.children, create_empty_node_list(), #children ~= #node.children
	local by_key = nil
	--: is(by_key, Optional(Map(String, Node)))
	for i, element in ipairs(children) do
		local key, previous_node = element.key or UNNAMED_KEY_PREFIX .. i, previous_children[i]
		if not previous_node or previous_node.key ~= key then
			changed = true
			if not by_key then
				by_key = {}
				for _, previous_child in ipairs(previous_children) do by_key[previous_child.key] = previous_child end
			end
			previous_node = by_key[key]
		end
		if previous_node and previous_node.element.discriminator ~= element.discriminator then changed = true end
		nodes[i] = reuse_or_create_node(node.tree_state, node, previous_node, key, element)
	end
	if not changed then return end
	node.children = nodes
	local is_kept = {}
	--: is(is_kept, Map(Node, Boolean))
	for _, kept_node in ipairs(nodes) do is_kept[kept_node] = true end
	for _, previous_child in ipairs(previous_children) do
		if not is_kept[previous_child] and previous_child.parent then remove_node(previous_child) end
	end
	invalidate_size(node)
end

local function nothing() end
--: is(nothing, elements.DrawFunction)

-- Creates the content of a part again.
local function rebuild_part(node)
	--: is(node, Node)
	--: returns()
	local element, tree_state, reader = node.element, node.tree_state, node.change_reader
	if element.discriminator ~= "part" then return end
	tree_state.is_redraw_needed = true
	if not reader then
		reader = change_tracking.create_change_reader(function() tree_state.parts_to_rebuild[#tree_state.parts_to_rebuild + 1] = node end)
		node.change_reader = reader
	end
	local result, error_message = change_tracking.track_reads(reader, function() return element.create_element(element.argument) end)
	-- The page isn't always the root, because a window puts a frame around it.
	local is_page = false --: is(is_page, Boolean)
	if result and result.discriminator == "part" then is_page = result.is_page_root == true and not find_nested_ui(tree_state, node.path .. "/") else end
	if is_page then tree_state.page_path = node.path end
	if not node.parent or is_page then tree_state.is_root_or_page_rebuilt = true end
	if not result then
		tree_state.errors[#tree_state.errors + 1] = node.path .. ": " .. (error_message or "")
		if node.children[1] then return end
		result = { discriminator = "drawing", draw = nothing, draw_arguments = {}, width = 0, height = 0 }
		--: is(result, elements.Element)
	end
	set_children(node, { result })
end

-- previous_view_state: the state of the view when it had a different scroll position object.
local function initialize_view_state(node, scroll_anchor, previous_view_state)
	--: is(node, Node)
	--: is(scroll_anchor, scroll_positions.ScrollPosition)
	--: is(previous_view_state, Optional(ViewState))
	--: returns()
	local items = previous_view_state and previous_view_state.nodes_by_item_key or {}
	--: is(items, Map(String, Node))
	local view_state = { item_height_estimates = item_height_estimates.new(), measured_width = -1, stays_at_end = false, anchored_style_sheet = nil, resize_count_when_sized = 0, max_overscroll_before = 0, max_overscroll_after = 0, is_content_held_in_place = false, is_filled_after_scrolling = false, nodes_by_item_key = items, scroll_anchor = scroll_anchor:get_scroll_anchor(), scroll_position = scroll_anchor, scroll_version = scroll_anchor.changes.version, first_index = 1, last_index = 0, first_index_before_reveal = nil,
		item_count = 0, fill_count = previous_view_state and previous_view_state.fill_count or 0, needs_fill = previous_view_state ~= nil and previous_view_state.needs_fill, is_filling = false, item_key_to_reveal = nil }
	--: is(view_state, ViewState)
	node.view_state = view_state
	node.change_reader = node.change_reader or change_tracking.create_change_reader(function()
		request_fill(node)
		if affects_surrounding_layout(node.element) then invalidate_size(node) end
	end)
end

-- Returns whether the drawing depends on the status of the control that it belongs to. Drawings receive this status, and fields show a
-- caret.
local function depends_on_control_state(element)
	--: is(element, elements.Element)
	--: returns(Boolean)
	return element.discriminator == "drawing" or element.discriminator == "text" and element.editor ~= nil
end

-- Marks the drawings that show the status of the element at path to be drawn again.
-- active: only those of the item with this key.
local function invalidate_control_state(tree_state, path, active)
	--: is(tree_state, TreeState)
	--: is(path, Optional(String))
	--: is(active, Optional(String))
	--: returns()
	local node = path and tree_state.nodes_by_path[path]
	if not node then return end
	tree_state.is_redraw_needed = true
	local function redraw(target)
		--: is(target, Node)
		--: returns()
		if depends_on_control_state(target.element) then target.display_list = nil end
		for _, child in ipairs(target.children) do
			if not child.element.control then redraw(child) end
		end
	end
	local items, control = node.view_state and node.view_state.nodes_by_item_key, node.element.control
	local key = active or control and control.active_item_key
	local item = items and key and items[key]
	if item then
		local owner = item
		while not owner.element.control and #owner.children == 1 do owner = owner.children[1] or owner end
		redraw(owner)
	end
	if active then return end
	redraw(node)
	local parent = node.parent
	while parent and not parent.element.control do
		if is_merged_with_inner_control(parent.element) then redraw(parent) end
		parent = parent.parent
	end
end

local function apply_text_change(node, text_element, previous_element)
	--: is(node, Node)
	--: is(text_element, elements.TextElement)
	--: is(previous_element, Optional(elements.Element))
	--: returns()
	if not previous_element or previous_element.discriminator ~= "text" then return end
	local is_layout_changed = text_element.text ~= previous_element.text or text_element.style ~= previous_element.style or text_element.editor ~= previous_element.editor or text_element.highlighted_ranges ~= previous_element.highlighted_ranges
	if is_layout_changed or text_element.color ~= previous_element.color or text_element.highlight_revision ~= previous_element.highlight_revision or text_element.highlight_colors ~= previous_element.highlight_colors or text_element.text_halo ~= previous_element.text_halo then node.display_list = nil end
	if is_layout_changed or text_element.line_number_color ~= previous_element.line_number_color or text_element.display_options ~= previous_element.display_options or text_element.editor_revision ~= previous_element.editor_revision or text_element.caret_color ~= previous_element.caret_color or text_element.selection_color ~= previous_element.selection_color or text_element.selection_outline_color ~= previous_element.selection_outline_color then
		node.display_list = nil
		if text_element.editor and text_element.editor.edited_text.multiline then invalidate_size(node) end
	end
	if not is_layout_changed then return end
	node.text_layout = nil
	-- The size of a one-line field doesn't depend on its text.
	if not text_element.editor or text_element.editor ~= previous_element.editor or text_element.style ~= previous_element.style then invalidate_size(node) end
end

local function apply_drawing_change(node, drawing_element, previous_element)
	--: is(node, Node)
	--: is(drawing_element, elements.DrawingElement)
	--: is(previous_element, Optional(elements.Element))
	--: returns()
	if not previous_element or previous_element.discriminator ~= "drawing" then return end
	if drawing_element.width ~= previous_element.width or drawing_element.height ~= previous_element.height then invalidate_size(node) end
	if drawing_element.draw ~= previous_element.draw or not are_draw_arguments_equal(drawing_element.draw_arguments, previous_element.draw_arguments) then node.display_list = nil end
end

-- Returns whether two elements have the same content: a group lays out its children in the same way, a part is created in the same way, or
-- a view shows the same items.
local function is_content_unchanged(element, previous_element)
	--: is(element, elements.Element)
	--: is(previous_element, Optional(elements.Element))
	--: returns(Boolean)
	if not previous_element then return false end
	if element.discriminator == "group" and previous_element.discriminator == "group" then return element.layout_manager == previous_element.layout_manager and element.min_width_px == previous_element.min_width_px and element.empty_width_px == previous_element.empty_width_px end
	if element.discriminator == "part" and previous_element.discriminator == "part" then return element.create_element == previous_element.create_element and element.argument == previous_element.argument end
	if element.discriminator == "view" and previous_element.discriminator == "view" then
		return element.create_item_element == previous_element.create_item_element and element.item_source == previous_element.item_source and element.scrolling_layout == previous_element.scrolling_layout and element.should_fit_content == previous_element.should_fit_content and element.reports_content_height == previous_element.reports_content_height
	end
	return false
end

local function apply_view_change(node, view_element, previous_element)
	--: is(node, Node)
	--: is(view_element, elements.ViewElement)
	--: is(previous_element, Optional(elements.Element))
	--: returns()
	local control, view_state, previous_control = view_element.control, node.view_state, previous_element and previous_element.control
	local guest, _, name = find_nested_ui(node.tree_state, node.path)
	local scroll_position = view_element.scroll_position or guest and guest.get_scroll_position(name) or node.tree_state.ui_state:get_scroll_position(node.path)
	if previous_element and (affects_surrounding_layout(view_element) or affects_surrounding_layout(previous_element)) and not is_content_unchanged(view_element, previous_element) then invalidate_size(node) end
	local item = view_state and view_state.nodes_by_item_key.all
	if view_element.single_element and view_state and item then
		local child = reuse_or_create_node(node.tree_state, node, item, "all", view_element.single_element)
		if child ~= item then view_state.nodes_by_item_key.all, child.y, child.fill_number = child, huge, view_state.fill_count end
	end
	if not view_state or view_state.scroll_position ~= scroll_position then initialize_view_state(node, scroll_position, view_state) end
	view_state = node.view_state
	if view_state and control and previous_control and previous_control.active_item_key ~= control.active_item_key then
		-- The active item looks like a focused element, so draw the old and the new one again.
		invalidate_control_state(node.tree_state, node.path, previous_control.active_item_key)
		invalidate_control_state(node.tree_state, node.path, control.active_item_key)
	end
	if view_state and control and control.active_item_key and previous_control and (previous_control.active_item_key ~= control.active_item_key or previous_control.scroll_request_id ~= control.scroll_request_id) then
		-- Store the first item now, because the view may be filled again before the item is revealed.
		view_state.item_key_to_reveal, view_state.first_index_before_reveal = control.active_item_key, view_state.first_index
		for child_index, child in ipairs(node.children) do
			if child.y > -1 then
				view_state.first_index_before_reveal = view_state.first_index + child_index - 1
				break
			end
		end
	end
	-- A view that only moved keeps the user's scroll position. A new one scrolls to its active item.
	if view_state and control and control.active_item_key and not previous_control and (control.is_focus_requested or control.should_reveal_active_item) then view_state.item_key_to_reveal = control.active_item_key end
	request_fill(node)
end

local function are_backdrops_equal(a, b)
	--: is(a, Optional(elements.GroupBackdrop))
	--: is(b, Optional(elements.GroupBackdrop))
	--: returns(Boolean)
	if not a or not b then return a == b end
	if a.draw ~= b.draw or #a.draw_arguments ~= #b.draw_arguments then return false end
	for i, arg in ipairs(a.draw_arguments) do
		if arg ~= b.draw_arguments[i] then return false end
	end
	return true
end

local function are_group_effects_equal(a, b)
	--: is(a, Optional(elements.GroupEffects))
	--: is(b, Optional(elements.GroupEffects))
	--: returns(Boolean)
	if not a or not b then return a == b end
	return are_backdrops_equal(a.backdrop, b.backdrop) and a.opacity == b.opacity and a.rotation_radians == b.rotation_radians and a.scale == b.scale and a.blend_mode == b.blend_mode and a.clip_shape == b.clip_shape
end



-- Applies the change from the previous element to the node's current element, which has the same kind. previous_element: nil if the node is
-- new.
function apply_element_change(node, previous_element)
	--: is(node, Node)
	--: is(previous_element, Optional(elements.Element))
	--: returns()
	local element, tree_state = node.element, node.tree_state
	local control = element.control
	if element.discriminator == "text" then
		apply_text_change(node, element, previous_element)
	elseif element.discriminator == "drawing" then
		apply_drawing_change(node, element, previous_element)
	elseif element.discriminator == "group" then
		if previous_element and not is_content_unchanged(element, previous_element) then invalidate_size(node) end
		if previous_element and get_clip_border(previous_element) ~= element.clip_border then tree_state.is_redraw_needed = true end
		if (element.overlay ~= nil) ~= (previous_element ~= nil and get_overlay_placement(previous_element) ~= nil) then set_overlay_listed(node, element.overlay ~= nil) end
		local previous_effects = previous_element and get_group_effects(previous_element)
		if not are_group_effects_equal(element.effects, previous_effects) then
			tree_state.picture_count, tree_state.is_redraw_needed = tree_state.picture_count + (element.effects and 1 or 0) - (previous_effects and 1 or 0), true
			if node.drawn_position then add_damage(tree_state, node.drawn_position) end
			-- The group isn't drawn as one picture anymore, or its effects have changed.
			node.drawn_position, node.display_list = nil, nil
		end
		set_children(node, element.children)
	elseif element.discriminator == "view" then
		apply_view_change(node, element, previous_element)
	else
		local guest = element.nested_ui_context
		if guest then tree_state.nested_ui_contexts_by_path[node.path], guest.part_path = guest, node.path end
		if not is_content_unchanged(element, previous_element) then rebuild_part(node) end
	end
	if control and control.is_focus_requested and tree_state.focused_path ~= node.path and may_request_focus(tree_state, node.path) then tree_state.requested_focus_path = node.path end
end

-- Returns the editor of a text element if the text can have several lines.
local function get_multiline_editor(element)
	--: is(element, elements.Element)
	--: returns(Optional(text_editors.TextEditor))
	if element.discriminator == "text" then return element.editor end
	return nil
end
local function get_long_text_editor(element)
	--: is(element, elements.Element)
	--: returns(Optional(text_editors.TextEditor))
	local multiline_editor = get_multiline_editor(element)
	if multiline_editor and multiline_editor.edited_text.multiline then return multiline_editor end
	return nil
end

local CARET_WIDTH_PX = 2

-- The layouts of line numbers. Cleared when there are too many.
local line_number_layouts_by_style = weak_map()
--: LineNumberLayouts = { layout_count = Number, layouts_by_number = Map(Number, text_layouts.TextLayout) }
--: is(line_number_layouts_by_style, Map(text_layouts.TextStyle, LineNumberLayouts))
local function get_line_number_layout(style, number)
	--: is(style, text_layouts.TextStyle)
	--: is(number, Number)
	--: returns(text_layouts.TextLayout)
	local cached_layouts = line_number_layouts_by_style[style]
	if not cached_layouts or cached_layouts.layout_count > 2000 then
		cached_layouts = { layout_count = 0, layouts_by_number = {} }
		--: is(cached_layouts, LineNumberLayouts)
	end
	local layout = cached_layouts.layouts_by_number[number]
	if not layout then
		layout = text_layouts.create_layout(("%d"):format(number), { fonts = style.fonts, size = style.size })
		cached_layouts.layouts_by_number[number], cached_layouts.layout_count = layout, cached_layouts.layout_count + 1
		line_number_layouts_by_style[style] = cached_layouts
	end
	return layout
end

-- Returns the width of the space between the line numbers and the text.
local function get_line_number_gap(style)
	--: is(style, text_layouts.TextStyle)
	--: returns(Number)
	return ceil(style.size)
end

-- Returns the width of the line numbers beside a text, including the space after them.
local function compute_gutter_width(text_element, text_editor)
	--: is(text_element, elements.TextElement)
	--: is(text_editor, text_editors.TextEditor)
	--: returns(Number)
	local comparison = text_editor.comparison
	if not text_element.line_number_color then return (comparison or text_editor.folding) and get_line_number_gap(text_element.style) or 0 end
	local lines = (piece_tree.get_measured_values(text_editor.edited_text.content, piece_tree.line_and_utf16_measure)[1] or 0) + 1
	if comparison then lines = max(lines, (piece_tree.get_measured_values(comparison.base, piece_tree.line_and_utf16_measure)[1] or 0) + 1) end
	-- In fonts whose digits differ in width, 8 is one of the widest. Reserve space for at least three digits, so that a short text doesn't
	-- move at every tenth line.
	return ceil(get_line_number_layout(text_element.style, tonumber(("8"):rep(max(3, #("%d"):format(lines)))) or 0).width) + get_line_number_gap(text_element.style)
end

-- A text and its base are shown side by side if there is space for this many letters per line in each column.
local MIN_COLUMN_WIDTH_IN_LETTERS = 80

-- Lays out a multiline text for the width w, beside its line numbers, and beside its base if there is enough space.
local function layout_long_text(node, text_element, text_editor, width)
	--: is(node, Node); is(text_element, elements.TextElement); is(text_editor, text_editors.TextEditor); is(width, Number)
	--: returns()
	local gutter, gap, text_view_state, parts = compute_gutter_width(text_element, text_editor), get_line_number_gap(text_element.style), get_text_view_state(node), text_editor.virtualized_layout
	local column_width = floor((width - CARET_WIDTH_PX - gap) / 2)
	local is_beside = text_editor.comparison ~= nil and parts ~= nil and column_width - gutter >= MIN_COLUMN_WIDTH_IN_LETTERS * parts.average_letter_width
	text_editor:set_base_beside_text(is_beside, column_width + gap, gutter)
	local aside = { text_x = gutter, end_x = column_width, changed_text_x = column_width + gap } --: is(aside, BaseTextColumn)
	text_view_state.base_text_column = is_beside and aside or nil
	text_view_state.hidden_start_width = is_beside and -(column_width + gap + gutter) or -gutter
	if text_element.display_options and not text_element.display_options.should_wrap_lines and not text_editor.comparison then
		text_view_state.horizontal_scroll_position = text_view_state.horizontal_scroll_position or 0
		text_view_state.hidden_start_width = text_view_state.horizontal_scroll_position - gutter
		return text_editor:set_width(nil)
	end
	text_view_state.horizontal_scroll_position = nil
	text_editor:set_width(max(1, is_beside and column_width - gutter or width - CARET_WIDTH_PX - gutter))
end

-- Sizes ---------------------------------------------------------------------------

-- How much narrower than its preferred width a text can be before it wraps. Sums of widths have rounding errors.
local WRAP_TOLERANCE_PX = 0.01

local function text_layout(node, text_element)
	--: is(node, Node)
	--: is(text_element, elements.TextElement)
	--: returns(text_layouts.TextLayout)
	if text_element.editor then return text_element.editor.layout end
	local layout, highlighted_ranges = node.text_layout, text_element.highlighted_ranges
	if not layout then
		local emphasis = highlighted_ranges and {} or nil --: is(emphasis, Optional(List(text_layouts.Emphasis)))
		for _, highlighted_range in ipairs(highlighted_ranges or {}) do
			local kind = text_editors.find_by_mark_name(code_colors.EMPHASIS_BY_NAME, highlighted_range.highlight_name)
			if kind and emphasis then emphasis[#emphasis + 1] = { start_byte = highlighted_range.start_byte, end_byte = highlighted_range.end_byte, font_style = kind } end
		end
		layout = text_layouts.create_layout(text_element.text, text_element.style, emphasis)
	end
	node.text_layout = layout
	return layout
end

-- Returns the children of a node as layouts see them.
local function create_layout_children(node)
	--: is(node, Node)
	--: returns(elements.LayoutChildren)
	local nodes, child = node.children, node.tree_state.create_layout_child
	for _, owned_node in ipairs(nodes) do
		if is_overlay(owned_node) then
			local remaining_nodes = create_empty_node_list()
			for _, other_node in ipairs(nodes) do
				if not is_overlay(other_node) then remaining_nodes[#remaining_nodes + 1] = other_node end
			end
			nodes = remaining_nodes
			break
		end
	end
	local items = { count = #nodes, get_child = function(i) return child(nodes[i] or error("no child " .. i, 0)) end }
	--: is(items, elements.LayoutChildren)
	return items
end

-- Returns the first item of a view. Creates its node if necessary.
local function get_or_create_first_item(node)
	--: is(node, Node)
	--: returns(Optional(Node))
	local element, view_state = node.element, node.view_state
	if element.discriminator ~= "view" or not view_state then return nil end
	local key = element.item_source.find_key_at(1)
	if not key then return nil end
	local filling = view_state.is_filling
	view_state.is_filling = true
	local child = reuse_or_create_node(node.tree_state, node, view_state.nodes_by_item_key[key], key, element.single_element or elements.create_part(key, element.create_item_element, key))
	view_state.is_filling = filling
	if not view_state.nodes_by_item_key[key] then
		-- Not visible until the item is placed.
		view_state.nodes_by_item_key[key], child.y, child.fill_number = child, huge, view_state.fill_count
	end
	return child
end

-- Returns the minimum width, and the preferred width without a limit.
function Node:measure_intrinsic_widths()
	--: returns(Number, Number)
	if self.min_content_width >= 0 then return self.min_content_width, self.max_content_width end
	local element, min_width, max_width = self.element, 0, 0
	if element.discriminator == "text" then
		if element.editor then
			min_width, max_width = element.style.size * 3, element.style.size * 12
		else
			local layout = text_layout(self, element)
			min_width, max_width = layout:get_min_content_width(), layout:get_max_content_width()
			if not element.should_fill_width then min_width, max_width = ceil(min_width), ceil(max_width) end
		end
	elseif element.discriminator == "drawing" then
		min_width, max_width = element.width, element.width
	elseif element.discriminator == "group" then
		min_width, max_width = element.layout_manager.measure_intrinsic_widths(create_layout_children(self))
	elseif element.discriminator == "part" then
		local child = self.children[1]
		if child and not get_overlay_placement(child.element) then min_width, max_width = child:measure_intrinsic_widths() end
	else
		local first_item = fits_its_content(element) and get_or_create_first_item(self) or nil
		if first_item then min_width, max_width = first_item:measure_intrinsic_widths() end
	end
	self.min_content_width, self.max_content_width = min_width, max_width
	return min_width, max_width
end

function Node:get_min_and_empty_width()
	--: returns(Optional(Number), Number)
	local element = self.element
	if element.discriminator == "part" then
		local child = self.children[1]
		if child then return child:get_min_and_empty_width() end
	elseif element.discriminator == "group" then return element.min_width_px, element.empty_width_px or 0
	else return nil, 0 end
	return nil, 0
end

-- Returns the key of the item that has the focus or contains the focused element.
local function find_focused_item_key(node)
	--: is(node, Node)
	--: returns(Optional(String))
	local focus = node.tree_state.focused_path
	if not focus or not is_inside_path(focus, node.path) then return nil end
	return key_from_path_component(focus:sub(#node.path + 2):match("^[^/]*") or "")
end

-- Returns whether the focus is in an overlay that belongs to an item, such as its menu. This item can be different from the active one.
local function is_focus_in_overlay_of_item(node)
	--: is(node, Node)
	--: returns(Boolean)
	local ancestor = node.tree_state.nodes_by_path[node.tree_state.focused_path or ""]
	while ancestor and ancestor ~= node do
		if get_overlay_placement(ancestor.element) then return true end
		ancestor = ancestor.parent
	end
	return false
end

-- Returns the start and end of the visible part, as fractions of the whole content.
-- The heights of items that have been visible are known (ui.item_height_estimates). The others count with the average height, so a few high
-- items among many low ones don't change the size of the visible part during scrolling. Items at the same y form a row and share its height
-- equally, so this works for every layout that scrolls vertically.
local function estimate_visible_range(height_estimates, nodes, first_index, count, visible_height)
	--: is(height_estimates, item_height_estimates.ItemHeightEstimates)
	--: is(nodes, List(Node))
	--: is(first_index, Number)
	--: is(count, Number)
	--: is(visible_height, Number)
	--: returns(Number, Number)
	local top, bottom = nodes[1], nodes[#nodes]
	if not top or not bottom then return 0, 1 end
	-- A row ends where the next one starts. The height of the last row is that of its highest item.
	local row_start, y, height = 1, top.y, 0
	for child_index, child in ipairs(nodes) do
		if child.y ~= y then
			for i = row_start, child_index - 1 do height_estimates:set_item_height(count, first_index + i - 1, (child.y - y) / (child_index - row_start)) end
			row_start, y, height = child_index, child.y, 0
		end
		height = max(height, child.height)
	end
	for i = row_start, #nodes do height_estimates:set_item_height(count, first_index + i - 1, height / (#nodes - row_start + 1)) end
	local height_before, total_height = height_estimates:estimate_height_before(first_index), height_estimates:estimate_total_height()
	local is_start, is_end = first_index == 1 and top.y >= 0, first_index + #nodes - 1 == count and bottom.y + bottom.height <= visible_height + 1e-6
	if height_before and total_height and total_height > 0 then
		if is_start and is_end then return 0, 1 end
		local visible_fraction = min(1, visible_height / max(total_height, visible_height))
		if is_end then return 1 - visible_fraction, 1 end
		-- The view isn't at its end, so don't return exactly the end.
		local start = is_start and 0 or min(max(0, (height_before - top.y) / total_height), 1 - visible_fraction - 1e-6)
		return max(0, start), max(0, start) + visible_fraction
	end
	-- No item has a height.
	return 0, 1
end

-- Places the visible items and removes the others, except for an item with the focus, which must keep receiving keys.
local function place_view_items(node, view_state, view_element)
	--: is(node, Node)
	--: is(view_state, ViewState)
	--: is(view_element, elements.ViewElement)
	--: returns()
	local tree_state, source, item, scroll_position = node.tree_state, view_element.item_source, view_element.create_item_element, view_state.scroll_position
	scroll_position.changes:record_read("")
	if view_state.scroll_version ~= scroll_position.changes.version then view_state.scroll_anchor, view_state.scroll_version = scroll_position:get_scroll_anchor(), scroll_position.changes.version end
	view_state.fill_count = view_state.fill_count + 1
	local nodes, pass, count, scroll_anchor = {}, view_state.fill_count, source.count_items(), view_state.scroll_anchor
	--: is(nodes, Map(Number, Node))
	local function node_of(key)
		--: is(key, String)
		--: returns(Node)
		local child = reuse_or_create_node(tree_state, node, view_state.nodes_by_item_key[key], key, view_element.single_element or elements.create_part(key, item, key))
		-- Not visible unless the item is placed below.
		view_state.nodes_by_item_key[key], child.y = child, huge
		return child
	end
	local function at_index(i)
		--: is(i, Number)
		--: returns(Node)
		local child = nodes[i]
		if child then return child end
		local key, waiting = source.find_key_at(i), view_element.create_placeholder
		if key then child = node_of(key)
		elseif waiting then
			local name = PLACEHOLDER_KEY_PREFIX .. i
			child = reuse_or_create_node(tree_state, node, view_state.nodes_by_item_key[name], name, elements.create_part(name, waiting, tostring(i)))
			view_state.nodes_by_item_key[name], child.y = child, huge
		else error("item " .. i .. " isn't here, and the view has no `create_placeholder`", 0) end
		nodes[i] = child
		return child
	end
	local items = { count = count, get_child = function(i) return tree_state.create_layout_child(at_index(i)) end }
	--: is(items, elements.LayoutChildren)
	local available_space = { width = node.width, height = node.height, is_right_to_left = tree_state.user_preferences.is_right_to_left, horizontal_scroll_position = scroll_anchor.horizontal_offset_px, max_overscroll_before = view_state.is_content_held_in_place and huge or view_state.max_overscroll_before, max_overscroll_after = view_state.is_content_held_in_place and huge or view_state.max_overscroll_after }
	--: is(available_space, elements.AvailableSpace)
	-- If the item at the scroll position doesn't exist anymore, the item that replaced it takes its position.
	local index, find_scroll_anchor = scroll_anchor.item_index, source.find_scroll_anchor
	if find_scroll_anchor then
		local replacement_key, is_start = find_scroll_anchor(scroll_anchor.item_key or "")
		local replacement_node = replacement_key and view_state.nodes_by_item_key[replacement_key]
		if is_start then scroll_anchor = { item_key = nil, item_index = 1, item_offset_px = huge, horizontal_offset_px = scroll_anchor.horizontal_offset_px }
		elseif replacement_key then scroll_anchor = { item_key = replacement_key, item_index = index, item_offset_px = replacement_node and replacement_node.y > -huge and replacement_node.y < huge and replacement_node.y or scroll_anchor.item_offset_px, horizontal_offset_px = scroll_anchor.horizontal_offset_px } end
		index = scroll_anchor.item_index
	end
	-- Use the previous index until the new one is known.
	if scroll_anchor.item_key then index = source.find_index_of(scroll_anchor.item_key) or index end
	local first_index, offset = view_element.scrolling_layout.place_visible_items(items, available_space, max(1, min(index, count)), scroll_anchor.item_offset_px)
	local visible_nodes, i = create_empty_node_list(), first_index
	while true do
		local child = nodes[i]
		if not child then break end
		if child.y < node.height then
			visible_nodes[#visible_nodes + 1], child.fill_number = child, pass
			view_state.last_index = i
		end
		i = i + 1
	end
	if #visible_nodes == 0 then view_state.last_index = first_index - 1 end
	node.children, view_state.first_index, view_state.item_count = visible_nodes, first_index, count
	if view_element.anchored_style_sheet then
		-- The extra space is removed as soon as the user has scrolled past it. It isn't removed when the content grows, because the content
		-- may shrink again, such as when the title of a card is edited, and the items would then move.
		local bottom, overscroll_before = 0, first_index == 1 and offset - (view_element.scrolling_layout.leading_space_px or 0) or -huge
		for _, child in ipairs(visible_nodes) do bottom = max(bottom, child.y + child.height) end
		local overscroll_after = overscroll_before < 0 and view_state.last_index == count and max(0, node.height - bottom - (view_element.scrolling_layout.trailing_space_px or 0)) or 0
		view_state.max_overscroll_before, view_state.max_overscroll_after = max(0, overscroll_before), (view_state.is_filled_after_scrolling or view_state.is_content_held_in_place) and overscroll_after or max(view_state.max_overscroll_after, overscroll_after)
	end
	view_state.is_filled_after_scrolling = false
	local focused, control = find_focused_item_key(node), view_element.control
	local on_it = not is_focus_in_overlay_of_item(node) and focused or nil
	-- Choose the item that keeps its position when others change: the active item if it's visible, otherwise the focused one, otherwise the
	-- first one whose start is visible. An item that starts above the visible area could still grow, and the items below it must not move
	-- then. Ignore fractions of a pixel, because a page can't scroll by them.
	local hold, is_active = 1, false
	for child_index, child in ipairs(visible_nodes) do
		if child.y > -1 then
			hold = child_index
			break
		end
	end
	local line = visible_nodes[hold]
	for child_index, child in ipairs(visible_nodes) do
		-- If several items are side by side, prefer the previous anchor, so that the position is restored when the number of columns
		-- changes and changes back.
		local is_whole = child.y > -1 and child.y + child.height < node.height + 1
		if is_whole and control and control.active_item_key == child.key then hold, is_active = child_index, true
		elseif not is_active and (is_whole and on_it == child.key or line and child.key == scroll_anchor.item_key and child.y == line.y) then hold = child_index end
	end
	local anchor_node = visible_nodes[hold]
	-- An item without a key is identified by its index.
	view_state.scroll_anchor = { item_key = anchor_node and anchor_node.key:sub(1, 1) ~= PLACEHOLDER_KEY_PREFIX and anchor_node.key or nil, item_index = first_index + hold - 1, item_offset_px = anchor_node and anchor_node.y or offset, horizontal_offset_px = available_space.horizontal_scroll_position }
	scroll_position:set_scroll_anchor(view_state.scroll_anchor)
	if focused then
		local other_node = view_state.nodes_by_item_key[focused]
		if not other_node or other_node.fill_number ~= pass then
			local _, focused_index = source.find_index_of(focused)
			if focused_index then
				other_node = node_of(focused)
				other_node.y, other_node.fill_number = -huge, pass
			end
		end
	end
	local bar = view_element.scroll_bar_state
	if bar then
		bar.changes:record_read("wanted")
		-- Items wrap differently in another width.
		if view_state.measured_width ~= node.width then view_state.item_height_estimates, view_state.measured_width = item_height_estimates.new(), node.width end
		bar:set_visible_range(node.path, estimate_visible_range(view_state.item_height_estimates, visible_nodes, first_index, count, node.height))
	end
	for key, child in pairs(view_state.nodes_by_item_key) do
		if child.fill_number ~= pass then
			view_state.nodes_by_item_key[key] = nil
			remove_node(child)
		end
	end
end

local function fill_view(node)
	--: is(node, Node)
	--: returns()
	local element, view_state, reader, tree_state = node.element, node.view_state, node.change_reader, node.tree_state
	if element.discriminator ~= "view" or not view_state or not reader then return end
	-- Nodes that are created below don't have to be marked again.
	view_state.needs_fill, view_state.is_filling, tree_state.is_redraw_needed = true, true, true
	local filled, error_message = change_tracking.track_reads(reader, function()
		place_view_items(node, view_state, element)
		return true
	end)
	if not filled then tree_state.errors[#tree_state.errors + 1] = node.path .. ": " .. (error_message or "") end
	view_state.needs_fill, view_state.is_filling = false, false
end

-- Scrolls so that the item with this key starts at offset, and notifies the others that share the scroll position.
-- x: the horizontal position. nil: unchanged.
local function set_scroll_anchor(node, view_state, key, index, offset, x)
	--: is(node, Node)
	--: is(view_state, ViewState)
	--: is(key, Optional(String))
	--: is(index, Number)
	--: is(offset, Number)
	--: is(x, Optional(Number))
	--: returns()
	local scroll_anchor = { item_key = key, item_index = index, item_offset_px = offset, horizontal_offset_px = x or view_state.scroll_anchor.horizontal_offset_px }
	--: is(scroll_anchor, scroll_positions.ScrollAnchor)
	local scroll_position = view_state.scroll_position
	-- The view is filled right here, so skip its own notification.
	view_state.scroll_anchor, view_state.needs_fill, view_state.is_filled_after_scrolling, view_state.stays_at_end = scroll_anchor, true, true, false
	scroll_position:set_scroll_anchor(scroll_anchor)
	scroll_position.changes:record_change("")
	view_state.scroll_version = scroll_position.changes.version
	fill_view(node)
end

-- Scrolls as little as possible to make the item with this key visible.
local function scroll_item_into_view(node, key)
	--: is(node, Node)
	--: is(key, String)
	--: returns()
	local element, view_state = node.element, node.view_state
	if element.discriminator ~= "view" or not view_state then return end
	local index, has_index = element.item_source.find_index_of(key)
	if not index or not has_index then return end
	local child = view_state.nodes_by_item_key[key]
	if child and child.y >= 0 and child.y + child.height <= node.height then return end
	local first_index = view_state.first_index_before_reveal or view_state.first_index
	view_state.first_index_before_reveal = nil
	if index <= first_index or child and child.y > -huge and child.y < 0 then
		-- Include the space above the first item.
		return set_scroll_anchor(node, view_state, key, index, index == 1 and huge or 0)
	end
	-- The height of an item is only known once it exists. Assume the height of another item, and correct the position afterwards.
	local other_node = node.children[#node.children]
	set_scroll_anchor(node, view_state, key, index, node.height - (other_node and other_node.height or 1))
	local item_node = view_state.nodes_by_item_key[key]
	if item_node and item_node.y + item_node.height ~= node.height then
		-- If the item is higher than the view, show its start.
		set_scroll_anchor(node, view_state, key, index, max(0, node.height - item_node.height))
	end
end

-- Scrolls to a fraction of the whole content. The heights there are only known once the view is filled.
local function scroll_view_to_fraction(node, fraction)
	--: is(node, Node)
	--: is(fraction, Number)
	--: returns()
	local element, view_state = node.element, node.view_state
	if element.discriminator ~= "view" or not view_state or view_state.item_count == 0 then return end
	local total_height = view_state.item_height_estimates:estimate_total_height()
	local item_index, offset_in_item = view_state.item_height_estimates:find_item_at_height(fraction * (total_height or 0))
	if fraction > 0 and total_height and item_index and offset_in_item then
		-- Uses the same estimate as estimate_visible_range. Filling the view shows whether this is the end.
		return set_scroll_anchor(node, view_state, element.item_source.find_key_at(item_index), item_index, -offset_in_item)
	end
	local index = min(view_state.item_count, floor(fraction * view_state.item_count) + 1)
	set_scroll_anchor(node, view_state, element.item_source.find_key_at(index), index, fraction == 0 and huge or 0)
	if fraction == 0 then return end
	local top = node.children[1]
	-- The view didn't get that far, so this is the end.
	if not top or top.y ~= 0 then return end
	local row_item_count, row_height = 0, top.height
	for _, child in ipairs(node.children) do
		if child.y ~= 0 then
			row_height = child.y
			break
		end
		row_item_count = row_item_count + 1
	end
	local hidden = (fraction * view_state.item_count - (view_state.first_index - 1)) / row_item_count
	if hidden > 0 then set_scroll_anchor(node, view_state, top.key, view_state.first_index, -hidden * row_height) end
end

-- Returns whether the caret is in this node and visible. At the last line it's exactly at the edge, so allow for rounding errors.
local function is_caret_visible_in_node(self)
	--: is(self, Node)
	--: returns(Boolean)
	local tree_state = self.tree_state
	local node = tree_state.focused_path and tree_state.nodes_by_path[tree_state.focused_path]
	local text_editor = node and get_multiline_editor(node.element)
	if not node or not text_editor or not is_node_inside(node, self) then return false end
	local _, y, height = text_editor:get_caret_rectangle()
	if not y or not height then return false end
	local ancestor = node --: is(ancestor, Optional(Node))
	while ancestor and ancestor ~= self do
		if ancestor.y == -huge or ancestor.y == huge then return false end
		y, ancestor = y + ancestor.y, ancestor.parent
	end
	return y > -1 and y + height < self.height + 1
end

function Node:measure(available_width, height)
	--: is(available_width, Number)
	--: is(height, Optional(Number))
	--: returns(Number, Number)
	local element, old_width, old_height, view_state = self.element, self.width, self.height, self.view_state
	local anchored_style_sheet = view_state and element.discriminator == "view" and element.anchored_style_sheet or nil
	if self.is_size_valid and self.measured_for_width == available_width and self.measured_for_height == (height or -1) then
		if view_state then view_state.resize_count_when_sized = self.tree_state.resize_count end
		return self.width, self.height
	end
	self.measured_for_width, self.measured_for_height, self.is_size_valid = available_width, height or -1, true
	if element.discriminator == "text" then
		local long_text_editor = get_long_text_editor(element)
		if long_text_editor then
			layout_long_text(self, element, long_text_editor, available_width)
		end
		local layout = text_layout(self, element)
		if element.editor then
			self.width, self.height = available_width, long_text_editor and max(long_text_editor:get_height(), height or 0) or layout.height
			if long_text_editor then self.tree_state.long_text_nodes[self] = true end
		elseif element.should_fill_width then
			local _, width = self:measure_intrinsic_widths()
			layout:set_width(not element.is_single_line and available_width < width - WRAP_TOLERANCE_PX and available_width or nil, available_width)
			self.width, self.height = available_width, layout.height
		else
			local _, width = self:measure_intrinsic_widths()
			layout:set_width(available_width < width and available_width or nil)
			self.width, self.height = min(available_width, ceil(layout.width)), layout.height
		end
	elseif element.discriminator == "drawing" then
		self.width, self.height = element.width > 0 and min(available_width, element.width) or available_width, element.height > 0 and element.height or height or 0
	elseif element.discriminator == "group" then
		local available_space = { width = available_width, height = height, is_right_to_left = self.tree_state.user_preferences.is_right_to_left }
		--: is(available_space, elements.AvailableSpace)
		self.width, self.height = element.layout_manager.place_children(create_layout_children(self), available_space)
	elseif element.discriminator == "view" then
		local new_h = height or fits_its_content(element) and huge or 0
		if view_state and anchored_style_sheet then
			local height_change, first_child = old_height - new_h, self.children[1]
			-- A text whose start is visible keeps its start visible, because nothing would show that its first lines are hidden. Rows also
			-- don't keep their position under the pointer while the user types in a field beside them, such as a search field.
			local focused = self.tree_state.focused_path and self.tree_state.nodes_by_path[self.tree_state.focused_path]
			local is_led = focused ~= nil and get_multiline_editor(focused.element) ~= nil and not is_node_inside(focused, self)
			local is_start = (element.single_element ~= nil or is_led and view_state.first_index == 1) and first_child ~= nil and first_child.y >= 0
			if height_change ~= 0 and not is_start and self.tree_state.is_root_or_page_rebuilt and view_state.anchored_style_sheet == anchored_style_sheet and view_state.resize_count_when_sized == self.tree_state.resize_count then
				-- Apply the changes of the content with the previous height first.
				fill_view(self)
				if is_caret_visible_in_node(self) then self.tree_state.path_to_scroll_into_view = self.tree_state.focused_path end
				self.height, view_state.is_content_held_in_place = new_h, true
				local scroll_anchor = view_state.scroll_anchor
				set_scroll_anchor(self, view_state, scroll_anchor.item_key, scroll_anchor.item_index, scroll_anchor.item_offset_px - height_change)
				view_state.is_content_held_in_place = false
			elseif view_state.anchored_style_sheet ~= anchored_style_sheet or view_state.resize_count_when_sized ~= self.tree_state.resize_count then view_state.max_overscroll_before, view_state.max_overscroll_after = 0, 0 end
			view_state.anchored_style_sheet, view_state.resize_count_when_sized = anchored_style_sheet, self.tree_state.resize_count
		end
		self.width, self.height = available_width, new_h
		fill_view(self)
		if fits_its_content(element) then self.height = self:get_content_height() or self.height end
	else
		local child = self.children[1]
		if child and get_overlay_placement(child.element) then self.width, self.height = 0, 0 elseif child then
			self.width, self.height = child:measure(available_width, height)
			child:set_position(0, 0)
		end
	end
	if self.width ~= old_width or self.height ~= old_height then self.display_list = nil end
	return self.width, self.height
end

-- Returns the height of the content if all of it is visible and lower than the node, or nil.
function Node:get_content_height()
	--: returns(Optional(Number))
	local element, view_state, last_child = self.element, self.view_state, self.children[#self.children]
	if element.discriminator == "part" then return last_child and last_child:get_content_height() end
	if element.discriminator ~= "view" or not view_state or view_state.first_index > 1 or view_state.last_index < view_state.item_count then return nil end
	local tail = element.scrolling_layout.trailing_space_px or 0
	local content_height = last_child and last_child.y + last_child.height + tail or tail
	return content_height < self.height and content_height or nil
end

function Node:set_position(x, y)
	--: is(x, Number)
	--: is(y, Number)
	--: returns()
	self.x, self.y = x, y
end
--: extends(Node, elements.LayoutChild)
local function layout_child_from_node(node)
	--: is(node, Node)
	--: returns(elements.LayoutChild)
	return node
end

-- UI ------------------------------------------------------------------------------

-- The rounded corners of an element that clip its content. enclosing_clip: the next rounded corners around it.
--: RoundedClip = { x = Number, y = Number, width = Number, height = Number, corner_radius_px = Number, enclosing_clip = Optional(RoundedClip) }
-- A display list after clipping. x, y: the position of the clip shape, relative to the display list.
--: ClippedDrawing = { unclipped_list = display_lists.DisplayList, x = Number, y = Number, width = Number, height = Number, corner_radius_px = Number, clipped_list = display_lists.DisplayList }
--: PlacedDisplayList = { x = Number, y = Number, display_list = display_lists.DisplayList, clip_left_px = Number, clip_top_px = Number, clip_right_px = Number, clip_bottom_px = Number }

local UI = {}
UI.__index = UI

function M.new(options)
	--: is(options, ElementTreeOptions)
	--: returns(UI)
	local ui_state = options.ui_state
	local focus = ui_state:get_focus()
	local guests = {} --: is(guests, Map(String, elements.NestedUiContext))
	local tree_state = { nested_ui_contexts_by_path = guests, should_focus_first_element = options.should_focus_first_element == true, is_root_or_page_rebuilt = false, resize_count = 0, picture_count = 0, overlays = {}, opened_modal_overlay = nil, user_preferences = options.user_preferences, ui_state = ui_state, parts_to_rebuild = {}, views_to_fill = {}, nodes_by_path = {}, damage_rects = {}, damage_rect_count = 0, is_redraw_needed = true,
		scale = options.scale, focused_path = focus and focus.path, is_focused_by_keyboard = focus ~= nil and focus.is_focused_by_keyboard, is_window_active = true, hovered_path = nil, pressed_path = nil, previous_focus_by_path = {},
		errors = {}, nodes_with_same_path = {}, requested_focus_path = nil, path_to_scroll_into_view = nil, node_count = 0, long_text_nodes = {}, create_layout_child = layout_child_from_node, interaction_state = ui_state:get_interaction_state() }
	--: is(tree_state, TreeState)
	tree_state.interaction_state:set_width(options.width)
	local root = reuse_or_create_node(tree_state, nil, nil, "", elements.create_part("", options.create_root_element))
	return setmetatable({ tree_state = tree_state, root = root, width = options.width, height = options.height }, UI)
end

-- Must be called when the UI isn't used anymore. Otherwise everything that its parts have read keeps notifying them, and keeps them in
-- memory.
function UI:close()
	--: returns()
	remove_node(self.root)
end

function UI:resize(width, height, scale)
	--: is(width, Number); is(height, Number)
	--: is(scale, Number)
	--: returns()
	local tree_state = self.tree_state
	-- If the size is the same, nothing is measured again, so the views inside don't notice.
	if width ~= self.width or height ~= self.height then tree_state.resize_count = tree_state.resize_count + 1 end
	local by_w = width - self.width
	self.width, self.height, tree_state.scale, tree_state.is_redraw_needed = width, height, scale, true
	-- Content beside the page keeps its width until the next layout.
	tree_state.interaction_state:set_width(tree_state.interaction_state.width + by_w)
	tree_state.damage_rects = { { 0, 0, ceil(width * scale), ceil(height * scale) } }
end

-- Returns the messages of the errors since the last call: a part that failed and still shows its previous content, or two elements with the
-- same name.
function UI:take_errors()
	--: returns(List(String))
	local errors, empty_errors = self.tree_state.errors, {}
	--: is(empty_errors, List(String))
	self.tree_state.errors = empty_errors
	return errors
end

-- Returns whether an element clips everything that is drawn inside of it.
local function clips_its_content(element)
	--: is(element, elements.Element)
	--: returns(Boolean)
	if element.discriminator == "text" then return element.editor ~= nil or element.is_single_line == true end
	return element.discriminator == "view" or element.discriminator == "group" and element.clip_border ~= nil
end

-- Sets whether the window has the keyboard focus.
function UI:set_active(is_active)
	--: is(is_active, Boolean)
	--: returns()
	self.tree_state.is_window_active = is_active
	invalidate_control_state(self.tree_state, self.tree_state.focused_path)
end

-- Returns the paths of an element and all elements around it, up to an overlay.
local function list_enclosing_paths(tree_state, path)
	--: is(tree_state, TreeState)
	--: is(path, Optional(String))
	--: returns(interaction_states.PathSet)
	local names, node = {}, path and tree_state.nodes_by_path[path]
	--: is(names, interaction_states.PathSet)
	while node do
		names[node.name] = true
		if get_overlay_placement(node.element) then break end
		node = node.parent
	end
	return names
end

-- Returns those of the paths that are inside the part at this path, relative to it.
local function set_of_paths_inside(names, part_path)
	--: is(names, interaction_states.PathSet)
	--: is(part_path, String)
	--: returns(interaction_states.PathSet)
	local relative_paths = {} --: is(relative_paths, interaction_states.PathSet)
	for name in pairs(names) do if text_operations.starts_with(name, part_path .. "/") then relative_paths[name:sub(#part_path + 1)] = true end end
	return relative_paths
end

-- Sets the hovered and the pressed control. innermost_hovered_path, innermost_pressed_path: the innermost elements there, which don't have
-- to react to the pointer.
function UI:set_pointer_state(hovered_path, pressed_path, innermost_hovered_path, innermost_pressed_path)
	--: is(hovered_path, Optional(String))
	--: is(pressed_path, Optional(String))
	--: is(innermost_hovered_path, Optional(String))
	--: is(innermost_pressed_path, Optional(String))
	--: returns()
	local tree_state = self.tree_state
	local names_over, names_held = list_enclosing_paths(tree_state, innermost_hovered_path), list_enclosing_paths(tree_state, innermost_pressed_path)
	tree_state.interaction_state:set_hovered_and_pressed(names_over, names_held)
	for part_path, context in pairs(tree_state.nested_ui_contexts_by_path) do context.interaction_state:set_hovered_and_pressed(set_of_paths_inside(names_over, part_path), set_of_paths_inside(names_held, part_path)) end
	if tree_state.hovered_path ~= hovered_path then
		invalidate_control_state(tree_state, tree_state.hovered_path)
		invalidate_control_state(tree_state, hovered_path)
		tree_state.hovered_path = hovered_path
	end
	if tree_state.pressed_path ~= pressed_path then
		invalidate_control_state(tree_state, tree_state.pressed_path)
		invalidate_control_state(tree_state, pressed_path)
		tree_state.pressed_path = pressed_path
	end
end

-- Returns the path of the nearest element that can have the focus, which can be the element at path itself.
local function find_focusable_ancestor(tree_state, path)
	--: is(tree_state, TreeState)
	--: is(path, String)
	--: returns(Optional(String))
	local parent_path = path:match("^(.*)/[^/]*$")
	while parent_path do
		local node = tree_state.nodes_by_path[parent_path]
		local control = node and node.element.control
		if control and control.is_focusable and not control.is_disabled then return parent_path end
		parent_path = parent_path:match("^(.*)/[^/]*$")
	end
	return nil
end

-- Updates which element has the focus in ui.interaction_state.
local function update_interaction_focus(tree_state)
	--: is(tree_state, TreeState)
	--: returns()
	local node = tree_state.focused_path and tree_state.nodes_by_path[tree_state.focused_path]
	local control = node and node.element.control
	local name = node and node.name
	if name and node and node.view_state and control and control.active_item_key then name = name .. "/" .. path_component_from_key(control.active_item_key) end
	tree_state.interaction_state:set_focused_path(name, tree_state.is_focused_by_keyboard)
	for part_path, context in pairs(tree_state.nested_ui_contexts_by_path) do
		context.interaction_state:set_focused_path(name and text_operations.starts_with(name, part_path .. "/") and name:sub(#part_path + 1) or nil, tree_state.is_focused_by_keyboard)
	end
end

-- Views keep the focused item in place, so the view that had the focus has to choose another item.
local function refill_views_around(tree_state, path)
	--: is(tree_state, TreeState)
	--: is(path, String)
	--: returns()
	for position in path:gmatch("()/") do
		local ancestor = tree_state.nodes_by_path[path:sub(1, position - 1)]
		if ancestor and ancestor.view_state then request_fill(ancestor) end
	end
end

-- Moves the focus. path: nil removes it. is_by_keyboard: whether the element shows that it has the focus, and is scrolled into view.
function UI:set_focus(path, is_by_keyboard)
	--: is(path, Optional(String))
	--: is(is_by_keyboard, Boolean)
	--: returns()
	local tree_state = self.tree_state
	local previous_focused_path = tree_state.focused_path
	if path == previous_focused_path and tree_state.is_focused_by_keyboard == is_by_keyboard then return end
	tree_state.is_focused_by_keyboard = is_by_keyboard
	tree_state.ui_state:set_focus(path, is_by_keyboard)
	if path == previous_focused_path then return invalidate_control_state(tree_state, path) end
	local previous_node, node = previous_focused_path and tree_state.nodes_by_path[previous_focused_path], path and tree_state.nodes_by_path[path]
	tree_state.focused_path = path
	if is_by_keyboard then tree_state.path_to_scroll_into_view = path end
	invalidate_control_state(tree_state, previous_focused_path)
	invalidate_control_state(tree_state, path)
	if previous_focused_path then
		tree_state.previous_focus_by_path[previous_focused_path] = nil
		refill_views_around(tree_state, previous_focused_path)
	end
	if path and previous_focused_path then tree_state.previous_focus_by_path[path] = previous_focused_path end
	local lost = previous_node and previous_node.element.control and previous_node.element.control.on_focus_change
	local focus_lost = { is_focused = false, is_by_keyboard = is_by_keyboard } --: is(focus_lost, controls.FocusChange)
	if lost then lost(focus_lost) end
	local on_focus_change = node and node.element.control and node.element.control.on_focus_change
	local focus_received = { is_focused = true, is_by_keyboard = is_by_keyboard } --: is(focus_received, controls.FocusChange)
	if on_focus_change then on_focus_change(focus_received) end
end

local function report_duplicate_names(tree_state)
	--: is(tree_state, TreeState)
	--: returns()
	if #tree_state.nodes_with_same_path == 0 then return end
	local twins = tree_state.nodes_with_same_path
	tree_state.nodes_with_same_path = {}
	for _, twin in ipairs(twins) do
		if twin.older_node.parent and twin.newer_node.parent then
			tree_state.errors[#tree_state.errors + 1] = "two elements are called " .. twin.older_node.path
		end
	end
end

-- Scrolls the views around a node as little as possible to make the part of the node from y with the height h visible.
local function scroll_ancestors_to_show(node, y, height)
	--: is(node, Node)
	--: is(y, Number)
	--: is(height, Number)
	--: returns()
	while true do
		local parent = node.parent
		if not parent then return end
		local view_state = parent.view_state
		if view_state and node.y == -huge then scroll_item_into_view(parent, node.key) end
		if node.y == -huge or node.y == huge or get_overlay_placement(node.element) then return end
		y = y + node.y
		if view_state then
			local scroll_distance = 0
			if y + height > parent.height then scroll_distance = parent.height - y - height end
			if y + scroll_distance < 0 then scroll_distance = -y end
			-- After a jump to a distant part, center it, so that its surroundings are visible too.
			if abs(scroll_distance) > parent.height / 2 and height < parent.height then scroll_distance = (parent.height - height) / 2 - y end
			if scroll_distance ~= 0 then
				set_scroll_anchor(parent, view_state, view_state.scroll_anchor.item_key, view_state.scroll_anchor.item_index, view_state.scroll_anchor.item_offset_px + scroll_distance)
				y = y + scroll_distance
			end
		end
		node = parent
	end
end

-- Scrolls the views around a node that is laid out, so that the node is at their top, or as close to it as the end of their content allows.
local function scroll_ancestors_to_node_top(node)
	--: is(node, Optional(Node))
	--: returns()
	local y = 0
	while node do
		local parent = node.parent
		if not parent or node.y == -huge or node.y == huge or get_overlay_placement(node.element) then return end
		local view_state = parent.view_state
		if view_state then set_scroll_anchor(parent, view_state, view_state.scroll_anchor.item_key, view_state.scroll_anchor.item_index, view_state.scroll_anchor.item_offset_px - y - node.y) end
		y = y + node.y
		node = parent
	end
end

-- Returns the width of the widest line that is laid out, and the space for the lines.
local function measure_visible_line_width(node, text_editor)
	--: is(node, Node); is(text_editor, text_editors.TextEditor)
	--: returns(Number, Number)
	local text_view_state, widest = get_text_view_state(node), 0 --: is(widest, Number)
	for _, line in ipairs(text_editor.layout.lines) do widest = max(widest, line.x + line.width) end
	return widest + CARET_WIDTH_PX, max(1, node.width - ((text_view_state.horizontal_scroll_position or 0) - text_view_state.hidden_start_width))
end

-- Scrolls a text without line wrapping sideways. The width is only known for the lines that are laid out. Returns whether the text moved.
local function scroll_text_sideways(node, text_editor, scroll_position)
	--: is(node, Node); is(text_editor, text_editors.TextEditor); is(scroll_position, Number)
	--: returns(Boolean)
	local text_view_state = get_text_view_state(node)
	local previous_horizontal_scroll_position = text_view_state.horizontal_scroll_position
	if not previous_horizontal_scroll_position then return false end
	local gutter, width, visible_width = previous_horizontal_scroll_position - text_view_state.hidden_start_width, measure_visible_line_width(node, text_editor)
	scroll_position = max(0, min(scroll_position, width - visible_width))
	if scroll_position == previous_horizontal_scroll_position then return false end
	text_view_state.horizontal_scroll_position, text_view_state.hidden_start_width, node.display_list = scroll_position, scroll_position - gutter, nil
	node.tree_state.is_redraw_needed = true
	return true
end
-- Applies the position that the horizontal scroll bar requests, and tells the scroll bar which part is visible.
local function sync_horizontal_scroll_bar(node, text_editor)
	--: is(node, Node); is(text_editor, text_editors.TextEditor)
	--: returns()
	local bar = node.element.discriminator == "text" and node.element.horizontal_scroll_bar
	if not bar then return end
	local width, visible_width = measure_visible_line_width(node, text_editor)
	local wanted, across = bar.requested_visible_start, get_text_view_state(node).horizontal_scroll_position
	bar.requested_visible_start = nil
	if not across then return bar:set_visible_range(node.path, 0, 1) end
	-- Wider lines may not exist anymore.
	width = max(width, across + visible_width)
	if wanted then
		scroll_text_sideways(node, text_editor, wanted * width)
		across = get_text_view_state(node).horizontal_scroll_position or 0
	end
	bar:set_visible_range(node.path, across / width, (across + visible_width) / width)
end

-- Scrolls sideways so that the caret is visible with some letters beside it.
local function scroll_caret_into_view_sideways(node, text_editor)
	--: is(node, Node); is(text_editor, text_editors.TextEditor)
	--: returns()
	local text_view_state, x = get_text_view_state(node), (text_editor:get_caret_rectangle())
	local across = text_view_state.horizontal_scroll_position
	if not across or not x then return end
	local visible_width = node.width - (across - text_view_state.hidden_start_width) - CARET_WIDTH_PX
	local margin = min(visible_width / 4, 4 * (text_editor.virtualized_layout and text_editor.virtualized_layout.average_letter_width or 0))
	scroll_text_sideways(node, text_editor, max(x + margin - visible_width, min(across, max(0, x - margin))))
end

local function get_caret_revision(element)
	--: is(element, elements.Element)
	--: returns(Optional(Number))
	if element.discriminator == "text" then return element.editor_revision end
	return nil
end

-- Returns whether a node is higher than the view around it and partly visible. Scrolling to its start wouldn't make it fully visible.
local function is_partly_visible_in_lower_view(node)
	--: is(node, Node)
	--: returns(Boolean)
	local y, height, descendant = 0, node.height, node
	while true do
		local ancestor = descendant.parent
		if not ancestor or descendant.y == -huge or descendant.y == huge or get_overlay_placement(descendant.element) then return false end
		y = y + descendant.y
		if ancestor.view_state then return height > ancestor.height and y < ancestor.height and y + height > 0 end
		descendant = ancestor
	end
end

-- Scrolls to the caret after it has moved, and to an element that got the focus from the keyboard.
local function scroll_focus_into_view(tree_state)
	--: is(tree_state, TreeState)
	--: returns()
	local node = tree_state.focused_path and tree_state.nodes_by_path[tree_state.focused_path]
	local wanted = tree_state.path_to_scroll_into_view
	tree_state.path_to_scroll_into_view = nil
	for long_text_node in pairs(tree_state.long_text_nodes) do
		local text_editor = tree_state.nodes_by_path[long_text_node.path] == long_text_node and long_text_node.parent and get_multiline_editor(long_text_node.element)
		if text_editor and text_editor.should_scroll_to_caret then
			text_editor.should_scroll_to_caret = false
			local _, y, height = text_editor:get_caret_rectangle()
			-- Include some of the surroundings.
			if y and height then
				scroll_ancestors_to_show(long_text_node, y - 3 * height, 7 * height)
				scroll_caret_into_view_sideways(long_text_node, text_editor)
			end
		end
	end
	if not node then return end
	local multiline_editor = get_multiline_editor(node.element)
	if multiline_editor then
		local stamp, text_view_state = get_caret_revision(node.element), get_text_view_state(node)
		local moved = text_view_state.shown_caret_revision and text_view_state.shown_caret_revision ~= stamp
		text_view_state.shown_caret_revision = stamp
		if not moved and wanted ~= node.path then return end
		local _, y, height = multiline_editor:get_caret_rectangle()
		if y and height then
			scroll_ancestors_to_show(node, y, height)
			if multiline_editor.edited_text.multiline then scroll_caret_into_view_sideways(node, multiline_editor) end
		end
	elseif wanted == node.path and not is_partly_visible_in_lower_view(node) then
		scroll_ancestors_to_show(node, 0, node.height)
	end
end

-- Returns the top and bottom of the visible part of a node, or nil if it isn't visible.
local function get_visible_vertical_range(node)
	--: is(node, Node)
	--: returns(Optional(Number), Optional(Number))
	local top, bottom, offset_y, ancestor = 0, node.height, 0, node
	while not get_overlay_placement(ancestor.element) do
		local parent = ancestor.parent
		if not parent then break end
		if ancestor.y == -huge or ancestor.y == huge then return nil, nil end
		offset_y = offset_y + ancestor.y
		local parent_height, is_root = parent.height, parent.parent == nil
		if is_root or clips_its_content(parent.element) then top, bottom = max(top, -offset_y), min(bottom, parent_height - offset_y) end
		ancestor = parent
	end
	if bottom <= top then return nil, nil end
	return top, bottom
end

-- Lays out the visible parts of long texts. This can change their height, and so which part is visible. Returns whether it did.
local function layout_visible_long_texts(tree_state)
	--: is(tree_state, TreeState)
	--: returns(Boolean)
	local is_other, longs = false, {} --: is(longs, List(Node))
	-- Scrolling in the loop can add more nodes.
	for node in pairs(tree_state.long_text_nodes) do longs[#longs + 1] = node end
	for _, node in ipairs(longs) do
		local text_editor = tree_state.nodes_by_path[node.path] == node and node.parent and get_long_text_editor(node.element)
		local top, bottom = get_visible_vertical_range(node)
		if not text_editor then tree_state.long_text_nodes[node] = nil
		elseif top and bottom then
			local previous_height = text_editor:get_height()
			local height_change_above = text_editor:set_visible_range(top, bottom)
			sync_horizontal_scroll_bar(node, text_editor)
			local item, view = node, node.parent
			while view and not view.view_state and not get_overlay_placement(view.element) do item, view = view, view.parent end
			local view_state = view and view.view_state
			if height_change_above == 0 and text_editor:get_height() == previous_height then
				if view_state then view_state.stays_at_end = false end
			else
				is_other, node.display_list = true, nil
				invalidate_size(node)
				-- If the view keeps a different item in place, this item's position doesn't need a correction.
				if view and view_state and view_state.stays_at_end then
					set_scroll_anchor(view, view_state, view_state.scroll_anchor.item_key, view_state.scroll_anchor.item_index, -huge)
					view_state.stays_at_end = true
				elseif view and view_state and height_change_above ~= 0 and (view_state.scroll_anchor.item_key == item.key or view_state.item_count == 1) then
					set_scroll_anchor(view, view_state, view_state.scroll_anchor.item_key, view_state.scroll_anchor.item_index, view_state.scroll_anchor.item_offset_px - height_change_above)
				end
			end
		end
	end
	return is_other
end

-- Returns the box of a node in the UI, even if it hasn't been drawn there yet, or nil if it isn't visible.
local function compute_node_box(node)
	--: is(node, Node)
	--: returns(Optional(controls.Box))
	local x, y, ancestor = 0, 0, node
	--: is(ancestor, Optional(Node))
	while ancestor do
		if ancestor.y == -huge then return nil end
		x, y = x + ancestor.x, y + ancestor.y
		ancestor = not get_overlay_placement(ancestor.element) and ancestor.parent or nil
	end
	return { x = x, y = y, width = node.width, height = node.height }
end
M.compute_node_box = compute_node_box

local function place_overlays(self)
	--: is(self, UI)
	--: returns()
	local tree_state = self.tree_state
	for _, top in ipairs(tree_state.overlays) do
		local placement, owner = get_overlay_placement(top.element), top.parent
		while owner and not owner.element.control and owner.parent do owner = owner.parent end
		local box, x, y, width, height = owner and compute_node_box(owner), top.x, top.y, top.width, top.height
		if box and placement then
			local available_space = { width = self.width, height = self.height, is_right_to_left = tree_state.user_preferences.is_right_to_left }
			--: is(available_space, elements.AvailableSpace)
			placement.measure_and_place(tree_state.create_layout_child(top), box, available_space)
		else top.y = -huge end
		if x ~= top.x or y ~= top.y or width ~= top.width or height ~= top.height then tree_state.is_redraw_needed = true end
	end
end

-- Adds the paths of the elements in a node where Tab stops, in the order of the description, except for those in overlays. Always adds the
-- path `focus`.
local function collect_tab_stops(node, tab_stops, focus)
	--: is(node, Node)
	--: is(tab_stops, List(String))
	--: is(focus, Optional(String))
	--: returns()
	local control = node.element.control
	if control and control.is_focusable and (not control.is_disabled or node.path == focus) then tab_stops[#tab_stops + 1] = node.path end
	for _, child in ipairs(node.children) do
		if not get_overlay_placement(child.element) then collect_tab_stops(child, tab_stops, focus) end
	end
end

local function blocks_outside_input(top)
	--: is(top, Node)
	--: returns(Boolean)
	local placement, control = get_overlay_placement(top.element), top.element.control
	return placement ~= nil and placement.on_outside_press ~= nil or control ~= nil and control.is_modal == true
end

-- Returns the newest overlay that blocks the input for everything outside of it.
function UI:find_blocking_overlay()
	--: returns(Optional(Node))
	local overlays = self.tree_state.overlays
	for i = #overlays, 1, -1 do
		local top = overlays[i]
		if top and top.y ~= -huge and blocks_outside_input(top) then return top end
	end
	return nil
end

-- Returns whether the user can currently interact with a node.
function UI:is_node_reachable(node)
	--: is(node, Node)
	--: returns(Boolean)
	local top = self:find_blocking_overlay()
	return not top or is_node_inside(node, top)
end

-- Returns the first focusable element of the group with `has_initial_focus`, or else of the whole UI.
local function find_initial_focus(root)
	--: is(root, Node)
	--: returns(Optional(String))
	local function beginner(node)
		--: is(node, Node)
		--: returns(Optional(Node))
		if node.element.discriminator == "group" and node.element.has_initial_focus then return node end
		for _, child in ipairs(node.children) do
			local initial_focus_node = beginner(child)
			if initial_focus_node then return initial_focus_node end
		end
		return nil
	end
	local tab_stops, initial_focus_node = {}, beginner(root)
	--: is(tab_stops, List(String))
	if initial_focus_node then collect_tab_stops(initial_focus_node, tab_stops, nil) end
	if not tab_stops[1] then collect_tab_stops(root, tab_stops, nil) end
	return tab_stops[1]
end

-- Parts can invalidate other parts while they are created, so updates are repeated, but only this many times.
local MAX_UPDATE_ROUND_COUNT = 10

-- Processes the item queries (ui.item_queries) that were made while an event was handled. Must be called by code that handles events.
function UI:process_item_queries()
	--: returns()
	self.tree_state.ui_state:get_item_query_queue():process_queries()
	for _, guest in pairs(self.tree_state.nested_ui_contexts_by_path) do guest.item_query_queue:process_queries() end
end

-- Runs the due timers of this UI and its nested UIs. Returns when the next one is due, as TimerQueue:run_due_timers does.
function UI:run_due_timers(now_ms)
	--: is(now_ms, Number)
	--: returns(Optional(Number))
	local next_due_ms, contexts = self.tree_state.ui_state:get_timer_queue():run_due_timers(now_ms), {} --: is(contexts, List(elements.NestedUiContext))
	for _, guest in pairs(self.tree_state.nested_ui_contexts_by_path) do contexts[#contexts + 1] = guest end
	for _, guest in ipairs(contexts) do
		local next_ms = guest.timer_queue:run_due_timers(now_ms)
		if next_ms and (not next_due_ms or next_ms < next_due_ms) then next_due_ms = next_ms end
	end
	return next_due_ms
end

-- Updates what the page and the nested UIs know about their size, and applies the focus requests of nested UIs.
local function update_nested_uis(tree_state)
	--: is(tree_state, TreeState)
	--: returns()
	local page = tree_state.page_path and tree_state.nodes_by_path[tree_state.page_path]
	if page and page.width ~= tree_state.interaction_state.width then tree_state.interaction_state:set_width(page.width) end
	for part_path, context in pairs(tree_state.nested_ui_contexts_by_path) do
		local node, state = tree_state.nodes_by_path[part_path], context.interaction_state
		if node and state.width ~= node.width then state:set_width(node.width) end
		local wants = state.requested_focus_path
		state.requested_focus_path = nil
		-- An empty path stands for the first focusable element of the nested UI.
		if wants == "" then
			local tab_stops = {} --: is(tab_stops, List(String))
			if node then collect_tab_stops(node, tab_stops, nil) end
			local first_tab_stop = tab_stops[1]
			wants = first_tab_stop and first_tab_stop:sub(#part_path + 1) or nil
		end
		if wants and may_request_focus(tree_state, part_path .. wants) then tree_state.requested_focus_path = part_path .. wants end
	end
end

-- Rebuilds and lays out everything that has changed.
function UI:update()
	--: returns()
	local tree_state, root = self.tree_state, self.root
	for _ = 1, MAX_UPDATE_ROUND_COUNT do
		while #tree_state.parts_to_rebuild > 0 do
			local waiting = tree_state.parts_to_rebuild
			tree_state.parts_to_rebuild = {}
			-- Start with the outer parts, because rebuilding a part can remove or rebuild those inside it.
			table.sort(waiting, function(a, b)
				--: is(a, Node)
				--: is(b, Node)
				return #a.path < #b.path
			end)
			for _, node in ipairs(waiting) do
				local reader = node.change_reader
				if reader and reader.is_invalidated and (node.parent or node == root) then rebuild_part(node) end
			end
		end
		root:measure(self.width, self.height)
		place_overlays(self)
		-- Fill the views that the layout above didn't fill.
		local unfilled = tree_state.views_to_fill
		if #unfilled > 0 then tree_state.views_to_fill = {} end
		for _, node in ipairs(unfilled) do
			local view_state = node.view_state
			if view_state and node.parent and node.measured_for_width >= 0 then
				local element = node.element
				local bar = element.discriminator == "view" and element.scroll_bar_state or nil
				local requested_visible_start = bar and bar.requested_visible_start
				if bar then bar.requested_visible_start = nil end
				if requested_visible_start then
					view_state.item_count = element.discriminator == "view" and element.item_source.count_items() or 0
					scroll_view_to_fraction(node, requested_visible_start)
				elseif view_state.needs_fill then fill_view(node) end
				local wanted = view_state.item_key_to_reveal
				view_state.item_key_to_reveal = nil
				if wanted then scroll_item_into_view(node, wanted) end
			end
		end
		update_nested_uis(tree_state)
		local wants, focus = tree_state.requested_focus_path or tree_state.interaction_state.requested_focus_path, tree_state.focused_path
		tree_state.requested_focus_path, tree_state.interaction_state.requested_focus_path = nil, nil
		if wants and tree_state.nodes_by_path[wants] then
			self:set_focus(wants, tree_state.is_focused_by_keyboard)
		elseif focus and not tree_state.nodes_by_path[focus] then
			local back = tree_state.previous_focus_by_path[focus]
			self:set_focus(back and tree_state.nodes_by_path[back] and back or find_focusable_ancestor(tree_state, focus), tree_state.is_focused_by_keyboard)
		end
		if tree_state.should_focus_first_element then
			tree_state.should_focus_first_element = false
			local initial_focus_path = not tree_state.focused_path and find_initial_focus(self.root)
			if initial_focus_path then self:set_focus(initial_focus_path, true) end
		end
		local opened = tree_state.opened_modal_overlay
		tree_state.opened_modal_overlay = nil
		if opened and opened.parent and not is_node_inside(tree_state.focused_path and tree_state.nodes_by_path[tree_state.focused_path], opened) then
			local tab_stops = {}
			--: is(tab_stops, List(String))
			collect_tab_stops(opened, tab_stops, nil)
			if tab_stops[1] then self:set_focus(tab_stops[1], tree_state.is_focused_by_keyboard) end
		end
		scroll_focus_into_view(tree_state)
		local interaction_state = tree_state.interaction_state
		local requested_visible_path = interaction_state.requested_visible_path
		interaction_state.requested_visible_path = nil
		if requested_visible_path and self:scroll_into_view(requested_visible_path) and interaction_state.must_requested_path_be_at_top then scroll_ancestors_to_node_top(tree_state.nodes_by_path[requested_visible_path]) end
		update_interaction_focus(tree_state)
		local is_other = layout_visible_long_texts(tree_state)
		if not is_other and #tree_state.parts_to_rebuild == 0 and #tree_state.views_to_fill == 0 then break end
	end
	tree_state.is_root_or_page_rebuilt = false
	report_duplicate_names(tree_state)
end

-- Drawing -----------------------------------------------------------------------------

-- Returns whether a node is the active item of the focused view.
local function is_active_item(tree_state, owner)
	--: is(tree_state, TreeState)
	--: is(owner, Node)
	--: returns(Boolean)
	local item, view = owner, owner.parent
	while view and not view.view_state and not view.element.control do item, view = view, view.parent end
	local view_control = view and view.view_state and view.element.control
	return view_control and view and tree_state.focused_path == view.path and view_control.active_item_key == item.key or false
end

local function compute_drawing_status(tree_state, owner)
	--: is(tree_state, TreeState)
	--: is(owner, Optional(Node))
	--: returns(elements.DrawingStatus)
	local path = owner and owner.path or "\1"
	local focused = tree_state.focused_path == path or owner ~= nil and is_active_item(tree_state, owner)
	local status = { is_focused = focused, is_focused_by_keyboard = focused and tree_state.is_focused_by_keyboard, is_hovered = tree_state.hovered_path == path, is_pressed = tree_state.pressed_path == path }
	--: is(status, elements.DrawingStatus)
	return status
end

local function draw_caret(display_list, text_element, x, y, height, color)
	--: is(display_list, display_lists.DisplayList); is(text_element, elements.TextElement); is(x, Number); is(y, Number); is(height, Number); is(color, Number)
	--: returns()
	if text_element.text_halo then display_list:fill(x - 1, y - 1, CARET_WIDTH_PX + 2, height + 2, text_element.text_halo.color) end
	display_list:fill(x, y, CARET_WIDTH_PX, height, color)
end
local function draw_drop_position(display_list, node, text_element, text_editor, text_x)
	--: is(display_list, display_lists.DisplayList); is(node, Node); is(text_element, elements.TextElement); is(text_editor, text_editors.TextEditor); is(text_x, Number)
	--: returns()
	local byte_offset = get_text_view_state(node).drop_byte_offset
	if not byte_offset or byte_offset > text_editor.edited_text:length() then return end
	local x, y, height = text_editor:get_laid_out_caret(byte_offset)
	if x and y and height then draw_caret(display_list, text_element, x + text_x, y, height, text_element.caret_color or text_element.color) end
end

-- The layouts of the signs beside whole lines: those for added and removed lines, and the number of folded lines.
local sign_layouts_by_style = weak_map()
--: is(sign_layouts_by_style, Map(text_layouts.TextStyle, Map(String, text_layouts.TextLayout)))
local function get_sign_layout(style, text)
	--: is(style, text_layouts.TextStyle); is(text, String)
	--: returns(text_layouts.TextLayout)
	local layouts_by_text = sign_layouts_by_style[style] or {} --: is(layouts_by_text, Map(String, text_layouts.TextLayout))
	local layout = layouts_by_text[text] or text_layouts.create_layout(text, { fonts = style.fonts, size = style.size })
	layouts_by_text[text] = layout
	sign_layouts_by_style[style] = layouts_by_text
	return layout
end

-- dx: how far to the right of their coordinates the rectangles are drawn.
local function draw_selection(display_list, text_element, rects, dx)
	--: is(display_list, display_lists.DisplayList); is(text_element, elements.TextElement); is(rects, List(text_layouts.LineRectangle)); is(dx, Number)
	--: returns()
	local edge = text_element.selection_outline_color
	-- Draw the whole outline first, so that it doesn't separate the lines of one selection.
	if edge then for _, rect in ipairs(rects) do display_list:fill(rect.x + dx - 1, rect.y - 1, rect.width + 2, rect.height + 2, edge) end end
	for _, rect in ipairs(rects) do display_list:fill(rect.x + dx, rect.y, rect.width, rect.height, text_element.selection_color or text_element.color) end
end

-- Centered in the space beside the text.
local function compute_sign_x(text_element, sign, text_x)
	--: is(text_element, elements.TextElement); is(sign, text_layouts.TextLayout); is(text_x, Number)
	--: returns(Number)
	return text_x - (get_line_number_gap(text_element.style) + sign.width) / 2
end

-- top, ascent: those of the line of text.
local function draw_line_number(display_list, text_element, number, text_x, top, ascent, color)
	--: is(display_list, display_lists.DisplayList); is(text_element, elements.TextElement); is(number, Number); is(text_x, Number); is(top, Number); is(ascent, Number)
	--: is(color, Number)
	--: returns()
	local digits = get_line_number_layout(text_element.style, number)
	local line = digits.lines[1]
	display_list:text(digits, text_x - get_line_number_gap(text_element.style) - digits.width, top + ascent - (line and line.ascent or 0), color, nil, text_element.text_halo)
end

local function draw_removed_row_background(display_list, node, row, text_x, mild)
	--: is(display_list, display_lists.DisplayList); is(node, Node); is(row, text_editors.ComparisonRow); is(text_x, Number); is(mild, code_colors.DiffBackgroundColors)
	--: returns()
	if row.discriminator == "fold" then return end
	local aside = get_text_view_state(node).base_text_column
	display_list:fill(0, row.y, aside and aside.end_x or node.width, row.height, mild.removed)
	for _, rect in ipairs(row.removed_word_rectangles) do display_list:fill(rect.x + (aside and aside.text_x or text_x), row.y + rect.y, rect.width, rect.height, mild.removed_words) end
end

local function draw_removed_row(display_list, node, text_element, row, text_x)
	--: is(display_list, display_lists.DisplayList); is(node, Node); is(text_element, elements.TextElement); is(row, text_editors.ComparisonRow); is(text_x, Number)
	--: returns()
	if row.discriminator == "fold" then
		local label = text_layouts.create_layout(row.line_count == 1 and "1 unchanged line" or ("%d unchanged lines"):format(row.line_count), { fonts = text_element.style.fonts, size = text_element.style.size })
		local color = text_element.line_number_color or text_element.color
		local y, aside = row.y + row.height / 2, get_text_view_state(node).base_text_column
		if aside then text_x = aside.text_x end
		display_list:fill(0, y, max(0, text_x - 4), 1, color)
		display_list:fill(text_x + label.width + 4, y, max(0, node.width - text_x - label.width - 4), 1, color)
		display_list:text(label, text_x, row.y + (row.height - label.height) / 2, color, nil, text_element.text_halo)
		return
	end
	local aside, quiet = get_text_view_state(node).base_text_column, text_element.line_number_color
	if aside then text_x = aside.text_x end
	local minus, layout, wanted = get_sign_layout(text_element.style, "−"), row.removed_text_layout.viewport_layout, text_element.highlight_colors
	local colors = wanted and text_element.editor and text_element.editor:get_removed_line_colors(row, wanted) or {}
	for i = row.first_line_index, row.last_line_index do
		local line = layout.lines[i]
		if line and aside and quiet and line.start_in_paragraph == 0 and not line.paragraph.is_continued then
			draw_line_number(display_list, text_element, row.line_number + row.removed_text_layout:get_line_number(line.start_byte) - 1, text_x, row.y + line.top, line.ascent, quiet)
		end
		if line then
			display_list:text_line(layout, line, line.x + text_x, row.y + line.top, text_element.color, nil, colors[i], text_element.text_halo)
			display_list:text(minus, compute_sign_x(text_element, minus, text_x), row.y + line.top, text_element.color, nil, text_element.text_halo)
		end
	end
end

-- Underlines a problem. The kinds of problems differ not only in color but also in the line: a wave for a mistake, dashes for a doubt, dots
-- for a hint.
local function draw_problem_underline(display_list, kind, x, y, width, color)
	--: is(display_list, display_lists.DisplayList); is(kind, String); is(x, Number); is(y, Number); is(width, Number); is(color, Number)
	--: returns()
	-- Make problems without a width visible, such as one at the end of a line.
	width = max(width, 6)
	local offset_x = 0
	if kind == "mistake" then
		local points = {} --: is(points, List(Number))
		local is_up = false
		while offset_x < width do
			points[#points + 1], points[#points + 2] = x + offset_x, y + (is_up and 0 or 2.5)
			offset_x, is_up = offset_x + 2.5, not is_up
		end
		points[#points + 1], points[#points + 2] = x + width, y + (is_up and 0 or 2.5)
		return display_list:stroke(points, 1.25, color)
	end
	local dash_length, step = 5, 8
	if kind == "hint" then dash_length, step = 2, 5 end
	while offset_x < width do
		display_list:fill(x + offset_x, y, min(dash_length, width - offset_x), 2, color)
		offset_x = offset_x + step
	end
end

-- Draws the signs for folded lines, and for lines that can be folded while the pointer is over the text. text_display_list:
-- receives what is drawn within the lines. display_list: receives the signs beside the lines.
local function draw_fold_signs(display_list, text_display_list, node, text_element, text_editor, first_line, last_line, text_x, gutter)
	--: is(text_display_list, display_lists.DisplayList); is(gutter, Number)
	--: is(display_list, display_lists.DisplayList); is(node, Node); is(text_element, elements.TextElement); is(text_editor, text_editors.TextEditor); is(first_line, Number); is(last_line, Number)
	--: is(text_x, Number)
	--: returns()
	local folding, is_over = text_editor.folding, node.tree_state.hovered_path == node.path
	if not folding or not is_over and #folding.folds == 0 then return end
	local quiet = text_element.line_number_color or text_element.color
	local top, height = text_editor:get_hovered_foldable_area(first_line, last_line)
	if is_over and top and height then text_display_list:fill(text_x, top, node.width - text_x, height, text_element.color % 0x1000000 + 0x18000000) end
	for _, fold_mark in ipairs(text_editor:list_fold_marks(first_line, last_line)) do
		if fold_mark.is_folded then
			local dots = get_sign_layout(text_element.style, "⋯")
			-- One eighth of the text color, so that it's visible on every background.
			text_display_list:round_rect(fold_mark.x + text_x, fold_mark.y + 1, fold_mark.width, fold_mark.height - 2, 3, text_element.color % 0x1000000 + 0x20000000)
			text_display_list:text(dots, fold_mark.x + text_x + (fold_mark.width - dots.width) / 2, fold_mark.y, text_element.color, nil, text_element.text_halo)
		end
		if fold_mark.is_folded or is_over then
			local sign_layout = get_sign_layout(text_element.style, fold_mark.is_folded and "▸" or "▾")
			display_list:text(sign_layout, compute_sign_x(text_element, sign_layout, gutter), fold_mark.line_top, quiet, nil, text_element.text_halo)
		end
	end
end

-- The marks beside lines that differ from an earlier version. They differ in shape as well as in color: a solid line for added lines, a
-- dashed one for changed lines, and a horizontal one where lines were removed.
local CHANGE_MARK_WIDTH_PX, CHANGE_MARK_DASH_PX, CHANGE_MARK_GAP_PX = 3, 5, 3
local function draw_change_marks(display_list, text_element, text_editor, first_line, last_line, gutter)
	--: is(display_list, display_lists.DisplayList); is(text_element, elements.TextElement); is(text_editor, text_editors.TextEditor); is(first_line, Number); is(last_line, Number); is(gutter, Number)
	--: returns()
	local by_kind = code_colors.get_change_mark_colors(text_element.color)
	-- Between the line numbers and the signs for folding. Without line numbers, in the space beside the text.
	local x = gutter > 0 and gutter - get_line_number_gap(text_element.style) + 1 or -2 * CHANGE_MARK_WIDTH_PX
	for _, change_mark in ipairs(text_editor:list_change_marks(first_line, last_line)) do
		if change_mark.change_category == "removed" then display_list:fill(x, max(0, change_mark.y - 1), 3 * CHANGE_MARK_WIDTH_PX, 2, by_kind.removed)
		elseif change_mark.change_category == "added" then display_list:fill(x, change_mark.y, CHANGE_MARK_WIDTH_PX, change_mark.height, by_kind.added)
		else
			local offset_y = 0
			while offset_y < change_mark.height do
				display_list:fill(x, change_mark.y + offset_y, CHANGE_MARK_WIDTH_PX, min(CHANGE_MARK_DASH_PX, change_mark.height - offset_y), by_kind.changed)
				offset_y = offset_y + CHANGE_MARK_DASH_PX + CHANGE_MARK_GAP_PX
			end
		end
	end
end

-- Returns the color for signs that represent characters of the text, such as spaces.
local function set_sign_opacity(color)
	--: is(color, Number)
	--: returns(Number)
	return color % 0x1000000 + 0x70000000
end

-- How far the background of a token extends beyond its letters on each side, inside the space beside it, and its corner radius.
local TOKEN_MARGIN_PX, TOKEN_CORNER_RADIUS_PX = 1, 4

local function draw_token_backgrounds(display_list, text_element, text_editor, first_line, last_line, text_x)
	--: is(display_list, display_lists.DisplayList); is(text_element, elements.TextElement); is(text_editor, text_editors.TextEditor); is(first_line, Number); is(last_line, Number); is(text_x, Number)
	--: returns()
	if not text_editor.token_provider then return end
	local fill, line = code_colors.get_token_colors(text_element.color)
	local token_rects, name_rects = text_editor:list_token_rectangles(first_line, last_line)
	for _, rect in ipairs(token_rects) do display_list:round_rect(rect.x + text_x - TOKEN_MARGIN_PX, rect.y + 1, rect.width + 2 * TOKEN_MARGIN_PX, rect.height - 2, TOKEN_CORNER_RADIUS_PX, fill, 1, line) end
	for _, rect in ipairs(name_rects) do display_list:round_rect(rect.x + text_x - TOKEN_MARGIN_PX, rect.y + 1, rect.width + TOKEN_MARGIN_PX, rect.height - 2, TOKEN_CORNER_RADIUS_PX, fill) end
end

-- Draws the lines of a text from top to bottom. Texts can have any length, so it only draws the part that the node's text_view_state
-- contains.
local function draw_visible_lines(display_list, node, text_element, text_editor)
	--: is(display_list, display_lists.DisplayList)
	--: is(node, Node)
	--: is(text_element, elements.TextElement)
	--: is(text_editor, text_editors.TextEditor)
	--: returns()
	local layout, text_view_state = text_editor.layout, get_text_view_state(node)
	local visible_lines = text_editor:get_visible_content(max(0, text_view_state.first_drawn_y), max(0, text_view_state.last_drawn_y))
	local text_x = -text_view_state.hidden_start_width
	-- Where the text starts if it isn't scrolled sideways. If it's scrolled, the lines are clipped there.
	local gutter, gutter_display_list = text_x + (text_view_state.horizontal_scroll_position or 0), display_list
	if text_view_state.horizontal_scroll_position then display_list = display_lists.new() end
	local display_options = text_element.display_options
	local changes, aside = visible_lines.displayed_changes, text_view_state.base_text_column
	local changed_text_x = aside and aside.changed_text_x or 0
	if changes then
		local mild = code_colors.get_diff_background_colors(text_element.color)
		for _, rect in ipairs(changes.added_line_ranges) do display_list:fill(changed_text_x, rect.y, node.width - changed_text_x, rect.height, mild.added) end
		for _, rect in ipairs(changes.added_word_rectangles) do display_list:fill(rect.x + text_x, rect.y, rect.width, rect.height, mild.added_words) end
		for _, row in ipairs(changes.comparison_rows) do draw_removed_row_background(display_list, node, row, text_x, mild) end
		draw_selection(display_list, text_element, changes.base_selection_rectangles, aside and aside.text_x or 0)
		for _, row in ipairs(changes.comparison_rows) do draw_removed_row(display_list, node, text_element, row, text_x) end
	end
	draw_token_backgrounds(display_list, text_element, text_editor, visible_lines.first_line_index, visible_lines.last_line_index, text_x)
	if text_editor.search_match_provider then
		local search_match_background_color = code_colors.get_search_match_background_color(text_element.color)
		for _, rect in ipairs(text_editor:list_search_match_rectangles(visible_lines.first_line_index, visible_lines.last_line_index)) do display_list:fill(rect.x + text_x, rect.y, rect.width, rect.height, search_match_background_color) end
	end
	if display_options and display_options.has_selection_match_highlights then
		local selection_match_background_color = code_colors.get_selection_match_background_color(text_element.color)
		for _, rect in ipairs(text_editor:list_repeated_text_rectangles(visible_lines.first_line_index, visible_lines.last_line_index)) do display_list:fill(rect.x + text_x, rect.y, rect.width, rect.height, selection_match_background_color) end
	end
	if display_options and display_options.has_indentation_guides and not aside then
		local faint = code_colors.get_faint_color(text_element.color)
		for _, rect in ipairs(text_editor:list_indentation_guides(visible_lines.first_line_index, visible_lines.last_line_index)) do display_list:fill(floor(rect.x + text_x), rect.y, rect.width, rect.height, faint) end
	end
	draw_selection(display_list, text_element, visible_lines.bracket_rectangles, text_x)
	draw_selection(display_list, text_element, visible_lines.selection_rectangles, text_x)
	local wanted = text_element.highlight_colors
	local colors = wanted and text_editor:get_line_colors(visible_lines.first_line_index, visible_lines.last_line_index, wanted) or nil
	for i = visible_lines.first_line_index, visible_lines.last_line_index do
		local line = layout.lines[i]
		if line then display_list:text_line(layout, line, line.x + text_x, line.top, text_element.color, nil, colors and colors[i], text_element.text_halo) end
		local unchanged_line = changes and changes.unchanged_lines_by_index and changes.unchanged_lines_by_index[i]
		if line and aside and unchanged_line then
			display_list:text_line(layout, line, line.x + aside.text_x, line.top, text_element.color, nil, wanted and text_editor:get_unchanged_line_colors(i, unchanged_line.base_byte_delta, wanted) or nil, text_element.text_halo)
			if text_element.line_number_color and line.start_in_paragraph == 0 and not line.paragraph.is_continued then draw_line_number(display_list, text_element, unchanged_line.base_line_number, aside.text_x, line.top, line.ascent, text_element.line_number_color) end
		end
	end
	if display_options and display_options.has_visible_whitespace then
		local quiet = set_sign_opacity(text_element.color)
		for _, rect in ipairs(text_editor:list_whitespace_marks(visible_lines.first_line_index, visible_lines.last_line_index)) do
			local y = rect.y + rect.height / 2
			if rect.is_tab then
				local end_x = rect.x + text_x + max(4, rect.width - 3)
				display_list:stroke({ rect.x + text_x + 2, y, end_x, y }, 1, quiet)
				display_list:stroke({ end_x - 3, y - 3, end_x, y, end_x - 3, y + 3 }, 1, quiet)
			else display_list:round_rect(rect.x + text_x + rect.width / 2 - 1, y - 1, 2, 2, 1, quiet) end
		end
	end
	for _, rect in ipairs(visible_lines.underline_rectangles) do display_list:fill(rect.x + text_x, rect.y + rect.height - 2, rect.width, 1, text_element.color) end
	for _, rect in ipairs(visible_lines.highlight_rectangles) do display_list:fill(rect.x + text_x, rect.y + rect.height - 3, rect.width, 2, text_element.color) end
	local color = text_element.caret_color
	if color and node.tree_state.is_window_active and node.tree_state.focused_path == node.path then
		for _, caret in ipairs(text_editor:list_caret_rectangles()) do draw_caret(display_list, text_element, caret.x + text_x, caret.y, caret.height, color) end
	end
	draw_drop_position(display_list, node, text_element, text_editor, text_x)
	if changes then
		local plus = get_sign_layout(text_element.style, "+")
		for _, rect in ipairs(changes.added_line_ranges) do display_list:text(plus, compute_sign_x(text_element, plus, text_x), rect.y, text_element.color, nil, text_element.text_halo) end
	end
	draw_fold_signs(gutter_display_list, display_list, node, text_element, text_editor, visible_lines.first_line_index, visible_lines.last_line_index, text_x, gutter)
	if text_editor.marked_comparison then draw_change_marks(gutter_display_list, text_element, text_editor, visible_lines.first_line_index, visible_lines.last_line_index, gutter) end
	if text_editor.problem_provider then
		local by_kind = code_colors.get_problem_colors(text_element.color)
		for _, problem_mark in ipairs(text_editor:list_problem_marks(visible_lines.first_line_index, visible_lines.last_line_index)) do
			for _, rect in ipairs(problem_mark.text_rectangles) do draw_problem_underline(display_list, problem_mark.problem_severity, rect.x + text_x, rect.y + rect.height - 3, rect.width, by_kind[problem_mark.problem_severity] or text_element.color) end
		end
		for _, folded_problem in ipairs(text_editor:list_folded_problems(visible_lines.first_line_index, visible_lines.last_line_index)) do draw_problem_underline(display_list, folded_problem.problem_severity, folded_problem.fold_mark.x + text_x, folded_problem.fold_mark.y + folded_problem.fold_mark.height - 3, folded_problem.fold_mark.width, by_kind[folded_problem.problem_severity] or text_element.color) end
	end
	if gutter_display_list ~= display_list then gutter_display_list:group(display_list, { clip_shape = { x = gutter - CARET_WIDTH_PX, y = max(0, text_view_state.first_drawn_y), width = max(0, node.width - gutter + CARET_WIDTH_PX), height = max(0, text_view_state.last_drawn_y - max(0, text_view_state.first_drawn_y)), corner_radius = 0 } }) end
	local quiet, parts = text_element.line_number_color, text_editor.virtualized_layout
	if not quiet or not parts then return end
	local first_line, caret_line_number = layout.lines[visible_lines.first_line_index], text_element.caret_color and parts:get_line_number(text_editor.edited_text.caret) or 0
	local number = first_line and parts:get_line_number(first_line.start_byte) or 1
	for i = visible_lines.first_line_index, visible_lines.last_line_index do
		local line, previous_line = layout.lines[i], layout.lines[i - 1]
		if line and not line.paragraph.is_continued and (not previous_line or previous_line.paragraph ~= line.paragraph) and line.start_in_paragraph == 0 then
			local is_own = number == caret_line_number and node.tree_state.focused_path == node.path
			draw_line_number(gutter_display_list, text_element, number, gutter, line.top, line.ascent, is_own and text_element.color or quiet)
		end
		local next_line = layout.lines[i + 1]
		if next_line and not next_line.paragraph.is_continued and line and next_line.paragraph ~= line.paragraph then number = next_line.paragraph.hidden_byte_count > 0 and parts:get_line_number(next_line.start_byte) or number + 1 end
	end
end

local function draw_text(display_list, node, text_element)
	--: is(display_list, display_lists.DisplayList)
	--: is(node, Node)
	--: is(text_element, elements.TextElement)
	--: returns()
	local layout, editor = text_layout(node, text_element), text_element.editor
	if not editor then
		local highlighted_ranges, colors = text_element.highlighted_ranges, text_element.highlight_colors
		if highlighted_ranges and colors and #highlighted_ranges > 0 then
			local by_line = text_editors.get_colored_ranges_by_line(layout.lines, 1, #layout.lines, highlighted_ranges, 0, colors)
			for i, line in ipairs(layout.lines) do display_list:text_line(layout, line, line.x, line.top, text_element.color, nil, by_line[i], text_element.text_halo) end
		elseif #layout.lines > 0 then display_list:text(layout, 0, 0, text_element.color, nil, text_element.text_halo) end
		return
	end
	if editor.edited_text.multiline then return draw_visible_lines(display_list, node, text_element, editor) end
	local x, y, height = editor:get_caret_rectangle()
	local visible_width, text_view_state = max(0, node.width - CARET_WIDTH_PX), get_text_view_state(node)
	local slide = text_view_state.hidden_start_width
	if layout.width <= visible_width then
		-- The whole text fits, so align it to the side where reading starts.
		slide = node.tree_state.user_preferences.is_right_to_left and layout.width - visible_width or 0
	else
		slide = max(0, min(slide, layout.width - visible_width))
		if x then slide = max(x - visible_width, min(slide, x)) end
	end
	text_view_state.hidden_start_width = slide
	local visible_lines = editor:get_visible_content(0, huge)
	draw_token_backgrounds(display_list, text_element, editor, visible_lines.first_line_index, visible_lines.last_line_index, -slide)
	draw_selection(display_list, text_element, visible_lines.selection_rectangles, -slide)
	display_list:text(layout, -slide, 0, text_element.color, nil, text_element.text_halo)
	for _, rect in ipairs(visible_lines.underline_rectangles) do display_list:fill(rect.x - slide, rect.y + rect.height - 2, rect.width, 1, text_element.color) end
	for _, rect in ipairs(visible_lines.highlight_rectangles) do display_list:fill(rect.x - slide, rect.y + rect.height - 3, rect.width, 2, text_element.color) end
	if x and y and height and text_element.caret_color and node.tree_state.is_window_active and node.tree_state.focused_path == node.path then
		draw_caret(display_list, text_element, x - slide, y, height, text_element.caret_color)
	end
	draw_drop_position(display_list, node, text_element, editor, -slide)
end

-- Stores where a node is drawn, and marks its old and new area to be drawn again if necessary.
-- display_list: the content of the node. It can extend beyond its box, for example with shadows.
local function update_drawn_position(tree_state, node, x, y, fresh, display_list)
	--: is(tree_state, TreeState)
	--: is(node, Node)
	--: is(x, Number)
	--: is(y, Number)
	--: is(fresh, Boolean)
	--: is(display_list, Optional(display_lists.DisplayList))
	--: returns()
	local drawn_position, width, height = node.drawn_position, node.width, node.height
	if display_list and display_list.x0 < display_list.x1 then
		local x0, y0 = min(0, display_list.x0), min(0, display_list.y0)
		x, y, width, height = x + x0, y + y0, max(width, display_list.x1) - x0, max(height, display_list.y1) - y0
	end
	if drawn_position then
		if not fresh and drawn_position.x == x and drawn_position.y == y and drawn_position.width == width and drawn_position.height == height then return end
		add_damage(tree_state, drawn_position)
		drawn_position.x, drawn_position.y, drawn_position.width, drawn_position.height = x, y, width, height
	else
		drawn_position = { x = x, y = y, width = width, height = height }
		--: is(drawn_position, DrawnPosition)
		node.drawn_position = drawn_position
	end
	add_damage(tree_state, drawn_position)
end

-- Marks an item that exists but isn't visible anymore as hidden.
local function mark_hidden(tree_state, node)
	--: is(tree_state, TreeState)
	--: is(node, Node)
	--: returns()
	if node.drawn_position then
		add_damage(tree_state, node.drawn_position)
		node.drawn_position = nil
	end
	for _, child in ipairs(node.children) do mark_hidden(tree_state, child) end
end

-- A node that is drawn after its siblings.
--: DeferredNode = {
--:   node = Node, owner = Optional(Node), rounded_clip = Optional(RoundedClip), x = Number, y = Number, clip_left_px = Number, clip_top_px = Number, clip_right_px = Number,
--:   clip_bottom_px = Number,
--: }
-- Collects the display lists to draw. nodes_with_effects, nodes_drawn_last: groups with `effects` or `is_drawn_last`.
-- is_one_picture: everything is combined into one picture, so the nodes don't mark areas to be drawn again.
-- rounded_clip: the rounded corners that currently clip.
--: DrawingPass = { placed_lists = List(PlacedDisplayList), nodes_with_effects = List(DeferredNode), nodes_drawn_last = List(DeferredNode), is_one_picture = Boolean, rounded_clip = Optional(RoundedClip) }

local function create_drawing_pass(placed_lists, is_one_picture)
	--: is(placed_lists, List(PlacedDisplayList))
	--: is(is_one_picture, Boolean)
	--: returns(DrawingPass)
	local nodes_with_effects, nodes_drawn_last = {}, {}
	--: is(nodes_with_effects, List(DeferredNode))
	--: is(nodes_drawn_last, List(DeferredNode))
	return { placed_lists = placed_lists, nodes_with_effects = nodes_with_effects, nodes_drawn_last = nodes_drawn_last, is_one_picture = is_one_picture, rounded_clip = nil }
end

-- Returns the display list of a node at x, y, clipped by the rounded corners around it. Most drawings aren't near any.
local function clip_to_rounded_corners(node, content_list, rounded_clip, x, y)
	--: is(node, Node)
	--: is(content_list, display_lists.DisplayList)
	--: is(rounded_clip, Optional(RoundedClip))
	--: is(x, Number)
	--: is(y, Number)
	--: returns(display_lists.DisplayList)
	local display_list, cuts, clip_count = content_list, node.clipped_drawings, 0
	while rounded_clip do
		local left, top, width, height, corner_radius = rounded_clip.x - x, rounded_clip.y - y, rounded_clip.width, rounded_clip.height, min(rounded_clip.corner_radius_px, rounded_clip.width / 2, rounded_clip.height / 2)
		if (display_list.x0 < left + corner_radius or display_list.x1 > left + width - corner_radius) and (display_list.y0 < top + corner_radius or display_list.y1 > top + height - corner_radius) then
			clip_count, cuts = clip_count + 1, cuts or {}
			--: is(cuts, List(ClippedDrawing))
			local clipped_drawing = cuts[clip_count]
			if not clipped_drawing or clipped_drawing.unclipped_list ~= display_list or clipped_drawing.x ~= left or clipped_drawing.y ~= top or clipped_drawing.width ~= width or clipped_drawing.height ~= height or clipped_drawing.corner_radius_px ~= corner_radius then
				local clipped_list = display_lists.new()
				clipped_list:group(display_list, { clip_shape = { x = left, y = top, width = width, height = height, corner_radius = corner_radius } })
				clipped_drawing = { unclipped_list = display_list, x = left, y = top, width = width, height = height, corner_radius_px = corner_radius, clipped_list = clipped_list }
				--: is(clipped_drawing, ClippedDrawing)
				cuts[clip_count] = clipped_drawing
				if node.drawn_position then add_damage(node.tree_state, node.drawn_position) end
			end
			display_list = clipped_drawing.clipped_list
		end
		rounded_clip = rounded_clip.enclosing_clip
	end
	if cuts then
		if #cuts > clip_count and node.drawn_position then add_damage(node.tree_state, node.drawn_position) end
		for i = #cuts, clip_count + 1, -1 do cuts[i] = nil end
	end
	node.clipped_drawings = clip_count > 0 and cuts or nil
	return display_list
end

-- Adds the drawings of a node to drawing_pass.placed_lists, from back to front.
-- owner: the nearest element with a `control`, which can be the node itself.
-- x, y: the origin of the parent, in the UI or in the picture that it's part of. x0 to y1: the visible area, in device pixels.
-- is_deferred_node: true when a deferred node is drawn.
local function collect_drawings(tree_state, drawing_pass, node, owner, x, y, x0, y0, x1, y1, is_deferred_node)
	--: is(tree_state, TreeState)
	--: is(drawing_pass, DrawingPass)
	--: is(node, Node)
	--: is(owner, Optional(Node))
	--: is(x, Number)
	--: is(y, Number)
	--: is(x0, Number)
	--: is(y0, Number)
	--: is(x1, Number)
	--: is(y1, Number)
	--: is(is_deferred_node, Boolean)
	--: returns()
	if node.y == -huge then return mark_hidden(tree_state, node) end
	local element, scale = node.element, tree_state.scale
	if not is_deferred_node and element.discriminator == "group" and (element.effects or element.is_drawn_last) then
		local later = element.is_drawn_last and drawing_pass.nodes_drawn_last or drawing_pass.nodes_with_effects
		later[#later + 1] = { node = node, owner = owner, rounded_clip = drawing_pass.rounded_clip, x = x, y = y, clip_left_px = x0, clip_top_px = y0, clip_right_px = x1, clip_bottom_px = y1 }
		return
	end
	if element.control then owner = node elseif is_merged_with_inner_control(element) then owner = find_outermost_control_element(node) or owner end
	x, y = x + node.x, y + node.y
	node.drawn_x, node.drawn_y = x, y
	local unclipped_x0, unclipped_y0, unclipped_x1, unclipped_y1 = x0, y0, x1, y1
	if clips_its_content(element) then
		local border = element.discriminator == "group" and element.clip_border and element.clip_border.border_width_px or 0
		local left, width, ancestor = x + border, node.width - 2 * border, node.view_state and node.parent

		-- What extends beyond the sides of a view, such as the shadows of its items, is visible up to the edge of the view's parent.
		if ancestor then
			local off = node.x
			while ancestor.element.discriminator == "part" and ancestor.parent do ancestor, off = ancestor.parent, off + ancestor.x end
			left, width = x - off, ancestor.width
		end

		x0, y0 = max(x0, floor(left * scale + 0.5)), max(y0, floor((y + border) * scale + 0.5))
		x1, y1 = min(x1, floor((left + width) * scale + 0.5)), min(y1, floor((y + node.height - border) * scale + 0.5))
	end
	if element.discriminator == "text" or element.discriminator == "drawing" then
		if get_long_text_editor(element) then
			local top, bottom, text_view_state = max(0, y0 / scale - y), min(node.height, y1 / scale - y), get_text_view_state(node)
			if not node.display_list or top < text_view_state.first_drawn_y or bottom > text_view_state.last_drawn_y then
				-- Also draw one visible height above and below, so that not every scroll step draws the text again.
				node.display_list, text_view_state.first_drawn_y, text_view_state.last_drawn_y = nil, top - (bottom - top), 2 * bottom - top
			end
		end
		local visible_box = nil
		--: is(visible_box, Optional(controls.Box))
		local is_parted = element.discriminator == "drawing" and element.needs_visible_box == true
		if is_parted then
			local left, top = max(0, x0 / scale - x), max(0, y0 / scale - y)
			local previous_visible_box = node.visible_box
			visible_box = { x = left, y = top, width = max(0, min(node.width, x1 / scale - x) - left), height = max(0, min(node.height, y1 / scale - y) - top) }
			if not previous_visible_box or previous_visible_box.x ~= visible_box.x or previous_visible_box.y ~= visible_box.y or previous_visible_box.width ~= visible_box.width or previous_visible_box.height ~= visible_box.height or node.visible_box_scale ~= scale then node.display_list = nil end
			node.visible_box, node.visible_box_scale = visible_box, scale
		end
		local display_list = node.display_list
		local fresh = not display_list
		if not display_list then
			display_list = display_lists.new()
			if element.discriminator == "text" then draw_text(display_list, node, element) else
				local status = compute_drawing_status(tree_state, owner)
				if visible_box then status.visible_box, status.pixels_per_unit = visible_box, scale end
				element.draw(display_list, node.width, node.height, element.draw_arguments, status)
			end
			node.display_list = display_list
		end
		if not drawing_pass.is_one_picture then update_drawn_position(tree_state, node, x, y, fresh, display_list) end
		-- The marks beside changed lines are in the space around the text, unless its left edge is clipped by something else.
		local has_marks = element.discriminator == "text" and element.editor ~= nil and element.editor.marked_comparison ~= nil
		if has_marks and x0 == floor(x * scale + 0.5) then x0 = x0 - ceil(2 * CHANGE_MARK_WIDTH_PX * scale) end
		local placed_lists = drawing_pass.placed_lists
		placed_lists[#placed_lists + 1] = { x = x, y = y, display_list = clip_to_rounded_corners(node, display_list, drawing_pass.rounded_clip, x, y), clip_left_px = x0, clip_top_px = y0, clip_right_px = x1, clip_bottom_px = y1 }
	else
		-- The view itself can become visible, and its unchanged content doesn't report that.
		if node.view_state and not drawing_pass.is_one_picture then update_drawn_position(tree_state, node, x, y, false) end
		local clip, corners = element.discriminator == "group" and element.clip_border, drawing_pass.rounded_clip
		local inner_clip = corners
		if clip and clip.corner_radius_px > 0 then
			local new_clip = { x = x + clip.border_width_px, y = y + clip.border_width_px, width = node.width - 2 * clip.border_width_px, height = node.height - 2 * clip.border_width_px, corner_radius_px = clip.corner_radius_px, enclosing_clip = corners }
			--: is(new_clip, RoundedClip)
			inner_clip = new_clip
		end
		for _, child in ipairs(node.children) do
			if child.element.discriminator == "drawing" then drawing_pass.rounded_clip = corners else drawing_pass.rounded_clip = inner_clip end
			if get_overlay_placement(child.element) then
				-- Overlays are drawn at the end.
			elseif clip and child.element.discriminator == "drawing" then collect_drawings(tree_state, drawing_pass, child, owner, x, y, unclipped_x0, unclipped_y0, unclipped_x1, unclipped_y1, false)
			else collect_drawings(tree_state, drawing_pass, child, owner, x, y, x0, y0, x1, y1, false) end
		end
		local framed = node.view_state and node.view_state.selection_frame
		if framed then drawing_pass.placed_lists[#drawing_pass.placed_lists + 1] = { x = x, y = y, display_list = framed.display_list, clip_left_px = x0, clip_top_px = y0, clip_right_px = x1, clip_bottom_px = y1 } end
		drawing_pass.rounded_clip = corners
	end
end

-- Returns the transformation for the rotation and scale of a group, around the center of a box of this size, or nil if it has none.
local function compute_effect_transform(group_effects, width, height)
	--: is(group_effects, elements.GroupEffects)
	--: is(width, Number)
	--: is(height, Number)
	if not group_effects.rotation_radians and not group_effects.scale then return nil end
	return display_lists.create_rotation_scale_affine(width / 2, height / 2, group_effects.rotation_radians or 0, group_effects.scale or 1, group_effects.scale or 1)
end

local function compute_clip_shape(clip_shape, width, height)
	--: is(clip_shape, style_sheets.ClipShape)
	--: is(width, Number)
	--: is(height, Number)
	--: returns(shapes.Shape)
	if clip_shape.discriminator == "round" then return { x = 0, y = 0, width = width, height = height, corner_radius = clip_shape.corner_radius_rem }
	elseif clip_shape.discriminator == "ellipse" then return { x = 0, y = 0, width = width, height = height, corners = { width / 2, height / 2, width / 2, height / 2, width / 2, height / 2, width / 2, height / 2 } } end
	local contour = {}
	--: is(contour, harfbuzz.GlyphContour)
	for i, corner in ipairs(clip_shape.points) do
		local point = { corner[1] * width, corner[2] * height, 1 }
		--: is(point, harfbuzz.OutlinePoint)
		contour[i] = point
	end
	return { path = { contour } }
end

local function are_placed_lists_equal(a, b)
	--: is(a, List(PlacedDisplayList))
	--: is(b, List(PlacedDisplayList))
	--: returns(Boolean)
	if #a ~= #b then return false end
	for i, placed_display_list in ipairs(a) do
		local other_placed_list = b[i]
		if not other_placed_list or placed_display_list.display_list ~= other_placed_list.display_list or placed_display_list.x ~= other_placed_list.x or placed_display_list.y ~= other_placed_list.y or placed_display_list.clip_left_px ~= other_placed_list.clip_left_px or placed_display_list.clip_top_px ~= other_placed_list.clip_top_px or placed_display_list.clip_right_px ~= other_placed_list.clip_right_px
			or placed_display_list.clip_bottom_px ~= other_placed_list.clip_bottom_px then return false end
	end
	return true
end

-- The maximum extent of a picture in each direction, in device pixels.
local MAX_PICTURE_EXTENT_PX = 1e6

local draw_deferred_nodes

-- Draws a node as one picture with positions relative to it, so that it doesn't have to be drawn again when it moves.
local function collect_picture(tree_state, drawing_pass, deferred_node, group_effects)
	--: is(tree_state, TreeState)
	--: is(drawing_pass, DrawingPass)
	--: is(deferred_node, DeferredNode)
	--: is(group_effects, elements.GroupEffects)
	--: returns()
	local node, scale, placed_lists = deferred_node.node, tree_state.scale, {}
	--: is(placed_lists, List(PlacedDisplayList))
	local x, y, width, height = deferred_node.x + node.x, deferred_node.y + node.y, node.width, node.height
	local inner = create_drawing_pass(placed_lists, true)
	collect_drawings(tree_state, inner, node, deferred_node.owner, -node.x, -node.y, -MAX_PICTURE_EXTENT_PX, -MAX_PICTURE_EXTENT_PX, MAX_PICTURE_EXTENT_PX, MAX_PICTURE_EXTENT_PX, true)
	draw_deferred_nodes(tree_state, inner)
	node.drawn_x, node.drawn_y = x, y
	local previous_picture, display_list = node.picture, node.display_list
	local backdrop, root = group_effects.backdrop, node
	while backdrop and root.parent do root = root.parent end
	local fresh = not previous_picture or not display_list or not are_placed_lists_equal(previous_picture.placed_lists, placed_lists) or previous_picture.width ~= width or previous_picture.height ~= height or previous_picture.window_height ~= root.height
	if fresh or not display_list then
		local content_list = display_lists.new()
		if backdrop then
			local backdrop_list, moved_backdrop_list = display_lists.new(), display_lists.new()
			backdrop.draw(backdrop_list, root.width, root.height, backdrop.draw_arguments, compute_drawing_status(tree_state, nil))
			moved_backdrop_list:group(backdrop_list, { translation_x = -x, translation_y = -y })
			content_list:group(moved_backdrop_list, { clip_shape = { x = 0, y = 0, width = width, height = height } })
		end
		for _, placed_list in ipairs(placed_lists) do
			local target_list, is_clipped = content_list, placed_list.clip_left_px > -MAX_PICTURE_EXTENT_PX or placed_list.clip_top_px > -MAX_PICTURE_EXTENT_PX or placed_list.clip_right_px < MAX_PICTURE_EXTENT_PX or placed_list.clip_bottom_px < MAX_PICTURE_EXTENT_PX
			if is_clipped then target_list = display_lists.new() end
			target_list:group(placed_list.display_list, { translation_x = placed_list.x, translation_y = placed_list.y })
			if is_clipped then
				content_list:group(target_list, { clip_shape = { x = placed_list.clip_left_px / scale, y = placed_list.clip_top_px / scale, width = (placed_list.clip_right_px - placed_list.clip_left_px) / scale, height = (placed_list.clip_bottom_px - placed_list.clip_top_px) / scale } })
			end
		end
		display_list = display_lists.new()
		display_list:group(content_list, { transform = compute_effect_transform(group_effects, width, height), opacity = group_effects.opacity, blend_mode = group_effects.blend_mode, clip_shape = group_effects.clip_shape and compute_clip_shape(group_effects.clip_shape, width, height) })
		node.display_list, node.picture = display_list, { placed_lists = placed_lists, width = width, height = height, window_height = root.height }
	end
	if not drawing_pass.is_one_picture then update_drawn_position(tree_state, node, x, y, fresh, display_list) end
	local placed_display_lists = drawing_pass.placed_lists
	placed_display_lists[#placed_display_lists + 1] = { x = x, y = y, display_list = clip_to_rounded_corners(node, display_list, deferred_node.rounded_clip, x, y), clip_left_px = deferred_node.clip_left_px, clip_top_px = deferred_node.clip_top_px, clip_right_px = deferred_node.clip_right_px, clip_bottom_px = deferred_node.clip_bottom_px }
end

function draw_deferred_nodes(tree_state, drawing_pass)
	--: is(tree_state, TreeState)
	--: is(drawing_pass, DrawingPass)
	--: returns()
	for _, deferred_node in ipairs(drawing_pass.nodes_with_effects) do
		local group_effects = get_group_effects(deferred_node.node.element)
		if group_effects then collect_picture(tree_state, drawing_pass, deferred_node, group_effects) end
	end
	for _, deferred_node in ipairs(drawing_pass.nodes_drawn_last) do
		local node_drawing_pass, group_effects = create_drawing_pass(drawing_pass.placed_lists, drawing_pass.is_one_picture), get_group_effects(deferred_node.node.element)
		node_drawing_pass.rounded_clip = deferred_node.rounded_clip
		if group_effects then collect_picture(tree_state, node_drawing_pass, deferred_node, group_effects) else collect_drawings(tree_state, node_drawing_pass, deferred_node.node, deferred_node.owner, deferred_node.x, deferred_node.y, deferred_node.clip_left_px, deferred_node.clip_top_px, deferred_node.clip_right_px, deferred_node.clip_bottom_px, true) end
		draw_deferred_nodes(tree_state, node_drawing_pass)
	end
end

-- Updates the UI. Returns its whole content as one display list, and the areas in device pixels that differ from the previous one. Returns
-- nil and an empty list if nothing has changed.
function UI:create_frame()
	--: returns(Optional(display_lists.DisplayList), List(regions.PixelBounds))
	self:update()
	place_overlays(self)
	local tree_state, rects, placed_lists = self.tree_state, {}, {}
	--: is(rects, List(regions.PixelBounds))
	--: is(placed_lists, List(PlacedDisplayList))
	if not tree_state.is_redraw_needed then return nil, rects end
	local width, height, scale = ceil(self.width * tree_state.scale), ceil(self.height * tree_state.scale), tree_state.scale
	local drawing_pass = create_drawing_pass(placed_lists, false)
	collect_drawings(tree_state, drawing_pass, self.root, nil, 0, 0, 0, 0, width, height, false)
	draw_deferred_nodes(tree_state, drawing_pass)
	for _, top in ipairs(tree_state.overlays) do
		local owner, overlay_drawing_pass = top.parent, create_drawing_pass(placed_lists, false)
		while owner and not owner.element.control do owner = owner.parent end
		collect_drawings(tree_state, overlay_drawing_pass, top, owner, 0, 0, 0, 0, width, height, false)
		draw_deferred_nodes(tree_state, overlay_drawing_pass)
	end
	for _, rect in ipairs(regions.clip_to_size(tree_state.damage_rects, width, height)) do rects[#rects + 1] = rect end
	local frame_list = display_lists.new()
	for _, placed_list in ipairs(placed_lists) do
		local x, y = placed_list.x, placed_list.y
		frame_list:group(placed_list.display_list, { translation_x = x, translation_y = y, clip_rect = { x = placed_list.clip_left_px / scale - x, y = placed_list.clip_top_px / scale - y, width = (placed_list.clip_right_px - placed_list.clip_left_px) / scale, height = (placed_list.clip_bottom_px - placed_list.clip_top_px) / scale } })
	end
	tree_state.damage_rects, tree_state.damage_rect_count, tree_state.is_redraw_needed = {}, 0, false
	return frame_list, rects
end

-- Scrolling -----------------------------------------------------------------------------

-- Scrolls the view at path down by dy and to the right by dx. In a right-to-left UI, positive values of dx scroll to the left. Returns
-- whether it moved.
function UI:scroll_by(path, dy, dx)
	--: is(path, String)
	--: is(dy, Number)
	--: is(dx, Optional(Number))
	--: returns(Boolean)
	local node = self.tree_state.nodes_by_path[path]
	local view_state = node and node.view_state
	if not node or not view_state then return false end
	local key, offset, x = view_state.scroll_anchor.item_key, view_state.scroll_anchor.item_offset_px, view_state.scroll_anchor.horizontal_offset_px
	set_scroll_anchor(node, view_state, key, view_state.scroll_anchor.item_index, offset - dy, x and x - (dx or 0) * (self.tree_state.user_preferences.is_right_to_left and -1 or 1))
	view_state.stays_at_end = dy > 0 and node.element.discriminator == "view" and node.element.single_element ~= nil and view_state.scroll_anchor.item_offset_px > offset - dy + 0.5
	if dx and dx ~= 0 then
		for text_node in pairs(self.tree_state.long_text_nodes) do
			local text_editor = self.tree_state.nodes_by_path[text_node.path] == text_node and is_node_inside(text_node, node) and get_long_text_editor(text_node.element)
			if text_editor and scroll_text_sideways(text_node, text_editor, (get_text_view_state(text_node).horizontal_scroll_position or 0) + dx) then return true end
		end
	end
	return view_state.scroll_anchor.item_key ~= key or view_state.scroll_anchor.item_offset_px ~= offset or view_state.scroll_anchor.horizontal_offset_px ~= x
end

-- Scrolls an element or an item of a view into view. Returns whether it exists.
function UI:scroll_into_view(path)
	--: is(path, String)
	--: returns(Boolean)
	local by_path = self.tree_state.nodes_by_path
	local node = by_path[path]
	if node then
		scroll_ancestors_to_show(node, 0, node.height)
		return true
	end
	local parent_path, key_component = path:match("^(.*)/([^/]*)$")
	local view = parent_path and by_path[parent_path]
	local element = view and view.element
	if not view or not element or not key_component or element.discriminator ~= "view" then return false end
	local key = key_from_path_component(key_component)
	local _, has_index = element.item_source.find_index_of(key)
	if has_index then scroll_item_into_view(view, key) end
	return has_index
end

-- For tests --------------------------------------------------------------------------------

local function are_controls_different(a, b)
	--: is(a, Optional(controls.ControlProperties))
	--: is(b, Optional(controls.ControlProperties))
	--: returns(Boolean)
	if not a or not b then return a ~= b end
	return a.role ~= b.role or a.name ~= b.name or a.value_text ~= b.value_text or a.is_selected ~= b.is_selected or a.checked_state ~= b.checked_state
		or a.is_disabled ~= b.is_disabled or a.active_item_key ~= b.active_item_key or a.scroll_request_id ~= b.scroll_request_id or a.is_focusable ~= b.is_focusable
		or a.is_expanded ~= b.is_expanded or a.popup_role ~= b.popup_role or a.is_modal ~= b.is_modal
end

-- Returns how an element that was just created differs from the current state of a node, or nil if it doesn't.
local function describe_difference(node, element)
	--: is(node, Node)
	--: is(element, elements.Element)
	--: returns(Optional(String))
	local previous_element, path = node.element, node.path
	if previous_element.key ~= element.key then return path .. ": another key" end
	if are_controls_different(previous_element.control, element.control) then return path .. ": what it is" end
	if previous_element.discriminator == "text" and element.discriminator == "text" then
		if previous_element.text ~= element.text or previous_element.color ~= element.color or previous_element.editor_revision ~= element.editor_revision or previous_element.highlight_revision ~= element.highlight_revision or previous_element.highlight_colors ~= element.highlight_colors or previous_element.style ~= element.style or previous_element.editor ~= element.editor then
			return path .. ": the text " .. element.text
		end
	elseif previous_element.discriminator == "drawing" and element.discriminator == "drawing" then
		if previous_element.draw ~= element.draw then return path .. ": its draw function is made in the part, so it is drawn each time" end
		if not are_draw_arguments_equal(previous_element.draw_arguments, element.draw_arguments) or previous_element.width ~= element.width or previous_element.height ~= element.height then return path .. ": the drawing" end
	elseif previous_element.discriminator == "group" and element.discriminator == "group" then
		if previous_element.layout_manager ~= element.layout_manager then return path .. ": its arrangement is made in the part, so it is placed each time" end
		if #previous_element.children ~= #element.children then return path .. ": the children" end
		for i, child in ipairs(element.children) do
			local current_child = node.children[i]
			local difference = current_child and describe_difference(current_child, child)
			if difference then return difference end
		end
	elseif previous_element.discriminator == "view" and element.discriminator == "view" then
		if previous_element.item_source ~= element.item_source or previous_element.create_item_element ~= element.create_item_element or previous_element.scrolling_layout ~= element.scrolling_layout or previous_element.scroll_position ~= element.scroll_position or previous_element.create_placeholder ~= element.create_placeholder
			or previous_element.scroll_bar_state ~= element.scroll_bar_state or previous_element.should_fit_content ~= element.should_fit_content or previous_element.reports_content_height ~= element.reports_content_height then
			return path .. ": what the view shows, or it is made in the part"
		end
		local single_element, current_child = element.single_element, node.children[1]
		if single_element and current_child then return describe_difference(current_child, single_element) end
	elseif previous_element.discriminator == "part" and element.discriminator == "part" then
		if previous_element.argument ~= element.argument or previous_element.create_element ~= element.create_element then return path .. ": the part" end
	else
		return path .. ": " .. previous_element.discriminator .. " is now " .. element.discriminator
	end
	return nil
end

local function describe_view_difference(node, view_element)
	--: is(node, Node)
	--: is(view_element, elements.ViewElement)
	--: returns(Optional(String))
	local view_state = node.view_state
	if not view_state then return nil end
	if view_element.item_source.count_items() ~= view_state.item_count then return node.path .. ": how many there are" end
	for i, child in ipairs(node.children) do
		if (view_element.item_source.find_key_at(view_state.first_index + i - 1) or PLACEHOLDER_KEY_PREFIX .. view_state.first_index + i - 1) ~= child.key then return node.path .. ": the order" end
	end
	return nil
end

-- Returns descriptions of everything that a part or a view should show but doesn't, because something was read or written without reporting
-- it (object_store.change_tracking). Creates the whole content again, so it's for tests. ui.test_window calls it after each update.
function UI:list_missed_changes()
	--: returns(List(String))
	local missed_changes = {}
	--: is(missed_changes, List(String))
	for _, node in pairs(self.tree_state.nodes_by_path) do
		local element, child = node.element, node.children[1]
		local has_succeeded, error_message = pcall(function()
			return change_tracking.run_untracked(function()
				if element.discriminator == "part" and child then return describe_difference(child, element.create_element(element.argument)) or "" end
				if element.discriminator == "view" then return describe_view_difference(node, element) or "" end
				return ""
			end)
		end)
		if not has_succeeded then missed_changes[#missed_changes + 1] = node.path .. ": " .. error_message elseif error_message ~= "" then missed_changes[#missed_changes + 1] = error_message end
	end
	return missed_changes
end

-- Coordinates in pictures ------------------------------------------------------------------

-- Returns the nearest group around a node that is drawn as one picture. The drawn_x and drawn_y of the node are relative to it.
local function find_enclosing_picture(node)
	--: is(node, Node)
	--: returns(Optional(Node))
	if node.tree_state.picture_count == 0 or get_overlay_placement(node.element) then return nil end
	local parent = node.parent
	while parent do
		if get_group_effects(parent.element) then return parent end
		if get_overlay_placement(parent.element) then return nil end
		parent = parent.parent
	end
	return nil
end

-- Converts a point around a picture to a point inside of it, by inverting the picture's transformation.
local function point_to_picture_coordinates(picture_node, x, y)
	--: is(picture_node, Node)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(Number, Number)
	local group_effects = get_group_effects(picture_node.element)
	x, y = x - picture_node.drawn_x, y - picture_node.drawn_y
	local map = group_effects and compute_effect_transform(group_effects, picture_node.width, picture_node.height)
	if not map then return x, y end
	local a, b, c, d, e, f = map.a, map.b, map.c, map.d, map.e, map.f
	local det = a * d - b * c
	if det == 0 then return huge, huge end
	x, y = x - e, y - f
	return (d * x - c * y) / det, (a * y - b * x) / det
end

-- Converts a point in the UI to the coordinates of node.drawn_x and node.drawn_y.
function M.point_to_node_coordinates(node, x, y)
	--: is(node, Node)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(Number, Number)
	local enclosing_picture = find_enclosing_picture(node)
	if not enclosing_picture then return x, y end
	x, y = M.point_to_node_coordinates(enclosing_picture, x, y)
	return point_to_picture_coordinates(enclosing_picture, x, y)
end

-- Returns the bounding box in the UI of a box in the coordinates of node.drawn_x and node.drawn_y.
function M.compute_bounding_box(node, x, y, width, height)
	--: is(node, Node)
	--: is(x, Number)
	--: is(y, Number)
	--: is(width, Number)
	--: is(height, Number)
	--: returns(Number, Number, Number, Number)
	local enclosing_picture = find_enclosing_picture(node)
	while enclosing_picture do
		local group_effects = get_group_effects(enclosing_picture.element)
		local map = group_effects and compute_effect_transform(group_effects, enclosing_picture.width, enclosing_picture.height)
		if map then
			local a, b, c, d, e, f = map.a, map.b, map.c, map.d, map.e, map.f
			local x0, y0 = a * x + c * y + e, b * x + d * y + f
			local x1, y1 = x0 + min(0, a * width) + min(0, c * height), y0 + min(0, b * width) + min(0, d * height)
			x, y, width, height = x1, y1, abs(a * width) + abs(c * height), abs(b * width) + abs(d * height)
		end
		x, y = x + enclosing_picture.drawn_x, y + enclosing_picture.drawn_y
		enclosing_picture = find_enclosing_picture(enclosing_picture)
	end
	return x, y, width, height
end

--: ElementBackground = { x = Number, y = Number, width = Number, height = Number, corner_radius_px = Number }

-- Returns the boxes of all backgrounds (elements.DrawingElement.background_corner_radius), from back to front, except for those that are
-- transformed.
function UI:list_backgrounds()
	--: returns(List(ElementBackground))
	local nodes = {} --: is(nodes, List(ElementBackground))
	local function walk(node)
		--: is(node, Node)
		--: returns()
		local element = node.element
		local round = element.discriminator == "drawing" and element.background_corner_radius or nil
		local box = round and compute_node_box(node)
		if round and box then nodes[#nodes + 1] = { x = box.x, y = box.y, width = box.width, height = box.height, corner_radius_px = round } end
		for _, child in ipairs(node.children) do walk(child) end
	end
	walk(self.root)
	return nodes
end

-- Returns the bounding box in the UI of a node, including its transformation.
function M.compute_visible_box(node)
	--: is(node, Node)
	--: returns(Number, Number, Number, Number)
	local group_effects = get_group_effects(node.element)
	local x, y, width, height = node.drawn_x, node.drawn_y, node.width, node.height
	if group_effects and (group_effects.rotation_radians or group_effects.scale) then
		-- Uses a child, because the coordinates of a child include the node's own transformation.
		local child = node.children[1]
		if child then return M.compute_bounding_box(child, 0, 0, width, height) end
	end
	return M.compute_bounding_box(node, x, y, width, height)
end

-- Returns whether a point in the coordinates of a picture is inside the picture's clip shape.
local function is_inside_clip_shape(picture_node, x, y)
	--: is(picture_node, Node)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(Boolean)
	local group_effects, width, height = get_group_effects(picture_node.element), picture_node.width, picture_node.height
	local clip_shape = group_effects and group_effects.clip_shape
	if not clip_shape then return true end
	if x < 0 or y < 0 or x >= width or y >= height then return false end
	if clip_shape.discriminator == "round" then
		local corner_radius = min(clip_shape.corner_radius_rem, width / 2, height / 2)
		local dx, dy = max(0, corner_radius - x, x - width + corner_radius), max(0, corner_radius - y, y - height + corner_radius)
		return dx * dx + dy * dy <= corner_radius * corner_radius
	elseif clip_shape.discriminator == "ellipse" then
		return (2 * x / width - 1) ^ 2 + (2 * y / height - 1) ^ 2 <= 1
	end
	local is_inside, previous_point = false, clip_shape.points[#clip_shape.points]
	for _, point in ipairs(clip_shape.points) do
		if previous_point then
			local ax, ay, bx, by = previous_point[1] * width, previous_point[2] * height, point[1] * width, point[2] * height
			if (ay > y) ~= (by > y) and x < (bx - ax) * (y - ay) / (by - ay) + ax then is_inside = not is_inside end
		end
		previous_point = point
	end
	return is_inside
end

local function add_pictures(node, nodes, nodes_drawn_last)
	--: is(node, Node)
	--: is(nodes, List(Node))
	--: is(nodes_drawn_last, List(Node))
	--: returns()
	for _, child in ipairs(node.children) do
		local element = child.element
		if child.drawn_x ~= -huge and child.y ~= -huge and not get_overlay_placement(element) then
			if not get_group_effects(element) then add_pictures(child, nodes, nodes_drawn_last)
			elseif element.discriminator == "group" and element.is_drawn_last then nodes_drawn_last[#nodes_drawn_last + 1] = child
			else nodes[#nodes + 1] = child end
		end
	end
end

-- Returns the nodes in a node that are drawn as one picture, in drawing order, without nested ones.
local function list_pictures_in(node)
	--: is(node, Node)
	--: returns(List(Node))
	local nodes, nodes_drawn_last = {}, {}
	--: is(nodes, List(Node))
	--: is(nodes_drawn_last, List(Node))
	add_pictures(node, nodes, nodes_drawn_last)
	for _, last_node in ipairs(nodes_drawn_last) do nodes[#nodes + 1] = last_node end
	return nodes
end

M.get_group_effects, M.clips_its_content = get_group_effects, clips_its_content
M.point_to_picture_coordinates = point_to_picture_coordinates
M.is_inside_clip_shape = is_inside_clip_shape
M.list_pictures_in = list_pictures_in
M.Node = Node
M.get_overlay_placement = get_overlay_placement
M.find_outermost_control_element = find_outermost_control_element
M.is_merged_with_inner_control = is_merged_with_inner_control
M.is_hover_tracked = is_hover_tracked
-- Shows in a text where something that is dragged over it would be inserted. byte_offset: nil removes the mark.
function M.set_drop_position(node, byte_offset)
	--: is(node, Node); is(byte_offset, Optional(Number))
	--: returns()
	local text_view_state = get_text_view_state(node)
	if text_view_state.drop_byte_offset == byte_offset then return end
	text_view_state.drop_byte_offset, node.display_list, node.tree_state.is_redraw_needed = byte_offset, nil, true
end

-- Draws a selection frame over a view, from one corner to the opposite one in coordinates of the UI. selection_frame: nil removes it.
function M.set_selection_frame(node, selection_frame, from_x, from_y, to_x, to_y)
	--: is(node, Node); is(selection_frame, Optional(controls.SelectionFrame)); is(from_x, Number); is(from_y, Number); is(to_x, Number); is(to_y, Number)
	--: returns()
	local view_state, tree_state, x, y = node.view_state, node.tree_state, node.drawn_x, node.drawn_y
	if not view_state then return end
	local previous_selection_frame = view_state.selection_frame
	if previous_selection_frame then add_damage(tree_state, { x = x + previous_selection_frame.position.x, y = y + previous_selection_frame.position.y, width = previous_selection_frame.position.width, height = previous_selection_frame.position.height }) end
	view_state.selection_frame = nil
	if not selection_frame then return end
	local left, top = max(0, min(from_x, to_x) - x), max(0, min(from_y, to_y) - y)
	local frame_box = { x = left, y = top, width = min(node.width, max(from_x, to_x) - x) - left, height = min(node.height, max(from_y, to_y) - y) - top } --: is(frame_box, DrawnPosition)
	if frame_box.width <= 0 or frame_box.height <= 0 then return end
	local frame_list = display_lists.new()
	frame_list:fill(frame_box.x, frame_box.y, frame_box.width, frame_box.height, selection_frame.fill_color)
	local function outline(inset, color)
		--: is(inset, Number); is(color, Number)
		--: returns()
		local width, height = frame_box.width - 2 * inset, frame_box.height - 2 * inset
		if width <= 2 or height <= 2 then return end
		frame_list:fill(frame_box.x + inset, frame_box.y + inset, width, 1, color)
		frame_list:fill(frame_box.x + inset, frame_box.y + inset + height - 1, width, 1, color)
		frame_list:fill(frame_box.x + inset, frame_box.y + inset + 1, 1, height - 2, color)
		frame_list:fill(frame_box.x + inset + width - 1, frame_box.y + inset + 1, 1, height - 2, color)
	end
	outline(0, selection_frame.line_color)
	if selection_frame.inner_line_color then outline(1, selection_frame.inner_line_color) end
	view_state.selection_frame = { position = frame_box, display_list = frame_list }
	add_damage(tree_state, { x = x + frame_box.x, y = y + frame_box.y, width = frame_box.width, height = frame_box.height })
end

-- Returns whether the content of an element has something at this x (in the UI), at any height: a line of a text, a field, a view, or a
-- drawing of an element inside of it. The element's own drawings, such as its background, don't count.
function M.has_content_at_x(node, x)
	--: is(node, Node); is(x, Number)
	--: returns(Boolean)
	local function contains_caret(descendant)
		--: is(descendant, Node)
		--: returns(Boolean)
		if descendant.drawn_x == -huge or x < descendant.drawn_x or x >= descendant.drawn_x + descendant.width then return false end
		local element = descendant.element
		if element.discriminator == "view" then return true end
		if element.discriminator == "drawing" then return descendant.parent ~= node end
		if element.discriminator == "text" then
			if element.editor then return true end
			for _, line in ipairs(text_layout(descendant, element).lines) do
				if x >= descendant.drawn_x + line.x and x < descendant.drawn_x + line.x + line.width then return true end
			end
			return false
		end
		for _, child in ipairs(descendant.children) do if contains_caret(child) then return true end end
		return false
	end
	return contains_caret(node)
end

-- Returns how far the text of a field is scrolled to the left to show its caret. Negative if there are line numbers beside it.
function M.get_hidden_start_width(node)
	--: is(node, Node)
	--: returns(Number)
	return node.text_view_state and node.text_view_state.hidden_start_width or 0
end
M.blocks_outside_input = blocks_outside_input
M.is_node_inside = is_node_inside
M.collect_tab_stops = collect_tab_stops
M.path_component_from_key = path_component_from_key
M.key_from_path_component = key_from_path_component
M.UI = UI

return M
