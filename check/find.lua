-- The types that a file doesn't write: section 5 of docs/types.md. This goes through the code and tells solve.lua
-- what it says; which paths there are and what a name leads to is as in translate.lua. What can be missing isn't
-- found here but by the translation, which marks it in the `slots` of parameters and results.
--
-- find_types(file, tools) -> found. file: see prepare.lua; those that it requires are done, see seal.lua. tools:
--   converts(a, b): whether a type goes where the other is wanted. unknown: the type for what has none after an error
--   report(node, message, more?): see translate.lua
-- found: what is known about the file from then on, { find, raise, why, give, ... }.
-- give: what others get of it, unknowns by solver.give. offer() -> what the file returns, { thing } or { one };
--   state(thing), of a definition or an entry of a definition table, { one?, bound?, type_params?, thing? }: its type;
--   that of a method without its first parameter; what it is generic in; what else it is a name for. field(class, key)
-- find(role, node, key) -> what was found for a node, or nothing. In types, what may be missing is only marked as far as
--   raise has said it. role:
--   "function"     node: a Function. { params = type[], results?, slots?, type_params? }, with the types of core.lua
--   "type_params"  key: a definition of locals.lua. The Parameters it is generic in
--   "type_args"    node: where something generic is used. The type for each of its Parameters, or false for any type
--   "parameter"    node: the Id of a parameter. Its type
--   "table"        node: a Table. The type it is made as: a record or a Map
--   "joined"       node: where paths meet; key: the declaration of a local, or "value". One type for what arrives
--   "kept"         one type for all that is put in one place. node, key: a class and a field; a captured local and
--                  "ref"; a loop and a local; a Function and the number of a result
--   "value"        node: an expression whose value nothing is known about, and that is used. Its type
-- raise(slot, only_ask, reason): says that `nil` may be where this slot is, a parameter or result of a function type, and
--   why. Returns whether that is possible, which it isn't if the type is written or belongs to another file, and whether
--   it is new
-- why: what decided about something in this file, for messages, as { file, from, to, text }, or nothing.
--   param(func, index, wanted, found), result(the same): the type of a parameter or a result of a function that isn't
--     written. Where only a part of `wanted` isn't as in `found`, about that
--   field(class, key, wanted, found), kept(declaration, wanted, found): of a field, and of a captured local
--   literal(node, named): of a Table that is made as this record
--   callee(node): a function that a local is, by which it was decided how many arguments it takes, and its node
--   value(node, found): of an expression that is a local
--   part(node, part, wanted, found): of the "key" or the "value" of the Map that an expression is
--   parameters(func, self): what says how many parameters a function has to have, if not itself, its
--     node, and whether it is another function. self: 1 if the first isn't counted, or 0
--   missing(slot): the `reason` that raise got
-- is_raised(slot), and follow, keep, outdate for who keeps something that depends on answers: see solve.lua
local core = require("core")
local library = require("library")
local locals = require("locals")
local seal = require("seal")
local solve = require("solve")
local wording = require("wording")
local wrapping = require("wrapping")

local strip, constant_key = locals.strip, locals.constant_key

local function copy(map)
	local result = {}
	for key, value in pairs(map) do
		result[key] = value
	end
	return result
end

local function is_call(node)
	return node.type == "Call" or node.type == "MethodCall"
end

local a_key = wording.a_key

return function(file, tools)
	local parents, required = file.parents, file.required
	local solver
	-- What was found for nodes: functions, tables and values are unknowns of solve.lua.
	local functions, tables, joined, kept, mentions = {}, {}, {}, {}, {}
	local values_of = {}  -- [declaration]: the unknown that a local gets first
	local part_of = {}    -- [node]: the call or the operator that it is an operand of
	local states = {}  -- [definition or entry]: { one?, bound?, type_params?, in_group?, thing? }
	local fields = {}  -- [class]: { [key] = unknown }
	local parts = {}   -- [Named]: { [key] = unknown }
	local found = { part_of = part_of }

	-----------------------------------------------------------------------------------------------------------------
	-- What the solver asks

	local context = { converts = tools.converts, failed = tools.unknown, own_file = file }

	function context.report(node, message, more)
		tools.report(node or file.chunk, message, more)
	end
	function context.code(node)
		return wording.code(node, file.source)
	end
	-- The file of a node that another file, which this one requires, kept as a reason.
	function context.file_of(node)
		if not seal.has_looked() then
			-- Then this has no nodes of others.
			return nil
		end
		for _, other in ipairs(required) do
			local at = other.found and other.found.file_of(node)
			if at then
				return at
			end
		end
		return nil
	end

	-- What was found for a definition or an entry, also of another file.
	local function state_of(thing)
		if not states[thing] and thing.file and thing.file ~= file then
			local theirs = thing.found
			states[thing] = theirs and { one = theirs.one and solver.import(theirs.one),
				bound = theirs.bound and solver.import(theirs.bound), type_params = theirs.type_params, thing = theirs.thing }
		end
		return states[thing]
	end

	-- The same for the fields of a class.
	local function field_of(made, key)
		local own = fields[made]
		if not own then
			own = {}
			fields[made] = own
		end
		if not own[key] and made.file ~= file then
			local theirs = made.field_types[key]
			own[key] = theirs and solver.import(theirs)
		end
		return own[key]
	end
	function context.can_be_literal(name)
		if name.made then
			return false
		end
		for _, key in ipairs(name.keys) do
			if name.parts[key].how == "method" then
				return false
			end
		end
		return true
	end

	-- What a declared type or the instances of a class have under a key: an unknown, and "field", "tag", "entry" or
	-- "method". Nothing if there is no such thing; nothing and "later" if that isn't known yet.
	function context.part(name, key)
		name = name.stands_for or name
		local made = name.made
		if not made then
			local part = name.parts[key]
			if not part then
				return nil
			end
			parts[name] = parts[name] or {}
			parts[name][key] = parts[name][key] or (part.how == "tag" and solver.string() or solver.of(part.type))
			return parts[name][key], part.how
		elseif made.class then
			for _, parent in ipairs(parents[name] or {}) do
				local part, how = context.part(parent, key)
				if how == "field" or how == "tag" then
					return part, how
				end
			end
			local field = field_of(made, key)
			if field then
				return field, "field"
			end
			local entry = made.entries[key]
			if entry and entry.method then
				return state_of(entry).bound, "method"
			end
			return nil
		end
		local entry = made.entries[key]
		local state = entry and state_of(entry)
		if not entry then
			return nil
		elseif not state or not state.one and not state.thing then
			return nil, "later"
		elseif not state.one or #(state.type_params or {}) > 0 or entry.vararg then
			return nil
		end
		return state.one, "entry"
	end

	-- [key]: the unknowns of the fields with that key of all classes of the file
	local fields_by_key = {}
	function context.class_fields(key)
		return fields_by_key[key] or {}
	end

	-- In the order of the text, since a message can depend on which comes first.
	function context.in_scope()
		if found.scope then
			return found.scope
		end
		local scope, seen = {}, {}
		found.scope = scope
		local function add(name)
			if name and not seen[name] and (name.kind == "Named" or name.kind == "OneOf") then
				seen[name] = true
				scope[#scope + 1] = name
			end
		end
		for _, one in ipairs({ file, unpack(required) }) do
			for _, entry in ipairs(one.named or {}) do
				add(entry.type)
			end
		end
		return scope
	end

	local EXPRESSIONS = {}
	for name in ("Id Name Index Call MethodCall Binary Unary Ternary Chain Paren Function"):gmatch("%a+") do
		EXPRESSIONS[name] = true
	end

	-- Types with their articles, in alphabetical order.
	local function show_all(names, word)
		local sorted, texts = { unpack(names) }, {}
		table.sort(sorted, function(a, b)
			return wording.show(a) < wording.show(b)
		end)
		for index, name in ipairs(sorted) do
			texts[index] = name.kind == "OneOf" and #sorted > 1 and wording.a(wording.show(name)) or wording.type(name)
		end
		return wording.list(texts, word, 4)
	end

	local reported_too_large = {}  -- [node]: whether it was reported there
	local used_as_class = {}  -- [index]: an unknown that `setmetatable` gets as a class, and that is none

	local function where(one)
		return one.place or one.near or file.chunk
	end

	-- What an unknown is called in the program.
	local function name_of(one)
		if one.label then
			return "'" .. one.label .. "'"
		end
		local place = one.place
		if one.literals then
			return "this table"
		elseif one.key_of or one.value_of then
			return (one.key_of and "a key of " or "a value in ") .. context.code(one.key_of or one.value_of)
		end
		return place and EXPRESSIONS[place.type] and context.code(place) or "this"
	end

	-- The place of a node that the solver kept. Of a call of a method, only what is before the arguments.
	local function place_at(node, text)
		return { file = (solver.file_of(node) or file).path, from = node.from,
			to = node.type == "MethodCall" and node.method.to or node.to, text = text }
	end

	-- As much of a type as is known while it is looked for, to be written in an annotation.
	local function sketch(one, depth)
		one = solver.root(one)
		local shape = solver.shape(one)
		local kind = shape.kind
		if one.name and one.name ~= tools.unknown then
			return wording.show(one.name)
		elseif kind == "Number" or kind == "String" or kind == "Boolean" then
			return kind
		elseif kind == "Map" and depth < 3 then
			local value = sketch(shape.value, depth + 1)
			return solver.shape(shape.key).kind == "Number" and "List(" .. value .. ")"
				or "Map(" .. sketch(shape.key, depth + 1) .. ", " .. value .. ")"
		elseif kind == "Function" and depth < 3 then
			local lists = {}
			for index, list in ipairs({ shape.params, shape.results }) do
				local texts = {}
				for place, inner in ipairs(list) do
					texts[place] = sketch(inner, depth + 1)
				end
				lists[index] = #texts == 0 and "{}" or "{ " .. table.concat(texts, ", ") .. " }"
			end
			return "Function(" .. lists[1] .. ", " .. lists[2] .. ")"
		end
		return "..."
	end

	-- The declaration that a record would need. parts: { [key] = unknown or false }
	local function sketch_record(keys, parts)
		local fields = {}
		for index, key in ipairs(keys) do
			local found = parts[key] and sketch(parts[key], 1) or "..."
			fields[index] = key == index and found
				or (type(key) == "string" and key:find("^[%a_][%w_]*$") and key or type(key) == "string"
				and ("[%q]"):format(key) or "[" .. tostring(key) .. "]") .. " = " .. found
			if index == 6 and #keys > 6 then
				fields[index + 1] = "..."
				break
			end
		end
		return "--: Name = { " .. table.concat(fields, ", ") .. " }"
	end

	-- The declared type that most likely was meant: it has at least half of all the keys there are together, and one is
	-- missing or too much. Returns it, that key, and whether the type lacks it
	local function nearest(keys, is_literal)
		local best, best_share, best_key, is_lacking = nil, 0.5, nil, nil
		for _, name in ipairs(context.in_scope()) do
			local shared, wrong, wrong_key, lacks = 0, 0, nil, nil
			local has = {}
			for _, key in ipairs(keys) do
				has[key] = true
				if name.kind == "Named" and not name.made and name.parts[key] then
					shared = shared + 1
				else
					wrong, wrong_key, lacks = wrong + 1, key, true
				end
			end
			for _, key in ipairs(is_literal and name.kind == "Named" and context.can_be_literal(name) and name.keys or {}) do
				local part = name.parts[key]
				if not has[key] and (part.how ~= "field" or part.type.kind ~= "Optional") then
					wrong, wrong_key, lacks = wrong + 1, wrong_key or key, lacks or false
				end
			end
			local share = shared / (shared + wrong)
			if wrong == 1 and shared > 0 and share >= best_share and (share > best_share or not best) then
				best, best_share, best_key, is_lacking = name, share, wrong_key, lacks
			end
		end
		return best, best_key, is_lacking
	end

	-- What is known of the parts of a record: all keys in order, { [key] = unknown or false }, { [key] = node }
	local function known_parts(one, facts)
		local keys, record_parts, nodes = {}, {}, {}
		local function add(key, part, node)
			if record_parts[key] == nil then
				keys[#keys + 1], record_parts[key] = key, false
			end
			record_parts[key], nodes[key] = record_parts[key] or part or false, nodes[key] or node
		end
		local uses = solver.all_uses(one)
		for key in pairs(facts.uses) do
			add(key, nil, uses[key])
		end
		for _, items in ipairs(one.literals or {}) do
			for _, item in ipairs(items) do
				add(item.key, item.value, item.node)
			end
		end
		for _, op in ipairs(one.ops) do
			local part = op.key ~= nil and (op.gives and op.gives[1] or op.takes and op.takes[1])
			if part and record_parts[op.key] ~= nil then
				add(op.key, part)
			end
		end
		table.sort(keys, function(a, b)
			if type(a) ~= type(b) then
				return type(a) == "number"
			end
			return a < b
		end)
		return keys, record_parts, nodes
	end

	-- Whether these are the keys of a list, or some of them if it isn't a literal.
	local function is_list(keys, literals)
		for index, key in ipairs(keys) do
			if type(key) ~= "number" or literals and key ~= index then
				return false
			end
		end
		return #keys > 0
	end

	-- No type for a record. fitting: those that fit, if they are several
	function context.undecided(one, fitting, facts)
		local what, node = name_of(one), where(one)
		local how = one.label and not one.in_table and not one.label:find(".", 1, true) and "is(" .. one.label .. ", "
		local keys, record_parts, nodes = known_parts(one, facts)
		local quoted = {}
		for index, key in ipairs(keys) do

			quoted[index] = #keys > 1 and type(key) == "string" and "'" .. key .. "'" or a_key(key)
		end
		for _, other in ipairs(used_as_class) do
			if solver.root(other) == solver.root(one) and #fitting == 0 then
				local message = wording.no_class(what)
				context.report(node, message, { cause = message })
				return
			end
		end
		local all_keys = wording.list(quoted, "and", 6)
		if #fitting > 1 then
			local first = nodes[keys[1]]
			context.report(node, what .. " could be " .. show_all(fitting, "or"), {
				text = how and "write which, as in --: " .. how .. wording.show(fitting[1]) .. ")"
					or one.value_of and "write the type of " .. context.code(one.value_of) or "write which",
				places = { first and not one.literals and place_at(first, "each of them has " .. all_keys) or nil },
			})
			return
		elseif #facts.comes_from + #facts.goes_to > 0 then
			local come, go = facts.comes_from, facts.goes_to
			local message
			if #come > 0 and #go > 0 then
				message = what .. " is " .. show_all(come, "or") .. ", but is used as " .. show_all(go, "and as")
			elseif #come > 1 then
				message = what .. " is " .. show_all(come, "or") .. ", and no type is for all of them"
			elseif #go > 1 then
				message = what .. " is used as " .. show_all(go, "and as") .. ", and no type is for both"
			else
				local name = come[1] or go[1]
				message = what .. " has " .. all_keys .. ", which doesn't fit " .. wording.type(name)
			end
			local places = {}
			for _, side in ipairs({ "ins", "outs" }) do
				local at = side == "ins" and one.in_at or one.out_at
				for index, other in ipairs(one[side]) do
					local name = solver.root(other).name
					if name and name ~= tools.unknown and at[index] and #places < 4 then
						places[#places + 1] = place_at(at[index], wording.type(name))
					end
				end
			end
			context.report(node, message, { places = places })
			return
		elseif #keys == 0 then
			if one.literals then
				context.report(node, what == "this table" and "nothing says what this empty table is for"
					or "nothing says what " .. what .. ", an empty table, is for", {
					text = one.in_table and "nothing that has a type is put into it" or "if it is a list, " .. (how
						and "write --: " .. how or "put it in a local: --: is(x, ") .. "List(...))" })
			else
				context.report(node, "nothing says what " .. what .. " is", {
					text = how and "write it: --: " .. how .. "...)" or nil })
			end
			return
		end
		local is_string = not one.literals
		for _, key in ipairs(keys) do
			is_string = is_string and facts.uses[key] == "method" and (core.library["string." .. key] or key == "gsub"
				or key == "gmatch")
		end
		if is_string then
			context.report(node, "nothing says whether " .. what .. " is a String", {
				text = how and "if it is, write --: " .. how .. "String)" or nil })
			return
		end
		local name, key, is_lacking = nearest(keys, one.literals ~= nil)
		if name then
			local at = is_lacking and nodes[key] and (solver.file_of(nodes[key]) or file) == file and nodes[key] or node
			local shown = wording.type(name)
			context.report(at, is_lacking and (one.literals and what .. " has " .. a_key(key) .. ", which " .. shown .. " doesn't have"
				or what .. " seems to be " .. shown .. ", which has no '" .. tostring(key) .. "'")
				or what .. " has no '" .. tostring(key) .. "', so it is no " .. wording.show(name), {
				places = { name.at and { file = name.at.file, from = name.at.from, to = name.at.to } or nil },
			})
		elseif is_list(keys, one.literals) then
			local kinds, seen = {}, {}
			for _, list_key in ipairs(keys) do
				local text = record_parts[list_key] and sketch(record_parts[list_key], 1) or "..."
				if not seen[text] then
					seen[text] = true
					kinds[#kinds + 1] = text
				end
			end
			if #kinds == 1 or #kinds == 2 and seen["..."] then
				local kind = kinds[1] == "..." and kinds[2] or kinds[1]
				context.report(node, "nothing says whether " .. what .. " is a list", {
					text = "if it is, " .. (how and "write --: " .. how or "put it in a local: --: is(x, ") .. "List(" .. kind
						.. "))", cause = one.in_table and "list in " .. one.in_table or nil })
			else
				for index, text in ipairs(kinds) do
					kinds[index] = text == "..." and "something else" or text:find("^Function%(") and "a function" or wording.a(text)
				end
				context.report(node, what .. " has " .. wording.list(kinds, "and", 4) .. ", so it is no list, and no record like it "
					.. "is declared", { text = "declare one: " .. sketch_record(keys, record_parts),
					cause = sketch_record(keys, record_parts) })
			end
		else
			context.report(node, what .. " has " .. all_keys .. ", but no type with " .. (#keys == 1 and "that" or "these")
				.. " is declared", { text = "declare one: " .. sketch_record(keys, record_parts),
				cause = "no type with " .. table.concat(quoted, " ") })
		end
	end

	function context.too_large(one)
		if not reported_too_large[where(one)] then
			reported_too_large[where(one)] = true
			context.report(where(one), "this type is too large: write the types of the parameters and results that it goes through")
		end
	end

	solver = solve(context)
	found.file_of = solver.file_of

	local STRING, NUMBER, BOOLEAN = solver.string(), solver.number(), solver.boolean()
	STRING.is_constant, NUMBER.is_constant, BOOLEAN.is_constant = true, true, true

	-----------------------------------------------------------------------------------------------------------------
	-- Reasons

	-- What a node says about a type, for the mark at it. is_used: about what goes there, not what comes from there
	local function reason_at(node, shown, is_used)
		local at = solver.file_of(node)
		local function code(inner)
			return wording.code(inner, at.source)
		end
		local whole = (at == file and found or at.found).part_of[node]
		local text = shown .. (is_used and " is wanted here" or " here")
		if whole and is_used then
			local name = whole.type == "Call" and code(whole.callee)
				or whole.type == "MethodCall" and "'" .. whole.method.value .. "'" or "'" .. (whole.op or "for") .. "'"
			text = name .. " takes " .. shown
		elseif whole and is_call(whole) then
			text = shown .. " is passed here"
		elseif not is_used and node.type == "Return" then
			text = shown .. " is returned here"
		elseif not is_used and (node.type == "Assign" or node.type == "CompoundAssign") then
			text = shown .. " is assigned here"
		end
		return place_at(node, text)
	end

	local function part_fits(name, key, how)
		for _, case in ipairs(name.kind == "OneOf" and name.cases or { name }) do
			local part, part_how = context.part(case, key)
			if not part or (part_how == "method") ~= (how == "method") and part_how ~= "entry" then
				return false
			end
		end
		return true
	end

	-- Why an unknown has a name because of what is read of it: the first key that only this type has, or all of them.
	local function reason_by_uses(one)
		local uses, keys = solver.all_uses(one), {}
		for key in pairs(uses) do
			keys[#keys + 1] = key
		end
		table.sort(keys, function(a, b)
			return uses[a].from < uses[b].from or uses[a].from == uses[b].from and tostring(a) < tostring(b)
		end)
		local chosen
		for _, key in ipairs(keys) do
			local is_only = true
			local at = solver.file_of(uses[key])
			for _, name in ipairs((at == file and found or at.found).scope or {}) do
				is_only = is_only and (name == one.name or not part_fits(name, key))
			end
			chosen = chosen or is_only and key
		end
		local texts = {}
		for index, key in ipairs(chosen and { chosen } or keys) do
			texts[index] = a_key(key)
		end
		local node = uses[chosen or keys[1]]
		return node and place_at(node, "only " .. wording.show(one.name) .. " has " .. wording.list(texts, "and", 4))
	end

	-- wanted, given: types of core.lua. The reason is about the first part of `wanted` that isn't as in `given`.
	local function reason_for(one, wanted, given)
		one = solver.root(one)
		local shape = solver.shape(one)
		while wanted.kind == "Optional" or given and given.kind == "Optional" do
			wanted = wanted.kind == "Optional" and wanted.of or wanted
			given = given and given.kind == "Optional" and given.of or given
		end
		if shape.kind == "Map" and wanted.kind == "Map" and given and given.kind == "Map" then
			local part = core.same(wanted.key, given.key) and "value" or "key"
			return reason_for(shape[part], wanted[part], given[part])
		elseif one.name and one.name ~= tools.unknown then
			local said_by = solver.said_by(one)
			if said_by == "uses" then
				return reason_by_uses(one)
			elseif said_by == "ins" or said_by == "outs" then
				local node, name = solver.where_said(one, said_by)
				return node and reason_at(node, wording.type(name), said_by == "outs")
			end
			return nil
		elseif shape.why and not shape.is_exported and shape.kind ~= "Failed" then
			return reason_at(shape.why, wanted.kind == "Function" and "a function" or wording.type(wanted), shape.is_used)
		end
		return nil
	end

	local why = { missing = solver.why_missing }
	found.why = why

	function why.param(func, index, wanted, given)
		local shape = functions[func] and solver.shape(functions[func])
		return shape and shape.kind == "Function" and shape.params[index]
			and reason_for(shape.params[index], wanted, given)
	end
	function why.result(func, index, wanted, given)
		local shape = functions[func] and solver.shape(functions[func])
		return shape and shape.kind == "Function" and shape.results[index]
			and reason_for(shape.results[index], wanted, given)
	end
	function why.field(class, key, wanted, given)
		return fields[class] and fields[class][key] and reason_for(fields[class][key], wanted, given)
	end
	function why.kept(declaration, wanted, given)
		local one = kept[declaration] and kept[declaration].ref
		return one and reason_for(one, wanted, given)
	end
	function why.literal(node, named)
		return tables[node] and reason_for(tables[node], named)
	end
	function why.parameters(func, self)
		local shape = functions[func] and solver.shape(functions[func])
		if not shape then
			return nil
		end
		local count = solver.count_params(shape)
		local counted_by = solver.node_of(shape.counted_by)
		local other = counted_by and #counted_by.params + self == count and counted_by
		local node = other or solver.node_of(shape.widest)
		return node and node ~= func and place_at(node, (other and "takes " or "") .. wording.counted(count - self,
			is_call(node) and "argument" or "parameter")) or nil, node, other ~= nil and other ~= func
	end
	function why.callee(node)
		local one = node.type == "Name" and values_of[file.declarations[node]]
		local func = one and solver.node_of(solver.shape(one).counted_by)
		return func and place_at(func, "takes " .. wording.counted(#func.params, "parameter")) or nil, func or nil
	end
	function why.value(node, given)
		node = strip(node)
		local one = node.type == "Name" and values_of[file.declarations[node]]
		return one and reason_for(one, given) or nil
	end
	function why.part(node, part, wanted, given)
		node = strip(node)
		local one = tables[node] or node.type == "Name" and values_of[file.declarations[node]]
		local shape = one and solver.shape(one)
		return shape and shape.kind == "Map" and reason_for(shape[part], wanted, given)
	end

	-- What isn't written and gets things of two kinds has no type. Where something is written, or a parameter says by its
	-- use what it is, the translation reports what doesn't fit.
	function context.conflict(from, to)
		from, to = solver.root(from), solver.root(to)
		if to.is_param or to.is_constant or to.name or solver.shape(to).is_written or to.silent or from.silent
			or solver.shape(to).silent or solver.shape(from).silent then
			return
		end
		local function kind_of(one)
			local kind = solver.shape(one).kind
			return (not kind or kind == "Record" or kind == "Map") and "a table" or kind == "Function" and "a function"
				or kind == "Parameter" and "a value of any type" or wording.a(kind)
		end
		local place, before = solver.place or where(to), solver.shape(to).why
		context.report(place, (place.type == "Return" and "what is returned" or name_of(to)) .. " would be " .. kind_of(to)
			.. " or " .. kind_of(from) .. " here", {
			text = kind_of(from), places = { before and before ~= place and place_at(before, kind_of(to)) or nil } })
		solver.give_up(to)
	end

	-----------------------------------------------------------------------------------------------------------------
	-- What is known at a place in the code

	-- now: { env, ended, frame, loops, chain }. env: { [declaration] = binding }. ended: the path ended before
	--   frame: { func, shape, body }, the function; loops: { leave, continue }[]
	-- A binding is { one, origin, base?, keep? } for a `let`, { one, ref = true, func }, or { thing }. origin: the same as
	-- long as only tests have changed what is known; base: the unknown before them, keep: the cases they left
	local now
	local value, call, statements, function_value

	local new, flow, equal = solver.new, solver.flow, solver.equal

	-- What something is that has no type, after an error that the translation reports.
	local function silent()
		local made = new()
		solver.close(made)
		return made
	end

	local function bound(one)
		return { one = one, origin = {} }
	end

	local function keep_at(map, node, key, one)
		map[node] = map[node] or {}
		local before = map[node][key]
		if before then
			equal(before, one)
		else
			map[node][key] = one
		end
	end

	local function open(node)
		return { node = node, env = now.env, edges = {} }
	end

	-- value?: { one, falsy? }. falsy: only what is false of it
	local function jump(label, handed)
		if not now.ended then
			label.edges[#label.edges + 1] = { env = now.env, value = handed }
		end
		now.ended = true
	end

	-- What is known of a local where paths meet.
	local function join_bindings(bindings, declaration, node)
		local same_origin, all_kept = true, true
		for _, binding in ipairs(bindings) do
			same_origin = same_origin and binding.origin == bindings[1].origin
			all_kept = all_kept and binding.keep ~= nil
		end
		local first = bindings[1]
		if same_origin then
			local base = first.base or first.one
			if not all_kept then
				return { one = base, origin = first.origin }
			end
			local one = new(first.one.place, first.one.label)
			local function keep(case, one_of)
				for _, binding in ipairs(bindings) do
					if binding.keep(case, one_of) then
						return true
					end
				end
				return false
			end
			solver.narrow(base, one, keep)
			return { one = one, origin = first.origin, base = base, keep = keep }
		end
		local one = new(node, declaration.name or "self")
		for _, binding in ipairs(bindings) do
			flow(binding.one, one)
		end
		keep_at(joined, node, declaration, one)
		return bound(one)
	end

	local function are_nil(edges)
		for _, edge in ipairs(edges) do
			if not solver.root(edge.value.one).is_nil then
				return false
			end
		end
		return true
	end

	-- Goes on after a label. Returns the unknown for the values that arrived.
	local function start(label)
		local edges = label.edges
		if #edges == 0 then
			now.env, now.ended = copy(label.env), true
			return new()
		end
		now.ended = false
		local env = copy(#edges == 1 and edges[1].env or label.env)
		if #edges > 1 then
			local differing = {}
			for declaration, before in pairs(label.env) do
				for _, edge in ipairs(edges) do
					if edge.env[declaration] ~= before then
						differing[#differing + 1] = declaration
						break
					end
				end
			end
			table.sort(differing, function(a, b)
				return a.from < b.from
			end)
			for _, declaration in ipairs(differing) do
				local bindings, distinct = {}, false
				for index, edge in ipairs(edges) do
					bindings[index] = edge.env[declaration]
					distinct = distinct or bindings[index] ~= bindings[1]
				end
				env[declaration] = distinct and join_bindings(bindings, declaration, label.node) or bindings[1]
			end
		end
		now.env = env
		local first = edges[1].value
		if not first then
			return nil
		end
		local all_same = true
		for _, edge in ipairs(edges) do
			all_same = all_same and edge.value.one == first.one and not edge.value.falsy
		end
		if all_same or solver.root(first.one).is_nil and are_nil(edges) then
			return first.one
		end
		local one = new(label.node)
		for _, edge in ipairs(edges) do
			if edge.value.falsy then
				solver.falsy(edge.value.one, one)
			else
				flow(edge.value.one, one)
			end
		end
		keep_at(joined, label.node, "value", one)
		return one
	end

	local function start_loop(node)
		local loop = { declarations = {}, ones = {} }
		for declaration in pairs(file.assigned[node]) do
			local binding = now.env[declaration]
			if binding and binding.origin then
				loop.declarations[#loop.declarations + 1] = declaration
			end
		end
		table.sort(loop.declarations, function(a, b)
			return a.from < b.from
		end)
		now.env = copy(now.env)
		for index, declaration in ipairs(loop.declarations) do
			local one = new(node, declaration.name)
			flow(now.env[declaration].one, one)
			keep_at(kept, node, declaration, one)
			loop.ones[index], now.env[declaration] = one, bound(one)
		end
		return loop
	end

	local function next_round(loop)
		if not now.ended then
			for index, declaration in ipairs(loop.declarations) do
				flow(now.env[declaration].one, loop.ones[index])
			end
		end
		now.ended = true
	end

	-----------------------------------------------------------------------------------------------------------------
	-- Names

	local function is_ref(declaration)
		local found = file.locals[declaration]
		return found and found.captured and #found.assigns > 0
	end

	local function bind(declaration, one, written)
		values_of[declaration] = one
		if written then
			local wanted = solver.of(written)
			flow(one, wanted)
			one = wanted
		end
		if is_ref(declaration) then
			local ref = written and one or new(declaration, declaration.name)
			flow(one, ref)
			keep_at(kept, declaration, "ref", ref)
			now.env[declaration] = { one = ref, ref = true, func = now.frame.func }
		else
			now.env[declaration] = bound(one)
		end
	end

	-- As in translate.lua. Entries of tables have a state here.
	local function thing_of(node)
		node = strip(node)
		if node.type == "Name" then
			local declaration = file.declarations[node]
			if type(declaration) == "string" then
				return { kind = "library", name = declaration }
			end
			local binding = now.env[declaration]
			return file.definitions[declaration] or file.tables[declaration] or binding and binding.thing
		elseif node.type == "Index" and not node.safe then
			local object = thing_of(node.object)
			local key = constant_key(node.key)
			if object and object.kind == "table" and object.entries[key] then
				local entry = object.entries[key]
				local state = state_of(entry)
				return state and state.thing or entry
			elseif object and object.kind == "library" and library.tables[object.name] and key then
				return { kind = "library", name = object.name .. "." .. key }
			end
		elseif node.type == "Call" and file.declarations[node.callee] == "require" then
			local other = file.requires[node]
			if not other and node.args[1] and node.args[1].value == "bit" then
				return { kind = "library", name = "bit" }
			end
			return other and other.offer and other.offer.thing
		end
		return nil
	end

	local function binding_of(node)
		node = strip(node)
		return node.type == "Name" and now.env[file.declarations[node]] or nil
	end

	-- What an unknown is for one mention of a generic function or constant.
	local function mention(node, list)
		if mentions[node] then
			for index, one in ipairs(list) do
				equal(mentions[node][index], one)
			end
		else
			mentions[node] = list
		end
	end

	-- A definition, for one use of it.
	local function definition_of(definition, node)
		local state = state_of(definition)
		if not state or not state.one or definition.vararg == "used" then
			return silent()
		elseif state.type_params and #state.type_params > 0 and not state.in_group then
			local one, list = solver.instance(state.one, state.type_params)
			mention(node, list)
			return one
		end
		return state.one
	end

	local function constant_of(constant, node)
		local given, list = {}, {}
		for index, param in ipairs(constant.type_params or {}) do
			given[param] = new(node)
			list[index] = given[param]
			if constant.only then
				solver.choose(given[param])
			end
		end
		if #list > 0 then
			mention(node, list)
		end
		return given
	end

	local function table_of(made)
		if made.class then
			return silent()
		end
		-- What is an entry of this value has one type.
		for _, key in ipairs(made.order) do
			local state = state_of(made.entries[key])
			if state and state.in_group then
				solver.lower(state.one, 0)
			end
		end
		return solver.of(made.type)
	end

	local function thing_value(thing, node)
		if thing.kind == "table" then
			return table_of(thing)
		elseif thing.kind == "value" then
			local state = state_of(thing)
			return state and state.one or silent()
		elseif thing.kind == "function" then
			return definition_of(thing, node)
		end
		local plain = library.constants[thing.name]
		local constant = core.library[thing.name]
		if plain then
			return type(plain) == "number" and NUMBER or STRING
		elseif not constant or library.forms[thing.name] or library.counts_arguments[thing.name] or constant.rest
			or constant.unlimited or constant.callback or constant.iterator then
			return silent()
		end
		return solver.of(core.func(constant.params, constant.results), constant_of(constant, node))
	end

	-----------------------------------------------------------------------------------------------------------------
	-- Calls

	-- All results of a call go to sink(index, one). targets(): the unknowns that this will tell something about
	local function spread(node, sink, targets)
		local get, func, count = call(node, 1)
		if func then
			solver.spread(func, sink, targets, node)
		else
			for index = 1, count do
				sink(index, get(index))
			end
		end
	end

	-- param_of(index) -> the unknown for a parameter, or nothing. targets(first): those from one on
	-- whole?: the call
	local function arguments(nodes, before, param_of, targets, whole)
		local outer = solver.place
		for index, node in ipairs(nodes) do
			local place = before + index
			solver.place, part_of[node] = node, whole
			if index == #nodes and is_call(node) then
				spread(node, function(number, one)
					local param = param_of(place + number - 1)
					if param then
						flow(one, param)
					end
				end, function()
					if targets then
						return targets(place)
					end
					return {}
				end)
			else
				local one, param = value(node), param_of(place)
				if param then
					flow(one, param)
				end
			end
		end
		solver.place = outer
	end

	-- Calls a function with arguments. first?: an unknown before them. Returns the same as `call`
	local function call_unknown(callee, nodes, first, node, want)
		local shape = solver.as_function(callee, node)
		if not shape then
			arguments(nodes, 0, function() end)
			return silent, nil, math.max(want, 1)
		end
		shape.want = math.max(shape.want or 0, want)
		-- What `...` takes is the translation's business.
		local takes = shape.takes_rest
		local function param_of(index)
			return (not takes or index <= takes) and solver.param(solver.root(shape), index) or nil
		end
		if first then
			flow(first, param_of(1))
		end
		arguments(nodes, first and 1 or 0, param_of, function(from)
			return { unpack(solver.root(shape).params, from) }, solver.root(shape)
		end, node)
		return function(index)
			return solver.result(solver.root(shape), index)
		end, shape
	end

	-- Names a table by the field that it is given to.
	local function name_field(item, whole)
		local one = tables[item.value] and solver.root(tables[item.value])
		if one and not one.label then
			one.label, one.in_table = tostring(constant_key(item.key)), file.path .. " " .. whole.from
		end
	end

	local special = {}

	-- given: the unknowns of all parameters. Returns the same as `call`.
	local function results_of_constant(constant, given)
		local list = {}
		for index, result in ipairs(constant.results) do
			list[index] = solver.of(result, given)
		end
		return function(index)
			return list[index] or constant.unlimited and solver.of(constant.unlimited) or silent()
		end, nil, #list
	end

	-- What replaces something in `string.gsub`.
	local function replacement(one)
		solver.add({ owner = one, run = function(op)
			local shape = solver.shape(op.owner)
			if shape.is_table and not shape.kind then
				shape = solver.as_map(op.owner)
			end
			if shape.kind == "Map" then
				equal(shape.key, STRING)
				equal(shape.value, STRING)
			elseif shape.kind == "Function" then
				for index, param in ipairs(shape.params) do
					flow(STRING, param)
					solver.suggest(shape.param_slots[index], index > 1)
				end
				flow(solver.result(shape, 1), STRING)
			end
			return shape.kind ~= nil
		end })
	end

	-- first?: an unknown before the arguments, for a method of a String
	local function call_library(name, nodes, first, node, want)
		if special[name] then
			return special[name](nodes, node)
		elseif name == "assert" and #nodes == 1 and is_call(nodes[1]) then
			-- It gives what it gets, and as many.
			return call(nodes[1], want)
		end
		local before = first and 1 or 0
		local forms = library.forms[name]
		local is_gsub = name == "string.gsub"
		local constant = core.library[is_gsub and "string.gsub/String" or forms and forms[before + #nodes] or name]
		if not constant or library.instead[name] then
			arguments(nodes, 0, function() end)
			return silent, nil, math.max(want, 1)
		end
		local given, params = constant_of(constant, node), {}
		local function param_of(index)
			local param = constant.params[index] or constant.rest
			if is_gsub and index == 3 then
				params[index] = params[index] or new(node)
			elseif type(param) == "table" then
				params[index] = params[index] or solver.of(param, given)
			end
			return params[index]
		end
		if first then
			flow(first, param_of(1))
		end
		arguments(nodes, before, param_of, function(from)
			local list = {}
			for index = from, #constant.params do
				list[#list + 1] = param_of(index)
			end
			return list
		end, node)
		if is_gsub and params[3] then
			replacement(params[3])
		end
		return results_of_constant(constant, given)
	end

	function special.error(nodes)
		arguments(nodes, 0, function(index)
			return index == 1 and STRING or NUMBER
		end)
		now.ended = true
		return new, nil, 1
	end

	function special.require(_, node)
		local other = file.requires[node]
		local export = other and other.offer
		local one = export and (export.thing and thing_value(export.thing, node) or solver.import(export.one)) or silent()
		return function()
			return one
		end, nil, 1
	end

	function special.weak_map(_, node)
		local made = tables[node] or solver.map()
		tables[node] = made
		return function()
			return made
		end, nil, 1
	end

	function special.texts(nodes)
		arguments(nodes, 0, function() end)
		return function()
			return solver.of(core.library.texts.results[1])
		end, nil, 1
	end

	function special.finally(nodes, node)
		local after, what = nodes[1] and value(nodes[1]) or silent(), nodes[2] and value(nodes[2]) or silent()
		solver.add({ owner = after, run = function(op)
			local shape = solver.shape(op.owner)
			if shape.kind == "Function" then
				flow(what, solver.param(shape, 1))
				equal(solver.param(shape, 2), STRING)
				solver.suggest(shape.param_slots[2], true)
			end
			return shape.kind ~= nil
		end })
		for index = 3, #nodes do
			value(nodes[index])
		end
		return silent, nil, 1
	end

	-- The result has the type of the object.
	local function wrap(nodes, is_deep)
		local object = nodes[1] and value(nodes[1]) or silent()
		for index = 2, #nodes do
			local node = nodes[index]
			if index == 2 and node.type == "Function" then
				local one = functions[node] or solver.func(node)
				local shape, before = solver.shape(one), is_deep and 1 or 0
				if is_deep then
					equal(solver.param(shape, 1), BOOLEAN)
				end
				equal(solver.param(shape, before + 1), STRING)
				equal(solver.param(shape, before + 2), silent())
				function_value(node, one)
			elseif index == 3 and node.type == "Table" then
				for _, item in ipairs(node.items) do
					local key = item.key and constant_key(item.key)
					if item.value.type == "Function" and key ~= nil then
						local one = value(item.value)
						solver.replace(object, key, one, item, function(name)
							return wrapping.self_type(file.self_types, item.value, name)
						end)
					elseif item.value.type ~= "Name" then
						value(item.value)
					end
				end
			else
				value(node)
			end
		end
		return function()
			return object
		end, nil, 1
	end
	function special.caretaker(nodes)
		return wrap(nodes, false)
	end
	function special.membrane(nodes)
		return wrap(nodes, true)
	end

	for _, name in ipairs({ "ipairs", "pairs", "string.gmatch" }) do
		special[name] = function(nodes)
			arguments(nodes, 0, function() end)
			return silent, nil, 1
		end
	end

	function special.setmetatable(nodes)
		local literal, class = nodes[1], nodes[2] and thing_of(nodes[2])
		if #nodes ~= 2 or literal.type ~= "Table" or not class or class.kind ~= "table" or not class.class
			or class.file ~= file then
			if literal and literal.type == "Table" and not tables[literal] then
				tables[literal] = silent()
				for _, item in ipairs(literal.items) do
					value(item.value)
				end
			else
				arguments(nodes, 0, function() end)
			end
			local declaration = nodes[2] and nodes[2].type == "Name" and file.declarations[nodes[2]]
			if now.env[declaration] and now.env[declaration].one then
				used_as_class[#used_as_class + 1] = now.env[declaration].one
			end
			return silent, nil, 1
		end
		for _, item in ipairs(literal.items) do
			local one, key = value(item.value), item.key and constant_key(item.key)
			if key ~= nil then
				name_field(item, literal)
			end
			local part = key and context.part(class.type, key)
			if part then
				flow(one, part)
			end
		end
		return function()
			return solver.of(class.type)
		end, nil, 1
	end

	local for_names = {}  -- [MethodCall]: how many names a `for` has for what this gives

	-- The method of a String.
	function context.string_method(op, callee)
		local shape, node = solver.shape(callee), op.node
		if op.key == "gmatch" then
			local made = solver.func(node)
			local iterator = solver.shape(made)
			for index = 1, for_names[node] or 1 do
				flow(solver.result(iterator, index), STRING)
			end
			solver.set_count(iterator, for_names[node] or 1)
			equal(solver.result(shape, 1), made)
			solver.set_count(shape, 1)
			return
		end
		local name = "string." .. op.key
		local forms = library.forms[name]
		local is_gsub = op.key == "gsub"
		local constant = core.library[is_gsub and "string.gsub/String" or forms and forms[1 + #node.args] or name]
		if not constant or library.instead[name] then
			solver.silence(shape.results)
			return
		end
		for index, one in ipairs({ unpack(shape.params) }) do
			local param = constant.params[index + 1] or constant.rest
			if is_gsub and index == 2 then
				replacement(one)
			elseif type(param) == "table" then
				flow(one, solver.of(param))
			end
		end
		local count = math.max(#constant.results, constant.unlimited and shape.want or 0)
		for index = 1, count do
			equal(solver.result(solver.root(shape), index), solver.of(constant.results[index] or constant.unlimited))
		end
		solver.set_count(shape, count)
	end

	local function method_call(node, want)
		local name = node.method.value
		local thing = thing_of(node.object)
		if thing and thing.kind == "library" and library.tables[thing.name] then
			arguments(node.args, 0, function() end)
			return silent, nil, math.max(want, 1)
		elseif thing and thing.kind == "table" and not thing.class and not node.safe then
			local entry = thing.entries[name]
			if entry and entry.kind == "function" then
				return call_unknown(definition_of(entry, node), node.args, table_of(thing), node, want)
			end
		end
		local object = value(node.object)
		if solver.shape(object).kind == "String" and name ~= "gmatch" then
			return call_library("string." .. name, node.args, object, node, want)
		end
		local callee = solver.func(node)
		local get, shape = call_unknown(callee, node.args, nil, node, want)
		solver.method(object, name, callee, node)
		return get, shape
	end

	-- A call. want: how many results are waited for. Returns get(index) -> unknown, and the shape of the function, or the
	-- number of results if there is none.
	function call(node, want)
		if node.type == "MethodCall" then
			return method_call(node, want)
		end
		local thing = not node.safe and thing_of(node.callee)
		if thing and thing.kind == "library" then
			return call_library(thing.name, node.args, nil, node, want)
		elseif thing and thing.kind == "function" then
			return call_unknown(definition_of(thing, node), node.args, nil, node, want)
		end
		return call_unknown(value(node.callee), node.args, nil, node, want)
	end

	-----------------------------------------------------------------------------------------------------------------
	-- Tests

	-- yes, no: { label, keep?, one? }. keep: hands on the value that is tested; one: hands on that
	local test

	local function arrive(way, one, falsy)
		jump(way.label, way.keep and { one = one, falsy = falsy } or way.one and { one = way.one } or nil)
	end

	local function flipped(way)
		return { label = way.label, one = (way.keep or way.one) and (way.one or BOOLEAN) }
	end

	-- What a test of the tag of a local leaves of it.
	local function narrow(declaration, node, keep)
		local binding = now.env[declaration]
		local one = new(node, declaration.name or "self")
		solver.narrow(binding.one, one, keep)
		local before = binding.keep
		now.env = copy(now.env)
		now.env[declaration] = { one = one, origin = binding.origin, base = binding.base or binding.one,
			keep = before and function(case, one_of)
				return before(case, one_of) and keep(case, one_of)
			end or keep }
	end

	local function both_ways(yes, no, one)
		local env, ended = now.env, now.ended
		arrive(no, one, true)
		now.env, now.ended = env, ended
		arrive(yes, one)
	end

	function test(node, yes, no)
		node = strip(node)
		if node.type == "Unary" and node.op == "not" then
			test(node.operand, flipped(no), flipped(yes))
			return
		elseif node.type == "Binary" and (node.op == "and" or node.op == "or") then
			local middle = open(node)
			if node.op == "and" then
				test(node.left, { label = middle }, no)
			else
				test(node.left, yes, { label = middle })
			end
			start(middle)
			test(node.right, yes, no)
			return
		elseif node.type == "Binary" and (node.op == "==" or node.op == "~=") then
			yes, no = flipped(yes), flipped(no)
			if node.left.type == "Nil" or node.right.type == "Nil" then
				value(node.left.type == "Nil" and node.right or node.left)
				both_ways(yes, no, BOOLEAN)
				return
			end
			local left = strip(node.left)
			local key = left.type == "Index" and not left.safe and node.right.type == "String" and constant_key(left.key)
			local binding = key and binding_of(left.object)
			local one = value(node.left)
			if binding and binding.origin then
				local declaration, tag = file.declarations[strip(left.object)], node.right.value
				flow(one, STRING)
				local function is_equal(case, one_of)
					return not core.is_tag(one_of, key) or case.parts[key].value == tag
				end
				local function is_different(case, one_of)
					return not core.is_tag(one_of, key) or case.parts[key].value ~= tag
				end
				local env, ended = now.env, now.ended
				for index, way in ipairs({ yes, no }) do
					now.env, now.ended = env, ended
					narrow(declaration, node.left, (index == 1) == (node.op == "==") and is_equal or is_different)
					arrive(way, BOOLEAN)
				end
				return
			end
			-- Both are of one type, but neither has to be the other's.
			solver.same_shape(one, value(node.right))
			both_ways(yes, no, BOOLEAN)
			return
		end
		both_ways(yes, no, value(node))
	end

	local function tested_value(node)
		local label = open(node)
		test(node, { label = label, keep = true }, { label = label, keep = true })
		return start(label)
	end

	-----------------------------------------------------------------------------------------------------------------
	-- Expressions

	local COMPARISON = { ["<"] = true, ["<="] = true, [">"] = true, [">="] = true }

	-- node: that of the object
	local function computed_entry(object, key, node)
		local shape = solver.as_map(object, node)
		if not shape then
			return silent()
		end
		flow(key, shape.key)
		return solver.root(shape).value
	end

	local function read_index(node)
		local thing = thing_of(node)
		if thing then
			return thing_value(thing, node)
		end
		local owner = thing_of(node.object)
		if owner and owner.kind == "table" then
			return silent()
		end
		local object, key = value(node.object), constant_key(node.key)
		if key == nil then
			return computed_entry(object, value(node.key), node.object)
		end
		local one = new(node, node.key.type == "String" and node.object.type == "Name" and node.object.name .. "." .. key or nil)
		solver.read(object, key, one)
		return one
	end

	local function table_value(node)
		local one = tables[node] or new(node)
		tables[node] = one
		local computed = false
		for _, item in ipairs(node.items) do
			computed = computed or item.key ~= nil and constant_key(item.key) == nil
		end
		local shape = computed and solver.as_map(one, node)
		local items, position = {}, 0
		local function add(key, key_one, given, item)
			if shape then
				flow(key_one, shape.key)
				flow(given, shape.value)
			else
				items[#items + 1] = { key = key, value = given, node = item, tag = item.value.type == "String" and item.value.value }
			end
		end
		for index, item in ipairs(node.items) do
			if item.key then
				local key = constant_key(item.key)
				add(key, key == nil and value(item.key) or type(key) == "number" and NUMBER or STRING, value(item.value), item)
				if key ~= nil then
					name_field(item, node)
				end
			elseif index == #node.items and is_call(item.value) then
				local first = position
				spread(item.value, function(number, given)
					if not items.done then
						add(first + number, NUMBER, given, item)
					elseif solver.shape(one).kind == "Map" then
						flow(given, solver.shape(one).value)
					end
				end, function()
					local shape = solver.shape(one)
					return shape.kind == "Map" and { shape.value } or {}, shape
				end)
			else
				position = position + 1
				add(position, NUMBER, value(item.value), item)
			end
		end
		items.done = true
		if not shape then
			solver.literal(one, items, node)
		end
		return one
	end

	local function binary(node)
		local op = node.op
		if op == "and" or op == "or" or op == "==" or op == "~=" then
			return tested_value(node)
		elseif op == "??" then
			local label = open(node)
			local left = value(node.left)
			local env, ended = now.env, now.ended
			jump(label, { one = left })
			now.env, now.ended = env, ended
			local right = value(node.right)
			jump(label, { one = right })
			return start(label)
		end
		local left, right = value(node.left), value(node.right)
		if COMPARISON[op] then
			solver.same_shape(left, right)
			solver.choose(left)
			return BOOLEAN
		elseif op == ".." then
			solver.choose(left)
			solver.choose(right)
			return STRING
		end
		solver.place, part_of[node.left] = node.left, node
		flow(left, NUMBER)
		solver.place, part_of[node.right] = node.right, node
		flow(right, NUMBER)
		return NUMBER
	end

	local expressions = {
		Nil = solver.nothing,
		True = function()
			return BOOLEAN
		end,
		False = function()
			return BOOLEAN
		end,
		String = function()
			return STRING
		end,
		Number = function()
			return NUMBER
		end,
		Vararg = silent,
		Name = function(node)
			local thing = thing_of(node)
			if thing then
				return thing_value(thing, node)
			end
			local binding = binding_of(node)
			return binding and binding.one or silent()
		end,
		Paren = function(node)
			return value(node.expr)
		end,
		Function = function(node)
			local one = functions[node] or solver.func(node)
			function_value(node, one)
			return one
		end,
		Table = table_value,
		Index = read_index,
		Chain = function(node)
			return value(node.expr)
		end,
		Ternary = function(node)
			local done, no, yes = open(node), open(node), open(node)
			test(node.test, { label = yes }, { label = no })
			start(yes)
			jump(done, { one = value(node.yes) })
			start(no)
			jump(done, { one = value(node.no) })
			return start(done)
		end,
		Binary = binary,
		Unary = function(node)
			if node.op == "not" then
				return tested_value(node)
			end
			local one = value(node.operand)
			if node.op == "#" then
				solver.length(one)
			else
				solver.place, part_of[node.operand] = node.operand, node
				flow(one, NUMBER)
			end
			return NUMBER
		end,
	}

	-- The first value of an expression.
	function value(node)
		local outer = solver.place
		solver.place = node
		local one = is_call(node) and (call(node, 1))(1) or not is_call(node) and expressions[node.type](node)
		solver.place = outer
		return one
	end

	-- The values of a list, as many as are wanted.
	local function values(nodes, count)
		local list = {}
		for index, node in ipairs(nodes) do
			local inner = node.type == "Chain" and node.expr or node
			if index == #nodes and is_call(inner) and count >= index then
				local get = call(inner, count - index + 1)
				for number = 1, count - index + 1 do
					list[index + number - 1] = get(number)
				end
			else
				list[index] = value(node)
			end
		end
		return list
	end

	-----------------------------------------------------------------------------------------------------------------
	-- Functions

	-- What the annotations say about the type of a function.
	local function written_type(definition)
		local written = definition and file.written_functions[definition]
		local wanted = written and file.reader.read(written)
		return wanted and wanted.kind == "Function" and wanted or nil
	end

	-- Goes through a function whose type is `one`. definition?: when it is one
	function function_value(node, one, definition)
		functions[node] = one
		local method = definition and definition.method and definition.node
		local shape = solver.as_function(one, node)
		local ids = method and { method } or {}
		for _, param in ipairs(node.params) do
			ids[#ids + 1] = param
		end
		local written = written_type(definition)
		-- No place in the code is why something has a type that is written.
		local place = solver.place
		solver.place = nil
		if written and #written.params == #ids then
			equal(one, solver.of(written))
		end
		if definition and definition.expected then
			definition.expected(one)
		end
		shape = solver.shape(one)
		if method then
			equal(solver.of(definition.table.type), solver.param(shape, 1))
		end
		local types = file.written_params(node.body)
		for index, id in ipairs(ids) do
			local type_written = types[id] and file.reader.read(types[id])
			if type_written then
				equal(solver.param(shape, index), solver.of(type_written))
				solver.fix(shape.param_slots[index], type_written.kind == "Optional")
			end
		end
		solver.place = place
		local outer = now
		local body = { returns = {}, closed = false }
		now = { env = copy(outer.env), ended = false, frame = { func = node, shape = shape, body = body }, loops = {} }
		for index, id in ipairs(ids) do
			local param = solver.param(shape, index)
			local first = solver.root(param)
			first.place, first.label = first.place or id, first.label or id.name or "self"
			bind(id, param)
		end
		shape = solver.root(shape)
		if not shape.nparams or shape.counted_by and not shape.is_exported and #ids > shape.nparams then
			shape.nparams, shape.counted_by = #ids, solver.keep_reason(node)
		end
		shape.is_defined = shape.is_defined or definition ~= nil
		statements(node.body)
		body.closed = true
		solver.count(now.frame.shape, body, not definition)
		now = outer
	end

	-- What `return` gives, to the results of the function.
	local function give_results(nodes, node)
		local shape, returns = now.frame.shape, now.frame.body.returns
		local found = { count = #nodes, node = node }
		for index, one in ipairs(nodes) do
			if index == #nodes and one.type == "Vararg" then
				-- How many these are is no part of the number of results.
				found.count = index - 1
			elseif index == #nodes and is_call(one) then
				local get, func, count = call(one, #nodes == 1 and 0 or 1)
				local function sink(number, given)
					flow(given, solver.result(solver.root(shape), index + number - 1))
				end
				found.count = index - 1
				if func then
					found.func = func
					solver.spread(func, sink, function()
						return { unpack(solver.root(shape).results, index) }, solver.root(shape)
					end, one)
				else
					found.count = index - 1 + count
					for number = 1, count do
						sink(number, get(number))
					end
				end
			else
				flow(value(one), solver.result(solver.root(shape), index))
			end
		end
		returns[#returns + 1] = found
	end

	-- Goes through the definitions of a group, and finds what they are generic in.
	local function place(group)
		local since, list = solver.mark(), {}
		solver.level = solver.level + 1
		for _, definition in ipairs(group) do
			local state = states[definition] or {}
			states[definition] = state
			state.one, state.in_group = state.one or solver.func(definition.func), true
			if definition.func.vararg then
				solver.shape(state.one).takes_rest = #definition.func.params + (definition.method and 1 or 0)
			end
			if definition.method then
				solver.lower(state.one, solver.level - 1)
			end
			list[#list + 1] = state.one
		end
		local ended = now.ended
		for _, definition in ipairs(group) do
			function_value(definition.func, states[definition].one, definition)
		end
		now.ended = ended
		solver.level = solver.level - 1
		local type_params = solver.generalize(list, since)
		for _, definition in ipairs(group) do
			states[definition].type_params, states[definition].in_group = type_params, nil
		end
	end

	-----------------------------------------------------------------------------------------------------------------
	-- Statements

	-- Returns what takes a value for a target.
	local function target_of(node)
		if node.type == "Name" then
			local declaration = file.declarations[node]
			return function(one)
				local binding = now.env[declaration]
				if binding and binding.ref then
					flow(one, binding.one)
				elseif binding and binding.origin then
					now.env = copy(now.env)
					now.env[declaration] = bound(one)
				end
			end
		end
		local owner = thing_of(node.object)
		if owner and owner.kind ~= "value" then
			return function() end
		end
		local object, key = value(node.object), constant_key(node.key)
		if key ~= nil then
			return function(one)
				local outer = solver.place
				solver.place = node
				solver.write(object, key, one)
				solver.place = outer
			end
		end
		local entry = computed_entry(object, value(node.key), node.object)
		return function(one)
			flow(one, entry)
		end
	end

	local function assign(targets, value_nodes)
		local places = {}
		for index, target in ipairs(targets) do
			places[index] = target_of(target.type == "Chain" and target.expr or target)
		end
		local given = values(value_nodes, #targets)
		for index = #targets, 1, -1 do
			places[index](given[index] or solver.nothing(targets[index]))
		end
	end

	local function is_own_thing(thing)
		return thing and thing.kind ~= "value" and not (thing.kind == "library" and library.constants[thing.name])
	end

	local function define_entry(entry, node)
		local thing = thing_of(node)
		local state = {}
		if is_own_thing(thing) then
			state.thing = thing
			local other = state_of(thing)
			if thing.kind == "function" and #(other and other.type_params or {}) == 0
				or thing.kind == "table" and not thing.class
				or thing.kind == "library" and core.library[thing.name] and not core.library[thing.name].type_params then
				state.one = thing_value(thing, node)
			end
		else
			state.one = value(node)
		end
		states[entry] = state
	end

	local function defined_entry(target)
		local made = target.type == "Index" and target.object.type == "Name"
			and file.tables[file.declarations[target.object]]
		local entry = made and made.entries[constant_key(target.key)]
		return entry and entry.target == target and entry, made
	end

	-- Whether an assignment to this makes a definition or a class.
	local function is_defined_elsewhere(target)
		local entry, made = defined_entry(target)
		return entry and entry.kind == "function" or made and tostring(constant_key(target.key)):sub(1, 2) == "__"
			or target.type == "Name" and file.definitions[file.declarations[target]] ~= nil
	end

	local function loop_body(list, continue, leave)
		now.loops[#now.loops + 1] = { continue = continue, leave = leave }
		statements(list)
		now.loops[#now.loops] = nil
	end

	local function in_loop(node, body)
		local leave = open(node)
		local loop = start_loop(node)
		body(leave, loop, function()
			next_round(loop)
		end)
		start(leave)
	end

	-- Goes from here to a label, and on.
	local function maybe_jump(label)
		local env, ended = now.env, now.ended
		jump(label)
		now.env, now.ended = env, ended
	end

	local function each_round(node, bindings)
		in_loop(node, function(leave, _, continue)
			maybe_jump(leave)
			now.env = copy(now.env)
			for index, var in ipairs(node.vars or { node.var }) do
				bind(var, bindings[index] or new(var))
			end
			loop_body(node.body, continue, leave)
			continue()
		end)
	end

	local function generic_for(node)
		local source = strip(node.values[1])
		local thing = source.type == "Call" and thing_of(source.callee)
		local kind = thing and thing.kind == "library" and thing.name
		if kind == "ipairs" or kind == "pairs" then
			local found = source.args[1] and value(source.args[1]) or silent()
			if source.args[1] then
				solver.place, part_of[source.args[1]] = source.args[1], source
			end
			local shape = solver.as_map(found, source.args[1])
			solver.place = node
			if not shape then
				each_round(node, { silent(), silent() })
				return
			end
			if kind == "ipairs" then
				equal(shape.key, solver.number())
				shape = solver.root(shape)
			end
			each_round(node, { shape.key, shape.value })
			return
		elseif kind == "string.gmatch" then
			arguments(source.args, 0, function()
				return STRING
			end)
			local texts = {}
			for index in ipairs(node.vars) do
				texts[index] = STRING
			end
			each_round(node, texts)
			return
		end
		if source.type == "MethodCall" and source.method.value == "gmatch" then
			for_names[source] = #node.vars
		end
		local get = call_unknown(value(source), {}, nil, source, #node.vars)
		local given = {}
		for index in ipairs(node.vars) do
			given[index] = get(index)
		end
		each_round(node, given)
	end

	local statement_of = {
		Annotation = function(node)
			for _, fact in ipairs(file.facts[node]) do
				local target = fact.op == "is" and fact.target
				local declaration = target and target.type == "Name" and file.declarations[target]
				local binding = declaration and now.env[declaration]
				local wanted = binding and not binding.thing and file.reader.read(fact.type)
				if wanted then
					local one = solver.of(wanted)
					if binding.ref then
						equal(binding.one, one)
					else
						flow(binding.one, one)
						now.env = copy(now.env)
						now.env[declaration] = bound(one)
					end
				end
			end
		end,
		Local = function(node, list, index)
			if file.tables[node.names[1]] then
				return
			end
			local written, things, plain = {}, {}, true
			for position, id in ipairs(node.names) do
				local found = file.written_after(list, index, id)
				written[position] = found and file.reader.read(found) or nil
				local one = node.values[position]
				if one and #file.locals[id].assigns == 0 and not written[position] then
					local thing = thing_of(one)
					if is_own_thing(thing) then
						things[position], plain = thing, false
					end
				end
			end
			local given = {}
			if plain then
				given = values(node.values, #node.names)
			else
				for position, one in ipairs(node.values) do
					if not things[position] then
						local rest = values({ one }, position == #node.values and math.max(#node.names - position + 1, 1) or 1)
						for place, found in ipairs(rest) do
							given[position + place - 1] = found
						end
					end
				end
			end
			now.env = copy(now.env)
			for position, id in ipairs(node.names) do
				if things[position] then
					now.env[id] = { thing = things[position] }
				elseif not file.definitions[id] then
					local one = given[position] or solver.nothing(id)
					local first = solver.root(one)
					first.label = first.label or id.name
					bind(id, one, written[position])
				end
			end
		end,
		LocalFunction = function(node)
			if not file.definitions[node.name] then
				now.env = copy(now.env)
				bind(node.name, solver.nothing(node.name))
				local one = functions[node.func] or solver.func(node.func)
				function_value(node.func, one)
				local binding = now.env[node.name]
				if binding.ref then
					flow(one, binding.one)
				else
					now.env[node.name] = bound(one)
				end
			end
		end,
		FunctionDecl = function(node)
			if is_defined_elsewhere(node.target) then
				return
			elseif node.method then
				function_value(node.func, solver.func(node.func))
				return
			end
			assign({ node.target }, { node.func })
		end,
		Assign = function(node)
			local target = node.targets[1]
			local entry = defined_entry(target)
			if entry and entry.kind == "value" then
				define_entry(entry, node.values[1])
			elseif not is_defined_elsewhere(target) then
				assign(node.targets, node.values)
			end
		end,
		CompoundAssign = function(node)
			local target = node.target.type == "Chain" and node.target.expr or node.target
			local place = target_of(target)
			local before, one = value(target), value(node.value)
			if node.op == ".." then
				solver.choose(before)
				solver.choose(one)
				place(STRING)
			else
				flow(before, NUMBER)
				flow(one, NUMBER)
				place(NUMBER)
			end
		end,
		CallStatement = function(node)
			call(node.call.type == "Chain" and node.call.expr or node.call, 0)
		end,
		Do = function(node)
			statements(node.body)
		end,
		While = function(node)
			in_loop(node, function(leave, _, continue)
				local go_on = open(node)
				test(node.test, { label = go_on }, { label = leave })
				start(go_on)
				loop_body(node.body, continue, leave)
				continue()
			end)
		end,
		Repeat = function(node)
			in_loop(node, function(leave, loop)
				local function continue()
					local again = open(node)
					test(node.test, { label = leave }, { label = again })
					start(again)
					next_round(loop)
				end
				loop_body(node.body, continue, leave)
				continue()
			end)
		end,
		If = function(node)
			local done = open(node)
			for _, clause in ipairs(node.clauses) do
				local no, yes = open(clause), open(clause)
				test(clause.test, { label = yes }, { label = no })
				start(yes)
				statements(clause.body)
				jump(done)
				start(no)
			end
			if node.orelse then
				statements(node.orelse)
			end
			jump(done)
			start(done)
		end,
		NumericFor = function(node)
			for _, one in ipairs({ node.start, node.limit, node.step }) do
				local given = value(one)
				solver.place, part_of[one] = one, node
				flow(given, NUMBER)
			end
			solver.place = node
			each_round(node, { NUMBER })
		end,
		GenericFor = function(node)
			if #node.values == 1 then
				generic_for(node)
			end
		end,
		Return = function(node)
			local thing = now.frame.is_file and node.values[1] and thing_of(node.values[1])
			if is_own_thing(thing) then
				now.frame.thing = thing
			else
				give_results(node.values, node)
			end
			now.ended = true
		end,
		Break = function()
			jump(now.loops[#now.loops].leave)
		end,
		Continue = function()
			now.loops[#now.loops].continue()
			now.ended = true
		end,
		Goto = function() end,
		Label = function() end,
	}

	function statements(list)
		local places = file.placed[list] or {}
		for index, node in ipairs(list) do
			solver.place = node
			statement_of[node.type](node, list, index)
			for _, group in ipairs(places[index] or {}) do
				place(group)
			end
		end
	end

	-----------------------------------------------------------------------------------------------------------------
	-- Files

	-- Makes the parts of the classes, and tells the entries of tables what those they extend say.
	local function prepare()
		for _, made in ipairs(file.tables_in_order) do
			fields[made] = {}
			for _, key in ipairs(made.class and made.fields or {}) do
				local one = new(made.field_at[key] or made.id, made.name .. "." .. tostring(key))
				one.class, fields[made][key] = made.name, one
				fields_by_key[key] = fields_by_key[key] or {}
				table.insert(fields_by_key[key], one)
			end
			for _, key in ipairs(made.class and made.order or {}) do
				local entry = made.entries[key]
				if entry.method then
					local one, bound_one = solver.func(entry.func), solver.func(entry.func)
					states[entry] = { one = one, bound = bound_one }
					solver.param(solver.shape(one), #entry.func.params + 1)
					solver.shape(bound_one).nparams = #entry.func.params
					solver.partial(solver.shape(one), solver.shape(bound_one))
				end
			end
		end
		for _, made in ipairs(file.tables_in_order) do
			for _, key in ipairs(made.order) do
				local entry = made.entries[key]
				for _, parent in ipairs(entry.kind == "function" and parents[made.type] or {}) do
					function entry.expected(one)
						local part, how = context.part(parent, key)
						if part and how == "method" and entry.method then
							solver.write_count(solver.shape(one), solver.shape(part).nresults)
							if states[entry].bound then
								equal(states[entry].bound, part)
							else
								solver.partial(solver.shape(one), solver.shape(part))
							end
						elseif part and (how == "entry" or how == "field") then
							equal(one, part)
						end
					end
				end
			end
		end
	end

	-- What importers can use: whatever is still open there could be filled in by them.
	local function check_exports()
		local seen, waiting = {}, {}
		local function add(one)
			if one then
				waiting[#waiting + 1] = one
			end
		end
		local function add_type(name)
			local made = name.made
			if seen[name] or not made or made.file ~= file then
				return
			end
			seen[name] = true
			for _, key in ipairs(made.class and made.fields or {}) do
				add((context.part(name, key)))
			end
			for _, key in ipairs(made.order) do
				local state = states[made.entries[key]]
				add(state and state.one)
				if state and state.thing and state.thing.kind == "table" then
					add_type(state.thing.type)
				end
			end
		end
		local export = found.export
		if export.thing and export.thing.kind == "table" then
			add_type(export.thing.type)
		elseif export.thing and export.thing.kind == "function" then
			local state = state_of(export.thing)
			add(state and state.one)
		end
		add(export.one)
		local open_ones = {}
		while #waiting > 0 do
			solver.each_part(table.remove(waiting), function(one)
				solver.export(one)
				if one.name and not seen[one.name] then
					for _, case in ipairs(one.name.kind == "OneOf" and one.name.cases or { one.name }) do
						add_type(case)
					end
				elseif solver.is_open(one) then
					open_ones[#open_ones + 1] = one
				elseif not solver.shape(one).kind then
					solver.close(one)
				end
			end)
		end
		table.sort(open_ones, function(a, b)
			return where(a).from < where(b).from
		end)
		for _, one in ipairs(open_ones) do
			if solver.is_open(one) then
				local is_param = one.label and one.place and one.place.type == "Id"
				context.report(where(one), "nothing says what " .. name_of(one) .. " is, and other files can use it", {
					text = is_param and "write it: --: is(" .. one.label .. ", ...)" or nil })
				solver.close(one)
			end
		end
	end

	local function walk_file()
		prepare()
		local whole = solver.func(file.chunk)
		functions[file.chunk] = whole
		local shape = solver.shape(whole)
		local body = { returns = {}, closed = false }
		now = { env = {}, ended = false, loops = {}, frame = { func = file.chunk, shape = shape, body = body,
			is_file = locals.returns_at_end(file.chunk) } }
		statements(file.chunk.body)
		body.closed = true
		solver.count(shape, body)
		found.export = { thing = now.frame.thing, one = not now.frame.thing
			and (#body.returns > 0 and solver.result(shape, 1) or BOOLEAN) or nil }
		solver.solve()
		check_exports()
		solver.finish()
	end
	walk_file()

	-----------------------------------------------------------------------------------------------------------------
	-- Answers

	local roles = {}

	roles["function"] = function(node)
		return functions[node] and solver.signature(functions[node])
	end
	function roles.type_params(_, definition)
		return states[definition] and states[definition].type_params
	end
	function roles.type_args(node)
		local list = {}
		for index, one in ipairs(mentions[node] or {}) do
			list[index] = not solver.is_open(one) and solver.type_of(one) or false
		end
		return list
	end
	function roles.table(node)
		return tables[node] and solver.type_of(tables[node])
	end
	function roles.joined(node, key)
		local one = joined[node] and joined[node][key]
		return one and solver.type_of(one)
	end
	function roles.kept(node, key)
		local one = fields[node] and fields[node][key] or kept[node] and kept[node][key]
		if functions[node] and not one then
			one = solver.result(solver.shape(functions[node]), key)
		end
		return one and solver.type_of(one)
	end

	function found.find(role, node, key)
		return roles[role] and roles[role](node, key)
	end
	found.raise, found.is_raised, found.follow, found.keep = solver.raise, solver.is_raised, solver.follow, solver.keep
	found.outdate = solver.outdate

	found.give = {
		offer = function()
			return { thing = found.export.thing, one = found.export.one and solver.give(found.export.one) }
		end,
		state = function(thing)
			local state = states[thing]
			return state and { one = state.one and solver.give(state.one), bound = state.bound and solver.give(state.bound),
				type_params = state.type_params, thing = state.thing } or nil
		end,
		field = function(made, key)
			return fields[made][key] and solver.give(fields[made][key])
		end,
	}
	return found
end
