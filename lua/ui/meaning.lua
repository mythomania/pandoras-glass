-- What a UI says apart from its looks: a tree made of its description when somebody asks, for screen readers. Nothing is
-- computed as long as nobody does. It knows of no protocol; ui.atspi speaks one.
--
--   meaning.new(ui) -> meaning. An id is a text: "" for the whole UI, else the path of an element. What can be chosen in a
--   view with an `is` has the path of its item, whether it is made or not. The name of a column has that of its table, # and
--   its number; the table is its parent, but doesn't count it.
--   A cell of a table that draws its cells itself has the path of the table, ##, its column, # and the key of its row.
--   What a control draws in itself without elements (controls.Is.inner) has the path of the control, #~ and its key.
--   meaning:about(id) -> About, or nil if there is no such element any more
--   meaning:child(id, i) -> id, or nil if it isn't here yet; meaning:parent(id) -> id, index
--   meaning:focus() -> the id of what has the focus; in a view that of the active item
--   meaning:at(x, y) -> the id of the innermost there
--   meaning:press(id), meaning:show(id), meaning:take_focus(id) -> whether that was possible
local changes = require("things.changes")
local controls = require("ui.control")
local elements = require("ui.elements")
local tree = require("ui.tree")

local M = {}

local huge = math.huge

-- In logical pixels of the UI.
--: Box = { x = Number, y = Number, w = Number, h = Number }
-- box: nil if it isn't on the screen. count: of children; many: they are items of a view, of which most aren't made.
--: About = { is = controls.Is, focused = Boolean, box = Optional(Box), count = Number, many = Boolean }

-- What these are called says all there is in them (ARIA's "children presentational", and menu items).
local WHOLE = { button = true, checkbox = true, radio = true, option = true, menuitem = true, menuitemcheckbox = true,
	menuitemradio = true, scrollbar = true, slider = true, separator = true, switch = true, tab = true, img = true }
--: is(WHOLE, Map(String, Boolean))

local Meaning = {}
Meaning.__index = Meaning

function M.new(ui)
	--: is(ui, tree.UI)
	return setmetatable({ ui = ui }, Meaning)
end

local function is_text(node)
	--: is(node, tree.Node)
	return node.el.kind == "text"
end

-- Whether node is an item of a view that says what it is.
local function is_item(node)
	--: is(node, tree.Node)
	local above = node.parent
	return above ~= nil and above.seen ~= nil and above.el.is ~= nil
end

-- The nearest below node that say something, in the order of the description.
local function collect(node, whole, found)
	--: is(node, tree.Node)
	--: is(whole, Boolean)
	--: is(found, List(tree.Node))
	for _, child in ipairs(node.nodes) do
		if child.el.is or is_text(child) and not whole then found[#found + 1] = child else collect(child, whole, found) end
	end
end
--: is_function(collect, { tree.Node, Boolean, List(tree.Node) }, {})

local function below(node)
	--: is(node, tree.Node)
	local found, is = {}, node.el.is
	--: is(found, List(tree.Node))
	collect(node, is ~= nil and WHOLE[is.role] == true, found)
	return found
end

local function view_of(node)
	--: is(node, tree.Node)
	local el = node.el
	if el.kind == "view" and el.is then return el end
	return nil
end
--: is_function(view_of, { tree.Node }, { Optional(elements.View) })

-- The `is` in a description, without making an element.
local function is_in(el)
	--: is(el, elements.Element)
	for _ = 1, 10 do
		if el.is then return el.is end
		if el.kind == "part" then
			el = el.make(el.given)
		elseif el.kind == "group" and #el.children == 1 then
			el = el.children[1] or el
		else return nil end
	end
	return nil
end
--: is_function(is_in, { elements.Element }, { Optional(controls.Is) })

-- An item that isn't made: the view and its key.
local function unmade(self, id)
	--: is(self, Meaning)
	--: is(id, String)
	local above, last = id:match("^(.*)/([^/]*)$")
	local node = above and self.ui.hub.by_path[above]
	local view = node and view_of(node)
	if not node or not view or not last then return nil, nil, nil end
	local key = tree.key_of(last)
	local _, there = view.source.index_of(key)
	if not there then return nil, nil, nil end
	return node, view, key
end
--: is_function(unmade, { Meaning, String }, { Optional(tree.Node), Optional(elements.View), Optional(String) })

-- The node that an id stands for: the part of an item, or the element itself.
local function node_of(self, id)
	--: is(self, Meaning)
	--: is(id, String)
	if id == "" then return self.ui.root end
	local node = self.ui.hub.by_path[id]
	if node and node.parent then return node end
	return nil
end
--: is_function(node_of, { Meaning, String }, { Optional(tree.Node) })

local function box_of(node)
	--: is(node, tree.Node)
	if node.y == -huge or node.sx == -huge or not node.drawn and #node.nodes == 0 then return nil end
	local x, y, w, h = tree.box_of(node)
	return { x = x, y = y, w = w, h = h }
end
--: is_function(box_of, { tree.Node }, { Optional(Box) })

-- The name of a column: its table and its number.
local function column_in(self, id)
	--: is(self, Meaning)
	--: is(id, String)
	local above, number = id:match("^(.*[^/])#(%d+)$")
	local node = above and self.ui.hub.by_path[above]
	local columns = node and node.el.is and node.el.is.columns
	return columns and columns[tonumber(number) or 0], above
end
--: is_function(column_in, { Meaning, String }, { Optional(String), Optional(String) })

-- A cell that a table draws itself: the table, its cells, how many columns it has, the column and the key of the row.
--: Drawn = { path = String, node = tree.Node, cells = controls.Cells, columns = Number, column = Number, key = String }
local function drawn(self, id)
	--: is(self, Meaning)
	--: is(id, String)
	local above, number, key = id:match("^(.-)##(%d+)#(.*)$")
	local node = above and self.ui.hub.by_path[above]
	local is = node and node.el.is
	local cells = is and is.cells
	if not above or not node or not is or not cells or not key then return nil end
	return { path = above, node = node, cells = cells, columns = #(is.columns or {}), column = tonumber(number) or 0, key = key }
end
--: is_function(drawn, { Meaning, String }, { Optional(Drawn) })
local function cell_id(path, column, key) return ("%s##%d#%s"):format(path, column, key) end
--: is_function(cell_id, { String, Number, String }, { String })

-- What is drawn in a control without elements: the control, what it is, and which one it is.
--: Within = { path = String, node = tree.Node, one = controls.Inner, index = Number }
local function within(self, id)
	--: is(self, Meaning)
	--: is(id, String)
	local above, key = id:match("^(.-)#~(.*)$")
	local node = above and self.ui.hub.by_path[above]
	local inner = node and node.el.is and node.el.is.inner
	if not above or not node or not inner then return nil end
	for i, one in ipairs(inner()) do
		if one.key == key then return { path = above, node = node, one = one, index = i } end
	end
	return nil
end
--: is_function(within, { Meaning, String }, { Optional(Within) })

local function inner_of(node)
	--: is(node, tree.Node)
	local inner = node.el.is and node.el.is.inner
	return inner and inner() or nil
end
--: is_function(inner_of, { tree.Node }, { Optional(List(controls.Inner)) })

function Meaning:about(id)
	--: is(id, String)
	local inside = within(self, id)
	if inside then
		local box, at = box_of(inside.node), inside.one.box
		local about = { is = inside.one.is, focused = false, box = box and at and { x = box.x + at.x, y = box.y + at.y, w = at.w, h = at.h } or nil, count = 0, many = false }
		--: is(about, About)
		return about
	end
	local own = drawn(self, id)
	if own then
		local said, box = own.cells.cell(own.key, own.column), box_of(own.node)
		if not said then return nil end
		local at, is = said.box, { role = "gridcell", name = said.name, selected = said.is_chosen }
		--: is(is, controls.Is)
		local about = { is = is, focused = self:focus() == id, box = box and at and { x = box.x + at.x, y = box.y + at.y, w = at.w, h = at.h } or nil, count = 0, many = false }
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
		local is = changes.aside(function()
			local said = is_in(view.item(key)) or { role = view.is and (view.is.role == "grid" or view.is.role == "treegrid") and "row" or "option", name = view.source.name(key) }
			--: is(said, controls.Is)
			return said
		end)
		local about = { is = is, focused = focused, box = nil, count = 0, many = false }
		--: is(about, About)
		return about
	end
	if id == "" then
		local is = { role = "window" }
		--: is(is, controls.Is)
		return { is = is, focused = false, box = { x = 0, y = 0, w = self.ui.w, h = self.ui.h }, count = #below(node), many = false }
	end
	local said = node
	if is_item(node) then said = tree.speaker(node) or node end
	local el, view = said.el, view_of(said)
	local is = el.is or { role = "text", name = el.kind == "text" and el.text or nil }
	--: is(is, controls.Is)
	local cells = is.cells
	if cells then return { is = is, focused = focused, box = box_of(node), many = true, count = (cells.count_rows() or 0) * #(is.columns or {}) } end
	return { is = is, focused = focused, box = box_of(node), many = view ~= nil,
		count = view and changes.aside(function() return view.source.count() end) or #(inner_of(said) or below(said)) }
end
--: is_function(Meaning.about, { Meaning, String }, { Optional(About) })

function Meaning:child(id, i)
	--: is(id, String)
	--: is(i, Number)
	local node = node_of(self, id)
	if not node then return nil end
	if id ~= "" and is_item(node) then node = tree.speaker(node) or node end
	local is, view = node.el.is, view_of(node)
	local cells, columns = is and is.cells, is and is.columns
	if cells and columns then
		local key = cells.key_at(math.floor((i - 1) / #columns) + 1)
		return key and cell_id(id, (i - 1) % #columns + 1, key) or nil
	end
	if view then
		local key = changes.aside(function() return view.source.key_at(i) or "" end)
		return key ~= "" and node.path .. "/" .. tree.step(key) or nil
	end
	local inner = inner_of(node)
	if inner then
		local one = inner[i]
		return one and node.path .. "#~" .. one.key or nil
	end
	local child = below(node)[i]
	return child and child.path
end

function Meaning:parent(id)
	--: is(id, String)
	if id == "" then return nil, 0 end
	local inside = within(self, id)
	if inside then return inside.path, inside.index end
	local own = drawn(self, id)
	if own then return own.path, ((own.cells.row(own.key) or 0) - 1) * own.columns + own.column end
	local column, table_path = column_in(self, id)
	if column then return table_path, 0 end
	local node = node_of(self, id)
	if not node then
		local above, view, key = unmade(self, id)
		if not above or not view or not key then return nil, 0 end
		return above.path, (view.source.index_of(key)) or 0
	end
	local above = node.parent
	if above and is_item(node) then
		local view = view_of(above)
		return above.path, view and view.source.index_of(node.key) or 0
	end
	while above and above.parent and not above.el.is do above = above.parent end
	if not above then return nil, 0 end
	local index = 0
	for i, child in ipairs(below(above)) do
		if child == node then index = i end
	end
	if not above.parent then return "", index end
	-- What speaks for an item goes by the name of the item.
	local item = above
	while item and not is_item(item) do item = item.parent end
	if item and tree.speaker(item) == above then return item.path, index end
	return above.path, index
end
--: is_function(Meaning.parent, { Meaning, String }, { Optional(String), Number })

function Meaning:focus()
	local path = self.ui.hub.focus
	local node = path and self.ui.hub.by_path[path]
	local is = node and node.el.is
	local cells = is and is.cells
	if path and cells then
		local key, column = cells.active()
		if key and column then return cell_id(path, column, key) end
	end
	if path and is and is.active and node and node.seen then return path .. "/" .. tree.step(is.active) end
	return path
end

local function is_at(node, x, y)
	--: is(node, tree.Node)
	--: is(x, Number)
	--: is(y, Number)
	local left, top, w, h = tree.box_of(node)
	return x >= left and y >= top and x < left + w and y < top + h
end

function Meaning:at(x, y)
	--: is(x, Number)
	--: is(y, Number)
	local id = ""
	local function into(node)
		--: is(node, tree.Node)
		if node.sx == -huge or node.y == -huge then return end
		for i = #node.nodes, 1, -1 do
			local child = node.nodes[i]
			if child and not tree.above_of(child.el) and is_at(child, x, y) then
				local is = child.el.is
				if is_item(child) then id = child.path elseif is or is_text(child) then id = child.path end
				if not is or not WHOLE[is.role] then into(child) end
				return
			end
		end
	end
	--: is_function(into, { tree.Node }, {})
	local tops = self.ui.hub.tops
	for i = #tops, 1, -1 do
		local top = tops[i]
		if id == "" and top and top.y ~= -huge and is_at(top, x, y) then
			id = top.path
			into(top)
		end
	end
	if id == "" then into(self.ui.root) end
	local control = self.ui.hub.by_path[id]
	if control then
		local left, top = tree.box_of(control)
		for _, one in ipairs(inner_of(control) or {}) do
			local box = one.box
			if box and x - left >= box.x and y - top >= box.y and x - left < box.x + box.w and y - top < box.y + box.h then return id .. "#~" .. one.key end
		end
	end
	local table_node = self.ui.hub.by_path[id]
	local cells = table_node and table_node.el.is and table_node.el.is.cells
	if table_node and cells then
		local left, top = tree.box_of(table_node)
		local key, column = cells.at(x - left, y - top)
		if key and column then return cell_id(id, column, key) end
	end
	-- What speaks for an item goes by its name, and so do the texts in it, unless it is a row, whose cells speak for themselves.
	local innermost = self.ui.hub.by_path[id]
	local node, speaks = innermost, innermost ~= nil and innermost.el.is ~= nil
	while node do
		if is_item(node) then
			local speaker = tree.speaker(node) or node
			local is = speaker.el.is
			local whole = not is or WHOLE[is.role] == true
			return (whole or not speaks or innermost == speaker) and node.path or id
		end
		node = node.parent
	end
	return id
end

function Meaning:press(id)
	--: is(id, String)
	local about = self:about(id)
	local press = about and about.is.press
	local node = node_of(self, id)
	if not about or not press or about.is.disabled or node and not self.ui:in_reach(node) then return false end
	local box = about.box
	press({ x = box and box.w / 2 or 0, y = box and box.h / 2 or 0, w = box and box.w or 0, h = box and box.h or 0, count = 1,
		shift = false, ctrl = false, device = "reader" })
	self.ui:answer()
	return true
end

function Meaning:show(id)
	--: is(id, String)
	return self.ui:show(id)
end

function Meaning:take_focus(id)
	--: is(id, String)
	local about = self:about(id)
	local node = node_of(self, id)
	if not about or not about.is.focusable or about.is.disabled or not node or not self.ui:in_reach(node) then return false end
	self.ui:set_focus(id, true)
	return true
end

M.Meaning = Meaning

return M
