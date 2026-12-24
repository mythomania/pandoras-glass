-- types.lua <file>...: checks the types of files, by docs/types.md: translates each with all that it requires, and
-- checks the result by the rules of the core. The standard input lists all Lua files of the repository, each followed by
-- a zero byte. All paths are from its root, which is the current directory. Prints the errors. What section 5 of that
-- document would find has to be written for now.
local outside = ...
local checker = require("names")
local repository = require("repository")
local source_file = require("source_file")
local typecheck = require("typecheck")

local paths = outside.arguments
local known, sources = {}, {}
-- A required file is looked for among these: the modules of the repository that exist.
for path in outside.input():gmatch("[^%z]+") do
	known[#known + 1] = path
end
local check = typecheck(checker(repository, outside.names, known), function(path)
	sources[path] = outside.read(path)
	return sources[path]
end)

local failures = 0
for _, path in ipairs(paths) do
	local _, errors = check(path)
	for _, problem in ipairs(errors) do
		failures = failures + 1
		outside.print_error(problem.file .. ":" .. source_file.place(sources[problem.file], problem.from) .. ": "
			.. problem.message)
	end
end
outside.print(("%d files, %d errors"):format(#paths, failures))
return failures == 0 and #paths > 0
