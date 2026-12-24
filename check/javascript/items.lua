-- Values that are needed twice, and so get a constant before the statement that they are in.
--
-- The checker knows that `if list[i] then use(list[i]) end` reads the same twice; TypeScript doesn't, and nobody would write it.
--
-- items(c) adds to c, the state of lower.lua:
--   set: { [text] = Index[] }: where items are assigned that are written so. functions_around: { [Index] = Function }
--   last_use: { [Index] = byte }: up to where what this read found is used again
--   is_item(node), is_sure(node): whether it's list[i] or map[key]; whether the checker knows that it's there
--   twice(node, op) -> two nodes for the same value
--   whole(node, until, make) -> what make gives, and the statements that have to run before it. node: all that it makes.
--     until: the end of the block. value_in(list, node, until): the same for one value, with the statements put into the list
--   inside(run): run in a new scope
local nodes = require("javascript.nodes")
local names = require("javascript.names")
local tree = require("javascript.tree")
local add = nodes.add
local strip, each = tree.strip, tree.each

return function(c)
	local facts, source = c.facts, c.facts.source

	-- read[text]: all reads of list[i] and map[key] that are written so, in order. set[text]: where they are assigned.
	-- last_use[Index]: up to where what this read found is used again
	local read, functions_around = {}, {}
	c.set, c.last_use, c.functions_around = {}, {}, functions_around
	function c.is_item(node)
		if node.type ~= "Index" or c.library_name(node) then
			return false
		end
		local shape = c.shape_of(node.object)
		return shape == "map" or shape == "list" and strip(node.key).type ~= "Number"
	end
	do
		local func, targets = facts.chunk, {}
		local function visit(node)
			if node.type == "Function" then
				local outer = func
				func = node
				each(node.body, visit)
				func = outer
				return false
			elseif node.type == "Assign" or node.type == "CompoundAssign" then
				for _, target in ipairs(node.targets or { node.target }) do
					targets[strip(target)] = true
				end
			elseif node.type == "Index" and c.is_item(node) then
				functions_around[node] = func
				local text = tree.text(source, node)
				local list = targets[node] and c.set or read
				list[text] = list[text] or {}
				table.insert(list[text], node)
			end
		end
		each(facts.chunk.body, visit)
	end
	function c.is_sure(node)
		local kinds = c.kinds_of(node)
		return not (kinds["nil"] or kinds.any)
	end
	for _, list in pairs(read) do
		table.sort(list, function(a, b) return a.from < b.from end)
		local tested
		for _, node in ipairs(list) do
			if not c.is_sure(node) then
				tested = node
			elseif tested and functions_around[tested] == functions_around[node] then
				c.last_use[tested] = node.to
			end
		end
	end

	-- Whether nothing that comes earlier in the root matters for this expression: neither a call, nor a test of what is in it.
	function c.can_be_early(node)
		if not c.root then
			return false
		end
		local parts = {}
		for _, one in ipairs(node.type == "Index" and { node.object, node.key } or {}) do
			each(one, function(inner)
				if inner.type == "Name" or inner.type == "Index" then
					parts[tree.text(source, inner)] = true
				end
			end)
		end
		local is_good = true
		each(c.root, function(one)
			if one.type == "Function" and not (one.from <= node.from and node.to <= one.to) then
				return false
			elseif one.to < node.from then
				if one.type == "Call" or one.type == "MethodCall" then
					is_good = is_good and not c.has_call(one)
				elseif (one.type == "Name" or one.type == "Index") and parts[tree.text(source, one)] then
					local kinds = c.kinds_of(one)
					is_good = is_good and not (kinds["nil"] or kinds["false"] or kinds.any)
				end
			end
		end)
		return is_good
	end

	function c.singular(node)
		node = strip(node)
		local name = node.type == "Name" and node.name or node.type == "Index" and node.key.value or ""
		name = type(name) == "string" and name or ""
		if name:find("^%l[%l_]+ies$") then
			return name:sub(1, -4) .. "y"
		elseif name:find("^%l[%l_]+[^s]s$") then
			return name:sub(1, -2)
		end
		return "item"
	end

	function c.constant(name, js, at)
		local binding = names.bind(c.scope, name)
		c.before[#c.before + 1] = { k = "declare", keyword = "const", target = binding, value = js, at = at }
		return binding
	end

	-- The value, as something that can be written twice; or nil after an error.
	function c.twice(node, op)
		if c.is_simple(node) then
			return c.value(node), c.value(node)
		elseif not c.before or c.is_maybe or not c.can_be_early(node) then
			c.refuse(node, "twice", op)
			return nil
		end
		local binding = c.constant("value", c.value(node), node.from)
		return c.name_of(binding), c.name_of(binding)
	end

	-- Puts what is tested here and used later into constants. until: where the block ends. Gives one that has to
	-- stay where it is, as something before it in the test matters for it; or nil.
	function c.keep_items(node, until_)
		local stay
		each(node, function(one)
			if one.type == "Function" then
				return false
			elseif c.last_use[one] and c.last_use[one] <= until_ and not c.constant_of[one] then
				-- x[i] and x[i].y alone needs none.
				local is_chain = false
				each(node, function(other)
					if other.type == "Binary" and other.op == "and" and strip(other.left) == one and c.last_use[one] <= other.to then
						local count = #c.problems
						is_chain = c.chain(other.left, other.right) ~= nil
						while #c.problems > count do
							table.remove(c.problems)
						end
					end
				end)
				if is_chain then
					return
				elseif not c.can_be_early(one) then
					stay = stay or one
					return
				end
				local object = c.shape_of(one.object)
				local js = c.value(one)
				local binding = c.constant(object == "map" and c.singular(one.object) == "item" and "value" or c.singular(one.object), js, one.from)
				c.constant_of[one] = { binding = binding }
				c.items[#c.items + 1] = { text = tree.text(source, one), binding = binding, from = one.from }
			end
		end)
		return stay
	end

	-- Runs make with a place for statements before; node: all that it makes.
	function c.whole(node, until_, make)
		local outer_before, outer_root, outer_maybe = c.before, c.root, c.is_maybe
		c.before, c.root, c.is_maybe = {}, node, false
		local stay = c.keep_items(node, until_)
		if stay then
			c.refuse(stay, "item_twice")
		end
		local js = make()
		local list = c.before
		c.before, c.root, c.is_maybe = outer_before, outer_root, outer_maybe
		return js, list
	end

	-- The same for one value. Puts what has to run before into the list, and gives the value.
	function c.value_in(list, node, until_)
		local one, early = c.whole(node, until_, function() return c.value(node) end)
		add(list, early)
		return one
	end

	-- run() in a new scope. What was tested in it isn't known behind it.
	function c.inside(run)
		local outer, count = c.scope, #c.items
		c.scope = names.scope(outer)
		local result, more = run()
		c.scope = outer
		while #c.items > count do
			c.items[#c.items] = nil
		end
		return result, more
	end
end
