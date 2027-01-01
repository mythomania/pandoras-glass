-- The accessible objects of a UI: a tree for screen readers. It's created from the elements on request, so it costs nothing if no screen
-- reader is used. It doesn't depend on a protocol. ui.atspi implements one.
--
-- The id of the whole UI is "". The id of any other object is the path of its element. Other ids:
-- an item of a view with a `control`: the path that its element has or would have.
-- a table column: the path of the table, "#" and the number of the column. The table is its parent, but doesn't count it as a child.
-- a cell of a table that draws its cells itself: the path of the table, "##", the column, "#" and the key of the row.
-- an inner control without an element (ControlProperties.list_inner_controls): the path of the control, "#~" and its key.
local change_tracking = require("object_store.change_tracking")
local controls = require("ui.control")
local elements = require("ui.elements")
local element_trees = require("ui.element_tree")

local M = {}

local huge = math.huge

--: local Box = controls.Box
-- box: in logical pixels of the UI, nil if the object isn't visible. are_children_virtual: the children are items of a view, most of which
-- have no elements.
--: AccessibleObject = { control = controls.ControlProperties, is_focused = Boolean, box = Optional(Box), child_count = Number, are_children_virtual = Boolean }

-- Roles whose name includes all of their content ("children presentational" in ARIA, and menu items).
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

-- Returns whether a node is an item of a view with a `control`.
local function is_view_item(node)
	--: is(node, element_trees.Node)
	--: returns(Boolean)
	local parent = node.parent
	return parent ~= nil and parent.view_state ~= nil and parent.element.control ~= nil
end

-- Collects the closest descendants with a `control`, in the order of the description.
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
	local nodes, control = {}, node.element.control
	--: is(nodes, List(element_trees.Node))
	collect_accessible_nodes(node, control ~= nil and ROLES_WITHOUT_ACCESSIBLE_CHILDREN[control.role] == true, nodes)
	return nodes
end

local function get_accessible_view(node)
	--: is(node, element_trees.Node)
	--: returns(Optional(elements.ViewElement))
	local element = node.element
	if element.discriminator == "view" and element.control then return element end
	return nil
end

-- Returns the `control` in a description without creating the element.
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

-- Returns the view and the key of an item without an element.
local function find_uncreated_item(self, id)
	--: is(self, AccessibilityTree)
	--: is(id, String)
	--: returns(Optional(element_trees.Node), Optional(elements.ViewElement), Optional(String))
	local parent_id, path_component = id:match("^(.*)/([^/]*)$")
	local node = parent_id and self.ui.tree_state.nodes_by_path[parent_id]
	local view = node and get_accessible_view(node)
	if not node or not view or not path_component then return nil, nil, nil end
	local key = element_trees.key_from_path_component(path_component)
	local _, index = view.item_source.find_index_of(key)
	if not index then return nil, nil, nil end
	return node, view, key
end

-- Returns the node for an id: the part of an item, or the element itself.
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
	local x, y, width, height = element_trees.compute_visible_box(node)
	return { x = x, y = y, width = width, height = height }
end

-- Returns the table and the number for the id of a column.
local function find_column(self, id)
	--: is(self, AccessibilityTree)
	--: is(id, String)
	--: returns(Optional(String), Optional(String))
	local table_path, number = id:match("^(.*[^/])#(%d+)$")
	local node = table_path and self.ui.tree_state.nodes_by_path[table_path]
	local columns = node and node.element.control and node.element.control.column_names
	return columns and columns[tonumber(number) or 0], table_path
end

-- A cell of a table that draws its cells itself.
--: DrawnCellReference = { table_path = String, table_node = element_trees.Node, table_cells = controls.TableCells, column_count = Number, column_index = Number, row_key = String }
local function find_drawn_cell(self, id)
	--: is(self, AccessibilityTree)
	--: is(id, String)
	--: returns(Optional(DrawnCellReference))
	local table_path, number, key = id:match("^(.-)##(%d+)#(.*)$")
	local node = table_path and self.ui.tree_state.nodes_by_path[table_path]
	local control = node and node.element.control
	local cells = control and control.table_cells
	if not table_path or not node or not control or not cells or not key then return nil end
	return { table_path = table_path, table_node = node, table_cells = cells, column_count = #(control.column_names or {}), column_index = tonumber(number) or 0, row_key = key }
end
local function format_cell_id(table_path, column_index, row_key)
	--: is(table_path, String); is(column_index, Number); is(row_key, String)
	--: returns(String)
	return ("%s##%d#%s"):format(table_path, column_index, row_key)
end

-- A control without an element, and the one that contains it.
--: InnerControlReference = { control_path = String, node = element_trees.Node, inner_control = controls.InnerControl, index_in_parent = Number }
local function find_inner_control(self, id)
	--: is(self, AccessibilityTree)
	--: is(id, String)
	--: returns(Optional(InnerControlReference))
	local control_path, key = id:match("^(.-)#~(.*)$")
	local node = control_path and self.ui.tree_state.nodes_by_path[control_path]
	local list_controls = node and node.element.control and node.element.control.list_inner_controls
	if not control_path or not node or not list_controls then return nil end
	for i, inner_control in ipairs(list_controls()) do
		if inner_control.key == key then return { control_path = control_path, node = node, inner_control = inner_control, index_in_parent = i } end
	end
	return nil
end

local function list_inner_controls(node)
	--: is(node, element_trees.Node)
	--: returns(Optional(List(controls.InnerControl)))
	local list_controls = node.element.control and node.element.control.list_inner_controls
	return list_controls and list_controls() or nil
end

-- Returns nil if the object doesn't exist anymore.
function AccessibilityTree:describe_object(id)
	--: is(id, String)
	--: returns(Optional(AccessibleObject))
	local inner_control = find_inner_control(self, id)
	if inner_control then
		local control_box, inner_box = compute_visible_box(inner_control.node), inner_control.inner_control.box
		local about = { control = inner_control.inner_control.control, is_focused = false, box = control_box and inner_box and { x = control_box.x + inner_box.x, y = control_box.y + inner_box.y, width = inner_box.width, height = inner_box.height } or nil, child_count = 0, are_children_virtual = false }
		--: is(about, AccessibleObject)
		return about
	end
	local drawn_cell = find_drawn_cell(self, id)
	if drawn_cell then
		local drawn_cell_description, table_box = drawn_cell.table_cells.describe_cell(drawn_cell.row_key, drawn_cell.column_index), compute_visible_box(drawn_cell.table_node)
		if not drawn_cell_description then return nil end
		local cell_box, control = drawn_cell_description.box, { role = "gridcell", name = drawn_cell_description.name, is_selected = drawn_cell_description.is_selected }
		--: is(control, controls.ControlProperties)
		local about = { control = control, is_focused = self:get_focused_id() == id, box = table_box and cell_box and { x = table_box.x + cell_box.x, y = table_box.y + cell_box.y, width = cell_box.width, height = cell_box.height } or nil, child_count = 0, are_children_virtual = false }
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
	local is_focused = self:get_focused_id() == id
	if not node then
		local _, view, key = find_uncreated_item(self, id)
		if not view or not key then return nil end
		local item_control = change_tracking.run_untracked(function()
			local control = find_control(view.create_item_element(key)) or { role = view.control and (view.control.role == "grid" or view.control.role == "treegrid") and "row" or "option", name = view.item_source.get_name(key) }
			--: is(control, controls.ControlProperties)
			return control
		end)
		local about = { control = item_control, is_focused = is_focused, box = nil, child_count = 0, are_children_virtual = false }
		--: is(about, AccessibleObject)
		return about
	end
	if id == "" then
		local control = { role = "window" }
		--: is(control, controls.ControlProperties)
		return { control = control, is_focused = false, box = { x = 0, y = 0, width = self.ui.width, height = self.ui.height }, child_count = #list_accessible_nodes(node), are_children_virtual = false }
	end
	local control_node = node
	if is_view_item(node) then control_node = element_trees.find_outermost_control_element(node) or node end
	local element, view = control_node.element, get_accessible_view(control_node)
	local control = element.control or { role = "text", name = element.discriminator == "text" and element.text or nil }
	--: is(control, controls.ControlProperties)
	local cells = control.table_cells
	if cells then return { control = control, is_focused = is_focused, box = compute_visible_box(node), are_children_virtual = true, child_count = (cells.count_rows() or 0) * #(control.column_names or {}) } end
	return { control = control, is_focused = is_focused, box = compute_visible_box(node), are_children_virtual = view ~= nil,
		child_count = view and change_tracking.run_untracked(function() return view.item_source.count_items() end) or #(list_inner_controls(control_node) or list_accessible_nodes(control_node)) }
end

-- Returns nil if the child isn't loaded yet.
function AccessibilityTree:get_child_id(id, index)
	--: is(id, String)
	--: is(index, Number)
	--: returns(Optional(String))
	local node = find_node(self, id)
	if not node then return nil end
	if id ~= "" and is_view_item(node) then node = element_trees.find_outermost_control_element(node) or node end
	local control, view = node.element.control, get_accessible_view(node)
	local cells, columns = control and control.table_cells, control and control.column_names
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

-- Returns the parent, and the index of the object among its children.
function AccessibilityTree:get_parent_id(id)
	--: is(id, String)
	--: returns(Optional(String), Number)
	if id == "" then return nil, 0 end
	local inner_control = find_inner_control(self, id)
	if inner_control then return inner_control.control_path, inner_control.index_in_parent end
	local drawn_cell = find_drawn_cell(self, id)
	if drawn_cell then return drawn_cell.table_path, ((drawn_cell.table_cells.find_row_index(drawn_cell.row_key) or 0) - 1) * drawn_cell.column_count + drawn_cell.column_index end
	local column, table_path = find_column(self, id)
	if column then return table_path, 0 end
	local node = find_node(self, id)
	if not node then
		local view_node, view, key = find_uncreated_item(self, id)
		if not view_node or not view or not key then return nil, 0 end
		return view_node.path, (view.item_source.find_index_of(key)) or 0
	end
	local parent = node.parent
	if parent and is_view_item(node) then
		local view = get_accessible_view(parent)
		return parent.path, view and view.item_source.find_index_of(node.key) or 0
	end
	while parent and parent.parent and not parent.element.control do parent = parent.parent end
	if not parent then return nil, 0 end
	local index = 0
	for i, child in ipairs(list_accessible_nodes(parent)) do
		if child == node then index = i end
	end
	if not parent.parent then return "", index end
	-- The element with the `control` of an item has the id of the item.
	local item = parent
	while item and not is_view_item(item) do item = item.parent end
	if item and element_trees.find_outermost_control_element(item) == parent then return item.path, index end
	return parent.path, index
end

-- Returns the object with the focus. In a view, this is the active item.
function AccessibilityTree:get_focused_id()
	--: returns(Optional(String))
	local path = self.ui.tree_state.focused_path
	local node = path and self.ui.tree_state.nodes_by_path[path]
	local control = node and node.element.control
	local cells = control and control.table_cells
	if path and cells then
		local key, column = cells.get_active_cell()
		if key and column then return format_cell_id(path, column, key) end
	end
	if path and control and control.active_item_key and node and node.view_state then return path .. "/" .. element_trees.path_component_from_key(control.active_item_key) end
	return path
end

local function does_node_contain_point(node, x, y)
	--: is(node, element_trees.Node)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(Boolean)
	local left, top, width, height = element_trees.compute_visible_box(node)
	return x >= left and y >= top and x < left + width and y < top + height
end

-- Returns the innermost object at a point.
function AccessibilityTree:find_id_at(x, y)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(String)
	local id = ""
	local function find_innermost(node)
		--: is(node, element_trees.Node)
		--: returns()
		if node.drawn_x == -huge or node.y == -huge then return end
		for i = #node.children, 1, -1 do
			local child = node.children[i]
			if child and not element_trees.get_overlay_placement(child.element) and does_node_contain_point(child, x, y) then
				local control = child.element.control
				if is_view_item(child) then id = child.path elseif control or is_text_node(child) then id = child.path end
				if not control or not ROLES_WITHOUT_ACCESSIBLE_CHILDREN[control.role] then find_innermost(child) end
				return
			end
		end
	end
	local overlays = self.ui.tree_state.overlays
	for i = #overlays, 1, -1 do
		local overlay = overlays[i]
		if id == "" and overlay and overlay.y ~= -huge and does_node_contain_point(overlay, x, y) then
			id = overlay.path
			find_innermost(overlay)
		end
	end
	if id == "" then find_innermost(self.ui.root) end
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
	-- The element with the `control` of an item has the id of the item. So do texts inside, except in rows, whose cells have ids of their
	-- own.
	local innermost = self.ui.tree_state.nodes_by_path[id]
	local node, has_control = innermost, innermost ~= nil and innermost.element.control ~= nil
	while node do
		if is_view_item(node) then
			local speaker = element_trees.find_outermost_control_element(node) or node
			local item_control = speaker.element.control
			local hides_children = not item_control or ROLES_WITHOUT_ACCESSIBLE_CHILDREN[item_control.role] == true
			return (hides_children or not has_control or innermost == speaker) and node.path or id
		end
		node = node.parent
	end
	return id
end

-- Returns whether the object could be pressed.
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
	--: returns(Boolean)
	return self.ui:scroll_into_view(id)
end

-- Returns whether the object could get the focus.
function AccessibilityTree:set_focus(id)
	--: is(id, String)
	--: returns(Boolean)
	local about = self:describe_object(id)
	local node = find_node(self, id)
	if not about or not about.control.is_focusable or about.control.is_disabled or not node or not self.ui:is_node_reachable(node) then return false end
	self.ui:set_focus(id, true)
	return true
end

M.AccessibilityTree = AccessibilityTree

return M
