-- Shows what is read of a command, or how much of many:
--
--   bin/luajit lua/commands/from_manuals/show_description.lua show FILE...      each command that these pages describe, with its options
--   bin/luajit lua/commands/from_manuals/show_description.lua count FILE...     one line for each page, and all of them together
--
-- FILE: a manual page, or what --help printed if its name ends in ".help", or completions for fish in ".fish". Nothing is run.
local ROOT = arg[0]:match("^(.*)/lua/commands/from_manuals/[^/]*$") or "."
local modules = dofile(ROOT .. "/lua/sandbox.lua").modules(ROOT .. "/lua/")
local sources = modules.require("commands.reader_selection")

local function read(path)
	local file = io.open(path, "rb")
	local bytes = file and file:read("*a")
	if file then file:close() end
	return bytes
end

local function show_value(value)
	local text = value.kind == "text" and value.name or value.name .. ":" .. value.kind
	if #value.choices > 0 then text = text .. (value.is_closed and "(" or "(~") .. table.concat(value.choices, "|") .. ")" end
	return (value.is_optional and "[" .. text .. "]" or text) .. (value.is_many and "..." or "")
end

local mode = table.remove(arg, 1)
local totals = { pages = 0, none = 0, commands = 0, options = 0, valued = 0, forms = 0, statuses = 0, directives = 0, problems = 0, broken = 0 }
for _, path in ipairs(arg) do
	local text = read(path)
	local ok, commands = pcall(sources.read, path, text, function(name) return read((path:match("^(.*)/") or ".") .. "/" .. name:match("[^/]*$")) end)
	if not ok then
		totals.broken = totals.broken + 1
		print("BROKEN", path, commands)
		commands = {}
	end
	totals.pages = totals.pages + 1
	local count = { options = 0, problems = 0, operands = 0 }
	for _, command in ipairs(commands) do
		totals.commands = totals.commands + 1
		totals.forms = totals.forms + #command.forms
		totals.statuses = totals.statuses + #command.statuses
		totals.directives = totals.directives + #command.directives
		totals.problems = totals.problems + #command.problems
		count.options, count.problems = count.options + #command.options, count.problems + #command.problems
		if mode == "show" then
			print("== " .. table.concat(command.command_path, " ") .. "  -- " .. command.summary)
			for _, form in ipairs(command.forms) do
				local names = {}
				for _, operand in ipairs(form.operands) do names[#names + 1] = show_value(operand) end
				print("  form " .. table.concat(names, " ") .. (form.ends_options and " [--]" or ""))
			end
		end
		for _, option in ipairs(command.options) do
			totals.options = totals.options + 1
			local names = {}
			for _, name in ipairs(option.names) do
				local values = {}
				for _, value in ipairs(name.values) do values[#values + 1] = show_value(value) end
				names[#names + 1] = name.text .. (name.suffix and "[:" .. name.suffix .. "]" or "") .. (#values > 0 and " {" .. name.how .. " " .. table.concat(values, " ") .. "}" or "")
			end
			if option.names[1] and #option.names[1].values > 0 then totals.valued = totals.valued + 1 end
			if mode == "show" then print("  " .. table.concat(names, ", ") .. "    # " .. option.text:gsub("\n.*", ""):sub(1, 60)) end
		end
		if mode == "show" then
			for _, named in ipairs(command.commands) do print("  command " .. named.name .. "    # " .. named.text:gsub("\n.*", ""):sub(1, 60)) end
			for _, status in ipairs(command.statuses) do print("  exits with " .. status.code .. ": " .. status.text:gsub("\n.*", ""):sub(1, 80)) end
			for _, named in ipairs(command.directives) do print("  directive " .. named.name .. ": " .. named.text:gsub("\n.*", ""):sub(1, 80)) end
			for _, named in ipairs(command.variables) do print("  variable " .. named.name) end
			for _, problem in ipairs(command.problems) do print("  problem " .. problem) end
		end
	end
	if #commands == 0 or count.options == 0 then totals.none = totals.none + 1 end
	if mode == "count" then print(("%5d %4d %s"):format(count.options, count.problems, path:match("[^/]*$"))) end
end
if mode == "count" then
	local parts = {}
	for name, value in pairs(totals) do parts[#parts + 1] = name .. " " .. value end
	table.sort(parts)
	print(table.concat(parts, ", "))
end
