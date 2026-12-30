-- Shows what is read of a command, or how much of many:
--
--   bin/luajit lua/commands/from_manuals/show_description.lua show FILE...      each command that these pages describe, with its options
--   bin/luajit lua/commands/from_manuals/show_description.lua count FILE...     one line for each page, and all of them together
--
-- FILE: a manual page, or what --help printed if its name ends in ".help", or completions for fish in ".fish". Nothing is run.
local ROOT = arg[0]:match("^(.*)/lua/commands/from_manuals/[^/]*$") or "."
local modules = dofile(ROOT .. "/lua/sandbox.lua").modules(ROOT .. "/lua/")
local description_reader = modules.require("commands.description_reader")

local function read_file(path)
	local file = io.open(path, "rb")
	local bytes = file and file:read("*a")
	if file then file:close() end
	return bytes
end

local function format_value(value)
	local text = value.command_value_type == "text" and value.name or value.name .. ":" .. value.command_value_type
	if #value.choices > 0 then text = text .. (value.has_only_listed_choices and "(" or "(~") .. table.concat(value.choices, "|") .. ")" end
	return (value.is_optional and "[" .. text .. "]" or text) .. (value.is_repeatable and "..." or "")
end

local mode = table.remove(arg, 1)
local totals = { pages = 0, pages_without_options = 0, commands = 0, options = 0, options_with_value = 0, forms = 0, statuses = 0, directives = 0, problems = 0, failed_pages = 0 }
for _, path in ipairs(arg) do
	local text = read_file(path)
	local ok, commands = pcall(description_reader.read_descriptions, path, text, function(name) return read_file((path:match("^(.*)/") or ".") .. "/" .. name:match("[^/]*$")) end)
	if not ok then
		totals.failed_pages = totals.failed_pages + 1
		print("BROKEN", path, commands)
		commands = {}
	end
	totals.pages = totals.pages + 1
	local page_counts = { options = 0, problems = 0, operands = 0 }
	for _, command in ipairs(commands) do
		totals.commands = totals.commands + 1
		totals.forms = totals.forms + #command.synopsis_forms
		totals.statuses = totals.statuses + #command.exit_statuses
		totals.directives = totals.directives + #command.format_directives
		totals.problems = totals.problems + #command.unparsed_texts
		page_counts.options, page_counts.problems = page_counts.options + #command.options, page_counts.problems + #command.unparsed_texts
		if mode == "show" then
			print("== " .. table.concat(command.words, " ") .. "  -- " .. command.summary)
			for _, form in ipairs(command.synopsis_forms) do
				local names = {}
				for _, operand in ipairs(form.operands) do names[#names + 1] = format_value(operand) end
				print("  form " .. table.concat(names, " ") .. (form.accepts_end_of_options_marker and " [--]" or ""))
			end
		end
		for _, option in ipairs(command.options) do
			totals.options = totals.options + 1
			local names = {}
			for _, name in ipairs(option.names) do
				local values = {}
				for _, value in ipairs(name.values) do values[#values + 1] = format_value(value) end
				names[#names + 1] = name.text .. (name.suffix_name and "[:" .. name.suffix_name .. "]" or "") .. (#values > 0 and " {" .. name.value_placement .. " " .. table.concat(values, " ") .. "}" or "")
			end
			if option.names[1] and #option.names[1].values > 0 then totals.options_with_value = totals.options_with_value + 1 end
			if mode == "show" then print("  " .. table.concat(names, ", ") .. "    # " .. option.text:gsub("\n.*", ""):sub(1, 60)) end
		end
		if mode == "show" then
			for _, named_description in ipairs(command.subcommands) do print("  command " .. named_description.name .. "    # " .. named_description.text:gsub("\n.*", ""):sub(1, 60)) end
			for _, status in ipairs(command.exit_statuses) do print("  exits with " .. status.code .. ": " .. status.text:gsub("\n.*", ""):sub(1, 80)) end
			for _, named_description in ipairs(command.format_directives) do print("  directive " .. named_description.name .. ": " .. named_description.text:gsub("\n.*", ""):sub(1, 80)) end
			for _, named_description in ipairs(command.environment_variables) do print("  variable " .. named_description.name) end
			for _, unparsed_text in ipairs(command.unparsed_texts) do print("  problem " .. unparsed_text) end
		end
	end
	if #commands == 0 or page_counts.options == 0 then totals.pages_without_options = totals.pages_without_options + 1 end
	if mode == "count" then print(("%5d %4d %s"):format(page_counts.options, page_counts.problems, path:match("[^/]*$"))) end
end
if mode == "count" then
	local parts = {}
	for name, value in pairs(totals) do parts[#parts + 1] = name .. " " .. value end
	table.sort(parts)
	print(table.concat(parts, ", "))
end
