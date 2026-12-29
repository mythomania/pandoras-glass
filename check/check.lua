-- check.lua [--time] <file>...: checks the types of files and of all that they require. The standard input lists all Lua
-- files of the repository, each followed by a zero byte. All paths are from its root, which is the current directory.
-- Prints the errors.
-- check.lua [--time] --all: checks those that repository.lua lists for it instead, and names the ones that can't be checked.
-- check.lua --workers <count> ...: as either, with so many more processes that check files at the same time and keep
--   the results, see workers.lua. What is printed is the same.
-- check.lua --worker <pipe> <number>: one of those. The standard input has the number of Lua files, a line for each,
--   and then a line for each file to check. When one is done, it writes its number and the path to the pipe.
local outside = ...
local checker = require("checker")
local start_workers = require("workers")
local in_order = require("in_order")
local repository = require("repository")
local show_all = require("errors").show_all

local paths = outside.arguments
local show_time = paths[1] == "--time"
if show_time then
	table.remove(paths, 1)
end
local worker_count = paths[1] == "--workers" and tonumber(paths[2])
if worker_count then
	table.remove(paths, 1)
	table.remove(paths, 1)
end
local is_all = paths[1] == "--all"
local is_worker = paths[1] == "--worker"
local known = {}
if is_worker then
	for index = 1, tonumber(outside.line()) do
		known[index] = outside.line()
	end
else
	for path in outside.input():gmatch("[^%z]+") do
		if path:find("%.lua$") then known[#known + 1] = path end
	end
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
if is_worker then
	local answer = outside.writer(paths[2])
	for path in outside.line do
		-- A file that can't be checked here fails for whoever started this, and says why there.
		attempt(function()
			check(path)
		end)
		answer(paths[3] .. " " .. path)
	end
	return true
end
local left, first = paths, {}
if worker_count and worker_count > 1 and check.find_kept then
	left, first = check.find_kept(paths)
	-- A few files that the others wait for are walked here: often all others are found kept after that, as nothing
	-- that they use has changed. Other processes only pay where many files can be walked at once.
	local rounds = 0
	while #first > 0 and #first < 2 * worker_count and rounds < 3 do
		for _, path in ipairs(first) do
			check(path)
		end
		left, first = check.find_kept(left)
		rounds = rounds + 1
	end
end
local started = #first >= 2 * (worker_count or math.huge) and outside.start_workers(worker_count, { "--worker" })
if started then
	for index = 1, worker_count do
		started.send(index, tostring(#known))
		for _, path in ipairs(known) do
			started.send(index, path)
		end
	end
	start_workers(started, worker_count, left, function(path)
		-- All that a source names so, also in a comment.
		local found = {}
		local source = attempt(function()
			return outside.read(path)
		end)
		for name in (source or ""):gmatch("require%s*%(?%s*[\"']([^\"'\n]+)[\"']") do
			local other = check.resolve(path, name)
			if other and not check.is_done(other) then
				found[#found + 1] = other
			end
		end
		return found
	end)
end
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
-- Counted here and not taken from the list, so that a file that was left out isn't counted.
local done = 0
for _, path in ipairs(paths) do
	if check.is_done(path) then
		done = done + 1
	else
		outside.print_error(path .. ": it wasn't checked")
	end
end
local reasons = {}
for path, reason in in_order(unchecked) do
	reasons[#reasons + 1] = "\n  " .. path .. ": it " .. reason
end
outside.print(("types: %d files, %d errors, %.2f s"):format(done, #errors, outside.clock() - start)
	.. (is_all and "; " .. #reasons .. " not checked for types:" .. table.concat(reasons) or ""))
return #errors == 0 and #paths > 0 and done == #paths
