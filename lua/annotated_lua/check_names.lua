-- check_names.lua: checks syntax and names of the codebase whose files are read from the standard input: paths from the root of the repository,
-- which is the current directory, each with a zero byte after it. Prints the errors.
-- Also holds them to the conventions of repository.lua, all files together, so only once each of them can be read.
-- check_names.lua --shorten <list>: prints instead what is left of that list of exceptions without what no longer belongs there.
local outside = ...
local checker = require("annotated_lua.names")
local conventions = require("annotated_lua.conventions")
local declared = require("annotated_lua.declared")
local repository = require("pdog.conventions")
local show_all = require("annotated_lua.errors").show_all
local signatures_below = require("annotated_lua.signatures_below")
local source_file = require("annotated_lua.source_file")
local syntax = require("annotated_lua.syntax")

local files = {}
for path in outside.input():gmatch("[^%z]+") do
	if path:find("%.lua$") then files[#files + 1] = path end
end
local check = checker(repository, outside.names, files)

local shortened = outside.arguments[1] == "--shorten" and outside.arguments[2]
local function is_ours(path, source)
	for _, pattern in ipairs(repository.generated_file_patterns) do
		if source:find(pattern) then return false end
	end
	return not repository.named_by_others[path]
end

local all = declared.start()
local is_readable = true
local failures = 0
-- For change.lua, which has another use for what this finds than printing it
local taken = outside.take_result and {}
for _, path in ipairs(files) do
	local source = outside.read(path)
	local chunk, problem = syntax.parse(source)
	local errors = { problem }
	if chunk then
		local result
		result, errors = check(path, chunk)
		if is_ours(path, source) then all.add(path, chunk, result, true) end
		for _, one in ipairs(signatures_below(source, chunk)) do
			errors[#errors + 1] = one
		end
	else
		is_readable = false
	end
	for _, found in ipairs(errors) do
		failures = failures + 1
		found.file = path
		if taken then
			taken[#taken + 1] = found
		else
			outside.print_error(show_all({ found }, function()
				return source
			end))
		end
	end
end
if is_readable then
	local missing = all.missing()
	while missing[1] do
		for _, path in ipairs(missing) do
			local chunk = syntax.parse(outside.read(path))
			all.add(path, chunk, (check(path, chunk)), false)
		end
		missing = all.missing()
	end
	if taken then
		return outside.take_result(taken, all.finish())
	end
	local errors, lists = conventions.check(repository.conventions, all.finish(), outside.read)
	if shortened then
		outside.print((assert(lists[shortened], "no convention has this list"):gsub("\n$", "")))
		return true
	end
	for _, found in ipairs(errors) do
		failures = failures + 1
		outside.print_error(source_file.show(found, outside.read))
	end
end
if taken then
	return outside.take_result(taken, {})
end
outside.print(("names: %d files, %d errors"):format(#files, failures))
return failures == 0 and #files > 0
