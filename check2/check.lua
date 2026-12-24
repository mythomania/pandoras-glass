-- check.lua [--time] <file>...: checks the types of files and of all that they require. The standard input lists all Lua
-- files of the repository, each followed by a zero byte. All paths are from its root, which is the current directory.
-- Prints the errors.
local outside = ...
local checker = require("checker")
local show_all = require("errors").show_all

local paths = outside.arguments
local show_time = paths[1] == "--time"
if show_time then
	table.remove(paths, 1)
end
local known, sources = {}, {}
for path in outside.input():gmatch("[^%z]+") do
	known[#known + 1] = path
end
local start = outside.clock()
local check = checker(require("repository"), outside.names, known, function(path)
	sources[path] = sources[path] or outside.read(path)
	return sources[path]
end)
for _, path in ipairs(paths) do
	local before = outside.clock()
	check(path)
	if show_time then
		outside.print(("%6.0f ms  %s"):format((outside.clock() - before) * 1000, path))
	end
end
local errors = check.errors()
if #errors > 0 then
	outside.print_error(show_all(errors, function(path)
		return sources[path]
	end))
end
outside.print(("%d files, %d errors, %.2f s"):format(#paths, #errors, outside.clock() - start))
return #errors == 0 and #paths > 0
