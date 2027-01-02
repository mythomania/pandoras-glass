-- cache_test.lua [<seed>]: does cache.lua lose only what it says, and never give a wrong value? kept_test.lua has only a likeness of it.
--   in one process: what goes and what stays, by checks that are only said to be some, and how large the database gets
--   in many at once over one database: every value is that of its key, while some are killed at any moment and while the file is damaged under them
-- cache_test.lua work <seed> <count>: one of those processes: `count` made-up checks. It fails if a value is wrong
-- cache_test.lua goes | size <folder>: the first part, in a process of its own, as each finds the database by its environment
local outside = ...
local random = outside.random
local part = outside.arguments[1]

-- The value of a key follows from these two, so anybody can tell a wrong one.
local function value_of(name, version)
	local text = ("%s %d "):format(name, version)
	return { text, { version, true, name = name }, text:rep((version * 37 + #name * 11) % 400) }
end
local function is_value(value, name, version)
	local right = value_of(name, version)
	return type(value) == "table" and value[1] == right[1] and value[3] == right[3] and value[2][1] == version and value[2].name == name
end

if part == "work" then
	local store = assert(outside.cache(), "the database can't be opened")
	local next_number = random(tonumber(outside.arguments[2]))
	for _ = 1, tonumber(outside.arguments[3]) do
		local version = next_number(12)
		for number = 1, 30 do
			local name = "file " .. number
			local key = store.entry_key(name, tostring(version))
			local other = store.beside(key, "other")
			local found = store.get(key)
			if found ~= nil and not is_value(found, name, version) then
				outside.print_error("a wrong value of " .. name)
				return false
			end
			if found == nil then store.put(key, value_of(name, version)) end
			if not store.has(key, other) then store.put(other, value_of(name .. " other", version)) end
			found = store.get(other)
			if found ~= nil and not is_value(found, name .. " other", version) then
				outside.print_error("a wrong value beside " .. name)
				return false
			end
		end
		store.finish()
	end
	return true
end

local programs = outside.programs()
local seed = tonumber(part) or 1
local failures = 0
local function expect(is_right, what)
	if not is_right then
		failures = failures + 1
		outside.print("FAIL " .. what)
	end
end

if part == "goes" or part == "size" then
	local store = assert(outside.cache(), "the database can't be opened")
	-- One check, which needs this version of these names. Returns how many it found.
	local function check(names, version)
		local found = 0
		for _, name in ipairs(names) do
			local key = store.entry_key(name, tostring(version))
			if store.has(key) then found = found + 1 else store.put(key, value_of(name, version)) end
		end
		store.finish()
		return found
	end
	local function list(what, count)
		local names = {}
		for index = 1, count do names[index] = what .. index end
		return names
	end
	local function is_there(name) return store.has(store.entry_key(name, "0")) end

	if part == "size" then
		local folder, names, sizes = outside.arguments[2], list("edited ", 20), {}
		for version = 1, 300 do
			check(names, version)
			sizes[version] = programs.files.stat(folder .. "/results-1").size
		end
		expect(sizes[300] <= sizes[100] * 1.1, ("the database grows: %d bytes after 100 versions, and %d after 300"):format(sizes[100], sizes[300]))
		expect(#programs.list_names(folder) <= 2, "there are more files than the database and its journal")
		return failures == 0
	end
	local untouched, busy = list("untouched ", 50), list("busy ", 5)
	check(untouched, 1)
	for version = 1, 500 do check(busy, version) end
	expect(check(untouched, 1) == 50, "what nobody checks is lost while other files change")
	check(busy, 501)
	for _ = 1, 500 do check(busy, 502) end
	expect(check(busy, 501) == 5, "a version is lost because another one is checked often")

	local large = list("large ", 5000)
	check(large, 1)
	expect(check(large, 1) == 5000, "a check of many files doesn't find all that the one before it made")

	local once = list("once ", 20)
	for version = 0, 16 do check(once, version) end
	expect(is_there(once[1]), "a result that was used once is lost before there are 16 newer ones")
	check(once, 17)
	expect(not is_there(once[1]), "a result that was used once stays when there are 17 newer ones")

	-- Uses are counted by chance, so this is about how many of many are there.
	local count = 0
	for round = 1, 20 do
		local often = list("often " .. round .. " ", 1)
		for _ = 1, 16 do check(often, 0) end
		for version = 1, 48 do check(often, version) end
		count = count + (is_there(often[1]) and 1 or 0)
	end
	expect(count >= 15, ("only %d of 20 results that were used 16 times are there when there are 48 newer ones"):format(count))
	return failures == 0
end

return programs.with_temporary_folder(function(work)
	for _, own in ipairs({ "goes", "size" }) do
		local code, text = programs.run(programs.create_annotated_lua_command({ "tests/cache_test.lua", own, work .. "/" .. own .. "/pdog-check" }), { input = "", output = "text", stderr = "output", environment_changes = { XDG_CACHE_HOME = work .. "/" .. own } })
		expect(code == 0, text)
	end

	local jobs, shared = {}, work .. "/shared"
	programs.make_dirs(shared)
	local function add(index, count, seconds)
		jobs[#jobs + 1] = { name = tostring(index), is_killed = seconds ~= nil, command = programs.create_annotated_lua_command({ "tests/cache_test.lua", "work", ("%d"):format(seed * 100 + index), ("%d"):format(count) }),
			options = { input = "", output = "text", stderr = "output", timeout_seconds = seconds or 60, environment_changes = { XDG_CACHE_HOME = shared } } }
	end
	local function run_all(what)
		programs.run_all(jobs, 8, function(job, code, text) expect(code == 0 or job.is_killed and text == "", what .. ": " .. text .. " (ends with " .. code .. ")") end)
		jobs = {}
	end
	for index = 1, 8 do add(index, 10) end
	for index = 9, 24 do add(index, 1000, 0.05 + 0.02 * index) end
	for index = 25, 32 do add(index, 10) end
	run_all("many processes, of which some are killed")
	local path, next_number = shared .. "/pdog-check/results-1", random(seed)
	for round = 1, 12 do
		-- Whoever finds that it's damaged deletes it.
		if not programs.files.stat(path) then
			add(round * 10 + 100, 5)
			run_all("a new database")
		end
		local bytes = programs.read_file(path)
		for _ = 1, round do
			-- As when the computer stopped before some pages were written
			local page = next_number(0, math.max(0, math.floor(#bytes / 4096) - 1))
			bytes = bytes:sub(1, page * 4096) .. (next_number(2) == 1 and ("\0"):rep(4096) or bytes:sub(1, 4096)) .. bytes:sub(page * 4096 + 4097)
		end
		programs.replace_file(path, round == 12 and bytes:sub(1, math.floor(#bytes / 2)) or bytes)
		for index = 1, 2 do add(round * 10 + index + 100, 5) end
		run_all("a damaged database")
	end
	outside.print(("cache: %d failures"):format(failures))
	return failures == 0
end)
