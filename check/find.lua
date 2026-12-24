-- The types that a program doesn't write: section 5 of docs/types.md. This goes through the code and tells solve.lua
-- what it says; which paths there are and what a name leads to is as in translate.lua. What can be missing isn't
-- found here but by the translation, which marks it in the `slots` of parameters and results.
--
-- find_names(tools) -> find, raise. tools:
--   files: all files, prepared by translate.lua. mains: the paths of those that are run
--   parents: { [Named] = { [Named] = true } }, by `extends`. classes: { [Named] = table of locals.lua }
--   converts(a, b): whether a type goes where the other is wanted. unknown: the type for what has none after an error
--   file(): the file that is translated. report(file, node, message)
-- find(role, node, file, key): see unwritten.lua
-- raise(slot, only_ask): says that `nil` may be where this slot is, a parameter or result of a function type. Returns
--   whether that is possible, which it isn't if the type is written or belongs to another file, and whether it is new
local core = require("core")
local library = require("library")
local locals = require("locals")
local solve = require("solve")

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

-- "'a', 'b' and 'c'"
local function in_words(list, word)
	return #list < 2 and list[1] or table.concat(list, ", ", 1, #list - 1) .. " " .. word .. " " .. list[#list]
end

return function(tools)
	local parents, classes = tools.parents, tools.classes
	local solver
	-- The file that is gone through, or nothing once the translation has started.
	local walked
	-- What was found for nodes: functions, tables and values are unknowns of solve.lua.
	local functions, tables, joined, kept, mentions = {}, {}, {}, {}, {}
	local states = {}  -- [definition or entry]: { one?, bound?, type_params?, in_group?, thing? }
	local fields = {}  -- [class]: { [key] = unknown }
	local parts = {}   -- [Named]: { [key] = unknown }
	local exports = {} -- [file]: { thing?, one? }
	local scopes = {}  -- [file]: the types that are in scope

	-----------------------------------------------------------------------------------------------------------------
	-- What the solver asks

	local context = { converts = tools.converts, failed = tools.unknown }

	function context.file()
		return walked or tools.file()
	end
	function context.report(node, message)
		tools.report(context.file(), node or context.file().chunk, message)
	end
	function context.can_be_literal(name)
		if classes[name] then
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
		local made = classes[name]
		if not made then
			local part = name.parts[key]
			if not part then
				return nil
			end
			parts[name] = parts[name] or {}
			parts[name][key] = parts[name][key] or (part.how == "tag" and solver.string() or solver.of(part.type))
			return parts[name][key], part.how
		elseif made.class then
			for parent in pairs(parents[name] or {}) do
				local part, how = context.part(parent, key)
				if how == "field" or how == "tag" then
					return part, how
				end
			end
			if fields[made][key] then
				return fields[made][key], "field"
			end
			local entry = made.entries[key]
			if entry and entry.method then
				return states[entry].bound, "method"
			end
			return nil
		end
		local entry = made.entries[key]
		local state = entry and states[entry]
		if not entry then
			return nil
		elseif not state or not state.one and not state.thing then
			return nil, "later"
		elseif not state.one or #(state.type_params or {}) > 0 then
			return nil
		end
		return state.one, "entry"
	end

	function context.class_fields(key)
		local found = {}
		for _, made in pairs(walked.tables) do
			if made.class and fields[made][key] then
				found[#found + 1] = fields[made][key]
			end
		end
		return found
	end

	function context.in_scope()
		local found = scopes[walked]
		if found then
			return found
		end
		found = {}
		scopes[walked] = found
		local seen = {}
		local function add(name)
			if name and not seen[name] and (name.kind == "Named" or name.kind == "OneOf") then
				seen[name] = true
				found[#found + 1] = name
			end
		end
		local function add_file(file)
			for _, entry in ipairs(file.reader.declared) do
				add(entry.type)
			end
			for _, made in pairs(file.tables) do
				add(made.type)
			end
		end
		add_file(walked)
		for _, file in pairs(walked.requires) do
			add_file(file)
		end
		return found
	end

	local function show_all(names, word)
		local texts = {}
		for index, name in ipairs(names) do
			texts[index] = core.show(name)
		end
		table.sort(texts)
		if #texts > 4 then
			texts = { texts[1], texts[2], texts[3], #texts - 3 .. " more" }
		end
		return in_words(texts, word)
	end

	-- No type for a record. fitting: those that fit, if they are several
	local walked_too_large = {}  -- [node]: whether it was reported there

	local function where(one)
		return one.place or one.near or context.file().chunk
	end

	function context.undecided(one, fitting, facts)
		local what = one.label and "'" .. one.label .. "'" or one.literals and "this table" or "this"
		local how = one.class and "extends(" .. one.class .. ", ...) with a type that has that field"
			or one.label and not one.label:find(".", 1, true) and "is(" .. one.label .. ", ...)"
			or "is(x, ...) for the local that it goes to"
		local keys, has_number = {}, false
		local function add(key)
			keys[#keys + 1] = "'" .. tostring(key) .. "'"
			has_number = has_number or type(key) == "number"
		end
		for key in pairs(facts.uses) do
			add(key)
		end
		for _, items in ipairs(one.literals or {}) do
			for _, item in ipairs(items) do
				add(item.key)
			end
		end
		table.sort(keys)
		local distinct = {}
		for index, key in ipairs(keys) do
			if key ~= keys[index - 1] then
				distinct[#distinct + 1] = key
			end
		end
		keys = distinct
		if #keys > 6 then
			keys = { keys[1], keys[2], keys[3], keys[4], keys[5], #keys - 5 .. " more" }
		end
		local message
		if #fitting > 1 then
			message = what .. " could be " .. show_all(fitting, "or") .. ": write which, --: " .. how
		elseif #facts.comes_from + #facts.goes_to > 0 then
			message = "no type fits " .. what .. ": " .. (#facts.comes_from > 0 and "it is " .. show_all(facts.comes_from, "or")
				or "") .. (#facts.comes_from > 0 and #facts.goes_to > 0 and " and " or "")
				.. (#facts.goes_to > 0 and "it is used as " .. show_all(facts.goes_to, "and") or "")
				.. (#keys > 0 and (one.literals and ", with the keys " or ", with ") .. in_words(keys, "and") or "")
		elseif #keys == 0 then
			message = "nothing says what " .. what .. " is" .. (one.literals and ": if it is a list or a map, write --: is(x, List(T))"
				or ": write --: " .. how)
		else
			message = what .. " has " .. in_words(keys, "and") .. ", and no type here has " .. (#keys > 1 and "all that" or "that")
				.. ": declare one, --: Name = { ... }, and write --: " .. how
			if has_number then
				message = message .. ". If it is a list, write List(T) for the type"
			end
		end
		context.report(where(one), message)
	end

	function context.too_large(one)
		if not walked_too_large[where(one)] then
			walked_too_large[where(one)] = true
			context.report(where(one), "this type is too large: write the types of the parameters and results that it goes through")
		end
	end

	solver = solve(context)

	local STRING, NUMBER, BOOLEAN = solver.string(), solver.number(), solver.boolean()
	STRING.is_constant, NUMBER.is_constant, BOOLEAN.is_constant = true, true, true

	local function kind_of(one)
		local kind = solver.shape(one).kind
		return (not kind or kind == "Record") and "table" or kind == "Function" and "function"
			or kind == "Parameter" and "value of any type" or kind
	end

	-- What isn't written and gets things of two kinds has no type. Where something is written, or a parameter says by its
	-- use what it is, the translation reports what doesn't fit.
	function context.conflict(from, to)
		from, to = solver.root(from), solver.root(to)
		if to.is_param or to.is_constant or to.name or solver.shape(to).is_written or to.silent or from.silent
			or solver.shape(to).silent or solver.shape(from).silent then
			return
		end
		context.report(solver.place or where(to), (to.label and "'" .. to.label .. "'" or "this") .. " would be a " .. kind_of(to)
			.. " or a " .. kind_of(from) .. " here")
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
		for declaration in pairs(walked.assigned[node]) do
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
		local found = walked.locals[declaration]
		return found and found.captured and #found.assigns > 0
	end

	local function bind(declaration, one, written)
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
			local declaration = walked.declarations[node]
			if type(declaration) == "string" then
				return { kind = "library", name = declaration }
			end
			local binding = now.env[declaration]
			return walked.definitions[declaration] or walked.tables[declaration] or binding and binding.thing
		elseif node.type == "Index" and not node.safe then
			local object = thing_of(node.object)
			local key = constant_key(node.key)
			if object and object.kind == "table" and object.entries[key] then
				local entry = object.entries[key]
				return states[entry] and states[entry].thing or entry
			elseif object and object.kind == "library" and library.tables[object.name] and key then
				return { kind = "library", name = object.name .. "." .. key }
			end
		elseif node.type == "Call" and walked.declarations[node.callee] == "require" then
			local file = walked.requires[node]
			if not file and node.args[1] and node.args[1].value == "bit" then
				return { kind = "library", name = "bit" }
			end
			return file and exports[file] and exports[file].thing
		end
		return nil
	end

	local function binding_of(node)
		node = strip(node)
		return node.type == "Name" and now.env[walked.declarations[node]] or nil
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
		local state = states[definition]
		if not state or not state.one or definition.func.vararg then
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
			local state = states[made.entries[key]]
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
			return states[thing] and states[thing].one or silent()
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
	local function arguments(nodes, before, param_of, targets)
		for index, node in ipairs(nodes) do
			local place = before + index
			if index == #nodes and is_call(node) then
				spread(node, function(number, one)
					local param = param_of(place + number - 1)
					if param then
						flow(one, param)
					end
				end, function()
					return targets and targets(place) or {}
				end)
			else
				local one, param = value(node), param_of(place)
				if param then
					flow(one, param)
				end
			end
		end
	end

	-- Calls a function with arguments. first?: an unknown before them. Returns the same as `call`
	local function call_unknown(callee, nodes, first, node, want)
		local shape = solver.as_function(callee, node)
		if not shape then
			arguments(nodes, 0, function() end)
			return silent, nil, want
		end
		shape.want = math.max(shape.want or 0, want)
		local function param_of(index)
			return solver.param(solver.root(shape), index)
		end
		if first then
			flow(first, param_of(1))
		end
		arguments(nodes, first and 1 or 0, param_of, function(from)
			return { unpack(solver.root(shape).params, from) }
		end)
		return function(index)
			return solver.result(solver.root(shape), index)
		end, shape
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
			return silent, nil, want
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
		end)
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
		local export = walked.requires[node] and exports[walked.requires[node]]
		local one = export and (export.thing and thing_value(export.thing, node) or export.one) or silent()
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

	for _, name in ipairs({ "ipairs", "pairs", "string.gmatch" }) do
		special[name] = function(nodes)
			arguments(nodes, 0, function() end)
			return silent, nil, 1
		end
	end

	function special.setmetatable(nodes)
		local literal, class = nodes[1], nodes[2] and thing_of(nodes[2])
		if #nodes ~= 2 or literal.type ~= "Table" or not class or class.kind ~= "table" or not class.class
			or class.file ~= walked then
			arguments(nodes, 0, function() end)
			return silent, nil, 1
		end
		for _, item in ipairs(literal.items) do
			local one, key = value(item.value), item.key and constant_key(item.key)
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
			return silent, nil, want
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
				local declaration, tag = walked.declarations[strip(left.object)], node.right.value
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

	local function computed_entry(object, key)
		local shape = solver.as_map(object)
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
			return computed_entry(object, value(node.key))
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
		local shape = computed and solver.as_map(one)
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
			elseif index == #node.items and is_call(item.value) then
				local first = position
				spread(item.value, function(number, given)
					if not items.done then
						add(first + number, NUMBER, given, item)
					elseif solver.shape(one).kind == "Map" then
						flow(given, solver.shape(one).value)
					end
				end, function()
					return solver.shape(one).kind == "Map" and { solver.shape(one).value } or {}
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
		flow(left, NUMBER)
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
	local function written_type(definition, file)
		local written = definition and file.written_functions[definition]
		local found = written and file.reader.read(written)
		return found and found.kind == "Function" and found or nil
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
		local written = written_type(definition, walked)
		if written and #written.params == #ids then
			equal(one, solver.of(written))
		end
		if definition and definition.expected then
			definition.expected(one)
		end
		shape = solver.shape(one)
		if method then
			flow(solver.of(definition.table.type), solver.param(shape, 1))
		end
		local types = walked.written_params(node.body)
		local outer = now
		local body = { returns = {}, closed = false }
		now = { env = copy(outer.env), ended = false, frame = { func = node, shape = shape, body = body }, loops = {} }
		for index, id in ipairs(ids) do
			local param = solver.param(shape, index)
			local type_written = types[id] and walked.reader.read(types[id])
			if type_written then
				equal(param, solver.of(type_written))
				solver.fix(shape.param_slots[index], type_written.kind == "Optional")
			end
			local first = solver.root(param)
			first.place, first.label = first.place or id, first.label or id.name or "self"
			bind(id, param)
		end
		shape = solver.root(shape)
		shape.nparams = #ids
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
			if index == #nodes and is_call(one) then
				local get, func, count = call(one, #nodes == 1 and 0 or 1)
				local function sink(number, given)
					flow(given, solver.result(solver.root(shape), index + number - 1))
				end
				found.count = index - 1
				if func then
					found.func = func
					solver.spread(func, sink, function()
						return { unpack(solver.root(shape).results, index) }
					end)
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
			local declaration = walked.declarations[node]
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
				solver.write(object, key, one)
			end
		end
		local entry = computed_entry(object, value(node.key))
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
			if thing.kind == "function" and #(states[thing] and states[thing].type_params or {}) == 0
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
			and walked.tables[walked.declarations[target.object]]
		local entry = made and made.entries[constant_key(target.key)]
		return entry and entry.target == target and entry, made
	end

	-- Whether an assignment to this makes a definition or a class.
	local function is_defined_elsewhere(target)
		local entry, made = defined_entry(target)
		return entry and entry.kind == "function" or made and tostring(constant_key(target.key)):sub(1, 2) == "__"
			or target.type == "Name" and walked.definitions[walked.declarations[target]] ~= nil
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
			local shape = solver.as_map(found)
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
			for _, fact in ipairs(walked.facts[node]) do
				local target = fact.op == "is" and fact.target
				local declaration = target and target.type == "Name" and walked.declarations[target]
				local binding = declaration and now.env[declaration]
				local wanted = binding and not binding.thing and walked.reader.read(fact.type)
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
			if walked.tables[node.names[1]] then
				return
			end
			local written, things, plain = {}, {}, true
			for position, id in ipairs(node.names) do
				local found = walked.written_after(list, index, id)
				written[position] = found and walked.reader.read(found) or nil
				local one = node.values[position]
				if one and #walked.locals[id].assigns == 0 and not written[position] then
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
				elseif not walked.definitions[id] then
					local one = given[position] or solver.nothing(id)
					local first = solver.root(one)
					first.label = first.label or id.name
					bind(id, one, written[position])
				end
			end
		end,
		LocalFunction = function(node)
			if not walked.definitions[node.name] then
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
				flow(value(one), NUMBER)
			end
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
		local places = walked.placed[list] or {}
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

	-- Makes the parts of the classes of a file, and tells the entries of tables what those they extend say.
	local function prepare(file)
		local list = {}
		for _, made in pairs(file.tables) do
			list[#list + 1] = made
		end
		table.sort(list, function(a, b)
			return a.id.from < b.id.from
		end)
		for _, made in ipairs(list) do
			fields[made] = {}
			for _, key in ipairs(made.class and made.fields or {}) do
				fields[made][key] = new(made.id, made.name .. "." .. tostring(key))
				fields[made][key].class = made.name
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
		for _, made in ipairs(list) do
			for _, key in ipairs(made.order) do
				local entry = made.entries[key]
				for parent in pairs(entry.kind == "function" and parents[made.type] or {}) do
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
	local function check_exports(file)
		local seen, waiting = {}, {}
		local function add(one)
			if one then
				waiting[#waiting + 1] = one
			end
		end
		local function add_type(name)
			local made = classes[name]
			if seen[name] or not made or made.file ~= file then
				return
			end
			seen[name] = true
			for key in pairs(fields[made]) do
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
		local export = exports[file]
		if export.thing and export.thing.kind == "table" then
			add_type(export.thing.type)
		elseif export.thing and export.thing.kind == "function" then
			add(states[export.thing] and states[export.thing].one)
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
				local label = one.label
				local how = "write --: is(x, ...) for a local that holds it"
				if one.class then
					how = "declare a type with that field, and write --: extends(" .. one.class .. ", ...)"
				elseif label and one.place and one.place.type == "Id" then
					how = "write --: is(" .. label .. ", ...)"
				end
				context.report(where(one), "nothing says what " .. (label and "'" .. label .. "'" or "this")
					.. " is, and other files can use it: " .. how)
				solver.close(one)
			end
		end
	end

	local walked_count = 0
	local function walk_file(file)
		walked = file
		walked_count = walked_count + 1
		file.order = walked_count
		prepare(file)
		local whole = solver.func(file.chunk)
		functions[file.chunk] = whole
		local shape = solver.shape(whole)
		local body = { returns = {}, closed = false }
		now = { env = {}, ended = false, loops = {}, frame = { func = file.chunk, shape = shape, body = body,
			is_file = locals.returns_at_end(file.chunk) } }
		statements(file.chunk.body)
		body.closed = true
		solver.count(shape, body)
		exports[file] = { thing = now.frame.thing, one = not now.frame.thing and (#body.returns > 0 and solver.result(shape, 1)
			or BOOLEAN) or nil }
		file.rounds = solver.solve()
		check_exports(file)
		solver.finish()
		walked = nil
	end

	local visited = {}
	local function visit(file)
		if not visited[file] then
			visited[file] = true
			local list = {}
			for node, required in pairs(file.requires) do
				list[#list + 1] = { from = node.from, file = required }
			end
			table.sort(list, function(a, b)
				return a.from < b.from
			end)
			for _, one in ipairs(list) do
				visit(one.file)
			end
			walk_file(file)
		end
	end
	for _, path in ipairs(tools.mains) do
		visit(tools.files[path])
	end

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

	return function(role, node, _, key)
		return roles[role] and roles[role](node, key)
	end, solver.raise
end
