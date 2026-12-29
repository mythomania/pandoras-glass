-- Where TypeScript is wrong about a value that a call has changed. It keeps what it knows of `r.next` or of a local from an
-- assignment or a test until it sees another assignment, and it doesn't see those that a called function makes:
--
--   r.next = nil fill(r) if r.next then use(r.next.name) end
--
-- Here it takes `r.next` for undefined, and `name` for a mistake. It knows nothing yet of the same thing by another name, so
-- that is what is read from there on: `const now = r;`. For a local it's `const read = () => found; const now = read();`, as
-- it goes on with what it knows in a function that is called where it is written.
--
-- stale(c) adds to c, the state of lower.lua:
--   renewed: { [statement] = other[] }: the names that are declared before a statement
--     other = { text: what it is for. node: a Name for what it stands for, is_value: of a local that changes, and not of an object; binding? }
--   other_of: { [Name] = other }: what is read instead
--
-- What TypeScript believes is followed through each function, statement by statement:
--   state = { beliefs = { [root] = { [path] = belief } }, others = { [Id] = other }, is_over }
--     root: an Id, or the other name that is read instead. path: "" for itself, ".next.name" for a field
--   belief = { kinds, literal?, origin, is_doubtful, is_tested }. kinds: as in known.lua. literal: the text that it is, if its type is
--     one of several texts. origin: the assignment or test that it is from. is_doubtful: something was called since.
--     is_tested: and then it was tested, which another name wouldn't know of
-- A state is never changed once another one can hold parts of it: beliefs are replaced, and tables copied.
local tree = require("annotated_lua.javascript.tree")
local shapes = require("annotated_lua.javascript.shapes")
local strip = tree.strip

local function copy(map)
	local result = {}
	for key, value in pairs(map) do
		result[key] = value
	end
	return result
end

local function copy_state(state)
	local beliefs = {}
	for root, paths in pairs(state.beliefs) do
		beliefs[root] = copy(paths)
	end
	return { beliefs = beliefs, others = copy(state.others), is_over = state.is_over }
end

-- What holds behind a place that is reached from both.
local function join(a, b)
	if a.is_over then
		return b
	elseif b.is_over then
		return a
	end
	local result = { beliefs = {}, others = {}, is_over = false }
	for root, paths in pairs(a.beliefs) do
		for path, one in pairs(paths) do
			local other = b.beliefs[root] and b.beliefs[root][path]
			if other then
				local kinds = copy(one.kinds)
				for kind in pairs(other.kinds) do
					kinds[kind] = true
				end
				result.beliefs[root] = result.beliefs[root] or {}
				result.beliefs[root][path] = { kinds = kinds, literal = one.literal == other.literal and one.literal or nil,
					origin = one.origin == other.origin and one.origin or {}, is_doubtful = one.is_doubtful or other.is_doubtful,
					is_tested = one.is_tested or other.is_tested }
			end
		end
	end
	for id, other in pairs(a.others) do
		result.others[id] = b.others[id] == other and other or nil
	end
	return result
end

local function is_falsy(kind)
	return kind == "nil" or kind == "false"
end

return function(c)
	local facts, locals = c.facts, c.facts.locals
	c.renewed, c.other_of = {}, {}
	-- What is wrong in the part that is looked at; nil while that part is made for good.
	local wrong
	-- Ends of the loops around it that a `break` goes to.
	local breaks
	-- Whether nothing is wrong from here to the end of the block, also in the blocks in it, but not in functions: found out by going through all of it once.
	-- What is made for good goes the same way, so looking again from each statement on would find nothing either.
	local is_clean = false
	-- Many statements are gone through often, and nothing here changes what is known of an expression.
	local kinds_by_node, shape_by_node = {}, {}
	local function kinds_of(node)
		local kinds = kinds_by_node[node]
		if not kinds then
			kinds = c.kinds_of(node)
			kinds_by_node[node] = kinds
		end
		return kinds
	end
	local function shape_of(node)
		local shape = shape_by_node[node]
		if shape == nil then
			shape = c.shape_of(node) or false
			shape_by_node[node] = shape
		end
		return shape
	end
	local block, expression

	-- Whether something else than the code around it can set it.
	local function can_change(id)
		return locals[id] ~= nil and locals[id].captured and locals[id].count > 0
	end

	-- The Id, what stands for it now, and the way from there; or nil.
	local function place(state, node)
		node = strip(node)
		if node.type == "Name" then
			local id = c.id_of(node)
			if id and id ~= c.plan.module and not facts.modules[id] and locals[id] then
				return id, state.others[id] or id, ""
			end
		elseif node.type == "Index" and strip(node.key).type == "String" and not c.library_name(node) then
			local id, root, path = place(state, node.object)
			local shape = id and shape_of(node.object)
			if shape and shape ~= "map" and shape ~= "set" and shape ~= "list" then
				return id, root, path .. "." .. strip(node.key).value
			end
		end
		return nil
	end

	local function believe(state, node, belief)
		local id, root, path = place(state, node)
		if id then
			state.beliefs[root] = state.beliefs[root] or {}
			state.beliefs[root][path] = belief
		end
	end

	-- Anything may be different now.
	local function doubt(state)
		for _, paths in pairs(state.beliefs) do
			for path, one in pairs(paths) do
				paths[path] = { kinds = one.kinds, literal = one.literal, origin = one.origin, is_doubtful = true }
			end
		end
		for id in pairs(state.others) do
			if can_change(id) then
				state.others[id] = nil
			end
		end
	end

	-- The text, if the type of that place is one of several texts.
	local function literal_of(type, value)
		value = value and strip(value)
		if not type or not value or value.type ~= "String" then
			return nil
		end
		for _, one in ipairs((shapes.members(type))) do
			if one.kind ~= "literal" and shapes.kinds(one).string then
				return nil
			end
		end
		return value.value
	end

	local function assign(state, target, value)
		local id, root, path = place(state, target)
		local key = target.type == "Index" and strip(target.key).type == "String" and "." .. strip(target.key).value
		if key then
			-- The same field of what may be the same object.
			for other, paths in pairs(state.beliefs) do
				for one, belief in pairs(paths) do
					if one:sub(-#key) == key and not (other == root and one == path) then
						paths[one] = { kinds = belief.kinds, literal = belief.literal, origin = belief.origin, is_doubtful = true }
					end
				end
			end
		end
		if not id then
			return
		end
		if path == "" then
			state.others[id] = nil
			root = id
		end
		local paths = state.beliefs[root] or {}
		for one in pairs(paths) do
			if one:sub(1, #path) == path and (path == "" or #one == #path or one:sub(#path + 1, #path + 1) == ".") then
				paths[one] = nil
			end
		end
		state.beliefs[root] = paths
		local kinds = value and kinds_of(value) or {}
		if value and next(kinds) and not kinds.any then
			local type = target.type == "Index" and c.place_of(target) or target.type ~= "Index" and facts.stated(id)
			paths[path] = { kinds = kinds, literal = literal_of(type or nil, value), origin = {}, is_doubtful = false }
		end
	end

	-- use: "value"; "part" where only its fields are used; "tested" where nothing depends on what TypeScript takes it for;
	--   or the literal that it is compared with
	local function read(state, node, use)
		local id, root, path = place(state, node)
		local belief = id and state.beliefs[root] and state.beliefs[root][path]
		if not belief or not belief.is_doubtful or use == "tested" then
			return
		end
		local is_wrong = false
		if type(use) == "table" then
			local kind = use.type == "True" and "true" or use.type == "False" and "false" or nil
			is_wrong = kind ~= nil and not belief.kinds[kind]
				or use.type == "String" and (belief.literal ~= nil and belief.literal ~= use.value or not belief.kinds.string)
				or use.type == "Number" and not belief.kinds.number
		else
			for kind in pairs(kinds_of(node)) do
				is_wrong = is_wrong or kind ~= "nil" and not belief.kinds[kind]
			end
		end
		if is_wrong and wrong then
			wrong[#wrong + 1] = { id = id, node = node, origin = belief.origin }
		elseif is_wrong then
			c.refuse(node, "stale", tree.text(facts.source, node))
		end
	end

	-- A name or a field: what is before the last point is only gone through.
	local function go_through(state, node, use)
		node = strip(node)
		if node.type == "Name" then
			local id = c.id_of(node)
			if not wrong and id and state.others[id] then
				c.other_of[node] = state.others[id]
			end
		else
			expression(state, node.object, "part")
			expression(state, node.key, "value")
		end
		read(state, node, use)
	end

	local function without(state, node, keep, literal)
		local id, root, path = place(state, node)
		if not id then
			return
		end
		local before = state.beliefs[root] and state.beliefs[root][path]
		local kinds = {}
		for kind in pairs(before and before.kinds or kinds_of(node)) do
			kinds[kind] = keep(kind) or nil
		end
		believe(state, node, { kinds = kinds, literal = literal or before and before.literal, origin = before and before.origin or {},
			is_doubtful = before ~= nil and before.is_doubtful, is_tested = before ~= nil and before.is_doubtful })
	end

	-- The states where it holds and where it doesn't.
	local function condition(state, node)
		node = strip(node)
		if node.type == "Unary" and node.op == "not" then
			local yes, no = condition(state, node.operand)
			return no, yes
		elseif node.type == "Binary" and (node.op == "and" or node.op == "or") then
			local yes, no = condition(state, node.left)
			if node.op == "and" then
				local more, less = condition(yes, node.right)
				return more, join(no, less)
			end
			local more, less = condition(no, node.right)
			return join(yes, more), less
		elseif node.type == "Binary" and (node.op == "==" or node.op == "~=") then
			local left, right = strip(node.left), strip(node.right)
			if left.type == "Nil" or left.type == "True" or left.type == "False" or left.type == "String" then
				left, right = right, left
			end
			local is_literal = right.type == "Nil" or right.type == "True" or right.type == "False" or right.type == "String"
			if is_literal and (left.type == "Name" or left.type == "Index") then
				go_through(state, left, right.type == "Nil" and "tested" or right)
				local same, other = copy_state(state), copy_state(state)
				local kind = right.type == "String" and "string" or right.type:lower()
				without(same, left, function(one) return one == kind end, literal_of(c.type_of(left), right))
				if kind ~= "string" then
					without(other, left, function(one) return one ~= kind end)
				end
				if node.op == "==" then
					return same, other
				end
				return other, same
			end
		elseif node.type == "Name" or node.type == "Index" then
			go_through(state, node, "tested")
			local yes, no = copy_state(state), copy_state(state)
			without(yes, node, function(kind) return not is_falsy(kind) end)
			without(no, node, function(kind) return is_falsy(kind) or kind == "any" end)
			return yes, no
		end
		if node.type == "Binary" then
			expression(state, node.left, "value")
			expression(state, node.right, "value")
		else
			expression(state, node, "value")
		end
		return copy_state(state), copy_state(state)
	end

	local function set(state, other)
		state.beliefs, state.others, state.is_over = other.beliefs, other.others, other.is_over
	end

	local function in_function(func)
		if not wrong then
			local outer, was_clean = breaks, is_clean
			breaks, is_clean = nil, false
			block({ beliefs = {}, others = {}, is_over = false }, func.body)
			breaks, is_clean = outer, was_clean
		end
	end

	-- Changes the state to that behind it.
	function expression(state, node, use)
		node = strip(node)
		if node.type == "Name" or node.type == "Index" then
			go_through(state, node, use)
		elseif node.type == "Function" then
			in_function(node)
		elseif node.type == "Binary" and (node.op == "and" or node.op == "or") then
			local yes, no = condition(state, node.left)
			local on, off = yes, no
			if node.op == "or" then
				on, off = no, yes
			end
			expression(on, node.right, use)
			set(state, join(on, off))
		elseif node.type == "Unary" and node.op == "not" or node.type == "Binary" and (node.op == "==" or node.op == "~=") then
			set(state, join(condition(state, node)))
		elseif node.type == "Call" or node.type == "MethodCall" then
			expression(state, node.callee or node.object, "part")
			for _, one in ipairs(node.args) do
				-- Anything narrower can be handed on.
				local arg = strip(one)
				expression(state, one, (arg.type == "Name" or arg.type == "Index") and "tested" or "value")
			end
			if c.has_call(node) then
				doubt(state)
			end
		else
			tree.each(node, function(one)
				if one == node then
					return true
				end
				if one.type == "Item" then
					return true
				end
				expression(state, one, "value")
				return false
			end)
		end
	end

	-- What holds where a loop begins, once it can have come back from the end. run(state): one round, gives the state behind
	local function head(state, run)
		local outer, now = wrong, state
		for _ = 1, 4 do
			wrong = {}
			local behind = run(copy_state(now))
			now = join(copy_state(state), join(now, behind))
		end
		wrong = outer
		return copy_state(now)
	end

	-- run(state): as for head. Gives the state behind the loop: at the test, or after a `break`
	local function loop(state, run, test)
		local outer = breaks
		breaks = {}
		local first = head(state, run)
		local no = copy_state(first)
		if test then
			local before = wrong
			wrong = {}
			no = select(2, condition(no, test))
			wrong = before
		end
		breaks = {}
		run(first)
		for _, one in ipairs(breaks) do
			no = join(no, one)
		end
		breaks = outer
		set(state, no)
	end

	local statement = {}
	function statement.Local(state, node)
		for _, value in ipairs(node.values) do
			expression(state, value, "value")
		end
		for index, id in ipairs(node.names) do
			local value = node.values[index]
			local kinds = value and kinds_of(value) or {}
			if can_change(id) and next(kinds) and not kinds.any then
				state.beliefs[id] = { [""] = { kinds = kinds, literal = literal_of(facts.stated(id), value), origin = {}, is_doubtful = false } }
			end
		end
	end
	function statement.LocalFunction(_, node)
		in_function(node.func)
	end
	statement.FunctionDecl = statement.LocalFunction
	function statement.Assign(state, node)
		for _, value in ipairs(node.values) do
			expression(state, value, "value")
		end
		for index, target in ipairs(node.targets) do
			if target.type == "Index" then
				expression(state, target.object, "part")
				expression(state, target.key, "value")
			end
			assign(state, target, node.values[index])
		end
	end
	function statement.CallStatement(state, node)
		expression(state, node.call, "value")
	end
	function statement.Do(state, node)
		block(state, node.body)
	end
	function statement.If(state, node)
		local behind
		for _, clause in ipairs(node.clauses) do
			local yes, no = condition(state, clause.test)
			block(yes, clause.body)
			behind = behind and join(behind, yes) or yes
			state = no
		end
		if node.orelse then
			block(state, node.orelse)
		end
		return join(behind, state)
	end
	function statement.While(state, node)
		loop(state, function(one)
			local yes = condition(one, node.test)
			block(yes, node.body)
			return yes
		end, node.test)
	end
	function statement.Repeat(state, node)
		local behind
		loop(state, function(one)
			block(one, node.body)
			local yes, no = condition(one, node.test)
			behind = yes
			return no
		end)
		set(state, join(behind, state))
	end
	function statement.NumericFor(state, node)
		for _, one in ipairs({ node.start, node.limit, node.step }) do
			expression(state, one, "value")
		end
		loop(state, function(one)
			block(one, node.body)
			return one
		end)
	end
	function statement.GenericFor(state, node)
		for _, one in ipairs(node.values) do
			expression(state, one, "value")
		end
		loop(state, function(one)
			block(one, node.body)
			return one
		end)
	end
	function statement.Return(state, node)
		for _, one in ipairs(node.values) do
			local value = strip(one)
			expression(state, one, (value.type == "Name" or value.type == "Index") and "tested" or "value")
		end
		state.is_over = true
	end
	function statement.Break(state)
		breaks[#breaks + 1] = copy_state(state)
		state.is_over = true
	end
	function statement.Continue(state)
		state.is_over = true
	end

	local function run(state, node)
		local make = statement[node.type]
		local behind = make and make(state, node)
		if behind then
			set(state, behind)
		end
	end

	-- What is wrong in the statements from that index on.
	local function find_wrong(state, statements, from)
		local outer, outer_breaks = wrong, breaks
		wrong, breaks = {}, breaks and {}
		local one = copy_state(state)
		for index = from, #statements do
			if not one.is_over then
				run(one, statements[index])
			end
		end
		local found = wrong
		wrong, breaks = outer, outer_breaks
		return found
	end

	-- Whether another name for it can be read from here on, so that nothing that is known since the call gets lost.
	local function can_renew(state, one)
		local has_origin = false
		for path, belief in pairs(state.beliefs[state.others[one.id] or one.id] or {}) do
			if path ~= "" or can_change(one.id) then
				if not belief.is_doubtful or belief.is_tested then
					return false
				end
			end
			has_origin = has_origin or belief.origin == one.origin
		end
		return has_origin
	end

	-- Declares other names before that statement, if they help in it or behind it. Returns whether nothing is wrong from there on.
	local function renew(state, statements, index)
		local node, tried = statements[index], {}
		local all, at = find_wrong(state, statements, index), 1
		while all[at] do
			local one = all[at]
			at = at + 1
			if not tried[one.id] and can_renew(state, one) then
				tried[one.id] = true
				local name = strip(one.node)
				while name.type == "Index" do
					name = strip(name.object)
				end
				local before = state.others[one.id]
				local other = { node = name, is_value = can_change(one.id), from = before,
					text = (tree.text(facts.source, one.node):gsub("^self%f[%W]", "this")) }
				state.others[one.id] = other
				local left, is_better = find_wrong(state, statements, index), true
				for _, still in ipairs(left) do
					is_better = is_better and still.node ~= one.node
				end
				if is_better then
					c.renewed[node] = c.renewed[node] or {}
					table.insert(c.renewed[node], other)
					all, at = left, 1
				else
					state.others[one.id] = before
				end
			end
		end
		return #all == 0
	end

	-- The other names that are declared in it are gone behind it.
	function block(state, statements)
		local before, was_clean = copy(state.others), is_clean
		for index, node in ipairs(statements) do
			if state.is_over then
				break
			end
			if not wrong and not is_clean then
				is_clean = renew(state, statements, index)
			end
			run(state, node)
		end
		is_clean = was_clean
		for id, other in pairs(state.others) do
			state.others[id] = before[id] == other and other or nil
		end
		for id, other in pairs(before) do
			if not can_change(id) and not (locals[id].count > 0) then
				state.others[id] = other
			end
		end
	end

	block({ beliefs = {}, others = {}, is_over = false }, facts.chunk.body)
end
