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
local changes = require("object_store.change_tracking")
local controls = require("ui.control")
local elements = require("ui.elements")
local tree = require("ui.element_tree")

local M = {}

local huge = math.huge

-- In logical pixels of the UI.
--: Box = { x = Number, y = Number, width = Number, height = Number }
-- box: nil if it isn't visible. count: the number of children; many: the children are items of a view, most of which aren't created.
--: About = { is = controls.ControlProperties, focused = Boolean, box = Optional(Box), count = Number, many = Boolean }

-- Roles whose name covers all of their content (ARIA's "children presentational", and menu items).
local WHOLE = { button = true, checkbox = true, radio = true, option = true, menuitem = true, menuitemcheckbox = true,
	menuitemradio = true, scrollbar = true, slider = true, meter = true, separator = true, switch = true, tab = true, img = true }
--: is(WHOLE, Map(String, Boolean))

local Meaning = {}
Meaning.__index = Meaning

function M.new(ui)
	--: is(ui, tree.UI)
	--: returns(Meaning)
	return setmetatable({ ui = ui }, Meaning)
end

local function is_text(node)
	--: is(node, tree.Node)
	--: returns(Boolean)
	return node.element.discriminator == "text"
end

-- Whether node is an item of a view that has an `is`.
local function is_item(node)
	--: is(node, tree.Node)
	--: returns(Boolean)
	local above = node.parent
	return above ~= nil and above.view_state ~= nil and above.element.control ~= nil
end

-- The closest descendants of node that have an `is`, in the order of the description.
local function collect(node, whole, nodes)
	--: is(node, tree.Node)
	--: is(whole, Boolean)
	--: is(nodes, List(tree.Node))
	--: returns()
	for _, child in ipairs(node.children) do
		if child.element.control or is_text(child) and not whole then nodes[#nodes + 1] = child else collect(child, whole, nodes) end
	end
end

local function below(node)
	--: is(node, tree.Node)
	--: returns(List(tree.Node))
	local nodes, is = {}, node.element.control
	--: is(nodes, List(tree.Node))
	collect(node, is ~= nil and WHOLE[is.role] == true, nodes)
	return nodes
end

local function view_of(node)
	--: is(node, tree.Node)
	--: returns(Optional(elements.ViewElement))
	local el = node.element
	if el.discriminator == "view" and el.control then return el end
	return nil
end

-- The `is` in a description, without creating the element.
local function is_in(el)
	--: is(el, elements.Element)
	--: returns(Optional(controls.ControlProperties))
	for _ = 1, 10 do
		if el.control then return el.control end
		if el.discriminator == "part" then
			el = el.create_element(el.argument)
		elseif el.discriminator == "group" and #el.children == 1 then
			el = el.children[1] or el
		else return nil end
	end
	return nil
end

-- For an item that isn't created: the view and the item's key.
local function unmade(self, id)
	--: is(self, Meaning)
	--: is(id, String)
	--: returns(Optional(tree.Node), Optional(elements.ViewElement), Optional(String))
	local above, last = id:match("^(.*)/([^/]*)$")
	local node = above and self.ui.tree_state.nodes_by_path[above]
	local view = node and view_of(node)
	if not node or not view or not last then return nil, nil, nil end
	local key = tree.key_from_path_component(last)
	local _, there = view.item_source.find_index_of(key)
	if not there then return nil, nil, nil end
	return node, view, key
end

-- The node for an id: the part of an item, or the element itself.
local function node_of(self, id)
	--: is(self, Meaning)
	--: is(id, String)
	--: returns(Optional(tree.Node))
	if id == "" then return self.ui.root end
	local node = self.ui.tree_state.nodes_by_path[id]
	if node and node.parent then return node end
	return nil
end

local function box_of(node)
	--: is(node, tree.Node)
	--: returns(Optional(Box))
	if node.y == -huge or node.drawn_x == -huge or not node.drawn_position and #node.children == 0 then return nil end
	local x, y, w, h = tree.compute_visible_box(node)
	return { x = x, y = y, width = w, height = h }
end

-- Splits the id of a column into its table and its number.
local function column_in(self, id)
	--: is(self, Meaning)
	--: is(id, String)
	--: returns(Optional(String), Optional(String))
	local above, number = id:match("^(.*[^/])#(%d+)$")
	local node = above and self.ui.tree_state.nodes_by_path[above]
	local columns = node and node.element.control and node.element.control.column_names
	return columns and columns[tonumber(number) or 0], above
end

-- For a cell that a table draws itself: the table, its cells, the number of columns, the column and the key of the row.
--: Drawn = { path = String, node = tree.Node, cells = controls.TableCells, columns = Number, column = Number, key = String }
local function drawn(self, id)
	--: is(self, Meaning)
	--: is(id, String)
	--: returns(Optional(Drawn))
	local above, number, key = id:match("^(.-)##(%d+)#(.*)$")
	local node = above and self.ui.tree_state.nodes_by_path[above]
	local is = node and node.element.control
	local cells = is and is.table_cells
	if not above or not node or not is or not cells or not key then return nil end
	return { path = above, node = node, cells = cells, columns = #(is.column_names or {}), column = tonumber(number) or 0, key = key }
end
local function cell_id(path, column, key)
	--: is(path, String); is(column, Number); is(key, String)
	--: returns(String)
	return ("%s##%d#%s"):format(path, column, key)
end

-- What is drawn in a control without elements: the control, what it is, and which one it is.
--: Within = { path = String, node = tree.Node, one = controls.InnerControl, index = Number }
local function within(self, id)
	--: is(self, Meaning)
	--: is(id, String)
	--: returns(Optional(Within))
	local above, key = id:match("^(.-)#~(.*)$")
	local node = above and self.ui.tree_state.nodes_by_path[above]
	local inner = node and node.element.control and node.element.control.list_inner_controls
	if not above or not node or not inner then return nil end
	for i, inner_control in ipairs(inner()) do
		if inner_control.key == key then return { path = above, node = node, one = inner_control, index = i } end
	end
	return nil
end

local function inner_of(node)
	--: is(node, tree.Node)
	--: returns(Optional(List(controls.InnerControl)))
	local inner = node.element.control and node.element.control.list_inner_controls
	return inner and inner() or nil
end

function Meaning:about(id)
	--: is(id, String)
	--: returns(Optional(About))
	local inside = within(self, id)
	if inside then
		local box, at = box_of(inside.node), inside.one.box
		local about = { is = inside.one.control, focused = false, box = box and at and { x = box.x + at.x, y = box.y + at.y, width = at.width, height = at.height } or nil, count = 0, many = false }
		--: is(about, About)
		return about
	end
	local own = drawn(self, id)
	if own then
		local said, box = own.cells.describe_cell(own.key, own.column), box_of(own.node)
		if not said then return nil end
		local at, is = said.box, { role = "gridcell", name = said.name, is_selected = said.is_selected }
		--: is(is, controls.ControlProperties)
		local about = { is = is, focused = self:focus() == id, box = box and at and { x = box.x + at.x, y = box.y + at.y, width = at.width, height = at.height } or nil, count = 0, many = false }
		--: is(about, About)
		return about
	end
	local column = column_in(self, id)
	if column then
		local about = { is = { role = "columnheader", name = column }, focused = false, box = nil, count = 0, many = false }
		--: is(about, About)
		return about
	end
	local node = node_of(self, id)
	local focused = self:focus() == id
	if not node then
		local _, view, key = unmade(self, id)
		if not view or not key then return nil end
		local is = changes.run_untracked(function()
			local said = is_in(view.create_item_element(key)) or { role = view.control and (view.control.role == "grid" or view.control.role == "treegrid") and "row" or "option", name = view.item_source.get_name(key) }
			--: is(said, controls.ControlProperties)
			return said
		end)
		local about = { is = is, focused = focused, box = nil, count = 0, many = false }
		--: is(about, About)
		return about
	end
	if id == "" then
		local is = { role = "window" }
		--: is(is, controls.ControlProperties)
		return { is = is, focused = false, box = { x = 0, y = 0, width = self.ui.width, height = self.ui.height }, count = #below(node), many = false }
	end
	local said = node
	if is_item(node) then said = tree.find_outermost_control_element(node) or node end
	local el, view = said.element, view_of(said)
	local is = el.control or { role = "text", name = el.discriminator == "text" and el.text or nil }
	--: is(is, controls.ControlProperties)
	local cells = is.table_cells
	if cells then return { is = is, focused = focused, box = box_of(node), many = true, count = (cells.count_rows() or 0) * #(is.column_names or {}) } end
	return { is = is, focused = focused, box = box_of(node), many = view ~= nil,
		count = view and changes.run_untracked(function() return view.item_source.count_items() end) or #(inner_of(said) or below(said)) }
end

function Meaning:child(id, i)
	--: is(id, String)
	--: is(i, Number)
	--: returns(Optional(String))
	local node = node_of(self, id)
	if not node then return nil end
	if id ~= "" and is_item(node) then node = tree.find_outermost_control_element(node) or node end
	local is, view = node.element.control, view_of(node)
	local cells, columns = is and is.table_cells, is and is.column_names
	if cells and columns then
		local key = cells.find_row_key(math.floor((i - 1) / #columns) + 1)
		return key and cell_id(id, (i - 1) % #columns + 1, key) or nil
	end
	if view then
		local key = changes.run_untracked(function() return view.item_source.find_key_at(i) or "" end)
		return key ~= "" and node.path .. "/" .. tree.path_component_from_key(key) or nil
	end
	local inner = inner_of(node)
	if inner then
		local inner_control = inner[i]
		return inner_control and node.path .. "#~" .. inner_control.key or nil
	end
	local child = below(node)[i]
	return child and child.path
end

function Meaning:parent(id)
	--: is(id, String)
	--: returns(Optional(String), Number)
	if id == "" then return nil, 0 end
	local inside = within(self, id)
	if inside then return inside.path, inside.index end
	local own = drawn(self, id)
	if own then return own.path, ((own.cells.find_row_index(own.key) or 0) - 1) * own.columns + own.column end
	local column, table_path = column_in(self, id)
	if column then return table_path, 0 end
	local node = node_of(self, id)
	if not node then
		local above, view, key = unmade(self, id)
		if not above or not view or not key then return nil, 0 end
		return above.path, (view.item_source.find_index_of(key)) or 0
	end
	local above = node.parent
	if above and is_item(node) then
		local view = view_of(above)
		return above.path, view and view.item_source.find_index_of(node.key) or 0
	end
	while above and above.parent and not above.element.control do above = above.parent end
	if not above then return nil, 0 end
	local index = 0
	for i, child in ipairs(below(above)) do
		if child == node then index = i end
	end
	if not above.parent then return "", index end
	-- The element that has the `is` of an item uses the item's id.
	local item = above
	while item and not is_item(item) do item = item.parent end
	if item and tree.find_outermost_control_element(item) == above then return item.path, index end
	return above.path, index
end

function Meaning:focus()
	local path = self.ui.tree_state.focused_path
	local node = path and self.ui.tree_state.nodes_by_path[path]
	local is = node and node.element.control
	local cells = is and is.table_cells
	if path and cells then
		local key, column = cells.get_active_cell()
		if key and column then return cell_id(path, column, key) end
	end
	if path and is and is.active_item_key and node and node.view_state then return path .. "/" .. tree.path_component_from_key(is.active_item_key) end
	return path
end

local function is_at(node, x, y)
	--: is(node, tree.Node)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(Boolean)
	local left, top, w, h = tree.compute_visible_box(node)
	return x >= left and y >= top and x < left + w and y < top + h
end

function Meaning:at(x, y)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(String)
	local id = ""
	local function into(node)
		--: is(node, tree.Node)
		--: returns()
		if node.drawn_x == -huge or node.y == -huge then return end
		for i = #node.children, 1, -1 do
			local child = node.children[i]
			if child and not tree.get_overlay_placement(child.element) and is_at(child, x, y) then
				local is = child.element.control
				if is_item(child) then id = child.path elseif is or is_text(child) then id = child.path end
				if not is or not WHOLE[is.role] then into(child) end
				return
			end
		end
	end
	local tops = self.ui.tree_state.overlays
	for i = #tops, 1, -1 do
		local top = tops[i]
		if id == "" and top and top.y ~= -huge and is_at(top, x, y) then
			id = top.path
			into(top)
		end
	end
	if id == "" then into(self.ui.root) end
	local control = self.ui.tree_state.nodes_by_path[id]
	if control then
		local left, top = tree.compute_visible_box(control)
		for _, inner_control in ipairs(inner_of(control) or {}) do
			local box = inner_control.box
			if box and x - left >= box.x and y - top >= box.y and x - left < box.x + box.width and y - top < box.y + box.height then return id .. "#~" .. inner_control.key end
		end
	end
	local table_node = self.ui.tree_state.nodes_by_path[id]
	local cells = table_node and table_node.element.control and table_node.element.control.table_cells
	if table_node and cells then
		local left, top = tree.compute_visible_box(table_node)
		local key, column = cells.find_cell_at(x - left, y - top)
		if key and column then return cell_id(id, column, key) end
	end
	-- The element that has the `is` of an item uses the item's id, and so do texts in the item, except in rows, whose cells have their own ids.
	local innermost = self.ui.tree_state.nodes_by_path[id]
	local node, speaks = innermost, innermost ~= nil and innermost.element.control ~= nil
	while node do
		if is_item(node) then
			local speaker = tree.find_outermost_control_element(node) or node
			local is = speaker.element.control
			local whole = not is or WHOLE[is.role] == true
			return (whole or not speaks or innermost == speaker) and node.path or id
		end
		node = node.parent
	end
	return id
end

function Meaning:press(id)
	--: is(id, String)
	--: returns(Boolean)
	local about = self:about(id)
	local press = about and about.is.press
	local node = node_of(self, id)
	if not about or not press or about.is.is_disabled or node and not self.ui:is_node_reachable(node) then return false end
	local box = about.box
	press({ x = box and box.width / 2 or 0, y = box and box.height / 2 or 0, element_width = box and box.width or 0, element_height = box and box.height or 0, press_count = 1,
		is_shift_pressed = false, is_ctrl_pressed = false, device = "reader" })
	self.ui:process_item_queries()
	return true
end

function Meaning:show(id)
	--: is(id, String)
	return self.ui:scroll_into_view(id)
end

function Meaning:take_focus(id)
	--: is(id, String)
	--: returns(Boolean)
	local about = self:about(id)
	local node = node_of(self, id)
	if not about or not about.is.is_focusable or about.is.is_disabled or not node or not self.ui:is_node_reachable(node) then return false end
	self.ui:set_focus(id, true)
	return true
end

M.Meaning = Meaning

return M
