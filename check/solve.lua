-- Unknown types and what decides them: section 5 of docs/types.md, "The algorithm", without anything about Lua. What
-- a program says about its types comes from find.lua.
--
-- An unknown is the type at one place, without what can be missing: `nil` is the translation's business. Each has a
-- shape, which it shares with all that flows from or into it, and, if that is a record, a name of its own:
--   unknown = { shape, name?, ins, outs, uses, literals, narrowed, ops, place?, near?, label?, class?, silent?, is_nil? }
--     name: a Named or OneOf of core.lua, or `context.failed` after an error
--     ins, outs: unknowns that flow into it, and that it flows into; in_at, out_at: the nodes where they do, or false
--     uses: { [key] = "field" | "method" }; used_at: { [key] = node }, the first of each
--     key_of, value_of: the node of the Map whose keys or values it is
--     said_by: what said its name, "ins", "outs", "beside" or "uses", if that is known: see solver.said_by
--     narrowed: { unknown, keep }[]: what tests left of it. silent: an error elsewhere is why nothing is known
--     origin: what another file gave, of which this is a copy
--     label: what it is called in messages. class: the name of the class, if it is a field of one. near: where to look
--     if there is no place. is_nil: it is always `nil`. is_written: its name is part of a written type
--   shape = { kind?, level, ... }. kind: "Number", "String", "Boolean", "Record", "Map" with `key` and `value`,
--     "Function" with `params`, `results`, `param_slots`, `result_slots`, `nparams?`, `nresults?`, "Parameter" with
--     `parameter`, or "Failed" for what has no type after an error. is_table: a record or a Map, which isn't decided.
--     level: how many groups of definitions are around it
--     why: the node that said its kind. is_used: that was where it goes to, and not what goes into it
--     any_number: after an error, it isn't known how many results it has
--     counted_by: the function in the program that said `nparams`
--     is_defined: a function that is called by its name is among those of this shape
--     widest: the node that gave it as many parameters as it has. Both, and `place`, are for messages: see solver.node_of
--   slot = { optional, fixed, owner, why? }: whether a parameter or a result may be missing. The translation finds that
--     out, and why. owner: the solver of its file
-- Of two that are found to be the same, one gets `same`, which leads to the other.
-- What is undecided waits for other undecided things, and each round decides what waits for nothing else. What says so
-- is a source: an unknown, an operation, or a function in the program. It keeps in `watched` of all it looks at that it
-- does, and whoever changes something calls touch(). So a round only looks at the sources that a change concerns.
--
-- Each file has a solver of its own, and what it finds doesn't change once it is done. It gives others a copy of what
-- they can use, solver.give, and each of them makes its own of that, solver.import, so whatever happens there stays
-- there. Slots are shared, but only the solver of their file changes them.
--
-- solver.place: the node whose code is gone through, where messages go if there is no better place.
--
-- Operations wait until what they are done to is known. An error in the program isn't noticed here: what doesn't go
-- together is left alone, as the translation says what is wrong.
local core = require("core")
local groups = require("groups")

local ipairs, pairs, type = ipairs, pairs, type

-- How many constructors one type may consist of, and how many may be in each other. A few generic functions that call
-- each other can make a type that no computer could go through.
local LARGEST, DEEPEST = 10000, 200

-- context: conflict(from, to), one goes where something of another kind is; too_large(unknown), its type is;
--   failed, the type for what has none after an error; converts(a, b), whether a type goes where the other is wanted;
--   part(named, key) -> unknown, how, or nothing;
--   in_scope() -> types, those of the file; class_fields(key) -> unknowns; string_method(op), a call of a method of a
--   String; report(node, message, more?): see translate.lua; code(node): what an expression is called; own_file: the
--   file; file_of(node): the file of a node that is a reason in another one
return function(context)
	local solver = {}
	local FAILED = context.failed
	-- The type for what nothing is known about, where any will do.
	solver.any, solver.any_text = { kind = "Boolean", is_any = true }, { kind = "String", is_any = true }
	solver.level = 0

	-- [node]: whether it is kept as a reason
	local reasons = {}
	function solver.keep_reason(node)
		if node then
			reasons[node] = true
		end
		return node
	end

	-- The file of a node that is kept as a reason, here or in what this file uses.
	function solver.file_of(node)
		return reasons[node] and context.own_file or context.file_of(node)
	end

	-- The node whose code is gone through, to be kept as a reason.
	local function this_place()
		return solver.keep_reason(solver.place)
	end

	-- later: operations on a type that isn't known in full yet. functions: the shapes made for this file
	-- pending, places: all operations that had to wait, and all unknowns
	local queue, pending, places, later, functions = {}, {}, {}, {}, {}
	-- counted: shapes with bodies. stale: sources to look at again
	local counted, stale = {}, {}

	-- Has to be called for whatever changes in an unknown, a shape or an operation that a source looks at: `same`, `name`,
	-- `is_nil`, `ins`, `outs`, `uses`, `literals`, `narrowed`; `kind`, `is_table`, `has_uses`, `nresults`, `bodies` and
	-- the parts of a shape; `done`; `silent` of an unknown and of a shape.
	local function touch(item)
		local watched = item.watched
		if watched then
			item.watched = nil
			for source in pairs(watched) do
				if not source.is_stale then
					source.is_stale, stale[#stale + 1] = true, source
				end
			end
		end
	end

	local function root(one)
		local found = one
		while found.same do
			found = found.same
		end
		while one.same and one.same ~= found do
			one, one.same = one.same, found
		end
		return found
	end
	solver.root = root

	local function append(list, items)
		for _, item in ipairs(items) do
			list[#list + 1] = item
		end
		return list
	end

	local function wake(ops)
		for _, op in ipairs(ops) do
			if not op.done and not op.queued then
				op.queued = true
				queue[#queue + 1] = op
			end
		end
	end

	local function copy(uses)
		local made = {}
		for key, how in pairs(uses) do
			made[key] = how
		end
		return made
	end

	local source  -- the one that is looking
	local function see(item)
		item.watched = item.watched or {}
		item.watched[source] = true
		return item
	end

	-- Unknowns and shapes -----------------------------------------------------------------------------------------

	-- In the order in which they are made, which is that of the code.
	local made_so_far = 0
	local function new_id()
		made_so_far = made_so_far + 1
		return made_so_far
	end
	local function by_id(a, b)
		return a.id < b.id
	end

	local function new_shape(kind)
		return { id = new_id(), kind = kind, level = solver.level, waiting = {}, members = {} }
	end

	function solver.new(place, label, shape)
		local made = { id = new_id(), shape = shape or new_shape(), ins = {}, outs = {}, in_at = {}, out_at = {}, ops = {},
			place = place, near = solver.place, label = label }
		local members = root(made.shape).members
		if members then
			members[#members + 1] = made
		end
		places[#places + 1] = made
		return made
	end
	local new = solver.new

	local function shape_of(one)
		return root(root(one).shape)
	end
	solver.shape = shape_of

	local function set_kind(shape, kind)
		touch(shape)
		shape.kind, shape.members = kind, nil
		wake(shape.waiting)
		shape.waiting = {}
	end

	local function parts_of(shape)
		if shape.kind == "Map" then
			return { shape.key, shape.value }
		elseif shape.kind == "Function" then
			return append(append({}, shape.params), shape.results)
		end
		return {}
	end

	-- Calls visit(unknown) for one and all that its type is made of. visit sees each before its parts are looked at.
	local function each_part(one, visit)
		local seen, waiting = {}, { one }
		while #waiting > 0 do
			local next_one = root(table.remove(waiting))
			visit(next_one)
			local shape = shape_of(next_one)
			if not seen[shape] then
				seen[shape] = true
				append(waiting, parts_of(shape))
			end
		end
	end

	-- What occurs outside of a group of definitions can't become a type parameter of it.
	function solver.lower(one, level)
		each_part(one, function(part)
			local shape = shape_of(part)
			shape.level = math.min(shape.level, level)
		end)
	end

	local function new_slot(optional, fixed)
		return { optional = optional or false, fixed = fixed or false, owner = solver }
	end

	local function param(shape, index)
		if index > #shape.params then
			touch(shape)
			shape.widest = this_place()
		end
		for place = #shape.params + 1, index do
			shape.params[place], shape.param_slots[place] = new(), new_slot()
			shape.params[place].is_param = true
			shape_of(shape.params[place]).level, shape_of(shape.params[place]).silent = shape.level, shape.silent
		end
		return shape.params[index]
	end
	local function result(shape, index)
		if index > #shape.results then
			touch(shape)
		end
		for place = #shape.results + 1, index do
			shape.results[place], shape.result_slots[place] = new(), new_slot()
			shape_of(shape.results[place]).level, shape_of(shape.results[place]).silent = shape.level, shape.silent
		end
		return shape.results[index]
	end
	solver.param, solver.result = param, result

	-- Whether a slot is one of this file. Those of others don't change.
	local function is_own(slot)
		return rawget(slot, "owner") == solver
	end

	local function join_slots(a, b)
		a, b = root(a), root(b)
		-- What another file gives doesn't change by how it is used, nor by being used in one place with what a third gives.
		if a == b or not is_own(a) and not is_own(b) then
			return
		elseif not is_own(b) or is_own(a) and b.fixed and not a.fixed then
			a, b = b, a
		end
		if not a.fixed and is_own(a) then
			a.optional, a.why = a.optional or b.optional, a.why or b.why
		end
		b.same = a
	end

	-- Sets a slot by what is written.
	function solver.fix(slot, optional)
		slot = root(slot)
		slot.optional, slot.fixed = optional, true
	end

	-- The same for what a library function wants, unless something is written.
	function solver.suggest(slot, optional)
		if not root(slot).fixed then
			solver.fix(slot, optional)
		end
	end

	local equal

	-- Gives two shapes that are the same what either knows: something goes from a to b, if it isn't said both ways.
	-- Returns false if they can't be the same.
	local function join_shapes(a, b)
		a, b = root(a), root(b)
		if a == b then
			return
		elseif a.kind and b.kind then
			if a.kind ~= b.kind then
				return false
			elseif a.kind ~= "Map" and a.kind ~= "Function" or a.is_exported and b.is_exported then
				return
			elseif not a.is_exported and (b.is_exported or b.is_written and not a.is_written) then
				-- What it consists of doesn't change by how it is used, nor by an error there.
				a, b = b, a
			end
		elseif a.kind or b.kind then
			local known, open = a.kind and a or b, a.kind and b or a
			if open.is_table and known.kind ~= "Map" and known.kind ~= "Record" then
				return false
			elseif known.kind ~= "Map" and known.kind ~= "Function" and known.kind ~= "Parameter" then
				set_kind(open, known.kind)
				open.why, open.is_used = this_place(), open == a
				open.is_written, open.silent = open.is_written or known.is_written, open.silent or known.silent
				return
			end
			if not known.why and not known.is_written then
				known.why, known.is_used = this_place(), open == a
			end
			a, b = known, open
		elseif #a.members < #b.members then
			a, b = b, a
		end
		local level = math.min(a.level, b.level)
		for _, side in ipairs({ a, b }) do
			if side.level > level then
				side.level = level
				for _, part in ipairs(parts_of(side)) do
					solver.lower(part, level)
				end
			end
		end
		touch(a)
		touch(b)
		b.same = a
		-- If one of them is known, an error is no reason any more why the other isn't.
		local is_open = not a.kind or a.kind == "Function" and not a.bodies and not a.nresults
		a.silent, a.has_uses = a.silent or is_open and b.silent,
			a.has_uses or b.has_uses
		if not a.kind then
			append(a.members, b.members)
			append(a.waiting, b.waiting)
			if b.is_table and not a.is_table or a.is_table and not b.is_table then
				a.is_table = true
				wake(a.waiting)
			end
		elseif not b.kind then
			wake(b.waiting)
		elseif a.kind == "Map" then
			append(a.waiting, b.waiting)
			equal(a.key, b.key)
			equal(a.value, b.value)
		else
			append(a.waiting, b.waiting)
			a.want = math.max(a.want or 0, b.want or 0)
			-- If they differ, the others can take one more that they don't use.
			a.is_defined = a.is_defined or b.is_defined
			if not a.nparams or b.counted_by and a.counted_by and not a.is_exported and b.nparams > a.nparams then
				a.nparams, a.counted_by = b.nparams, b.counted_by
			end
			-- A function in a place with a written type has as many results as that says.
			if b.is_written and not a.is_written or not a.nresults then
				a.nresults, a.is_written = b.nresults, b.is_written
			end
			a.bodies = append(a.bodies or {}, b.bodies or {})
			a.place = a.place or b.place
			wake(a.waiting)
			if #b.params > #a.params then
				a.widest = b.widest
			end
			for index = 1, math.max(#a.params, #b.params) do
				if b.params[index] then
					param(a, index)
					join_slots(a.param_slots[index], b.param_slots[index])
					equal(a.params[index], b.params[index])
				end
			end
			for index = 1, math.max(#a.results, #b.results) do
				if b.results[index] then
					result(a, index)
					join_slots(a.result_slots[index], b.result_slots[index])
					equal(a.results[index], b.results[index])
				end
			end
		end
	end

	-- Two values are of one kind, which says nothing about the names of records.
	function solver.same_shape(a, b)
		if not root(a).is_nil and not root(b).is_nil then
			join_shapes(root(a).shape, root(b).shape)
		end
	end

	local function set_name(one, name)
		one = root(one)
		touch(one)
		one.name = name
		local shape = shape_of(one)
		if not shape.kind then
			set_kind(shape, "Record")
		end
		wake(one.ops)
		one.ops = {}
	end
	solver.set_name = set_name

	local function add_use(one, key, how, place)
		if not one.uses then
			touch(one)
			one.uses, one.used_at = {}, {}
		end
		if not one.uses[key] then
			one.uses[key], one.used_at[key] = how, place
		end
		local shape = shape_of(one)
		if not shape.has_uses then
			touch(shape)
			shape.has_uses = true
		end
	end

	function equal(a, b)
		a, b = root(a), root(b)
		if a == b then
			return
		end
		join_shapes(a.shape, b.shape)
		local kind = shape_of(a).kind
		if kind ~= shape_of(b).kind or kind == "Number" or kind == "String" or kind == "Boolean" then
			-- These have no parts, and the unknowns of find.lua for them are shared by all files: no place or error may
			-- become theirs.
			return
		elseif (kind == "Map" or kind == "Function") and shape_of(a) ~= shape_of(b) then
			-- Both are what other files give.
			return
		end
		local is_known, b_is_known = a.name and a.name ~= FAILED, b.name and b.name ~= FAILED
		-- After an error, one that is no record is known anyhow if the other is. Of two names, the written one stays: it is
		-- that of a field of a type for all who use it.
		if b_is_known and (not is_known or b.is_written and not a.is_written)
			or a.name == FAILED and not b.name and kind ~= nil and kind ~= "Record"
			or b.name and not a.name and (kind == nil or kind == "Record") then
			a, b = b, a
		end
		touch(a)
		touch(b)
		b.same = a
		append(a.ins, b.ins)
		append(a.outs, b.outs)
		append(a.in_at, b.in_at)
		append(a.out_at, b.out_at)
		for key, how in pairs(b.uses or {}) do
			add_use(a, key, how, b.used_at[key])
		end
		a.said_by, a.origin = a.said_by or b.said_by, a.origin or b.origin
		a.literals = a.literals and b.literals and append(a.literals, b.literals) or a.literals or b.literals
		a.narrowed = a.narrowed and b.narrowed and append(a.narrowed, b.narrowed) or a.narrowed or b.narrowed
		if not a.label then
			a.label, a.class = b.label, b.class
		end
		a.key_of, a.value_of = a.key_of or b.key_of, a.value_of or b.value_of
		a.place, a.silent = a.place or b.place, a.silent or b.silent and (kind == nil or kind == "Record")
		a.is_param, a.near = a.is_param or b.is_param, a.near or b.near
		a.is_nil = a.is_nil and b.is_nil
		append(a.ops, b.ops)
		if a.name then
			wake(a.ops)
			a.ops = {}
		end
	end
	solver.equal = equal

	-- A value goes from one place to another.
	function solver.flow(from, to)
		from, to = root(from), root(to)
		if from == to or from.is_nil then
			return
		end
		if join_shapes(from.shape, to.shape) == false then
			context.conflict(from, to)
			return
		end
		local kind = shape_of(from).kind
		if (kind == nil or kind == "Record") and not (from.name and to.name) then
			touch(from)
			touch(to)
			from.outs[#from.outs + 1], to.ins[#to.ins + 1] = to, from
			local place = this_place() or false
			from.out_at[#from.outs], to.in_at[#to.ins] = place, place
		end
	end
	local flow = solver.flow

	-- What `nil` is by itself. It says nothing about where it goes, and nothing has to be known about it.
	function solver.nothing(place)
		local made = new(place)
		made.is_nil = true
		return made
	end

	-- Known types -------------------------------------------------------------------------------------------------

	function solver.number()
		return new(nil, nil, new_shape("Number"))
	end
	function solver.string()
		return new(nil, nil, new_shape("String"))
	end
	function solver.boolean()
		return new(nil, nil, new_shape("Boolean"))
	end
	function solver.map(key, value)
		local shape = new_shape("Map")
		shape.key, shape.value = key or new(), value or new()
		return new(nil, nil, shape)
	end
	function solver.func(place)
		local shape = new_shape("Function")
		shape.params, shape.results, shape.param_slots, shape.result_slots = {}, {}, {}, {}
		shape.place = place
		functions[#functions + 1] = shape
		return new(place, nil, shape)
	end

	-- An unknown for a type of core.lua. given?: { [Parameter] = unknown }
	function solver.of(known, given)
		if known.kind == "Optional" then
			return solver.of(known.of, given)
		elseif known.kind == "Number" or known.kind == "String" or known.kind == "Boolean" then
			local shape = new_shape(known.kind)
			shape.is_written = true
			return new(nil, nil, shape)
		elseif known.kind == "Map" then
			local made = solver.map(solver.of(known.key, given), solver.of(known.value, given))
			shape_of(made).is_written = true
			return made
		elseif known.kind == "Named" or known.kind == "OneOf" then
			local made = new(nil, nil, new_shape("Record"))
			made.name, made.is_written, shape_of(made).is_written = known, true, true
			return made
		elseif known.kind == "Parameter" then
			return given and given[known] or new()
		elseif known.kind == "Function" then
			local made = solver.func()
			local shape = shape_of(made)
			for index, inner in ipairs(known.params) do
				shape.params[index], shape.param_slots[index] = solver.of(inner, given), new_slot(inner.kind == "Optional", true)
			end
			for index, inner in ipairs(known.results) do
				shape.results[index], shape.result_slots[index] = solver.of(inner, given), new_slot(inner.kind == "Optional", true)
			end
			shape.nparams, shape.nresults, shape.is_written = #known.params, #known.results, true
			return made
		end
		return new()
	end

	local SHAPE_FIELDS = { "kind", "silent", "is_written", "is_exported", "parameter", "is_any", "is_table", "nparams",
		"nresults", "is_defined", "any_number", "endless", "want" }
	local FIELDS = { "label", "name", "class", "silent", "is_nil", "is_written", "is_constant", "is_param" }

	local function copy_fields(from, to, names)
		for _, name in ipairs(names) do
			to[name] = from[name]
		end
		return to
	end

	-- A copy of an unknown, or the same if there is one already. copies: { [unknown or shape] = its copy }
	-- new_copy(one, shape?), new_copy_of_shape(shape): make one, without the parts
	local function copy_one(one, copies, new_copy, new_copy_of_shape)
		one = root(one)
		if copies[one] then
			return copies[one]
		end
		local theirs = shape_of(one)
		local shape = copies[theirs]
		local is_new = not shape
		if is_new then
			shape = copy_fields(theirs, new_copy_of_shape(theirs), SHAPE_FIELDS)
			copies[theirs] = shape
		end
		local made = copy_fields(one, new_copy(one, shape), FIELDS)
		copies[one] = made
		local function copy_part(part)
			return copy_one(part, copies, new_copy, new_copy_of_shape)
		end
		if is_new and theirs.kind == "Map" then
			shape.key, shape.value = copy_part(theirs.key), copy_part(theirs.value)
		elseif is_new and theirs.kind == "Function" then
			shape.params, shape.results = {}, {}
			shape.param_slots, shape.result_slots = append({}, theirs.param_slots), append({}, theirs.result_slots)
			for _, list in ipairs({ "params", "results" }) do
				for index, part in ipairs(theirs[list]) do
					shape[list][index] = copy_part(part)
				end
			end
		end
		return made
	end

	-- What other files get of an unknown of this one: all that it is, without what it is made of. The rest is only for
	-- messages. original: the unknown.
	local given = {}
	function solver.give(one)
		return copy_one(one, given, function(original, shape)
			return { shape = shape, original = original, said_by = original.said_by }
		end, function(shape)
			return { counted_by = shape.counted_by, widest = shape.widest, place = shape.place,
				is_counted = shape.counted_by ~= nil, is_widened = shape.widest ~= nil, has_place = shape.place ~= nil }
		end)
	end

	-- A node that belongs to another file, which nobody has asked for yet. behind: what the file gave
	local function hidden_node(behind, field)
		return { behind = behind, field = field }
	end

	-- The node that `counted_by`, `widest` or `place` of a shape is.
	function solver.node_of(kept)
		return kept and kept.behind and kept.behind[kept.field] or kept
	end

	-- An unknown that another file gave, for use in this one.
	local imported = {}
	function solver.import(one)
		return copy_one(one, imported, function(theirs, shape)
			local made = new(nil, nil, shape)
			made.origin, made.said_by = theirs, theirs
			return made
		end, function(theirs)
			return { id = new_id(), level = 0, waiting = {}, members = not theirs.kind and {} or nil,
				counted_by = theirs.is_counted and hidden_node(theirs, "counted_by") or nil,
				widest = theirs.is_widened and hidden_node(theirs, "widest") or nil,
				place = theirs.has_place and hidden_node(theirs, "place") or nil }
		end)
	end

	-- What said the name of an unknown. That of an imported one is asked for when it is needed.
	function solver.said_by(one)
		local by = root(one).said_by
		return type(by) == "table" and by.said_by or type(by) ~= "table" and by or nil
	end

	-- Makes something a Map or a Function, if it can be one. Returns its shape, or nothing.
	-- place?: the node of it
	function solver.as_map(one, place)
		local shape = shape_of(one)
		if not shape.kind then
			local made = shape_of(solver.map())
			made.key.key_of, made.value.value_of = place, place
			join_shapes(shape, made)
		end
		shape = shape_of(one)
		return shape.kind == "Map" and shape or nil
	end
	function solver.as_function(one, place)
		local shape = shape_of(one)
		if not shape.kind and not shape.is_table then
			join_shapes(shape, shape_of(solver.func(place)))
		end
		shape = shape_of(one)
		return shape.kind == "Function" and shape or nil
	end

	-- Operations --------------------------------------------------------------------------------------------------

	-- op = { run, owner? or func?, gives? or takes?, targets?, soft? }. run(op): whether it is done. owner: the unknown it
	-- is done to; func: the shape whose number of results it needs. gives, takes, targets(): unknowns that it will tell
	-- something about. targets also returns the shape that they are parts of, if that can still get more.
	-- soft: it doesn't keep its owner from becoming a type parameter
	local function attempt(op)
		op.queued = false
		local outer = solver.place
		op.place = op.place or outer
		solver.place = op.place
		local done = op.done or op.run(op)
		solver.place = outer
		if done == "later" then
			later[#later + 1] = op
			return
		elseif done then
			touch(op)
			op.done = true
			return
		end
		local shape = op.func and root(op.func) or shape_of(op.owner)
		shape.waiting[#shape.waiting + 1] = op
		if op.owner then
			local owner = root(op.owner)
			owner.ops[#owner.ops + 1] = op
		end
	end

	local function add(op)
		attempt(op)
		if not op.done then
			pending[#pending + 1] = op
		end
	end
	solver.add = add

	local function run_queue()
		local first = 1
		while queue[first] do
			attempt(queue[first])
			first = first + 1
		end
		queue = {}
	end

	local function make_table(one)
		local shape = shape_of(one)
		if not shape.kind and not shape.is_table then
			touch(shape)
			shape.is_table = true
			local waiting = shape.waiting
			shape.waiting = {}
			wake(waiting)
			append(shape.waiting, waiting)
		end
	end

	-- What a OneOf has under a key, if all its cases have the same.
	local function part_of(name, key)
		if name.kind == "Named" then
			return context.part(name, key)
		end
		local first, how
		for _, case in ipairs(name.cases) do
			local found, found_how = context.part(case, key)
			if not found or found_how == "method" then
				return nil
			end
			first, how = first or found, how or found_how
		end
		return first, how
	end

	-- What an error is the reason for. Not beyond what is written: that is shared with code that has no error.
	local function silence(list)
		for _, one in ipairs(list) do
			each_part(one, function(part)
				local shape = shape_of(part)
				if not shape.is_written and not part.is_constant then
					touch(part)
					touch(shape)
					part.silent = true
					shape.silent = shape.silent or shape.kind == nil or shape.kind == "Function" and not shape.bodies
				end
			end)
		end
	end
	solver.silence = silence

	local function is_silent(one)
		return one.silent or shape_of(one).silent
	end

	-- Shared by reading and writing `owner.key`: finds its place when the owner is known. found(unknown, how)
	local function at_key(owner, key, how, other, found)
		owner = root(owner)
		local shape = shape_of(owner)
		if owner.name == FAILED or owner.is_nil or is_silent(owner) and not owner.name then
			if owner.is_nil and not shape_of(other).kind then
				-- This never runs, which is no error, so what else this goes to still has to get a type.
				touch(root(other))
				root(other).is_nil = true
				local waiting = shape_of(other).waiting
				shape_of(other).waiting = {}
				wake(waiting)
			else
				silence({ other })
			end
			return true
		elseif owner.name then
			local part, part_how = part_of(owner.name, key)
			if part_how == "later" then
				return "later"
			elseif part then
				found(part, part_how)
			else
				silence({ other })
			end
			return true
		elseif shape.kind == "Map" then
			equal(shape.key, type(key) == "number" and solver.number() or solver.string())
			found(shape.value, "value")
			return true
		elseif shape.kind and shape.kind ~= "Record" then
			silence({ other })
			return true
		end
		add_use(owner, key, how, this_place())
		if how == "field" then
			make_table(owner)
		end
		return false
	end

	function solver.read(owner, key, to)
		add({ owner = owner, gives = { to }, key = key, run = function(op)
			-- What is read is the part itself, not a place that it goes to.
			return at_key(op.owner, key, "field", to, function(part)
				equal(part, to)
			end)
		end })
	end

	function solver.write(owner, key, from)
		add({ owner = owner, takes = { from }, key = key, run = function(op)
			return at_key(op.owner, key, "field", from, function(part)
				flow(from, part)
			end)
		end })
	end

	-- whole: a function; inner: the same, already given its first argument. Both are shapes, with all their parameters.
	-- node?: the call
	function solver.partial(whole, inner, node)
		for index = 2, math.max(#whole.params, #inner.params + 1) do
			equal(param(whole, index), param(inner, index - 1))
			join_slots(whole.param_slots[index], inner.param_slots[index - 1])
		end
		-- The inner one gives what a call of the whole one does.
		solver.count(inner, { returns = { { count = 0, func = whole } }, closed = true })
		solver.spread(whole, function(index, one)
			local now_whole, now_inner = root(whole), root(inner)
			equal(one, result(now_inner, index))
			join_slots(now_whole.result_slots[index], now_inner.result_slots[index])
		end, function()
			return root(inner).results, root(inner)
		end, node)
	end

	-- `owner:key(...)`. callee: a function without the instance, whose shape the method gets. It has all its parameters
	function solver.method(owner, key, callee, node)
		add({ owner = owner, gives = { callee }, node = node, key = key, run = function(op)
			if shape_of(op.owner).kind == "String" then
				context.string_method(op, callee)
				return true
			end
			return at_key(op.owner, key, "method", callee, function(part, how)
				if how == "method" then
					equal(callee, part)
					return
				end
				local whole, inner = solver.as_function(part), shape_of(callee)
				if whole then
					whole.want = math.max(whole.want or 0, inner.want or 0)
					flow(op.owner, param(whole, 1))
					solver.partial(whole, inner, op.node)
				end
			end)
		end })
	end

	-- `one` stands for the function `owner.key`: it gets that function before its arguments. A method gets the instance
	-- first, whose type is self_type(name).
	function solver.replace(owner, key, one, node, self_type)
		add({ owner = owner, takes = { one }, node = node, key = key, run = function(op)
			return at_key(op.owner, key, "field", one, function(part, how)
				local whole, inner = solver.as_function(one), solver.as_function(part)
				if how == "tag" or not whole or not inner then
					return
				end
				local call, before = part, 1
				local function join(at, other, place)
					local shape, from = root(at), root(inner)
					equal(param(shape, place), from.params[other])
					join_slots(shape.param_slots[place], from.param_slots[other])
				end
				local count = inner.nparams or #inner.params
				if how == "method" then
					call, before = solver.func(node), 2
					local self = solver.of(self_type(root(op.owner).name))
					equal(param(shape_of(call), 1), self)
					equal(param(whole, 2), self)
					for index = 1, count do
						join(shape_of(call), index, index + 1)
					end
					root(shape_of(call)).nparams = count + 1
				end
				equal(param(root(whole), 1), call)
				for index = 1, count do
					join(whole, index, index + before)
				end
				solver.spread(inner, function(index, given)
					for _, shape in ipairs({ root(whole), root(shape_of(call)) }) do
						if shape ~= root(inner) then
							equal(result(shape, index), given)
							join_slots(shape.result_slots[index], root(inner).result_slots[index])
						end
					end
				end, nil, node)
				add({ func = inner, run = function()
					local results = root(inner).nresults
					if results then
						solver.write_count(whole, results)
						if how == "method" then
							solver.set_count(shape_of(call), results)
						end
					end
					return results ~= nil
				end })
			end)
		end })
	end

	-- What a test left of `from`. keep(case, one_of): whether that case is left
	function solver.narrow(from, to, keep)
		join_shapes(root(from).shape, root(to).shape)
		from = root(from)
		touch(from)
		from.narrowed = from.narrowed or {}
		from.narrowed[#from.narrowed + 1] = { to, keep }
		add({ owner = from, gives = { to }, run = function(op)
			local name = root(op.owner).name
			if not name then
				local kind = shape_of(op.owner).kind
				return kind ~= nil and kind ~= "Record"
			end
			if not root(to).name then
				set_name(to, solver.keep_cases(name, keep) or FAILED)
			end
			return true
		end })
	end

	function solver.keep_cases(name, keep)
		if name.kind ~= "OneOf" then
			return name
		end
		local left = {}
		for _, case in ipairs(name.cases) do
			if keep(case, name) then
				left[#left + 1] = case
			end
		end
		return #left == #name.cases and name or #left == 1 and left[1] or #left > 1 and core.one_of(left) or nil
	end

	-- `#owner`: of a String, or of a table, which it makes a Map.
	function solver.length(owner)
		add({ owner = owner, chooses = true, run = function(op)
			local shape = shape_of(op.owner)
			if not shape.kind and shape.is_table then
				shape = solver.as_map(op.owner)
			end
			if shape.kind == "Map" then
				equal(shape.key, solver.number())
			end
			return shape.kind ~= nil
		end })
	end

	-- An operator that is one for each of several types. Without anything that decides, it is a String.
	function solver.choose(owner)
		add({ owner = owner, chooses = true, run = function(op)
			return shape_of(op.owner).kind ~= nil
		end })
	end

	-- What `from and x` gives when `from` is false: only a Boolean or a type parameter can be.
	function solver.falsy(from, to)
		add({ owner = from, soft = true, to = to, run = function(op)
			local kind = shape_of(op.owner).kind
			if kind == "Boolean" or kind == "Parameter" then
				flow(op.owner, to)
			end
			return kind ~= nil
		end })
	end

	-- items: { key?, value, node, tag? }[], constant keys only. tag: the value, if it is a string literal
	function solver.literal(one, items, node)
		one = root(one)
		touch(one)
		one.literals = one.literals or {}
		one.literals[#one.literals + 1] = items
		make_table(one)
		local takes = {}
		for index, item in ipairs(items) do
			takes[index] = item.value
		end
		add({ owner = one, takes = takes, literal = items, node = node, run = function(op)
			local owner = root(op.owner)
			local shape = shape_of(owner)
			if owner.name then
				if owner.name == FAILED then
					silence(takes)
					return true
				end
				for _, item in ipairs(items) do
					local part, how = part_of(owner.name, item.key)
					if part and how ~= "tag" then
						flow(item.value, part)
					end
				end
				return true
			elseif shape.kind == "Map" then
				for _, item in ipairs(items) do
					equal(shape.key, type(item.key) == "number" and solver.number() or solver.string())
					flow(item.value, shape.value)
				end
				return true
			end
			return shape.kind ~= nil and shape.kind ~= "Record"
		end })
	end

	-- Numbers of results ------------------------------------------------------------------------------------------

	function solver.set_count(shape, count)
		shape = root(shape)
		if not shape.nresults then
			touch(shape)
			shape.nresults = count
			local waiting = shape.waiting
			shape.waiting = {}
			wake(waiting)
		end
	end

	-- The same for a number that is written.
	function solver.write_count(shape, count)
		solver.set_count(shape, count)
		shape = root(shape)
		touch(shape)
		shape.nresults, shape.is_written = count, true
	end

	-- The least number that the `return`s seen so far give, and whether it is final. count_of(shape) -> number or nil
	local function count_returns(shape, count_of)
		local count, final = 0, true
		for _, body in ipairs(shape.bodies or {}) do
			final = final and body.closed
			for _, one in ipairs(body.returns) do
				local tail = one.func and count_of(root(one.func))
				shape.any_number = shape.any_number or one.func and root(one.func).any_number
				final = final and (not one.func or tail ~= nil)
				count = math.max(count, one.count + (tail or 0))
			end
		end
		return count, final and shape.bodies ~= nil and #shape.bodies > 0
	end

	local function known_count(shape)
		return shape.nresults
	end

	-- body: { returns = { count, func?, node }[], closed }, of a function in the program. waits: a type that is written
	-- elsewhere can still say how many there are
	function solver.count(shape, body, waits)
		shape = root(shape)
		touch(shape)
		shape.bodies = append(shape.bodies or {}, { body })
		counted[#counted + 1] = shape
		local function try()
			local whole = root(shape)
			local count, final = count_returns(whole, known_count)
			if final then
				solver.set_count(whole, count)
			end
			return whole.nresults ~= nil
		end
		if not waits and not try() then
			for _, one in ipairs(body.returns) do
				if one.func then
					add({ func = one.func, gives = {}, run = function()
						return try() or root(one.func).nresults ~= nil
					end })
				end
			end
		end
	end

	-- All results of a function, when their number is known: sink(index, unknown). targets(): what they go to
	function solver.spread(func, sink, targets, node)
		add({ func = func, targets = targets, node = node, run = function(op)
			local shape = root(op.func)
			for index = 1, shape.nresults or 0 do
				sink(index, result(shape, index))
			end
			return shape.nresults ~= nil
		end })
	end

	-- Type parameters ---------------------------------------------------------------------------------------------

	function solver.mark()
		return #pending
	end

	local NAMES = { "a", "b", "c", "d", "e", "f", "g", "h" }

	-- Makes the free unknowns of these types type parameters. since: mark() before the group. Returns the Parameters.
	function solver.generalize(list, since)
		run_queue()
		local params = {}
		local function each_free(visit)
			for _, one in ipairs(list) do
				each_part(one, function(part)
					local shape = shape_of(part)
					if not shape.kind and shape.level > solver.level then
						visit(shape)
					end
				end)
			end
		end
		local again
		repeat
			again = false
			for index = since + 1, #pending do
				local op = pending[index]
				if op.soft and not op.done then
					local shape = shape_of(op.owner)
					local free = not shape.kind and not shape.is_table and shape.level > solver.level
					for _, other in ipairs(free and shape.waiting or {}) do
						free = free and (other.done or other.soft)
					end
					if free then
						touch(op)
						op.done, again = true, true
						flow(op.owner, op.to)
					end
				end
			end
			run_queue()
		until not again
		local blocked = {}
		local function block(one)
			each_part(one, function(part)
				blocked[shape_of(part)] = true
			end)
		end
		for index = since + 1, #pending do
			local op = pending[index]
			if not op.done then
				if op.owner then
					block(op.owner)
				end
				for _, one in ipairs(op.gives or {}) do
					block(one)
				end
				for _, one in ipairs(op.takes or {}) do
					block(one)
				end
				for _, one in ipairs(op.targets and op.targets() or {}) do
					block(one)
				end
			end
		end
		each_free(function(shape)
			if not shape.kind and not shape.is_table and not blocked[shape] then
				local made = core.parameter(NAMES[#params + 1] or "t" .. #params + 1)
				params[#params + 1] = made
				shape.parameter = made
				set_kind(shape, "Parameter")
			end
		end)
		-- What isn't free belongs to what is around the group from now on.
		for shape in pairs(blocked) do
			shape.level = math.min(shape.level, solver.level)
		end
		for _, one in ipairs(list) do
			solver.lower(one, solver.level)
		end
		run_queue()
		return params
	end

	-- A copy of a type for new types in place of the type parameters. Returns it, and the unknowns that stand for them.
	function solver.instance(one, params)
		local given, copies = {}, {}
		for _, made in ipairs(params) do
			given[made] = new()
		end
		local copy
		local count, depth, too_large = 0, 0, false
		local function copy_shape(shape)
			if copies[shape] or too_large then
				return copies[shape] or shape
			end
			copies[shape] = shape
			count = count + 1
			too_large = count > LARGEST or depth > DEEPEST
			local differs, parts = false, {}
			for index, part in ipairs(parts_of(shape)) do
				parts[index] = copy(part)
				differs = differs or parts[index] ~= root(part)
			end
			if differs then
				local made = new_shape(shape.kind)
				if shape.kind == "Map" then
					made.key, made.value = parts[1], parts[2]
				else
					made.params, made.results = { unpack(parts, 1, #shape.params) }, { unpack(parts, #shape.params + 1) }
					made.param_slots, made.result_slots = append({}, shape.param_slots), append({}, shape.result_slots)
					made.nparams, made.nresults, made.place = shape.nparams, shape.nresults, shape.place
					made.counted_by, made.takes_rest = shape.counted_by, shape.takes_rest
					if not shape.nresults then
						-- The copy gets the number of results of the original.
						add({ func = shape, copy = made, run = function(op)
							local count = root(op.func).nresults
							if count then
								solver.set_count(made, count)
							end
							return count ~= nil
						end })
					end
				end
				copies[shape] = made
			end
			return copies[shape]
		end
		function copy(part)
			part = root(part)
			local shape = shape_of(part)
			if shape.kind == "Parameter" then
				return given[shape.parameter] or part
			end
			depth = depth + 1
			local copied = copy_shape(shape)
			depth = depth - 1
			return copied ~= shape and new(nil, nil, copied) or part
		end
		local made = copy(one)
		if too_large then
			context.too_large(made)
			made = new()
			solver.give_up(made)
		end
		local list = {}
		for index, param_made in ipairs(params) do
			list[index] = given[param_made]
		end
		return made, list
	end

	-- The rule ----------------------------------------------------------------------------------------------------

	local function part_fits(name, key, how)
		if name.kind == "OneOf" then
			for _, case in ipairs(name.cases) do
				if not part_fits(case, key, how) then
					return false
				end
			end
			return true
		end
		local part, part_how = context.part(name, key)
		if not part then
			return false
		elseif how == "method" then
			local kind = shape_of(part).kind
			return part_how == "method" or kind == nil or kind == "Function"
		end
		return part_how ~= "method"
	end

	local function literal_fits(name, items)
		if name.kind ~= "Named" or not context.can_be_literal(name) then
			return false
		end
		local has = {}
		for _, item in ipairs(items) do
			local part = name.parts[item.key]
			if not part or part.how == "tag" and part.value ~= item.tag then
				return false
			end
			has[item.key] = true
		end
		for _, key in ipairs(name.keys) do
			local part = name.parts[key]
			if not has[key] and (part.how ~= "field" or part.type.kind ~= "Optional") then
				return false
			end
		end
		return true
	end

	local NONE = {}

	-- What some unknowns that lead to each other have on a side, from what each of them leads to there: a source, as
	-- `along` returns it.
	local function sum_up(group, side)
		local field, made, is_member = "along_" .. side, { names = NONE, uses = NONE, failed = false }, {}
		-- Most lead to one other, and then have the same tables as that.
		local own_names, own_uses = nil, nil
		local function add_names(more)
			if #more == 0 or made.names == more then
				return
			elseif #made.names == 0 then
				made.names = more
				return
			elseif not own_names then
				own_names, made.names = {}, append({}, made.names)
				for _, name in ipairs(made.names) do
					own_names[name] = true
				end
			end
			for _, name in ipairs(more) do
				if not own_names[name] then
					own_names[name], made.names[#made.names + 1] = true, name
				end
			end
		end
		local function add_uses(more)
			if next(more) == nil or made.uses == more then
				return
			elseif next(made.uses) == nil then
				made.uses = more
				return
			elseif not own_uses then
				own_uses, made.uses = true, copy(made.uses)
			end
			for key, how in pairs(more) do
				made.uses[key] = made.uses[key] or how
			end
		end
		for _, one in ipairs(group) do
			is_member[one] = true
		end
		local outer = source
		source = made
		for _, one in ipairs(group) do
			for _, other in ipairs(see(one)[side]) do
				other = see(root(other))
				if other.name == FAILED or not other.name and (other.silent or see(shape_of(other)).silent) then
					made.failed = true
				elseif other.name then
					add_names({ other.name })
				else
					add_uses(other.uses or NONE)
					if not is_member[other] then
						local further = see(other[field])
						add_names(further.names)
						add_uses(further.uses)
						made.failed = made.failed or further.failed
					end
				end
			end
		end
		source = outer
		for _, one in ipairs(group) do
			one[field] = made
		end
	end

	-- What is known on a side, "ins" or "outs", up to the next names: { names, uses, failed }. uses:
	-- of what has no name yet. failed: whether an error elsewhere may be why something isn't known. Each unknown keeps
	-- its own, as long as nothing on that side changes: so a long chain isn't walked for each that is decided in it.
	local function along(one, side)
		local field = "along_" .. side
		local function is_known(other)
			return other[field] and not other[field].is_stale
		end
		if is_known(one) then
			return one[field]
		end
		local list, leads_to = { one }, { [one] = {} }
		for step in function() return table.remove(list) end do
			for _, other in ipairs(step[side]) do
				other = root(other)
				if other ~= step and not other.name and not is_silent(other) and not is_known(other) then
					table.insert(leads_to[step], other)
					if not leads_to[other] then
						leads_to[other], list[#list + 1] = {}, other
					end
				end
			end
		end
		for _, group in ipairs(groups.all({ one }, leads_to)) do
			sum_up(group, side)
		end
		return one[field]
	end

	local converts = context.converts

	local function uses_fit(name, step)
		for key, how in pairs(step.uses) do
			if not part_fits(name, key, how) then
				return false
			end
		end
		for _, wanted in ipairs(step.goes_to) do
			if not converts(name, wanted) then
				return false
			end
		end
		return true
	end

	-- What decides about an unknown record: { one, comes_from, goes_to, uses, beside, narrowed, failed }
	--   uses: also those of the places that it goes to: a type that converts to theirs has them too
	--   beside: for a literal, the names of what else flows to the same places: that of x in `x or {}`
	--   narrowed: { one, keep, goes_to, uses, narrowed }[]. failed: an error elsewhere may be why something isn't known
	local function facts_of(one)
		local function uses_from(first)
			local uses = copy(along(first, "outs").uses)
			for key, how in pairs(first.uses or {}) do
				uses[key] = how
			end
			return uses
		end
		local before, after = along(one, "ins"), along(one, "outs")
		local facts = { one = one, comes_from = before.names, goes_to = after.names, uses = uses_from(one),
			failed = before.failed or after.failed, beside = {} }
		for _, to in ipairs(one.literals and one.outs or {}) do
			to = root(to)
			if not to.name then
				append(facts.beside, along(to, "ins").names)
			end
		end
		local function add_narrowed(step)
			step.narrowed = {}
			for index, item in ipairs(step.one.narrowed or {}) do
				local left = root(item[1])
				step.narrowed[index] = { one = left, keep = item[2], goes_to = along(left, "outs").names,
					uses = uses_from(left), narrowed = {} }
				if left ~= step.one then
					add_narrowed(step.narrowed[index])
				end
			end
		end
		add_narrowed(facts)
		return facts
	end

	-- step: facts, or one of the narrowed
	local function step_fits(name, step)
		if not uses_fit(name, step) then
			return false
		end
		for _, item in ipairs(step.narrowed) do
			local left = solver.keep_cases(name, item.keep)
			if left and not step_fits(left, item) then
				return false
			end
		end
		return true
	end

	local function fits(name, facts)
		for _, from in ipairs(facts.comes_from) do
			if not converts(from, name) then
				return false
			end
		end
		for _, items in ipairs(facts.one.literals or {}) do
			if not literal_fits(name, items) then
				return false
			end
		end
		return step_fits(name, facts)
	end

	local function says_anything(step)
		if next(step.uses) or #step.goes_to > 0 or #(step.comes_from or {}) > 0 then
			return true
		end
		for _, items in ipairs(step.one.literals or {}) do
			if #items > 0 then
				return true
			end
		end
		for _, item in ipairs(step.narrowed) do
			if says_anything(item) then
				return true
			end
		end
		return false
	end

	-- The type that the rule gives and what said it, or nothing and the types that fit, more than one or none.
	local function by_rule(facts)
		local said, seen = {}, {}
		local function say(name, side)
			if not seen[name] then
				seen[name] = side
				if fits(name, facts) then
					said[#said + 1] = name
				end
			end
		end
		for _, name in ipairs(facts.comes_from) do
			say(name, "ins")
		end
		for index, names in ipairs({ facts.goes_to, facts.beside }) do
			for _, name in ipairs(names) do
				say(name, index == 1 and "outs" or "beside")
				for _, case in ipairs(facts.one.literals and name.kind == "OneOf" and name.cases or {}) do
					say(case, index == 1 and "outs" or "beside")
				end
			end
		end
		for _, name in ipairs(said) do
			local least = true
			for _, other in ipairs(said) do
				least = least and converts(name, other)
			end
			if least then
				return name, seen[name]
			end
		end
		if #said > 0 then
			return nil, said
		end
		local fitting = {}
		-- After an error elsewhere, a name may be missing that would have been said. And if nothing at all is said, every
		-- type fits, which is no reason for the only one there is.
		for _, name in ipairs((facts.failed or not says_anything(facts)) and {} or context.in_scope()) do
			if fits(name, facts) then
				fitting[#fitting + 1] = name
			end
		end
		if #fitting ~= 1 and #facts.comes_from + #facts.goes_to > 0 then
			fitting = {}
		end
		if #fitting == 1 then
			return fitting[1], "uses"
		end
		return nil, fitting
	end

	-- The only name that was said, though it doesn't fit: with it, the translation can say where and why.
	local function only_said(facts)
		local names = #facts.comes_from > 0 and facts.comes_from or #facts.goes_to > 0 and facts.goes_to or facts.beside
		return #names == 1 and names[1] or nil, #facts.comes_from > 0 and "ins" or #facts.goes_to > 0 and "outs" or "beside"
	end

	-- What waits for what -----------------------------------------------------------------------------------------

	-- source = { unknown?, op?, shape?, blank?, waits, there, watched }, or what `along` returns. waits, there: what
	-- `graph` has because of it, as a list of an item and what it waits for, one after the other, and a list of items.
	-- blank: a record, see find_blank
	local graph = groups.graph()
	-- [record]: { count, watched }: how many waits it has because of something else than where it goes
	local reasons_to_wait = {}

	-- The undecided thing that an unknown belongs to: itself, if it is a record; its shape, if that may still be a Map.
	local function undecided(one)
		one = see(root(one))
		local shape = see(shape_of(one))
		if one.name or one.is_nil then
			return nil
		elseif shape.kind == "Record" then
			return one
		elseif shape.kind == nil then
			return (shape.is_table or shape.has_uses) and shape or nil
		elseif shape.kind == "Function" and not shape.nresults then
			return shape
		end
		return nil
	end

	local function there(item)
		if item then
			source.there[#source.there + 1] = item
			graph.add(item)
		end
		return item
	end

	local function wait(item, other)
		source.waits[#source.waits + 1] = there(item)
		source.waits[#source.waits + 1] = there(other)
		graph.wait(item, other)
	end

	local function count_reason(item, by)
		local reason = reasons_to_wait[item] or { count = 0 }
		reasons_to_wait[item] = reason
		reason.count = reason.count + by
		if reason.count == 0 or reason.count == by then
			touch(reason)
		end
	end

	-- All that `one` consists of waits for owner.
	local function wait_for_owner(one, owner)
		there(owner)
		each_part(one, function(part)
			local found = there(undecided(part))
			if found and found ~= owner then
				wait(found, owner)
			end
		end)
	end

	-- Whether an operation can still say something. Then what it will say something about waits for its owner.
	local function look_at_op(op)
		see(op)
		if op.done then
			return
		end
		local func = op.func and see(root(op.func))
		local owner = op.owner and undecided(op.owner) or func and not func.nresults and func or nil
		if not owner then
			return
		end
		for _, one in ipairs(op.gives or {}) do
			wait_for_owner(one, owner)
		end
		for _, one in ipairs(op.takes or {}) do
			wait_for_owner(one, owner)
		end
		if op.targets then
			local list, whole = op.targets()
			if whole then
				see(whole)
			end
			for _, one in ipairs(list) do
				wait_for_owner(one, owner)
			end
		end
		local made = op.copy and see(root(op.copy))
		if made and not made.nresults and made ~= owner then
			wait(made, owner)
		end
		for _, field in ipairs(op.key and op.takes and context.class_fields(op.key) or {}) do
			wait_for_owner(field, owner)
		end
	end

	local function look_at_bodies(shape)
		if shape.same or see(shape).nresults then
			return
		end
		for _, body in ipairs(shape.bodies) do
			for _, one in ipairs(body.returns) do
				local other = one.func and see(root(one.func))
				if other and not other.nresults and other ~= shape then
					wait(shape, other)
				end
			end
		end
	end

	-- A record is blank if nothing is said about it but where it goes, and only blank ones go into it. It waits for that
	-- place, and that place not for it. In a circle none is.
	-- Finds that out for `one`, and for what goes into it as far as that decides: `value` of their sources, "yes", "no",
	-- or "open" while it is looked for.
	--   If it is "no" because of one that goes into it, that stays the reason as long as that one says "no". A circle
	-- can't keep it up wrongly: one only stops being a circle by becoming a single unknown. But "yes" can end by a new
	-- circle, in which each says "yes" because of the last, so whatever used a "yes" that is stale is stale too.
	local function find_blank(one)
		local function start(record)
			local made = record.blank or { blank = record }
			record.blank = made
			made.before, made.value, made.is_stale = made.value, "open", nil
			return made
		end
		local function known(record)
			return record.blank and not record.blank.is_stale and record.blank.value
		end
		local outer = source
		local path = known(one) and {} or { { start(one), 0 } }
		while #path > 0 do
			local step = path[#path]
			source = step[1]
			local record = source.blank
			step[2] = step[2] + 1
			local index, value = step[2], nil
			if index == 1 then
				local reason = reasons_to_wait[record] or { count = 0 }
				reasons_to_wait[record] = reason
				see(reason)
				if undecided(record) ~= record or #record.outs == 0 or record.uses or record.literals or record.narrowed
					or reason.count > 0 then
					value = "no"
				end
			end
			local from = record.ins[index]
			if not value and not from then
				value = "yes"
			elseif not value then
				from = see(root(from))
				if from ~= record then
					if undecided(from) ~= from then
						value = "no"
					elseif not known(from) then
						path[#path + 1] = { start(from), 0 }
						step[2] = index - 1
					else
						see(from.blank)
						value = from.blank.value ~= "yes" and "no" or nil
					end
				end
			end
			if value then
				source.value, path[#path] = value, nil
				if source.before == "no" and value == "yes" then
					touch(source)
				end
			end
		end
		source = outer
	end

	local function is_blank(one)
		find_blank(one)
		return see(one.blank).value == "yes"
	end

	local function look_at_unknown(one)
		if one.same or one.name or see(one).is_nil or there(undecided(one)) ~= one then
			return
		end
		local function flows_in(from)
			local other = there(undecided(from))
			if other and other ~= one and not (other.ins and is_blank(other)) then
				wait(one, other)
			end
		end
		for _, from in ipairs(one.ins) do
			flows_in(from)
		end
		for _, to in ipairs(one.literals and one.outs or {}) do
			to = see(root(to))
			for _, from in ipairs(to.name and {} or to.ins) do
				if root(from) ~= to then
					flows_in(from)
				end
			end
		end
		for _, to in ipairs(is_blank(one) and one.outs or {}) do
			local other = undecided(to)
			if other and other ~= one then
				wait(one, other)
			end
		end
	end

	-- Looks at a source again. What it said before goes after that, so that what stays the same is no change.
	local function look_again(changed)
		local before_there, before_waits = changed.there or {}, changed.waits or {}
		source, changed.there, changed.waits, changed.is_stale = changed, {}, {}, nil
		if changed.op then
			look_at_op(changed.op)
		elseif changed.shape then
			look_at_bodies(changed.shape)
		else
			look_at_unknown(changed.unknown)
		end
		source = nil
		if not changed.unknown then
			for index = 1, #changed.waits, 2 do
				count_reason(changed.waits[index], 1)
			end
			for index = 1, #before_waits, 2 do
				count_reason(before_waits[index], -1)
			end
		end
		for index = 1, #before_waits, 2 do
			graph.unwait(before_waits[index], before_waits[index + 1])
		end
		for _, item in ipairs(before_there) do
			graph.remove(item)
		end
	end

	local function sort_groups(list)
		for _, group in ipairs(list) do
			table.sort(group, by_id)
		end
		table.sort(list, function(a, b)
			return a[1].id < b[1].id
		end)
		return list
	end

	-- The groups that wait for each other and for nothing else, and didn't in the last round. They and what is in them
	-- are in the order of the code, as that decides about places in messages.
	local places_seen, pending_seen = 0, 0
	local function find_groups()
		for index = pending_seen + 1, #pending do
			stale[#stale + 1] = { op = pending[index], is_stale = true }
		end
		for _, shape in ipairs(counted) do
			stale[#stale + 1] = { shape = shape, is_stale = true }
		end
		counted = {}
		-- Unknowns come last: what they wait for depends on whether others are blank, and that on the waits of the rest.
		local unknowns = {}
		for index = places_seen + 1, #places do
			unknowns[#unknowns + 1] = { unknown = places[index], is_stale = true }
		end
		places_seen, pending_seen = #places, #pending
		while #stale > 0 do
			local list, blank = stale, {}
			stale = {}
			for _, changed in ipairs(list) do
				if changed.unknown then
					unknowns[#unknowns + 1] = changed
				elseif changed.names or changed.value == "yes" then
					touch(changed)
				elseif not changed.blank then
					look_again(changed)
				else
					blank[#blank + 1] = changed.blank
				end
			end
			if #stale > 0 then
				for _, one in ipairs(blank) do
					stale[#stale + 1] = one.blank
				end
			end
			for _, one in ipairs(#stale == 0 and blank or {}) do
				find_blank(one)
			end
		end
		for _, changed in ipairs(unknowns) do
			look_again(changed)
		end
		return sort_groups(graph.ready())
	end

	-- The numbers of results in a group that has no records.
	local function decide_counts(group)
		local counts, largest = {}, 0
		for _, shape in ipairs(group) do
			counts[shape], shape.any_number = 0, shape.any_number or shape.silent and not shape.bodies
			for _, body in ipairs(shape.bodies or {}) do
				for _, one in ipairs(body.returns) do
					largest = largest + one.count
				end
			end
		end
		local function count_of(shape)
			return shape.nresults or counts[shape] or shape.want or 0
		end
		local changed, endless
		repeat
			changed = false
			for _, shape in ipairs(group) do
				local count = shape.bodies and #shape.bodies > 0 and count_returns(shape, count_of) or shape.want or 0
				count = shape.silent and math.max(count, 1) or count
				if count > counts[shape] and not endless then
					counts[shape], changed = count, true
					if count > largest + (shape.want or 0) + 250 then
						endless = shape
					end
				end
			end
		until not changed or endless
		for _, shape in ipairs(group) do
			if endless then
				local place
				for _, body in ipairs(shape.bodies or {}) do
					for _, one in ipairs(body.returns) do
						place = place or one.count > 0 and one.func and one.node
					end
				end
				if place then
					context.report(place, "this function would have to give more results than it gives itself")
				end
				counts[shape], shape.endless = shape.want or 0, true
			elseif not shape.bodies or #shape.bodies == 0 then
				for _, op in ipairs(shape.silent and {} or shape.waiting) do
					if not op.done and op.targets then
						context.report(op.node, "nothing says how many values " .. (op.node and context.code(op.node)
							or "a function in this file") .. " gives", {
							text = "put it in parentheses for one, or write the type of the function" })
						break
					end
				end
			end
		end
		return function()
			for _, shape in ipairs(group) do
				solver.set_count(shape, counts[shape])
			end
		end
	end

	local function position(one)
		return (one.place or one.near or { from = math.huge }).from
	end

	-- Records that go to each other in a circle are of one type: each converts to each. Returns whether there are any.
	local function join_circles(records)
		local edges = {}
		for _, one in ipairs(records) do
			edges[one] = {}
		end
		for _, one in ipairs(records) do
			for _, from in ipairs(one.ins) do
				from = root(from)
				if from ~= one and edges[from] then
					table.insert(edges[one], from)
				end
			end
		end
		local found = false
		for _, circle in ipairs(sort_groups(groups.all(records, edges))) do
			for index = 2, #circle do
				equal(circle[1], circle[index])
				found = true
			end
		end
		return found
	end

	local function decide(group)
		local records, shapes, functions = {}, {}, {}
		for _, one in ipairs(group) do
			local list = one.ins and records or one.kind == "Function" and functions or shapes
			list[#list + 1] = one
		end
		if #shapes > 0 then
			-- Nothing makes them Maps, so they are records. Which ones comes next: then each of them waits by itself.
			return function()
				for _, shape in ipairs(shapes) do
					if not root(shape).kind then
						set_kind(root(shape), "Record")
					end
				end
			end
		elseif #records == 0 then
			return decide_counts(functions)
		elseif join_circles(records) then
			return function() end
		end
		local chosen = {}
		for _, one in ipairs(records) do
			for _, from in ipairs(one.ins) do
				if root(from).name and root(from).name ~= FAILED then
					chosen[#chosen + 1] = one
					break
				end
			end
		end
		chosen = #chosen > 0 and chosen or records
		local names, sides, wrong = {}, {}, nil
		for index, one in ipairs(chosen) do
			local facts = facts_of(one)
			local name, fitting = by_rule(facts)
			local side = name and fitting
			if not name and #fitting == 0 and not facts.failed then
				name, side = only_said(facts)
			end
			names[index], sides[index] = name or FAILED, name and side

			if not name then
				if is_silent(one) or facts.failed then
					wrong = wrong or { silent = true }
					wrong.silent = true
				else
					-- The one that most is known about, and the first of those.
					local known = says_anything(facts)
					if not wrong or not wrong.silent and (known and not wrong.known
						or known == wrong.known and position(one) < position(wrong.one)) then
						wrong = { one = one, fitting = fitting, facts = facts, known = known }
					end
				end
			end
		end
		if wrong and not wrong.silent then
			context.undecided(wrong.one, wrong.fitting, wrong.facts)
		end
		return function()
			for index, one in ipairs(chosen) do
				if not root(one).name then
					root(one).said_by = sides[index]
					set_name(one, names[index])
				end
			end
		end
	end

	-- Whether these are functions that nothing is known about but their calls. What a call wants says less than any
	-- function that may still go there, so they come last.
	local function is_only_called(group)
		for _, one in ipairs(group) do
			if one.kind ~= "Function" or one.bodies and #one.bodies > 0 then
				return false
			end
		end
		return true
	end

	-- Decides all that is undecided.
	function solver.solve()
		local waiting = later
		later, solver.place = {}, nil
		wake(waiting)
		local last = {}  -- one of each group that is only called
		while true do
			run_queue()
			local ready = {}
			for _, group in ipairs(find_groups()) do
				local chosen = is_only_called(group) and last or ready
				chosen[#chosen + 1] = chosen == last and group[1] or group
			end
			if #ready == 0 then
				for _, one in ipairs(last) do
					graph.look_at(one)
				end
				ready, last = sort_groups(graph.ready()), {}
			end
			if #ready == 0 then
				return
			end
			for index, group in ipairs(ready) do
				ready[index] = decide(group)
			end
			for _, apply in ipairs(ready) do
				apply()
			end
		end
	end

	-- Ends a file, whose types can't change any more. Any type will do for what is still open, if it has the operators
	-- that are used.
	function solver.finish()
		for _, op in ipairs(pending) do
			if op.chooses and not op.done and not shape_of(op.owner).kind and not is_silent(root(op.owner)) then
				shape_of(op.owner).is_any = true
				set_kind(shape_of(op.owner), "String")
			end
		end
		solver.solve()
		for _, shape in ipairs(functions) do
			shape = root(shape)
			shape.nparams, shape.nresults = solver.count_params(shape), shape.nresults or shape.want or 0
		end
		pending, places, functions, counted, stale, graph, reasons_to_wait = {}, {}, {}, {}, {}, nil, nil
	end

	-- The result --------------------------------------------------------------------------------------------------

	-- A shape keeps its type, and so does what solver.follow is called with. `shown_in` of a shape and of a slot are those
	-- whose types it is part of. building: the one whose type is being made
	local building
	local function show_in(part)
		if building then
			part.shown_in = part.shown_in or {}
			part.shown_in[building] = true
		end
	end

	-- Calls get(a, b, c). When a slot is raised that the answer depends on, reader.type becomes nil.
	function solver.follow(reader, get, a, b, c)
		local outer = building
		building = reader
		local answer = get(a, b, c)
		building = outer
		return answer
	end

	-- Says that what solver.follow is getting can be different the next time.
	function solver.outdate()
		if building then
			building.type = nil
		end
	end

	-- The same for what is kept in reader.type until then. Who asks for it depends on what it depends on.
	function solver.keep(reader, make, a)
		show_in(reader)
		if reader.type == nil then
			reader.type = solver.follow(reader, make, a)
		end
		return reader.type
	end

	local function show_optional(found, slot)
		slot = root(slot)
		if is_own(slot) then
			show_in(slot)
		end
		if found.kind == "Unknown" or found.kind == "Optional" then
			return found
		end
		return slot.optional and core.optional(found) or found
	end

	local function forget_types(part)
		local waiting = { part }
		while #waiting > 0 do
			local next_one = table.remove(waiting)
			for shape in pairs(next_one.shown_in or {}) do
				shape.type, waiting[#waiting + 1] = nil, shape
			end
			next_one.shown_in = nil
		end
	end

	local type_of, size_of
	local type_depth = 0
	local sizes = setmetatable({}, { __mode = "k" })

	-- How many parameters it has. A call with too many is wrong if it names the function, and otherwise the function is.
	function solver.count_params(shape)
		local is_open = not shape.nparams or shape.counted_by and not shape.is_defined and not shape.is_exported
		return is_open and #shape.params or shape.nparams
	end

	local function function_type(shape)
		local params, results = {}, {}
		for index = 1, solver.count_params(shape) do
			param(shape, index)
			params[index] = show_optional(type_of(shape.params[index]), shape.param_slots[index])
		end
		for index = 1, shape.nresults or shape.want or 0 do
			result(shape, index)
			results[index] = show_optional(type_of(shape.results[index]), shape.result_slots[index])
		end
		local made = core.func(params, results)
		made.slots = { params = shape.param_slots, results = shape.result_slots, endless = shape.endless,
			any_number = shape.any_number }
		return made
	end

	-- How many constructors a type is written with, as far as this module made it.
	function size_of(found)
		return sizes[found] or found.kind == "Optional" and size_of(found.of) + 1 or 1
	end

	-- The type of core.lua that an unknown is. `context.failed` after an error, and nested in another type, that too.
	-- Any type will do for what nothing is known about.
	function type_of(one)
		one = root(one)
		if one.name then
			return one.name
		end
		local shape = shape_of(one)
		local kind = shape.kind
		if kind == "Number" then
			return core.number
		elseif kind == "String" then
			return shape.is_any and solver.any_text or core.string
		elseif kind == "Boolean" then
			return core.boolean
		elseif kind == "Parameter" then
			return shape.parameter
		elseif kind == "Record" or kind == "Failed" or shape.silent or shape.is_table then
			return FAILED
		elseif kind == nil then
			return solver.any
		elseif shape.visiting then
			if not shape.is_circular then
				shape.is_circular = true
				context.report(one.place or solver.node_of(shape.place), "this type would have to contain itself")
			end
			return FAILED
		end
		show_in(shape)
		if shape.type then
			return shape.type
		end
		if type_depth > DEEPEST then
			context.too_large(one)
			return FAILED
		end
		local outer = building
		building, shape.visiting = shape, true
		type_depth = type_depth + 1
		local made
		if kind == "Map" then
			local key, value = type_of(shape.key), type_of(shape.value)
			made = key ~= FAILED and value ~= FAILED and core.map(key, value) or FAILED
		else
			made = function_type(shape)
			for _, list in ipairs({ made.params, made.results }) do
				for _, inner in ipairs(list) do
					made = inner == FAILED and FAILED or made
				end
			end
		end
		if made ~= FAILED then
			local total = 1
			for _, list in ipairs(kind == "Map" and { { made.key, made.value } } or { made.params, made.results }) do
				for _, inner in ipairs(list) do
					total = total + size_of(inner)
				end
			end
			sizes[made] = total
			if total > LARGEST then
				context.too_large(one)
				made = FAILED
			end
		end
		type_depth = type_depth - 1
		building, shape.visiting, shape.type = outer, nil, made
		return made
	end
	solver.type_of = type_of

	-- The type of a function by its parts, some of which may be `context.failed`.
	function solver.signature(one)
		local shape = shape_of(one)
		return shape.kind == "Function" and function_type(shape) or nil
	end

	-- Says that something may be missing where this slot is, unless only_ask. why: what a slot keeps of that. Returns
	-- whether it can be, and whether that is new.
	function solver.is_raised(slot)
		slot = root(slot)
		if is_own(slot) then
			show_in(slot)
		end
		return slot.optional or false
	end

	function solver.raise(slot, only_ask, why)
		slot = root(slot)
		if slot.fixed or not is_own(slot) then
			return false
		elseif not slot.optional and not only_ask then
			slot.optional, slot.why = true, why
			forget_types(slot)
			return true, true
		end
		return true
	end

	-- What decided about an unknown ---------------------------------------------------------------------------------

	-- Where the name of one was said on a side: the node where it flows from or into the next one that has its name for
	-- another reason. side: "ins" or "outs"
	function solver.where_said(one, side)
		one = root(one)
		local at, seen, waiting = side == "ins" and "in_at" or "out_at", { [one] = true }, { { one } }
		for step in function() return table.remove(waiting, 1) end do
			local from = step[1]
			while from do
				for index, other in ipairs(from[side]) do
					other = root(other)
					-- What flows to a place says it where it enters; what is used says it where it is used.
					local node = side == "ins" and step[2] or from[at][index]
					if not seen[other] and other.name and other.name ~= FAILED then
						seen[other] = true
						if solver.said_by(other) ~= side then
							return node or nil, other.name
						end
						waiting[#waiting + 1] = { other, node }
					end
				end
				from = from.origin and root(from.origin.original)
			end
		end
		return nil
	end

	-- All that is read of one, also where it goes, { [key] = node }.
	function solver.all_uses(one)
		one = root(one)
		local uses, seen, waiting = {}, { [one] = true }, { one }
		while #waiting > 0 do
			local next_one = table.remove(waiting)
			for key, node in pairs(next_one.used_at or {}) do
				if not uses[key] or node.from < uses[key].from then
					uses[key] = node
				end
			end
			local function add_one(other)
				other = root(other)
				if not seen[other] then
					seen[other] = true
					waiting[#waiting + 1] = other
				end
			end
			if next_one.origin then
				add_one(next_one.origin.original)
			end
			for _, other in ipairs(next_one.outs) do
				add_one(other)
			end
			for _, item in ipairs(next_one.narrowed or {}) do
				add_one(item[1])
			end
		end
		return uses
	end

	-- What a slot keeps of why something may be missing there.
	function solver.why_missing(slot)
		return root(slot).why
	end

	-- Whether nothing at all is known about an unknown.
	function solver.is_open(one)
		local shape = shape_of(one)
		return shape.kind == nil and not shape.silent
	end

	-- What other files can use of a file that is done: for them it is as if it were written.
	function solver.export(one)
		local shape = shape_of(one)
		if shape.kind then
			shape.is_written, shape.is_exported = true, true
		end
	end

	-- What has no type after an error. Where it goes says nothing about it, nor does an importer.
	function solver.close(one)
		solver.silence({ one })
		set_kind(shape_of(one), "Failed")
	end

	-- After an error: it gets no type, and what depends on it isn't reported.
	function solver.give_up(one)
		one = root(one)
		touch(one)
		touch(shape_of(one))
		one.name, one.silent, shape_of(one).silent = one.name or FAILED, true, true
	end
	solver.each_part = each_part

	return solver
end
