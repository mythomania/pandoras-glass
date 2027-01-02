-- Files of Lua as modules of JavaScript, by docs/javascript.md.
--
-- compile(options) -> outputs, problems, needed_by, module
--   options: paths: what the page starts with; all that those need is compiled as well: what a file needs is known once it is compiled, and no sooner
--     known: a list of all Lua files. replaced: { [path] = path of the other }: files for which there is JavaScript by hand. One that
--       a compiled file uses is held to the Lua file (stands_in.lua); TypeScript checks its types where the compiled files use it. repository: that of repository.lua
--     handed?: { path, name }: the type of what the page is handed, see handed.lua. Then there is a "handed.js", and module
--       is the source of the Lua for the other side of the line
--     entry?: { path, name }: a function that a program of others calls, see entry.lua. Then there is an "entry.js"
--     read(path): the source. new_check(): a new checker of checker.lua, with facts
--     store?: of cache.lua, for what earlier runs made. What is made of a file depends on its text and on those of all that it requires, directly or not:
--       what is kept has these in its key. So only files where one of these has changed are checked and compiled. What can't be compiled is kept like
--       what can: with its problems. Nothing is kept of a file with an error of the checker, or of one that the compiler failed at.
--     fact(path, name, make) -> make(source), a text, perhaps as an earlier run made it of the same source. name: what tells `make` from all others,
--       also from those of other versions of this program
--   outputs: { name, text, key? }[], sorted: "ui/list.js", "ui/list.js.map", and "ui/list.d.ts" for a file that isn't compiled but
--     of which others name types. key: with a store, a text that is another one whenever the output's text is
--   problems: those of the checker, of all that the paths require; or else what can't be compiled, in the same form. is_of_compiler: the compiler failed
--     at this file, which says nothing about the file
--   needed_by: { [path] = path }: why a file is compiled
local asked = require("annotated_lua.javascript.asked")
local by_hand = require("annotated_lua.javascript.by_hand")
local declare = require("annotated_lua.javascript.declare")
local new_entry = require("annotated_lua.javascript.entry")
local hand_out = require("annotated_lua.javascript.handed")
local lower = require("annotated_lua.javascript.lower")
local paths = require("annotated_lua.javascript.paths")
local print_js = require("annotated_lua.javascript.print")
local refusals = require("annotated_lua.javascript.refusals")
local source_map = require("annotated_lua.javascript.source_map")
local stands_in = require("annotated_lua.javascript.stands_in")
local syntax = require("annotated_lua.syntax")
local tree = require("annotated_lua.javascript.tree")

-- key_of(path) -> a text that stands for a file and all that it requires, directly or not
local function new_keys(options, is_known)
	local store, requires, texts, keys_of = options.store, {}, {}, {}
	local REQUIRES, TEXT = store.key("requires"):sub(1, 16), store.key("text"):sub(1, 16)
	-- A list as a text. No name of a module that leads to a file has a line end in it.
	local function required(source) return table.concat(syntax.required(source), "\n") end
	local function read_requires(path)
		local list = {}
		for name in options.fact(path, REQUIRES, required):gmatch("[^\n]+") do
			for _, root in ipairs(options.repository.module_roots) do
				for at = 2, path:sub(1, #root[1]) == root[1] and #root or 0 do
					local other = root[at] .. name:gsub("%.", "/") .. ".lua"
					list[#list + 1] = is_known[other] and other or nil
				end
			end
		end
		requires[path], texts[path] = list, options.fact(path, TEXT, function(source) return store.key(path, source) end)
	end
	return function(path)
		if keys_of[path] then return keys_of[path] end
		local all, is_in = { path }, { [path] = true }
		local at = 1
		while all[at] do
			if not requires[all[at]] then read_requires(all[at]) end
			for _, other in ipairs(requires[all[at]]) do
				all[#all + 1] = not is_in[other] and other or nil
				is_in[other] = true
			end
			at = at + 1
		end
		for index, one in ipairs(all) do all[index] = texts[one] end
		local own = table.remove(all, 1)
		table.sort(all)
		keys_of[path] = store.key(own, unpack(all))
		return keys_of[path]
	end
end

local function keys(map)
	local list = {}
	for key in pairs(map) do
		list[#list + 1] = key
	end
	table.sort(list)
	return list
end

-- Who calls a function that is written where it's handed over is known from there: that's put into its type, before anything asks for it.
local function mark(facts)
	tree.each(facts and facts.chunk.body or {}, function(node)
		for _, given in ipairs((node.type == "Call" or node.type == "MethodCall") and node.args or {}) do
			local type = tree.strip(given).type == "Function" and facts.function_type(tree.strip(given))
			for index in ipairs(type and tree.strip(given).params or {}) do
				type.params[index].is_handed_over = true
			end
		end
	end)
end

return function(options)
	local outputs, problems, needed_by = {}, {}, {}
	local is_known = {}
	for _, path in ipairs(options.known) do
		is_known[path] = true
	end
	-- run(), or nil after a problem that says that the compiler failed.
	local function safely(path, run)
		local worked, result_or_why = pcall(run)
		if not worked then
			local message, help = refusals.inner(result_or_why)
			return { failed = { file = path, from = 1, to = 1, message = message, help = help, is_of_compiler = true } }
		end
		return result_or_why
	end
	local check, count_marked = options.new_check(), 0
	-- Checks a file and all that it requires, which happens only once. Returns whether there is no error.
	local function look_at(path)
		check(path)
		local checked = check.checked()
		for index = count_marked + 1, #checked do
			mark(check.facts(checked[index]))
		end
		count_marked = #checked
		return #check.errors() == 0
	end
	local store = options.store
	local key_of = store and new_keys(options, is_known)
	-- What `make` gives, of that file alone: { failed?, problems?, ... }, perhaps from an earlier run; or nil if a file has an error. Then its key, if it has one.
	-- names: what else it depends on. All values in it are texts, numbers, booleans and tables.
	local function kept(what, path, names, make)
		local key = store and store.entry_key(what .. " " .. path, what, key_of(path), unpack(names))
		local found = key and store.get(key)
		if found then return found, key end
		if not look_at(path) then return nil end
		local made = safely(path, make)
		-- A failure of the compiler says nothing about the file.
		if key and not made.failed then store.put(key, made) end
		return made, key
	end
	-- For every return: all errors of the checker, also those of files that nothing has asked for since.
	local function errors()
		for _, path in ipairs(options.paths) do look_at(path) end
		if options.handed then look_at(options.handed.path) end
		if options.entry then look_at(options.entry.path) end
		if store then store.finish() end
		return outputs, check.errors(), needed_by
	end
	-- types: { [path] = { [name] = true } }: what is named of each file. stood_for: { [path] = true }: the replaced files that are used
	local waiting, is_done, types, stood_for = {}, {}, {}, {}
	-- What the compiled files use, as asked.lua finds it: used_fields[path][name], used_members[path][class][name] = { file, from, to }, the first
	-- use in the first file. has_code: { [path] = true }: the files that are compiled.
	local used_fields, used_members, has_code = {}, {}, {}
	local function use(into, file, place, ...)
		local keys = { ... }
		for index = 1, #keys - 1 do
			into[keys[index]] = into[keys[index]] or {}
			into = into[keys[index]]
		end
		local before = into[keys[#keys]]
		if not before or file < before.file then into[keys[#keys]] = { file = file, from = place.from, to = place.to } end
	end
	for index = #options.paths, 1, -1 do
		waiting[#waiting + 1] = options.paths[index]
	end
	local function add_types(path, wanted)
		types[path] = types[path] or {}
		for name in pairs(wanted) do
			types[path][name] = true
		end
	end
	for _, path in ipairs(options.paths) do
		-- One that nothing is made of.
		if (options.replaced[path] or not is_known[path]) and not look_at(path) then return errors() end
	end
	local module
	if options.handed then
		local made, key = kept("handed", options.handed.path, { options.handed.name }, function()
			local sources, wrong = hand_out(check.facts, options.handed.path, options.handed.name)
			return sources or { problems = wrong }
		end)
		if not made then return errors() end
		problems[#problems + 1] = made.failed
		for _, problem in ipairs(made.problems or {}) do
			problems[#problems + 1] = problem
		end
		if made.js then
			outputs[#outputs + 1] = { name = "handed.js", text = made.js, key = key and store.key("text", key) }
			module = made.lua
		end
		for path, wanted in pairs(made.needs or {}) do
			add_types(path, wanted)
		end
	end
	if options.entry then
		local made, key = kept("entry", options.entry.path, { options.entry.name }, function()
			local text, wrong = new_entry(check.facts, options.entry.path, options.entry.name)
			return { text = text, problems = wrong }
		end)
		if not made then return errors() end
		problems[#problems + 1] = made.failed or made.problems and made.problems[1]
		if made.text then
			outputs[#outputs + 1] = { name = "entry.js", text = made.text, key = key and store.key("text", key) }
			waiting[#waiting + 1] = options.entry.path
		end
	end
	while #waiting > 0 do
		local path = table.remove(waiting)
		local result, key
		if not is_done[path] and is_known[path] and not options.replaced[path] then
			-- Only what the page gets is compiled: what a file needs of others is known from what is made of it, and from nothing else.
			result, key = kept("module", path, {}, function()
				local lowered = lower(check.facts, path)
				local made = { problems = lowered.problems, needs = lowered.needs, asked = asked(check.facts(path), lowered.is_exported_interface) }
				if #lowered.problems == 0 then
					local text, marks = print_js(lowered.statements)
					local name = paths.output(path)
					local file, depth = name:match("[^/]*$"), select(2, name:gsub("/", ""))
					made.text = text .. "//# sourceMappingURL=" .. file .. ".map\n"
					made.map = source_map(marks, options.read(path), ("../"):rep(depth) .. path, file)
				end
				return made
			end)
			if not result then return errors() end
		end
		is_done[path] = true
		if result then
			problems[#problems + 1] = result.failed
			for _, problem in ipairs(result.problems or {}) do
				problems[#problems + 1] = problem
			end
			if result.text then
				local name = paths.output(path)
				outputs[#outputs + 1] = { name = name, text = result.text, key = key and store.key("text", key) }
				outputs[#outputs + 1] = { name = name .. ".map", text = result.map, key = key and store.key("map", key) }
			end
			if result.text then
				has_code[path] = true
				for other, names in pairs(result.asked.fields) do
					for name, place in pairs(names) do use(used_fields, path, place, other, name) end
				end
				for other, classes in pairs(result.asked.members) do
					for class, names in pairs(classes) do
						for name, place in pairs(names) do use(used_members, path, place, other, class, name) end
					end
				end
			end
			for _, other in ipairs(keys(result.needs or {})) do
				local need = result.needs[other]
				add_types(other, need.types)
				if need.is_used and not options.replaced[other] then
					waiting[#waiting + 1] = other
					needed_by[other] = needed_by[other] or path
				elseif need.is_used and is_known[other] then
					stood_for[other] = true
					needed_by[other] = needed_by[other] or path
				end
			end
		end
	end
	-- The members that are used of classes which the page has no code for, as names alone: what is found of a replaced file depends on them.
	local members, asked_members = {}, {}
	for _, path in ipairs(keys(used_members)) do
		if not has_code[path] then
			members[path] = {}
			for _, class in ipairs(keys(used_members[path])) do
				members[path][class] = {}
				for _, name in ipairs(keys(used_members[path][class])) do
					members[path][class][name] = true
					asked_members[#asked_members + 1] = path .. "\n" .. class .. "\n" .. name
				end
			end
		end
	end
	for _, path in ipairs(keys(stood_for)) do
		local other = options.replaced[path]
		local source = options.read(other)
		local fields, named = {}, {}
		for _, name in ipairs(keys(used_fields[path] or {})) do fields[name] = true end
		for _, name in ipairs(keys(types[path] or {})) do named[name] = true end
		local made = kept("stands in", path, { other, source, table.concat(keys(fields), "\n"), table.concat(keys(named), "\n"), table.concat(asked_members, "\n") }, function()
			local module, unread = by_hand(source)
			if not module then
				return { problems = { { file = other, from = unread.from, to = unread.to, message = "can't be held to " .. path .. ", which it replaces in a page: " .. unread.message } } }
			end
			return { problems = stands_in({ facts = check.facts(path), facts_of = check.facts, by_hand = module, path = other, fields = fields, types = named, members = members,
				has_code = function(file) return has_code[file] end }) }
		end)
		if not made then return errors() end
		problems[#problems + 1] = made.failed
		for _, problem in ipairs(made.problems or {}) do
			-- Where it is used can be another place by now, with the same names used.
			local used, places = problem.used, {}
			for _, name in ipairs(used and used.fields or {}) do
				places[#places + 1] = used_fields[path][name]
			end
			for _, name in ipairs(used and used.names or {}) do
				places[#places + 1] = used_members[used.file][used.class][(name:gsub("%(%)$", ""))]
			end
			local shown = { file = problem.file, from = problem.from, to = problem.to, message = problem.message, text = problem.text, places = {} }
			for index = 1, math.min(#places, 6) do
				shown.places[index] = { file = places[index].file, from = places[index].from, to = places[index].to, text = "used here" }
			end
			problems[#problems + 1] = shown
		end
	end
	if #problems > 0 then
		if store then store.finish() end
		return outputs, problems, needed_by
	end

	-- Declarations can name types of further files.
	local written = {}
	local is_complete
	repeat
		is_complete = true
		for _, path in ipairs(keys(types)) do
			local count = #keys(types[path])
			if not is_done[path] and not options.replaced[path] and not (written[path] and written[path].count == count) then
				local made, key = kept("types", path, keys(types[path]), function()
					local text, needs = declare(check.facts, path, types[path])
					return { text = text, needs = needs }
				end)
				written[path] = made and { text = made.text, needs = made.needs, failed = made.failed, key = key } or {}
				written[path].count = count
				problems[#problems + 1] = written[path].failed
				for other, wanted in pairs(written[path].needs or {}) do
					add_types(other, wanted)
				end
				is_complete = false
			end
		end
	until is_complete
	for path, one in pairs(written) do
		if one.text then
			outputs[#outputs + 1] = { name = (paths.output(path):gsub("%.js$", ".d.ts")), text = one.text, key = one.key and store.key("text", one.key) }
		end
	end
	if store then store.finish() end
	table.sort(outputs, function(a, b) return a.name < b.name end)
	return outputs, problems, needed_by, module
end
