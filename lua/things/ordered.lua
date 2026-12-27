-- Keys in an order that is kept as they come, go and move, so that one change among 100,000 costs as much as one among ten: a treap
-- (Seidel and Aragon, "Randomized search trees", 1996) with the count of each part. It fits behind the source of a view (ui.control, Source).
--
--   ordered.new(before) -> Ordered. before(key, other): whether the first comes before the second. Whoever makes this keeps what the keys are ordered by. For as long as a
--     key is in here, `before` has to say the same of it: take it out before that changes, and put it in again after. Of two different keys, one comes before the other
--   Ordered:
--     fill(keys): these and no others, in O(n log n)
--     put(key): it is there; one that is there already stays where it is. take(key): it isn't. Both O(log n)
--     count(), key_at(index) -> the key, or nil. O(log n)
--     index_of(key) -> its index, or nil if it isn't there. place_of(key) -> the index that one which isn't there would have, from 1 to count() + 1. Both O(log n)
--     has(key)
--   The depth is O(log n) with a probability that grows with n, whatever the order in which keys come; the numbers it draws for that are its own and the same in each run.
--   It keeps seven values for each key, in lists by a number that each key has while it's in here.
local M = {}

--: Before = Function({ String, String }, { Boolean })
--: Ordered = {
--:   fill = Function({ List(String) }, {}),
--:   put = Function({ String }, {}),
--:   take = Function({ String }, {}),
--:   count = Function({}, { Number }),
--:   key_at = Function({ Number }, { Optional(String) }),
--:   index_of = Function({ String }, { Optional(Number) }),
--:   place_of = Function({ String }, { Number }),
--:   has = Function({ String }, { Boolean }),
--: }

function M.new(before)
	--: is(before, Before)
	-- A node is a number from 1; 0 is none. most: the largest that was given out. free: the numbers up to it that no key has now.
	local keys, weights, counts, lefts, rights, numbers, free, most, root = {}, {}, {}, {}, {}, {}, {}, 0, 0
	--: is(keys, Map(Number, String)); is(weights, Map(Number, Number)); is(counts, Map(Number, Number)); is(lefts, Map(Number, Number)); is(rights, Map(Number, Number)); is(numbers, Map(String, Number)); is(free, List(Number))
	-- Lehmer's generator with the multiplier 48271 (Park, Miller and Stockmeyer, 1993): the products stay below 2^53.
	local drawn = 20221

	local function make(key)
		--: is(key, String)
		local node = table.remove(free)
		if not node then
			most = most + 1
			node = most
		end
		drawn = drawn * 48271 % 2147483647
		keys[node], weights[node], counts[node], lefts[node], rights[node], numbers[key] = key, drawn, 1, 0, 0, node
		return node
	end
	--: is_function(make, { String }, { Number })
	local function count_of(node)
		--: is(node, Number)
		return node == 0 and 0 or counts[node] or 0
	end
	--: is_function(count_of, { Number }, { Number })
	local function counted(node)
		--: is(node, Number)
		counts[node] = 1 + count_of(lefts[node] or 0) + count_of(rights[node] or 0)
		return node
	end
	--: is_function(counted, { Number }, { Number })

	-- All of `one` comes before all of `other`.
	local function join(one, other)
		--: is(one, Number); is(other, Number)
		if one == 0 then return other end
		if other == 0 then return one end
		if (weights[one] or 0) > (weights[other] or 0) then
			rights[one] = join(rights[one] or 0, other)
			return counted(one)
		end
		lefts[other] = join(one, lefts[other] or 0)
		return counted(other)
	end
	--: is_function(join, { Number, Number }, { Number })

	-- What comes before this key, and the rest.
	local function split(node, key)
		--: is(node, Number); is(key, String)
		if node == 0 then return 0, 0 end
		if before(keys[node] or "", key) then
			local less, rest = split(rights[node] or 0, key)
			rights[node] = less
			return counted(node), rest
		end
		local less, rest = split(lefts[node] or 0, key)
		lefts[node] = rest
		return less, counted(node)
	end
	--: is_function(split, { Number, String }, { Number, Number })

	local function without(node, gone, key)
		--: is(node, Number); is(gone, Number); is(key, String)
		if node == 0 then return 0 end
		if node == gone then return join(lefts[node] or 0, rights[node] or 0) end
		if before(key, keys[node] or "") then lefts[node] = without(lefts[node] or 0, gone, key) else rights[node] = without(rights[node] or 0, gone, key) end
		return counted(node)
	end
	--: is_function(without, { Number, Number, String }, { Number })

	local function place_of(key)
		--: is(key, String)
		local node, less = root, 0
		while node ~= 0 do
			if before(keys[node] or "", key) then
				less = less + count_of(lefts[node] or 0) + 1
				node = rights[node] or 0
			else node = lefts[node] or 0 end
		end
		return less + 1
	end
	--: is_function(place_of, { String }, { Number })

	local own = { fill = function(all)
		keys, weights, counts, lefts, rights, numbers, free, most, root = {}, {}, {}, {}, {}, {}, {}, 0, 0
		local sorted = {} --: is(sorted, List(String))
		for _, key in ipairs(all) do
			if numbers[key] then continue end
			numbers[key] = 0
			sorted[#sorted + 1] = key
		end
		table.sort(sorted, before)
		-- The tree of a sorted list, in one pass: `spine` has the nodes from the top down along the right edge.
		local spine = {} --: is(spine, List(Number))
		for _, key in ipairs(sorted) do
			local node, last = make(key), 0
			while #spine > 0 do
				local top = spine[#spine] or 0
				if (weights[top] or 0) > (weights[node] or 0) then break end
				last = counted(top)
				spine[#spine] = nil
			end
			lefts[node] = last
			local above = spine[#spine]
			if above then rights[above] = node end
			spine[#spine + 1] = node
		end
		for i = #spine, 1, -1 do counted(spine[i] or 0) end
		root = spine[1] or 0
	end, put = function(key)
		if numbers[key] then return end
		local less, rest = split(root, key)
		root = join(join(less, make(key)), rest)
	end, take = function(key)
		local node = numbers[key]
		if not node then return end
		root, numbers[key], keys[node] = without(root, node, key), nil, nil
		free[#free + 1] = node
	end, count = function() return count_of(root) end, key_at = function(index)
		local node = root
		while node ~= 0 do
			local less = count_of(lefts[node] or 0)
			if index == less + 1 then return keys[node] end
			if index <= less then node = lefts[node] or 0 else
				index = index - less - 1
				node = rights[node] or 0
			end
		end
		return nil
	end, index_of = function(key) return numbers[key] and place_of(key) or nil end, place_of = place_of, has = function(key) return numbers[key] ~= nil end } --: is(own, Ordered)
	return own
end
--: is_function(M.new, { Before }, { Ordered })

return M
