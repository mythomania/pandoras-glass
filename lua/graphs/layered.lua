-- Positions for the nodes of a graph, in columns: each node is right of all that link to it. A node is near those that it's linked with, and links cross as little as a few passes can achieve.
--
--   layered.place(nodes, links): sets x and y of the nodes, from 0, 0 on. links: from and to are indexes in nodes
-- Links that close a circle are ignored as well. The time is about proportional to the nodes and links.
local M = {}

local ceil, floor, max, min, sqrt = math.ceil, math.floor, math.max, math.min, math.sqrt

-- Between columns, and between the nodes of one.
local ACROSS, DOWN = 80, 40
local PASSES = 4

--: Node = { x = Number, y = Number, w = Number, h = Number }
--: Link = { from = Number, to = Number }
-- order: its place in its column. ins, outs: without those that close a circle.
--: Spot = { node = Node, ins = List(Spot), outs = List(Spot), column = Number, order = Number, wanted = Number, state = OneOf("new", "open", "done"), next = Number }

-- All of them, each after those that it links to. Links to one that is still open close a circle, and are removed.
local function sorted(spots)
	--: is(spots, List(Spot))
	local out = {} --: is(out, List(Spot))
	for _, first in ipairs(spots) do
		if first.state ~= "new" then continue end
		-- Not recursive, as a chain can be as long as there are nodes.
		local open = { first } --: is(open, List(Spot))
		first.state = "open"
		while #open > 0 do
			local spot = open[#open]
			if not spot then break end
			local to = spot.outs[spot.next]
			if not to then
				spot.state = "done"
				out[#out + 1] = spot
				open[#open] = nil
			elseif to.state == "open" then table.remove(spot.outs, spot.next)
			else
				spot.next = spot.next + 1
				if to.state == "new" then
					to.state = "open"
					open[#open + 1] = to
				end
			end
		end
	end
	return out
end
--: is_function(sorted, { List(Spot) }, { List(Spot) })

local function by_wanted(a, b)
	--: is(a, Spot); is(b, Spot)
	if a.wanted ~= b.wanted then return a.wanted < b.wanted end
	return a.order < b.order
end
--: is_function(by_wanted, { Spot, Spot }, { Boolean })

-- Those without links, in rows, from this height on.
local function in_rows(alone, y)
	--: is(alone, List(Spot)); is(y, Number)
	local per_row = ceil(sqrt(#alone))
	local x, high = 0, 0
	for i, spot in ipairs(alone) do
		local node = spot.node
		node.x, node.y, high = x, y, max(high, node.h)
		x = x + node.w + ACROSS
		if i % per_row == 0 then x, y, high = 0, y + high + DOWN, 0 end
	end
end
--: is_function(in_rows, { List(Spot), Number }, {})

function M.place(nodes, links)
	--: is(nodes, List(Node)); is(links, List(Link))
	local spots = {} --: is(spots, List(Spot))
	for i, node in ipairs(nodes) do
		local spot = { node = node, ins = {}, outs = {}, column = 1, order = i, wanted = 0, state = "new", next = 1 } --: is(spot, Spot)
		spots[i] = spot
	end
	for _, link in ipairs(links) do
		local from, to = spots[link.from], spots[link.to]
		if from and to and from ~= to then from.outs[#from.outs + 1] = to end
	end
	local alone, linked, is_linked = {}, {}, {} --: is(alone, List(Spot)); is(linked, List(Spot)); is(is_linked, Set(Spot))
	for _, spot in ipairs(spots) do
		for _, to in ipairs(spot.outs) do is_linked[spot], is_linked[to] = true, true end
	end
	for _, spot in ipairs(spots) do
		if is_linked[spot] then linked[#linked + 1] = spot else alone[#alone + 1] = spot end
	end

	local backwards = sorted(linked)
	for i = #backwards, 1, -1 do
		local spot = backwards[i]
		for _, to in ipairs(spot and spot.outs or {}) do
			if spot then
				to.column = max(to.column, spot.column + 1)
				to.ins[#to.ins + 1] = spot
			end
		end
	end
	-- What nothing links to stands right before what it links to first.
	for _, spot in ipairs(linked) do
		if #spot.ins > 0 or #spot.outs == 0 then continue end
		local first = math.huge
		for _, to in ipairs(spot.outs) do first = min(first, to.column) end
		spot.column = max(1, first - 1)
	end
	local columns = {} --: is(columns, List(List(Spot)))
	for _, spot in ipairs(linked) do
		while #columns < spot.column do columns[#columns + 1] = {} end
		local column = columns[spot.column]
		if column then
			column[#column + 1] = spot
			spot.order = #column
		end
	end

	for pass = 1, PASSES do
		local is_forth = pass % 2 == 1
		for i = is_forth and 1 or #columns, is_forth and #columns or 1, is_forth and 1 or -1 do
			local column = columns[i] or {}
			for _, spot in ipairs(column) do
				local others, sum = is_forth and spot.ins or spot.outs, 0
				for _, other in ipairs(others) do sum = sum + other.order end
				spot.wanted = #others > 0 and sum / #others or spot.order
			end
			table.sort(column, by_wanted)
			for order, spot in ipairs(column) do spot.order = order end
		end
	end

	local x, top, bottom = 0, 0, 0
	for _, column in ipairs(columns) do
		local wide, free = 0, -math.huge
		for _, spot in ipairs(column) do
			local node, sum = spot.node, 0
			for _, from in ipairs(spot.ins) do sum = sum + from.node.y + from.node.h / 2 end
			local wanted = #spot.ins > 0 and floor(sum / #spot.ins - node.h / 2) or 0
			node.x, node.y = x, max(free, wanted)
			free, wide = node.y + node.h + DOWN, max(wide, node.w)
			top, bottom = min(top, node.y), max(bottom, free)
		end
		x = x + wide + ACROSS
	end
	for _, spot in ipairs(linked) do spot.node.y = spot.node.y - top end
	in_rows(alone, bottom - top)
end
--: is_function(M.place, { List(Node), List(Link) }, {})

return M
