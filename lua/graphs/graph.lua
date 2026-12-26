-- A graph with positions: nodes with ports and values, links between the ports, and groups of nodes. Readers for formats make one from what they find, and graphs.drawing draws it.
--
--   graphs.new(found) -> Graph. found: what a file says, which can be anything: positions that aren't numbers or are far away, links to nowhere, any number of nodes (docs/metadata.md)
--   graphs.rows(node) -> where its values are, below the ports: { value (its index), y, h (relative to the node), is_wrapped }
--   graphs.heights(node, ports) -> for each of its inputs or outputs, where it is, relative to the node
--   graphs.long(value) -> whether its text needs several lines
--
-- Lengths are those of ComfyUI (litegraph): whole units, one of which is a logical pixel at 100 %.
local layered = require("graphs.layered")

local M = {}

local abs, floor, huge, max, min = math.abs, math.floor, math.huge, math.max, math.min

-- The height of a title, of a port, and of a value with the gap after it. LINE: of a line of text.
M.TITLE, M.PORT, M.VALUE, M.LINE = 30, 20, 24, 16
local TITLE, PORT, VALUE = M.TITLE, M.PORT, M.VALUE
local MARGIN, GAP = 40, 80
-- From the middle of all nodes. What is farther away can't have been placed by a person.
local FAR = 100000
local LEAST_W, MOST_W, MOST_H, USUAL_W = 40, 4000, 8000, 320
-- Without a height of its own: how high a value is whose text needs several lines.
local LONG_H, WRAPPED_H = 120, 40
-- About the width of a letter.
local LETTER = 7
local MOST_NAME = 200
local NODES, LINKS, PORTS, VALUES, GROUPS = 5000, 20000, 500, 500, 1000

-- type: its name also decides the color of the links. value: the index of the node's value that a link to this port replaces, in whose row it is; nil: it has a row of its own.
--: Port = { name = String, type = Optional(String), value = Optional(Number) }
--: Value = { name = Optional(String), text = String }
-- state: such as "Muted", for the person. pale: it doesn't run. tint: over everything, or nil. x, y: of its body, whose title is above. color: of the title; ground: of the body, 0xffrrggbb.
--: FoundNode = { id = String, title = String, type = String, x = Optional(Number), y = Optional(Number), w = Optional(Number), h = Optional(Number), is_collapsed = Boolean, state = Optional(String), is_pale = Boolean, tint = Optional(Number), color = Optional(Number), ground = Optional(Number), inputs = List(Port), outputs = List(Port), values = List(Value) }
-- from, to: IDs. The ports count from 1.
--: FoundLink = { from = String, from_port = Number, to = String, to_port = Number, type = Optional(String) }
--: FoundGroup = { title = String, x = Number, y = Number, w = Number, h = Number, color = Optional(Number), size = Optional(Number) }
--: Found = { nodes = List(FoundNode), links = List(FoundLink), groups = List(FoundGroup) }
-- x, y, w, h: whole units on the plane, with the title.
--: Node = { index = Number, title = String, type = String, x = Number, y = Number, w = Number, h = Number, is_collapsed = Boolean, state = Optional(String), is_pale = Boolean, tint = Optional(Number), color = Optional(Number), ground = Optional(Number), inputs = List(Port), outputs = List(Port), values = List(Value) }
--: Link = { from = Node, from_port = Number, to = Node, to_port = Number, type = Optional(String) }
--: Group = { title = String, x = Number, y = Number, w = Number, h = Number, color = Optional(Number), size = Number }
--: Ported = { inputs = List(Port), outputs = List(Port) }
--: extends(Node, Ported); extends(FoundNode, Ported);
-- left_out: what of the file isn't in it, for the person.
--: Graph = { nodes = List(Node), links = List(Link), groups = List(Group), w = Number, h = Number, left_out = Optional(String) }
--: Row = { value = Number, y = Number, h = Number, is_wrapped = Boolean }

local function is_finite(n)
	--: is(n, Optional(Number))
	return n ~= nil and n == n and abs(n) < huge
end
--: is_function(is_finite, { Optional(Number) }, { Boolean })

-- On one line.
local function plain(name)
	--: is(name, String)
	return (name:sub(1, MOST_NAME):gsub("[%z\1-\32\127]+", " "):gsub("[\192-\255][\128-\191]*$", function(last) return #name > MOST_NAME and "…" or last end))
end
--: is_function(plain, { String }, { String })

local function cut(list, most)
	--: is(list, List(Port)); is(most, Number)
	if #list <= most then return list end
	local out = {} --: is(out, List(Port))
	for i = 1, most do out[i] = list[i] end
	return out
end
--: is_function(cut, { List(Port), Number }, { List(Port) })

local function own_rows(ports)
	--: is(ports, List(Port))
	local count = 0
	for _, port in ipairs(ports) do if not port.value then count = count + 1 end end
	return count
end
--: is_function(own_rows, { List(Port) }, { Number })

local function ports_h(node)
	--: is(node, Ported)
	return max(own_rows(node.inputs), own_rows(node.outputs)) * PORT + 4
end
--: is_function(ports_h, { Ported }, { Number })

function M.long(value)
	--: is(value, Value)
	return #value.text > 60 or value.text:find("\n", 1, true) ~= nil
end
local is_long = M.long
--: is_function(M.long, { Value }, { Boolean })

function M.rows(node)
	--: is(node, Node)
	local out = {} --: is(out, List(Row))
	if node.is_collapsed then return out end
	local y, longs = TITLE + ports_h(node), 0
	for _, value in ipairs(node.values) do if is_long(value) then longs = longs + 1 end end
	-- Long texts share what the others leave, as in ComfyUI.
	local spare = max(0, node.h - y - #node.values * VALUE - 4)
	local more = longs > 0 and floor(spare / longs) or 0
	for i, value in ipairs(node.values) do
		local h = VALUE + (is_long(value) and more or 0)
		-- The rest is only in the outline.
		if y + VALUE > node.h then break end
		out[i] = { value = i, y = y, h = h - 4, is_wrapped = h >= WRAPPED_H }
		y = y + h
	end
	return out
end
--: is_function(M.rows, { Node }, { List(Row) })

function M.heights(node, ports)
	--: is(node, Node); is(ports, List(Port))
	local out, rows, own = {}, M.rows(node), 0 --: is(out, List(Number))
	for i, port in ipairs(ports) do
		local row = port.value and rows[port.value]
		if node.is_collapsed then out[i] = TITLE / 2
		elseif port.value then out[i] = row and row.y + (VALUE - 4) / 2 or node.h - 4
		else
			own = own + 1
			out[i] = TITLE + (own - 0.3) * PORT
		end
	end
	return out
end
--: is_function(M.heights, { Node, List(Port) }, { List(Number) })

local function middle_of(all)
	--: is(all, List(Number))
	table.sort(all)
	return all[floor(#all / 2) + 1] or 0
end
--: is_function(middle_of, { List(Number) }, { Number })

function M.new(found)
	--: is(found, Found)
	local nodes, links, groups, by_id, left_out = {}, {}, {}, {}, {}
	--: is(nodes, List(Node)); is(links, List(Link)); is(groups, List(Group)); is(by_id, Map(String, Node)); is(left_out, List(String))
	local all_x, all_y = {}, {} --: is(all_x, List(Number)); is(all_y, List(Number))
	for _, one in ipairs(found.nodes) do
		local x, y = one.x, one.y
		if x and y and is_finite(x) and is_finite(y) then all_x[#all_x + 1], all_y[#all_y + 1] = x, y end
	end
	local middle_x, middle_y = middle_of(all_x), middle_of(all_y)
	local function is_near(x, y) return is_finite(x) and is_finite(y) and abs(x - middle_x) <= FAR and abs(y - middle_y) <= FAR end
	--: is_function(is_near, { Number, Number }, { Boolean })
	if #found.nodes > NODES then left_out[#left_out + 1] = ("%d nodes"):format(#found.nodes - NODES) end
	local loose, has_cut = {}, false --: is(loose, List(Node))
	local x0, y0, x1, y1 = huge, huge, -huge, -huge
	local function take(x, y, w, h) x0, y0, x1, y1 = min(x0, x), min(y0, y), max(x1, x + w), max(y1, y + h) end
	--: is_function(take, { Number, Number, Number, Number }, {})
	for index = 1, min(#found.nodes, NODES) do
		local one = found.nodes[index]
		if not one then break end
		has_cut = has_cut or #one.inputs > PORTS or #one.outputs > PORTS or #one.values > VALUES
		local values = one.values
		if #values > VALUES then
			values = {}
			for i = 1, VALUES do values[i] = one.values[i] end
		end
		local node = { index = index, title = plain(one.title), type = plain(one.type), x = 0, y = 0, w = USUAL_W, h = 0, is_collapsed = one.is_collapsed, state = one.state, is_pale = one.is_pale, tint = one.tint, color = one.color, ground = one.ground,
			inputs = cut(one.inputs, PORTS), outputs = cut(one.outputs, PORTS), values = values } --: is(node, Node)
		local w, h, least = one.w, one.h, ports_h(node)
		if w and w <= MOST_W and is_finite(w) then node.w = floor(max(LEAST_W, w)) end
		if h and h <= MOST_H and is_finite(h) then node.h = floor(max(least, h))
		else
			node.h = least
			for _, value in ipairs(values) do node.h = min(max(least, MOST_H), node.h + (is_long(value) and LONG_H or VALUE)) end
		end
		node.h = node.h + TITLE
		if node.is_collapsed then node.w, node.h = min(node.w, #node.title * LETTER + 40), TITLE end
		local x, y = one.x, one.y
		if x and y and is_near(x, y) then
			node.x, node.y = floor(x), floor(y) - TITLE
			take(node.x, node.y, node.w, node.h)
		else loose[#loose + 1] = node end
		nodes[index] = node
		if not by_id[one.id] then by_id[one.id] = node end
	end
	if has_cut then left_out[#left_out + 1] = "some inputs, outputs or values" end

	if #found.links > LINKS then left_out[#left_out + 1] = ("%d links"):format(#found.links - LINKS) end
	for index = 1, min(#found.links, LINKS) do
		local one = found.links[index]
		local from, to = one and by_id[one.from], one and by_id[one.to]
		local output = one and from and from.outputs[one.from_port]
		if one and from and to and output and to.inputs[one.to_port] then
			links[#links + 1] = { from = from, from_port = one.from_port, to = to, to_port = one.to_port, type = one.type or output.type }
		end
	end

	if #found.groups > GROUPS then left_out[#left_out + 1] = ("%d groups"):format(#found.groups - GROUPS) end
	for index = 1, min(#found.groups, GROUPS) do
		local one = found.groups[index]
		if not one or not is_finite(one.w) or not is_finite(one.h) or not is_near(one.x, one.y) or not is_near(one.x + one.w, one.y + one.h) or one.w < 1 or one.h < 1 then continue end
		local size = one.size
		local group = { title = one.title, x = floor(one.x), y = floor(one.y), w = floor(one.w), h = floor(one.h), color = one.color, size = size and is_finite(size) and max(8, min(200, size)) or 24 } --: is(group, Group)
		take(group.x, group.y, group.w, group.h)
		groups[#groups + 1] = group
	end

	if #loose > 0 then
		local left, top = x0 < huge and x0 or 0, y1 > -huge and y1 + GAP or 0
		local spots, edges, at = {}, {}, {} --: is(spots, List(layered.Node)); is(edges, List(layered.Link)); is(at, Map(Node, Number))
		for i, node in ipairs(loose) do spots[i], at[node] = { x = 0, y = 0, w = node.w, h = node.h }, i end
		for _, link in ipairs(links) do
			local from, to = at[link.from], at[link.to]
			if from and to then edges[#edges + 1] = { from = from, to = to } end
		end
		layered.place(spots, edges)
		for i, node in ipairs(loose) do
			local spot = spots[i]
			if spot then node.x, node.y = floor(spot.x) + left, floor(spot.y) + top end
			take(node.x, node.y, node.w, node.h)
		end
	end
	if x0 == huge then x0, y0, x1, y1 = 0, 0, 1, 1 end
	for _, node in ipairs(nodes) do node.x, node.y = node.x - x0 + MARGIN, node.y - y0 + MARGIN end
	for _, group in ipairs(groups) do group.x, group.y = group.x - x0 + MARGIN, group.y - y0 + MARGIN end
	return { nodes = nodes, links = links, groups = groups, w = x1 - x0 + 2 * MARGIN, h = y1 - y0 + 2 * MARGIN, left_out = #left_out > 0 and table.concat(left_out, ", ") or nil }
end
--: is_function(M.new, { Found }, { Graph })

return M
