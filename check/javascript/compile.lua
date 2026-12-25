-- Files of Lua as modules of JavaScript, by docs/javascript.md.
--
-- compile(options) -> outputs, problems, needed_by, module
--   options: paths: what the page starts with; all that those require is compiled as well
--     known: a list of all Lua files. replaced: { [path] = true }: files for which there is JavaScript by hand, which has
--       its own types; TypeScript checks them where the compiled files use it. repository: that of repository.lua
--     handed?: { path, name }: the type of what the page is handed, see handed.lua. Then there is a "handed.js", and module
--       is the source of the Lua for the other side of the line
--     read(path): the source. new_check(): a new checker of checker.lua, with facts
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
	return is_needed
end

local function keys(map)
	local list = {}
	for key in pairs(map) do
		list[#list + 1] = key
	end
	table.sort(list)
	return list
end

return function(options)
	local outputs, problems, needed_by = {}, {}, {}
	local is_needed, results = find_needed(options), {}
	-- run(), or nil after a problem that says that the compiler failed.
	local function safely(path, run)
		local result, why = attempt(run)
		if not result then
			local message, help = refusals.inner(why)
			result = { failed = { file = path, from = 1, to = 1, message = message, help = help } }
		end
		return result
	end
	local check = options.new_check()
	for _, path in ipairs(options.paths) do
		check(path)
	end
	if options.handed then
		check(options.handed.path)
	end
	if #check.errors() > 0 then
		return outputs, check.errors(), needed_by
	end
	for _, path in ipairs(check.checked()) do
		if is_needed[path] and not options.replaced[path] then
			results[path] = safely(path, function()
				local result = lower(check.facts, path)
				if #result.problems == 0 then
					result.text, result.marks = print_js(result.statements)
				end
				return result
			end)
		end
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
		local made = safely(options.handed.path, function()
			local sources, wrong = hand_out(check.facts, options.handed.path, options.handed.name)
			return sources or { wrong = wrong }
		end)
		problems[#problems + 1] = made.failed
		for _, problem in ipairs(made.wrong or {}) do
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
				local file, depth = name:match("[^/]*$"), select(2, name:gsub("/", ""))
				outputs[#outputs + 1] = { name = name, text = result.text .. "//# sourceMappingURL=" .. file .. ".map\n" }
				outputs[#outputs + 1] = { name = name .. ".map",
					text = source_map(result.marks, options.read(path), ("../"):rep(depth) .. path, file) }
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
				written[path] = safely(path, function()
					local text, needs = declare(check.facts, path, types[path])
					return { text = text, needs = needs }
				end)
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
	table.sort(outputs, function(a, b) return a.name < b.name end)
	return outputs, problems, needed_by, module
end
