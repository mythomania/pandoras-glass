-- Finds which of many ranges contain a number, without checking all of them. An interval tree (Cormen et al., Introduction to Algorithms, "Interval trees"), implemented as a treap sorted by start, in which each node
-- stores the largest end in its subtree. Lookups take logarithmic time, plus time for each result.
--
--   ranges.new(make) -> { get(from, to), remove(from, to), around(number, f) }
--     get: the value for this range, created with make() if it doesn't exist. around: calls f(value) for each range with from <= number <= to
local M = {}

--: function Node(T) return { from = Number, to = Number, what = T, weight = Number, furthest = Number, left = Optional(Node(T)), right = Optional(Node(T)) } end
--: function Ranges(T) return { get = Function({ Number, Number }, { T }), remove = Function({ Number, Number }, {}), around = Function({ Number, Function({ T }, {}) }, {}) } end

local function measure(node)
	--: is(node, Node(T))
	local left, right = node.left, node.right
	node.furthest = math.max(node.to, left and left.furthest or -math.huge, right and right.furthest or -math.huge)
	return node
end
--: is_function(measure, { Node(T) }, { Node(T) })

-- Merges two trees, where all of `left` sorts before all of `right`. The node with the higher priority becomes the root.
local function joined(left, right)
	--: is(left, Optional(Node(T))); is(right, Optional(Node(T)))
	if not left then return right end
	if not right then return left end
	if left.weight > right.weight then
		left.right = joined(left.right, right)
		return measure(left)
	end
	right.left = joined(left, right.left)
	return measure(right)
end
--: is_function(joined, { Optional(Node(T)), Optional(Node(T)) }, { Optional(Node(T)) })

local function comes_before(from, to, node)
	--: is(from, Number); is(to, Number); is(node, Node(T))
	return from < node.from or from == node.from and to < node.to
end
--: is_function(comes_before, { Number, Number, Node(T) }, { Boolean })

-- Splits the tree into what sorts before this range, and what sorts after it.
local function cut(node, from, to)
	--: is(node, Optional(Node(T))); is(from, Number); is(to, Number)
	if not node then return nil, nil end
	if comes_before(from, to, node) then
		local before, after = cut(node.left, from, to)
		node.left = after
		return before, measure(node)
	end
	local before, after = cut(node.right, from, to)
	node.right = before
	return measure(node), after
end
--: is_function(cut, { Optional(Node(T)), Number, Number }, { Optional(Node(T)), Optional(Node(T)) })

local function without(node, from, to)
	--: is(node, Optional(Node(T))); is(from, Number); is(to, Number)
	if not node then return nil end
	if node.from == from and node.to == to then return joined(node.left, node.right) end
	if comes_before(from, to, node) then node.left = without(node.left, from, to) else node.right = without(node.right, from, to) end
	return measure(node)
end
--: is_function(without, { Optional(Node(T)), Number, Number }, { Optional(Node(T)) })

local function each_around(node, number, f)
	--: is(node, Optional(Node(T))); is(number, Number); is(f, Function({ T }, {}))
	if not node or node.furthest < number then return end
	each_around(node.left, number, f)
	if node.from > number then return end
	if node.to >= number then f(node.what) end
	each_around(node.right, number, f)
end
--: is_function(each_around, { Optional(Node(T)), Number, Function({ T }, {}) }, {})

function M.new(make)
	--: is(make, Function({}, { T }))
	local top, seed = nil, 1
	--: is(top, Optional(Node(T)))
	return { get = function(from, to)
		local node = top
		while node do
			if node.from == from and node.to == to then return node.what end
			if comes_before(from, to, node) then node = node.left else node = node.right end
		end
		-- Park and Miller's generator. Any priorities that are unrelated to the insertion order keep the tree balanced.
		seed = seed * 16807 % 2147483647
		local own = { from = from, to = to, what = make(), weight = seed, furthest = to, left = nil, right = nil } --: is(own, Node(T))
		local before, after = cut(top, from, to)
		top = joined(joined(before, own), after)
		return own.what
	end, remove = function(from, to) top = without(top, from, to) end, around = function(number, f) each_around(top, number, f) end }
end
--: is_function(M.new, { Function({}, { T }) }, { Ranges(T) })

return M
