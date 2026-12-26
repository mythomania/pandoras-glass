-- check_names.lua: checks syntax and names of the codebase whose files are read from the standard input: paths from the root of the repository,
-- which is the current directory, each with a zero byte after it. Prints the errors.
local outside = ...
local checker = require("names")
local repository = require("repository")
local source_file = require("source_file")
local syntax = require("syntax")

local files = {}
for path in outside.input():gmatch("[^%z]+") do
	if path:find("%.lua$") then files[#files + 1] = path end
end
local check = checker(repository, outside.names, files)

local failures = 0
for _, path in ipairs(files) do
	local source = outside.read(path)
	local chunk, problem = syntax.parse(source)
	local errors = { problem }
	if chunk then
		errors = select(2, check(path, chunk))
	end
	for _, found in ipairs(errors) do
		failures = failures + 1
		found.file = path
		outside.print_error(source_file.show(found, function()
			return source
		end))
	end
end
outside.print(("names: %d files, %d errors"):format(#files, failures))
return failures == 0 and #files > 0
