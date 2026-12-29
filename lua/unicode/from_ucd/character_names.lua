-- The names of characters and of blocks as unicode.names reads them, from the Unicode Character Database.
--
--   bin/luajit lua/unicode/from_ucd/character_names.lua UCD | gzip -9n > data/unicode/names.txt.gz
--
-- UCD: a folder with Blocks.txt and UnicodeData.txt of one version, from https://www.unicode.org/Public/<version>/ucd/. See licenses/Unicode.txt
-- A line per block: B, its first and last code point in hex, its name. Then a line per character: how far its code point is from the one before in hex, or nothing for 1; a space; its name.
-- Characters whose names follow from their code points, such as those of Hangul syllables, have none here.
local folder = assert(arg[1], "lua/unicode/from_ucd/character_names.lua UCD")
local function lines(name) return assert(io.open(folder .. "/" .. name .. ".txt", "rb")):lines() end
local out = {}
for line in lines("Blocks") do
	local version = line:match("^# Blocks%-(%d+%.%d+%.%d+)%.txt")
	if version then out[1] = "# Unicode Character Database " .. version .. ", Blocks.txt and UnicodeData.txt" end
	local first, last, name = line:match("^(%x+)%.%.(%x+); (.-)%s*$")
	if first then out[#out + 1] = ("B %s %s %s"):format(first, last, name) end
end
local before = -1
for line in lines("UnicodeData") do
	local code, name, old = line:match("^(%x+);([^;]*);[^;]*;[^;]*;[^;]*;[^;]*;[^;]*;[^;]*;[^;]*;[^;]*;([^;]*);")
	local at = tonumber(code, 16)
	-- Controls only have the name that Unicode 1 gave them.
	if name == "<control>" then name = old end
	-- Ranges: <CJK Ideograph, First>. Ideographs of compatibility and others are named by their code points too.
	if name ~= "" and name:sub(1, 1) ~= "<" and not name:find(code, 1, true) then
		out[#out + 1] = (at == before + 1 and "" or ("%x"):format(at - before)) .. " " .. name
		before = at
	end
end
io.write(table.concat(out, "\n"), "\n")
