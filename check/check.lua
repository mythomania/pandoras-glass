-- check.lua [--time] <file>...: checks the types of files and of all that they require. The standard input lists all Lua
-- files of the repository, each followed by a zero byte. All paths are from its root, which is the current directory.
-- Prints the errors.
-- check.lua [--time] --all: checks those that repository.lua lists for it instead, and names the ones that can't be checked.
local outside = ...
local checker = require("checker")
local in_order = require("in_order")
local repository = require("repository")
local show_all = require("errors").show_all

local paths = outside.arguments
local show_time = paths[1] == "--time"
if show_time then
	table.remove(paths, 1)
end
local is_all = paths[1] == "--all"
local known = {}
for path in outside.input():gmatch("[^%z]+") do
	if path:find("%.lua$") then known[#known + 1] = path end
end
local unchecked = {}
if is_all then
	paths = {}
	for _, path in ipairs(known) do
		for _, directory in ipairs(repository.typed) do
			if path:sub(1, #directory) == directory and repository.untyped[path] then
				unchecked[path] = repository.untyped[path]
			elseif path:sub(1, #directory) == directory then
				paths[#paths + 1] = path
			end
		end
	end
end
local start = outside.clock()
-- Of all files that were read. Sources are only kept if an error shows them. seen: read more than once
local hashes, seen = {}, {}
local function read(path)
	if seen[path] then
		return seen[path], hashes[path]
	end
	local source = outside.read(path)
	local hash = outside.sha256(source)
	if hashes[path] and hash ~= hashes[path] then
		error(path .. " was changed while it was checked. Run it again", 0)
	end
	seen[path] = hashes[path] and source
	hashes[path] = hash
	return source, hash
end
local cache = outside.cache()
local check = checker(repository, outside.names, known, read, false, cache)
for _, path in ipairs(paths) do
	local before = outside.clock()
	check(path)
	if show_time then
		outside.print(("%6.0f ms  %s"):format((outside.clock() - before) * 1000, path))
	end
end
if cache then
	cache.finish()
end
local errors = {}
for _, one in ipairs(check.errors()) do
	-- Another file can require one that isn't checked.
	if not unchecked[one.file] then
		errors[#errors + 1] = one
	end
end
if #errors > 0 then
	outside.print_error(show_all(errors, read))
end
local reasons = {}
for path, reason in in_order(unchecked) do
	reasons[#reasons + 1] = "\n  " .. path .. ": it " .. reason
end
outside.print(("types: %d files, %d errors, %.2f s"):format(#paths, #errors, outside.clock() - start)
	.. (is_all and "; " .. #reasons .. " not checked for types:" .. table.concat(reasons) or ""))
return #errors == 0 and #paths > 0
