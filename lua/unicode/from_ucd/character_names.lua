-- Writes the names of characters and blocks from the Unicode Character Database, as unicode.character_names reads them:
--
--   bin/luajit lua/unicode/from_ucd/character_names.lua UCD-FOLDER | gzip -9n > data/unicode/names.txt.gz
--
-- UCD-FOLDER contains Blocks.txt and UnicodeData.txt of one version from https://www.unicode.org/Public/<version>/ucd/. For the license,
-- see licenses/Unicode.txt.
--
-- The output has a line for each block: "B", its first and last code point in hexadecimal digits, and its name. Then it has a line for each
-- character: the distance to the code point of the previous line in hexadecimal digits, or nothing if it's 1, then a space and the name.
-- Characters whose names contain their code points are left out, such as CJK unified ideographs, and so are the ranges in UnicodeData.txt,
-- such as Hangul syllables.
local folder = assert(arg[1], "lua/unicode/from_ucd/character_names.lua UCD-FOLDER")
local function read_lines(file_name) return assert(io.open(folder .. "/" .. file_name .. ".txt", "rb")):lines() end
local output_lines = {}
for line in read_lines("Blocks") do
	local version = line:match("^# Blocks%-(%d+%.%d+%.%d+)%.txt")
	if version then output_lines[1] = "# Unicode Character Database " .. version .. ", Blocks.txt and UnicodeData.txt" end
	local first_digits, last_digits, block_name = line:match("^(%x+)%.%.(%x+); (.-)%s*$")
	if first_digits then output_lines[#output_lines + 1] = ("B %s %s %s"):format(first_digits, last_digits, block_name) end
end
local previous_code_point = -1
for line in read_lines("UnicodeData") do
	local digits, name, unicode_1_name = line:match("^(%x+);([^;]*);[^;]*;[^;]*;[^;]*;[^;]*;[^;]*;[^;]*;[^;]*;[^;]*;([^;]*);")
	local code_point = tonumber(digits, 16)
	-- Control characters only have a name in the field Unicode_1_Name.
	if name == "<control>" then name = unicode_1_name end
	-- A name such as <CJK Ideograph, First> marks a range.
	if name ~= "" and name:sub(1, 1) ~= "<" and not name:find(digits, 1, true) then
		output_lines[#output_lines + 1] = (code_point == previous_code_point + 1 and "" or ("%x"):format(code_point - previous_code_point)) .. " " .. name
		previous_code_point = code_point
	end
end
io.write(table.concat(output_lines, "\n"), "\n")
