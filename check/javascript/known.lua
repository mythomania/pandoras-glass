-- What is known of an expression: from its type, and from how it is written. Nothing here makes JavaScript.
--
-- known(c) adds to c, the state of lower.lua:
--   type_of(node), kinds_of(node), shape_of(node): of an expression, as shapes.lua has them
--   id_of(node): the Id of a local, or nil. value_of: { [Id] = the value of a local that has always the same }
--   library_name(node): "math.floor", for that or a local that is always that. called_name(call): the same for what is called
--   is_whole(node), size_of(node), is_positive(node), result_count(call), function_at(call), and what the comments say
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
	local values_of = {}
	-- { [Id] = true }: what a loop over pairs or ipairs gives, which is never nil
	local from_table = {}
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
	require("javascript.proof")(c)
	-- What it can be, as { string, number, true, false, nil, table, function = true }. any: that isn't proven, so it can be anything.
	function c.kinds_of(node)
		local kinds = {}
		local list = c.proven(node)
		for _, one in ipairs(list or {}) do
			for kind in pairs(shapes.kinds(one)) do
				kinds[kind] = true
			end
		end
		if not list then
			local _, is_there = c.proven_type(c.type_of(node))
			local id = strip(node).type == "Name" and declarations[strip(node)]
			kinds.any = true
			kinds["nil"] = not (from_table[id] or is_there or id and c.was_tested(strip(node))) or nil
		end
		return kinds
	end

	-- What a Table is made as: "list", "map", "set", "record" or "class"; nil if nothing says it, or two things different ones.
	-- And the type that says it.
	function c.made_shape(node)
		local first = node.items[1]
		local shape, of
		local fitting, others = {}, {}
		for _, one in ipairs(shapes.members(facts.wanted(node) or facts.type(node) or { kind = "top" })) do
			-- { "a" } and { name = "a" } tell themselves which case of a OneOf they are.
			local found = shapes.shape(one)
			local list = first and (found == "list") == (first.key ~= nil) and others or fitting
			list[#list + 1] = found and { shape = found, type = one } or nil
		end
		for _, one in ipairs(#fitting > 0 and fitting or others) do
			if shape and shape ~= one.shape then
				return nil
			end
			shape, of = one.shape, of or one.type
		end
		return shape, of
	end

	-- "list", "map", "set" or "record"; or nil, and the message why not.
	function c.shape_of(node)
		local found
		local list = c.proven(node)
		if not list then return nil, "unknown_table" end
		for _, one in ipairs(list) do
			if c.is_demanded[one] and not one.shape then
				return nil, "unknown_table"
			end
			local shape = shapes.shape(one)
			shape = shape == "class" and "record" or shape
			-- What it's used as is known of a copy, but it is what it was made as.
			local home = one.file and one.file ~= facts.path and c.proof_of(one.file) or c
			local made = home.made_by(one)
			local form = shape
			if made then
				form = home.made_shape(made)
			end
			if one.kind == "table" and not form or shape and shape ~= form or found and form and form ~= found then
				return nil, "unknown_table"
			end
			found = found or form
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
	-- Whether it's a module, this one or one that is required, also by another name.
	function c.is_module(node)
		local id = c.id_of(node)
		while id do
			if id == c.plan.module or facts.modules[id] then
				return true
			end
			id = c.value_of[id] and c.id_of(c.value_of[id])
		end
		return false
	end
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
	each(facts.chunk.body, function(node)
		if node.type == "GenericFor" and #node.values == 1 and strip(node.values[1]).type == "Call" then
			local name = c.called_name(strip(node.values[1]))
			for _, id in ipairs((name == "pairs" or name == "ipairs") and node.vars or {}) do
				from_table[id] = locals[id].count == 0 or nil
			end
		end
	end)

	function c.step_of(loop)
		local step = loop.step and strip(loop.step)
		return not step and 1 or step.type == "Number" and step.value
			or step.type == "Unary" and step.op == "-" and strip(step.operand).type == "Number" and -strip(step.operand).value or nil
	end
	-- { [Id] = loop }: what counts 1, 2, 3 there and is nothing else
	local in_steps = {}
	each(facts.chunk.body, function(node)
		if node.type == "NumericFor" and locals[node.var].count == 0 and strip(node.start).type == "Number" and strip(node.start).value == 1
			and c.step_of(node) == 1 then
			in_steps[node.var] = node
		elseif node.type == "GenericFor" and #node.values == 1 and strip(node.values[1]).type == "Call"
			and c.called_name(strip(node.values[1])) == "ipairs" and locals[node.vars[1]].count == 0 then
			in_steps[node.vars[1]] = node
		end
	end)
	-- Whether a number is surely whole, however large.
	local asked = {}
	-- Calls f with each value that a local ever gets, until one isn't good. False too if not all of them are known.
	local function all_it_gets(id, f)
		local list = values_of[id]
		if not list or list.is_partial or list.is_nil and #list == 0 or #list ~= locals[id].count + (list.is_nil and 0 or 1) then
			return false
		end
		for _, one in ipairs(list) do
			if not f(strip(one)) then
				return false
			end
		end
		return true
	end
	function c.is_whole(node)
		node = strip(node)
		local kind, op = node.type, node.op
		if kind == "Number" then
			return node.value % 1 == 0
		elseif kind == "Unary" then
			return op == "#" or op == "-" and c.is_whole(node.operand)
		elseif kind == "Binary" and op == "and" then
			-- What is on the left comes out only if it is nil or false.
			return c.is_whole(node.right)
		elseif kind == "Binary" and (op == "+" or op == "-" or op == "%" or op == "or" or op == "*") then
			return c.is_whole(node.left) and c.is_whole(node.right)
		elseif kind == "Name" then
			local id = declarations[node]
			local loop = c.loop_starts[id]
			if loop then
				return c.is_whole(loop.start) and (c.step_of(loop) or 0.5) % 1 == 0
			elseif c.counts[id] or c.value_of[id] ~= nil and c.is_whole(c.value_of[id]) then
				return true
			elseif type(id) ~= "table" or asked[id] then
				return asked[id] or false
			end
			asked[id] = true
			local is_good = all_it_gets(id, c.is_whole)
			asked[id] = nil
			return is_good
		elseif kind == "Call" then
			local name = c.library_name(node.callee)
			if name == "math.max" or name == "math.min" or name == "math.abs" then
				for _, one in ipairs(node.args) do
					if not c.is_whole(one) then
						return false
					end
				end
				return true
			end
			return name == "math.floor" or name == "math.ceil"
		end
		return false
	end
	-- For a number that both languages write in the same way, as it's surely whole, not -0 and below MOST: how large it
	-- can be. Otherwise nil. What grows by at most LITTLE each time would take hours to get to COUNTED.
	local MOST, COUNTED, LITTLE = 1e14, 1e13, 16
	local measured = {}
	local function sum_of(left, right)
		local sum = left and right and left + right
		return sum and sum < MOST and sum or nil
	end
	function c.size_of(node)
		node = strip(node)
		local kind, op = node.type, node.op
		if kind == "Number" then
			local size = math.abs(node.value)
			return size % 1 == 0 and size < MOST and size or nil
		elseif kind == "Unary" then
			return op == "#" and 2 ^ 32 or op == "-" and c.is_positive(node.operand, true) and c.size_of(node.operand) or nil
		elseif kind == "Binary" and op == "and" then
			return c.size_of(node.right)
		elseif kind == "Binary" and (op == "+" or op == "-") then
			return sum_of(c.size_of(node.left), c.size_of(node.right))
		elseif kind == "Binary" and op == "%" then
			local by = strip(node.right)
			return by.type == "Number" and by.value > 0 and c.size_of(node.left) and c.size_of(by) or nil
		elseif kind == "Binary" and op == "or" then
			local left, right = c.size_of(node.left), c.size_of(node.right)
			return left and right and math.max(left, right)
		elseif kind == "Name" then
			local id = declarations[node]
			local loop = c.loop_starts[id]
			if loop then
				local start, step = c.size_of(loop.start), c.step_of(loop) or 0.5
				return start and start <= COUNTED and step % 1 == 0 and math.abs(step) <= LITTLE and 2 * COUNTED or nil
			elseif c.counts[id] then
				return 2 ^ 32
			elseif c.value_of[id] ~= nil then
				return c.size_of(c.value_of[id])
			elseif type(id) ~= "table" or measured[id] then
				return nil
			end
			measured[id] = true
			local most = 0
			local is_good = all_it_gets(id, function(one)
				local by = (one.op == "+" or one.op == "-") and one.right and strip(one.right)
				local is_step = by and by.type == "Number" and by.value % 1 == 0 and by.value <= LITTLE and declarations[strip(one.left)] == id
				local size = is_step and COUNTED or c.size_of(one)
				most = math.max(most, size or 0)
				return size
			end)
			measured[id] = nil
			return is_good and sum_of(most, COUNTED) or nil
		elseif kind == "Call" then
			local name = c.library_name(node.callee)
			local most = (name == "math.max" or name == "math.min" or name == "math.abs") and 0 or nil
			for _, one in ipairs(most and node.args or {}) do
				local size = c.size_of(one)
				most = most and size and math.max(most, size)
			end
			return most
		end
		return nil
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
				for _, given in ipairs(one.args) do
					found = found or c.kinds_of(given)["function"] or false
				end
			end
		end)
		return found
	end

	-- Who calls a function that is written where it's handed over is known from there.
	each(facts.chunk.body, function(node)
		for _, given in ipairs((node.type == "Call" or node.type == "MethodCall") and node.args or {}) do
			local type = strip(given).type == "Function" and facts.function_type(strip(given))
			for index in ipairs(type and strip(given).params or {}) do
				type.params[index].is_handed_over = true
			end
		end
	end)

	-- What a function further in assigns, and where lists are handed on or used in such a function: { [Id] = Name[] }.
	local functions, loops, handed_on, plain_use = {}, {}, {}, {}
	-- Nothing comes after a return, so what it hands on doesn't matter.
	local returned = {}
	each(facts.chunk.body, function(node)
		if node.type == "Function" then
			functions[#functions + 1] = node
		elseif node.type == "While" or node.type == "Repeat" or node.type == "NumericFor" or node.type == "GenericFor" then
			loops[#loops + 1] = node
		elseif node.type == "Index" or node.type == "Unary" and node.op == "#" or node.type == "Return" then
			if node.type == "Return" then
				each(node.values, function(one)
					returned[one] = true
					return one.type ~= "Function"
				end)
			else
				plain_use[strip(node.object or node.operand)] = true
			end
		elseif node.type == "Call" and node.args[1] then
			local name = c.called_name(node)
			plain_use[strip(node.args[1])] = name == "ipairs" or name == "pairs" or name == "unpack" or name and name:find("^table%.") ~= nil or nil
		end
	end)
	local function has(node, from) return node.from <= from and from <= node.to end
	-- Whether a function has the one place in it and not the other.
	local function is_between(from, other)
		for _, func in ipairs(functions) do
			if has(func, from) and not has(func, other) then
				return true
			end
		end
		return false
	end
	c.is_further_in = is_between
	local changed_inside = {}
	each(facts.chunk.body, function(node)
		if node.type == "Assign" or node.type == "CompoundAssign" then
			for _, target in ipairs(node.targets or { node.target }) do
				target = strip(target)
				local id = target.type == "Name" and declarations[target]
				if type(id) == "table" and (locals[id] or {}).captured then
					changed_inside[id] = changed_inside[id] or is_between(target.from, id.from)
				end
			end
		elseif node.type == "Name" and type(declarations[node]) == "table"
			and (not (plain_use[node] or returned[node]) or is_between(node.from, declarations[node].from)) then
			local id = declarations[node]
			handed_on[id] = handed_on[id] or {}
			table.insert(handed_on[id], node)
		end
	end)
	-- LuaJIT reads a local only when it needs it, so in n + f() it is what f makes of it. JavaScript reads from left to right.
	function c.is_read_late(node, later)
		node = strip(node)
		local id = node.type == "Name" and declarations[node]
		return changed_inside[id] and not is_between(node.from, id.from) and c.has_call(later) or false
	end
	-- Whether what is called in later can change what this key or object is.
	function c.is_moved(node, later)
		node = strip(node)
		local left = node.type == "Binary" and node.op == "+" and strip(node.right).type == "Number" and strip(node.left)
		if left and left.type == "Unary" and left.op == "#" then
			return c.may_change_length(left.operand, later)
		end
		return not c.is_apart(node) and c.has_call(later)
	end
	-- Whether an assignment may take something out.
	function c.gives_nil(node)
		for _, one in ipairs(node.values) do
			if c.kinds_of(one)["nil"] then
				return true
			end
		end
		return #node.values < #node.targets
	end
	-- { [Id] = true }: lists that something may be taken out of
	local shortened = {}
	each(facts.chunk.body, function(node)
		if node.type == "Call" and c.called_name(node) == "table.remove" then
			shortened[c.id_of(node.args[1]) or false] = true
		end
		for _, target in ipairs(node.type == "Assign" and c.gives_nil(node) and node.targets or {}) do
			target = strip(target)
			shortened[target.type == "Index" and c.id_of(target.object) or false] = true
		end
	end)
	-- Whether list[key] = value can't leave a gap: that is there already, or it's the next one.
	-- whole: the statement that it's in, if it's one that assigns
	function c.is_in_order(target, whole)
		local key, text = strip(target.key), tree.text(source, target.object)
		-- list[1], list[2] = a, b
		for _, other in ipairs(key.type == "Number" and whole and whole.targets or {}) do
			other = strip(other)
			if other.type == "Index" and strip(other.key).type == "Number" and strip(other.key).value == key.value - 1
				and tree.text(source, other.object) == text and c.is_in_order(other, whole) then
				return true
			end
		end
		if key.type == "Number" then
			local id = strip(target.object).type == "Name" and declarations[strip(target.object)]
			local made = id and c.value_of[id] and strip(c.value_of[id])
			local is_kept = made and made.type == "Table" and not c.may_change_length(target.object, target.key) and not shortened[id]
			return key.value == 1 or is_kept and key.value > 0 and key.value <= #made.items + 1
		end
		-- a[i], a[j] = a[j], a[i], and a[i] = a[i] + 1: nothing there would be an error
		local place, is_read = tree.text(source, target), false
		local function look(node)
			node = strip(node)
			if node.type == "Index" then
				is_read = is_read or tree.text(source, node) == place
			elseif node.type == "Binary" and node.op ~= "and" and node.op ~= "or" and node.op ~= "==" and node.op ~= "~=" then
				look(node.left)
				look(node.right)
			end
		end
		for _, one in ipairs(whole and whole.values or {}) do
			look(one)
		end
		if is_read then
			return true
		end
		local id = key.type == "Name" and declarations[key]
		local loop = id and in_steps[id]
		if not loop or not (loop.from <= target.from and target.to <= loop.to) then
			return false
		end
		-- Nothing makes it shorter meanwhile, or makes it another one.
		local is_same, is_reached, is_skipped = strip(target.object).type == "Name" or not c.has_call(loop), false, false
		each(loop.body, function(node)
			for _, other in ipairs(node.type == "Assign" and node.targets or {}) do
				local place = tree.text(source, other)
				is_same = is_same and place ~= text and text:sub(1, #place + 1) ~= place .. "."
					and not (strip(other).type == "Index" and strip(strip(other).key).type ~= "String" and c.gives_nil(node))
			end
			is_same = is_same and not (node.type == "Call" and c.called_name(node) == "table.remove")
		end)
		if not is_same or c.has_call(loop) and c.may_change_length(target.object, loop) then
			return false
		end
		local over = loop.type == "NumericFor" and strip(loop.limit) or strip(loop.values[1]).args[1]
		over = loop.type == "GenericFor" and over or over.type == "Unary" and over.op == "#" and over.operand
		if over and tree.text(source, strip(over)) == text then
			return true
		end
		-- From 1 on, in every round
		for _, node in ipairs(loop.body) do
			for _, other in ipairs(node.type == "Assign" and node.targets or {}) do
				is_reached = is_reached or not is_skipped and strip(other) == strip(target)
			end
			is_skipped = is_skipped or node.type == "Goto" or node.type == "Continue"
			each({ node }, function(one)
				is_skipped = is_skipped or one.type == "Goto" or one.type == "Continue"
			end)
		end
		return is_reached
	end
	-- Whether what is called in value can change how long a list is.
	function c.may_change_length(node, value)
		node = strip(node)
		local id = node.type == "Name" and declarations[node]
		local values = values_of[id]
		local is_safe = type(id) == "table" and values and not values.is_partial
		for _, one in ipairs(is_safe and values or {}) do
			is_safe = is_safe and strip(one).type == "Table"
		end
		for _, use in ipairs(is_safe and handed_on[id] or {}) do
			is_safe = is_safe and use.from > node.from
			for _, loop in ipairs(loops) do
				is_safe = is_safe and not (has(loop, use.from) and has(loop, node.from) and not has(loop, id.from))
			end
		end
		return not is_safe and c.has_call(value)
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
		return c.called_type(node)
	end

	-- { [Id] = true }
	local parameters = {}
	each(facts.chunk.body, function(node)
		for _, id in ipairs(node.type == "Function" and node.params or {}) do
			parameters[id] = locals[id].count == 0 or nil
		end
	end)
	-- Whether a function that is handed to the library surely gives no second value, which would make a list of it. For a
	-- parameter, takes_any sees to that where it's handed over.
	function c.gives_one(node)
		local list = c.proven(node)
		for _, one in ipairs(list or {}) do
			if one.kind == "function" and not c.is_demanded[one] and #one.results > 1 then
				return false
			end
		end
		return parameters[c.id_of(node) or false] or list ~= nil and not (list[1] and c.is_demanded[list[1]])
	end
	-- Whether the index-th argument is a function with several results, and what is called may not know that.
	function c.is_too_much(node, index)
		local func = c.function_at(node)
		local wanted = func and c.proven_type(func.params[index + (node.type == "MethodCall" and 1 or 0)] or { kind = "top" })
		local most = 1
		for _, one in ipairs(wanted or {}) do
			most = one.kind == "function" and not c.is_demanded[one] and math.max(most, #one.results) or most
		end
		if node.type == "Call" and c.is_only_called(c.id_of(node.callee)) then
			return false
		end
		for _, one in ipairs(c.proven(node.args[index]) or {}) do
			if one.kind == "function" and not c.is_demanded[one] and #one.results > most then
				return true
			end
		end
		return false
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
			local list = c.proven(left.object) or {}
			for _, one in ipairs(list) do
				local entry = one.kind == "table" and one.fields[strip(left.key).value]
				if not entry or entry.tag ~= right.value then
					return false
				end
			end
			return #list > 0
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
