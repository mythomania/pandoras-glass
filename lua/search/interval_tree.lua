-- Finds which of many intervals contain a number, without checking all of them. An interval tree (Cormen et al., Introduction to
-- Algorithms, "Interval trees"), implemented as a treap sorted by start, in which each node stores the largest end in its subtree. Lookups
-- take logarithmic time, plus time for each result.
local M = {}

--: function IntervalNode(T) return { start_number = Number, end_number = Number, interval_value = T, treap_priority = Number, max_end_in_subtree = Number, left_child = Optional(IntervalNode(T)), right_child = Optional(IntervalNode(T)) } end
-- get_or_create_value(start_number, end_number): Returns the value of this interval, created with create_value() if there is none.
-- for_each_containing(number, callback): Calls callback(value) for each interval that contains the number. Both ends are inclusive.
--: function IntervalTree(T) return { get_or_create_value = Function({ Number, Number }, { T }), remove_interval = Function({ Number, Number }, {}), for_each_containing = Function({ Number, Function({ T }, {}) }, {}) } end

local function update_max_end(node)
	--: is(node, IntervalNode(T))
	--: returns(IntervalNode(T))
	local left, right = node.left_child, node.right_child
	node.max_end_in_subtree = math.max(node.end_number, left and left.max_end_in_subtree or -math.huge, right and right.max_end_in_subtree or -math.huge)
	return node
end

-- Merges two trees, where all of `left` sorts before all of `right`. The node with the higher priority becomes the root.
local function join(left, right)
	--: is(left, Optional(IntervalNode(T))); is(right, Optional(IntervalNode(T)))
	--: returns(Optional(IntervalNode(T)))
	if not left then return right end
	if not right then return left end
	if left.treap_priority > right.treap_priority then
		left.right_child = join(left.right_child, right)
		return update_max_end(left)
	end
	right.left_child = join(left, right.left_child)
	return update_max_end(right)
end

local function comes_before(start_number, end_number, node)
	--: is(start_number, Number); is(end_number, Number); is(node, IntervalNode(T))
	--: returns(Boolean)
	return start_number < node.start_number or start_number == node.start_number and end_number < node.end_number
end

-- Splits the tree into the nodes that sort before this interval and the others.
local function split(node, start_number, end_number)
	--: is(node, Optional(IntervalNode(T))); is(start_number, Number); is(end_number, Number)
	--: returns(Optional(IntervalNode(T)), Optional(IntervalNode(T)))
	if not node then return nil, nil end
	if comes_before(start_number, end_number, node) then
		local before, after = split(node.left_child, start_number, end_number)
		node.left_child = after
		return before, update_max_end(node)
	end
	local before, after = split(node.right_child, start_number, end_number)
	node.right_child = before
	return update_max_end(node), after
end

local function remove_from_tree(node, start_number, end_number)
	--: is(node, Optional(IntervalNode(T))); is(start_number, Number); is(end_number, Number)
	--: returns(Optional(IntervalNode(T)))
	if not node then return nil end
	if node.start_number == start_number and node.end_number == end_number then return join(node.left_child, node.right_child) end
	if comes_before(start_number, end_number, node) then node.left_child = remove_from_tree(node.left_child, start_number, end_number) else node.right_child = remove_from_tree(node.right_child, start_number, end_number) end
	return update_max_end(node)
end

local function visit_containing(node, number, callback)
	--: is(node, Optional(IntervalNode(T))); is(number, Number); is(callback, Function({ T }, {}))
	--: returns()
	if not node or node.max_end_in_subtree < number then return end
	visit_containing(node.left_child, number, callback)
	if node.start_number > number then return end
	if node.end_number >= number then callback(node.interval_value) end
	visit_containing(node.right_child, number, callback)
end

function M.create_interval_tree(create_value)
	--: is(create_value, Function({}, { T }))
	--: returns(IntervalTree(T))
	local root, random_state = nil, 1
	--: is(root, Optional(IntervalNode(T)))
	return { get_or_create_value = function(start_number, end_number)
		local node = root
		while node do
			if node.start_number == start_number and node.end_number == end_number then return node.interval_value end
			if comes_before(start_number, end_number, node) then node = node.left_child else node = node.right_child end
		end
		-- Park and Miller's generator. Any priorities that are unrelated to the insertion order keep the tree balanced.
		random_state = random_state * 16807 % 2147483647
		local new_node = { start_number = start_number, end_number = end_number, interval_value = create_value(), treap_priority = random_state, max_end_in_subtree = end_number, left_child = nil, right_child = nil } --: is(new_node, IntervalNode(T))
		local before, after = split(root, start_number, end_number)
		root = join(join(before, new_node), after)
		return new_node.interval_value
	end, remove_interval = function(start_number, end_number) root = remove_from_tree(root, start_number, end_number) end, for_each_containing = function(number, callback) visit_containing(root, number, callback) end }
end

return M
