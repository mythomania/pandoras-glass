-- A sorted set of keys with access by index, for the data source of a view (ui.control, Source). It is a treap (Seidel and Aragon,
-- "Randomized search trees", 1996) that also stores the size of each subtree, so all operations on one key take O(log n) expected time,
-- whatever the order of insertion. The random numbers for that are the same in each run.
local M = {}

-- Returns whether the first key comes before the second. Has to be a strict total order, and must not change for keys that are in the set:
-- remove a key before the data that it's sorted by changes, and insert it again afterwards.
--: IsKeyBefore = Function({ String, String }, { Boolean })
-- replace_keys(keys): Replaces all keys, in O(n log n). Ignores duplicates.
-- insert_key(key), remove_key(key): Do nothing if the key is already there, or isn't there.
-- key_at(index): Returns nil if there is no such index. Indexes start at 1.
-- index_of(key): Returns nil if the key isn't there.
-- insertion_index_of(key): Returns the index that a key which isn't there would get, from 1 to count() + 1.
--: OrderedKeys = {
--:   replace_keys = Function({ List(String) }, {}),
--:   insert_key = Function({ String }, {}),
--:   remove_key = Function({ String }, {}),
--:   count = Function({}, { Number }),
--:   key_at = Function({ Number }, { Optional(String) }),
--:   index_of = Function({ String }, { Optional(Number) }),
--:   insertion_index_of = Function({ String }, { Number }),
--:   has_key = Function({ String }, { Boolean }),
--: }

function M.create_ordered_keys(is_before)
	--: is(is_before, IsKeyBefore)
	--: returns(OrderedKeys)
	-- A node is an index into these lists, and 0 stands for no node. max_node: the largest one so far. free_nodes: those up to it that are
	-- unused.
	local keys, weights, subtree_counts, left_children, right_children, node_by_key, free_nodes, max_node, root = {}, {}, {}, {}, {}, {}, {}, 0, 0
	--: is(keys, Map(Number, String)); is(weights, Map(Number, Number)); is(subtree_counts, Map(Number, Number)); is(left_children, Map(Number, Number)); is(right_children, Map(Number, Number)); is(node_by_key, Map(String, Number)); is(free_nodes, List(Number))
	-- Lehmer's random number generator with the multiplier 48271 (Park, Miller and Stockmeyer, 1993). Its products stay below 2^53.
	local random_state = 20221

	local function create_node(key)
		--: is(key, String)
		--: returns(Number)
		local node = table.remove(free_nodes)
		if not node then
			max_node = max_node + 1
			node = max_node
		end
		random_state = random_state * 48271 % 2147483647
		keys[node], weights[node], subtree_counts[node], left_children[node], right_children[node], node_by_key[key] = key, random_state, 1, 0, 0, node
		return node
	end
	local function get_subtree_count(node)
		--: is(node, Number)
		--: returns(Number)
		return node == 0 and 0 or subtree_counts[node] or 0
	end
	local function update_subtree_count(node)
		--: is(node, Number)
		--: returns(Number)
		subtree_counts[node] = 1 + get_subtree_count(left_children[node] or 0) + get_subtree_count(right_children[node] or 0)
		return node
	end

	-- All keys of left_tree have to come before all keys of right_tree.
	local function join(left_tree, right_tree)
		--: is(left_tree, Number); is(right_tree, Number)
		--: returns(Number)
		if left_tree == 0 then return right_tree end
		if right_tree == 0 then return left_tree end
		if (weights[left_tree] or 0) > (weights[right_tree] or 0) then
			right_children[left_tree] = join(right_children[left_tree] or 0, right_tree)
			return update_subtree_count(left_tree)
		end
		left_children[right_tree] = join(left_tree, left_children[right_tree] or 0)
		return update_subtree_count(right_tree)
	end

	-- Returns the tree of the keys that come before this key, and the tree of the others.
	local function split(node, key)
		--: is(node, Number); is(key, String)
		--: returns(Number, Number)
		if node == 0 then return 0, 0 end
		if is_before(keys[node] or "", key) then
			local lower, higher = split(right_children[node] or 0, key)
			right_children[node] = lower
			return update_subtree_count(node), higher
		end
		local lower, higher = split(left_children[node] or 0, key)
		left_children[node] = higher
		return lower, update_subtree_count(node)
	end

	local function remove_node(node, removed_node, key)
		--: is(node, Number); is(removed_node, Number); is(key, String)
		--: returns(Number)
		if node == 0 then return 0 end
		if node == removed_node then return join(left_children[node] or 0, right_children[node] or 0) end
		if is_before(key, keys[node] or "") then left_children[node] = remove_node(left_children[node] or 0, removed_node, key) else right_children[node] = remove_node(right_children[node] or 0, removed_node, key) end
		return update_subtree_count(node)
	end

	local function insertion_index_of(key)
		--: is(key, String)
		--: returns(Number)
		local node, lower_count = root, 0
		while node ~= 0 do
			if is_before(keys[node] or "", key) then
				lower_count = lower_count + get_subtree_count(left_children[node] or 0) + 1
				node = right_children[node] or 0
			else node = left_children[node] or 0 end
		end
		return lower_count + 1
	end

	local ordered_keys = { replace_keys = function(new_keys)
		keys, weights, subtree_counts, left_children, right_children, node_by_key, free_nodes, max_node, root = {}, {}, {}, {}, {}, {}, {}, 0, 0
		local sorted = {} --: is(sorted, List(String))
		for _, key in ipairs(new_keys) do
			if node_by_key[key] then continue end
			node_by_key[key] = 0
			sorted[#sorted + 1] = key
		end
		table.sort(sorted, is_before)
		-- Builds the tree from the sorted list in one pass. spine: the nodes along its right edge, from the root down.
		local spine = {} --: is(spine, List(Number))
		for _, key in ipairs(sorted) do
			local node, left_subtree = create_node(key), 0
			while #spine > 0 do
				local top = spine[#spine] or 0
				if (weights[top] or 0) > (weights[node] or 0) then break end
				left_subtree = update_subtree_count(top)
				spine[#spine] = nil
			end
			left_children[node] = left_subtree
			local parent = spine[#spine]
			if parent then right_children[parent] = node end
			spine[#spine + 1] = node
		end
		for i = #spine, 1, -1 do update_subtree_count(spine[i] or 0) end
		root = spine[1] or 0
	end, insert_key = function(key)
		if node_by_key[key] then return end
		local lower, higher = split(root, key)
		root = join(join(lower, create_node(key)), higher)
	end, remove_key = function(key)
		local node = node_by_key[key]
		if not node then return end
		root, node_by_key[key], keys[node] = remove_node(root, node, key), nil, nil
		free_nodes[#free_nodes + 1] = node
	end, count = function() return get_subtree_count(root) end, key_at = function(index)
		local node = root
		while node ~= 0 do
			local lower_count = get_subtree_count(left_children[node] or 0)
			if index == lower_count + 1 then return keys[node] end
			if index <= lower_count then node = left_children[node] or 0 else
				index = index - lower_count - 1
				node = right_children[node] or 0
			end
		end
		return nil
	end, index_of = function(key) return node_by_key[key] and insertion_index_of(key) or nil end, insertion_index_of = insertion_index_of, has_key = function(key) return node_by_key[key] ~= nil end } --: is(ordered_keys, OrderedKeys)
	return ordered_keys
end

return M
