-- types.lua <file>...: checks the types of files and of all that they require, by docs/types.md: translates them, and
-- checks the result by the rules of the core. The standard input lists all Lua files of the repository, each followed by
-- a zero byte. All paths are from its root, which is the current directory. Prints the errors.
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
local _, check_all = typecheck(checker(repository, outside.names, known), function(path)
	sources[path] = outside.read(path)
	return sources[path]
end)

local errors = check_all(paths)
table.sort(errors, function(a, b)
	if a.file ~= b.file then
		return a.file < b.file
	elseif a.from ~= b.from then
		return a.from < b.from
	end
	return a.message < b.message
end)
for _, problem in ipairs(errors) do
	outside.print_error(problem.file .. ":" .. source_file.place(sources[problem.file], problem.from) .. ": "
		.. problem.message)
end
outside.print(("%d files, %d errors"):format(#paths, #errors))
return #errors == 0 and #paths > 0
