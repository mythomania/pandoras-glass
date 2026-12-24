-- The library as docs/types.md, section 3, wants it inside: with what replaces functions that have no true type, and
-- `attempt` and `weak_map`. lua/sandbox.lua doesn't have them yet.
--
-- library(on_error?) -> globals: a new table of all that a program finds, except `require`. on_error(message) is called
-- for each error that `attempt` catches.
-- Methods of strings, `s:match(p)`, still are those of LuaJIT: only the outside can change them.
local wrapping = require("tests.wrap")

local NAMES = {
	bit = bit, math = math, string = string, table = table, assert = assert, error = error, next = next, pairs = pairs,
	ipairs = ipairs, tostring = tostring, tonumber = tonumber, type = type, setmetatable = setmetatable,
	_VERSION = _VERSION,
}

-- Whether a pattern captures a position: `()` outside of a set, and not as part of `%(` or `%b()`.
local function captures_position(pattern)
	local position = 1
	while position <= #pattern do
		local char = pattern:sub(position, position)
		if char == "%" then
			position = position + (pattern:sub(position + 1, position + 1) == "b" and 4 or 2)
		elseif char == "[" then
			position = position + (pattern:sub(position + 1, position + 1) == "^" and 2 or 1)
			-- A "]" that comes first belongs to the set.
			repeat
				position = position + (pattern:sub(position, position) == "%" and 2 or 1)
			until position > #pattern or pattern:sub(position, position) == "]"
			position = position + 1
		elseif pattern:sub(position, position + 1) == "()" then
			return true
		else
			position = position + 1
		end
	end
	return false
end

local function check_pattern(pattern)
	if captures_position(pattern) then
		error("a pattern can't capture a position", 0)
	end
end

local function sort(list, before)
	local copied, count = {}, 0
	for key in pairs(list) do
		if type(key) == "number" and key >= 1 and key % 1 == 0 then
			count = count + 1
		end
	end
	for index = 1, count do
		if list[index] == nil then
			error("this list has a gap", 0)
		end
		copied[index] = list[index]
	end
	table.sort(copied, before)
	for index = 1, count do
		list[index] = copied[index]
	end
end

return function(on_error)
	local globals = {}
	for name, value in pairs(NAMES) do
		if type(value) == "table" then
			local own = {}
			for field, item in pairs(value) do
				own[field] = item
			end
			value = own
		end
		globals[name] = value
	end
	globals.table.sort = sort
	function globals.string.find(text, pattern, from, plain)
		if not plain then
			check_pattern(pattern)
		end
		return string.find(text, pattern, from, plain)
	end
	function globals.string.match(text, pattern, from)
		check_pattern(pattern)
		return string.match(text, pattern, from)
	end
	function globals.string.gmatch(text, pattern)
		check_pattern(pattern)
		return string.gmatch(text, pattern)
	end
	function globals.string.gsub(text, pattern, replacement, count)
		check_pattern(pattern)
		return string.gsub(text, pattern, replacement, count)
	end
	function globals.attempt(func)
		local ran, result = pcall(func)
		if ran then
			return result
		end
		if on_error then
			on_error(result)
		end
		return nil, type(result) == "string" and result or "an error without a text"
	end
	for name, value in pairs(wrapping) do
		globals[name] = value
	end
	function globals.weak_map()
		return setmetatable({}, { __mode = "k" })
	end
	return globals
end
