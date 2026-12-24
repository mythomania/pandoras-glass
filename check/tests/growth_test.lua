-- growth_test.lua [times]: fails if the work for a program grows clearly faster than the program, or if that for an edit
-- grows with it. Work is counted in instructions, so a busy machine changes nothing. times: prints instead how long a
-- program as large as lua/ takes, from scratch and after edits.
local outside = ...
local provided_to = require("tests.provided")
local repository = require("repository")
local names = require("names")
local typecheck = outside.typecheck or require("typecheck")

-- Four times the size may take this many times the work: 4 if it grows like the size, 16 if like its square.
local MOST_GROWTH = 8
-- An edit in a program of many files may take as much as so many files from scratch: at most four have to be checked
-- again, the one that is edited and the three that require it.
local MOST_FILES = 5

local function each(first, last, make)
	local list = {}
	for index = first, last do
		list[#list + 1] = make(index)
	end
	return table.concat(list, "\n") .. "\n"
end

-- { name, size, make(size) -> { [path] = source } }. None has an error, so all of the checker runs.
local PROGRAMS = {
	{ "functions that call others, some of which may give nil", 50, function(size)
		return { ["main.lua"] = "--: Song = { name = String, seconds = Number }\n"
			.. "--: Album = { title = String, songs = List(Song) }\nlocal M = {}\n" .. each(1, size, function(index)
				return ([[
function M.longest$(songs)
	--: is(songs, List(Song))
	local best
	for _, song in ipairs(songs) do
		if not best or song.seconds > best.seconds then best = song end
	end
]] .. (index % 10 > 1 and "	if not best then return M.longest#(songs) end\n" or "") .. [[
	return best
end
function M.total$(album)
	--: is(album, Album)
	local total, names = 0, {}
	for i = 1, #album.songs do
		local song = album.songs[i]
		if song then total += song.seconds; names[#names + 1] = song.name:upper() end
	end
	return total, table.concat(names, ", ")
end]]):gsub("%$", index):gsub("#%(songs%)", index - 1 .. "(songs)")
			end) }
	end },
	{ "a chain of functions without types", 200, function(size)
		return { ["main.lua"] = "--: T = { a = Number }\nlocal M = {}\n" .. each(1, size, function(index)
			return "function M.f" .. index .. "(x) return M.f" .. index + 1 .. "(x) end"
		end) .. "function M.f" .. size + 1 .. "(x) return x.a end\nlocal y = M.f1({ a = 1 })\n" }
	end },
	{ "statements of one function", 200, function(size)
		return { ["main.lua"] = "local function f(x)\n\tlocal y = 1\n" .. each(1, size, function()
			return "\tif x > y then y = x + 1 else y = y * 2 end"
		end) .. "\treturn y\nend\nlocal y = f(1)\n" }
	end },
	{ "types and what uses them", 60, function(size)
		return { ["main.lua"] = "local M = {}\n" .. each(1, size, function(index)
			return (([[
--: T$ = { a$ = Number, b$ = String }
function M.make$(a) return { a$ = a + 1, b$ = "b" } end
function M.use$() local made = M.make$(1) return made.a$, made.b$ end]]):gsub("%$", index))
		end) }
	end },
	{ "wrappers of objects of many types", 30, function(size)
		return { ["main.lua"] = "local M = {}\nlocal all = {} --: is(all, List(String))\n" .. each(1, size, function(index)
			return (([[
--: File$ = { read$ = Method({ Number }, { String }), all$ = Method({}, { Given(List(File$)) }) }
local Disk$ = {} --: extends(Disk$, File$)
Disk$.__index = Disk$
function Disk$:read$(count) return self.text:rep(count) end
function Disk$:all$() return { self } end
function M.wrapped$()
	local disk = setmetatable({ text = "$" }, Disk$) --: is(disk, File$)
	return caretaker(membrane(disk, function(is_inward, name, call, ...) return call(...) end), function(name, call, ...)
		all[#all + 1] = table.concat(texts(...), name)
		return call(...)
	end, { read$ = function(call, self, count) return call(self, count + 1) end })
end]]):gsub("%$", index))
		end) .. each(1, size, function(index)
			return ("all[#all + 1] = M.wrapped$():read$(2)"):gsub("%$", index)
		end) }
	end },
	{ "one object with many functions, and one wrapper in another", 20, function(size)
		return { ["main.lua"] = "--: File = { " .. each(1, size, function(index)
			return ("f$ = Method({ File }, { File }),"):gsub("%$", index)
		end):gsub("\n", " ") .. "}\nlocal function logged(object)\n\treturn membrane(object, function(is_inward, name, call, ...)"
			.. " return call(...) end)\nend\nlocal function open(file) --: is(file, File)\n" .. each(1, size, function(index)
				return ("\tlocal file$ = logged(#)"):gsub("%$", index):gsub("#", index == 1 and "file" or "file" .. index - 1)
			end) .. "\treturn file1\nend\n" }
	end },
}

-- One of many files, which uses three before it: a class, records, functions given to others, loops, and values that may
-- be missing. parts: how often it has all that
local FILE = [[
--: Item$ = { name = String, size = Number, next = Optional(Item$) }
--: Adds$ = { add = Method({ Item$ }, { Boolean }) }
local M = {}
local Store = {} --: extends(Store, Adds$)
Store.__index = Store
function M.new(limit) --: is(limit, Number)
	return setmetatable({ items = {}, limit = limit, used = 0 }, Store)
end
function Store:add(item) --: is(item, Item$)
	if self.used + item.size > self.limit then
		return false
	end
	self.items[#self.items + 1] = item
	self.used = self.used + item.size
	return true
end
function Store:each(visit)
	for _, item in ipairs(self.items) do
		visit(item)
	end
end
]]
local PART = [[
function M.item@(name, size)
	local item = { name = name .. "@", size = size + @ } --: is(item, Item$)
	return item
end
function M.counted@(limit)
	local store, times = M.new(limit), 0 --: is(store, Adds$)
	return membrane(store, function(is_inward, name, call, ...)
		times = times + 1
		return call(...)
	end)
end
function M.largest@(items)
	local best --: is(items, List(Item$))
	for _, item in ipairs(items) do
		if not best or item.size > best.size then
			best = item
		end
	end
	return best
end
function M.fill@(count, text) --: is(text, String)
	local store = M.new(count * @)
	local sizes, longest = {}, 0
	for index = 1, count do
		local item = M.item@(text .. index, index % 7)
		if store:add(item) then
			sizes[item.name] = item.size
			longest = math.max(longest, #item.name)
		end
	end
	local total = 0
	store:each(function(item)
		total = total + (sizes[item.name] or 0)
	end)
	return total, longest
end
function M.describe@(items) --: is(items, List(Item$))
	local best = M.largest@(items)
	if not best then
		return "nothing"
	end
	local lines, at = {}, best
	while at do
		lines[#lines + 1] = ("%s: %d"):format(at.name, at.size)
		at = at.next
	end
	return table.concat(lines, "\n")
end
]]

-- { [path] = source }
local function make_files(size, parts)
	local files = {}
	for number = 1, size do
		local source, uses = FILE, ""
		for before = math.max(1, number - 3), number - 1 do
			source = ('local file# = require("file#")\n'):gsub("#", before) .. source
			uses = uses .. ('\ttotal = total + file#.fill1(count, "a") + #file#.describe1({ file#.item1("b", 1) })\n')
				:gsub("file#", "file" .. before)
		end
		source = source .. each(1, parts, function(index)
			return (PART:gsub("@", index))
		end) .. "function M.others(count)\n\tlocal total = 0\n" .. uses .. "\treturn total + count\nend\nreturn M\n"
		files["file" .. number .. ".lua"] = source:gsub("%$", number)
	end
	return files
end

-- check() -> the errors, as things are in files
local function make_checker(files)
	local paths = {}
	for path in pairs(files) do
		paths[#paths + 1] = path
	end
	table.sort(paths)
	local provided = provided_to(outside)
	local config = setmetatable({ module_roots = { { "", "" } }, outside = {}, provided = provided },
		{ __index = repository })
	local _, check_all = typecheck(names(config, provided, paths), function(path)
		return files[path]
	end)
	return function()
		return check_all(paths)
	end
end

-- What is edited, and into what
local EDITS = {
	{ "a comment", "local M = {}\n", "-- a comment\nlocal M = {}\n" },
	{ "a function", "local lines, at = {}, best\n", "local lines, at = {}, best\n\tlines[1] = \"first\"\n" },
	{ "an error in a function", "local lines, at = {}, best\n", "local lines, at = {}, best + 1\n" },
	{ "what a file exports", "function M.others(count)\n", "function M.more(x) return x + 1 end\nfunction M.others(count)\n" },
}

-- measure(body) -> how much it took. Calls found(name, amount, errors) for a check from scratch and after each edit of a
-- file. Each edit is undone and checked before the next.
local function try_edits(files, path, measure, found)
	local check, errors = make_checker(files), nil
	local function measured()
		return measure(function()
			errors = check()
		end)
	end
	found("from scratch", measured(), errors)
	local before = files[path]
	for _, edit in ipairs(EDITS) do
		local from, to = before:find(edit[2], 1, true)
		files[path] = before:sub(1, from - 1) .. edit[3] .. before:sub(to + 1)
		found(edit[1], measured(), errors)
		files[path] = before
		check()
	end
end

if outside.arguments[1] == "times" then
	-- As many files and bytes as lua/ has.
	local files = make_files(55, 14)
	local bytes, lines = 0, 0
	for _, source in pairs(files) do
		bytes, lines = bytes + #source, lines + select(2, source:gsub("\n", ""))
	end
	outside.print(("55 files, %d KB, %d lines"):format(bytes / 1000, lines))
	for _, path in ipairs({ "file55.lua", "file28.lua", "file1.lua" }) do
		try_edits(files, path, function(body)
			local start = outside.clock()
			body()
			return outside.clock() - start
		end, function(name, took, errors)
			outside.print(("%-10s %-24s %7.0f ms, %d errors"):format(path, name, took * 1000, #errors))
		end)
	end
	return true
end

local failures = 0
local function fail(message)
	failures = failures + 1
	outside.print("FAIL " .. message)
end

for _, program in ipairs(PROGRAMS) do
	local name, size, make = unpack(program)
	local took = {}
	for index, times in ipairs({ 1, 4 }) do
		local check, errors = make_checker(make(size * times)), nil
		took[index] = outside.steps(function()
			errors = check()
		end)
		if #errors > 0 then
			fail(name .. ": " .. errors[1].message)
		end
	end
	if took[2] > MOST_GROWTH * took[1] then
		fail(("%s: four times as many take %.1f times as long"):format(name, took[2] / took[1]))
	end
end

local FILES = 6
local small, large
try_edits(make_files(FILES, 1), "file1.lua", outside.steps, function(name, took)
	small = small or took
end)
try_edits(make_files(4 * FILES, 1), "file" .. 2 * FILES .. ".lua", outside.steps, function(name, took, errors)
	if (#errors > 0) ~= (name == "an error in a function") then
		fail(name .. ": " .. (errors[1] and errors[1].message or "no error"))
	elseif not large then
		large = took
	elseif took > MOST_FILES * large / (4 * FILES) then
		fail(("%s of %d files takes as much as %.1f from scratch"):format(name, 4 * FILES, took / large * 4 * FILES))
	end
end)
if large > MOST_GROWTH * small then
	fail(("files: four times as many take %.1f times as long"):format(large / small))
end

-- Asking again costs next to nothing, also if a file has a `require` that isn't possible, which only shows when all files
-- have been checked.
local files = make_files(FILES, 1)
files["late.lua"] = "local M = {}\nM.one = 1\nreturn M\n"
files["file1.lua"] = files["file1.lua"]:gsub("local M = {}\n",
	"%0function M.late() local late = require(\"late\") end\n", 1)
local check = make_checker(files)
if #check() ~= 1 then
	fail("one error is expected for a `require` that isn't possible")
end
local again = outside.steps(check)
if again > small / FILES then
	fail(("asking again takes as much as %.1f of %d files from scratch"):format(again / small * FILES, FILES))
end
outside.print(("%d programs of two sizes, and %d edits, %d failures"):format(#PROGRAMS + 1, #EDITS, failures))
return failures == 0
