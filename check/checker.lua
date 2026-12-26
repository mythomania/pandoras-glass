-- Checks files, each once: parses them, finds their names, and walks them. What a file requires is checked where it is
-- required, so its types are known there.
--
-- checker(repository, inside, files, read, has_facts) -> check. The first three as names.lua wants them; read(path) -> its
-- source; has_facts?: whether check.facts is there
-- check(path); check.errors() -> all errors so far, in the form of check/source_file.lua, sorted
-- check.facts(path): see facts.lua. check.checked() -> the paths of all files that were checked, each after those it requires
local new_assigned = require("assigned")
local new_names = require("names")
local new_types = require("types")
local new_definitions = require("definitions")
local new_errors = require("errors")
local read_facts = require("facts")
local new_closing = require("closing")
local messages = require("messages")
local new_annotations = require("annotations")
local new_walker = require("walk")
local signatures = require("library")
local scan = require("scan")
local syntax = require("syntax")

-- The library as types: globals = { [name] = type }, with a table for each library.
local function read_library(state, types, annotations)
	local variables, own = nil, { Iteration = state.iteration, Format = state.format }
	local function named(node, is_constructor)
		local name = node.name
		if is_constructor then
			return not name:find("^%l$") and not own[name] and name ~= "Ordered"
		elseif own[name] then
			return own[name]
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
			local facts = type.facts or {}
			type.results.sure, type.present_together = facts.gives or #type.results, facts.present_together
			local iterator = type.results[1]
			if iterator and iterator.kind == "function" then
				-- That of in_pieces runs what it was given.
				iterator.is_library, iterator.present_together = path ~= "in_pieces", #iterator.results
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

return function(repository, inside, files, read, has_facts)
	local state = { level = 0, assigned = new_assigned() }
	local types = new_types(state)
	state.use = new_definitions(state, types).use
	local close = new_closing(types)
	state.iteration = { kind = "prim", name = "Iteration" }
	state.format = { kind = "prim", name = "format that is written there" }
	local annotations = new_annotations(types)
	local library = { globals = read_library(state, types, annotations), instead = signatures.instead }
	state.string_library = { kind = "table", declared = true, name = "String", fields = library.globals.string.fields,
		order = {} }

	local problems, by_place, by_origin = {}, {}, {}
	-- One mistake gives one error: one for each place, and one for each place that a nil comes from, which names the others
	-- in the same file.
	function state.report(problem)
		local place = problem.file .. " " .. problem.from
		by_origin[problem.file] = by_origin[problem.file] or {}
		local origin, by_origin = problem.origin, by_origin[problem.file]
		if by_place[place] then
			return
		end
		by_place[place] = problem
		if origin and by_origin[origin] then
			local first = by_origin[origin]
			first.also = first.also or {}
			first.also[#first.also + 1] = { file = problem.file, from = problem.from, to = problem.to }
			return
		elseif origin then
			by_origin[origin] = problem
		end
		problems[#problems + 1] = problem
	end
	local describe_error = new_errors.errors(read, types)
	state.failed = 0
	function state.fail(...)
		state.failed = state.failed + 1
		state.report(describe_error(state.site, state.inside, state.is_inner, ...))
	end

	local find_names = new_names(repository, inside, files)
	local walk = new_walker(state, types, annotations, library)
	-- checking: the files being checked now, each because the one before it requires it.
	-- state.known_files: the one being checked last and all that it requires so far, also through others, as a set
	local results, checking, checked = {}, {}, {}
	state.known_files = {}
	local function know(files)
		for path in pairs(files or {}) do
			state.known_files[path] = true
		end
	end

	-- errors: those of names.lua
	local function report_names(file, errors, annotations_in)
		local function is_within(nodes, place)
			for _, node in ipairs(nodes) do
				if node.from <= place.from and place.to <= node.to then
					return true
				end
			end
			return false
		end
		for _, one in ipairs(errors) do
			local is_undeclared, name = one.message:find("is not declared", 1, true), file.source:sub(one.from, one.to)
			one.file = file.path
			if is_undeclared then
				-- One missing or misspelled declaration is one mistake, wherever the name is used.
				one.origin = file.path .. " " .. name
				local meant = is_within(annotations_in, one) and new_errors.similar(name, file.type_names(true))
				one.help = meant and messages.did_you_mean(meant) or nil
			end
			if not is_undeclared or not is_within(file.refused, one) then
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
			know(result.known_files)
			return result.type or types.var(0), result.file
		end
		result = { file = { path = path, source = read(path), type_named = function() end } }
		result.file.kept = has_facts and read_facts.new() or nil
		results[path] = result
		local chunk, problem = syntax.parse(result.file.source)
		if not chunk then
			problem.file = path
			state.report(problem)
			result.type = types.var(0)
			return result.type, result.file
		end
		local names, errors = find_names(path, chunk)
		local level, site, before, open_counts = state.level, state.site, state.known_files, state.open_counts
		local outer = state.path
		state.open_counts, state.path = {}, path
		state.known_files = { [path] = true }
		result.known_files = state.known_files
		state.level = 0
		checking[#checking + 1] = path
		local found = scan(chunk, names.declarations)
		if has_facts then
			result.facts = read_facts.read(result.file, chunk, names, found)
		end
		local type, named_types = walk(result.file, chunk, names, found, check)
		types.check_counts()
		close(type, named_types, path)
		result.type = type
		checking[#checking] = nil
		state.level, state.site, state.known_files, state.open_counts, state.path = level, site, before, open_counts, outer
		know(result.known_files)
		report_names(result.file, errors, found.annotations)
		checked[#checked + 1] = path
		return result.type, result.file
	end

	return setmetatable({ facts = function(path)
		return results[path] and results[path].facts
	end, checked = function()
		return checked
	end, errors = function()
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
