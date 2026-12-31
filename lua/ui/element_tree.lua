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
	local typing = node.text_view_state
	if not typing then
		typing = { drop_byte_offset = nil, hidden_start_width = 0, horizontal_scroll_position = nil, base_text_column = nil, first_drawn_y = 0, last_drawn_y = 0, shown_caret_revision = nil }
		--: is(typing, TextViewState)
		node.text_view_state = typing
	end
	return typing
end

local function get_overlay_placement(el)
	--: is(el, elements.Element)
	--: returns(Optional(elements.OverlayPlacement))
	if el.discriminator == "group" then return el.overlay end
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
		local found = find_outermost_control_element(child)
		if found then return found end
	end
	return nil
end

local function is_merged_with_inner_control(el)
	--: is(el, elements.Element)
	--: returns(Boolean)
	return el.discriminator == "group" and el.is_merged_with_inner_control == true
end

local function is_hover_tracked(el)
	--: is(el, elements.Element)
	--: returns(Boolean)
	return el.discriminator == "group" and el.is_hover_tracked == true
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
local function add_damage(hub, at)
	--: is(hub, TreeState)
	--: is(at, DrawnPosition)
	--: returns()
	local damage, r = hub.damage_rects, device_rect_from_position(at, hub.scale)
	hub.damage_rect_count, hub.is_redraw_needed = hub.damage_rect_count + 1, true
	local all = damage[1]
	if hub.damage_rect_count < MAX_DAMAGE_RECT_COUNT or not all then return regions.add_rect(damage, r) end
	for i = #damage, 1, -1 do
		local d = damage[i]
		if d then all = { min(all[1], d[1]), min(all[2], d[2]), max(all[3], d[3]), max(all[4], d[4]) } end
		damage[i] = nil
	end
	damage[1] = { min(all[1], r[1]), min(all[2], r[2]), max(all[3], r[3]), max(all[4], r[4]) }
end

local function create_empty_node_list()
	local nodes = {}
	--: is(nodes, List(Node))
	return nodes
end

-- path: identifies the element. name: that of the nearest element with a name, which can be the node itself.
local function new_node(hub, parent, key, el)
	--: is(hub, TreeState)
	--: is(parent, Optional(Node))
	--: is(key, String)
	--: is(el, elements.Element)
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
	local node = setmetatable({ tree_state = hub, parent = parent, key = key, path = path, name = name, element = el, children = create_empty_node_list(),
		x = 0, y = 0, width = 0, height = 0, measured_for_width = -1, measured_for_height = -1, is_size_valid = false, min_content_width = -1, max_content_width = -1, text_layout = nil, display_list = nil,
		change_reader = nil, view_state = nil, text_view_state = nil, drawn_position = nil, picture = nil, clipped_drawings = nil, fill_number = 0, focus_path_before_overlay = nil, drawn_x = -huge, drawn_y = 0, visible_box = nil }, Node)
	--: is(node.visible_box, Optional(controls.Box))
	local before = hub.nodes_by_path[path]
	-- Usually, the old node is removed right after this. update() checks that.
	if before then hub.nodes_with_same_path[#hub.nodes_with_same_path + 1] = { older_node = before, newer_node = node } end
	hub.nodes_by_path[path] = node
	hub.node_count = hub.node_count + 1
	return node
end

local function get_group_effects(el)
	--: is(el, elements.Element)
	--: returns(Optional(elements.GroupEffects))
	if el.discriminator == "group" then return el.effects end
	return nil
end

local function get_clip_border(el)
	--: is(el, elements.Element)
	--: returns(Optional(elements.ClipBorder))
	if el.discriminator == "group" then return el.clip_border end
	return nil
end

local function fits_its_content(el)
	--: is(el, elements.Element)
	--: returns(Boolean)
	return el.discriminator == "view" and el.should_fit_content == true
end

-- Returns whether the height of the view's items can change the layout around the view.
local function affects_surrounding_layout(el)
	--: is(el, elements.Element)
	--: returns(Boolean)
	return el.discriminator == "view" and (el.should_fit_content or el.reports_content_height) == true
end

-- Marks a view to be filled again.
local function request_fill(node)
	--: is(node, Node)
	--: returns()
	local seen = node.view_state
	if not seen or seen.needs_fill then return end
	seen.needs_fill = true
	node.tree_state.views_to_fill[#node.tree_state.views_to_fill + 1] = node
end

-- Marks the size of a node as outdated, and those of its ancestors up to the next view whose size doesn't depend on its content.
local function invalidate_size(node)
	--: is(node, Node)
	--: returns()
	node.min_content_width, node.is_size_valid = -1, false
	if get_overlay_placement(node.element) then return end
	-- Continue even if an ancestor is already marked: the marking may have stopped at a view below it.
	local above = node.parent
	while above do
		local seen = above.view_state
		-- A view that is being filled measures its content anyway, so the sizes of its ancestors stay valid.
		if seen and seen.is_filling then return end
		if seen then
			request_fill(above)
			if not affects_surrounding_layout(above.element) then return end
		end
		above.is_size_valid, above.min_content_width = false, -1
		if get_overlay_placement(above.element) then return end
		above = above.parent
	end
end

-- Returns the innermost nested UI that contains the element at path, the path of its part, and the rest of the path inside of it.
local function find_nested_ui(hub, path)
	--: is(hub, TreeState)
	--: is(path, String)
	--: returns(Optional(elements.NestedUiContext), String, String)
	local found, at = nil, "" --: is(found, Optional(elements.NestedUiContext))
	for of, guest in pairs(hub.nested_ui_contexts_by_path) do
		if (not found or #of > #at) and text_operations.starts(path, of .. "/") then found, at = guest, of end
	end
	return found, at, path:sub(#at + 1)
end

-- Returns whether the element at path may get the focus when it requests it.
local function may_request_focus(hub, path)
	--: is(hub, TreeState)
	--: is(path, String)
	--: returns(Boolean)
	local guest, at = find_nested_ui(hub, path)
	return not guest or not guest.is_quiet or hub.focused_path ~= nil and text_operations.starts(hub.focused_path, at .. "/")
end

-- Adds a node to the groups that are drawn above everything else, or removes it.
local function set_overlay_listed(node, up)
	--: is(node, Node)
	--: is(up, Boolean)
	--: returns()
	local hub, tops = node.tree_state, {}
	--: is(tops, List(Node))
	for _, top in ipairs(hub.overlays) do
		if top ~= node then tops[#tops + 1] = top end
	end
	if up then tops[#tops + 1] = node end
	hub.overlays = tops
	local focus, is = hub.focused_path, node.element.control
	if up then
		node.focus_path_before_overlay = focus
		if is and is.is_modal then hub.opened_modal_overlay = node end
	-- If a submenu closes together with its parent menu, the parent has already restored the focus.
	elseif focus and node.focus_path_before_overlay and hub.nodes_by_path[node.focus_path_before_overlay] and is_node_inside(hub.nodes_by_path[focus], node) then
		hub.previous_focus_by_path[focus] = node.focus_path_before_overlay
	end
end

local function remove_node(node)
	--: is(node, Node)
	--: returns()
	local hub, seen = node.tree_state, node.view_state
	if get_overlay_placement(node.element) then set_overlay_listed(node, false) end
	if get_group_effects(node.element) then hub.picture_count = hub.picture_count - 1 end
	if node.change_reader then change_tracking.forget(node.change_reader) end
	if node.drawn_position then add_damage(hub, node.drawn_position) end
	local is_last = hub.nodes_by_path[node.path] == node
	if is_last then
		hub.nodes_by_path[node.path] = nil
		local guest, _, name = find_nested_ui(hub, node.path)
		if seen then
			if guest then guest.discard_state(name) else hub.ui_state:release_scroll_position(node.path) end
		end
	end
	hub.node_count = hub.node_count - 1
	node.parent = nil
	if seen then
		for _, child in pairs(seen.nodes_by_item_key) do remove_node(child) end
	else
		for _, child in ipairs(node.children) do remove_node(child) end
	end
	if is_last and node.element.discriminator == "part" then hub.nested_ui_contexts_by_path[node.path] = nil end
end

local function get_nested_ui_context(el)
	--: is(el, elements.Element)
	--: returns(Optional(elements.NestedUiContext))
	if el.discriminator == "part" then return el.nested_ui_context end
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
local function reuse_or_create_node(hub, parent, old, key, el)
	--: is(hub, TreeState)
	--: is(parent, Optional(Node))
	--: is(old, Optional(Node))
	--: is(key, String)
	--: is(el, elements.Element)
	--: returns(Node)
	if old and old.element.discriminator == el.discriminator and old.key == key and get_nested_ui_context(old.element) == get_nested_ui_context(el) then
		local before = old.element
		if before ~= el then
			old.element = el
			apply_element_change(old, before)
		end
		return old
	end
	if old then remove_node(old) end
	local node = new_node(hub, parent, key, el)
	apply_element_change(node, nil)
	return node
end

local function set_children(node, children)
	--: is(node, Node)
	--: is(children, List(elements.Element))
	--: returns()
	local old, nodes, changed = node.children, create_empty_node_list(), #children ~= #node.children
	local by_key = nil
	--: is(by_key, Optional(Map(String, Node)))
	for i, el in ipairs(children) do
		local key, before = el.key or UNNAMED_KEY_PREFIX .. i, old[i]
		if not before or before.key ~= key then
			changed = true
			if not by_key then
				by_key = {}
				for _, n in ipairs(old) do by_key[n.key] = n end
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
	for _, n in ipairs(old) do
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
	local el, hub, reader = node.element, node.tree_state, node.change_reader
	if el.discriminator ~= "part" then return end
	hub.is_redraw_needed = true
	if not reader then
		reader = change_tracking.reader(function() hub.parts_to_rebuild[#hub.parts_to_rebuild + 1] = node end)
		node.change_reader = reader
	end
	local result, error_message = change_tracking.track_reads(reader, function() return el.create_element(el.argument) end)
	-- The page isn't always the root, because a window puts a frame around it.
	local is_page = false --: is(is_page, Boolean)
	if result and result.discriminator == "part" then is_page = result.is_page_root == true and not find_nested_ui(hub, node.path .. "/") else end
	if is_page then hub.page_path = node.path end
	if not node.parent or is_page then hub.is_root_or_page_rebuilt = true end
	if not result then
		hub.errors[#hub.errors + 1] = node.path .. ": " .. (error_message or "")
		if node.children[1] then return end
		result = { discriminator = "drawing", draw = nothing, draw_arguments = {}, width = 0, height = 0 }
		--: is(result, elements.Element)
	end
	set_children(node, { result })
end

-- before: the state of the view when it had a different scroll position object.
local function initialize_view_state(node, at, before)
	--: is(node, Node)
	--: is(at, scroll_positions.ScrollPosition)
	--: is(before, Optional(ViewState))
	--: returns()
	local items = before and before.nodes_by_item_key or {}
	--: is(items, Map(String, Node))
	local seen = { item_height_estimates = item_height_estimates.new(), measured_width = -1, stays_at_end = false, anchored_style_sheet = nil, resize_count_when_sized = 0, max_overscroll_before = 0, max_overscroll_after = 0, is_content_held_in_place = false, is_filled_after_scrolling = false, nodes_by_item_key = items, scroll_anchor = at:get_scroll_anchor(), scroll_position = at, scroll_version = at.changes.version, first_index = 1, last_index = 0, first_index_before_reveal = nil,
		item_count = 0, fill_count = before and before.fill_count or 0, needs_fill = before ~= nil and before.needs_fill, is_filling = false, item_key_to_reveal = nil }
	--: is(seen, ViewState)
	node.view_state = seen
	node.change_reader = node.change_reader or change_tracking.reader(function()
		request_fill(node)
		if affects_surrounding_layout(node.element) then invalidate_size(node) end
	end)
end

-- Returns whether the drawing depends on the status of the control that it belongs to. Drawings receive this status, and fields show a
-- caret.
local function depends_on_control_state(el)
	--: is(el, elements.Element)
	--: returns(Boolean)
	return el.discriminator == "drawing" or el.discriminator == "text" and el.editor ~= nil
end

-- Marks the drawings that show the status of the element at path to be drawn again.
-- active: only those of the item with this key.
local function invalidate_control_state(hub, path, active)
	--: is(hub, TreeState)
	--: is(path, Optional(String))
	--: is(active, Optional(String))
	--: returns()
	local node = path and hub.nodes_by_path[path]
	if not node then return end
	hub.is_redraw_needed = true
	local function again(one)
		--: is(one, Node)
		--: returns()
		if depends_on_control_state(one.element) then one.display_list = nil end
		for _, child in ipairs(one.children) do
			if not child.element.control then again(child) end
		end
	end
	local items, is = node.view_state and node.view_state.nodes_by_item_key, node.element.control
	local key = active or is and is.active_item_key
	local item = items and key and items[key]
	if item then
		local owner = item
		while not owner.element.control and #owner.children == 1 do owner = owner.children[1] or owner end
		again(owner)
	end
	if active then return end
	again(node)
	local around = node.parent
	while around and not around.element.control do
		if is_merged_with_inner_control(around.element) then again(around) end
		around = around.parent
	end
end

local function apply_text_change(node, el, old)
	--: is(node, Node)
	--: is(el, elements.TextElement)
	--: is(old, Optional(elements.Element))
	--: returns()
	if not old or old.discriminator ~= "text" then return end
	local other = el.text ~= old.text or el.style ~= old.style or el.editor ~= old.editor or el.highlighted_ranges ~= old.highlighted_ranges
	if other or el.color ~= old.color or el.highlight_revision ~= old.highlight_revision or el.highlight_colors ~= old.highlight_colors or el.text_halo ~= old.text_halo then node.display_list = nil end
	if other or el.line_number_color ~= old.line_number_color or el.display_options ~= old.display_options or el.editor_revision ~= old.editor_revision or el.caret_color ~= old.caret_color or el.selection_color ~= old.selection_color or el.selection_outline_color ~= old.selection_outline_color then
		node.display_list = nil
		if el.editor and el.editor.edited_text.multiline then invalidate_size(node) end
	end
	if not other then return end
	node.text_layout = nil
	-- The size of a one-line field doesn't depend on its text.
	if not el.editor or el.editor ~= old.editor or el.style ~= old.style then invalidate_size(node) end
end

local function apply_drawing_change(node, el, old)
	--: is(node, Node)
	--: is(el, elements.DrawingElement)
	--: is(old, Optional(elements.Element))
	--: returns()
	if not old or old.discriminator ~= "drawing" then return end
	if el.width ~= old.width or el.height ~= old.height then invalidate_size(node) end
	if el.draw ~= old.draw or not are_draw_arguments_equal(el.draw_arguments, old.draw_arguments) then node.display_list = nil end
end

-- Returns whether two elements have the same content: a group lays out its children in the same way, a part is created in the same way, or
-- a view shows the same items.
local function is_content_unchanged(el, old)
	--: is(el, elements.Element)
	--: is(old, Optional(elements.Element))
	--: returns(Boolean)
	if not old then return false end
	if el.discriminator == "group" and old.discriminator == "group" then return el.layout_manager == old.layout_manager and el.min_width_px == old.min_width_px and el.empty_width_px == old.empty_width_px end
	if el.discriminator == "part" and old.discriminator == "part" then return el.create_element == old.create_element and el.argument == old.argument end
	if el.discriminator == "view" and old.discriminator == "view" then
		return el.create_item_element == old.create_item_element and el.item_source == old.item_source and el.scrolling_layout == old.scrolling_layout and el.should_fit_content == old.should_fit_content and el.reports_content_height == old.reports_content_height
	end
	return false
end

local function apply_view_change(node, el, old)
	--: is(node, Node)
	--: is(el, elements.ViewElement)
	--: is(old, Optional(elements.Element))
	--: returns()
	local is, seen, was = el.control, node.view_state, old and old.control
	local guest, _, name = find_nested_ui(node.tree_state, node.path)
	local spot = el.scroll_position or guest and guest.get_scroll_position(name) or node.tree_state.ui_state:get_scroll_position(node.path)
	if old and (affects_surrounding_layout(el) or affects_surrounding_layout(old)) and not is_content_unchanged(el, old) then invalidate_size(node) end
	local item = seen and seen.nodes_by_item_key.all
	if el.single_element and seen and item then
		local child = reuse_or_create_node(node.tree_state, node, item, "all", el.single_element)
		if child ~= item then seen.nodes_by_item_key.all, child.y, child.fill_number = child, huge, seen.fill_count end
	end
	if not seen or seen.scroll_position ~= spot then initialize_view_state(node, spot, seen) end
	seen = node.view_state
	if seen and is and was and was.active_item_key ~= is.active_item_key then
		-- The active item looks like a focused element, so draw the old and the new one again.
		invalidate_control_state(node.tree_state, node.path, was.active_item_key)
		invalidate_control_state(node.tree_state, node.path, is.active_item_key)
	end
	if seen and is and is.active_item_key and was and (was.active_item_key ~= is.active_item_key or was.scroll_request_id ~= is.scroll_request_id) then
		-- Store the first item now, because the view may be filled again before the item is revealed.
		seen.item_key_to_reveal, seen.first_index_before_reveal = is.active_item_key, seen.first_index
		for n, child in ipairs(node.children) do
			if child.y > -1 then
				seen.first_index_before_reveal = seen.first_index + n - 1
				break
			end
		end
	end
	-- A view that only moved keeps the user's scroll position. A new one scrolls to its active item.
	if seen and is and is.active_item_key and not was and (is.is_focus_requested or is.should_reveal_active_item) then seen.item_key_to_reveal = is.active_item_key end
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
function apply_element_change(node, old)
	--: is(node, Node)
	--: is(old, Optional(elements.Element))
	--: returns()
	local el, hub = node.element, node.tree_state
	local is = el.control
	if el.discriminator == "text" then
		apply_text_change(node, el, old)
	elseif el.discriminator == "drawing" then
		apply_drawing_change(node, el, old)
	elseif el.discriminator == "group" then
		if old and not is_content_unchanged(el, old) then invalidate_size(node) end
		if old and get_clip_border(old) ~= el.clip_border then hub.is_redraw_needed = true end
		if (el.overlay ~= nil) ~= (old ~= nil and get_overlay_placement(old) ~= nil) then set_overlay_listed(node, el.overlay ~= nil) end
		local before = old and get_group_effects(old)
		if not are_group_effects_equal(el.effects, before) then
			hub.picture_count, hub.is_redraw_needed = hub.picture_count + (el.effects and 1 or 0) - (before and 1 or 0), true
			if node.drawn_position then add_damage(hub, node.drawn_position) end
			-- The group isn't drawn as one picture anymore, or its effects have changed.
			node.drawn_position, node.display_list = nil, nil
		end
		set_children(node, el.children)
	elseif el.discriminator == "view" then
		apply_view_change(node, el, old)
	else
		local guest = el.nested_ui_context
		if guest then hub.nested_ui_contexts_by_path[node.path], guest.part_path = guest, node.path end
		if not is_content_unchanged(el, old) then rebuild_part(node) end
	end
	if is and is.is_focus_requested and hub.focused_path ~= node.path and may_request_focus(hub, node.path) then hub.requested_focus_path = node.path end
end

-- Returns the editor of a text element if the text can have several lines.
local function get_multiline_editor(el)
	--: is(el, elements.Element)
	--: returns(Optional(text_editor.Editor))
	if el.discriminator == "text" then return el.editor end
	return nil
end
local function get_long_text_editor(el)
	--: is(el, elements.Element)
	--: returns(Optional(text_editor.Editor))
	local on = get_multiline_editor(el)
	if on and on.edited_text.multiline then return on end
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
	local known = line_number_layouts_by_style[style]
	if not known or known.layout_count > 2000 then
		known = { layout_count = 0, layouts_by_number = {} }
		--: is(known, LineNumberLayouts)
	end
	local layout = known.layouts_by_number[number]
	if not layout then
		layout = text_layouts.new(("%d"):format(number), { fonts = style.fonts, size = style.size })
		known.layouts_by_number[number], known.layout_count = layout, known.layout_count + 1
		line_number_layouts_by_style[style] = known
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
local function compute_gutter_width(el, on)
	--: is(el, elements.TextElement)
	--: is(on, text_editor.Editor)
	--: returns(Number)
	local comparison = on.comparison
	if not el.line_number_color then return (comparison or on.folding) and get_line_number_gap(el.style) or 0 end
	local lines = (piece_tree.measured(on.edited_text.content, piece_tree.lines)[1] or 0) + 1
	if comparison then lines = max(lines, (piece_tree.measured(comparison.base, piece_tree.lines)[1] or 0) + 1) end
	-- In fonts whose digits differ in width, 8 is one of the widest. Reserve space for at least three digits, so that a short text doesn't
	-- move at every tenth line.
	return ceil(get_line_number_layout(el.style, tonumber(("8"):rep(max(3, #("%d"):format(lines)))) or 0).width) + get_line_number_gap(el.style)
end

-- A text and its base are shown side by side if there is space for this many letters per line in each column.
local MIN_COLUMN_WIDTH_IN_LETTERS = 80

-- Lays out a multiline text for the width w, beside its line numbers, and beside its base if there is enough space.
local function layout_long_text(node, el, on, w)
	--: is(node, Node); is(el, elements.TextElement); is(on, text_editor.Editor); is(w, Number)
	--: returns()
	local gutter, gap, typing, parts = compute_gutter_width(el, on), get_line_number_gap(el.style), get_text_view_state(node), on.virtualized_layout
	local half = floor((w - CARET_WIDTH_PX - gap) / 2)
	local is_beside = on.comparison ~= nil and parts ~= nil and half - gutter >= MIN_COLUMN_WIDTH_IN_LETTERS * parts.letter
	on:set_beside(is_beside, half + gap, gutter)
	local aside = { text_x = gutter, end_x = half, changed_text_x = half + gap } --: is(aside, BaseTextColumn)
	typing.base_text_column = is_beside and aside or nil
	typing.hidden_start_width = is_beside and -(half + gap + gutter) or -gutter
	if el.display_options and not el.display_options.should_wrap_lines and not on.comparison then
		typing.horizontal_scroll_position = typing.horizontal_scroll_position or 0
		typing.hidden_start_width = typing.horizontal_scroll_position - gutter
		return on:set_width(nil)
	end
	typing.horizontal_scroll_position = nil
	on:set_width(max(1, is_beside and half - gutter or w - CARET_WIDTH_PX - gutter))
end

-- Sizes ---------------------------------------------------------------------------

-- How much narrower than its preferred width a text can be before it wraps. Sums of widths have rounding errors.
local WRAP_TOLERANCE_PX = 0.01

local function text_layout(node, el)
	--: is(node, Node)
	--: is(el, elements.TextElement)
	--: returns(text_layouts.Layout)
	if el.editor then return el.editor.layout end
	local layout, marks = node.text_layout, el.highlighted_ranges
	if not layout then
		local emphasis = marks and {} or nil --: is(emphasis, Optional(List(text_layouts.Emphasis)))
		for _, highlighted_range in ipairs(marks or {}) do
			local kind = text_editor.named(code_colors.EMPHASIS_BY_NAME, highlighted_range.name)
			if kind and emphasis then emphasis[#emphasis + 1] = { start_byte = highlighted_range.from_byte, end_byte = highlighted_range.to_byte, font_style = kind } end
		end
		layout = text_layouts.new(el.text, el.style, emphasis)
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
	local el, seen = node.element, node.view_state
	if el.discriminator ~= "view" or not seen then return nil end
	local key = el.item_source.find_key_at(1)
	if not key then return nil end
	local filling = seen.is_filling
	seen.is_filling = true
	local child = reuse_or_create_node(node.tree_state, node, seen.nodes_by_item_key[key], key, el.single_element or elements.create_part(key, el.create_item_element, key))
	seen.is_filling = filling
	if not seen.nodes_by_item_key[key] then
		-- Not visible until the item is placed.
		seen.nodes_by_item_key[key], child.y, child.fill_number = child, huge, seen.fill_count
	end
	return child
end

-- Returns the minimum width, and the preferred width without a limit.
function Node:measure_intrinsic_widths()
	--: returns(Number, Number)
	if self.min_content_width >= 0 then return self.min_content_width, self.max_content_width end
	local el, narrow, width = self.element, 0, 0
	if el.discriminator == "text" then
		if el.editor then
			narrow, width = el.style.size * 3, el.style.size * 12
		else
			local layout = text_layout(self, el)
			narrow, width = layout:min_width(), layout:intrinsic_width()
			if not el.should_fill_width then narrow, width = ceil(narrow), ceil(width) end
		end
	elseif el.discriminator == "drawing" then
		narrow, width = el.width, el.width
	elseif el.discriminator == "group" then
		narrow, width = el.layout_manager.measure_intrinsic_widths(create_layout_children(self))
	elseif el.discriminator == "part" then
		local child = self.children[1]
		if child and not get_overlay_placement(child.element) then narrow, width = child:measure_intrinsic_widths() end
	else
		local first = fits_its_content(el) and get_or_create_first_item(self) or nil
		if first then narrow, width = first:measure_intrinsic_widths() end
	end
	self.min_content_width, self.max_content_width = narrow, width
	return narrow, width
end

function Node:get_min_and_empty_width()
	--: returns(Optional(Number), Number)
	local el = self.element
	if el.discriminator == "part" then
		local child = self.children[1]
		if child then return child:get_min_and_empty_width() end
	elseif el.discriminator == "group" then return el.min_width_px, el.empty_width_px or 0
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
local function estimate_visible_range(known, nodes, first, count, h)
	--: is(known, item_height_estimates.ItemHeightEstimates)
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
			for i = from, n - 1 do known:set_item_height(count, first + i - 1, (child.y - y) / (n - from)) end
			from, y, height = n, child.y, 0
		end
		height = max(height, child.height)
	end
	for i = from, #nodes do known:set_item_height(count, first + i - 1, height / (#nodes - from + 1)) end
	local above, whole = known:estimate_height_before(first), known:estimate_total_height()
	local is_start, is_end = first == 1 and top.y >= 0, first + #nodes - 1 == count and bottom.y + bottom.height <= h + 1e-6
	if above and whole and whole > 0 then
		if is_start and is_end then return 0, 1 end
		local part = min(1, h / max(whole, h))
		if is_end then return 1 - part, 1 end
		-- The view isn't at its end, so don't return exactly the end.
		local start = is_start and 0 or min(max(0, (above - top.y) / whole), 1 - part - 1e-6)
		return max(0, start), max(0, start) + part
	end
	-- No item has a height.
	return 0, 1
end

-- Places the visible items and removes the others, except for an item with the focus, which must keep receiving keys.
local function place_view_items(node, seen, el)
	--: is(node, Node)
	--: is(seen, ViewState)
	--: is(el, elements.ViewElement)
	--: returns()
	local hub, source, item, spot = node.tree_state, el.item_source, el.create_item_element, seen.scroll_position
	spot.changes:read("")
	if seen.scroll_version ~= spot.changes.version then seen.scroll_anchor, seen.scroll_version = spot:get_scroll_anchor(), spot.changes.version end
	seen.fill_count = seen.fill_count + 1
	local nodes, pass, count, at = {}, seen.fill_count, source.count_items(), seen.scroll_anchor
	--: is(nodes, Map(Number, Node))
	local function node_of(key)
		--: is(key, String)
		--: returns(Node)
		local child = reuse_or_create_node(hub, node, seen.nodes_by_item_key[key], key, el.single_element or elements.create_part(key, item, key))
		-- Not visible unless the item is placed below.
		seen.nodes_by_item_key[key], child.y = child, huge
		return child
	end
	local function at_index(i)
		--: is(i, Number)
		--: returns(Node)
		local child = nodes[i]
		if child then return child end
		local key, waiting = source.find_key_at(i), el.create_placeholder
		if key then child = node_of(key)
		elseif waiting then
			local name = PLACEHOLDER_KEY_PREFIX .. i
			child = reuse_or_create_node(hub, node, seen.nodes_by_item_key[name], name, elements.create_part(name, waiting, tostring(i)))
			seen.nodes_by_item_key[name], child.y = child, huge
		else error("item " .. i .. " isn't here, and the view has no `waiting`", 0) end
		nodes[i] = child
		return child
	end
	local items = { count = count, get_child = function(i) return hub.create_layout_child(at_index(i)) end }
	--: is(items, elements.LayoutChildren)
	local room = { width = node.width, height = node.height, is_right_to_left = hub.person.is_right_to_left, horizontal_scroll_position = at.horizontal_offset_px, max_overscroll_before = seen.is_content_held_in_place and huge or seen.max_overscroll_before, max_overscroll_after = seen.is_content_held_in_place and huge or seen.max_overscroll_after }
	--: is(room, elements.AvailableSpace)
	-- If the item at the scroll position doesn't exist anymore, the item that replaced it takes its position.
	local index, stays = at.item_index, source.find_scroll_anchor
	if stays then
		local other, is_start = stays(at.item_key or "")
		local there = other and seen.nodes_by_item_key[other]
		if is_start then at = { item_key = nil, item_index = 1, item_offset_px = huge, horizontal_offset_px = at.horizontal_offset_px }
		elseif other then at = { item_key = other, item_index = index, item_offset_px = there and there.y > -huge and there.y < huge and there.y or at.item_offset_px, horizontal_offset_px = at.horizontal_offset_px } end
		index = at.item_index
	end
	-- Use the previous index until the new one is known.
	if at.item_key then index = source.find_index_of(at.item_key) or index end
	local first, offset = el.scrolling_layout.place_visible_items(items, room, max(1, min(index, count)), at.item_offset_px)
	local shown, i = create_empty_node_list(), first
	while true do
		local child = nodes[i]
		if not child then break end
		if child.y < node.height then
			shown[#shown + 1], child.fill_number = child, pass
			seen.last_index = i
		end
		i = i + 1
	end
	if #shown == 0 then seen.last_index = first - 1 end
	node.children, seen.first_index, seen.item_count = shown, first, count
	if el.anchored_style_sheet then
		-- The extra space is removed as soon as the user has scrolled past it. It isn't removed when the content grows, because the content
		-- may shrink again, such as when the title of a card is edited, and the items would then move.
		local bottom, over = 0, first == 1 and offset - (el.scrolling_layout.leading_space_px or 0) or -huge
		for _, child in ipairs(shown) do bottom = max(bottom, child.y + child.height) end
		local under = over < 0 and seen.last_index == count and max(0, node.height - bottom - (el.scrolling_layout.trailing_space_px or 0)) or 0
		seen.max_overscroll_before, seen.max_overscroll_after = max(0, over), (seen.is_filled_after_scrolling or seen.is_content_held_in_place) and under or max(seen.max_overscroll_after, under)
	end
	seen.is_filled_after_scrolling = false
	local focused, is = find_focused_item_key(node), el.control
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
		if is_whole and is and is.active_item_key == child.key then hold, is_active = n, true
		elseif not is_active and (is_whole and on_it == child.key or line and child.key == at.item_key and child.y == line.y) then hold = n end
	end
	local held = shown[hold]
	-- An item without a key is identified by its index.
	seen.scroll_anchor = { item_key = held and held.key:sub(1, 1) ~= PLACEHOLDER_KEY_PREFIX and held.key or nil, item_index = first + hold - 1, item_offset_px = held and held.y or offset, horizontal_offset_px = room.horizontal_scroll_position }
	spot:set_scroll_anchor(seen.scroll_anchor)
	if focused then
		local other_node = seen.nodes_by_item_key[focused]
		if not other_node or other_node.fill_number ~= pass then
			local _, there = source.find_index_of(focused)
			if there then
				other_node = node_of(focused)
				other_node.y, other_node.fill_number = -huge, pass
			end
		end
	end
	local bar = el.scroll_bar_state
	if bar then
		bar.changes:read("wanted")
		-- Items wrap differently in another width.
		if seen.measured_width ~= node.width then seen.item_height_estimates, seen.measured_width = item_height_estimates.new(), node.width end
		bar:set_visible_range(node.path, estimate_visible_range(seen.item_height_estimates, shown, first, count, node.height))
	end
	for key, child in pairs(seen.nodes_by_item_key) do
		if child.fill_number ~= pass then
			seen.nodes_by_item_key[key] = nil
			remove_node(child)
		end
	end
end

local function fill_view(node)
	--: is(node, Node)
	--: returns()
	local el, seen, reader, hub = node.element, node.view_state, node.change_reader, node.tree_state
	if el.discriminator ~= "view" or not seen or not reader then return end
	-- Nodes that are created below don't have to be marked again.
	seen.needs_fill, seen.is_filling, hub.is_redraw_needed = true, true, true
	local filled, error_message = change_tracking.track_reads(reader, function()
		place_view_items(node, seen, el)
		return true
	end)
	if not filled then hub.errors[#hub.errors + 1] = node.path .. ": " .. (error_message or "") end
	seen.needs_fill, seen.is_filling = false, false
end

-- Scrolls so that the item with this key starts at offset, and notifies the others that share the scroll position.
-- x: the horizontal position. nil: unchanged.
local function set_scroll_anchor(node, seen, key, index, offset, x)
	--: is(node, Node)
	--: is(seen, ViewState)
	--: is(key, Optional(String))
	--: is(index, Number)
	--: is(offset, Number)
	--: is(x, Optional(Number))
	--: returns()
	local at = { item_key = key, item_index = index, item_offset_px = offset, horizontal_offset_px = x or seen.scroll_anchor.horizontal_offset_px }
	--: is(at, scroll_positions.ScrollAnchor)
	local spot = seen.scroll_position
	-- The view is filled right here, so skip its own notification.
	seen.scroll_anchor, seen.needs_fill, seen.is_filled_after_scrolling, seen.stays_at_end = at, true, true, false
	spot:set_scroll_anchor(at)
	spot.changes:record_change("")
	seen.scroll_version = spot.changes.version
	fill_view(node)
end

-- Scrolls as little as possible to make the item with this key visible.
local function scroll_item_into_view(node, key)
	--: is(node, Node)
	--: is(key, String)
	--: returns()
	local el, seen = node.element, node.view_state
	if el.discriminator ~= "view" or not seen then return end
	local index, there = el.item_source.find_index_of(key)
	if not index or not there then return end
	local child = seen.nodes_by_item_key[key]
	if child and child.y >= 0 and child.y + child.height <= node.height then return end
	local first = seen.first_index_before_reveal or seen.first_index
	seen.first_index_before_reveal = nil
	if index <= first or child and child.y > -huge and child.y < 0 then
		-- Include the space above the first item.
		return set_scroll_anchor(node, seen, key, index, index == 1 and huge or 0)
	end
	-- The height of an item is only known once it exists. Assume the height of another item, and correct the position afterwards.
	local other_node = node.children[#node.children]
	set_scroll_anchor(node, seen, key, index, node.height - (other_node and other_node.height or 1))
	local found = seen.nodes_by_item_key[key]
	if found and found.y + found.height ~= node.height then
		-- If the item is higher than the view, show its start.
		set_scroll_anchor(node, seen, key, index, max(0, node.height - found.height))
	end
end

-- Scrolls to a fraction of the whole content. The heights there are only known once the view is filled.
local function scroll_view_to_fraction(node, from)
	--: is(node, Node)
	--: is(from, Number)
	--: returns()
	local el, seen = node.element, node.view_state
	if el.discriminator ~= "view" or not seen or seen.item_count == 0 then return end
	local whole = seen.item_height_estimates:estimate_total_height()
	local at, inside = seen.item_height_estimates:find_item_at_height(from * (whole or 0))
	if from > 0 and whole and at and inside then
		-- Uses the same estimate as estimate_visible_range. Filling the view shows whether this is the end.
		return set_scroll_anchor(node, seen, el.item_source.find_key_at(at), at, -inside)
	end
	local index = min(seen.item_count, floor(from * seen.item_count) + 1)
	set_scroll_anchor(node, seen, el.item_source.find_key_at(index), index, from == 0 and huge or 0)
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
	local hidden = (from * seen.item_count - (seen.first_index - 1)) / row
	if hidden > 0 then set_scroll_anchor(node, seen, top.key, seen.first_index, -hidden * high) end
end

-- Returns whether the caret is in this node and visible. At the last line it's exactly at the edge, so allow for rounding errors.
local function is_caret_visible_in_node(self)
	--: is(self, Node)
	--: returns(Boolean)
	local hub = self.tree_state
	local node = hub.focused_path and hub.nodes_by_path[hub.focused_path]
	local on = node and get_multiline_editor(node.element)
	if not node or not on or not is_node_inside(node, self) then return false end
	local _, y, h = on:caret_rect()
	if not y or not h then return false end
	local one = node --: is(one, Optional(Node))
	while one and one ~= self do
		if one.y == -huge or one.y == huge then return false end
		y, one = y + one.y, one.parent
	end
	return y > -1 and y + h < self.height + 1
end

function Node:measure(w, h)
	--: is(w, Number)
	--: is(h, Optional(Number))
	--: returns(Number, Number)
	local el, old_w, old_h, seen = self.element, self.width, self.height, self.view_state
	local holds = seen and el.discriminator == "view" and el.anchored_style_sheet or nil
	if self.is_size_valid and self.measured_for_width == w and self.measured_for_height == (h or -1) then
		if seen then seen.resize_count_when_sized = self.tree_state.resize_count end
		return self.width, self.height
	end
	self.measured_for_width, self.measured_for_height, self.is_size_valid = w, h or -1, true
	if el.discriminator == "text" then
		local long = get_long_text_editor(el)
		if long then
			layout_long_text(self, el, long, w)
		end
		local layout = text_layout(self, el)
		if el.editor then
			self.width, self.height = w, long and max(long:height(), h or 0) or layout.height
			if long then self.tree_state.long_text_nodes[self] = true end
		elseif el.should_fill_width then
			local _, width = self:measure_intrinsic_widths()
			layout:set_width(not el.is_single_line and w < width - WRAP_TOLERANCE_PX and w or nil, w)
			self.width, self.height = w, layout.height
		else
			local _, width = self:measure_intrinsic_widths()
			layout:set_width(w < width and w or nil)
			self.width, self.height = min(w, ceil(layout.width)), layout.height
		end
	elseif el.discriminator == "drawing" then
		self.width, self.height = el.width > 0 and min(w, el.width) or w, el.height > 0 and el.height or h or 0
	elseif el.discriminator == "group" then
		local room = { width = w, height = h, is_right_to_left = self.tree_state.person.is_right_to_left }
		--: is(room, elements.AvailableSpace)
		self.width, self.height = el.layout_manager.place_children(create_layout_children(self), room)
	elseif el.discriminator == "view" then
		local new_h = h or fits_its_content(el) and huge or 0
		if seen and holds then
			local by, top = old_h - new_h, self.children[1]
			-- A text whose start is visible keeps its start visible, because nothing would show that its first lines are hidden. Rows also
			-- don't keep their position under the pointer while the user types in a field beside them, such as a search field.
			local focused = self.tree_state.focused_path and self.tree_state.nodes_by_path[self.tree_state.focused_path]
			local is_led = focused ~= nil and get_multiline_editor(focused.element) ~= nil and not is_node_inside(focused, self)
			local is_start = (el.single_element ~= nil or is_led and seen.first_index == 1) and top ~= nil and top.y >= 0
			if by ~= 0 and not is_start and self.tree_state.is_root_or_page_rebuilt and seen.anchored_style_sheet == holds and seen.resize_count_when_sized == self.tree_state.resize_count then
				-- Apply the changes of the content with the previous height first.
				fill_view(self)
				if is_caret_visible_in_node(self) then self.tree_state.path_to_scroll_into_view = self.tree_state.focused_path end
				self.height, seen.is_content_held_in_place = new_h, true
				local at = seen.scroll_anchor
				set_scroll_anchor(self, seen, at.item_key, at.item_index, at.item_offset_px - by)
				seen.is_content_held_in_place = false
			elseif seen.anchored_style_sheet ~= holds or seen.resize_count_when_sized ~= self.tree_state.resize_count then seen.max_overscroll_before, seen.max_overscroll_after = 0, 0 end
			seen.anchored_style_sheet, seen.resize_count_when_sized = holds, self.tree_state.resize_count
		end
		self.width, self.height = w, new_h
		fill_view(self)
		if fits_its_content(el) then self.height = self:get_content_height() or self.height end
	else
		local child = self.children[1]
		if child and get_overlay_placement(child.element) then self.width, self.height = 0, 0 elseif child then
			self.width, self.height = child:measure(w, h)
			child:set_position(0, 0)
		end
	end
	if self.width ~= old_w or self.height ~= old_h then self.display_list = nil end
	return self.width, self.height
end

-- Returns the height of the content if all of it is visible and lower than the node, or nil.
function Node:get_content_height()
	--: returns(Optional(Number))
	local el, seen, last = self.element, self.view_state, self.children[#self.children]
	if el.discriminator == "part" then return last and last:get_content_height() end
	if el.discriminator ~= "view" or not seen or seen.first_index > 1 or seen.last_index < seen.item_count then return nil end
	local tail = el.scrolling_layout.trailing_space_px or 0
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
	local kept = options.ui_state
	local focus = kept:get_focus()
	local guests = {} --: is(guests, Map(String, elements.NestedUiContext))
	local hub = { nested_ui_contexts_by_path = guests, should_focus_first_element = options.should_focus_first_element == true, is_root_or_page_rebuilt = false, resize_count = 0, picture_count = 0, overlays = {}, opened_modal_overlay = nil, person = options.person, ui_state = kept, parts_to_rebuild = {}, views_to_fill = {}, nodes_by_path = {}, damage_rects = {}, damage_rect_count = 0, is_redraw_needed = true,
		scale = options.scale, focused_path = focus and focus.path, is_focused_by_keyboard = focus ~= nil and focus.is_focused_by_keyboard, is_window_active = true, hovered_path = nil, pressed_path = nil, previous_focus_by_path = {},
		errors = {}, nodes_with_same_path = {}, requested_focus_path = nil, path_to_scroll_into_view = nil, node_count = 0, long_text_nodes = {}, create_layout_child = layout_child_from_node, interaction_state = kept:get_interaction_state() }
	--: is(hub, TreeState)
	hub.interaction_state:set_width(options.width)
	local root = reuse_or_create_node(hub, nil, nil, "", elements.create_part("", options.create_root_element))
	return setmetatable({ tree_state = hub, root = root, width = options.width, height = options.height }, UI)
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
	local hub = self.tree_state
	-- If the size is the same, nothing is measured again, so the views inside don't notice.
	if width ~= self.width or height ~= self.height then hub.resize_count = hub.resize_count + 1 end
	local by_w = width - self.width
	self.width, self.height, hub.scale, hub.is_redraw_needed = width, height, scale, true
	-- Content beside the page keeps its width until the next layout.
	hub.interaction_state:set_width(hub.interaction_state.width + by_w)
	hub.damage_rects = { { 0, 0, ceil(width * scale), ceil(height * scale) } }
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
local function clips_its_content(el)
	--: is(el, elements.Element)
	--: returns(Boolean)
	if el.discriminator == "text" then return el.editor ~= nil or el.is_single_line == true end
	return el.discriminator == "view" or el.discriminator == "group" and el.clip_border ~= nil
end

-- Sets whether the window has the keyboard focus.
function UI:set_active(is_active)
	--: is(is_active, Boolean)
	--: returns()
	self.tree_state.is_window_active = is_active
	invalidate_control_state(self.tree_state, self.tree_state.focused_path)
end

-- Returns the paths of an element and all elements around it, up to an overlay.
local function list_enclosing_paths(hub, path)
	--: is(hub, TreeState)
	--: is(path, Optional(String))
	--: returns(interaction_states.PathSet)
	local names, node = {}, path and hub.nodes_by_path[path]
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
	local hub = self.tree_state
	local names_over, names_held = list_enclosing_paths(hub, innermost_hovered_path), list_enclosing_paths(hub, innermost_pressed_path)
	hub.interaction_state:set_hovered_and_pressed(names_over, names_held)
	for at, guest in pairs(hub.nested_ui_contexts_by_path) do guest.interaction_state:set_hovered_and_pressed(set_of_paths_inside(names_over, at), set_of_paths_inside(names_held, at)) end
	if hub.hovered_path ~= hovered_path then
		invalidate_control_state(hub, hub.hovered_path)
		invalidate_control_state(hub, hovered_path)
		hub.hovered_path = hovered_path
	end
	if hub.pressed_path ~= pressed_path then
		invalidate_control_state(hub, hub.pressed_path)
		invalidate_control_state(hub, pressed_path)
		hub.pressed_path = pressed_path
	end
end

-- Returns the path of the nearest element that can have the focus, which can be the element at path itself.
local function find_focusable_ancestor(hub, path)
	--: is(hub, TreeState)
	--: is(path, String)
	--: returns(Optional(String))
	local above = path:match("^(.*)/[^/]*$")
	while above do
		local node = hub.nodes_by_path[above]
		local is = node and node.element.control
		if is and is.is_focusable and not is.is_disabled then return above end
		above = above:match("^(.*)/[^/]*$")
	end
	return nil
end

-- Updates which element has the focus in ui.interaction_state.
local function update_interaction_focus(hub)
	--: is(hub, TreeState)
	--: returns()
	local node = hub.focused_path and hub.nodes_by_path[hub.focused_path]
	local is = node and node.element.control
	local name = node and node.name
	if name and node and node.view_state and is and is.active_item_key then name = name .. "/" .. path_component_from_key(is.active_item_key) end
	hub.interaction_state:set_focused_path(name, hub.is_focused_by_keyboard)
	for at, guest in pairs(hub.nested_ui_contexts_by_path) do
		guest.interaction_state:set_focused_path(name and text_operations.starts(name, at .. "/") and name:sub(#at + 1) or nil, hub.is_focused_by_keyboard)
	end
end

-- Views keep the focused item in place, so the view that had the focus has to choose another item.
local function refill_views_around(hub, old)
	--: is(hub, TreeState)
	--: is(old, String)
	--: returns()
	for position in old:gmatch("()/") do
		local around = hub.nodes_by_path[old:sub(1, position - 1)]
		if around and around.view_state then request_fill(around) end
	end
end

-- Moves the focus. path: nil removes it. is_by_keyboard: whether the element shows that it has the focus, and is scrolled into view.
function UI:set_focus(path, is_by_keyboard)
	--: is(path, Optional(String))
	--: is(is_by_keyboard, Boolean)
	--: returns()
	local hub = self.tree_state
	local old = hub.focused_path
	if path == old and hub.is_focused_by_keyboard == is_by_keyboard then return end
	hub.is_focused_by_keyboard = is_by_keyboard
	hub.ui_state:set_focus(path, is_by_keyboard)
	if path == old then return invalidate_control_state(hub, path) end
	local before, node = old and hub.nodes_by_path[old], path and hub.nodes_by_path[path]
	hub.focused_path = path
	if is_by_keyboard then hub.path_to_scroll_into_view = path end
	invalidate_control_state(hub, old)
	invalidate_control_state(hub, path)
	if old then
		hub.previous_focus_by_path[old] = nil
		refill_views_around(hub, old)
	end
	if path and old then hub.previous_focus_by_path[path] = old end
	local lost = before and before.element.control and before.element.control.on_focus_change
	if lost then lost(false, is_by_keyboard) end
	local got = node and node.element.control and node.element.control.on_focus_change
	if got then got(true, is_by_keyboard) end
end

local function report_duplicate_names(hub)
	--: is(hub, TreeState)
	--: returns()
	if #hub.nodes_with_same_path == 0 then return end
	local twins = hub.nodes_with_same_path
	hub.nodes_with_same_path = {}
	for _, two in ipairs(twins) do
		if two.older_node.parent and two.newer_node.parent then
			hub.errors[#hub.errors + 1] = "two elements are called " .. two.older_node.path
		end
	end
end

-- Scrolls the views around a node as little as possible to make the part of the node from y with the height h visible.
local function scroll_ancestors_to_show(node, y, h)
	--: is(node, Node)
	--: is(y, Number)
	--: is(h, Number)
	--: returns()
	while true do
		local above = node.parent
		if not above then return end
		local seen = above.view_state
		if seen and node.y == -huge then scroll_item_into_view(above, node.key) end
		if node.y == -huge or node.y == huge or get_overlay_placement(node.element) then return end
		y = y + node.y
		if seen then
			local by = 0
			if y + h > above.height then by = above.height - y - h end
			if y + by < 0 then by = -y end
			-- After a jump to a distant part, center it, so that its surroundings are visible too.
			if abs(by) > above.height / 2 and h < above.height then by = (above.height - h) / 2 - y end
			if by ~= 0 then
				set_scroll_anchor(above, seen, seen.scroll_anchor.item_key, seen.scroll_anchor.item_index, seen.scroll_anchor.item_offset_px + by)
				y = y + by
			end
		end
		node = above
	end
end

-- Returns the width of the widest line that is laid out, and the space for the lines.
local function measure_visible_line_width(node, on)
	--: is(node, Node); is(on, text_editor.Editor)
	--: returns(Number, Number)
	local typing, widest = get_text_view_state(node), 0 --: is(widest, Number)
	for _, line in ipairs(on.layout.lines) do widest = max(widest, line.x + line.width) end
	return widest + CARET_WIDTH_PX, max(1, node.width - ((typing.horizontal_scroll_position or 0) - typing.hidden_start_width))
end

-- Scrolls a text without line wrapping sideways. The width is only known for the lines that are laid out. Returns whether the text moved.
local function scroll_text_sideways(node, on, across)
	--: is(node, Node); is(on, text_editor.Editor); is(across, Number)
	--: returns(Boolean)
	local typing = get_text_view_state(node)
	local before = typing.horizontal_scroll_position
	if not before then return false end
	local gutter, width, room = before - typing.hidden_start_width, measure_visible_line_width(node, on)
	across = max(0, min(across, width - room))
	if across == before then return false end
	typing.horizontal_scroll_position, typing.hidden_start_width, node.display_list = across, across - gutter, nil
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
	local typing, x = get_text_view_state(node), (on:caret_rect())
	local across = typing.horizontal_scroll_position
	if not across or not x then return end
	local room = node.width - (across - typing.hidden_start_width) - CARET_WIDTH_PX
	local beside = min(room / 4, 4 * (on.virtualized_layout and on.virtualized_layout.letter or 0))
	scroll_text_sideways(node, on, max(x + beside - room, min(across, max(0, x - beside))))
end

local function get_caret_revision(el)
	--: is(el, elements.Element)
	--: returns(Optional(Number))
	if el.discriminator == "text" then return el.editor_revision end
	return nil
end

-- Scrolls to the caret after it has moved, and to an element that got the focus from the keyboard.
local function scroll_focus_into_view(hub)
	--: is(hub, TreeState)
	--: returns()
	local node = hub.focused_path and hub.nodes_by_path[hub.focused_path]
	local wanted = hub.path_to_scroll_into_view
	hub.path_to_scroll_into_view = nil
	for long in pairs(hub.long_text_nodes) do
		local on = hub.nodes_by_path[long.path] == long and long.parent and get_multiline_editor(long.element)
		if on and on.wants_sight then
			on.wants_sight = false
			local _, y, h = on:caret_rect()
			-- Include some of the surroundings.
			if y and h then
				scroll_ancestors_to_show(long, y - 3 * h, 7 * h)
				scroll_caret_into_view_sideways(long, on)
			end
		end
	end
	if not node then return end
	local on = get_multiline_editor(node.element)
	if on then
		local stamp, typing = get_caret_revision(node.element), get_text_view_state(node)
		local moved = typing.shown_caret_revision and typing.shown_caret_revision ~= stamp
		typing.shown_caret_revision = stamp
		if not moved and wanted ~= node.path then return end
		local _, y, h = on:caret_rect()
		if y and h then
			scroll_ancestors_to_show(node, y, h)
			if on.edited_text.multiline then scroll_caret_into_view_sideways(node, on) end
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
		local around = one.parent
		if not around then break end
		if one.y == -huge or one.y == huge then return nil, nil end
		off = off + one.y
		local high, is_root = around.height, around.parent == nil
		if is_root or clips_its_content(around.element) then top, bottom = max(top, -off), min(bottom, high - off) end
		one = around
	end
	if bottom <= top then return nil, nil end
	return top, bottom
end

-- Lays out the visible parts of long texts. This can change their height, and so which part is visible. Returns whether it did.
local function layout_visible_long_texts(hub)
	--: is(hub, TreeState)
	--: returns(Boolean)
	local is_other, longs = false, {} --: is(longs, List(Node))
	-- Scrolling in the loop can add more nodes.
	for node in pairs(hub.long_text_nodes) do longs[#longs + 1] = node end
	for _, node in ipairs(longs) do
		local on = hub.nodes_by_path[node.path] == node and node.parent and get_long_text_editor(node.element)
		local top, bottom = get_visible_vertical_range(node)
		if not on then hub.long_text_nodes[node] = nil
		elseif top and bottom then
			local before = on:height()
			local by = on:set_visible_range(top, bottom)
			sync_horizontal_scroll_bar(node, on)
			local item, view = node, node.parent
			while view and not view.view_state and not get_overlay_placement(view.element) do item, view = view, view.parent end
			local seen = view and view.view_state
			if by == 0 and on:height() == before then
				if seen then seen.stays_at_end = false end
			else
				is_other, node.display_list = true, nil
				invalidate_size(node)
				-- If the view keeps a different item in place, this item's position doesn't need a correction.
				if view and seen and seen.stays_at_end then
					set_scroll_anchor(view, seen, seen.scroll_anchor.item_key, seen.scroll_anchor.item_index, -huge)
					seen.stays_at_end = true
				elseif view and seen and by ~= 0 and (seen.scroll_anchor.item_key == item.key or seen.item_count == 1) then
					set_scroll_anchor(view, seen, seen.scroll_anchor.item_key, seen.scroll_anchor.item_index, seen.scroll_anchor.item_offset_px - by)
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
	local hub = self.tree_state
	for _, top in ipairs(hub.overlays) do
		local above, owner = get_overlay_placement(top.element), top.parent
		while owner and not owner.element.control and owner.parent do owner = owner.parent end
		local box, x, y, w, h = owner and compute_node_box(owner), top.x, top.y, top.width, top.height
		if box and above then
			local room = { width = self.width, height = self.height, is_right_to_left = hub.person.is_right_to_left }
			--: is(room, elements.AvailableSpace)
			above.measure_and_place(hub.create_layout_child(top), box, room)
		else top.y = -huge end
		if x ~= top.x or y ~= top.y or w ~= top.width or h ~= top.height then hub.is_redraw_needed = true end
	end
end

-- Adds the paths of the elements in a node where Tab stops, in the order of the description, except for those in overlays. Always adds the
-- path `focus`.
local function collect_tab_stops(node, found, focus)
	--: is(node, Node)
	--: is(found, List(String))
	--: is(focus, Optional(String))
	--: returns()
	local is = node.element.control
	if is and is.is_focusable and (not is.is_disabled or node.path == focus) then found[#found + 1] = node.path end
	for _, child in ipairs(node.children) do
		if not get_overlay_placement(child.element) then collect_tab_stops(child, found, focus) end
	end
end

local function blocks_outside_input(top)
	--: is(top, Node)
	--: returns(Boolean)
	local above, is = get_overlay_placement(top.element), top.element.control
	return above ~= nil and above.on_outside_press ~= nil or is ~= nil and is.is_modal == true
end

-- Returns the newest overlay that blocks the input for everything outside of it.
function UI:find_blocking_overlay()
	--: returns(Optional(Node))
	local tops = self.tree_state.overlays
	for i = #tops, 1, -1 do
		local top = tops[i]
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
local function update_nested_uis(hub)
	--: is(hub, TreeState)
	--: returns()
	local page = hub.page_path and hub.nodes_by_path[hub.page_path]
	if page and page.width ~= hub.interaction_state.width then hub.interaction_state:set_width(page.width) end
	for at, guest in pairs(hub.nested_ui_contexts_by_path) do
		local node, state = hub.nodes_by_path[at], guest.interaction_state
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
		if wants and may_request_focus(hub, at .. wants) then hub.requested_focus_path = at .. wants end
	end
end

-- Rebuilds and lays out everything that has changed.
function UI:update()
	--: returns()
	local hub, root = self.tree_state, self.root
	for _ = 1, MAX_UPDATE_ROUND_COUNT do
		while #hub.parts_to_rebuild > 0 do
			local waiting = hub.parts_to_rebuild
			hub.parts_to_rebuild = {}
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
		local unfilled = hub.views_to_fill
		if #unfilled > 0 then hub.views_to_fill = {} end
		for _, node in ipairs(unfilled) do
			local seen = node.view_state
			if seen and node.parent and node.measured_for_width >= 0 then
				local el = node.element
				local bar = el.discriminator == "view" and el.scroll_bar_state or nil
				local from = bar and bar.requested_visible_start
				if bar then bar.requested_visible_start = nil end
				if from then
					seen.item_count = el.discriminator == "view" and el.item_source.count_items() or 0
					scroll_view_to_fraction(node, from)
				elseif seen.needs_fill then fill_view(node) end
				local wanted = seen.item_key_to_reveal
				seen.item_key_to_reveal = nil
				if wanted then scroll_item_into_view(node, wanted) end
			end
		end
		update_nested_uis(hub)
		local wants, focus = hub.requested_focus_path or hub.interaction_state.requested_focus_path, hub.focused_path
		hub.requested_focus_path, hub.interaction_state.requested_focus_path = nil, nil
		if wants and hub.nodes_by_path[wants] then
			self:set_focus(wants, hub.is_focused_by_keyboard)
		elseif focus and not hub.nodes_by_path[focus] then
			local back = hub.previous_focus_by_path[focus]
			self:set_focus(back and hub.nodes_by_path[back] and back or find_focusable_ancestor(hub, focus), hub.is_focused_by_keyboard)
		end
		if hub.should_focus_first_element then
			hub.should_focus_first_element = false
			local first = not hub.focused_path and find_initial_focus(self.root)
			if first then self:set_focus(first, true) end
		end
		local opened = hub.opened_modal_overlay
		hub.opened_modal_overlay = nil
		if opened and opened.parent and not is_node_inside(hub.focused_path and hub.nodes_by_path[hub.focused_path], opened) then
			local inside = {}
			--: is(inside, List(String))
			collect_tab_stops(opened, inside, nil)
			if inside[1] then self:set_focus(inside[1], hub.is_focused_by_keyboard) end
		end
		scroll_focus_into_view(hub)
		update_interaction_focus(hub)
		local is_other = layout_visible_long_texts(hub)
		if not is_other and #hub.parts_to_rebuild == 0 and #hub.views_to_fill == 0 then break end
	end
	hub.is_root_or_page_rebuilt = false
	report_duplicate_names(hub)
end

-- Drawing -----------------------------------------------------------------------------

-- Returns whether a node is the active item of the focused view.
local function is_active_item(hub, owner)
	--: is(hub, TreeState)
	--: is(owner, Node)
	--: returns(Boolean)
	local item, view = owner, owner.parent
	while view and not view.view_state and not view.element.control do item, view = view, view.parent end
	local is = view and view.view_state and view.element.control
	return is and view and hub.focused_path == view.path and is.active_item_key == item.key or false
end

local function compute_drawing_status(hub, owner)
	--: is(hub, TreeState)
	--: is(owner, Optional(Node))
	--: returns(elements.DrawingStatus)
	local path = owner and owner.path or "\1"
	local focused = hub.focused_path == path or owner ~= nil and is_active_item(hub, owner)
	local status = { is_focused = focused, is_focused_by_keyboard = focused and hub.is_focused_by_keyboard, is_hovered = hub.hovered_path == path, is_pressed = hub.pressed_path == path }
	--: is(status, elements.DrawingStatus)
	return status
end

local function draw_caret(list, el, x, y, h, color)
	--: is(list, display_lists.DisplayList); is(el, elements.TextElement); is(x, Number); is(y, Number); is(h, Number); is(color, Number)
	--: returns()
	if el.text_halo then list:fill(x - 1, y - 1, CARET_WIDTH_PX + 2, h + 2, el.text_halo.color) end
	list:fill(x, y, CARET_WIDTH_PX, h, color)
end
local function draw_drop_position(list, node, el, on, left)
	--: is(list, display_lists.DisplayList); is(node, Node); is(el, elements.TextElement); is(on, text_editor.Editor); is(left, Number)
	--: returns()
	local at = get_text_view_state(node).drop_byte_offset
	if not at or at > on.edited_text:length() then return end
	local x, y, h = on:find_caret_position(at)
	if x and y and h then draw_caret(list, el, x + left, y, h, el.caret_color or el.color) end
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
local function draw_selection(list, el, rects, dx)
	--: is(list, display_lists.DisplayList); is(el, elements.TextElement); is(rects, List(text_layouts.Rect)); is(dx, Number)
	--: returns()
	local edge = el.selection_outline_color
	-- Draw the whole outline first, so that it doesn't separate the lines of one selection.
	if edge then for _, r in ipairs(rects) do list:fill(r.x + dx - 1, r.y - 1, r.w + 2, r.h + 2, edge) end end
	for _, r in ipairs(rects) do list:fill(r.x + dx, r.y, r.w, r.h, el.selection_color or el.color) end
end

-- Centered in the space beside the text.
local function compute_sign_x(el, sign, left)
	--: is(el, elements.TextElement); is(sign, text_layouts.Layout); is(left, Number)
	--: returns(Number)
	return left - (get_line_number_gap(el.style) + sign.width) / 2
end

-- top, ascent: those of the line of text.
local function draw_line_number(list, el, number, left, top, ascent, color)
	--: is(list, display_lists.DisplayList); is(el, elements.TextElement); is(number, Number); is(left, Number); is(top, Number); is(ascent, Number)
	--: is(color, Number)
	--: returns()
	local digits = get_line_number_layout(el.style, number)
	local line = digits.lines[1]
	list:text(digits, left - get_line_number_gap(el.style) - digits.width, top + ascent - (line and line.ascent or 0), color, nil, el.text_halo)
end

local function draw_removed_row_background(list, node, row, left, mild)
	--: is(list, display_lists.DisplayList); is(node, Node); is(row, text_editor.ShownRow); is(left, Number); is(mild, code_colors.DiffBackgroundColors)
	--: returns()
	if row.discriminator == "fold" then return end
	local aside = get_text_view_state(node).base_text_column
	list:fill(0, row.y, aside and aside.end_x or node.width, row.h, mild.removed)
	for _, r in ipairs(row.removed_word_rects) do list:fill(r.x + (aside and aside.text_x or left), row.y + r.y, r.w, r.h, mild.removed_words) end
end

local function draw_removed_row(list, node, el, row, left)
	--: is(list, display_lists.DisplayList); is(node, Node); is(el, elements.TextElement); is(row, text_editor.ShownRow); is(left, Number)
	--: returns()
	if row.discriminator == "fold" then
		local label = text_layouts.new(row.lines == 1 and "1 unchanged line" or ("%d unchanged lines"):format(row.lines), { fonts = el.style.fonts, size = el.style.size })
		local color = el.line_number_color or el.color
		local y, aside = row.y + row.h / 2, get_text_view_state(node).base_text_column
		if aside then left = aside.text_x end
		list:fill(0, y, max(0, left - 4), 1, color)
		list:fill(left + label.width + 4, y, max(0, node.width - left - label.width - 4), 1, color)
		list:text(label, left, row.y + (row.h - label.height) / 2, color, nil, el.text_halo)
		return
	end
	local aside, quiet = get_text_view_state(node).base_text_column, el.line_number_color
	if aside then left = aside.text_x end
	local minus, layout, wanted = get_sign_layout(el.style, "−"), row.removed_text_layout.viewport_layout, el.highlight_colors
	local colors = wanted and el.editor and el.editor:row_colors(row, wanted) or {}
	for i = row.first_line_index, row.last_line_index do
		local line = layout.lines[i]
		if line and aside and quiet and line.rstart == 0 and not line.par.is_continued then
			draw_line_number(list, el, row.number + row.removed_text_layout:line_number(line.start) - 1, left, row.y + line.top, line.ascent, quiet)
		end
		if line then
			list:text_line(layout, line, line.x + left, row.y + line.top, el.color, nil, colors[i], el.text_halo)
			list:text(minus, compute_sign_x(el, minus, left), row.y + line.top, el.color, nil, el.text_halo)
		end
	end
end

-- Underlines a problem. The kinds of problems differ not only in color but also in the line: a wave for a mistake, dashes for a doubt, dots
-- for a hint.
local function draw_problem_underline(list, kind, x, y, w, color)
	--: is(list, display_lists.DisplayList); is(kind, String); is(x, Number); is(y, Number); is(w, Number); is(color, Number)
	--: returns()
	-- Make problems without a width visible, such as one at the end of a line.
	w = max(w, 6)
	local at = 0
	if kind == "mistake" then
		local points = {} --: is(points, List(Number))
		local is_up = false
		while at < w do
			points[#points + 1], points[#points + 2] = x + at, y + (is_up and 0 or 2.5)
			at, is_up = at + 2.5, not is_up
		end
		points[#points + 1], points[#points + 2] = x + w, y + (is_up and 0 or 2.5)
		return list:stroke(points, 1.25, color)
	end
	local long, step = 5, 8
	if kind == "hint" then long, step = 2, 5 end
	while at < w do
		list:fill(x + at, y, min(long, w - at), 2, color)
		at = at + step
	end
end

-- Draws the signs for folded lines, and for lines that can be folded while the pointer is over the text. inside: receives what is drawn
-- within the lines. list: receives the signs beside the lines.
local function draw_fold_signs(list, inside, node, el, on, first, last, left, gutter)
	--: is(inside, display_lists.DisplayList); is(gutter, Number)
	--: is(list, display_lists.DisplayList); is(node, Node); is(el, elements.TextElement); is(on, text_editor.Editor); is(first, Number); is(last, Number)
	--: is(left, Number)
	--: returns()
	local folding, is_over = on.folding, node.tree_state.hovered_path == node.path
	if not folding or not is_over and #folding.folded == 0 then return end
	local quiet = el.line_number_color or el.color
	local top, height = on:foldable(first, last)
	if is_over and top and height then inside:fill(left, top, node.width - left, height, el.color % 0x1000000 + 0x18000000) end
	for _, fold_mark in ipairs(on:fold_marks(first, last)) do
		if fold_mark.is_folded then
			local dots = get_sign_layout(el.style, "⋯")
			-- One eighth of the text color, so that it's visible on every background.
			inside:round_rect(fold_mark.x + left, fold_mark.y + 1, fold_mark.w, fold_mark.h - 2, 3, el.color % 0x1000000 + 0x20000000)
			inside:text(dots, fold_mark.x + left + (fold_mark.w - dots.width) / 2, fold_mark.y, el.color, nil, el.text_halo)
		end
		if fold_mark.is_folded or is_over then
			local sign = get_sign_layout(el.style, fold_mark.is_folded and "▸" or "▾")
			list:text(sign, compute_sign_x(el, sign, gutter), fold_mark.top, quiet, nil, el.text_halo)
		end
	end
end

-- The marks beside lines that differ from an earlier version. They differ in shape as well as in color: a solid line for added lines, a
-- dashed one for changed lines, and a horizontal one where lines were removed.
local CHANGE_MARK_WIDTH_PX, CHANGE_MARK_DASH_PX, CHANGE_MARK_GAP_PX = 3, 5, 3
local function draw_change_marks(list, el, on, first, last, gutter)
	--: is(list, display_lists.DisplayList); is(el, elements.TextElement); is(on, text_editor.Editor); is(first, Number); is(last, Number); is(gutter, Number)
	--: returns()
	local by_kind = code_colors.get_change_mark_colors(el.color)
	-- Between the line numbers and the signs for folding. Without line numbers, in the space beside the text.
	local x = gutter > 0 and gutter - get_line_number_gap(el.style) + 1 or -2 * CHANGE_MARK_WIDTH_PX
	for _, change_mark in ipairs(on:change_marks(first, last)) do
		if change_mark.change_category == "removed" then list:fill(x, max(0, change_mark.y - 1), 3 * CHANGE_MARK_WIDTH_PX, 2, by_kind.removed)
		elseif change_mark.change_category == "added" then list:fill(x, change_mark.y, CHANGE_MARK_WIDTH_PX, change_mark.h, by_kind.added)
		else
			local at = 0
			while at < change_mark.h do
				list:fill(x, change_mark.y + at, CHANGE_MARK_WIDTH_PX, min(CHANGE_MARK_DASH_PX, change_mark.h - at), by_kind.changed)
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

local function draw_token_backgrounds(list, el, on, first, last, left)
	--: is(list, display_lists.DisplayList); is(el, elements.TextElement); is(on, text_editor.Editor); is(first, Number); is(last, Number); is(left, Number)
	--: returns()
	if not on.tokens then return end
	local fill, line = code_colors.get_token_colors(el.color)
	local whole, names = on:token_boxes(first, last)
	for _, r in ipairs(whole) do list:round_rect(r.x + left - TOKEN_MARGIN_PX, r.y + 1, r.w + 2 * TOKEN_MARGIN_PX, r.h - 2, TOKEN_CORNER_RADIUS_PX, fill, 1, line) end
	for _, r in ipairs(names) do list:round_rect(r.x + left - TOKEN_MARGIN_PX, r.y + 1, r.w + TOKEN_MARGIN_PX, r.h - 2, TOKEN_CORNER_RADIUS_PX, fill) end
end

-- Draws the lines of a text from top to bottom. Texts can have any length, so it only draws the part that the node's text_view_state
-- contains.
local function draw_visible_lines(list, node, el, on)
	--: is(list, display_lists.DisplayList)
	--: is(node, Node)
	--: is(el, elements.TextElement)
	--: is(on, text_editor.Editor)
	--: returns()
	local layout, typing = on.layout, get_text_view_state(node)
	local shown = on:visible(max(0, typing.first_drawn_y), max(0, typing.last_drawn_y))
	local left = -typing.hidden_start_width
	-- Where the text starts if it isn't scrolled sideways. If it's scrolled, the lines are clipped there.
	local gutter, beside = left + (typing.horizontal_scroll_position or 0), list
	if typing.horizontal_scroll_position then list = display_lists.new() end
	local shows = el.display_options
	local changes, aside = shown.changes, typing.base_text_column
	local other = aside and aside.changed_text_x or 0
	if changes then
		local mild = code_colors.get_diff_background_colors(el.color)
		for _, r in ipairs(changes.added) do list:fill(other, r.y, node.width - other, r.h, mild.added) end
		for _, r in ipairs(changes.added_word_rects) do list:fill(r.x + left, r.y, r.w, r.h, mild.added_words) end
		for _, row in ipairs(changes.rows) do draw_removed_row_background(list, node, row, left, mild) end
		draw_selection(list, el, changes.base_selection, aside and aside.text_x or 0)
		for _, row in ipairs(changes.rows) do draw_removed_row(list, node, el, row, left) end
	end
	draw_token_backgrounds(list, el, on, shown.first, shown.last, left)
	if on.search_match_provider then
		local found = code_colors.get_search_match_background_color(el.color)
		for _, r in ipairs(on:found_boxes(shown.first, shown.last)) do list:fill(r.x + left, r.y, r.w, r.h, found) end
	end
	if shows and shows.has_selection_match_highlights then
		local same = code_colors.get_selection_match_background_color(el.color)
		for _, r in ipairs(on:same_boxes(shown.first, shown.last)) do list:fill(r.x + left, r.y, r.w, r.h, same) end
	end
	if shows and shows.has_indentation_guides and not aside then
		local faint = code_colors.get_faint_color(el.color)
		for _, r in ipairs(on:guides(shown.first, shown.last)) do list:fill(floor(r.x + left), r.y, r.w, r.h, faint) end
	end
	draw_selection(list, el, shown.pair, left)
	draw_selection(list, el, shown.selection, left)
	local wanted = el.highlight_colors
	local colors = wanted and on:colors(shown.first, shown.last, wanted) or nil
	for i = shown.first, shown.last do
		local line = layout.lines[i]
		if line then list:text_line(layout, line, line.x + left, line.top, el.color, nil, colors and colors[i], el.text_halo) end
		local same = changes and changes.unchanged_lines_by_index and changes.unchanged_lines_by_index[i]
		if line and aside and same then
			list:text_line(layout, line, line.x + aside.text_x, line.top, el.color, nil, wanted and on:same_colors(i, same.base_byte_delta, wanted) or nil, el.text_halo)
			if el.line_number_color and line.rstart == 0 and not line.par.is_continued then draw_line_number(list, el, same.number, aside.text_x, line.top, line.ascent, el.line_number_color) end
		end
	end
	if shows and shows.has_visible_whitespace then
		local quiet = set_sign_opacity(el.color)
		for _, r in ipairs(on:blanks(shown.first, shown.last)) do
			local y = r.y + r.h / 2
			if r.is_tab then
				local to = r.x + left + max(4, r.w - 3)
				list:stroke({ r.x + left + 2, y, to, y }, 1, quiet)
				list:stroke({ to - 3, y - 3, to, y, to - 3, y + 3 }, 1, quiet)
			else list:round_rect(r.x + left + r.w / 2 - 1, y - 1, 2, 2, 1, quiet) end
		end
	end
	for _, r in ipairs(shown.underline) do list:fill(r.x + left, r.y + r.h - 2, r.w, 1, el.color) end
	for _, r in ipairs(shown.highlight) do list:fill(r.x + left, r.y + r.h - 3, r.w, 2, el.color) end
	local color = el.caret_color
	if color and node.tree_state.is_window_active and node.tree_state.focused_path == node.path then
		for _, one in ipairs(on:carets()) do draw_caret(list, el, one.x + left, one.y, one.h, color) end
	end
	draw_drop_position(list, node, el, on, left)
	if changes then
		local plus = get_sign_layout(el.style, "+")
		for _, r in ipairs(changes.added) do list:text(plus, compute_sign_x(el, plus, left), r.y, el.color, nil, el.text_halo) end
	end
	draw_fold_signs(beside, list, node, el, on, shown.first, shown.last, left, gutter)
	if on.differs then draw_change_marks(beside, el, on, shown.first, shown.last, gutter) end
	if on.help then
		local by_kind = code_colors.get_problem_colors(el.color)
		for _, one in ipairs(on:problem_marks(shown.first, shown.last)) do
			for _, r in ipairs(one.text_rects) do draw_problem_underline(list, one.problem_severity, r.x + left, r.y + r.h - 3, r.w, by_kind[one.problem_severity] or el.color) end
		end
		for _, folded_problem in ipairs(on:folded_problems(shown.first, shown.last)) do draw_problem_underline(list, folded_problem.problem_severity, folded_problem.fold_mark.x + left, folded_problem.fold_mark.y + folded_problem.fold_mark.h - 3, folded_problem.fold_mark.w, by_kind[folded_problem.problem_severity] or el.color) end
	end
	if beside ~= list then beside:group(list, { clip_shape = { x = gutter - CARET_WIDTH_PX, y = max(0, typing.first_drawn_y), width = max(0, node.width - gutter + CARET_WIDTH_PX), height = max(0, typing.last_drawn_y - max(0, typing.first_drawn_y)), corner_radius = 0 } }) end
	local quiet, parts = el.line_number_color, on.virtualized_layout
	if not quiet or not parts then return end
	local first, own = layout.lines[shown.first], el.caret_color and parts:line_number(on.edited_text.caret) or 0
	local number = first and parts:line_number(first.start) or 1
	for i = shown.first, shown.last do
		local line, before = layout.lines[i], layout.lines[i - 1]
		if line and not line.par.is_continued and (not before or before.par ~= line.par) and line.rstart == 0 then
			local is_own = number == own and node.tree_state.focused_path == node.path
			draw_line_number(beside, el, number, gutter, line.top, line.ascent, is_own and el.color or quiet)
		end
		local below = layout.lines[i + 1]
		if below and not below.par.is_continued and line and below.par ~= line.par then number = below.par.skipped > 0 and parts:line_number(below.start) or number + 1 end
	end
end

local function draw_text(list, node, el)
	--: is(list, display_lists.DisplayList)
	--: is(node, Node)
	--: is(el, elements.TextElement)
	--: returns()
	local layout, on = text_layout(node, el), el.editor
	if not on then
		local marks, colors = el.highlighted_ranges, el.highlight_colors
		if marks and colors and #marks > 0 then
			local by_line = text_editor.color_lines(layout.lines, 1, #layout.lines, marks, 0, colors)
			for i, line in ipairs(layout.lines) do list:text_line(layout, line, line.x, line.top, el.color, nil, by_line[i], el.text_halo) end
		elseif #layout.lines > 0 then list:text(layout, 0, 0, el.color, nil, el.text_halo) end
		return
	end
	if on.edited_text.multiline then return draw_visible_lines(list, node, el, on) end
	local x, y, h = on:caret_rect()
	local room, typing = max(0, node.width - CARET_WIDTH_PX), get_text_view_state(node)
	local slide = typing.hidden_start_width
	if layout.width <= room then
		-- The whole text fits, so align it to the side where reading starts.
		slide = node.tree_state.person.is_right_to_left and layout.width - room or 0
	else
		slide = max(0, min(slide, layout.width - room))
		if x then slide = max(x - room, min(slide, x)) end
	end
	typing.hidden_start_width = slide
	local shown = on:visible(0, huge)
	draw_token_backgrounds(list, el, on, shown.first, shown.last, -slide)
	draw_selection(list, el, shown.selection, -slide)
	list:text(layout, -slide, 0, el.color, nil, el.text_halo)
	for _, r in ipairs(shown.underline) do list:fill(r.x - slide, r.y + r.h - 2, r.w, 1, el.color) end
	for _, r in ipairs(shown.highlight) do list:fill(r.x - slide, r.y + r.h - 3, r.w, 2, el.color) end
	if x and y and h and el.caret_color and node.tree_state.is_window_active and node.tree_state.focused_path == node.path then
		draw_caret(list, el, x - slide, y, h, el.caret_color)
	end
	draw_drop_position(list, node, el, on, -slide)
end

-- Stores where a node is drawn, and marks its old and new area to be drawn again if necessary.
-- list: the content of the node. It can extend beyond its box, for example with shadows.
local function update_drawn_position(hub, node, x, y, fresh, list)
	--: is(hub, TreeState)
	--: is(node, Node)
	--: is(x, Number)
	--: is(y, Number)
	--: is(fresh, Boolean)
	--: is(list, Optional(display_lists.DisplayList))
	--: returns()
	local at, w, h = node.drawn_position, node.width, node.height
	if list and list.x0 < list.x1 then
		local x0, y0 = min(0, list.x0), min(0, list.y0)
		x, y, w, h = x + x0, y + y0, max(w, list.x1) - x0, max(h, list.y1) - y0
	end
	if at then
		if not fresh and at.x == x and at.y == y and at.width == w and at.height == h then return end
		add_damage(hub, at)
		at.x, at.y, at.width, at.height = x, y, w, h
	else
		at = { x = x, y = y, width = w, height = h }
		--: is(at, DrawnPosition)
		node.drawn_position = at
	end
	add_damage(hub, at)
end

-- Marks an item that exists but isn't visible anymore as hidden.
local function mark_hidden(hub, node)
	--: is(hub, TreeState)
	--: is(node, Node)
	--: returns()
	if node.drawn_position then
		add_damage(hub, node.drawn_position)
		node.drawn_position = nil
	end
	for _, child in ipairs(node.children) do mark_hidden(hub, child) end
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
		local left, top, w, h, round = corners.x - x, corners.y - y, corners.width, corners.height, min(corners.corner_radius_px, corners.width / 2, corners.height / 2)
		if (display_list.x0 < left + round or display_list.x1 > left + w - round) and (display_list.y0 < top + round or display_list.y1 > top + h - round) then
			n, cuts = n + 1, cuts or {}
			--: is(cuts, List(ClippedDrawing))
			local cut = cuts[n]
			if not cut or cut.unclipped_list ~= display_list or cut.x ~= left or cut.y ~= top or cut.width ~= w or cut.height ~= h or cut.corner_radius_px ~= round then
				local made = display_lists.new()
				made:group(display_list, { clip_shape = { x = left, y = top, width = w, height = h, corner_radius = round } })
				cut = { unclipped_list = display_list, x = left, y = top, width = w, height = h, corner_radius_px = round, clipped_list = made }
				--: is(cut, ClippedDrawing)
				cuts[n] = cut
				if node.drawn_position then add_damage(node.tree_state, node.drawn_position) end
			end
			display_list = cut.clipped_list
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
local function collect_drawings(hub, on, node, owner, x, y, x0, y0, x1, y1, now)
	--: is(hub, TreeState)
	--: is(on, DrawingPass)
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
	if node.y == -huge then return mark_hidden(hub, node) end
	local el, scale = node.element, hub.scale
	if not now and el.discriminator == "group" and (el.effects or el.is_drawn_last) then
		local later = el.is_drawn_last and on.nodes_drawn_last or on.nodes_with_effects
		later[#later + 1] = { node = node, owner = owner, rounded_clip = on.rounded_clip, x = x, y = y, clip_left_px = x0, clip_top_px = y0, clip_right_px = x1, clip_bottom_px = y1 }
		return
	end
	if el.control then owner = node elseif is_merged_with_inner_control(el) then owner = find_outermost_control_element(node) or owner end
	x, y = x + node.x, y + node.y
	node.drawn_x, node.drawn_y = x, y
	local a, b, c, d = x0, y0, x1, y1
	if clips_its_content(el) then
		local border = el.discriminator == "group" and el.clip_border and el.clip_border.border_width_px or 0
		local left, w, around = x + border, node.width - 2 * border, node.view_state and node.parent

		-- What extends beyond the sides of a view, such as the shadows of its items, is visible up to the edge of the view's parent.
		if around then
			local off = node.x
			while around.element.discriminator == "part" and around.parent do around, off = around.parent, off + around.x end
			left, w = x - off, around.width
		end

		x0, y0 = max(x0, floor(left * scale + 0.5)), max(y0, floor((y + border) * scale + 0.5))
		x1, y1 = min(x1, floor((left + w) * scale + 0.5)), min(y1, floor((y + node.height - border) * scale + 0.5))
	end
	if el.discriminator == "text" or el.discriminator == "drawing" then
		if get_long_text_editor(el) then
			local top, bottom, typing = max(0, y0 / scale - y), min(node.height, y1 / scale - y), get_text_view_state(node)
			if not node.display_list or top < typing.first_drawn_y or bottom > typing.last_drawn_y then
				-- Also draw one visible height above and below, so that not every scroll step draws the text again.
				node.display_list, typing.first_drawn_y, typing.last_drawn_y = nil, top - (bottom - top), 2 * bottom - top
			end
		end
		local part = nil
		--: is(part, Optional(controls.Box))
		local is_parted = el.discriminator == "drawing" and el.needs_visible_box == true
		if is_parted then
			local left, top = max(0, x0 / scale - x), max(0, y0 / scale - y)
			local before = node.visible_box
			part = { x = left, y = top, width = max(0, min(node.width, x1 / scale - x) - left), height = max(0, min(node.height, y1 / scale - y) - top) }
			if not before or before.x ~= part.x or before.y ~= part.y or before.width ~= part.width or before.height ~= part.height then node.display_list = nil end
			node.visible_box = part
		end
		local list = node.display_list
		local fresh = not list
		if not list then
			list = display_lists.new()
			if el.discriminator == "text" then draw_text(list, node, el) else
				local status = compute_drawing_status(hub, owner)
				if part then status.visible_box, status.pixels_per_unit = part, scale end
				el.draw(list, node.width, node.height, el.draw_arguments, status)
			end
			node.display_list = list
		end
		if not on.is_one_picture then update_drawn_position(hub, node, x, y, fresh, list) end
		-- The marks beside changed lines are in the space around the text, unless its left edge is clipped by something else.
		local has_marks = el.discriminator == "text" and el.editor ~= nil and el.editor.differs ~= nil
		if has_marks and x0 == floor(x * scale + 0.5) then x0 = x0 - ceil(2 * CHANGE_MARK_WIDTH_PX * scale) end
		local leaves = on.placed_lists
		leaves[#leaves + 1] = { x = x, y = y, display_list = clip_to_rounded_corners(node, list, on.rounded_clip, x, y), clip_left_px = x0, clip_top_px = y0, clip_right_px = x1, clip_bottom_px = y1 }
	else
		-- The view itself can become visible, and its unchanged content doesn't report that.
		if node.view_state and not on.is_one_picture then update_drawn_position(hub, node, x, y, false) end
		local clip, corners = el.discriminator == "group" and el.clip_border, on.rounded_clip
		local inside = corners
		if clip and clip.corner_radius_px > 0 then
			local made = { x = x + clip.border_width_px, y = y + clip.border_width_px, width = node.width - 2 * clip.border_width_px, height = node.height - 2 * clip.border_width_px, corner_radius_px = clip.corner_radius_px, enclosing_clip = corners }
			--: is(made, RoundedClip)
			inside = made
		end
		for _, child in ipairs(node.children) do
			if child.element.discriminator == "drawing" then on.rounded_clip = corners else on.rounded_clip = inside end
			if get_overlay_placement(child.element) then
				-- Overlays are drawn at the end.
			elseif clip and child.element.discriminator == "drawing" then collect_drawings(hub, on, child, owner, x, y, a, b, c, d, false)
			else collect_drawings(hub, on, child, owner, x, y, x0, y0, x1, y1, false) end
		end
		local framed = node.view_state and node.view_state.selection_frame
		if framed then on.placed_lists[#on.placed_lists + 1] = { x = x, y = y, display_list = framed.display_list, clip_left_px = x0, clip_top_px = y0, clip_right_px = x1, clip_bottom_px = y1 } end
		on.rounded_clip = corners
	end
end

-- Returns the transformation for the rotation and scale of a group, around the center of a box of this size, or nil if it has none.
local function compute_effect_transform(as, w, h)
	--: is(as, elements.GroupEffects)
	--: is(w, Number)
	--: is(h, Number)
	if not as.rotation_radians and not as.scale then return nil end
	return display_lists.create_rotation_scale_affine(w / 2, h / 2, as.rotation_radians or 0, as.scale or 1, as.scale or 1)
end

local function compute_clip_shape(cut, w, h)
	--: is(cut, style_sheets.ClipShape)
	--: is(w, Number)
	--: is(h, Number)
	--: returns(shapes.Shape)
	if cut.discriminator == "round" then return { x = 0, y = 0, width = w, height = h, corner_radius = cut.corner_radius_rem }
	elseif cut.discriminator == "ellipse" then return { x = 0, y = 0, width = w, height = h, corners = { w / 2, h / 2, w / 2, h / 2, w / 2, h / 2, w / 2, h / 2 } } end
	local contour = {}
	--: is(contour, harfbuzz.Contour)
	for i, p in ipairs(cut.points) do
		local point = { p[1] * w, p[2] * h, 1 }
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
	for i, one in ipairs(a) do
		local two = b[i]
		if not two or one.display_list ~= two.display_list or one.x ~= two.x or one.y ~= two.y or one.clip_left_px ~= two.clip_left_px or one.clip_top_px ~= two.clip_top_px or one.clip_right_px ~= two.clip_right_px
			or one.clip_bottom_px ~= two.clip_bottom_px then return false end
	end
	return true
end

-- The maximum extent of a picture in each direction, in device pixels.
local MAX_PICTURE_EXTENT_PX = 1e6

local draw_deferred_nodes

-- Draws a node as one picture with positions relative to it, so that it doesn't have to be drawn again when it moves.
local function collect_picture(hub, on, l, as)
	--: is(hub, TreeState)
	--: is(on, DrawingPass)
	--: is(l, DeferredNode)
	--: is(as, elements.GroupEffects)
	--: returns()
	local node, scale, leaves = l.node, hub.scale, {}
	--: is(leaves, List(PlacedDisplayList))
	local x, y, w, h = l.x + node.x, l.y + node.y, node.width, node.height
	local inner = create_drawing_pass(leaves, true)
	collect_drawings(hub, inner, node, l.owner, -node.x, -node.y, -MAX_PICTURE_EXTENT_PX, -MAX_PICTURE_EXTENT_PX, MAX_PICTURE_EXTENT_PX, MAX_PICTURE_EXTENT_PX, true)
	draw_deferred_nodes(hub, inner)
	node.drawn_x, node.drawn_y = x, y
	local before, list = node.picture, node.display_list
	local under, root = as.backdrop, node
	while under and root.parent do root = root.parent end
	local fresh = not before or not list or not are_placed_lists_equal(before.leaves, leaves) or before.w ~= w or before.h ~= h or before.high ~= root.height
	if fresh or not list then
		local inside = display_lists.new()
		if under then
			local all, moved = display_lists.new(), display_lists.new()
			under.draw(all, root.width, root.height, under.draw_arguments, compute_drawing_status(hub, nil))
			moved:group(all, { translation_x = -x, translation_y = -y })
			inside:group(moved, { clip_shape = { x = 0, y = 0, width = w, height = h } })
		end
		for _, leaf in ipairs(leaves) do
			local into, some = inside, leaf.clip_left_px > -MAX_PICTURE_EXTENT_PX or leaf.clip_top_px > -MAX_PICTURE_EXTENT_PX or leaf.clip_right_px < MAX_PICTURE_EXTENT_PX or leaf.clip_bottom_px < MAX_PICTURE_EXTENT_PX
			if some then into = display_lists.new() end
			into:group(leaf.display_list, { translation_x = leaf.x, translation_y = leaf.y })
			if some then
				inside:group(into, { clip_shape = { x = leaf.clip_left_px / scale, y = leaf.clip_top_px / scale, width = (leaf.clip_right_px - leaf.clip_left_px) / scale, height = (leaf.clip_bottom_px - leaf.clip_top_px) / scale } })
			end
		end
		list = display_lists.new()
		list:group(inside, { transform = compute_effect_transform(as, w, h), opacity = as.opacity, blend_mode = as.blend_mode, clip_shape = as.clip_shape and compute_clip_shape(as.clip_shape, w, h) })
		node.display_list, node.picture = list, { leaves = leaves, w = w, h = h, high = root.height }
	end
	if not on.is_one_picture then update_drawn_position(hub, node, x, y, fresh, list) end
	local out = on.placed_lists
	out[#out + 1] = { x = x, y = y, display_list = clip_to_rounded_corners(node, list, l.rounded_clip, x, y), clip_left_px = l.clip_left_px, clip_top_px = l.clip_top_px, clip_right_px = l.clip_right_px, clip_bottom_px = l.clip_bottom_px }
end

function draw_deferred_nodes(hub, on)
	--: is(hub, TreeState)
	--: is(on, DrawingPass)
	--: returns()
	for _, l in ipairs(on.nodes_with_effects) do
		local as = get_group_effects(l.node.element)
		if as then collect_picture(hub, on, l, as) end
	end
	for _, l in ipairs(on.nodes_drawn_last) do
		local alone, as = create_drawing_pass(on.placed_lists, on.is_one_picture), get_group_effects(l.node.element)
		alone.rounded_clip = l.rounded_clip
		if as then collect_picture(hub, alone, l, as) else collect_drawings(hub, alone, l.node, l.owner, l.x, l.y, l.clip_left_px, l.clip_top_px, l.clip_right_px, l.clip_bottom_px, true) end
		draw_deferred_nodes(hub, alone)
	end
end

-- Updates the UI. Returns its whole content as one display list, and the areas in device pixels that differ from the previous one. Returns
-- nil and an empty list if nothing has changed.
function UI:create_frame()
	--: returns(Optional(display_lists.DisplayList), List(regions.PixelBounds))
	self:update()
	place_overlays(self)
	local hub, rects, leaves = self.tree_state, {}, {}
	--: is(rects, List(regions.PixelBounds))
	--: is(leaves, List(PlacedDisplayList))
	if not hub.is_redraw_needed then return nil, rects end
	local w, h, scale = ceil(self.width * hub.scale), ceil(self.height * hub.scale), hub.scale
	local on = create_drawing_pass(leaves, false)
	collect_drawings(hub, on, self.root, nil, 0, 0, 0, 0, w, h, false)
	draw_deferred_nodes(hub, on)
	for _, top in ipairs(hub.overlays) do
		local owner, over = top.parent, create_drawing_pass(leaves, false)
		while owner and not owner.element.control do owner = owner.parent end
		collect_drawings(hub, over, top, owner, 0, 0, 0, 0, w, h, false)
		draw_deferred_nodes(hub, over)
	end
	for _, r in ipairs(regions.clip_to_size(hub.damage_rects, w, h)) do rects[#rects + 1] = r end
	local all = display_lists.new()
	for _, leaf in ipairs(leaves) do
		local x, y = leaf.x, leaf.y
		all:group(leaf.display_list, { translation_x = x, translation_y = y, clip_rect = { x = leaf.clip_left_px / scale - x, y = leaf.clip_top_px / scale - y, width = (leaf.clip_right_px - leaf.clip_left_px) / scale, height = (leaf.clip_bottom_px - leaf.clip_top_px) / scale } })
	end
	hub.damage_rects, hub.damage_rect_count, hub.is_redraw_needed = {}, 0, false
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
	local seen = node and node.view_state
	if not node or not seen then return false end
	local key, offset, x = seen.scroll_anchor.item_key, seen.scroll_anchor.item_offset_px, seen.scroll_anchor.horizontal_offset_px
	set_scroll_anchor(node, seen, key, seen.scroll_anchor.item_index, offset - dy, x and x - (dx or 0) * (self.tree_state.person.is_right_to_left and -1 or 1))
	seen.stays_at_end = dy > 0 and node.element.discriminator == "view" and node.element.single_element ~= nil and seen.scroll_anchor.item_offset_px > offset - dy + 0.5
	if dx and dx ~= 0 then
		for long in pairs(self.tree_state.long_text_nodes) do
			local on = self.tree_state.nodes_by_path[long.path] == long and is_node_inside(long, node) and get_long_text_editor(long.element)
			if on and scroll_text_sideways(long, on, (get_text_view_state(long).horizontal_scroll_position or 0) + dx) then return true end
		end
	end
	return seen.scroll_anchor.item_key ~= key or seen.scroll_anchor.item_offset_px ~= offset or seen.scroll_anchor.horizontal_offset_px ~= x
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
	local el = view and view.element
	if not view or not el or not last or el.discriminator ~= "view" then return false end
	local key = key_from_path_component(last)
	local _, there = el.item_source.find_index_of(key)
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
local function describe_difference(node, el)
	--: is(node, Node)
	--: is(el, elements.Element)
	--: returns(Optional(String))
	local old, path = node.element, node.path
	if old.key ~= el.key then return path .. ": another key" end
	if are_controls_different(old.control, el.control) then return path .. ": what it is" end
	if old.discriminator == "text" and el.discriminator == "text" then
		if old.text ~= el.text or old.color ~= el.color or old.editor_revision ~= el.editor_revision or old.highlight_revision ~= el.highlight_revision or old.highlight_colors ~= el.highlight_colors or old.style ~= el.style or old.editor ~= el.editor then
			return path .. ": the text " .. el.text
		end
	elseif old.discriminator == "drawing" and el.discriminator == "drawing" then
		if old.draw ~= el.draw then return path .. ": its draw function is made in the part, so it is drawn each time" end
		if not are_draw_arguments_equal(old.draw_arguments, el.draw_arguments) or old.width ~= el.width or old.height ~= el.height then return path .. ": the drawing" end
	elseif old.discriminator == "group" and el.discriminator == "group" then
		if old.layout_manager ~= el.layout_manager then return path .. ": its arrangement is made in the part, so it is placed each time" end
		if #old.children ~= #el.children then return path .. ": the children" end
		for i, child in ipairs(el.children) do
			local at = node.children[i]
			local what = at and describe_difference(at, child)
			if what then return what end
		end
	elseif old.discriminator == "view" and el.discriminator == "view" then
		if old.item_source ~= el.item_source or old.create_item_element ~= el.create_item_element or old.scrolling_layout ~= el.scrolling_layout or old.scroll_position ~= el.scroll_position or old.create_placeholder ~= el.create_placeholder
			or old.scroll_bar_state ~= el.scroll_bar_state or old.should_fit_content ~= el.should_fit_content or old.reports_content_height ~= el.reports_content_height then
			return path .. ": what the view shows, or it is made in the part"
		end
		local only, at = el.single_element, node.children[1]
		if only and at then return describe_difference(at, only) end
	elseif old.discriminator == "part" and el.discriminator == "part" then
		if old.argument ~= el.argument or old.create_element ~= el.create_element then return path .. ": the part" end
	else
		return path .. ": " .. old.discriminator .. " is now " .. el.discriminator
	end
	return nil
end

local function describe_view_difference(node, el)
	--: is(node, Node)
	--: is(el, elements.ViewElement)
	--: returns(Optional(String))
	local seen = node.view_state
	if not seen then return nil end
	if el.item_source.count_items() ~= seen.item_count then return node.path .. ": how many there are" end
	for i, child in ipairs(node.children) do
		if (el.item_source.find_key_at(seen.first_index + i - 1) or PLACEHOLDER_KEY_PREFIX .. seen.first_index + i - 1) ~= child.key then return node.path .. ": the order" end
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
		local el, child = node.element, node.children[1]
		local worked, what = pcall(function()
			return change_tracking.run_untracked(function()
				if el.discriminator == "part" and child then return describe_difference(child, el.create_element(el.argument)) or "" end
				if el.discriminator == "view" then return describe_view_difference(node, el) or "" end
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
	local around = node.parent
	while around do
		if get_group_effects(around.element) then return around end
		if get_overlay_placement(around.element) then return nil end
		around = around.parent
	end
	return nil
end

-- Converts a point around a picture to a point inside of it, by inverting the picture's transformation.
local function point_to_picture_coordinates(whole, x, y)
	--: is(whole, Node)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(Number, Number)
	local as = get_group_effects(whole.element)
	x, y = x - whole.drawn_x, y - whole.drawn_y
	local map = as and compute_effect_transform(as, whole.width, whole.height)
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
	local whole = find_enclosing_picture(node)
	if not whole then return x, y end
	x, y = M.point_to_node_coordinates(whole, x, y)
	return point_to_picture_coordinates(whole, x, y)
end

-- Returns the bounding box in the UI of a box in the coordinates of node.drawn_x and node.drawn_y.
function M.compute_bounding_box(node, x, y, w, h)
	--: is(node, Node)
	--: is(x, Number)
	--: is(y, Number)
	--: is(w, Number)
	--: is(h, Number)
	--: returns(Number, Number, Number, Number)
	local whole = find_enclosing_picture(node)
	while whole do
		local as = get_group_effects(whole.element)
		local map = as and compute_effect_transform(as, whole.width, whole.height)
		if map then
			local a, b, c, d, e, f = map.a, map.b, map.c, map.d, map.e, map.f
			local x0, y0 = a * x + c * y + e, b * x + d * y + f
			local x1, y1 = x0 + min(0, a * w) + min(0, c * h), y0 + min(0, b * w) + min(0, d * h)
			x, y, w, h = x1, y1, abs(a * w) + abs(c * h), abs(b * w) + abs(d * h)
		end
		x, y = x + whole.drawn_x, y + whole.drawn_y
		whole = find_enclosing_picture(whole)
	end
	return x, y, w, h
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
		local el = node.element
		local round = el.discriminator == "drawing" and el.background_corner_radius or nil
		local box = round and compute_node_box(node)
		if round and box then out[#out + 1] = { x = box.x, y = box.y, width = box.width, height = box.height, corner_radius_px = round } end
		for _, one in ipairs(node.children) do walk(one) end
	end
	walk(self.root)
	return out
end

-- Returns the bounding box in the UI of a node, including its transformation.
function M.compute_visible_box(node)
	--: is(node, Node)
	--: returns(Number, Number, Number, Number)
	local as = get_group_effects(node.element)
	local x, y, w, h = node.drawn_x, node.drawn_y, node.width, node.height
	if as and (as.rotation_radians or as.scale) then
		-- Uses a child, because the coordinates of a child include the node's own transformation.
		local child = node.children[1]
		if child then return M.compute_bounding_box(child, 0, 0, w, h) end
	end
	return M.compute_bounding_box(node, x, y, w, h)
end

-- Returns whether a point in the coordinates of a picture is inside the picture's clip shape.
local function is_inside_clip_shape(whole, x, y)
	--: is(whole, Node)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(Boolean)
	local as, w, h = get_group_effects(whole.element), whole.width, whole.height
	local cut = as and as.clip_shape
	if not cut then return true end
	if x < 0 or y < 0 or x >= w or y >= h then return false end
	if cut.discriminator == "round" then
		local r = min(cut.corner_radius_rem, w / 2, h / 2)
		local dx, dy = max(0, r - x, x - w + r), max(0, r - y, y - h + r)
		return dx * dx + dy * dy <= r * r
	elseif cut.discriminator == "ellipse" then
		return (2 * x / w - 1) ^ 2 + (2 * y / h - 1) ^ 2 <= 1
	end
	local inside, before = false, cut.points[#cut.points]
	for _, p in ipairs(cut.points) do
		if before then
			local ax, ay, bx, by = before[1] * w, before[2] * h, p[1] * w, p[2] * h
			if (ay > y) ~= (by > y) and x < (bx - ax) * (y - ay) / (by - ay) + ax then inside = not inside end
		end
		before = p
	end
	return inside
end

local function add_pictures(node, nodes, last)
	--: is(node, Node)
	--: is(nodes, List(Node))
	--: is(last, List(Node))
	--: returns()
	for _, child in ipairs(node.children) do
		local el = child.element
		if child.drawn_x ~= -huge and child.y ~= -huge and not get_overlay_placement(el) then
			if not get_group_effects(el) then add_pictures(child, nodes, last)
			elseif el.discriminator == "group" and el.is_drawn_last then last[#last + 1] = child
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
	local typing = get_text_view_state(node)
	if typing.drop_byte_offset == byte_offset then return end
	typing.drop_byte_offset, node.display_list, node.tree_state.is_redraw_needed = byte_offset, nil, true
end

-- Draws a selection frame over a view, from one corner to the opposite one in coordinates of the UI. selection_frame: nil removes it.
function M.set_selection_frame(node, selection_frame, from_x, from_y, to_x, to_y)
	--: is(node, Node); is(selection_frame, Optional(controls.SelectionFrame)); is(from_x, Number); is(from_y, Number); is(to_x, Number); is(to_y, Number)
	--: returns()
	local seen, hub, x, y = node.view_state, node.tree_state, node.drawn_x, node.drawn_y
	if not seen then return end
	local before = seen.selection_frame
	if before then add_damage(hub, { x = x + before.position.x, y = y + before.position.y, width = before.position.width, height = before.position.height }) end
	seen.selection_frame = nil
	if not selection_frame then return end
	local left, top = max(0, min(from_x, to_x) - x), max(0, min(from_y, to_y) - y)
	local at = { x = left, y = top, width = min(node.width, max(from_x, to_x) - x) - left, height = min(node.height, max(from_y, to_y) - y) - top } --: is(at, DrawnPosition)
	if at.width <= 0 or at.height <= 0 then return end
	local list = display_lists.new()
	list:fill(at.x, at.y, at.width, at.height, selection_frame.fill_color)
	local function outline(by, color)
		--: is(by, Number); is(color, Number)
		--: returns()
		local w, h = at.width - 2 * by, at.height - 2 * by
		if w <= 2 or h <= 2 then return end
		list:fill(at.x + by, at.y + by, w, 1, color)
		list:fill(at.x + by, at.y + by + h - 1, w, 1, color)
		list:fill(at.x + by, at.y + by + 1, 1, h - 2, color)
		list:fill(at.x + by + w - 1, at.y + by + 1, 1, h - 2, color)
	end
	outline(0, selection_frame.line_color)
	if selection_frame.inner_line_color then outline(1, selection_frame.inner_line_color) end
	seen.selection_frame = { position = at, display_list = list }
	add_damage(hub, { x = x + at.x, y = y + at.y, width = at.width, height = at.height })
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
		local el = one.element
		if el.discriminator == "view" then return true end
		if el.discriminator == "drawing" then return one.parent ~= node end
		if el.discriminator == "text" then
			if el.editor then return true end
			for _, line in ipairs(text_layout(one, el).lines) do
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
