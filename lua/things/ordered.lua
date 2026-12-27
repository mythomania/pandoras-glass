-- Keys in an order that is kept as they come, go and move, so that one change among 100,000 costs as much as one among ten: a treap
-- (Seidel and Aragon, "Randomized search trees", 1996) with the count of each part. It fits behind the source of a view (ui.control, Source).
--
--   ordered.new(before) -> Ordered. before(filed, key, other_filed, other_key): whether the first comes before the second. It has to say the same for the
--     same two each time, and never that two different keys are in the same place
--   Filed: what a key is ordered by; nothing here looks into it but `before`. first: such as folders before files. value: nil: unknown. name: for what has the same value
--   Ordered:
--     fill(keys, filed_of): these and no others, in O(n log n). filed_of(key)
--     put(key, filed): it is there, filed like this, wherever it was before. take(key): it isn't. Both O(log n)
--     count(), key_at(index) -> the key, or nil. O(log n)
--     index_of(key) -> its index, or nil if it isn't there. place_of(filed, key) -> the index it would have, from 1 to count() + 1. Both O(log n)
--     filed(key) -> what it's filed under, or nil
--   The depth is O(log n) with a probability that grows with n, whatever the order in which keys come; the numbers it draws for that are its own and the same in each run.
local M = {}

--: Value = OneOf(String, Number)
--: Filed = {
--:   first = Boolean,
--:   value = Optional(Value),
--:   name = String,
--: }
--: Before = Function({ Filed, String, Filed, String }, { Boolean })
--: Node = {
--:   key = String,
--:   filed = Filed,
--:   weight = Number,
--:   count = Number,
--:   left = Optional(Node),
--:   right = Optional(Node),
--: }
--: Ordered = {
--:   fill = Function({ List(String), Function({ String }, { Filed }) }, {}),
--:   put = Function({ String, Filed }, {}),
--:   take = Function({ String }, {}),
--:   count = Function({}, { Number }),
--:   key_at = Function({ Number }, { Optional(String) }),
--:   index_of = Function({ String }, { Optional(Number) }),
--:   place_of = Function({ Filed, String }, { Number }),
--:   filed = Function({ String }, { Optional(Filed) }),
--: }

local function count_of(node)
	--: is(node, Optional(Node))
	return node and node.count or 0
end
--: is_function(count_of, { Optional(Node) }, { Number })

local function counted(node)
	--: is(node, Node)
	node.count = 1 + count_of(node.left) + count_of(node.right)
	return node
end
--: is_function(counted, { Node }, { Node })

-- All of `one` comes before all of `other`.
local function join(one, other)
	--: is(one, Optional(Node)); is(other, Optional(Node))
	if not one then return other end
	if not other then return one end
	if one.weight > other.weight then
		one.right = join(one.right, other)
		return counted(one)
	end
	other.left = join(one, other.left)
	return counted(other)
end
--: is_function(join, { Optional(Node), Optional(Node) }, { Optional(Node) })

function M.new(before)
	--: is(before, Before)
	local root, by_key = nil, {} --: is(root, Optional(Node)); is(by_key, Map(String, Node))
	-- Lehmer's generator with the multiplier 48271 (Park, Miller and Stockmeyer, 1993): the products stay below 2^53.
	local drawn = 20221
	local function draw()
		drawn = drawn * 48271 % 2147483647
		return drawn
	end
	--: is_function(draw, {}, { Number })

	-- What comes before this place, and the rest.
	local function split(node, filed, key)
		--: is(node, Optional(Node)); is(filed, Filed); is(key, String)
		if not node then return nil, nil end
		if before(node.filed, node.key, filed, key) then
			local less, rest = split(node.right, filed, key)
			node.right = less
			return counted(node), rest
		end
		local less, rest = split(node.left, filed, key)
		node.left = rest
		return less, counted(node)
	end
	--: is_function(split, { Optional(Node), Filed, String }, { Optional(Node), Optional(Node) })

	local function without(node, gone)
		--: is(node, Optional(Node)); is(gone, Node)
		if not node then return nil end
		if node == gone then return join(node.left, node.right) end
		if before(gone.filed, gone.key, node.filed, node.key) then node.left = without(node.left, gone) else node.right = without(node.right, gone) end
		return counted(node)
	end
	--: is_function(without, { Optional(Node), Node }, { Optional(Node) })

	local function take(key)
		--: is(key, String)
		local node = by_key[key]
		if not node then return end
		root, by_key[key] = without(root, node), nil
	end
	--: is_function(take, { String }, {})

	local function place_of(filed, key)
		--: is(filed, Filed); is(key, String)
		local node, less = root, 0 --: is(node, Optional(Node))
		while node do
			if before(node.filed, node.key, filed, key) then
				less = less + count_of(node.left) + 1
				node = node.right
			else node = node.left end
		end
		return less + 1
	end
	--: is_function(place_of, { Filed, String }, { Number })

	local own = { fill = function(keys, filed_of)
		local nodes = {} --: is(nodes, List(Node))
		by_key = {}
		for _, key in ipairs(keys) do
			if by_key[key] then continue end
			local node = { key = key, filed = filed_of(key), weight = draw(), count = 1, left = nil, right = nil } --: is(node, Node)
			nodes[#nodes + 1], by_key[key] = node, node
		end
		table.sort(nodes, function(a, b) return before(a.filed, a.key, b.filed, b.key) end)
		-- The tree of a sorted list, in one pass: `spine` has the nodes from the top down along the right edge.
		local spine = {} --: is(spine, List(Node))
		for _, node in ipairs(nodes) do
			local last = nil --: is(last, Optional(Node))
			while #spine > 0 do
				local top = spine[#spine]
				if not top or top.weight > node.weight then break end
				last = counted(top)
				spine[#spine] = nil
			end
			node.left = last
			local above = spine[#spine]
			if above then above.right = node end
			spine[#spine + 1] = node
		end
		for i = #spine, 1, -1 do
			local node = spine[i]
			if node then counted(node) end
		end
		root = spine[1]
	end, put = function(key, filed)
		take(key)
		local node = { key = key, filed = filed, weight = draw(), count = 1, left = nil, right = nil } --: is(node, Node)
		local less, rest = split(root, filed, key)
		root, by_key[key] = join(join(less, node), rest), node
	end, take = take, count = function() return count_of(root) end, key_at = function(index)
		local node = root --: is(node, Optional(Node))
		while node do
			local less = count_of(node.left)
			if index == less + 1 then return node.key end
			if index <= less then node = node.left else
				index = index - less - 1
				node = node.right
			end
		end
		return nil
	end, index_of = function(key)
		local node = by_key[key]
		return node and place_of(node.filed, key) or nil
	end, place_of = place_of, filed = function(key)
		local node = by_key[key]
		return node and node.filed or nil
	end } --: is(own, Ordered)
	return own
end
--: is_function(M.new, { Before }, { Ordered })

return M
