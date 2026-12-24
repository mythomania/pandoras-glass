-- What is known of a file before anything is found out about its types.
--
-- prepare(path, parsed, requires, report) -> file
--   parsed: { source, chunk, declarations }, by syntax.lua and names.lua. requires: { [Call] = file }, those that it
--     requires, which are done: see seal.lua. A file that comes later in a circle has only a path.
--   report(node, message)
-- file: { path, source, chunk, declarations, requires }, what locals.lua adds, and:
--   reader: see annotations.lua. named, extending: see seal.lua. parents: { [Named] = Named[] }, by `extends`
--   tables_in_order. definition_of: { [Function] = definition }. each_definition(visit)
--   written_functions: { [definition] = the type that is written for it }
--   vararg, in definitions with `...`: what they do with it, "used", which is an error there, "returned" or "handed on"
--   self_types: see wrapping.self_type. any_number: see any_number.of
--   For messages, by node: result_slots, the slots of what a call gives; read_from, the type of what an Index reads;
--     library_calls, the name of the library function that is called
-- Each table gets its `type`, a Named, whose `made` is the table. While the file is looked at, that stays the same
-- object; its parts are what is known.
local annotations = require("annotations")
local any_number = require("any_number")
local core = require("core")
local locals = require("locals")

local constant_key = locals.constant_key

return function(path, parsed, requires, report)
	local file = { path = path, source = parsed.source, chunk = parsed.chunk, declarations = parsed.declarations,
		requires = requires, definition_of = {}, tables_in_order = {}, written_functions = {}, parents = {}, extending = {},
		result_slots = {}, read_from = {}, library_calls = {}, self_types = {}, any_number = {} }
	file.reader = annotations(file, report)
	locals.analyze(file)

	for _, made in pairs(file.tables) do
		made.type, made.file = core.named(made.name), file
		made.type.made = made
		made.type.at = { file = path, from = made.id.from, to = made.id.to }
		file.tables_in_order[#file.tables_in_order + 1] = made
		-- How many of the literals have a key.
		made.literals_with = {}
		for _, literal in ipairs(made.literals) do
			local has = {}
			for _, item in ipairs(literal.items) do
				local key = item.key and constant_key(item.key)
				if key ~= nil and not has[key] then
					has[key], made.literals_with[key] = true, (made.literals_with[key] or 0) + 1
				end
			end
		end
	end
	table.sort(file.tables_in_order, function(a, b)
		return a.id.from < b.id.from
	end)

	file.reader.read_declared()
	file.named = {}
	for _, list in ipairs({ file.reader.declared, file.tables_in_order }) do
		for _, one in ipairs(list) do
			file.named[#file.named + 1] = { name = one.name, type = one.type }
		end
	end

	function file.each_definition(visit)
		for _, definition in pairs(file.definitions) do
			visit(definition)
		end
		for _, made in pairs(file.tables) do
			for _, entry in pairs(made.entries) do
				entry.file = file
				if entry.kind == "function" then
					visit(entry)
				end
			end
		end
	end
	-- The function that a name or `M.key` stands for.
	local function function_at(target)
		if target.type == "Name" then
			return file.definitions[file.declarations[target]]
		elseif target.type == "Index" and target.object.type == "Name" then
			local made = file.tables[file.declarations[target.object]]
			local entry = made and made.entries[constant_key(target.key)]
			return entry and entry.kind == "function" and entry or nil
		end
		return nil
	end
	-- What is written about a function counts if it is among the statements where the function is defined.
	local lists = {}
	file.each_definition(function(definition)
		definition.file, file.definition_of[definition.func] = file, definition
		if definition.func.vararg then
			local is_returned, is_used = any_number.uses(definition.func, file.declarations)
			definition.vararg = is_used and "used" or is_returned and "returned" or "handed on"
		end
		lists[definition.list] = true
	end)
	for list in pairs(lists) do
		for _, statement in ipairs(list) do
			for _, fact in ipairs(statement.type == "Annotation" and file.facts[statement] or {}) do
				local definition = fact.op == "is" and function_at(fact.target)
				if definition and definition.list == list then
					file.written_functions[definition] = fact.type
				end
			end
		end
	end

	local function extend(from, to)
		local list = file.parents[from] or {}
		file.parents[from] = list
		for _, parent in ipairs(list) do
			if parent == to then
				return
			end
		end
		list[#list + 1] = to
		file.extending[#file.extending + 1] = { from = from, to = to }
	end
	local required, facts_in_order = {}, {}
	for node, other in pairs(requires) do
		required[#required + 1] = { from = node.from, file = other }
	end
	for _, facts in pairs(file.facts) do
		for _, fact in ipairs(facts) do
			facts_in_order[#facts_in_order + 1] = fact.op == "extends" and { from = fact.node.from, fact = fact } or nil
		end
	end
	for _, list in ipairs({ required, facts_in_order }) do
		table.sort(list, function(a, b)
			return a.from < b.from
		end)
	end
	file.required = {}
	for index, one in ipairs(required) do
		file.required[index] = one.file
		for _, pair in ipairs(one.file.extending or {}) do
			extend(pair.from, pair.to)
		end
	end
	for _, one in ipairs(facts_in_order) do
		local from = file.reader.read(one.fact.from)
		local to = from and file.reader.read(one.fact.to)
		if to and from.kind == "Named" and to.kind == "Named" and from ~= to then
			extend(from, to)
		end
	end
	return file
end
