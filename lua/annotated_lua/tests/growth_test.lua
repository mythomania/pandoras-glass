-- growth_test.lua [times]: fails if the work for a program grows clearly faster than the program. Work is counted in
-- instructions, so a busy machine changes nothing. times: prints instead how long a program as large as lua/ takes.
local outside = ...
local repository = require("pdog.conventions")
local checker = require("annotated_lua.checker")

-- Four times the size may take this many times the work: 4 if it grows like the size, 16 if like its square.
local MOST_GROWTH = 8

local function each(first, last, make)
	local list = {}
	for index = first, last do
		list[#list + 1] = make(index)
	end
	return table.concat(list, "\n") .. "\n"
end

-- { name, size, make(size) -> { [path] = source }, has_errors? }. The others have none, so all of the checker runs.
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
	-- This one grows like the square: each scheme has the variables of all behind it. Such chains are short in programs.
	{ "a chain of functions without types", 40, function(size)
		return { ["main.lua"] = "--: T = { a = Number }\nlocal M = {}\n" .. each(1, size, function(index)
			return "function M.f" .. index .. "(x) return M.f" .. index + 1 .. "(x) end"
		end) .. "function M.f" .. size + 1 .. "(x) --: is(x, T)\nreturn x.a end\nlocal y = M.f1({ a = 1 })\n" }
	end },
	{ "statements of one function", 200, function(size)
		return { ["main.lua"] = "local function f(x)\n\tlocal y = 1\n" .. each(1, size, function()
			return "\tif x > y then y = x + 1 else y = y * 2 end"
		end) .. "\treturn y\nend\nlocal y = f(1)\n" }
	end },
	{ "tables that are put somewhere in loops", 40, function(size)
		return { ["main.lua"] = "local function any() return #tostring({}) > 3 end\nlocal all = {}\n" .. each(1, size, function()
			return [[
do
	local a, b, c = { n = 0 }, { n = 0 }, { n = 0 }
	while any() do
		if any() then a = b elseif any() then b = c break end
		a.n = 1
		if any() then c = { n = 0 } continue end
	end
	for _ = 1, 2 do all[#all + 1] = a end
end]]
		end) }
	end },
	{ "types and what uses them", 60, function(size)
		return { ["main.lua"] = "local M = {}\n" .. each(1, size, function(index)
			return (([[
--: T$ = { a$ = Number, b$ = String }
function M.make$(a) return { a$ = a + 1, b$ = "b" } end
function M.use$() local made = M.make$(1) return made.a$, made.b$ end]]):gsub("%$", index))
		end) }
	end },
}

-- One of many files, which uses three before it: a class, records, functions given to others, loops, and values that may
-- be missing. parts: how often it has all that
local FILE = [[
--: Item$ = { name = String, size = Number, next = Optional(Item$) }
local M = {}
local Store = {}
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
	store:each(function(item) --: is(item, Item$)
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

-- The errors in the files, all checked anew.
local function check(files)
	local paths = {}
	for path in pairs(files) do
		paths[#paths + 1] = path
	end
	table.sort(paths)
	local config = setmetatable({ module_roots = { { "", "" } }, unrestricted_files = {} }, { __index = repository })
	local check_file = checker(config, outside.names, paths, function(path)
		return files[path]
	end)
	for _, path in ipairs(paths) do
		check_file(path)
	end
	return check_file.errors()
end

if outside.arguments[1] == "times" then
	-- As many files and bytes as lua/ has.
	local files = make_files(55, 14)
	local bytes, lines = 0, 0
	for _, source in pairs(files) do
		bytes, lines = bytes + #source, lines + select(2, source:gsub("\n", ""))
	end
	local start = outside.clock()
	local errors = check(files)
	outside.print(("55 files, %d KB, %d lines: %.0f ms, %d errors"):format(bytes / 1000, lines, (outside.clock() - start) * 1000,
		#errors))
	return true
end

PROGRAMS[#PROGRAMS + 1] = { "files that require others", 6, function(size) return make_files(size, 1) end }
-- As in files that are only half written: all functions of one table use another, which is handed to them without a type,
-- and all that they make goes through the same few fields.
PROGRAMS[#PROGRAMS + 1] = { "parameters that need a type", 10, function(size)
	local function numbered(text)
		return each(1, size, function(index)
			return (text:gsub("%$", index):gsub("#", tostring(index % size + 1)):gsub("%%", tostring(index * 7 % size + 1)))
		end)
	end
	return { ["main.lua"] = "local function first(state)\nlocal M, seen = {}, {}\n" .. numbered([[
function M.make$(type, node)
	local result = { kind = "k$", item = type, node = node }
	seen[type] = result
	state.last = type.item or seen[node.type]
	if type.kind == "k$" then return M.make#(type.item, node) end
	return result
end]]) .. "return M\nend\nlocal function second(state, M)\nlocal N = {}\n" .. numbered([[
function N.walk$(node)
	local type = M.make$(state.last, node)
	type = M.make%({ kind = "w$", item = type, node = node.left }, node)
	state.last = M.make%(type.item, node.right)
	return type.item
end]]) .. "return N\nend\nlocal state = { last = nil }\nreturn second(state, first(state))\n" }
end, has_errors = true }
local failures = 0
for _, program in ipairs(PROGRAMS) do
	local name, size, make = unpack(program)
	local took = {}
	for index, times in ipairs({ 1, 4 }) do
		local files, errors = make(size * times), nil
		took[index] = outside.steps(function()
			errors = check(files)
		end)
		if (#errors > 0) ~= (program.has_errors or false) then
			failures = failures + 1
			outside.print("FAIL " .. name .. ": " .. (errors[1] and errors[1].file .. ": " .. errors[1].message or "accepted"))
		end
	end
	local growth = took[2] / took[1]
	if growth > MOST_GROWTH then
		failures = failures + 1
		outside.print(("FAIL %s: four times as many take %.1f times as long"):format(name, growth))
	end
end
outside.print(("%d programs of two sizes, %d failures"):format(#PROGRAMS, failures))
return failures == 0
