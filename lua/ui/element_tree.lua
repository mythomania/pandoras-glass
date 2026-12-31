-- Holds the current state of a UI that is described by elements (ui.elements): which elements exist, where they are, and what has to be
-- rebuilt, measured or drawn again. It also draws them. ui.input passes keyboard and pointer events to the elements.
local change_tracking = require("object_store.change_tracking")
local display_lists = require("draw.display_list")
local text_editor = require("text.editor")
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

--: extends(text_layouts.Layout, display_lists.RecordableTextLayout)

local M = {}

local floor, ceil, max, min, abs, huge = math.floor, math.ceil, math.max, math.min, math.abs, math.huge

local Node = {}
Node.__index = Node

-- width, height: logical pixels. scale: device pixels per logical pixel.
-- ui_state: stores the focus and the scroll positions. Each window has its own.
-- should_focus_first_element: true for a window that has just been opened. Its first focusable element gets the focus and shows it, as if
-- the user had pressed Tab.
--: ElementTreeOptions = {
--:   should_focus_first_element = Optional(Boolean), person = elements.UserPreferences, ui_state = persistent_state.UiState, create_root_element = Function({ String }, { elements.Element }),
--:   width = Number, height = Number, scale = Number,
--: }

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
--:   picture_count = Number, overlays = List(Node), opened_modal_overlay = Optional(Node), person = elements.UserPreferences, ui_state = persistent_state.UiState, parts_to_rebuild = List(Node),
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
	return (key:gsub("[%%/#%c]", function(c) return ("%%%02X"):format(c:byte() or 0) end))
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

local function device_rect_from_position(at, scale)
	--: is(at, DrawnPosition)
	--: is(scale, Number)
	--: returns(regions.PixelBounds)
	-- Drawings that aren't aligned to pixels can extend one pixel beyond their box.
	return { floor(at.x * scale) - 2, floor(at.y * scale) - 2, ceil((at.x + at.width) * scale) + 2, ceil((at.y + at.height) * scale) + 2 }
end

-- The maximum number of separate areas to draw again. If there are more, they are combined into one.
local MAX_DAMAGE_RECT_COUNT = 64

-- Marks an area to be drawn again.
local function add_damage(tree_state, at)
	--: is(tree_state, TreeState)
	--: is(at, DrawnPosition)
	--: returns()
	local damage, device_rect = tree_state.damage_rects, device_rect_from_position(at, tree_state.scale)
	tree_state.damage_rect_count, tree_state.is_redraw_needed = tree_state.damage_rect_count + 1, true
	local all = damage[1]
	if tree_state.damage_rect_count < MAX_DAMAGE_RECT_COUNT or not all then return regions.add_rect(damage, device_rect) end
	for i = #damage, 1, -1 do
		local d = damage[i]
		if d then all = { min(all[1], d[1]), min(all[2], d[2]), max(all[3], d[3]), max(all[4], d[4]) } end
		damage[i] = nil
	end
	damage[1] = { min(all[1], device_rect[1]), min(all[2], device_rect[2]), max(all[3], device_rect[3]), max(all[4], device_rect[4]) }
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
	local above, path, name = parent and parent.name or "", "", ""
	if key:sub(1, 1) == UNNAMED_KEY_PREFIX then
		path, name = (parent and parent.path or "") .. "/#" .. key:sub(2), above
	elseif parent then
		path = above .. "/" .. path_component_from_key(key)
		name = path
	end
	-- x, y: relative to the parent. y is -huge for an item that exists but isn't visible.
	-- measured_for_width, measured_for_height: the available space for which width and height were computed, -1 if unlimited.
	-- min_content_width, max_content_width: -1 if unknown.
	-- drawn_x, drawn_y: the last position in the UI, or in the picture that the node is part of.
	-- Scrolling creates thousands of nodes, and a table with more than 32 fields needs twice as much memory.
	local node = setmetatable({ tree_state = tree_state, parent = parent, key = key, path = path, name = name, element = element, children = create_empty_node_list(),
		x = 0, y = 0, width = 0, height = 0, measured_for_width = -1, measured_for_height = -1, is_size_valid = false, min_content_width = -1, max_content_width = -1, text_layout = nil, display_list = nil,
		change_reader = nil, view_state = nil, text_view_state = nil, drawn_position = nil, picture = nil, clipped_drawings = nil, fill_number = 0, focus_path_before_overlay = nil, drawn_x = -huge, drawn_y = 0, visible_box = nil }, Node)
	--: is(node.visible_box, Optional(controls.Box))
	local before = tree_state.nodes_by_path[path]
	-- Usually, the old node is removed right after this. update() checks that.
	if before then tree_state.nodes_with_same_path[#tree_state.nodes_with_same_path + 1] = { older_node = before, newer_node = node } end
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
	local found, at = nil, "" --: is(found, Optional(elements.NestedUiContext))
	for of, guest in pairs(tree_state.nested_ui_contexts_by_path) do
		if (not found or #of > #at) and text_operations.starts(path, of .. "/") then found, at = guest, of end
	end
	return found, at, path:sub(#at + 1)
end

-- Returns whether the element at path may get the focus when it requests it.
local function may_request_focus(tree_state, path)
	--: is(tree_state, TreeState)
	--: is(path, String)
	--: returns(Boolean)
	local guest, at = find_nested_ui(tree_state, path)
	return not guest or not guest.is_quiet or tree_state.focused_path ~= nil and text_operations.starts(tree_state.focused_path, at .. "/")
end

-- Adds a node to the groups that are drawn above everything else, or removes it.
local function set_overlay_listed(node, up)
	--: is(node, Node)
	--: is(up, Boolean)
	--: returns()
	local tree_state, tops = node.tree_state, {}
	--: is(tops, List(Node))
	for _, top in ipairs(tree_state.overlays) do
		if top ~= node then tops[#tops + 1] = top end
	end
	if up then tops[#tops + 1] = node end
	tree_state.overlays = tops
	local focus, control = tree_state.focused_path, node.element.control
	if up then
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
	if node.change_reader then change_tracking.forget(node.change_reader) end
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
	for i, v in ipairs(a) do
		if b[i] ~= v then return false end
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
	for i, el in ipairs(children) do
		local key, before = el.key or UNNAMED_KEY_PREFIX .. i, previous_children[i]
		if not before or before.key ~= key then
			changed = true
			if not by_key then
				by_key = {}
				for _, n in ipairs(previous_children) do by_key[n.key] = n end
			end
			before = by_key[key]
		end
		if before and before.element.discriminator ~= el.discriminator then changed = true end
		nodes[i] = reuse_or_create_node(node.tree_state, node, before, key, el)
	end
	if not changed then return end
	node.children = nodes
	local stays = {}
	--: is(stays, Map(Node, Boolean))
	for _, n in ipairs(nodes) do stays[n] = true end
	for _, n in ipairs(previous_children) do
		if not stays[n] and n.parent then remove_node(n) end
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
		reader = change_tracking.reader(function() tree_state.parts_to_rebuild[#tree_state.parts_to_rebuild + 1] = node end)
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

-- before: the state of the view when it had a different scroll position object.
local function initialize_view_state(node, at, previous_view_state)
	--: is(node, Node)
	--: is(at, scroll_positions.ScrollPosition)
	--: is(previous_view_state, Optional(ViewState))
	--: returns()
	local items = previous_view_state and previous_view_state.nodes_by_item_key or {}
	--: is(items, Map(String, Node))
	local view_state = { item_height_estimates = item_height_estimates.new(), measured_width = -1, stays_at_end = false, anchored_style_sheet = nil, resize_count_when_sized = 0, max_overscroll_before = 0, max_overscroll_after = 0, is_content_held_in_place = false, is_filled_after_scrolling = false, nodes_by_item_key = items, scroll_anchor = at:get_scroll_anchor(), scroll_position = at, scroll_version = at.changes.version, first_index = 1, last_index = 0, first_index_before_reveal = nil,
		item_count = 0, fill_count = previous_view_state and previous_view_state.fill_count or 0, needs_fill = previous_view_state ~= nil and previous_view_state.needs_fill, is_filling = false, item_key_to_reveal = nil }
	--: is(view_state, ViewState)
	node.view_state = view_state
	node.change_reader = node.change_reader or change_tracking.reader(function()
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
	local function again(one)
		--: is(one, Node)
		--: returns()
		if depends_on_control_state(one.element) then one.display_list = nil end
		for _, child in ipairs(one.children) do
			if not child.element.control then again(child) end
		end
	end
	local items, control = node.view_state and node.view_state.nodes_by_item_key, node.element.control
	local key = active or control and control.active_item_key
	local item = items and key and items[key]
	if item then
		local owner = item
		while not owner.element.control and #owner.children == 1 do owner = owner.children[1] or owner end
		again(owner)
	end
	if active then return end
	again(node)
	local parent = node.parent
	while parent and not parent.element.control do
		if is_merged_with_inner_control(parent.element) then again(parent) end
		parent = parent.parent
	end
end

local function apply_text_change(node, text_element, previous_element)
	--: is(node, Node)
	--: is(text_element, elements.TextElement)
	--: is(previous_element, Optional(elements.Element))
	--: returns()
	if not previous_element or previous_element.discriminator ~= "text" then return end
	local other = text_element.text ~= previous_element.text or text_element.style ~= previous_element.style or text_element.editor ~= previous_element.editor or text_element.highlighted_ranges ~= previous_element.highlighted_ranges
	if other or text_element.color ~= previous_element.color or text_element.highlight_revision ~= previous_element.highlight_revision or text_element.highlight_colors ~= previous_element.highlight_colors or text_element.text_halo ~= previous_element.text_halo then node.display_list = nil end
	if other or text_element.line_number_color ~= previous_element.line_number_color or text_element.display_options ~= previous_element.display_options or text_element.editor_revision ~= previous_element.editor_revision or text_element.caret_color ~= previous_element.caret_color or text_element.selection_color ~= previous_element.selection_color or text_element.selection_outline_color ~= previous_element.selection_outline_color then
		node.display_list = nil
		if text_element.editor and text_element.editor.edited_text.multiline then invalidate_size(node) end
	end
	if not other then return end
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
	local spot = view_element.scroll_position or guest and guest.get_scroll_position(name) or node.tree_state.ui_state:get_scroll_position(node.path)
	if previous_element and (affects_surrounding_layout(view_element) or affects_surrounding_layout(previous_element)) and not is_content_unchanged(view_element, previous_element) then invalidate_size(node) end
	local item = view_state and view_state.nodes_by_item_key.all
	if view_element.single_element and view_state and item then
		local child = reuse_or_create_node(node.tree_state, node, item, "all", view_element.single_element)
		if child ~= item then view_state.nodes_by_item_key.all, child.y, child.fill_number = child, huge, view_state.fill_count end
	end
	if not view_state or view_state.scroll_position ~= spot then initialize_view_state(node, spot, view_state) end
	view_state = node.view_state
	if view_state and control and previous_control and previous_control.active_item_key ~= control.active_item_key then
		-- The active item looks like a focused element, so draw the old and the new one again.
		invalidate_control_state(node.tree_state, node.path, previous_control.active_item_key)
		invalidate_control_state(node.tree_state, node.path, control.active_item_key)
	end
	if view_state and control and control.active_item_key and previous_control and (previous_control.active_item_key ~= control.active_item_key or previous_control.scroll_request_id ~= control.scroll_request_id) then
		-- Store the first item now, because the view may be filled again before the item is revealed.
		view_state.item_key_to_reveal, view_state.first_index_before_reveal = control.active_item_key, view_state.first_index
		for n, child in ipairs(node.children) do
			if child.y > -1 then
				view_state.first_index_before_reveal = view_state.first_index + n - 1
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



-- Applies the change from the element `old` to the node's current element, which has the same kind. old: nil if the node is new.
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
		local before = previous_element and get_group_effects(previous_element)
		if not are_group_effects_equal(element.effects, before) then
			tree_state.picture_count, tree_state.is_redraw_needed = tree_state.picture_count + (element.effects and 1 or 0) - (before and 1 or 0), true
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
	--: returns(Optional(text_editor.Editor))
	if element.discriminator == "text" then return element.editor end
	return nil
end
local function get_long_text_editor(element)
	--: is(element, elements.Element)
	--: returns(Optional(text_editor.Editor))
	local multiline_editor = get_multiline_editor(element)
	if multiline_editor and multiline_editor.edited_text.multiline then return multiline_editor end
	return nil
end

local CARET_WIDTH_PX = 2

-- The layouts of line numbers. Cleared when there are too many.
local line_number_layouts_by_style = weak_map()
--: LineNumberLayouts = { layout_count = Number, layouts_by_number = Map(Number, text_layouts.Layout) }
--: is(line_number_layouts_by_style, Map(text_layouts.TextStyle, LineNumberLayouts))
local function get_line_number_layout(style, number)
	--: is(style, text_layouts.TextStyle)
	--: is(number, Number)
	--: returns(text_layouts.Layout)
	local cached_layouts = line_number_layouts_by_style[style]
	if not cached_layouts or cached_layouts.layout_count > 2000 then
		cached_layouts = { layout_count = 0, layouts_by_number = {} }
		--: is(cached_layouts, LineNumberLayouts)
	end
	local layout = cached_layouts.layouts_by_number[number]
	if not layout then
		layout = text_layouts.new(("%d"):format(number), { fonts = style.fonts, size = style.size })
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
local function compute_gutter_width(text_element, on)
	--: is(text_element, elements.TextElement)
	--: is(on, text_editor.Editor)
	--: returns(Number)
	local comparison = on.comparison
	if not text_element.line_number_color then return (comparison or on.folding) and get_line_number_gap(text_element.style) or 0 end
	local lines = (piece_tree.measured(on.edited_text.content, piece_tree.lines)[1] or 0) + 1
	if comparison then lines = max(lines, (piece_tree.measured(comparison.base, piece_tree.lines)[1] or 0) + 1) end
	-- In fonts whose digits differ in width, 8 is one of the widest. Reserve space for at least three digits, so that a short text doesn't
	-- move at every tenth line.
	return ceil(get_line_number_layout(text_element.style, tonumber(("8"):rep(max(3, #("%d"):format(lines)))) or 0).width) + get_line_number_gap(text_element.style)
end

-- A text and its base are shown side by side if there is space for this many letters per line in each column.
local MIN_COLUMN_WIDTH_IN_LETTERS = 80

-- Lays out a multiline text for the width w, beside its line numbers, and beside its base if there is enough space.
local function layout_long_text(node, text_element, on, width)
	--: is(node, Node); is(text_element, elements.TextElement); is(on, text_editor.Editor); is(width, Number)
	--: returns()
	local gutter, gap, text_view_state, parts = compute_gutter_width(text_element, on), get_line_number_gap(text_element.style), get_text_view_state(node), on.virtualized_layout
	local half = floor((width - CARET_WIDTH_PX - gap) / 2)
	local is_beside = on.comparison ~= nil and parts ~= nil and half - gutter >= MIN_COLUMN_WIDTH_IN_LETTERS * parts.letter
	on:set_beside(is_beside, half + gap, gutter)
	local aside = { text_x = gutter, end_x = half, changed_text_x = half + gap } --: is(aside, BaseTextColumn)
	text_view_state.base_text_column = is_beside and aside or nil
	text_view_state.hidden_start_width = is_beside and -(half + gap + gutter) or -gutter
	if text_element.display_options and not text_element.display_options.should_wrap_lines and not on.comparison then
		text_view_state.horizontal_scroll_position = text_view_state.horizontal_scroll_position or 0
		text_view_state.hidden_start_width = text_view_state.horizontal_scroll_position - gutter
		return on:set_width(nil)
	end
	text_view_state.horizontal_scroll_position = nil
	on:set_width(max(1, is_beside and half - gutter or width - CARET_WIDTH_PX - gutter))
end

-- Sizes ---------------------------------------------------------------------------

-- How much narrower than its preferred width a text can be before it wraps. Sums of widths have rounding errors.
local WRAP_TOLERANCE_PX = 0.01

local function text_layout(node, text_element)
	--: is(node, Node)
	--: is(text_element, elements.TextElement)
	--: returns(text_layouts.Layout)
	if text_element.editor then return text_element.editor.layout end
	local layout, highlighted_ranges = node.text_layout, text_element.highlighted_ranges
	if not layout then
		local emphasis = highlighted_ranges and {} or nil --: is(emphasis, Optional(List(text_layouts.Emphasis)))
		for _, highlighted_range in ipairs(highlighted_ranges or {}) do
			local kind = text_editor.named(code_colors.EMPHASIS_BY_NAME, highlighted_range.name)
			if kind and emphasis then emphasis[#emphasis + 1] = { start_byte = highlighted_range.from_byte, end_byte = highlighted_range.to_byte, font_style = kind } end
		end
		layout = text_layouts.new(text_element.text, text_element.style, emphasis)
	end
	node.text_layout = layout
	return layout
end

-- Returns the children of a node as layouts see them.
local function create_layout_children(node)
	--: is(node, Node)
	--: returns(elements.LayoutChildren)
	local nodes, child = node.children, node.tree_state.create_layout_child
	for _, one in ipairs(nodes) do
		if is_overlay(one) then
			local rest = create_empty_node_list()
			for _, n in ipairs(nodes) do
				if not is_overlay(n) then rest[#rest + 1] = n end
			end
			nodes = rest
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
	local element, narrow, width = self.element, 0, 0
	if element.discriminator == "text" then
		if element.editor then
			narrow, width = element.style.size * 3, element.style.size * 12
		else
			local layout = text_layout(self, element)
			narrow, width = layout:min_width(), layout:intrinsic_width()
			if not element.should_fill_width then narrow, width = ceil(narrow), ceil(width) end
		end
	elseif element.discriminator == "drawing" then
		narrow, width = element.width, element.width
	elseif element.discriminator == "group" then
		narrow, width = element.layout_manager.measure_intrinsic_widths(create_layout_children(self))
	elseif element.discriminator == "part" then
		local child = self.children[1]
		if child and not get_overlay_placement(child.element) then narrow, width = child:measure_intrinsic_widths() end
	else
		local first = fits_its_content(element) and get_or_create_first_item(self) or nil
		if first then narrow, width = first:measure_intrinsic_widths() end
	end
	self.min_content_width, self.max_content_width = narrow, width
	return narrow, width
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
	local at = node.tree_state.nodes_by_path[node.tree_state.focused_path or ""]
	while at and at ~= node do
		if get_overlay_placement(at.element) then return true end
		at = at.parent
	end
	return false
end

-- Returns the start and end of the visible part, as fractions of the whole content.
-- The heights of items that have been visible are known (ui.item_height_estimates). The others count with the average height, so a few high
-- items among many low ones don't change the size of the visible part during scrolling. Items at the same y form a row and share its height
-- equally, so this works for every layout that scrolls vertically.
local function estimate_visible_range(height_estimates, nodes, first, count, h)
	--: is(height_estimates, item_height_estimates.ItemHeightEstimates)
	--: is(nodes, List(Node))
	--: is(first, Number)
	--: is(count, Number)
	--: is(h, Number)
	--: returns(Number, Number)
	local top, bottom = nodes[1], nodes[#nodes]
	if not top or not bottom then return 0, 1 end
	-- A row ends where the next one starts. The height of the last row is that of its highest item.
	local from, y, height = 1, top.y, 0
	for n, child in ipairs(nodes) do
		if child.y ~= y then
			for i = from, n - 1 do height_estimates:set_item_height(count, first + i - 1, (child.y - y) / (n - from)) end
			from, y, height = n, child.y, 0
		end
		height = max(height, child.height)
	end
	for i = from, #nodes do height_estimates:set_item_height(count, first + i - 1, height / (#nodes - from + 1)) end
	local above, estimate_total_height = height_estimates:estimate_height_before(first), height_estimates:estimate_total_height()
	local is_start, is_end = first == 1 and top.y >= 0, first + #nodes - 1 == count and bottom.y + bottom.height <= h + 1e-6
	if above and estimate_total_height and estimate_total_height > 0 then
		if is_start and is_end then return 0, 1 end
		local part = min(1, h / max(estimate_total_height, h))
		if is_end then return 1 - part, 1 end
		-- The view isn't at its end, so don't return exactly the end.
		local start = is_start and 0 or min(max(0, (above - top.y) / estimate_total_height), 1 - part - 1e-6)
		return max(0, start), max(0, start) + part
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
	scroll_position.changes:read("")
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
		else error("item " .. i .. " isn't here, and the view has no `waiting`", 0) end
		nodes[i] = child
		return child
	end
	local items = { count = count, get_child = function(i) return tree_state.create_layout_child(at_index(i)) end }
	--: is(items, elements.LayoutChildren)
	local available_space = { width = node.width, height = node.height, is_right_to_left = tree_state.person.is_right_to_left, horizontal_scroll_position = scroll_anchor.horizontal_offset_px, max_overscroll_before = view_state.is_content_held_in_place and huge or view_state.max_overscroll_before, max_overscroll_after = view_state.is_content_held_in_place and huge or view_state.max_overscroll_after }
	--: is(available_space, elements.AvailableSpace)
	-- If the item at the scroll position doesn't exist anymore, the item that replaced it takes its position.
	local index, stays = scroll_anchor.item_index, source.find_scroll_anchor
	if stays then
		local other, is_start = stays(scroll_anchor.item_key or "")
		local there = other and view_state.nodes_by_item_key[other]
		if is_start then scroll_anchor = { item_key = nil, item_index = 1, item_offset_px = huge, horizontal_offset_px = scroll_anchor.horizontal_offset_px }
		elseif other then scroll_anchor = { item_key = other, item_index = index, item_offset_px = there and there.y > -huge and there.y < huge and there.y or scroll_anchor.item_offset_px, horizontal_offset_px = scroll_anchor.horizontal_offset_px } end
		index = scroll_anchor.item_index
	end
	-- Use the previous index until the new one is known.
	if scroll_anchor.item_key then index = source.find_index_of(scroll_anchor.item_key) or index end
	local first, offset = view_element.scrolling_layout.place_visible_items(items, available_space, max(1, min(index, count)), scroll_anchor.item_offset_px)
	local shown, i = create_empty_node_list(), first
	while true do
		local child = nodes[i]
		if not child then break end
		if child.y < node.height then
			shown[#shown + 1], child.fill_number = child, pass
			view_state.last_index = i
		end
		i = i + 1
	end
	if #shown == 0 then view_state.last_index = first - 1 end
	node.children, view_state.first_index, view_state.item_count = shown, first, count
	if view_element.anchored_style_sheet then
		-- The extra space is removed as soon as the user has scrolled past it. It isn't removed when the content grows, because the content
		-- may shrink again, such as when the title of a card is edited, and the items would then move.
		local bottom, over = 0, first == 1 and offset - (view_element.scrolling_layout.leading_space_px or 0) or -huge
		for _, child in ipairs(shown) do bottom = max(bottom, child.y + child.height) end
		local under = over < 0 and view_state.last_index == count and max(0, node.height - bottom - (view_element.scrolling_layout.trailing_space_px or 0)) or 0
		view_state.max_overscroll_before, view_state.max_overscroll_after = max(0, over), (view_state.is_filled_after_scrolling or view_state.is_content_held_in_place) and under or max(view_state.max_overscroll_after, under)
	end
	view_state.is_filled_after_scrolling = false
	local focused, control = find_focused_item_key(node), view_element.control
	local on_it = not is_focus_in_overlay_of_item(node) and focused or nil
	-- Choose the item that keeps its position when others change: the active item if it's visible, otherwise the focused one, otherwise the
	-- first one whose start is visible. An item that starts above the visible area could still grow, and the items below it must not move
	-- then. Ignore fractions of a pixel, because a page can't scroll by them.
	local hold, is_active = 1, false
	for n, child in ipairs(shown) do
		if child.y > -1 then
			hold = n
			break
		end
	end
	local line = shown[hold]
	for n, child in ipairs(shown) do
		-- If several items are side by side, prefer the previous anchor, so that the position is restored when the number of columns
		-- changes and changes back.
		local is_whole = child.y > -1 and child.y + child.height < node.height + 1
		if is_whole and control and control.active_item_key == child.key then hold, is_active = n, true
		elseif not is_active and (is_whole and on_it == child.key or line and child.key == scroll_anchor.item_key and child.y == line.y) then hold = n end
	end
	local held = shown[hold]
	-- An item without a key is identified by its index.
	view_state.scroll_anchor = { item_key = held and held.key:sub(1, 1) ~= PLACEHOLDER_KEY_PREFIX and held.key or nil, item_index = first + hold - 1, item_offset_px = held and held.y or offset, horizontal_offset_px = available_space.horizontal_scroll_position }
	scroll_position:set_scroll_anchor(view_state.scroll_anchor)
	if focused then
		local other_node = view_state.nodes_by_item_key[focused]
		if not other_node or other_node.fill_number ~= pass then
			local _, there = source.find_index_of(focused)
			if there then
				other_node = node_of(focused)
				other_node.y, other_node.fill_number = -huge, pass
			end
		end
	end
	local bar = view_element.scroll_bar_state
	if bar then
		bar.changes:read("wanted")
		-- Items wrap differently in another width.
		if view_state.measured_width ~= node.width then view_state.item_height_estimates, view_state.measured_width = item_height_estimates.new(), node.width end
		bar:set_visible_range(node.path, estimate_visible_range(view_state.item_height_estimates, shown, first, count, node.height))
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
	local at = { item_key = key, item_index = index, item_offset_px = offset, horizontal_offset_px = x or view_state.scroll_anchor.horizontal_offset_px }
	--: is(at, scroll_positions.ScrollAnchor)
	local scroll_position = view_state.scroll_position
	-- The view is filled right here, so skip its own notification.
	view_state.scroll_anchor, view_state.needs_fill, view_state.is_filled_after_scrolling, view_state.stays_at_end = at, true, true, false
	scroll_position:set_scroll_anchor(at)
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
	local index, there = element.item_source.find_index_of(key)
	if not index or not there then return end
	local child = view_state.nodes_by_item_key[key]
	if child and child.y >= 0 and child.y + child.height <= node.height then return end
	local first = view_state.first_index_before_reveal or view_state.first_index
	view_state.first_index_before_reveal = nil
	if index <= first or child and child.y > -huge and child.y < 0 then
		-- Include the space above the first item.
		return set_scroll_anchor(node, view_state, key, index, index == 1 and huge or 0)
	end
	-- The height of an item is only known once it exists. Assume the height of another item, and correct the position afterwards.
	local other_node = node.children[#node.children]
	set_scroll_anchor(node, view_state, key, index, node.height - (other_node and other_node.height or 1))
	local found = view_state.nodes_by_item_key[key]
	if found and found.y + found.height ~= node.height then
		-- If the item is higher than the view, show its start.
		set_scroll_anchor(node, view_state, key, index, max(0, node.height - found.height))
	end
end

-- Scrolls to a fraction of the whole content. The heights there are only known once the view is filled.
local function scroll_view_to_fraction(node, from)
	--: is(node, Node)
	--: is(from, Number)
	--: returns()
	local element, view_state = node.element, node.view_state
	if element.discriminator ~= "view" or not view_state or view_state.item_count == 0 then return end
	local estimate_total_height = view_state.item_height_estimates:estimate_total_height()
	local at, inside = view_state.item_height_estimates:find_item_at_height(from * (estimate_total_height or 0))
	if from > 0 and estimate_total_height and at and inside then
		-- Uses the same estimate as estimate_visible_range. Filling the view shows whether this is the end.
		return set_scroll_anchor(node, view_state, element.item_source.find_key_at(at), at, -inside)
	end
	local index = min(view_state.item_count, floor(from * view_state.item_count) + 1)
	set_scroll_anchor(node, view_state, element.item_source.find_key_at(index), index, from == 0 and huge or 0)
	if from == 0 then return end
	local top = node.children[1]
	-- The view didn't get that far, so this is the end.
	if not top or top.y ~= 0 then return end
	local row, high = 0, top.height
	for _, child in ipairs(node.children) do
		if child.y ~= 0 then
			high = child.y
			break
		end
		row = row + 1
	end
	local hidden = (from * view_state.item_count - (view_state.first_index - 1)) / row
	if hidden > 0 then set_scroll_anchor(node, view_state, top.key, view_state.first_index, -hidden * high) end
end

-- Returns whether the caret is in this node and visible. At the last line it's exactly at the edge, so allow for rounding errors.
local function is_caret_visible_in_node(self)
	--: is(self, Node)
	--: returns(Boolean)
	local tree_state = self.tree_state
	local node = tree_state.focused_path and tree_state.nodes_by_path[tree_state.focused_path]
	local on = node and get_multiline_editor(node.element)
	if not node or not on or not is_node_inside(node, self) then return false end
	local _, y, height = on:caret_rect()
	if not y or not height then return false end
	local one = node --: is(one, Optional(Node))
	while one and one ~= self do
		if one.y == -huge or one.y == huge then return false end
		y, one = y + one.y, one.parent
	end
	return y > -1 and y + height < self.height + 1
end

function Node:measure(w, height)
	--: is(w, Number)
	--: is(height, Optional(Number))
	--: returns(Number, Number)
	local element, old_w, old_h, view_state = self.element, self.width, self.height, self.view_state
	local holds = view_state and element.discriminator == "view" and element.anchored_style_sheet or nil
	if self.is_size_valid and self.measured_for_width == w and self.measured_for_height == (height or -1) then
		if view_state then view_state.resize_count_when_sized = self.tree_state.resize_count end
		return self.width, self.height
	end
	self.measured_for_width, self.measured_for_height, self.is_size_valid = w, height or -1, true
	if element.discriminator == "text" then
		local long_text_editor = get_long_text_editor(element)
		if long_text_editor then
			layout_long_text(self, element, long_text_editor, w)
		end
		local layout = text_layout(self, element)
		if element.editor then
			self.width, self.height = w, long_text_editor and max(long_text_editor:height(), height or 0) or layout.height
			if long_text_editor then self.tree_state.long_text_nodes[self] = true end
		elseif element.should_fill_width then
			local _, width = self:measure_intrinsic_widths()
			layout:set_width(not element.is_single_line and w < width - WRAP_TOLERANCE_PX and w or nil, w)
			self.width, self.height = w, layout.height
		else
			local _, width = self:measure_intrinsic_widths()
			layout:set_width(w < width and w or nil)
			self.width, self.height = min(w, ceil(layout.width)), layout.height
		end
	elseif element.discriminator == "drawing" then
		self.width, self.height = element.width > 0 and min(w, element.width) or w, element.height > 0 and element.height or height or 0
	elseif element.discriminator == "group" then
		local available_space = { width = w, height = height, is_right_to_left = self.tree_state.person.is_right_to_left }
		--: is(available_space, elements.AvailableSpace)
		self.width, self.height = element.layout_manager.place_children(create_layout_children(self), available_space)
	elseif element.discriminator == "view" then
		local new_h = height or fits_its_content(element) and huge or 0
		if view_state and holds then
			local by, top = old_h - new_h, self.children[1]
			-- A text whose start is visible keeps its start visible, because nothing would show that its first lines are hidden. Rows also
			-- don't keep their position under the pointer while the user types in a field beside them, such as a search field.
			local focused = self.tree_state.focused_path and self.tree_state.nodes_by_path[self.tree_state.focused_path]
			local is_led = focused ~= nil and get_multiline_editor(focused.element) ~= nil and not is_node_inside(focused, self)
			local is_start = (element.single_element ~= nil or is_led and view_state.first_index == 1) and top ~= nil and top.y >= 0
			if by ~= 0 and not is_start and self.tree_state.is_root_or_page_rebuilt and view_state.anchored_style_sheet == holds and view_state.resize_count_when_sized == self.tree_state.resize_count then
				-- Apply the changes of the content with the previous height first.
				fill_view(self)
				if is_caret_visible_in_node(self) then self.tree_state.path_to_scroll_into_view = self.tree_state.focused_path end
				self.height, view_state.is_content_held_in_place = new_h, true
				local scroll_anchor = view_state.scroll_anchor
				set_scroll_anchor(self, view_state, scroll_anchor.item_key, scroll_anchor.item_index, scroll_anchor.item_offset_px - by)
				view_state.is_content_held_in_place = false
			elseif view_state.anchored_style_sheet ~= holds or view_state.resize_count_when_sized ~= self.tree_state.resize_count then view_state.max_overscroll_before, view_state.max_overscroll_after = 0, 0 end
			view_state.anchored_style_sheet, view_state.resize_count_when_sized = holds, self.tree_state.resize_count
		end
		self.width, self.height = w, new_h
		fill_view(self)
		if fits_its_content(element) then self.height = self:get_content_height() or self.height end
	else
		local child = self.children[1]
		if child and get_overlay_placement(child.element) then self.width, self.height = 0, 0 elseif child then
			self.width, self.height = child:measure(w, height)
			child:set_position(0, 0)
		end
	end
	if self.width ~= old_w or self.height ~= old_h then self.display_list = nil end
	return self.width, self.height
end

-- Returns the height of the content if all of it is visible and lower than the node, or nil.
function Node:get_content_height()
	--: returns(Optional(Number))
	local element, view_state, last = self.element, self.view_state, self.children[#self.children]
	if element.discriminator == "part" then return last and last:get_content_height() end
	if element.discriminator ~= "view" or not view_state or view_state.first_index > 1 or view_state.last_index < view_state.item_count then return nil end
	local tail = element.scrolling_layout.trailing_space_px or 0
	local high = last and last.y + last.height + tail or tail
	return high < self.height and high or nil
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
	local tree_state = { nested_ui_contexts_by_path = guests, should_focus_first_element = options.should_focus_first_element == true, is_root_or_page_rebuilt = false, resize_count = 0, picture_count = 0, overlays = {}, opened_modal_overlay = nil, person = options.person, ui_state = ui_state, parts_to_rebuild = {}, views_to_fill = {}, nodes_by_path = {}, damage_rects = {}, damage_rect_count = 0, is_redraw_needed = true,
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
	local errors, none = self.tree_state.errors, {}
	--: is(none, List(String))
	self.tree_state.errors = none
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
local function set_of_paths_inside(names, at)
	--: is(names, interaction_states.PathSet)
	--: is(at, String)
	--: returns(interaction_states.PathSet)
	local out = {} --: is(out, interaction_states.PathSet)
	for name in pairs(names) do if text_operations.starts(name, at .. "/") then out[name:sub(#at + 1)] = true end end
	return out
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
	for at, guest in pairs(tree_state.nested_ui_contexts_by_path) do guest.interaction_state:set_hovered_and_pressed(set_of_paths_inside(names_over, at), set_of_paths_inside(names_held, at)) end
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
	local above = path:match("^(.*)/[^/]*$")
	while above do
		local node = tree_state.nodes_by_path[above]
		local control = node and node.element.control
		if control and control.is_focusable and not control.is_disabled then return above end
		above = above:match("^(.*)/[^/]*$")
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
	for at, guest in pairs(tree_state.nested_ui_contexts_by_path) do
		guest.interaction_state:set_focused_path(name and text_operations.starts(name, at .. "/") and name:sub(#at + 1) or nil, tree_state.is_focused_by_keyboard)
	end
end

-- Views keep the focused item in place, so the view that had the focus has to choose another item.
local function refill_views_around(tree_state, old)
	--: is(tree_state, TreeState)
	--: is(old, String)
	--: returns()
	for position in old:gmatch("()/") do
		local around = tree_state.nodes_by_path[old:sub(1, position - 1)]
		if around and around.view_state then request_fill(around) end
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
	local before, node = previous_focused_path and tree_state.nodes_by_path[previous_focused_path], path and tree_state.nodes_by_path[path]
	tree_state.focused_path = path
	if is_by_keyboard then tree_state.path_to_scroll_into_view = path end
	invalidate_control_state(tree_state, previous_focused_path)
	invalidate_control_state(tree_state, path)
	if previous_focused_path then
		tree_state.previous_focus_by_path[previous_focused_path] = nil
		refill_views_around(tree_state, previous_focused_path)
	end
	if path and previous_focused_path then tree_state.previous_focus_by_path[path] = previous_focused_path end
	local lost = before and before.element.control and before.element.control.on_focus_change
	if lost then lost(false, is_by_keyboard) end
	local got = node and node.element.control and node.element.control.on_focus_change
	if got then got(true, is_by_keyboard) end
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
			local by = 0
			if y + height > parent.height then by = parent.height - y - height end
			if y + by < 0 then by = -y end
			-- After a jump to a distant part, center it, so that its surroundings are visible too.
			if abs(by) > parent.height / 2 and height < parent.height then by = (parent.height - height) / 2 - y end
			if by ~= 0 then
				set_scroll_anchor(parent, view_state, view_state.scroll_anchor.item_key, view_state.scroll_anchor.item_index, view_state.scroll_anchor.item_offset_px + by)
				y = y + by
			end
		end
		node = parent
	end
end

-- Returns the width of the widest line that is laid out, and the space for the lines.
local function measure_visible_line_width(node, on)
	--: is(node, Node); is(on, text_editor.Editor)
	--: returns(Number, Number)
	local text_view_state, widest = get_text_view_state(node), 0 --: is(widest, Number)
	for _, line in ipairs(on.layout.lines) do widest = max(widest, line.x + line.width) end
	return widest + CARET_WIDTH_PX, max(1, node.width - ((text_view_state.horizontal_scroll_position or 0) - text_view_state.hidden_start_width))
end

-- Scrolls a text without line wrapping sideways. The width is only known for the lines that are laid out. Returns whether the text moved.
local function scroll_text_sideways(node, on, across)
	--: is(node, Node); is(on, text_editor.Editor); is(across, Number)
	--: returns(Boolean)
	local text_view_state = get_text_view_state(node)
	local previous_horizontal_scroll_position = text_view_state.horizontal_scroll_position
	if not previous_horizontal_scroll_position then return false end
	local gutter, width, room = previous_horizontal_scroll_position - text_view_state.hidden_start_width, measure_visible_line_width(node, on)
	across = max(0, min(across, width - room))
	if across == previous_horizontal_scroll_position then return false end
	text_view_state.horizontal_scroll_position, text_view_state.hidden_start_width, node.display_list = across, across - gutter, nil
	node.tree_state.is_redraw_needed = true
	return true
end
-- Applies the position that the horizontal scroll bar requests, and tells the scroll bar which part is visible.
local function sync_horizontal_scroll_bar(node, on)
	--: is(node, Node); is(on, text_editor.Editor)
	--: returns()
	local bar = node.element.discriminator == "text" and node.element.horizontal_scroll_bar
	if not bar then return end
	local width, room = measure_visible_line_width(node, on)
	local wanted, across = bar.requested_visible_start, get_text_view_state(node).horizontal_scroll_position
	bar.requested_visible_start = nil
	if not across then return bar:set_visible_range(node.path, 0, 1) end
	-- Wider lines may not exist anymore.
	width = max(width, across + room)
	if wanted then
		scroll_text_sideways(node, on, wanted * width)
		across = get_text_view_state(node).horizontal_scroll_position or 0
	end
	bar:set_visible_range(node.path, across / width, (across + room) / width)
end

-- Scrolls sideways so that the caret is visible with some letters beside it.
local function scroll_caret_into_view_sideways(node, on)
	--: is(node, Node); is(on, text_editor.Editor)
	--: returns()
	local text_view_state, x = get_text_view_state(node), (on:caret_rect())
	local across = text_view_state.horizontal_scroll_position
	if not across or not x then return end
	local room = node.width - (across - text_view_state.hidden_start_width) - CARET_WIDTH_PX
	local beside = min(room / 4, 4 * (on.virtualized_layout and on.virtualized_layout.letter or 0))
	scroll_text_sideways(node, on, max(x + beside - room, min(across, max(0, x - beside))))
end

local function get_caret_revision(element)
	--: is(element, elements.Element)
	--: returns(Optional(Number))
	if element.discriminator == "text" then return element.editor_revision end
	return nil
end

-- Scrolls to the caret after it has moved, and to an element that got the focus from the keyboard.
local function scroll_focus_into_view(tree_state)
	--: is(tree_state, TreeState)
	--: returns()
	local node = tree_state.focused_path and tree_state.nodes_by_path[tree_state.focused_path]
	local wanted = tree_state.path_to_scroll_into_view
	tree_state.path_to_scroll_into_view = nil
	for long in pairs(tree_state.long_text_nodes) do
		local on = tree_state.nodes_by_path[long.path] == long and long.parent and get_multiline_editor(long.element)
		if on and on.wants_sight then
			on.wants_sight = false
			local _, y, height = on:caret_rect()
			-- Include some of the surroundings.
			if y and height then
				scroll_ancestors_to_show(long, y - 3 * height, 7 * height)
				scroll_caret_into_view_sideways(long, on)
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
		local _, y, height = multiline_editor:caret_rect()
		if y and height then
			scroll_ancestors_to_show(node, y, height)
			if multiline_editor.edited_text.multiline then scroll_caret_into_view_sideways(node, multiline_editor) end
		end
	elseif wanted == node.path then
		scroll_ancestors_to_show(node, 0, node.height)
	end
end

-- Returns the top and bottom of the visible part of a node, or nil if it isn't visible.
local function get_visible_vertical_range(node)
	--: is(node, Node)
	--: returns(Optional(Number), Optional(Number))
	local top, bottom, off, one = 0, node.height, 0, node
	while not get_overlay_placement(one.element) do
		local parent = one.parent
		if not parent then break end
		if one.y == -huge or one.y == huge then return nil, nil end
		off = off + one.y
		local high, is_root = parent.height, parent.parent == nil
		if is_root or clips_its_content(parent.element) then top, bottom = max(top, -off), min(bottom, high - off) end
		one = parent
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
		local on = tree_state.nodes_by_path[node.path] == node and node.parent and get_long_text_editor(node.element)
		local top, bottom = get_visible_vertical_range(node)
		if not on then tree_state.long_text_nodes[node] = nil
		elseif top and bottom then
			local before = on:height()
			local by = on:set_visible_range(top, bottom)
			sync_horizontal_scroll_bar(node, on)
			local item, view = node, node.parent
			while view and not view.view_state and not get_overlay_placement(view.element) do item, view = view, view.parent end
			local view_state = view and view.view_state
			if by == 0 and on:height() == before then
				if view_state then view_state.stays_at_end = false end
			else
				is_other, node.display_list = true, nil
				invalidate_size(node)
				-- If the view keeps a different item in place, this item's position doesn't need a correction.
				if view and view_state and view_state.stays_at_end then
					set_scroll_anchor(view, view_state, view_state.scroll_anchor.item_key, view_state.scroll_anchor.item_index, -huge)
					view_state.stays_at_end = true
				elseif view and view_state and by ~= 0 and (view_state.scroll_anchor.item_key == item.key or view_state.item_count == 1) then
					set_scroll_anchor(view, view_state, view_state.scroll_anchor.item_key, view_state.scroll_anchor.item_index, view_state.scroll_anchor.item_offset_px - by)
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
	local x, y, one = 0, 0, node
	--: is(one, Optional(Node))
	while one do
		if one.y == -huge then return nil end
		x, y = x + one.x, y + one.y
		one = not get_overlay_placement(one.element) and one.parent or nil
	end
	return { x = x, y = y, width = node.width, height = node.height }
end
M.compute_node_box = compute_node_box

local function place_overlays(self)
	--: is(self, UI)
	--: returns()
	local tree_state = self.tree_state
	for _, top in ipairs(tree_state.overlays) do
		local above, owner = get_overlay_placement(top.element), top.parent
		while owner and not owner.element.control and owner.parent do owner = owner.parent end
		local box, x, y, width, height = owner and compute_node_box(owner), top.x, top.y, top.width, top.height
		if box and above then
			local available_space = { width = self.width, height = self.height, is_right_to_left = tree_state.person.is_right_to_left }
			--: is(available_space, elements.AvailableSpace)
			above.measure_and_place(tree_state.create_layout_child(top), box, available_space)
		else top.y = -huge end
		if x ~= top.x or y ~= top.y or width ~= top.width or height ~= top.height then tree_state.is_redraw_needed = true end
	end
end

-- Adds the paths of the elements in a node where Tab stops, in the order of the description, except for those in overlays. Always adds the
-- path `focus`.
local function collect_tab_stops(node, found, focus)
	--: is(node, Node)
	--: is(found, List(String))
	--: is(focus, Optional(String))
	--: returns()
	local control = node.element.control
	if control and control.is_focusable and (not control.is_disabled or node.path == focus) then found[#found + 1] = node.path end
	for _, child in ipairs(node.children) do
		if not get_overlay_placement(child.element) then collect_tab_stops(child, found, focus) end
	end
end

local function blocks_outside_input(top)
	--: is(top, Node)
	--: returns(Boolean)
	local above, control = get_overlay_placement(top.element), top.element.control
	return above ~= nil and above.on_outside_press ~= nil or control ~= nil and control.is_modal == true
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
			local found = beginner(child)
			if found then return found end
		end
		return nil
	end
	local found, begins = {}, beginner(root)
	--: is(found, List(String))
	if begins then collect_tab_stops(begins, found, nil) end
	if not found[1] then collect_tab_stops(root, found, nil) end
	return found[1]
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
function UI:run_due_timers(now)
	--: is(now, Number)
	--: returns(Optional(Number))
	local least, all = self.tree_state.ui_state:get_timer_queue():run_due_timers(now), {} --: is(all, List(elements.NestedUiContext))
	for _, guest in pairs(self.tree_state.nested_ui_contexts_by_path) do all[#all + 1] = guest end
	for _, guest in ipairs(all) do
		local next_ms = guest.timer_queue:run_due_timers(now)
		if next_ms and (not least or next_ms < least) then least = next_ms end
	end
	return least
end

-- Updates what the page and the nested UIs know about their size, and applies the focus requests of nested UIs.
local function update_nested_uis(tree_state)
	--: is(tree_state, TreeState)
	--: returns()
	local page = tree_state.page_path and tree_state.nodes_by_path[tree_state.page_path]
	if page and page.width ~= tree_state.interaction_state.width then tree_state.interaction_state:set_width(page.width) end
	for at, guest in pairs(tree_state.nested_ui_contexts_by_path) do
		local node, state = tree_state.nodes_by_path[at], guest.interaction_state
		if node and state.width ~= node.width then state:set_width(node.width) end
		local wants = state.requested_focus_path
		state.requested_focus_path = nil
		-- An empty path stands for the first focusable element of the nested UI.
		if wants == "" then
			local inside = {} --: is(inside, List(String))
			if node then collect_tab_stops(node, inside, nil) end
			local first = inside[1]
			wants = first and first:sub(#at + 1) or nil
		end
		if wants and may_request_focus(tree_state, at .. wants) then tree_state.requested_focus_path = at .. wants end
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
			local first = not tree_state.focused_path and find_initial_focus(self.root)
			if first then self:set_focus(first, true) end
		end
		local opened = tree_state.opened_modal_overlay
		tree_state.opened_modal_overlay = nil
		if opened and opened.parent and not is_node_inside(tree_state.focused_path and tree_state.nodes_by_path[tree_state.focused_path], opened) then
			local inside = {}
			--: is(inside, List(String))
			collect_tab_stops(opened, inside, nil)
			if inside[1] then self:set_focus(inside[1], tree_state.is_focused_by_keyboard) end
		end
		scroll_focus_into_view(tree_state)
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
	local is = view and view.view_state and view.element.control
	return is and view and tree_state.focused_path == view.path and is.active_item_key == item.key or false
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
local function draw_drop_position(display_list, node, text_element, on, left)
	--: is(display_list, display_lists.DisplayList); is(node, Node); is(text_element, elements.TextElement); is(on, text_editor.Editor); is(left, Number)
	--: returns()
	local at = get_text_view_state(node).drop_byte_offset
	if not at or at > on.edited_text:length() then return end
	local x, y, height = on:find_caret_position(at)
	if x and y and height then draw_caret(display_list, text_element, x + left, y, height, text_element.caret_color or text_element.color) end
end

-- The layouts of the signs beside whole lines: those for added and removed lines, and the number of folded lines.
local sign_layouts_by_style = weak_map()
--: is(sign_layouts_by_style, Map(text_layouts.TextStyle, Map(String, text_layouts.Layout)))
local function get_sign_layout(style, text)
	--: is(style, text_layouts.TextStyle); is(text, String)
	--: returns(text_layouts.Layout)
	local known = sign_layouts_by_style[style] or {} --: is(known, Map(String, text_layouts.Layout))
	local layout = known[text] or text_layouts.new(text, { fonts = style.fonts, size = style.size })
	known[text] = layout
	sign_layouts_by_style[style] = known
	return layout
end

-- dx: how far to the right of their coordinates the rectangles are drawn.
local function draw_selection(display_list, text_element, rects, dx)
	--: is(display_list, display_lists.DisplayList); is(text_element, elements.TextElement); is(rects, List(text_layouts.Rect)); is(dx, Number)
	--: returns()
	local edge = text_element.selection_outline_color
	-- Draw the whole outline first, so that it doesn't separate the lines of one selection.
	if edge then for _, rect in ipairs(rects) do display_list:fill(rect.x + dx - 1, rect.y - 1, rect.w + 2, rect.h + 2, edge) end end
	for _, rect in ipairs(rects) do display_list:fill(rect.x + dx, rect.y, rect.w, rect.h, text_element.selection_color or text_element.color) end
end

-- Centered in the space beside the text.
local function compute_sign_x(text_element, sign, left)
	--: is(text_element, elements.TextElement); is(sign, text_layouts.Layout); is(left, Number)
	--: returns(Number)
	return left - (get_line_number_gap(text_element.style) + sign.width) / 2
end

-- top, ascent: those of the line of text.
local function draw_line_number(display_list, text_element, number, left, top, ascent, color)
	--: is(display_list, display_lists.DisplayList); is(text_element, elements.TextElement); is(number, Number); is(left, Number); is(top, Number); is(ascent, Number)
	--: is(color, Number)
	--: returns()
	local digits = get_line_number_layout(text_element.style, number)
	local line = digits.lines[1]
	display_list:text(digits, left - get_line_number_gap(text_element.style) - digits.width, top + ascent - (line and line.ascent or 0), color, nil, text_element.text_halo)
end

local function draw_removed_row_background(display_list, node, row, left, mild)
	--: is(display_list, display_lists.DisplayList); is(node, Node); is(row, text_editor.ShownRow); is(left, Number); is(mild, code_colors.DiffBackgroundColors)
	--: returns()
	if row.discriminator == "fold" then return end
	local aside = get_text_view_state(node).base_text_column
	display_list:fill(0, row.y, aside and aside.end_x or node.width, row.h, mild.removed)
	for _, rect in ipairs(row.removed_word_rects) do display_list:fill(rect.x + (aside and aside.text_x or left), row.y + rect.y, rect.w, rect.h, mild.removed_words) end
end

local function draw_removed_row(display_list, node, text_element, row, left)
	--: is(display_list, display_lists.DisplayList); is(node, Node); is(text_element, elements.TextElement); is(row, text_editor.ShownRow); is(left, Number)
	--: returns()
	if row.discriminator == "fold" then
		local label = text_layouts.new(row.lines == 1 and "1 unchanged line" or ("%d unchanged lines"):format(row.lines), { fonts = text_element.style.fonts, size = text_element.style.size })
		local color = text_element.line_number_color or text_element.color
		local y, aside = row.y + row.h / 2, get_text_view_state(node).base_text_column
		if aside then left = aside.text_x end
		display_list:fill(0, y, max(0, left - 4), 1, color)
		display_list:fill(left + label.width + 4, y, max(0, node.width - left - label.width - 4), 1, color)
		display_list:text(label, left, row.y + (row.h - label.height) / 2, color, nil, text_element.text_halo)
		return
	end
	local aside, quiet = get_text_view_state(node).base_text_column, text_element.line_number_color
	if aside then left = aside.text_x end
	local minus, layout, wanted = get_sign_layout(text_element.style, "−"), row.removed_text_layout.viewport_layout, text_element.highlight_colors
	local colors = wanted and text_element.editor and text_element.editor:row_colors(row, wanted) or {}
	for i = row.first_line_index, row.last_line_index do
		local line = layout.lines[i]
		if line and aside and quiet and line.rstart == 0 and not line.par.is_continued then
			draw_line_number(display_list, text_element, row.number + row.removed_text_layout:line_number(line.start) - 1, left, row.y + line.top, line.ascent, quiet)
		end
		if line then
			display_list:text_line(layout, line, line.x + left, row.y + line.top, text_element.color, nil, colors[i], text_element.text_halo)
			display_list:text(minus, compute_sign_x(text_element, minus, left), row.y + line.top, text_element.color, nil, text_element.text_halo)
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
	local at = 0
	if kind == "mistake" then
		local points = {} --: is(points, List(Number))
		local is_up = false
		while at < width do
			points[#points + 1], points[#points + 2] = x + at, y + (is_up and 0 or 2.5)
			at, is_up = at + 2.5, not is_up
		end
		points[#points + 1], points[#points + 2] = x + width, y + (is_up and 0 or 2.5)
		return display_list:stroke(points, 1.25, color)
	end
	local long, step = 5, 8
	if kind == "hint" then long, step = 2, 5 end
	while at < width do
		display_list:fill(x + at, y, min(long, width - at), 2, color)
		at = at + step
	end
end

-- Draws the signs for folded lines, and for lines that can be folded while the pointer is over the text. inside: receives what is drawn
-- within the lines. list: receives the signs beside the lines.
local function draw_fold_signs(display_list, inside, node, text_element, on, first, last, left, gutter)
	--: is(inside, display_lists.DisplayList); is(gutter, Number)
	--: is(display_list, display_lists.DisplayList); is(node, Node); is(text_element, elements.TextElement); is(on, text_editor.Editor); is(first, Number); is(last, Number)
	--: is(left, Number)
	--: returns()
	local folding, is_over = on.folding, node.tree_state.hovered_path == node.path
	if not folding or not is_over and #folding.folded == 0 then return end
	local quiet = text_element.line_number_color or text_element.color
	local top, height = on:foldable(first, last)
	if is_over and top and height then inside:fill(left, top, node.width - left, height, text_element.color % 0x1000000 + 0x18000000) end
	for _, fold_mark in ipairs(on:fold_marks(first, last)) do
		if fold_mark.is_folded then
			local dots = get_sign_layout(text_element.style, "⋯")
			-- One eighth of the text color, so that it's visible on every background.
			inside:round_rect(fold_mark.x + left, fold_mark.y + 1, fold_mark.w, fold_mark.h - 2, 3, text_element.color % 0x1000000 + 0x20000000)
			inside:text(dots, fold_mark.x + left + (fold_mark.w - dots.width) / 2, fold_mark.y, text_element.color, nil, text_element.text_halo)
		end
		if fold_mark.is_folded or is_over then
			local sign_layout = get_sign_layout(text_element.style, fold_mark.is_folded and "▸" or "▾")
			display_list:text(sign_layout, compute_sign_x(text_element, sign_layout, gutter), fold_mark.top, quiet, nil, text_element.text_halo)
		end
	end
end

-- The marks beside lines that differ from an earlier version. They differ in shape as well as in color: a solid line for added lines, a
-- dashed one for changed lines, and a horizontal one where lines were removed.
local CHANGE_MARK_WIDTH_PX, CHANGE_MARK_DASH_PX, CHANGE_MARK_GAP_PX = 3, 5, 3
local function draw_change_marks(display_list, text_element, on, first, last, gutter)
	--: is(display_list, display_lists.DisplayList); is(text_element, elements.TextElement); is(on, text_editor.Editor); is(first, Number); is(last, Number); is(gutter, Number)
	--: returns()
	local by_kind = code_colors.get_change_mark_colors(text_element.color)
	-- Between the line numbers and the signs for folding. Without line numbers, in the space beside the text.
	local x = gutter > 0 and gutter - get_line_number_gap(text_element.style) + 1 or -2 * CHANGE_MARK_WIDTH_PX
	for _, change_mark in ipairs(on:change_marks(first, last)) do
		if change_mark.change_category == "removed" then display_list:fill(x, max(0, change_mark.y - 1), 3 * CHANGE_MARK_WIDTH_PX, 2, by_kind.removed)
		elseif change_mark.change_category == "added" then display_list:fill(x, change_mark.y, CHANGE_MARK_WIDTH_PX, change_mark.h, by_kind.added)
		else
			local at = 0
			while at < change_mark.h do
				display_list:fill(x, change_mark.y + at, CHANGE_MARK_WIDTH_PX, min(CHANGE_MARK_DASH_PX, change_mark.h - at), by_kind.changed)
				at = at + CHANGE_MARK_DASH_PX + CHANGE_MARK_GAP_PX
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

local function draw_token_backgrounds(display_list, text_element, on, first, last, left)
	--: is(display_list, display_lists.DisplayList); is(text_element, elements.TextElement); is(on, text_editor.Editor); is(first, Number); is(last, Number); is(left, Number)
	--: returns()
	if not on.tokens then return end
	local fill, line = code_colors.get_token_colors(text_element.color)
	local whole, names = on:token_boxes(first, last)
	for _, r in ipairs(whole) do display_list:round_rect(r.x + left - TOKEN_MARGIN_PX, r.y + 1, r.w + 2 * TOKEN_MARGIN_PX, r.h - 2, TOKEN_CORNER_RADIUS_PX, fill, 1, line) end
	for _, rect in ipairs(names) do display_list:round_rect(rect.x + left - TOKEN_MARGIN_PX, rect.y + 1, rect.w + TOKEN_MARGIN_PX, rect.h - 2, TOKEN_CORNER_RADIUS_PX, fill) end
end

-- Draws the lines of a text from top to bottom. Texts can have any length, so it only draws the part that the node's text_view_state
-- contains.
local function draw_visible_lines(display_list, node, text_element, on)
	--: is(display_list, display_lists.DisplayList)
	--: is(node, Node)
	--: is(text_element, elements.TextElement)
	--: is(on, text_editor.Editor)
	--: returns()
	local layout, text_view_state = on.layout, get_text_view_state(node)
	local shown = on:visible(max(0, text_view_state.first_drawn_y), max(0, text_view_state.last_drawn_y))
	local left = -text_view_state.hidden_start_width
	-- Where the text starts if it isn't scrolled sideways. If it's scrolled, the lines are clipped there.
	local gutter, beside = left + (text_view_state.horizontal_scroll_position or 0), display_list
	if text_view_state.horizontal_scroll_position then display_list = display_lists.new() end
	local display_options = text_element.display_options
	local changes, aside = shown.changes, text_view_state.base_text_column
	local changed_text_x = aside and aside.changed_text_x or 0
	if changes then
		local mild = code_colors.get_diff_background_colors(text_element.color)
		for _, r in ipairs(changes.added) do display_list:fill(changed_text_x, r.y, node.width - changed_text_x, r.h, mild.added) end
		for _, rect in ipairs(changes.added_word_rects) do display_list:fill(rect.x + left, rect.y, rect.w, rect.h, mild.added_words) end
		for _, row in ipairs(changes.rows) do draw_removed_row_background(display_list, node, row, left, mild) end
		draw_selection(display_list, text_element, changes.base_selection, aside and aside.text_x or 0)
		for _, row in ipairs(changes.rows) do draw_removed_row(display_list, node, text_element, row, left) end
	end
	draw_token_backgrounds(display_list, text_element, on, shown.first, shown.last, left)
	if on.search_match_provider then
		local search_match_background_color = code_colors.get_search_match_background_color(text_element.color)
		for _, rect in ipairs(on:found_boxes(shown.first, shown.last)) do display_list:fill(rect.x + left, rect.y, rect.w, rect.h, search_match_background_color) end
	end
	if display_options and display_options.has_selection_match_highlights then
		local selection_match_background_color = code_colors.get_selection_match_background_color(text_element.color)
		for _, rect in ipairs(on:same_boxes(shown.first, shown.last)) do display_list:fill(rect.x + left, rect.y, rect.w, rect.h, selection_match_background_color) end
	end
	if display_options and display_options.has_indentation_guides and not aside then
		local faint = code_colors.get_faint_color(text_element.color)
		for _, rect in ipairs(on:guides(shown.first, shown.last)) do display_list:fill(floor(rect.x + left), rect.y, rect.w, rect.h, faint) end
	end
	draw_selection(display_list, text_element, shown.pair, left)
	draw_selection(display_list, text_element, shown.selection, left)
	local wanted = text_element.highlight_colors
	local colors = wanted and on:colors(shown.first, shown.last, wanted) or nil
	for i = shown.first, shown.last do
		local line = layout.lines[i]
		if line then display_list:text_line(layout, line, line.x + left, line.top, text_element.color, nil, colors and colors[i], text_element.text_halo) end
		local same = changes and changes.unchanged_lines_by_index and changes.unchanged_lines_by_index[i]
		if line and aside and same then
			display_list:text_line(layout, line, line.x + aside.text_x, line.top, text_element.color, nil, wanted and on:same_colors(i, same.base_byte_delta, wanted) or nil, text_element.text_halo)
			if text_element.line_number_color and line.rstart == 0 and not line.par.is_continued then draw_line_number(display_list, text_element, same.number, aside.text_x, line.top, line.ascent, text_element.line_number_color) end
		end
	end
	if display_options and display_options.has_visible_whitespace then
		local quiet = set_sign_opacity(text_element.color)
		for _, rect in ipairs(on:blanks(shown.first, shown.last)) do
			local y = rect.y + rect.h / 2
			if rect.is_tab then
				local to = rect.x + left + max(4, rect.w - 3)
				display_list:stroke({ rect.x + left + 2, y, to, y }, 1, quiet)
				display_list:stroke({ to - 3, y - 3, to, y, to - 3, y + 3 }, 1, quiet)
			else display_list:round_rect(rect.x + left + rect.w / 2 - 1, y - 1, 2, 2, 1, quiet) end
		end
	end
	for _, r in ipairs(shown.underline) do display_list:fill(r.x + left, r.y + r.h - 2, r.w, 1, text_element.color) end
	for _, r in ipairs(shown.highlight) do display_list:fill(r.x + left, r.y + r.h - 3, r.w, 2, text_element.color) end
	local color = text_element.caret_color
	if color and node.tree_state.is_window_active and node.tree_state.focused_path == node.path then
		for _, caret in ipairs(on:carets()) do draw_caret(display_list, text_element, caret.x + left, caret.y, caret.h, color) end
	end
	draw_drop_position(display_list, node, text_element, on, left)
	if changes then
		local plus = get_sign_layout(text_element.style, "+")
		for _, r in ipairs(changes.added) do display_list:text(plus, compute_sign_x(text_element, plus, left), r.y, text_element.color, nil, text_element.text_halo) end
	end
	draw_fold_signs(beside, display_list, node, text_element, on, shown.first, shown.last, left, gutter)
	if on.differs then draw_change_marks(beside, text_element, on, shown.first, shown.last, gutter) end
	if on.help then
		local by_kind = code_colors.get_problem_colors(text_element.color)
		for _, problem_mark in ipairs(on:problem_marks(shown.first, shown.last)) do
			for _, rect in ipairs(problem_mark.text_rects) do draw_problem_underline(display_list, problem_mark.problem_severity, rect.x + left, rect.y + rect.h - 3, rect.w, by_kind[problem_mark.problem_severity] or text_element.color) end
		end
		for _, folded_problem in ipairs(on:folded_problems(shown.first, shown.last)) do draw_problem_underline(display_list, folded_problem.problem_severity, folded_problem.fold_mark.x + left, folded_problem.fold_mark.y + folded_problem.fold_mark.h - 3, folded_problem.fold_mark.w, by_kind[folded_problem.problem_severity] or text_element.color) end
	end
	if beside ~= display_list then beside:group(display_list, { clip_shape = { x = gutter - CARET_WIDTH_PX, y = max(0, text_view_state.first_drawn_y), width = max(0, node.width - gutter + CARET_WIDTH_PX), height = max(0, text_view_state.last_drawn_y - max(0, text_view_state.first_drawn_y)), corner_radius = 0 } }) end
	local quiet, parts = text_element.line_number_color, on.virtualized_layout
	if not quiet or not parts then return end
	local first, own = layout.lines[shown.first], text_element.caret_color and parts:line_number(on.edited_text.caret) or 0
	local number = first and parts:line_number(first.start) or 1
	for i = shown.first, shown.last do
		local line, before = layout.lines[i], layout.lines[i - 1]
		if line and not line.par.is_continued and (not before or before.par ~= line.par) and line.rstart == 0 then
			local is_own = number == own and node.tree_state.focused_path == node.path
			draw_line_number(beside, text_element, number, gutter, line.top, line.ascent, is_own and text_element.color or quiet)
		end
		local below = layout.lines[i + 1]
		if below and not below.par.is_continued and line and below.par ~= line.par then number = below.par.skipped > 0 and parts:line_number(below.start) or number + 1 end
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
			local by_line = text_editor.color_lines(layout.lines, 1, #layout.lines, highlighted_ranges, 0, colors)
			for i, line in ipairs(layout.lines) do display_list:text_line(layout, line, line.x, line.top, text_element.color, nil, by_line[i], text_element.text_halo) end
		elseif #layout.lines > 0 then display_list:text(layout, 0, 0, text_element.color, nil, text_element.text_halo) end
		return
	end
	if editor.edited_text.multiline then return draw_visible_lines(display_list, node, text_element, editor) end
	local x, y, height = editor:caret_rect()
	local room, text_view_state = max(0, node.width - CARET_WIDTH_PX), get_text_view_state(node)
	local slide = text_view_state.hidden_start_width
	if layout.width <= room then
		-- The whole text fits, so align it to the side where reading starts.
		slide = node.tree_state.person.is_right_to_left and layout.width - room or 0
	else
		slide = max(0, min(slide, layout.width - room))
		if x then slide = max(x - room, min(slide, x)) end
	end
	text_view_state.hidden_start_width = slide
	local shown = editor:visible(0, huge)
	draw_token_backgrounds(display_list, text_element, editor, shown.first, shown.last, -slide)
	draw_selection(display_list, text_element, shown.selection, -slide)
	display_list:text(layout, -slide, 0, text_element.color, nil, text_element.text_halo)
	for _, r in ipairs(shown.underline) do display_list:fill(r.x - slide, r.y + r.h - 2, r.w, 1, text_element.color) end
	for _, r in ipairs(shown.highlight) do display_list:fill(r.x - slide, r.y + r.h - 3, r.w, 2, text_element.color) end
	if x and y and height and text_element.caret_color and node.tree_state.is_window_active and node.tree_state.focused_path == node.path then
		draw_caret(display_list, text_element, x - slide, y, height, text_element.caret_color)
	end
	draw_drop_position(display_list, node, text_element, editor, -slide)
end

-- Stores where a node is drawn, and marks its old and new area to be drawn again if necessary.
-- list: the content of the node. It can extend beyond its box, for example with shadows.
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

local function create_drawing_pass(leaves, whole)
	--: is(leaves, List(PlacedDisplayList))
	--: is(whole, Boolean)
	--: returns(DrawingPass)
	local later, last = {}, {}
	--: is(later, List(DeferredNode))
	--: is(last, List(DeferredNode))
	return { placed_lists = leaves, nodes_with_effects = later, nodes_drawn_last = last, is_one_picture = whole, rounded_clip = nil }
end

-- Returns the display list of a node at x, y, clipped by the rounded corners around it. Most drawings aren't near any.
local function clip_to_rounded_corners(node, list, corners, x, y)
	--: is(node, Node)
	--: is(list, display_lists.DisplayList)
	--: is(corners, Optional(RoundedClip))
	--: is(x, Number)
	--: is(y, Number)
	--: returns(display_lists.DisplayList)
	local display_list, cuts, n = list, node.clipped_drawings, 0
	while corners do
		local left, top, width, height, round = corners.x - x, corners.y - y, corners.width, corners.height, min(corners.corner_radius_px, corners.width / 2, corners.height / 2)
		if (display_list.x0 < left + round or display_list.x1 > left + width - round) and (display_list.y0 < top + round or display_list.y1 > top + height - round) then
			n, cuts = n + 1, cuts or {}
			--: is(cuts, List(ClippedDrawing))
			local clipped_drawing = cuts[n]
			if not clipped_drawing or clipped_drawing.unclipped_list ~= display_list or clipped_drawing.x ~= left or clipped_drawing.y ~= top or clipped_drawing.width ~= width or clipped_drawing.height ~= height or clipped_drawing.corner_radius_px ~= round then
				local made = display_lists.new()
				made:group(display_list, { clip_shape = { x = left, y = top, width = width, height = height, corner_radius = round } })
				clipped_drawing = { unclipped_list = display_list, x = left, y = top, width = width, height = height, corner_radius_px = round, clipped_list = made }
				--: is(clipped_drawing, ClippedDrawing)
				cuts[n] = clipped_drawing
				if node.drawn_position then add_damage(node.tree_state, node.drawn_position) end
			end
			display_list = clipped_drawing.clipped_list
		end
		corners = corners.enclosing_clip
	end
	if cuts then
		if #cuts > n and node.drawn_position then add_damage(node.tree_state, node.drawn_position) end
		for i = #cuts, n + 1, -1 do cuts[i] = nil end
	end
	node.clipped_drawings = n > 0 and cuts or nil
	return display_list
end

-- Adds the drawings of a node to on.placed_lists, from back to front.
-- owner: the nearest element with a `control`, which can be the node itself.
-- x, y: the origin of the parent, in the UI or in the picture that it's part of. x0 to y1: the visible area, in device pixels.
-- now: true when a deferred node is drawn.
local function collect_drawings(tree_state, drawing_pass, node, owner, x, y, x0, y0, x1, y1, now)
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
	--: is(now, Boolean)
	--: returns()
	if node.y == -huge then return mark_hidden(tree_state, node) end
	local element, scale = node.element, tree_state.scale
	if not now and element.discriminator == "group" and (element.effects or element.is_drawn_last) then
		local later = element.is_drawn_last and drawing_pass.nodes_drawn_last or drawing_pass.nodes_with_effects
		later[#later + 1] = { node = node, owner = owner, rounded_clip = drawing_pass.rounded_clip, x = x, y = y, clip_left_px = x0, clip_top_px = y0, clip_right_px = x1, clip_bottom_px = y1 }
		return
	end
	if element.control then owner = node elseif is_merged_with_inner_control(element) then owner = find_outermost_control_element(node) or owner end
	x, y = x + node.x, y + node.y
	node.drawn_x, node.drawn_y = x, y
	local a, b, c, d = x0, y0, x1, y1
	if clips_its_content(element) then
		local border = element.discriminator == "group" and element.clip_border and element.clip_border.border_width_px or 0
		local left, width, around = x + border, node.width - 2 * border, node.view_state and node.parent

		-- What extends beyond the sides of a view, such as the shadows of its items, is visible up to the edge of the view's parent.
		if around then
			local off = node.x
			while around.element.discriminator == "part" and around.parent do around, off = around.parent, off + around.x end
			left, width = x - off, around.width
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
		local part = nil
		--: is(part, Optional(controls.Box))
		local is_parted = element.discriminator == "drawing" and element.needs_visible_box == true
		if is_parted then
			local left, top = max(0, x0 / scale - x), max(0, y0 / scale - y)
			local before = node.visible_box
			part = { x = left, y = top, width = max(0, min(node.width, x1 / scale - x) - left), height = max(0, min(node.height, y1 / scale - y) - top) }
			if not before or before.x ~= part.x or before.y ~= part.y or before.width ~= part.width or before.height ~= part.height then node.display_list = nil end
			node.visible_box = part
		end
		local display_list = node.display_list
		local fresh = not display_list
		if not display_list then
			display_list = display_lists.new()
			if element.discriminator == "text" then draw_text(display_list, node, element) else
				local status = compute_drawing_status(tree_state, owner)
				if part then status.visible_box, status.pixels_per_unit = part, scale end
				element.draw(display_list, node.width, node.height, element.draw_arguments, status)
			end
			node.display_list = display_list
		end
		if not drawing_pass.is_one_picture then update_drawn_position(tree_state, node, x, y, fresh, display_list) end
		-- The marks beside changed lines are in the space around the text, unless its left edge is clipped by something else.
		local has_marks = element.discriminator == "text" and element.editor ~= nil and element.editor.differs ~= nil
		if has_marks and x0 == floor(x * scale + 0.5) then x0 = x0 - ceil(2 * CHANGE_MARK_WIDTH_PX * scale) end
		local placed_lists = drawing_pass.placed_lists
		placed_lists[#placed_lists + 1] = { x = x, y = y, display_list = clip_to_rounded_corners(node, display_list, drawing_pass.rounded_clip, x, y), clip_left_px = x0, clip_top_px = y0, clip_right_px = x1, clip_bottom_px = y1 }
	else
		-- The view itself can become visible, and its unchanged content doesn't report that.
		if node.view_state and not drawing_pass.is_one_picture then update_drawn_position(tree_state, node, x, y, false) end
		local clip, corners = element.discriminator == "group" and element.clip_border, drawing_pass.rounded_clip
		local inside = corners
		if clip and clip.corner_radius_px > 0 then
			local made = { x = x + clip.border_width_px, y = y + clip.border_width_px, width = node.width - 2 * clip.border_width_px, height = node.height - 2 * clip.border_width_px, corner_radius_px = clip.corner_radius_px, enclosing_clip = corners }
			--: is(made, RoundedClip)
			inside = made
		end
		for _, child in ipairs(node.children) do
			if child.element.discriminator == "drawing" then drawing_pass.rounded_clip = corners else drawing_pass.rounded_clip = inside end
			if get_overlay_placement(child.element) then
				-- Overlays are drawn at the end.
			elseif clip and child.element.discriminator == "drawing" then collect_drawings(tree_state, drawing_pass, child, owner, x, y, a, b, c, d, false)
			else collect_drawings(tree_state, drawing_pass, child, owner, x, y, x0, y0, x1, y1, false) end
		end
		local framed = node.view_state and node.view_state.selection_frame
		if framed then drawing_pass.placed_lists[#drawing_pass.placed_lists + 1] = { x = x, y = y, display_list = framed.display_list, clip_left_px = x0, clip_top_px = y0, clip_right_px = x1, clip_bottom_px = y1 } end
		drawing_pass.rounded_clip = corners
	end
end

-- Returns the transformation for the rotation and scale of a group, around the center of a box of this size, or nil if it has none.
local function compute_effect_transform(as, width, height)
	--: is(as, elements.GroupEffects)
	--: is(width, Number)
	--: is(height, Number)
	if not as.rotation_radians and not as.scale then return nil end
	return display_lists.create_rotation_scale_affine(width / 2, height / 2, as.rotation_radians or 0, as.scale or 1, as.scale or 1)
end

local function compute_clip_shape(clip_shape, width, height)
	--: is(clip_shape, style_sheets.ClipShape)
	--: is(width, Number)
	--: is(height, Number)
	--: returns(shapes.Shape)
	if clip_shape.discriminator == "round" then return { x = 0, y = 0, width = width, height = height, corner_radius = clip_shape.corner_radius_rem }
	elseif clip_shape.discriminator == "ellipse" then return { x = 0, y = 0, width = width, height = height, corners = { width / 2, height / 2, width / 2, height / 2, width / 2, height / 2, width / 2, height / 2 } } end
	local contour = {}
	--: is(contour, harfbuzz.Contour)
	for i, p in ipairs(clip_shape.points) do
		local point = { p[1] * width, p[2] * height, 1 }
		--: is(point, harfbuzz.Point)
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
		local two = b[i]
		if not two or placed_display_list.display_list ~= two.display_list or placed_display_list.x ~= two.x or placed_display_list.y ~= two.y or placed_display_list.clip_left_px ~= two.clip_left_px or placed_display_list.clip_top_px ~= two.clip_top_px or placed_display_list.clip_right_px ~= two.clip_right_px
			or placed_display_list.clip_bottom_px ~= two.clip_bottom_px then return false end
	end
	return true
end

-- The maximum extent of a picture in each direction, in device pixels.
local MAX_PICTURE_EXTENT_PX = 1e6

local draw_deferred_nodes

-- Draws a node as one picture with positions relative to it, so that it doesn't have to be drawn again when it moves.
local function collect_picture(tree_state, drawing_pass, deferred_node, as)
	--: is(tree_state, TreeState)
	--: is(drawing_pass, DrawingPass)
	--: is(deferred_node, DeferredNode)
	--: is(as, elements.GroupEffects)
	--: returns()
	local node, scale, leaves = deferred_node.node, tree_state.scale, {}
	--: is(leaves, List(PlacedDisplayList))
	local x, y, width, height = deferred_node.x + node.x, deferred_node.y + node.y, node.width, node.height
	local inner = create_drawing_pass(leaves, true)
	collect_drawings(tree_state, inner, node, deferred_node.owner, -node.x, -node.y, -MAX_PICTURE_EXTENT_PX, -MAX_PICTURE_EXTENT_PX, MAX_PICTURE_EXTENT_PX, MAX_PICTURE_EXTENT_PX, true)
	draw_deferred_nodes(tree_state, inner)
	node.drawn_x, node.drawn_y = x, y
	local previous_picture, display_list = node.picture, node.display_list
	local backdrop, root = as.backdrop, node
	while backdrop and root.parent do root = root.parent end
	local fresh = not previous_picture or not display_list or not are_placed_lists_equal(previous_picture.leaves, leaves) or previous_picture.w ~= width or previous_picture.h ~= height or previous_picture.high ~= root.height
	if fresh or not display_list then
		local inside = display_lists.new()
		if backdrop then
			local all, moved = display_lists.new(), display_lists.new()
			backdrop.draw(all, root.width, root.height, backdrop.draw_arguments, compute_drawing_status(tree_state, nil))
			moved:group(all, { translation_x = -x, translation_y = -y })
			inside:group(moved, { clip_shape = { x = 0, y = 0, width = width, height = height } })
		end
		for _, leaf in ipairs(leaves) do
			local into, some = inside, leaf.clip_left_px > -MAX_PICTURE_EXTENT_PX or leaf.clip_top_px > -MAX_PICTURE_EXTENT_PX or leaf.clip_right_px < MAX_PICTURE_EXTENT_PX or leaf.clip_bottom_px < MAX_PICTURE_EXTENT_PX
			if some then into = display_lists.new() end
			into:group(leaf.display_list, { translation_x = leaf.x, translation_y = leaf.y })
			if some then
				inside:group(into, { clip_shape = { x = leaf.clip_left_px / scale, y = leaf.clip_top_px / scale, width = (leaf.clip_right_px - leaf.clip_left_px) / scale, height = (leaf.clip_bottom_px - leaf.clip_top_px) / scale } })
			end
		end
		display_list = display_lists.new()
		display_list:group(inside, { transform = compute_effect_transform(as, width, height), opacity = as.opacity, blend_mode = as.blend_mode, clip_shape = as.clip_shape and compute_clip_shape(as.clip_shape, width, height) })
		node.display_list, node.picture = display_list, { leaves = leaves, w = width, h = height, high = root.height }
	end
	if not drawing_pass.is_one_picture then update_drawn_position(tree_state, node, x, y, fresh, display_list) end
	local placed_display_lists = drawing_pass.placed_lists
	placed_display_lists[#placed_display_lists + 1] = { x = x, y = y, display_list = clip_to_rounded_corners(node, display_list, deferred_node.rounded_clip, x, y), clip_left_px = deferred_node.clip_left_px, clip_top_px = deferred_node.clip_top_px, clip_right_px = deferred_node.clip_right_px, clip_bottom_px = deferred_node.clip_bottom_px }
end

function draw_deferred_nodes(tree_state, drawing_pass)
	--: is(tree_state, TreeState)
	--: is(drawing_pass, DrawingPass)
	--: returns()
	for _, l in ipairs(drawing_pass.nodes_with_effects) do
		local group_effects = get_group_effects(l.node.element)
		if group_effects then collect_picture(tree_state, drawing_pass, l, group_effects) end
	end
	for _, l in ipairs(drawing_pass.nodes_drawn_last) do
		local alone, group_effects = create_drawing_pass(drawing_pass.placed_lists, drawing_pass.is_one_picture), get_group_effects(l.node.element)
		alone.rounded_clip = l.rounded_clip
		if group_effects then collect_picture(tree_state, alone, l, group_effects) else collect_drawings(tree_state, alone, l.node, l.owner, l.x, l.y, l.clip_left_px, l.clip_top_px, l.clip_right_px, l.clip_bottom_px, true) end
		draw_deferred_nodes(tree_state, alone)
	end
end

-- Updates the UI. Returns its whole content as one display list, and the areas in device pixels that differ from the previous one. Returns
-- nil and an empty list if nothing has changed.
function UI:create_frame()
	--: returns(Optional(display_lists.DisplayList), List(regions.PixelBounds))
	self:update()
	place_overlays(self)
	local tree_state, rects, leaves = self.tree_state, {}, {}
	--: is(rects, List(regions.PixelBounds))
	--: is(leaves, List(PlacedDisplayList))
	if not tree_state.is_redraw_needed then return nil, rects end
	local width, height, scale = ceil(self.width * tree_state.scale), ceil(self.height * tree_state.scale), tree_state.scale
	local drawing_pass = create_drawing_pass(leaves, false)
	collect_drawings(tree_state, drawing_pass, self.root, nil, 0, 0, 0, 0, width, height, false)
	draw_deferred_nodes(tree_state, drawing_pass)
	for _, top in ipairs(tree_state.overlays) do
		local owner, over = top.parent, create_drawing_pass(leaves, false)
		while owner and not owner.element.control do owner = owner.parent end
		collect_drawings(tree_state, over, top, owner, 0, 0, 0, 0, width, height, false)
		draw_deferred_nodes(tree_state, over)
	end
	for _, r in ipairs(regions.clip_to_size(tree_state.damage_rects, width, height)) do rects[#rects + 1] = r end
	local all = display_lists.new()
	for _, leaf in ipairs(leaves) do
		local x, y = leaf.x, leaf.y
		all:group(leaf.display_list, { translation_x = x, translation_y = y, clip_rect = { x = leaf.clip_left_px / scale - x, y = leaf.clip_top_px / scale - y, width = (leaf.clip_right_px - leaf.clip_left_px) / scale, height = (leaf.clip_bottom_px - leaf.clip_top_px) / scale } })
	end
	tree_state.damage_rects, tree_state.damage_rect_count, tree_state.is_redraw_needed = {}, 0, false
	return all, rects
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
	set_scroll_anchor(node, view_state, key, view_state.scroll_anchor.item_index, offset - dy, x and x - (dx or 0) * (self.tree_state.person.is_right_to_left and -1 or 1))
	view_state.stays_at_end = dy > 0 and node.element.discriminator == "view" and node.element.single_element ~= nil and view_state.scroll_anchor.item_offset_px > offset - dy + 0.5
	if dx and dx ~= 0 then
		for long in pairs(self.tree_state.long_text_nodes) do
			local on = self.tree_state.nodes_by_path[long.path] == long and is_node_inside(long, node) and get_long_text_editor(long.element)
			if on and scroll_text_sideways(long, on, (get_text_view_state(long).horizontal_scroll_position or 0) + dx) then return true end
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
	local above, last = path:match("^(.*)/([^/]*)$")
	local view = above and by_path[above]
	local element = view and view.element
	if not view or not element or not last or element.discriminator ~= "view" then return false end
	local key = key_from_path_component(last)
	local _, there = element.item_source.find_index_of(key)
	if there then scroll_item_into_view(view, key) end
	return there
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
			local at = node.children[i]
			local what = at and describe_difference(at, child)
			if what then return what end
		end
	elseif previous_element.discriminator == "view" and element.discriminator == "view" then
		if previous_element.item_source ~= element.item_source or previous_element.create_item_element ~= element.create_item_element or previous_element.scrolling_layout ~= element.scrolling_layout or previous_element.scroll_position ~= element.scroll_position or previous_element.create_placeholder ~= element.create_placeholder
			or previous_element.scroll_bar_state ~= element.scroll_bar_state or previous_element.should_fit_content ~= element.should_fit_content or previous_element.reports_content_height ~= element.reports_content_height then
			return path .. ": what the view shows, or it is made in the part"
		end
		local single_element, at = element.single_element, node.children[1]
		if single_element and at then return describe_difference(at, single_element) end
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
	local found = {}
	--: is(found, List(String))
	for _, node in pairs(self.tree_state.nodes_by_path) do
		local element, child = node.element, node.children[1]
		local worked, what = pcall(function()
			return change_tracking.run_untracked(function()
				if element.discriminator == "part" and child then return describe_difference(child, element.create_element(element.argument)) or "" end
				if element.discriminator == "view" then return describe_view_difference(node, element) or "" end
				return ""
			end)
		end)
		if not worked then found[#found + 1] = node.path .. ": " .. what elseif what ~= "" then found[#found + 1] = what end
	end
	return found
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
local function point_to_picture_coordinates(whole, x, y)
	--: is(whole, Node)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(Number, Number)
	local group_effects = get_group_effects(whole.element)
	x, y = x - whole.drawn_x, y - whole.drawn_y
	local map = group_effects and compute_effect_transform(group_effects, whole.width, whole.height)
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
	local out = {} --: is(out, List(ElementBackground))
	local function walk(node)
		--: is(node, Node)
		--: returns()
		local element = node.element
		local round = element.discriminator == "drawing" and element.background_corner_radius or nil
		local box = round and compute_node_box(node)
		if round and box then out[#out + 1] = { x = box.x, y = box.y, width = box.width, height = box.height, corner_radius_px = round } end
		for _, child in ipairs(node.children) do walk(child) end
	end
	walk(self.root)
	return out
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
local function is_inside_clip_shape(whole, x, y)
	--: is(whole, Node)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(Boolean)
	local group_effects, width, height = get_group_effects(whole.element), whole.width, whole.height
	local clip_shape = group_effects and group_effects.clip_shape
	if not clip_shape then return true end
	if x < 0 or y < 0 or x >= width or y >= height then return false end
	if clip_shape.discriminator == "round" then
		local r = min(clip_shape.corner_radius_rem, width / 2, height / 2)
		local dx, dy = max(0, r - x, x - width + r), max(0, r - y, y - height + r)
		return dx * dx + dy * dy <= r * r
	elseif clip_shape.discriminator == "ellipse" then
		return (2 * x / width - 1) ^ 2 + (2 * y / height - 1) ^ 2 <= 1
	end
	local inside, before = false, clip_shape.points[#clip_shape.points]
	for _, point in ipairs(clip_shape.points) do
		if before then
			local ax, ay, bx, by = before[1] * width, before[2] * height, point[1] * width, point[2] * height
			if (ay > y) ~= (by > y) and x < (bx - ax) * (y - ay) / (by - ay) + ax then inside = not inside end
		end
		before = point
	end
	return inside
end

local function add_pictures(node, nodes, last)
	--: is(node, Node)
	--: is(nodes, List(Node))
	--: is(last, List(Node))
	--: returns()
	for _, child in ipairs(node.children) do
		local element = child.element
		if child.drawn_x ~= -huge and child.y ~= -huge and not get_overlay_placement(element) then
			if not get_group_effects(element) then add_pictures(child, nodes, last)
			elseif element.discriminator == "group" and element.is_drawn_last then last[#last + 1] = child
			else nodes[#nodes + 1] = child end
		end
	end
end

-- Returns the nodes in a node that are drawn as one picture, in drawing order, without nested ones.
local function list_pictures_in(node)
	--: is(node, Node)
	--: returns(List(Node))
	local nodes, last = {}, {}
	--: is(nodes, List(Node))
	--: is(last, List(Node))
	add_pictures(node, nodes, last)
	for _, one in ipairs(last) do nodes[#nodes + 1] = one end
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
	local at = { x = left, y = top, width = min(node.width, max(from_x, to_x) - x) - left, height = min(node.height, max(from_y, to_y) - y) - top } --: is(at, DrawnPosition)
	if at.width <= 0 or at.height <= 0 then return end
	local list = display_lists.new()
	list:fill(at.x, at.y, at.width, at.height, selection_frame.fill_color)
	local function outline(by, color)
		--: is(by, Number); is(color, Number)
		--: returns()
		local width, height = at.width - 2 * by, at.height - 2 * by
		if width <= 2 or height <= 2 then return end
		list:fill(at.x + by, at.y + by, width, 1, color)
		list:fill(at.x + by, at.y + by + height - 1, width, 1, color)
		list:fill(at.x + by, at.y + by + 1, 1, height - 2, color)
		list:fill(at.x + by + width - 1, at.y + by + 1, 1, height - 2, color)
	end
	outline(0, selection_frame.line_color)
	if selection_frame.inner_line_color then outline(1, selection_frame.inner_line_color) end
	view_state.selection_frame = { position = at, display_list = list }
	add_damage(tree_state, { x = x + at.x, y = y + at.y, width = at.width, height = at.height })
end

-- Returns whether the content of an element has something at this x (in the UI), at any height: a line of a text, a field, a view, or a
-- drawing of an element inside of it. The element's own drawings, such as its background, don't count.
function M.has_content_at_x(node, x)
	--: is(node, Node); is(x, Number)
	--: returns(Boolean)
	local function has(one)
		--: is(one, Node)
		--: returns(Boolean)
		if one.drawn_x == -huge or x < one.drawn_x or x >= one.drawn_x + one.width then return false end
		local element = one.element
		if element.discriminator == "view" then return true end
		if element.discriminator == "drawing" then return one.parent ~= node end
		if element.discriminator == "text" then
			if element.editor then return true end
			for _, line in ipairs(text_layout(one, element).lines) do
				if x >= one.drawn_x + line.x and x < one.drawn_x + line.x + line.width then return true end
			end
			return false
		end
		for _, child in ipairs(one.children) do if has(child) then return true end end
		return false
	end
	return has(node)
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
