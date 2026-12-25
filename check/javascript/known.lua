-- What is known of an expression: from its type, and from how it is written. Nothing here makes JavaScript.
--
-- known(c) adds to c, the state of lower.lua:
--   type_of(node), kinds_of(node), shape_of(node): of an expression, as shapes.lua has them
--   id_of(node): the Id of a local, or nil. value_of: { [Id] = the value of a local that has always the same }
--   library_name(node): "math.floor", for that or a local that is always that. called_name(call): the same for what is called
--   is_whole(node), is_positive(node), result_count(call), function_at(call), and what the comments say
local shapes = require("javascript.shapes")
local tree = require("javascript.tree")
local strip, each = tree.strip, tree.each

local BOOLEAN = { kind = "prim", name = "Boolean" }

return function(c)
	local facts, source = c.facts, c.facts.source
	local declarations, locals = facts.declarations, facts.locals

	function c.type_of(node)
		node = strip(node)
		return (tree.COMPARISONS[node.op] or node.op == "not") and BOOLEAN or facts.type(node) or { kind = "top" }
	end

	-- { [Id] = all that is ever put into a local }, or nothing if that can't be told
	local values_of, open = {}, {}
	each(facts.chunk.body, function(node)
		if node.type == "Local" or node.type == "Assign" then
			for index, target in ipairs(node.names or node.targets) do
				local id = node.names and target or strip(target).type == "Name" and declarations[strip(target)]
				if type(id) == "table" then
					local list = values_of[id] or node.names and {} or { is_partial = true }
					values_of[id] = list
					local one = node.values[index]
					if one and (#node.values >= #(node.names or node.targets) or index < #node.values) then
						list[#list + 1] = one
					elseif #node.values > 0 then
						list.is_partial = true
					else
						list.is_nil = true
					end
				end
			end
		end
	end)
	local NUMBERS = { ["+"] = true, ["-"] = true, ["*"] = true, ["/"] = true, ["%"] = true, ["^"] = true, ["#"] = true }
	function c.kinds_of(node)
		node = strip(node)
		-- Classes with operators are refused, so these have only one meaning.
		if NUMBERS[node.op] then
			return { number = true }
		elseif node.op == ".." then
			return { string = true }
		end
		local kinds = shapes.kinds(c.type_of(node))
		if kinds.any and node.type == "Name" and type(declarations[node]) == "table" then
			-- The checker leaves out what it doesn't know of a value, such as of a sum in a loop.
			local id = declarations[node]
			local stated, list = facts.stated(id), values_of[id]
			if stated then
				return shapes.kinds(stated)
			elseif list and not list.is_partial and not open[id] then
				open[id] = true
				local all = { ["nil"] = list.is_nil }
				for _, one in ipairs(list) do
					for kind in pairs(c.kinds_of(one)) do
						all[kind] = true
					end
				end
				open[id] = nil
				return all
			elseif open[id] then
				return {}
			end
		end
		if kinds.any and node.type == "Binary" and (node.op == "and" or node.op == "or") then
			-- The checker looked at it only as a condition.
			local left, result = c.kinds_of(node.left), c.kinds_of(node.right)
			for kind in pairs(left) do
				if (kind == "nil" or kind == "false") == (node.op == "and") or kind == "any" then
					result[kind] = true
				end
			end
			return result
		end
		return kinds
	end

	-- "list", "map", "set" or "record"; or nil, and the message why not.
	function c.shape_of(node)
		local found
		for _, one in ipairs(shapes.members(c.type_of(node))) do
			local shape = shapes.shape(one)
			shape = shape == "class" and "record" or shape
			if shape and found and shape ~= found then
				return nil, "unknown_table"
			end
			found = found or shape
		end
		return found, "unknown_table"
	end

	-- The type of what can be put into list[i] or x.name, or nil.
	function c.place_of(node)
		local key = strip(node.key)
		for _, one in ipairs((shapes.members(c.type_of(node.object)))) do
			one = one.bound or one
			local entry = one.kind == "table" and (key.type == "String" and (one.fields[key.value]
				or one.class and one.class.fields and one.class.fields[key.value]) or one.index and one.index.value)
			if entry then
				return entry.get or entry.set
			end
		end
	end

	function c.id_of(node)
		node = strip(node)
		local id = node.type == "Name" and declarations[node]
		return type(id) == "table" and id or nil
	end
	-- The value of a local that has always the same.
	c.value_of, c.loop_starts = {}, {}
	each(facts.chunk.body, function(node)
		if node.type == "Local" then
			for index, id in ipairs(node.names) do
				c.value_of[id] = locals[id].count == 0 and node.values[index] or nil
			end
		elseif node.type == "NumericFor" and locals[node.var].count == 0 then
			c.loop_starts[node.var] = node
		end
	end)
	function c.is_constant(id)
		return locals[id] and locals[id].count == 0
	end

	-- "math.floor", for math.floor or a local that is always that; or nil.
	function c.library_name(node)
		node = strip(node)
		if node.type == "Name" then
			local id = declarations[node]
			if type(id) == "string" then
				return id
			end
			local value = c.value_of[id] and strip(c.value_of[id])
			local name = value and (value.type == "Name" or value.type == "Index") and c.library_name(value)
			return name and name ~= "math.huge" and name ~= "math.pi" and name or nil
		elseif node.type == "Index" and strip(node.object).type == "Name" and node.key.type == "String" then
			local id = declarations[strip(node.object)]
			return type(id) == "string" and id .. "." .. node.key.value or nil
		end
	end
	function c.called_name(node)
		if node.type == "MethodCall" then
			return c.kinds_of(node.object).string and "string." .. node.method.value or nil
		end
		return node.type == "Call" and c.library_name(node.callee) or nil
	end

	function c.step_of(loop)
		local step = loop.step and strip(loop.step)
		return not step and 1 or step.type == "Number" and step.value
			or step.type == "Unary" and step.op == "-" and strip(step.operand).type == "Number" and -strip(step.operand).value or nil
	end
	-- Whether a number is surely whole, and of a size that both languages write in the same way. may_be_large: that doesn't matter.
	local asked = {}
	-- Whether all that a local ever gets is whole. A sum that grows by a small number each time doesn't become too large.
	local function gets_whole(id, may_be_large)
		local list = values_of[id]
		if asked[id] then
			return may_be_large or asked[id] == "in a step"
		elseif not list or list.is_partial or list.is_nil and #list == 0 or #list ~= locals[id].count + (list.is_nil and 0 or 1) then
			return false
		end
		asked[id] = "at first"
		local is_good = true
		for _, one in ipairs(list) do
			one = strip(one)
			local by = (one.op == "+" or one.op == "-") and one.right and strip(one.right)
			local is_step = by and by.type == "Number" and math.abs(by.value) < 1e5 and declarations[strip(one.left)] == id
			asked[id] = is_step and "in a step" or "at first"
			is_good = is_good and c.is_whole(one, may_be_large)
		end
		asked[id] = nil
		return is_good
	end
	function c.is_whole(node, may_be_large)
		node = strip(node)
		local kind = node.type
		if kind == "Number" then
			return node.value % 1 == 0 and math.abs(node.value) < 1e14
		elseif kind == "Unary" then
			return node.op == "#" or node.op == "-" and c.is_whole(node.operand, may_be_large)
		elseif kind == "Binary" and node.op == "and" then
			-- What is on the left comes out only if it is nil or false.
			return c.is_whole(node.right, may_be_large)
		elseif kind == "Binary" and node.op == "%" and not may_be_large and strip(node.right).type ~= "Number" then
			return false
		elseif kind == "Binary" and (node.op == "+" or node.op == "-" or node.op == "%" or node.op == "or" or node.op == "*" and may_be_large) then
			return c.is_whole(node.left, may_be_large) and c.is_whole(node.right, may_be_large)
		elseif kind == "Name" then
			local id = declarations[node]
			local loop = c.loop_starts[id]
			if loop then
				return c.is_whole(loop.start, may_be_large) and (c.step_of(loop) or 0.5) % 1 == 0
			end
			return c.counts[id] or c.value_of[id] ~= nil and c.is_whole(c.value_of[id], may_be_large)
				or type(id) == "table" and gets_whole(id, may_be_large)
		elseif kind == "Call" then
			local name = c.library_name(node.callee)
			if name == "math.max" or name == "math.min" or name == "math.abs" then
				for _, one in ipairs(node.args) do
					if not c.is_whole(one, may_be_large) then
						return false
					end
				end
				return true
			end
			return may_be_large and (name == "math.floor" or name == "math.ceil")
		end
		return false
	end
	-- Locals that `ipairs` counts.
	c.counts = {}
	-- Whether it's surely 0 or more, or with from_one 1 or more.
	function c.is_positive(node, from_one)
		node = strip(node)
		local kind = node.type
		if kind == "Number" then
			return node.value >= (from_one and 1 or 0)
		elseif kind == "Unary" then
			return node.op == "#" and not from_one
		elseif kind == "Binary" and node.op == "%" then
			return not from_one and c.is_positive(node.right)
		elseif kind == "Binary" and node.op == "+" then
			return c.is_positive(node.left) and c.is_positive(node.right, from_one) or c.is_positive(node.left, from_one) and c.is_positive(node.right)
		elseif kind == "Name" then
			local id = declarations[node]
			local loop = c.loop_starts[id]
			if loop then
				return (c.step_of(loop) or -1) > 0 and c.is_positive(loop.start, from_one)
			end
			return c.counts[id] or c.value_of[id] ~= nil and c.is_positive(c.value_of[id], from_one)
		elseif kind == "Call" and c.library_name(node.callee) == "math.max" then
			for _, one in ipairs(node.args) do
				if c.is_positive(one, from_one) then
					return true
				end
			end
		end
		return false
	end

	-- Whether something in it can change something else, or see what was changed: any call but those of the library.
	function c.has_call(node)
		local found = false
		each(node, function(one)
			if one.type == "Function" then
				return false
			elseif one.type == "Call" or one.type == "MethodCall" then
				local name = c.called_name(one)
				found = found or not name or name == "attempt" or name:find("^table%.") ~= nil or name == "error"
			end
		end)
		return found
	end

	-- Whether it can be written twice: names and fields.
	function c.is_simple(node)
		node = strip(node)
		if node.type == "Index" then
			return strip(node.key).type == "String" and c.shape_of(node.object) == "record" and c.is_simple(node.object)
		end
		return node.type == "Name" or node.type == "String" or node.type == "Number" or node.type == "True" or node.type == "False"
			or node.type == "Nil"
	end

	-- The function type that is called, or nil.
	function c.function_at(node)
		local type = facts.called(node)
		if not type and node.type == "MethodCall" then
			for _, one in ipairs(shapes.members(c.type_of(node.object))) do
				if one.kind == "table" then
					local entry = one.fields[node.method.value] or one.class and one.class.fields[node.method.value]
					type = type or entry and (entry.value or entry.get)
				end
			end
		elseif not type then
			type = c.type_of(node.callee)
		end
		for _, one in ipairs(type and shapes.members(type) or {}) do
			if one.kind == "function" then
				return one
			end
		end
	end

	function c.captures_of(node)
		local pattern = strip(node.type == "MethodCall" and node.args[1] or node.args[2] or node)
		local _, count = (pattern.value or ""):gsub("%%.", ""):gsub("%(", "")
		return count
	end
	function c.result_count(node)
		node = strip(node)
		if node.type ~= "Call" and node.type ~= "MethodCall" then
			return 1
		end
		local name = c.called_name(node)
		if name == "attempt" or name == "string.gsub" or name == "string.find" then
			return 2
		elseif name == "string.match" then
			return math.max(1, c.captures_of(node))
		elseif name or node.type == "Call" and c.maker_at(node.callee) then
			return 1
		end
		local func = c.function_at(node)
		return func and #func.results or 1
	end

	-- Whether two expressions are the same but for the names a and b.
	function c.mirrors(one, other, a, b)
		one, other = strip(one), strip(other)
		if one.type ~= other.type or one.op ~= other.op or one.value ~= other.value then
			return false
		elseif one.type == "Name" then
			local x, y = declarations[one], declarations[other]
			return x == a and y == b or x == y and x ~= a and x ~= b
		elseif one.type == "Function" then
			return false
		end
		local x, y = {}, {}
		local function parts(node, list)
			each(node, function(inner)
				if inner ~= node then
					list[#list + 1] = inner
					return false
				end
			end)
		end
		parts(one, x)
		parts(other, y)
		for index = 1, math.max(#x, #y) do
			if not x[index] or not y[index] or not c.mirrors(x[index], y[index], a, b) then
				return false
			end
		end
		return #x > 0 or one.type == "String" or one.type == "Number" or one.type == "Nil" or one.type == "True" or one.type == "False"
	end

	-- What an assignment changes, and what a value sees of that.
	function c.sees(node, target)
		target = strip(target)
		local found = false
		if target.type == "Name" then
			local id = declarations[target]
			each(node, function(one) found = found or one.type == "Name" and declarations[one] == id end)
			return found or (locals[id] or {}).captured and c.has_call(node)
		end
		local key = strip(target.key).type == "String" and strip(target.key).value
		each(node, function(one)
			if one.type == "Index" then
				local own = strip(one.key).type == "String" and strip(one.key).value
				found = found or own == key
			elseif not key and (one.type == "Unary" and one.op == "#" or one.type == "Call" and c.called_name(one)) then
				found = true
			end
		end)
		return found or c.has_call(node)
	end
	function c.is_fixed(node)
		node = strip(node)
		return node.type == "Number" or node.type == "String" or node.type == "Nil" or node.type == "True" or node.type == "False"
			or node.type == "Name" and c.is_constant(declarations[node]) or node.type == "Table" and #node.items == 0
	end
	-- Whether no call can change it.
	function c.is_apart(node)
		node = strip(node)
		return c.is_fixed(node) or node.type == "Name" and locals[declarations[node]] ~= nil and not locals[declarations[node]].captured
	end

	-- Whether the last branch is always taken if it is asked: the others leave only one case.
	function c.is_last_case(clause)
		local node = strip(clause.test)
		if node.type ~= "Binary" or node.op ~= "==" then
			return false
		end
		local left, right = strip(node.left), strip(node.right)
		if left.type == "Index" and right.type == "String" and strip(left.key).type == "String" and not c.library_name(left) then
			local list, any = shapes.members(c.type_of(left.object))
			for _, one in ipairs(list) do
				local entry = one.kind == "table" and one.fields[strip(left.key).value]
				if not entry or entry.tag ~= right.value then
					return false
				end
			end
			return #list > 0 and not any
		elseif left.type == "Call" and c.library_name(left.callee) == "type" and right.type == "String" then
			local kinds, count = c.kinds_of(left.args[1]), 0
			for kind in pairs(kinds) do
				kind = (kind == "true" or kind == "false") and "boolean" or kind
				count = count + (kind ~= right.value and 1 or 0)
			end
			return count == 0
		end
		return false
	end

	-- Whether a loop's number is only used to read lists there, so that it can count from 0.
	function c.only_positions(id, body)
		local uses, good = 0, 0
		each(body, function(node)
			local place = node.type == "Call" and c.called_name(node) == "table.remove" and node.args[2] and strip(node.args[2])
			if place and place.type == "Name" and declarations[place] == id then
				good = good + 1
			end
			if node.type == "Name" and declarations[node] == id then
				uses = uses + 1
			elseif node.type == "Index" and strip(node.key).type ~= "String" then
				local key = strip(node.key)
				if key.type == "Binary" and (key.op == "+" or key.op == "-") and strip(key.right).type == "Number" then
					key = strip(key.left)
				end
				if key.type == "Name" and declarations[key] == id and c.shape_of(node.object) == "list" then
					good = good + 1
				end
			end
		end)
		return uses > 0 and uses == good and locals[id].count == 0
	end
	-- Whether the expression gives the same in each round.
	function c.stays(node, body)
		local is_good, reads_items, reads_fields = true, false, {}
		each(node, function(one)
			if one.type == "Name" then
				local id = declarations[one]
				is_good = is_good and (type(id) == "string" or c.is_constant(id))
			elseif one.type == "Unary" and one.op == "#" then
				reads_items = true
			elseif one.type == "Index" and strip(one.key).type == "String" then
				if not c.library_name(one) then
					reads_fields[strip(one.key).value] = true
				end
			elseif one.type == "Index" or one.type == "Function" or one.type == "Table" then
				is_good = false
			elseif one.type == "Call" or one.type == "MethodCall" then
				is_good = is_good and (c.called_name(one) or ""):find("^math%.") ~= nil
			end
		end)
		if not reads_items and next(reads_fields) == nil then
			return is_good
		end
		each(body, function(one)
			if one.type == "Call" or one.type == "MethodCall" then
				local name = c.called_name(one)
				is_good = is_good and name ~= nil and not name:find("^table%.[imrs]") and name ~= "attempt"
			elseif one.type == "Assign" or one.type == "CompoundAssign" then
				for _, target in ipairs(one.targets or { one.target }) do
					target = strip(target)
					if target.type == "Index" then
						is_good = is_good and strip(target.key).type == "String" and not reads_fields[strip(target.key).value]
					end
				end
			end
		end)
		return is_good
	end
end
