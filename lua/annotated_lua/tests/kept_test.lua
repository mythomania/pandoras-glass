-- kept_test.lua [<seed> [<count>]]: does a check that uses what earlier runs kept, or other processes, print what a check
-- without any of that prints? A wrong "0 errors" from a result that is out of date is how the checker would be unsound
-- here without any other test noticing: they all call the checker directly. seed, count: 1 and 6 without them
-- kept_test.lua show: prints what a check without a cache prints after each step
-- kept_test.lua trees: prints the written steps as files, for tests/kept.lua, which checks them with real processes
--
-- A made-up repository is edited step by step: the written steps of kept_steps.lua, then `count` random edits to the same
-- files, then as many steps on random programs of modules.lua, of which one file is replaced at a time, and then
-- `count` edits to each of `count / 2` such programs. After each step, check.lua itself checks it here, as a program
-- with an outside of its own, in these ways, which all have to print the same:
--   alone: without a cache
--   empty: with an empty cache
--   kept: with the cache of all steps before
--   processes: with an empty cache and other processes
--   both: with a cache of all steps before and other processes; at every third step a third of its entries are gone,
--     so that the processes have files to walk beside what is kept
--   lost: with a cache of all steps before in which entries disappear while it runs, as when somebody deletes the folder
-- The cache is in memory and has the interface of cache.lua, which can't be loaded inside. Another process is check.lua
-- --worker as a coroutine with a checker of its own. It stands still at any use of the cache, so that the processes
-- run in each other's way as real ones do, in an order that the seed decides; some end in the middle of a file.
--
-- It also holds the checker to what it says of its work, which no output shows:
--   no file is walked that can't have another result: one that is as it was when its lane last checked it, without an
--     error, and that requires no file that changed, however far away
--   a file is parsed once in a run, and twice only if it is in or above a circle
--   a written step can say which files are walked with the cache of the steps before, see kept_steps.lua
--   a process is told a file once those that it requires are done, and no file twice, as workers.lua says
--   the cache is told once that the run is done, and processes that were started are ended
--   the process that prints reads what a file requires from the cache once
local outside = ...
local syntax
local in_order = require("annotated_lua.in_order")
local next_program = require("annotated_lua.tests.modules")
local written = require("annotated_lua.tests.kept_steps")

local HEX = ("%02x"):rep(32)

-- A copy of what a store may hold: numbers, strings, booleans and tables of them. On disk nothing is shared either.
local function copy(value)
	local kind = type(value)
	if kind == "table" then
		local made = {}
		for key, field in pairs(value) do
			made[copy(key)] = copy(field)
		end
		return made
	end
	assert(kind == "number" or kind == "string" or kind == "boolean", "a store can't hold a " .. kind)
	return value
end

local function encode_one(value)
	local kind = type(value)
	if kind == "string" then
		return "s" .. #value .. ":" .. value
	elseif kind == "number" then
		local text = ("%.17g"):format(value)
		assert(tonumber(text) == value, "a number that doesn't come back: " .. text)
		return "n" .. text .. ";"
	end
	assert(kind == "boolean", "a list can't have a " .. kind)
	return value and "t" or "f"
end

-- A store like that of cache.lua over `entries`. pause(): called at each use of what is kept. is_lost?(): whether an
-- entry that is asked for has just been deleted
local function new_store(entries, pause, is_lost)
	local store = {}
	function store.key(...)
		local parts = { ... }
		for index, part in ipairs(parts) do
			parts[index] = #part .. " " .. part
		end
		return HEX:format(outside.sha256(table.concat(parts)):byte(1, 32))
	end
	function store.entry_key(name, ...) return store.key("entry", name, ...) end
	function store.beside(key, ...) return store.key("beside", key, ...) end
	function store.encode(list)
		local parts = {}
		for index = 1, #list do
			parts[index] = encode_one(list[index])
		end
		return table.concat(parts)
	end
	function store.decode(text)
		local list, at = {}, 1
		while at <= #text do
			local kind = text:sub(at, at)
			if kind == "s" then
				local colon = text:find(":", at, true)
				local length = tonumber(text:sub(at + 1, colon - 1))
				list[#list + 1], at = text:sub(colon + 1, colon + length), colon + length + 1
			elseif kind == "n" then
				local last = text:find(";", at, true)
				list[#list + 1], at = tonumber(text:sub(at + 1, last - 1)), last + 1
			else
				list[#list + 1], at = kind == "t", at + 1
			end
		end
		return list
	end
	function store.stream()
		return {}
	end
	function store.add(one, value)
		one[#one + 1] = encode_one(value)
	end
	function store.text_of(one)
		return table.concat(one)
	end
	function store.key_of(one)
		return store.key("stream", outside.sha256(table.concat(one)))
	end
	local function find(key)
		pause()
		if is_lost and entries[key] ~= nil and is_lost() then
			entries[key] = nil
		end
		return entries[key]
	end
	function store.has(...)
		for _, key in ipairs({ ... }) do
			if find(key) == nil then
				return false
			end
		end
		return true
	end
	function store.get(key)
		local found = find(key)
		return found ~= nil and copy(found) or nil
	end
	function store.put(key, value)
		pause()
		entries[key] = copy(value)
	end
	function store.finish() end
	return store
end

-- The checker as this file reads it, with modules of its own: check.lua is a program that no file can require, and has
-- to find the same modules as what is looked at here.
local load_inside
do
	local loaded, globals = {}, outside.globals()
	function load_inside(name)
		local own = name:match("^annotated_lua%.(.*)$")
		local source = outside.read(outside.directory .. (own and "" or "../") .. (own or name):gsub("%.", "/") .. ".lua")
		if name == "annotated_lua.readonly" and outside.readonly_mode then
			source = source:gsub("mode = nil", ("mode = %q"):format(outside.readonly_mode), 1)
		end
		return outside.load_text(source, name, setmetatable({}, { __index = globals }))
	end
	function globals.require(name)
		if name == "bit" then
			return require("bit")
		elseif loaded[name] == nil then
			local result = load_inside(name)()
			loaded[name] = result == nil or result
		end
		return loaded[name]
	end
	syntax = globals.require("annotated_lua.syntax")
end
-- check.lua with an outside of its own.
local run_program = load_inside("annotated_lua.check")

-- Which file is parsed how often, by the process that does it: counts[process][path]. 0 is the one that prints.
local counts, process, path_of = {}, 0, {}
local parse = syntax.parse
function syntax.parse(source, ...)
	local path = path_of[source]
	if path then
		counts[process] = counts[process] or {}
		counts[process][path] = (counts[process][path] or 0) + 1
	end
	return parse(source, ...)
end


-- The files that a file names in a `require`, as paths of the tree.
local function requires_of(tree, path)
	local found = {}
	for name in tree[path]:gmatch("require%(\"([%w_.]+)\"%)") do
		local other = "lua/" .. name:gsub("%.", "/") .. ".lua"
		if tree[other] then
			found[#found + 1] = other
		end
	end
	return found
end

-- Checks all files of a tree: { [path] = source }. how: { entries?, count?, random, loses? }: the cache, how many other
-- processes, what decides their order, and whether entries disappear. -> what it printed, what went wrong beside that,
-- and which files were parsed how often by whom
local function check_tree(tree, how)
	local paths, printed, wrong = {}, {}, {}
	for path in in_order(tree) do
		paths[#paths + 1] = path
	end
	counts, process, path_of = {}, 0, {}
	for path, source in pairs(tree) do
		-- Of two files with the same source, nobody can say which one is parsed.
		path_of[source] = path_of[source] == nil and path
	end
	local random = how.random
	local function given_for(arguments, pause)
		local given = {}
		for name, value in pairs(outside) do
			given[name] = value
		end
		given.arguments = arguments
		function given.read(path)
			-- All functions without declared types , all undeclared interfaces and all loaded implementations are errors here, so what is kept of them shows in what is printed.
			return tree[path] or path:find("^data/conventions/") and "" or error("cannot read " .. path, 0)
		end
		function given.clock()
			return 0
		end
		function given.cache()
			return how.entries and new_store(how.entries, pause, how.loses and function()
				return random(12) == 1
			end or nil)
		end
		return given
	end

	local main = given_for(how.count and { "--workers", tostring(how.count), "--all" } or { "--all" }, function() end)
	function main.input()
		return table.concat(paths, "\0") .. "\0"
	end
	function main.print(text)
		printed[#printed + 1] = text
	end
	main.print_error = main.print
	local finished, unstopped = 0, 0
	-- has_missing: a file requires one that isn't there. Then what is kept of what it requires counts as not found.
	local has_missing = false
	for _, source in pairs(tree) do
		for name in source:gmatch("require%(\"([%w_.]+)\"%)") do
			has_missing = has_missing or not tree["lua/" .. name:gsub("%.", "/") .. ".lua"]
		end
	end
	function main.cache()
		local store = how.entries and new_store(how.entries, function() end, how.loses and function()
			return random(12) == 1
		end or nil)
		if store then
			function store.finish()
				finished = finished + 1
			end
			-- checker.lua: what is read of a file while only kept results are looked for is there when it is asked again.
			local get, key_of, required, gets = store.get, store.entry_key, {}, {}
			function store.entry_key(name, kind, ...)
				local key = key_of(name, kind, ...)
				required[key] = kind == "requires" or nil
				return key
			end
			function store.get(key)
				local found = get(key)
				if required[key] and found ~= nil and not how.loses and not has_missing then
					gets[key] = (gets[key] or 0) + 1
					if gets[key] == 2 then
						wrong[#wrong + 1] = "what a file requires is read from the cache twice"
					end
				end
				return found
			end
		end
		return store
	end
	function main.start_workers(count, arguments)
		-- others[index]: { thread, lines, is_waiting, is_done, before, doing }. lines: those sent to it that it hasn't
		--   read. before: how many of them come before the files that it is told. doing: the file that it is at
		-- told: the files that processes were told, in that order. waited[path]: those that weren't done when it was
		--   told, if any process was at a file then
		local others, answers, is_closed = {}, {}, false
		local told, waited, busy = {}, {}, {}
		unstopped = unstopped + 1
		for index = 1, count do
			local other = { lines = {}, before = 1 + #paths }
			others[index] = other
			local list = { unpack(arguments) }
			list[#list + 1], list[#list + 2] = "the pipe", tostring(index)
			local given = given_for(list, function()
				if coroutine.running() == other.thread and random(3) == 1 then
					coroutine.yield()
				end
			end)
			function given.line()
				while #other.lines == 0 do
					if is_closed then
						return nil
					end
					other.is_waiting = true
					coroutine.yield()
				end
				other.is_waiting = false
				return table.remove(other.lines, 1)
			end
			function given.writer()
				return function(text)
					answers[#answers + 1] = text
				end
			end
			function given.print() end
			given.print_error = given.print
			other.thread = coroutine.create(function()
				run_program(given)
			end)
		end
		local function go_on(index)
			local other = others[index]
			process = index
			local ran, problem = coroutine.resume(other.thread)
			process = 0
			if not ran then
				wrong[#wrong + 1] = "process " .. index .. " failed: " .. tostring(problem)
			end
			if coroutine.status(other.thread) == "dead" then
				other.is_done = true
				-- As the shell that started a real one says when it has ended.
				answers[#answers + 1] = tostring(index)
			end
		end
		return {
			send = function(index, line)
				local other = others[index]
				if other.before > 0 then
					other.before = other.before - 1
				else
					if other.doing then
						wrong[#wrong + 1] = "process " .. index .. " is told " .. line .. " while it is at " .. other.doing
					elseif waited[line] then
						wrong[#wrong + 1] = line .. " is told to two processes"
					end
					told[#told + 1], waited[line], other.doing = line, {}, line
					if next(busy) then
						for path in pairs(busy) do
							waited[line][path] = true
						end
						-- Those that nobody was told yet aren't done either.
						waited[line][true] = true
					end
					busy[line] = true
				end
				-- What is written to one that has ended is lost.
				other.lines[#other.lines + 1] = line
			end,
			receive = function()
				while #answers == 0 do
					local able = {}
					for index, other in ipairs(others) do
						if not other.is_done and not (other.is_waiting and #other.lines == 0) then
							able[#able + 1] = index
						end
					end
					if #able == 0 then
						return nil
					end
					local index = able[random(#able)]
					-- Some end in the middle of a file, or before they have begun.
					if random(40) == 1 then
						others[index].is_done = true
						answers[#answers + 1] = tostring(index)
					else
						go_on(index)
					end
				end
				local index, text = table.remove(answers, 1):match("^(%d+) ?(.*)$")
				local other = others[tonumber(index)]
				if text == "" or text == other.doing then
					busy[other.doing or ""], other.doing = nil, nil
				end
				return tonumber(index), text
			end,
			stop = function()
				is_closed, unstopped = true, unstopped - 1
				for index, other in ipairs(others) do
					for _ = 1, 1e6 do
						if other.is_done then
							break
						end
						go_on(index)
					end
					if not other.is_done then
						wrong[#wrong + 1] = "process " .. index .. " doesn't end"
					end
				end
				-- workers.lua: a process is told a file once those that it seems to require are done.
				local place = {}
				for number, path in ipairs(told) do
					place[path] = number
				end
				for number, path in ipairs(told) do
					for _, other in ipairs(requires_of(tree, path)) do
						if other ~= path and place[other] and (waited[path][other] or place[other] > number and waited[path][true]) then
							wrong[#wrong + 1] = "a process is told " .. path .. " before " .. other .. ", which it requires, is done"
						end
					end
				end
			end,
		}
	end
	local ran, result = pcall(run_program, main)
	printed[#printed + 1] = ran and "returns " .. tostring(result) or "fails: " .. tostring(result)
	-- What all ways could have wrong alike.
	local said_files, said_errors = table.concat(printed, "\n"):match("%f[^\n%z]types: (%d+) files, (%d+) errors")
	if ran and tonumber(said_files) ~= #paths then
		wrong[#wrong + 1] = ("it says %s files, and there are %d"):format(said_files, #paths)
	end
	if ran and result ~= (said_errors == "0" and #paths > 0) then
		wrong[#wrong + 1] = ("it returns %s with %s errors in %d files"):format(tostring(result), said_errors, #paths)
	end
	if unstopped ~= 0 then
		wrong[#wrong + 1] = "the processes are started and never ended"
	end
	if how.entries and finished ~= 1 then
		wrong[#wrong + 1] = "the cache is told " .. finished .. " times that the run is done"
	end
	return table.concat(printed, "\n"), wrong, counts
end

-- All of `from`: { [path] = true }, and the files that require one of them, however far away.
local function above(tree, from)
	local found, grows = {}, true
	for path in pairs(from) do
		found[path] = tree[path] and true or nil
	end
	while grows do
		grows = false
		for path in pairs(tree) do
			if not found[path] then
				for _, other in ipairs(requires_of(tree, path)) do
					if found[other] then
						found[path], grows = true, true
						break
					end
				end
			end
		end
	end
	return found
end

-- The files that require themselves, directly or not.
local function circles_of(tree)
	local found = {}
	for path in pairs(tree) do
		local seen, list = {}, requires_of(tree, path)
		while #list > 0 do
			local other = table.remove(list)
			if other == path then
				found[path] = true
			elseif not seen[other] then
				seen[other] = true
				for _, next in ipairs(requires_of(tree, other)) do
					list[#list + 1] = next
				end
			end
		end
	end
	return found
end

local function list_of(set)
	local list = {}
	for path in in_order(set) do
		list[#list + 1] = path
	end
	return table.concat(list, " ")
end

local LANES = { "empty", "kept", "processes", "both", "lost" }
local KEEPS = { kept = true, both = true, lost = true }
local WITH_PROCESSES = { processes = true, both = true }

local failures, steps = 0, 0
local function fail(label, text)
	failures = failures + 1
	if failures <= 10 then
		outside.print("FAIL " .. label .. "\n" .. text)
	end
end

-- A repository that a step failed on: the whole tree before the step, and the files that the step changed or removed.
local function print_repository_before_and_after_step(tree_before, tree_after)
	for path, source in in_order(tree_before) do outside.print("=== " .. path .. "\n" .. source) end
	outside.print("==== the step that failed")
	for path, source in in_order(tree_after) do
		if tree_before[path] ~= source then outside.print("=== " .. path .. "\n" .. source) end
	end
	for path in in_order(tree_before) do
		if not tree_after[path] then outside.print("=== " .. path .. " gone") end
	end
end
local has_printed_repository = false

-- A series of steps on one repository: each lane has a cache of its own, and what the tree was when it last used it.
local function new_series(name, random)
	local lanes = {}
	for _, lane in ipairs(LANES) do
		lanes[lane] = { entries = {}, tree = {}, had_errors = {} }
	end
	local previous_tree = {}
	-- tree: after the step. walked?: the files that `kept` walks, if the step says so
	local function check_step(label, tree, walked)
		steps = steps + 1
		label = name .. " " .. steps .. ": " .. label
		local alone = check_tree(tree, {})
		if outside.arguments[1] == "show" then
			outside.print("==== " .. label .. "\n" .. alone)
			return
		end
		local circles = above(tree, circles_of(tree))
		-- A file with an error is never kept. The messages name them. One that only has functions without declared types is kept, with those.
		local with_errors = {}
		for path, message in alone:gmatch("%f[^%z\n]([%w_/.]+%.lua):%d+:%d+: error: ([^\n]*)") do
			with_errors[path] = with_errors[path] or not message:find("^other files get ") or nil
		end
		for _, lane in ipairs(LANES) do
			local state = lanes[lane]
			if not KEEPS[lane] then
				state.entries, state.tree, state.had_errors = {}, {}, {}
			end
			-- So that the processes have files to walk beside what is kept.
			local is_thinned = lane == "both" and steps % 3 == 0
			if is_thinned then
				for key in in_order(state.entries) do
					if random(3) == 1 then
						state.entries[key] = nil
					end
				end
			end
			local is_whole = lane ~= "lost" and not is_thinned
			local printed, wrong, parsed = check_tree(tree, { entries = state.entries, random = random,
				count = WITH_PROCESSES[lane] and 2 + steps % 2 or nil, loses = lane == "lost" })
			if printed ~= alone then
				fail(label .. ", " .. lane, "---- without a cache\n" .. alone .. "\n---- " .. lane .. "\n" .. printed)
			end
			for _, problem in ipairs(wrong) do
				fail(label .. ", " .. lane, problem)
			end
			-- What can have another result than when this lane last saw it.
			local changed = {}
			for path, source in pairs(tree) do
				if state.tree[path] ~= source or with_errors[path] or state.had_errors[path] then
					changed[path] = true
				end
			end
			for path in pairs(state.tree) do
				-- What required a file that is gone finds another one now, or none.
				if not tree[path] then
					for other in pairs(tree) do
						changed[other] = true
					end
				end
			end
			local may_walk = above(tree, changed)
			for path in pairs(circles) do
				may_walk[path] = true
			end
			for number, files in pairs(parsed) do
				for path, count in pairs(files) do
					local who = number == 0 and "" or " by process " .. number
					if not may_walk[path] and is_whole then
						fail(label .. ", " .. lane, path .. " is walked" .. who .. " though nothing that it can depend on has changed")
					elseif count > (circles[path] and 2 or 1) and is_whole then
						fail(label .. ", " .. lane, path .. " is parsed " .. count .. " times" .. who)
					end
				end
			end
			if lane == "kept" and walked then
				local found = list_of(parsed[0] or {})
				table.sort(walked)
				if found ~= table.concat(walked, " ") then
					fail(label .. ", " .. lane, "walks " .. found .. "\nand not " .. table.concat(walked, " "))
				end
			end
			state.tree, state.had_errors = tree, with_errors
		end
	end
	return function(label, tree, walked)
		local failures_before = failures
		-- Also prints the repository if check.lua or this test raises an error.
		local ran, problem = pcall(check_step, label, tree, walked)
		if not has_printed_repository and (not ran or failures > failures_before) then
			has_printed_repository = true
			outside.print(("seed %s: the repository at step %s"):format(outside.arguments[1] or "1", label))
			print_repository_before_and_after_step(previous_tree, tree)
		end
		if not ran then error(problem, 0) end
		previous_tree = tree
	end
end

local seed, count = tonumber(outside.arguments[1]) or 1, tonumber(outside.arguments[2]) or 6
local random = outside.random(seed)

if outside.arguments[1] == "trees" then
	local tree, before = written.files, {}
	for number = 0, #written.steps do
		local one = written.steps[number] or { label = "the first check" }
		tree = written.apply(tree, one)
		outside.print("==== " .. one.label)
		for path, source in in_order(tree) do
			if before[path] ~= source then
				outside.print("=== " .. path .. "\n" .. source:sub(1, -2))
			end
		end
		for path in in_order(before) do
			if not tree[path] then
				outside.print("=== " .. path .. " gone")
			end
		end
		before = tree
	end
	outside.print("==== ")
	return true
end

local step = new_series("written", random)
local tree = written.files
step("the first check", tree)
for _, one in ipairs(written.steps) do
	tree = written.apply(tree, one)
	step(one.label, tree, one.walked)
end

local function lines_of(source)
	local lines = {}
	for line in source:gmatch("[^\n]*\n?") do
		lines[#lines + 1] = line ~= "" and line or nil
	end
	return lines
end
-- Edits to one line: { what, a pattern for the lines that it fits, what the line becomes }.
local EDITS = {
	{ "Number becomes String in an annotation", "%-%-:.*Number", function(line) return (line:gsub("Number", "String", 1)) end },
	{ "String becomes Boolean in an annotation", "%-%-:.*String", function(line) return (line:gsub("String", "Boolean", 1)) end },
	{ "a Number may be missing", "%-%-:.*Number", function(line) return (line:gsub("Number", "Optional(Number)", 1)) end },
	{ "an annotation is gone", "^%-%-: ", function() return "" end },
	{ "a function of the module has another name", "^function M%.", function(line) return (line:gsub("^function M%.(%w+)", "function M.%1_x")) end },
	{ "a type has another name", "^%-%-: %u%w+ = ", function(line) return (line:gsub("^%-%-: (%u%w+)", "--: %1X")) end },
	{ "a field more in a type", "^%-%-: %u%w+ = {", function(line) return (line:gsub(" }%s*$", ", more = Boolean }\n")) end },
	{ "a number becomes a text", "^[^-]*%f[%w]%d+%f[%W]", function(line) return (line:gsub("%f[%w](%d+)%f[%W]", '"%1"', 1)) end },
	{ "a field is read under another name", "^[^-]*%l%.%l+", function(line) return (line:gsub("(%l%.%l+)", "%1s", 1)) end },
	{ "a comment", "", function(line) return "-- Said.\n" .. line end },
	{ "a local that nothing uses", "^local ", function(line) return "local spare = 1\n" .. line end },
	{ "a line is gone", "", function() return "" end },
	{ "a line twice", "", function(line) return line .. line end },
}
-- One random edit to a random file: -> the tree after it, and what it was.
local function edit(tree, first)
	local paths = {}
	for path in in_order(tree) do
		paths[#paths + 1] = path
	end
	for _ = 1, 100 do
		local path, kind = paths[random(#paths)], random(#EDITS + 3)
		local after = {}
		for other, source in pairs(tree) do
			after[other] = source
		end
		if kind == #EDITS + 1 and first[path] and tree[path] ~= first[path] then
			after[path] = first[path]
			return after, path .. " is as at first"
		elseif kind == #EDITS + 2 and #paths > 4 then
			after[path] = nil
			return after, path .. " is gone"
		elseif kind == #EDITS + 3 then
			-- The hub, which most depends on.
			path = paths[1]
			for _, other in ipairs(paths) do
				path = #requires_of(tree, other) == 0 and #tree[other] > #tree[path] and other or path
			end
			kind = random(#EDITS)
		end
		local lines, fitting = lines_of(tree[path]), {}
		for number, line in ipairs(lines) do
			if EDITS[kind] and line:find(EDITS[kind][2]) then
				fitting[#fitting + 1] = number
			end
		end
		if #fitting > 0 then
			local number = fitting[random(#fitting)]
			lines[number] = EDITS[kind][3](lines[number])
			after[path] = table.concat(lines)
			return after, EDITS[kind][1] .. " in line " .. number .. " of " .. path
		end
	end
	return tree, "nothing"
end

-- Edits on top of each other, and now and then all as at first: so results are found that were kept long before.
local function edit_often(name, first)
	step = new_series(name, random)
	tree = first
	step("the first check", tree)
	for number = 1, count do
		local label
		if number % 7 == 0 then
			tree, label = first, "all as at first"
		else
			tree, label = edit(tree, first)
		end
		step(label, tree)
	end
end
edit_often("edited", written.files)

-- Programs of modules.lua, whose files leave types open for each other; of the next one, one file at a time is taken.
local function program()
	local sources, files = next_program(random), { ["lua/main.lua"] = 'require("a")\nrequire("b")\nrequire("c")\nreturn 1\n' }
	for name, source in pairs(sources) do
		files["lua/" .. name .. ".lua"] = source .. "\n"
	end
	return files
end
step = new_series("programs", random)
tree = program()
step("the first check", tree)
local NAMES = { "m", "m", "m", "a", "b", "c" }
for number = 1, count do
	local other, after = program(), {}
	for path, source in pairs(tree) do
		after[path] = source
	end
	local path = "lua/" .. NAMES[random(#NAMES)] .. ".lua"
	if number % 5 == 0 then
		after = other
	else
		after[path] = other[path]
	end
	tree = after
	step(number % 5 == 0 and "another program" or path .. " of another program", tree)
end
for _ = 1, count / 2 do
	edit_often("program edited", program())
end

outside.print(("kept: %d steps, each checked in %d ways, %d failures"):format(steps, #LANES + 1, failures))

return failures == 0
