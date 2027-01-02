-- check.lua [--time] <file>...: checks the types of files and of all that they require. The standard input lists all Lua
-- files of the repository, each followed by a zero byte. All paths are from its root, which is the current directory.
-- Prints the errors.
-- check.lua [--time] --all: checks those that repository.lua lists for it instead, only the names in files without types, and names those files.
-- check.lua --shorten <list> --all: prints instead what is left of that list of exceptions without what no longer belongs there. Fails if any file has an error, as then not all is known.
-- Also holds the files to the conventions of repository.lua about functions, interfaces and loaded implementations. Only with --all does it say what no longer belongs into their lists.
-- check.lua --workers <count> ...: as either, with so many more processes that check files at the same time and keep
--   the results, see workers.lua. What is printed is the same.
-- check.lua --worker <pipe> <number>: one of those, which worker.lua starts. It reads the number of Lua files, a line for each,
--   and then a line for each file to check. When one is done, it writes its number and the path.
local outside = ...
local checker = require("annotated_lua.checker")
local conventions = require("annotated_lua.conventions")
local start_workers = require("annotated_lua.workers")
local in_order = require("annotated_lua.in_order")
local repository = require("pdog.conventions")
local show_all = require("annotated_lua.errors").show_all
local typed = require("annotated_lua.typed")

local paths = outside.arguments
local show_time = paths[1] == "--time"
if show_time then
	table.remove(paths, 1)
end
local shortened = paths[1] == "--shorten" and paths[2]
if shortened then
	table.remove(paths, 1)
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
-- unchecked: those whose errors are left out. untyped: why each file without types has none. named: those of them whose names are checked, which are also in paths
local unchecked, untyped, named, untyped_count = {}, {}, {}, 0
-- For those that a folder stands for: which one, and how many are in each
local whole, counts = {}, {}
if is_all then
	paths = {}
	for _, path in ipairs(known) do
		local is_typed, reason, folder, unchecked_because = typed(repository, path)
		if is_typed then
			paths[#paths + 1] = path
		elseif reason then
			if unchecked_because then
				unchecked[path], reason = true, reason .. ", and names in it aren't checked, as it " .. unchecked_because
			else
				named[path], paths[#paths + 1] = true, path
			end
			untyped[path], untyped_count = reason, untyped_count + 1
			whole[path], counts[folder or path] = folder, (counts[folder or path] or 0) + 1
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
		pcall(function()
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
		local worked, source = pcall(function()
			return outside.read(path)
		end)
		if not worked then source = nil end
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
-- change.lua runs this and has another use for what it finds than printing it.
if outside.take_result then
	return outside.take_result(errors, check.convention_declarations())
end
-- What an entry of a list is about is only known if that file was checked and has no error.
local is_all_known = is_all and #errors == 0
if shortened and not is_all_known then
	outside.print_error(errors[1] and show_all(errors, read) or "--shorten needs --all")
	return false
end
local broken, lists = conventions.check(repository.conventions, check.convention_declarations(), read)
if shortened then
	outside.print((assert(lists[shortened], "no convention that this program checks has this list"):gsub("\n$", "")))
	return true
end
for _, one in ipairs(broken) do
	if is_all_known or not lists[one.file] then errors[#errors + 1] = one end
end
if #errors > 0 then
	outside.print_error(show_all(errors, read))
end
-- Counted here and not taken from the list, so that a file that was left out isn't counted.
local done, named_count = 0, 0
for _, path in ipairs(paths) do
	if check.is_done(path) then
		done, named_count = done + (named[path] and 0 or 1), named_count + (named[path] and 1 or 0)
	else
		outside.print_error(path .. ": it wasn't checked")
	end
end
local reasons = {}
for path, reason in in_order(untyped) do
	if not whole[path] then
		reasons[#reasons + 1] = "\n  " .. path .. ": it " .. reason
	elseif counts[whole[path]] then
		reasons[#reasons + 1], counts[whole[path]] = ("\n  %s: each of %d files %s"):format(whole[path], counts[whole[path]], reason), nil
	end
end
outside.print(("types: %d files, %d errors, %.2f s"):format(done, #errors, outside.clock() - start)
	.. (is_all and "; " .. untyped_count .. " not checked for types, but " .. named_count .. " of them for names:" .. table.concat(reasons) or ""))
return #errors == 0 and #paths > 0 and done + named_count == #paths
