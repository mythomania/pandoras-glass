-- messages_test.lua: programs with a mistake, and the errors they have to give: the first line of each, and its help.
local outside = ...
local run = require("annotated_lua.tests.runner")(outside)

local LIBRARY = [[
--: Rect = { Number, Number }
local M = {}
function M.add(region, r)
	--: is(region, List(Rect))
	--: is(r, Rect)
	region[#region + 1] = r
end
function M.shout(name)
	--: is(name, String)
	return name:upper()
end
return M
]]

-- { files, errors }
local cases = {
	-- Who hands something wrong to a function with a stated type gets the error, and not the function.
	{ { library = LIBRARY, main = [[
local library = require("library")
local window = { stale = { { 0, 0 } } }
library.add(window.stale, { 1, 1 })
library.shout(window.stale)
library.add({ 1, 2 }, { 1, 1 })
]] }, [[
main.lua:3:13: error: 'window.stale' contains a table that isn't declared as a Rect
  help: write --: is(window.stale, List(Rect)) where 'window.stale' gets its value
main.lua:4:15: error: 'library.shout' needs a String, but 'window.stale' is a List
main.lua:5:13: error: this table contains a Number, but 'library.add' needs a List(Rect)
]] },
	{ { main = [[
--: Song = { name = String }
local function title(x) return x.nmae end
return title
]] }, [[
main.lua:2:22: error: parameter 'x' needs a type
  help: did you mean 'name'?
]] },
	{ { main = [[
--: Album = { title = String }
--: Song = { album = Optional(Album) }
local function clear(song)
	--: is(song, Song)
	song.album = nil
end
return function(song)
	--: is(song, Song)
	if song.album then clear(song); return song.album.title end
	return ""
end
]] }, [[
main.lua:9:41: error: 'song.album' is possibly nil again after 'clear(song)'
  help: test a local instead, which nothing else can change: local album = song.album
]] },
	-- A table without a type is reported once, where it is made.
	{ { main = [[
--: Song = { name = String }
local song = { name = "a" }
local function show(song)
	--: is(song, Song)
	return song.name
end
local all = { show(song) }
return show(song), all
]] }, [[
main.lua:2:14: error: 'song' is used as a Song, but isn't declared as one
  help: write --: is(song, Song) directly below this
]] },
	{ { main = [[
--: Song = { name = String }
local M = {}
function M.load(name)
	if name then return { name = name } end
	return { name = "none" }
end
local function show(song)
	--: is(song, Song)
	return song.name
end
return show(M.load("a"))
]] }, [[
main.lua:4:22: error: this table is used as a Song, but isn't declared as one
  help: write --: returns(Song) at the top of 'M.load', behind what it says of its parameters
]] },
	{ { main = [[
--: Preedit = { text = String }
local function show(preedit)
	--: is(preedit, Preedit)
	return preedit.text
end
local state = { preedit = { text = "a" } }
return show(state.preedit)
]] }, [[
main.lua:6:27: error: this table is used as a Preedit, but isn't declared as one
  help: put it in a local, and write --: is(<local>, Preedit) directly below that
]] },
	-- What is handed to a parameter without a type isn't looked at.
	{ { main = [[
--: Ink = { Number, Number }
--: Line = { ink = String }
local function width(ink)
	--: is(ink, Ink)
	return ink[2] - ink[1]
end
local function line_width(line) return width(line.ink) end
return function(line)
	--: is(line, Line)
	return line_width(line)
end
]] }, [[
main.lua:7:27: error: parameter 'line' needs a type
  help: write --: is(line, Line)
]] },
	-- Two types with one name.
	{ { shapes = [[
--: Rect = { x = Number }
local M = {}
function M.first(rects)
	--: is(rects, List(Rect))
	return rects[1]
end
return M
]], main = [[
local shapes = require("shapes")
--: Rect = { x = Number }
local function show(rect)
	--: is(rect, Optional(Rect))
	return rect
end
return show(shapes.first({}))
]] }, [[
main.lua:7:13: error: 'show' needs a Rect of main.lua, but 'shapes.first({})' is a Rect of shapes.lua, which isn't declared as one
  help: shapes.Rect has everything a Rect needs. If it's meant to be one, write --: extends(shapes.Rect, Rect)
]] },
	-- A local with the name of a type.
	{ { main = [[
local List = { add = function() return 1 end }
local function sum(numbers)
	--: is(numbers, List(Number))
	return #numbers
end
return sum({ 1 }), List.add()
]] }, [[
main.lua:3:18: error: 'List' is a local here, which hides the type 'List'
  help: give the local another name
]] },
	{ { main = [[
local String = "a"
local function f(x)
	--: is(x, String)
	return x
end
return f(String)
]] }, [[
main.lua:3:12: error: 'String' is a local here, which hides the type 'String'
  help: give the local another name
]] },
	-- A nil that is handed to a parameter is the caller's mistake.
	{ { main = [[
--: Expr = { op = String, word = Optional(String), number = Optional(Number), a = Optional(Expr), b = Optional(Expr) }
local function int(n) return { op = "int", number = n } end
--: is_function(int, { Number }, { Expr })
local function eval(e)
	--: is(e, Expr)
	if e.number then return e.number end
	if e.op == "add" and e.a and e.b then return eval(e.a) + eval(e.b) end
	error("no")
end
return eval({ op = "add", a = int(1), b = int(2) })
]] }, [[
main.lua:7:64: error: 'eval' needs an Expr, but 'e.b' is possibly nil
  help: test a local instead, which nothing else can change: local b = e.b
]] },
	-- A similar name in the library has nothing to do with it.
	{ { main = [[
local function visit(node)
	return node.fund
end
return visit
]] }, [[
main.lua:1:22: error: parameter 'node' needs a type
  help: write what it is after the parameters, as in --: Node = { fund = ... }; is(node, Node)
]] },
	-- A pattern that isn't written there can find either.
	{ { main = [[
local function first(text, pattern)
	--: is(text, String)
	--: is(pattern, String)
	local found = text:match(pattern)
	return found and found:upper()
end
return first
]] }, [[
main.lua:5:19: error: cannot use 'found' as a String: it can be a String or a Number, depending on the pattern
  help: test it first, as in: if type(found) == "string" then
]] },
}

local failures = 0
for _, case in ipairs(cases) do
	local outcome = run(case[1], true)
	local lines = {}
	for line in (outcome.text or outcome.broken or ""):gmatch("[^\n]+") do
		if line:find("^[%w_]+%.lua:%d+:%d+: ") or line:find("^  help: ") then
			lines[#lines + 1] = line .. "\n"
		end
	end
	local got = table.concat(lines)
	if got ~= case[2] then
		failures = failures + 1
		outside.print("FAIL: expected\n" .. case[2] .. "got\n" .. (got ~= "" and got or outcome.broken or "nothing\n"))
	end
end
outside.print(("%d programs, %d failures"):format(#cases, failures))
return failures == 0
