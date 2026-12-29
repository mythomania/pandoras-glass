-- list[i] and map[key], and values that are needed twice, which get a constant before the statement that they are in.
--
-- items(c) adds to c, the state of lower.lua:
--   is_item(node), is_sure(node): whether it's list[i] or map[key]; whether the checker knows that it's there, from a test or
--     an assignment. TypeScript doesn't, so such a read is refused, except where it may be undefined: takes_nil[node]
--   twice(node, op) -> two nodes for the same value
--   whole(node, make) -> what make gives, and the statements that have to run before it. node: all that it makes.
--     value_in(list, node): the same for one value, with the statements put into the list
--   inside(run): run in a new scope
local nodes = require("annotated_lua.javascript.nodes")
local names = require("annotated_lua.javascript.names")
local tree = require("annotated_lua.javascript.tree")
local add = nodes.add
local strip, each = tree.strip, tree.each

return function(c)
	local facts, source = c.facts, c.facts.source
	local declarations, takes_nil = facts.declarations, {}
	c.takes_nil = takes_nil

	function c.is_item(node)
		if node.type ~= "Index" or c.library_name(node) then
			return false
		end
		local shape = c.shape_of(node.object)
		return shape == "map" or shape == "list" and strip(node.key).type ~= "Number"
	end
	function c.is_sure(node)
		return not c.kinds_of(node)["nil"]
	end

	-- Only tested or compared there.
	local function tested(node)
		node = strip(node)
		if node.type == "Binary" and (node.op == "and" or node.op == "or") then
			tested(node.left)
			tested(node.right)
		else
			takes_nil[node] = true
		end
	end
	local firsts, uses = {}, {}
	each(facts.chunk.body, function(node)
		if node.type == "Clause" or node.type == "While" or node.type == "Repeat" then
			tested(node.test)
		elseif node.type == "Unary" and node.op == "not" then
			tested(node.operand)
		elseif node.type == "Binary" and (node.op == "==" or node.op == "~=") then
			takes_nil[strip(node.left)], takes_nil[strip(node.right)] = true, true
		elseif node.type == "Binary" and node.op == "or" then
			local left = strip(node.left)
			takes_nil[left] = true
			if left.type == "Binary" and left.op == "and" then
				tested(left.left)
			end
		elseif node.type == "Local" then
			for index, id in ipairs(node.names) do
				local value = node.values[index] and strip(node.values[index])
				if value and value.type == "Index" and facts.locals[id].count == 0 then
					firsts[value] = id
				end
			end
		elseif node.type == "Name" and declarations[node] then
			local id = declarations[node]
			uses[id] = uses[id] or {}
			table.insert(uses[id], node)
		end
	end)
	-- A local that is tested or compared before anything else may be undefined, too.
	for value, id in pairs(firsts) do
		local first = uses[id] and uses[id][1]
		takes_nil[value] = takes_nil[value] or not first or takes_nil[first]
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

	-- The value, as something that can be written twice; or nil after an error.
	function c.twice(node, op)
		if c.is_simple(node) then
			return c.value(node), c.value(node)
		elseif not c.before or c.is_maybe or not c.can_be_early(node) then
			c.refuse(node, "twice", op)
			return nil
		end
		local binding = names.bind(c.scope, "value")
		c.before[#c.before + 1] = { k = "declare", keyword = "const", target = binding, value = c.value(node), at = node.from }
		return c.name_of(binding), c.name_of(binding)
	end

	-- Runs make with a place for statements before; node: all that it makes.
	function c.whole(node, make)
		local outer_before, outer_root, outer_maybe = c.before, c.root, c.is_maybe
		c.before, c.root, c.is_maybe = {}, node, false
		local js = make()
		local list = c.before
		c.before, c.root, c.is_maybe = outer_before, outer_root, outer_maybe
		return js, list
	end

	-- The same for one value. Puts what has to run before into the list, and gives the value.
	function c.value_in(list, node)
		local one, early = c.whole(node, function() return c.value(node) end)
		add(list, early)
		return one
	end

	function c.inside(run)
		local outer = c.scope
		c.scope = names.scope(outer)
		local result, more = run()
		c.scope = outer
		return result, more
	end
end
