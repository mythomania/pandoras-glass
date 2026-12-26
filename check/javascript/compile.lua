-- Files of Lua as modules of JavaScript, by docs/javascript.md.
--
-- compile(options) -> outputs, problems, needed_by, module
--   options: paths: what the page starts with; all that those require is compiled as well
--     known: a list of all Lua files. replaced: { [path] = true }: files for which there is JavaScript by hand, which has
--       its own types; TypeScript checks them where the compiled files use it. repository: that of repository.lua
--     handed?: { path, name }: the type of what the page is handed, see handed.lua. Then there is a "handed.js", and module
--       is the source of the Lua for the other side of the line
--     read(path): the source. new_check(): a new checker of checker.lua, with facts
--     store?: of cache.lua, for what earlier runs made. What is made of a file depends on its text and on those of all that it requires, directly or not:
--       what is kept has these in its key, and only without any error. So only files where one of these has changed are checked and compiled
--   outputs: { name, text }[], sorted: "ui/list.js", "ui/list.js.map", and "ui/list.d.ts" for a file that isn't compiled but
--     of which others name types
--   problems: those of the checker; or else what can't be compiled, in the same form
--   needed_by: { [path] = path }: why a file is compiled
local declare = require("javascript.declare")
local hand_out = require("javascript.handed")
local lower = require("javascript.lower")
local paths = require("javascript.paths")
local print_js = require("javascript.print")
local refusals = require("javascript.refusals")
local source_map = require("javascript.source_map")
local syntax = require("syntax")
local tree = require("javascript.tree")

-- key_of(path) -> a text that stands for a file and all that it requires, directly or not
local function new_keys(options)
	local is_known, requires, texts, keys_of = {}, {}, {}, {}
	for _, path in ipairs(options.known) do
		is_known[path] = true
	end
	local function read_requires(path)
		local list, source = {}, options.read(path)
		local chunk = syntax.parse(source)
		tree.each(chunk and chunk.body or {}, function(node)
			local name = node.type == "Call" and node.callee.type == "Name" and node.callee.name == "require" and node.args[1]
			for _, root in ipairs(name and name.type == "String" and options.repository.module_roots or {}) do
				for at = 2, path:sub(1, #root[1]) == root[1] and #root or 0 do
					local other = root[at] .. name.value:gsub("%.", "/") .. ".lua"
					list[#list + 1] = is_known[other] and other or nil
				end
			end
		end)
		requires[path], texts[path] = list, options.store.key(path, source)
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
		keys_of[path] = options.store.key(own, unpack(all))
		return keys_of[path]
	end
end

-- Which files a page may need, from their text alone: those that are used for more than their types.
local function find_needed(options)
	local is_known, is_needed, waiting = {}, {}, { unpack(options.paths) }
	for _, path in ipairs(options.known) do
		is_known[path] = true
	end
	while #waiting > 0 do
		local path = table.remove(waiting)
		local chunk = not is_needed[path] and not options.replaced[path] and is_known[path] and syntax.parse(options.read(path))
		is_needed[path] = true
		local used = {}
		if chunk then
			tree.each(chunk.body, function(node)
				used[node.type == "Name" and node.name or false] = true
			end)
		end
		for _, statement in ipairs(chunk and chunk.body or {}) do
			for index, value in ipairs(statement.type == "Local" and statement.values or {}) do
				local name = value.type == "Call" and value.callee.type == "Name" and value.callee.name == "require" and value.args[1]
				if name and name.type == "String" and statement.names[index] and used[statement.names[index].name] then
					for _, root in ipairs(options.repository.module_roots) do
						for at = 2, path:sub(1, #root[1]) == root[1] and #root or 0 do
							local other = root[at] .. name.value:gsub("%.", "/") .. ".lua"
							waiting[#waiting + 1] = is_known[other] and other or nil
						end
					end
				end
			end
		end
	end
	return is_needed, is_known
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
	local results = {}
	local is_needed, known = find_needed(options)
	-- run(), or nil after a problem that says that the compiler failed.
	local function safely(path, run)
		local result, why = attempt(run)
		if not result then
			local message, help = refusals.inner(why)
			result = { failed = { file = path, from = 1, to = 1, message = message, help = help } }
		end
		return result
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
	local key_of, added = store and new_keys(options), {}
	-- What `make` gives, of that file alone: { failed?, problems?, ... }, perhaps from an earlier run; or nil if a file has an error.
	-- names: what else it depends on. All values in it are texts, numbers, booleans and tables.
	local function kept(what, path, names, make)
		local key = store and store.key(what, key_of(path), unpack(names))
		local found = key and store.get(key)
		if found then return found end
		if not look_at(path) then return nil end
		local made = safely(path, make)
		if key and not made.failed and #(made.problems or {}) == 0 then added[#added + 1] = { key, made } end
		return made
	end
	-- In a fixed order, as the first of several errors names the others. Those that aren't needed only have types: the others lead to them.
	for _, path in ipairs(keys(is_needed)) do
		if not options.replaced[path] and known[path] then
			results[path] = kept("module", path, {}, function()
				local lowered = lower(check.facts, path)
				local result = { problems = lowered.problems, needs = lowered.needs }
				if #lowered.problems == 0 then
					local text, marks = print_js(lowered.statements)
					local name = paths.output(path)
					local file, depth = name:match("[^/]*$"), select(2, name:gsub("/", ""))
					result.text = text .. "//# sourceMappingURL=" .. file .. ".map\n"
					result.map = source_map(marks, options.read(path), ("../"):rep(depth) .. path, file)
				end
				return result
			end)
		end
	end
	for _, path in ipairs(options.paths) do
		-- One that nothing is made of.
		if not results[path] then look_at(path) end
	end
	if #check.errors() > 0 then
		-- All of them, also those of files that nothing has asked for since.
		for _, path in ipairs(options.paths) do look_at(path) end
		if options.handed then look_at(options.handed.path) end
		return outputs, check.errors(), needed_by
	end

	-- types: { [path] = { [name] = true } }: what is named of each file
	local waiting, is_done, types = {}, {}, {}
	for index = #options.paths, 1, -1 do
		waiting[#waiting + 1] = options.paths[index]
	end
	local function add_types(path, wanted)
		types[path] = types[path] or {}
		for name in pairs(wanted) do
			types[path][name] = true
		end
	end
	local module
	if options.handed then
		local made = kept("handed", options.handed.path, { options.handed.name }, function()
			local sources, wrong = hand_out(check.facts, options.handed.path, options.handed.name)
			return sources or { problems = wrong }
		end)
		if not made then
			return outputs, check.errors(), needed_by
		end
		problems[#problems + 1] = made.failed
		for _, problem in ipairs(made.problems or {}) do
			problems[#problems + 1] = problem
		end
		if made.js then
			outputs[#outputs + 1] = { name = "handed.js", text = made.js }
			module = made.lua
		end
		for path, wanted in pairs(made.needs or {}) do
			add_types(path, wanted)
		end
	end
	while #waiting > 0 do
		local path = table.remove(waiting)
		local result = not is_done[path] and results[path]
		is_done[path] = true
		if result then
			problems[#problems + 1] = result.failed
			for _, problem in ipairs(result.problems or {}) do
				problems[#problems + 1] = problem
			end
			if result.text then
				local name = paths.output(path)
				outputs[#outputs + 1] = { name = name, text = result.text }
				outputs[#outputs + 1] = { name = name .. ".map", text = result.map }
			end
			for _, other in ipairs(keys(result.needs or {})) do
				local need = result.needs[other]
				add_types(other, need.types)
				if need.is_used and not options.replaced[other] then
					waiting[#waiting + 1] = other
					needed_by[other] = needed_by[other] or path
				end
			end
		end
	end
	if #problems > 0 then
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
				written[path] = kept("types", path, keys(types[path]), function()
					local text, needs = declare(check.facts, path, types[path])
					return { text = text, needs = needs }
				end) or {}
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
			outputs[#outputs + 1] = { name = (paths.output(path):gsub("%.js$", ".d.ts")), text = one.text }
		end
	end
	for _, one in ipairs(#problems == 0 and added or {}) do
		store.put(one[1], one[2])
	end
	if store then store.finish() end
	table.sort(outputs, function(a, b) return a.name < b.name end)
	return outputs, problems, needed_by, module
end
