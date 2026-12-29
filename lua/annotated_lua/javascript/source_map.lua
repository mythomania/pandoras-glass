-- source_map(marks, source, name, file) -> the text of a source map, revision 3 (ECMA-426).
--   marks: those of pretty.lua. source: the Lua. name: where that is found from the map, file: the JavaScript
local source_file = require("annotated_lua.source_file")
local units = require("annotated_lua.javascript.pretty").units

local DIGITS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

-- A number in base 64 with the sign as its lowest bit, five bits in each digit, the lowest first.
local function digits(number)
	local rest, text = number < 0 and -number * 2 + 1 or number * 2, ""
	repeat
		local digit = rest % 32
		rest = (rest - digit) / 32
		digit = digit + (rest > 0 and 32 or 0)
		text = text .. DIGITS:sub(digit + 1, digit + 1)
	until rest == 0
	return text
end

local function quoted(text)
	return '"' .. text:gsub('[%c"\\]', function(char) return ("\\u%04x"):format(char:byte()) end) .. '"'
end

return function(marks, source, name, file)
	local lines, segments, line = {}, {}, 0
	local last_column, last_source_line, last_source_column = 0, 0, 0
	local before
	for _, mark in ipairs(marks) do
		while line < mark[1] do
			lines[#lines + 1] = table.concat(segments, ",")
			segments, line, last_column, before = {}, line + 1, 0, nil
		end
		local source_line, column = source_file.place(source, mark[3]):match("(%d+):(%d+)")
		source_line = source_line - 1
		column = units(source:sub(mark[3] - column + 1, mark[3] - 1))
		if before ~= mark[2] then
			segments[#segments + 1] = digits(mark[2] - last_column) .. "A" .. digits(source_line - last_source_line)
				.. digits(column - last_source_column)
			last_column, last_source_line, last_source_column, before = mark[2], source_line, column, mark[2]
		end
	end
	lines[#lines + 1] = table.concat(segments, ",")
	return ('{"version":3,"file":%s,"sources":[%s],"sourcesContent":[%s],"names":[],"mappings":"%s"}\n'):format(quoted(file),
		quoted(name), quoted(source), table.concat(lines, ";"))
end
