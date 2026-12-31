-- The accessible content of a UI: a tree for screen readers that is created from the description of the UI on request. Nothing is
-- computed if nobody asks. It's independent of protocols; ui.atspi implements one.
--
--   meaning.new(ui) -> meaning. An id is a string: "" for the whole UI, otherwise the path of an element. Selectable items in a
--   view with an `is` have the path of the item, whether it's currently created or not. The id of a column is that of its table, # and
--   its number. The table is its parent, but doesn't count it as a child.
--   A cell of a table that draws its cells itself has the path of the table, ##, its column, # and the key of its row.
--   Content that a control draws itself without elements (controls.Is.inner) has the path of the control, #~ and its key.
--   meaning:about(id) -> About, or nil if the element doesn't exist any more
--   meaning:child(id, i) -> id, or nil if it isn't loaded yet; meaning:parent(id) -> id, index
--   meaning:focus() -> the id of the focused element; in a view, that of the active item
--   meaning:at(x, y) -> the id of the innermost element there
--   meaning:press(id), meaning:show(id), meaning:take_focus(id) -> whether that was possible
local change_tracking = require("object_store.change_tracking")
local controls = require("ui.control")
local elements = require("ui.elements")
local element_trees = require("ui.element_tree")

local M = {}

local huge = math.huge

-- In logical pixels of the UI.
--: Box = { x = Number, y = Number, width = Number, height = Number }
-- box: nil if it isn't visible. count: the number of children; many: the children are items of a view, most of which aren't created.
--: AccessibleObject = { control = controls.ControlProperties, is_focused = Boolean, box = Optional(Box), child_count = Number, are_children_virtual = Boolean }

-- Roles whose name covers all of their content (ARIA's "children presentational", and menu items).
local ROLES_WITHOUT_ACCESSIBLE_CHILDREN = { button = true, checkbox = true, radio = true, option = true, menuitem = true, menuitemcheckbox = true,
	menuitemradio = true, scrollbar = true, slider = true, meter = true, separator = true, switch = true, tab = true, img = true }
--: is(ROLES_WITHOUT_ACCESSIBLE_CHILDREN, Map(String, Boolean))

local AccessibilityTree = {}
AccessibilityTree.__index = AccessibilityTree

function M.new(element_tree)
	--: is(element_tree, element_trees.UI)
	--: returns(AccessibilityTree)
	return setmetatable({ ui = element_tree }, AccessibilityTree)
end

local function is_text_node(node)
	--: is(node, element_trees.Node)
	--: returns(Boolean)
	return node.element.discriminator == "text"
end

-- Whether node is an item of a view that has an `is`.
local function is_view_item(node)
	--: is(node, element_trees.Node)
	--: returns(Boolean)
	local above = node.parent
	return above ~= nil and above.view_state ~= nil and above.element.control ~= nil
end

-- The closest descendants of node that have an `is`, in the order of the description.
local function collect_accessible_nodes(node, should_skip_texts, accessible_nodes)
	--: is(node, element_trees.Node)
	--: is(should_skip_texts, Boolean)
	--: is(accessible_nodes, List(element_trees.Node))
	--: returns()
	for _, child in ipairs(node.children) do
		if child.element.control or is_text_node(child) and not should_skip_texts then accessible_nodes[#accessible_nodes + 1] = child else collect_accessible_nodes(child, should_skip_texts, accessible_nodes) end
	end
end

local function list_accessible_nodes(node)
	--: is(node, element_trees.Node)
	--: returns(List(element_trees.Node))
	local nodes, is = {}, node.element.control
	--: is(nodes, List(element_trees.Node))
	collect_accessible_nodes(node, is ~= nil and ROLES_WITHOUT_ACCESSIBLE_CHILDREN[is.role] == true, nodes)
	return nodes
end

local function get_accessible_view(node)
	--: is(node, element_trees.Node)
	--: returns(Optional(elements.ViewElement))
	local el = node.element
	if el.discriminator == "view" and el.control then return el end
	return nil
end

-- The `is` in a description, without creating the element.
local function find_control(element)
	--: is(element, elements.Element)
	--: returns(Optional(controls.ControlProperties))
	for _ = 1, 10 do
		if element.control then return element.control end
		if element.discriminator == "part" then
			element = element.create_element(element.argument)
		elseif element.discriminator == "group" and #element.children == 1 then
			element = element.children[1] or element
		else return nil end
	end
	return nil
end

-- For an item that isn't created: the view and the item's key.
local function find_uncreated_item(self, id)
	--: is(self, AccessibilityTree)
	--: is(id, String)
	--: returns(Optional(element_trees.Node), Optional(elements.ViewElement), Optional(String))
	local above, last = id:match("^(.*)/([^/]*)$")
	local node = above and self.ui.tree_state.nodes_by_path[above]
	local view = node and get_accessible_view(node)
	if not node or not view or not last then return nil, nil, nil end
	local key = element_trees.key_from_path_component(last)
	local _, there = view.item_source.find_index_of(key)
	if not there then return nil, nil, nil end
	return node, view, key
end

-- The node for an id: the part of an item, or the element itself.
local function find_node(self, id)
	--: is(self, AccessibilityTree)
	--: is(id, String)
	--: returns(Optional(element_trees.Node))
	if id == "" then return self.ui.root end
	local node = self.ui.tree_state.nodes_by_path[id]
	if node and node.parent then return node end
	return nil
end

local function compute_visible_box(node)
	--: is(node, element_trees.Node)
	--: returns(Optional(Box))
	if node.y == -huge or node.drawn_x == -huge or not node.drawn_position and #node.children == 0 then return nil end
	local x, y, w, h = element_trees.compute_visible_box(node)
	return { x = x, y = y, width = w, height = h }
end

-- Splits the id of a column into its table and its number.
local function find_column(self, id)
	--: is(self, AccessibilityTree)
	--: is(id, String)
	--: returns(Optional(String), Optional(String))
	local above, number = id:match("^(.*[^/])#(%d+)$")
	local node = above and self.ui.tree_state.nodes_by_path[above]
	local columns = node and node.element.control and node.element.control.column_names
	return columns and columns[tonumber(number) or 0], above
end

-- For a cell that a table draws itself: the table, its cells, the number of columns, the column and the key of the row.
--: DrawnCellReference = { table_path = String, table_node = element_trees.Node, table_cells = controls.TableCells, column_count = Number, column_index = Number, row_key = String }
local function find_drawn_cell(self, id)
	--: is(self, AccessibilityTree)
	--: is(id, String)
	--: returns(Optional(DrawnCellReference))
	local above, number, key = id:match("^(.-)##(%d+)#(.*)$")
	local node = above and self.ui.tree_state.nodes_by_path[above]
	local is = node and node.element.control
	local cells = is and is.table_cells
	if not above or not node or not is or not cells or not key then return nil end
	return { table_path = above, table_node = node, table_cells = cells, column_count = #(is.column_names or {}), column_index = tonumber(number) or 0, row_key = key }
end
local function format_cell_id(table_path, column_index, row_key)
	--: is(table_path, String); is(column_index, Number); is(row_key, String)
	--: returns(String)
	return ("%s##%d#%s"):format(table_path, column_index, row_key)
end

-- What is drawn in a control without elements: the control, what it is, and which one it is.
--: InnerControlReference = { control_path = String, node = element_trees.Node, inner_control = controls.InnerControl, index_in_parent = Number }
local function find_inner_control(self, id)
	--: is(self, AccessibilityTree)
	--: is(id, String)
	--: returns(Optional(InnerControlReference))
	local above, key = id:match("^(.-)#~(.*)$")
	local node = above and self.ui.tree_state.nodes_by_path[above]
	local inner = node and node.element.control and node.element.control.list_inner_controls
	if not above or not node or not inner then return nil end
	for i, inner_control in ipairs(inner()) do
		if inner_control.key == key then return { control_path = above, node = node, inner_control = inner_control, index_in_parent = i } end
	end
	return nil
end

local function list_inner_controls(node)
	--: is(node, element_trees.Node)
	--: returns(Optional(List(controls.InnerControl)))
	local inner = node.element.control and node.element.control.list_inner_controls
	return inner and inner() or nil
end

function AccessibilityTree:describe_object(id)
	--: is(id, String)
	--: returns(Optional(AccessibleObject))
	local inside = find_inner_control(self, id)
	if inside then
		local box, at = compute_visible_box(inside.node), inside.inner_control.box
		local about = { control = inside.inner_control.control, is_focused = false, box = box and at and { x = box.x + at.x, y = box.y + at.y, width = at.width, height = at.height } or nil, child_count = 0, are_children_virtual = false }
		--: is(about, AccessibleObject)
		return about
	end
	local own = find_drawn_cell(self, id)
	if own then
		local said, box = own.table_cells.describe_cell(own.row_key, own.column_index), compute_visible_box(own.table_node)
		if not said then return nil end
		local at, is = said.box, { role = "gridcell", name = said.name, is_selected = said.is_selected }
		--: is(is, controls.ControlProperties)
		local about = { control = is, is_focused = self:get_focused_id() == id, box = box and at and { x = box.x + at.x, y = box.y + at.y, width = at.width, height = at.height } or nil, child_count = 0, are_children_virtual = false }
		--: is(about, AccessibleObject)
		return about
	end
	local column = find_column(self, id)
	if column then
		local about = { control = { role = "columnheader", name = column }, is_focused = false, box = nil, child_count = 0, are_children_virtual = false }
		--: is(about, AccessibleObject)
		return about
	end
	local node = find_node(self, id)
	local focused = self:get_focused_id() == id
	if not node then
		local _, view, key = find_uncreated_item(self, id)
		if not view or not key then return nil end
		local is = change_tracking.run_untracked(function()
			local said = find_control(view.create_item_element(key)) or { role = view.control and (view.control.role == "grid" or view.control.role == "treegrid") and "row" or "option", name = view.item_source.get_name(key) }
			--: is(said, controls.ControlProperties)
			return said
		end)
		local about = { control = is, is_focused = focused, box = nil, child_count = 0, are_children_virtual = false }
		--: is(about, AccessibleObject)
		return about
	end
	if id == "" then
		local is = { role = "window" }
		--: is(is, controls.ControlProperties)
		return { control = is, is_focused = false, box = { x = 0, y = 0, width = self.ui.width, height = self.ui.height }, child_count = #list_accessible_nodes(node), are_children_virtual = false }
	end
	local said = node
	if is_view_item(node) then said = element_trees.find_outermost_control_element(node) or node end
	local el, view = said.element, get_accessible_view(said)
	local is = el.control or { role = "text", name = el.discriminator == "text" and el.text or nil }
	--: is(is, controls.ControlProperties)
	local cells = is.table_cells
	if cells then return { control = is, is_focused = focused, box = compute_visible_box(node), are_children_virtual = true, child_count = (cells.count_rows() or 0) * #(is.column_names or {}) } end
	return { control = is, is_focused = focused, box = compute_visible_box(node), are_children_virtual = view ~= nil,
		child_count = view and change_tracking.run_untracked(function() return view.item_source.count_items() end) or #(list_inner_controls(said) or list_accessible_nodes(said)) }
end

function AccessibilityTree:get_child_id(id, index)
	--: is(id, String)
	--: is(index, Number)
	--: returns(Optional(String))
	local node = find_node(self, id)
	if not node then return nil end
	if id ~= "" and is_view_item(node) then node = element_trees.find_outermost_control_element(node) or node end
	local is, view = node.element.control, get_accessible_view(node)
	local cells, columns = is and is.table_cells, is and is.column_names
	if cells and columns then
		local key = cells.find_row_key(math.floor((index - 1) / #columns) + 1)
		return key and format_cell_id(id, (index - 1) % #columns + 1, key) or nil
	end
	if view then
		local key = change_tracking.run_untracked(function() return view.item_source.find_key_at(index) or "" end)
		return key ~= "" and node.path .. "/" .. element_trees.path_component_from_key(key) or nil
	end
	local inner = list_inner_controls(node)
	if inner then
		local inner_control = inner[index]
		return inner_control and node.path .. "#~" .. inner_control.key or nil
	end
	local child = list_accessible_nodes(node)[index]
	return child and child.path
end

function AccessibilityTree:get_parent_id(id)
	--: is(id, String)
	--: returns(Optional(String), Number)
	if id == "" then return nil, 0 end
	local inside = find_inner_control(self, id)
	if inside then return inside.control_path, inside.index_in_parent end
	local own = find_drawn_cell(self, id)
	if own then return own.table_path, ((own.table_cells.find_row_index(own.row_key) or 0) - 1) * own.column_count + own.column_index end
	local column, table_path = find_column(self, id)
	if column then return table_path, 0 end
	local node = find_node(self, id)
	if not node then
		local above, view, key = find_uncreated_item(self, id)
		if not above or not view or not key then return nil, 0 end
		return above.path, (view.item_source.find_index_of(key)) or 0
	end
	local above = node.parent
	if above and is_view_item(node) then
		local view = get_accessible_view(above)
		return above.path, view and view.item_source.find_index_of(node.key) or 0
	end
	while above and above.parent and not above.element.control do above = above.parent end
	if not above then return nil, 0 end
	local index = 0
	for i, child in ipairs(list_accessible_nodes(above)) do
		if child == node then index = i end
	end
	if not above.parent then return "", index end
	-- The element that has the `is` of an item uses the item's id.
	local item = above
	while item and not is_view_item(item) do item = item.parent end
	if item and element_trees.find_outermost_control_element(item) == above then return item.path, index end
	return above.path, index
end

function AccessibilityTree:get_focused_id()
	local path = self.ui.tree_state.focused_path
	local node = path and self.ui.tree_state.nodes_by_path[path]
	local is = node and node.element.control
	local cells = is and is.table_cells
	if path and cells then
		local key, column = cells.get_active_cell()
		if key and column then return format_cell_id(path, column, key) end
	end
	if path and is and is.active_item_key and node and node.view_state then return path .. "/" .. element_trees.path_component_from_key(is.active_item_key) end
	return path
end

local function does_node_contain_point(node, x, y)
	--: is(node, element_trees.Node)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(Boolean)
	local left, top, w, h = element_trees.compute_visible_box(node)
	return x >= left and y >= top and x < left + w and y < top + h
end

function AccessibilityTree:find_id_at(x, y)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(String)
	local id = ""
	local function into(node)
		--: is(node, element_trees.Node)
		--: returns()
		if node.drawn_x == -huge or node.y == -huge then return end
		for i = #node.children, 1, -1 do
			local child = node.children[i]
			if child and not element_trees.get_overlay_placement(child.element) and does_node_contain_point(child, x, y) then
				local is = child.element.control
				if is_view_item(child) then id = child.path elseif is or is_text_node(child) then id = child.path end
				if not is or not ROLES_WITHOUT_ACCESSIBLE_CHILDREN[is.role] then into(child) end
				return
			end
		end
	end
	local tops = self.ui.tree_state.overlays
	for i = #tops, 1, -1 do
		local top = tops[i]
		if id == "" and top and top.y ~= -huge and does_node_contain_point(top, x, y) then
			id = top.path
			into(top)
		end
	end
	if id == "" then into(self.ui.root) end
	local control = self.ui.tree_state.nodes_by_path[id]
	if control then
		local left, top = element_trees.compute_visible_box(control)
		for _, inner_control in ipairs(list_inner_controls(control) or {}) do
			local box = inner_control.box
			if box and x - left >= box.x and y - top >= box.y and x - left < box.x + box.width and y - top < box.y + box.height then return id .. "#~" .. inner_control.key end
		end
	end
	local table_node = self.ui.tree_state.nodes_by_path[id]
	local cells = table_node and table_node.element.control and table_node.element.control.table_cells
	if table_node and cells then
		local left, top = element_trees.compute_visible_box(table_node)
		local key, column = cells.find_cell_at(x - left, y - top)
		if key and column then return format_cell_id(id, column, key) end
	end
	-- The element that has the `is` of an item uses the item's id, and so do texts in the item, except in rows, whose cells have their own ids.
	local innermost = self.ui.tree_state.nodes_by_path[id]
	local node, speaks = innermost, innermost ~= nil and innermost.element.control ~= nil
	while node do
		if is_view_item(node) then
			local speaker = element_trees.find_outermost_control_element(node) or node
			local is = speaker.element.control
			local whole = not is or ROLES_WITHOUT_ACCESSIBLE_CHILDREN[is.role] == true
			return (whole or not speaks or innermost == speaker) and node.path or id
		end
		node = node.parent
	end
	return id
end

function AccessibilityTree:press_object(id)
	--: is(id, String)
	--: returns(Boolean)
	local about = self:describe_object(id)
	local press = about and about.control.press
	local node = find_node(self, id)
	if not about or not press or about.control.is_disabled or node and not self.ui:is_node_reachable(node) then return false end
	local box = about.box
	press({ x = box and box.width / 2 or 0, y = box and box.height / 2 or 0, element_width = box and box.width or 0, element_height = box and box.height or 0, press_count = 1,
		is_shift_pressed = false, is_ctrl_pressed = false, device = "reader" })
	self.ui:process_item_queries()
	return true
end

function AccessibilityTree:scroll_into_view(id)
	--: is(id, String)
	return self.ui:scroll_into_view(id)
end

function AccessibilityTree:set_focus(id)
	--: is(id, String)
	--: returns(Boolean)
	local about = self:describe_object(id)
	local node = find_node(self, id)
	if not about or not about.control.is_focusable or about.control.is_disabled or not node or not self.ui:is_node_reachable(node) then return false end
	self.ui:set_focus(id, true)
	return true
end

M.Meaning = AccessibilityTree

return M
