-- messages_test.lua: programs with a mistake, and the errors they have to give: the first line of each, and its help.
local outside = ...
local run = require("tests.runner")(outside)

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
main.lua:3:13: error: 'window.stale' contains a table that has no declared type, but only Rect is allowed
  help: write --: is(window.stale, List(Rect)) where 'window.stale' gets its value
main.lua:4:15: error: bad argument #1 to 'library.shout' (String expected, got List)
main.lua:5:13: error: argument #1 to 'library.add' contains Number, but only Rect is allowed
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
