-- Checks files, each once: parses them, finds their names, and walks them. What a file requires is checked where it is
-- required, so its types are known there.
--
-- checker(repository, inside, files, read) -> check. The first three as names.lua wants them; read(path) -> its source
-- check(path); check.errors() -> all errors so far, in the form of check/source_file.lua, sorted
local new_assigned = require("assigned")
local new_names = require("names")
local new_types = require("types")
local new_definitions = require("definitions")
local new_errors = require("errors")
local messages = require("messages")
local new_annotations = require("annotations")
local new_walker = require("walk")
local signatures = require("library")
local scan = require("scan")
local syntax = require("syntax")

-- The library as types: globals = { [name] = type }, with a table for each library.
local function read_library(state, types, annotations)
	local variables
	local function named(node, is_constructor)
		local name = node.name
		if is_constructor then
			return not name:find("^%l$") and name ~= "Iteration" and name ~= "Ordered" and name ~= "Format"
		elseif name == "Iteration" then
			return state.iteration
		elseif name == "Format" then
			return state.format
		elseif name == "Ordered" then
			-- A type like others, but one that has an order.
			local type = types.var(1)
			types.constrain(type, { kind = "ordered", level = 1 }, {})
			return type
		end
		variables[name] = variables[name] or types.var(1)
		return variables[name]
	end
	local resolve = annotations(named, function(node, message)
		error("in library.lua: " .. message)
	end)
	local globals = {}

	local function read(path, text)
		variables = {}
		local chunk = assert(syntax.parse("return " .. text))
		local type = resolve(chunk.body[1].values[1])
		if type.kind == "function" then
			type.facts, type.is_library = signatures.facts[path], true
			-- An iterator that it gives.
			if type.results[1] and type.results[1].kind == "function" then
				type.results[1].is_library = true
			end
		end
		return types.generalize({ type }, 0)[1]
	end
	local function add(path, text)
		local found
		if type(text) == "table" then
			local forms = {}
			for index, form in ipairs(text) do
				local one = read(path, form)
				forms[index] = { type = one, count = #(one.body or one).params }
			end
			-- As a value, it is the first one.
			local first = types.instantiate(forms[1].type)
			found = { kind = "function", params = first.params, results = first.results, forms = forms, is_library = true,
				facts = signatures.facts[path] }
		else
			found = read(path, text)
		end
		local library, name = path:match("^(%w+)%.(%w+)$")
		if not library then
			globals[path] = found
			return
		end
		globals[library] = globals[library] or { kind = "table", declared = true, name = library, fields = {}, order = {} }
		globals[library].fields[name] = { get = found }
	end
	for path, text in pairs(signatures.types) do
		add(path, text)
	end
	for text, paths in pairs(signatures.groups) do
		for path in paths:gmatch("%S+") do
			add(path, text)
		end
	end
	return globals
end

return function(repository, inside, files, read)
	local state = { level = 0, assigned = new_assigned() }
	local types = new_types(state)
	state.use = new_definitions(state, types).use
	state.iteration = { kind = "table", declared = true, name = "Iteration", fields = {}, order = {} }
	state.format = { kind = "table", declared = true, name = "format that is written there", fields = {}, order = {} }
	local annotations = new_annotations(types)
	local library = { globals = read_library(state, types, annotations), instead = signatures.instead }
	state.string_library = { kind = "table", declared = true, name = "String", fields = library.globals.string.fields,
		order = {} }

	local problems, by_place, by_origin = {}, {}, {}
	-- One mistake gives one error: one for each place, and one for each place that a nil comes from, which names the others.
	function state.report(problem)
		local place = problem.file .. " " .. problem.from
		local origin = problem.origin
		if by_place[place] then
			return nil
		end
		by_place[place] = problem
		if origin and by_origin[origin] then
			local first = by_origin[origin]
			first.also = first.also or {}
			first.also[#first.also + 1] = { file = problem.file, from = problem.from, to = problem.to }
			return nil
		elseif origin then
			by_origin[origin] = problem
		end
		problems[#problems + 1] = problem
		return problem
	end
	local describe_error = new_errors.errors(read)
	-- known?: the error for the same mistake that this one replaces. Returns the error, or nil if there is one already
	function state.fail(kind, lhs, rhs, from, to, key, known)
		local problem = describe_error(state.site, state.inside, state.is_inner, kind, lhs, rhs, from, to, key)
		if not known then
			return state.report(problem)
		end
		for name, value in pairs(problem) do
			known[name] = value
		end
		known.help = problem.help
		return known
	end

	local find_names = new_names(repository, inside, files)
	local walk = new_walker(state, types, annotations, library)
	-- checking: the files being checked now, each because the one before it requires it.
	local results, checking = {}, {}

	-- errors: those of names.lua about names that aren't declared
	local function report_undeclared(file, errors, annotations_in)
		local function is_within(nodes, place)
			for _, node in ipairs(nodes) do
				if node.from <= place.from and place.to <= node.to then
					return true
				end
			end
			return false
		end
		for _, one in ipairs(errors) do
			local name = file.source:sub(one.from, one.to)
			-- One missing or misspelled declaration is one mistake, wherever the name is used.
			one.origin = file.path .. " " .. name
			local meant = is_within(annotations_in, one) and new_errors.similar(name, file.type_words())
			one.help = meant and messages.did_you_mean(meant) or nil
			if not is_within(file.refused, one) then
				state.report(one)
			end
		end
	end

	-- node?: the call of `require`, in the file being checked
	local function check(path, node)
		local result = results[path]
		if result then
			if not result.type then
				local files = { path }
				for index = #checking, 1, -1 do
					table.insert(files, 1, checking[index])
					if checking[index] == path then
						break
					end
				end
				state.report({ file = checking[#checking], from = node.from, to = node.to, message = messages.require_cycle(files) })
			end
			return result.type or types.var(0), result.file
		end
		result = { file = { path = path, source = read(path), type_named = function() end } }
		results[path] = result
		local chunk, problem = syntax.parse(result.file.source)
		if not chunk then
			problem.file = path
			state.report(problem)
			result.type = types.var(0)
			return result.type, result.file
		end
		local names, errors = find_names(path, chunk)
		local undeclared = {}
		for _, one in ipairs(errors) do
			one.file = path
			if one.message:find("is not declared", 1, true) then
				undeclared[#undeclared + 1] = one
			else
				state.report(one)
			end
		end
		local level, site = state.level, state.site
		state.level = 0
		checking[#checking + 1] = path
		local found = scan(chunk, names.declarations)
		result.type = walk(result.file, chunk, names, found, check)
		checking[#checking] = nil
		state.level, state.site = level, site
		report_undeclared(result.file, undeclared, found.annotations)
		return result.type, result.file
	end

	return setmetatable({ errors = function()
		table.sort(problems, function(a, b)
			if a.file ~= b.file then
				return a.file < b.file
			elseif a.from ~= b.from then
				return a.from < b.from
			end
			return a.message < b.message
		end)
		return problems
	end }, { __call = function(_, path)
		return check(path)
	end })
end
