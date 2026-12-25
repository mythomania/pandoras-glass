-- random_test.lua <seed> <functions>: prints a random module as JavaScript, in the form of to_js.lua, and as
-- "expected.txt" what it says in LuaJIT. Functions that the compiler refuses are left out; how many is told at the end.
local outside = ...
local checker = require("checker")
local compile = require("javascript.compile")
local in_lua = require("javascript.tests.in_lua")
local new_random = require("javascript.tests.random")
local show_all = require("errors").show_all

local PATH = "lua/random.lua"
local seed, count = tonumber(outside.arguments[1]), tonumber(outside.arguments[2])
local random = outside.random(seed)
local made = new_random(function(n) return random(n) end, count)
local repository = require("repository")

local texts = outside.read("lua/unicode/texts.lua")
local left_out, refused, source = {}, 0, nil
local function read(path)
	return path == PATH and source or path == "lua/unicode/texts.lua" and texts or nil
end
local outputs, problems
for _ = 1, 6 do
	local parts, starts, at = { made.head }, {}, #made.head + 1
	for index, text in ipairs(made.functions) do
		if not left_out[index] then
			starts[#starts + 1] = { from = at, index = index }
			parts[#parts + 1] = text .. "\n"
			at = at + #text + 1
		end
	end
	parts[#parts + 1] = made.tail(left_out)
	source = table.concat(parts)
	local known = { PATH, "lua/unicode/texts.lua" }
	outputs, problems = compile({ paths = { PATH }, known = known, replaced = { ["lua/unicode/texts.lua"] = true }, repository = repository,
		read = read, new_check = function() return checker(repository, outside.names, known, read, true) end })
	if #problems == 0 then
		break
	end
	local was = refused
	for _, problem in ipairs(problems) do
		for place = #starts, 1, -1 do
			if starts[place].from <= problem.from then
				local index = starts[place].index
				refused = refused + (left_out[index] and 0 or 1)
				if not left_out[index] then
					outside.print_error("refused: " .. problem.message .. (outside.arguments[3] and "\n" .. show_all({ problem }, read) or ""))
				end
				left_out[index] = true
				break
			end
		end
	end
	if refused == was then
		break
	end
end
if #problems > 0 then
	outside.print_error(show_all(problems, read))
	return false
end
for _, one in ipairs(outputs) do
	outside.print("=== " .. one.name .. "\n" .. one.text:gsub("\n$", ""))
end
outside.print("=== source.lua\n" .. source)
local lines = {}
-- Some take hours, as a list grows while it is gone through.
local good, why = outside.limited(5000, function()
	in_lua(outside, read)("random").run(function(line) lines[#lines + 1] = line end)
end)
if not good and why ~= "endless" and not why:find("too many results to unpack", 1, true) then
	error(why, 0)
elseif not good then
	outside.print_error(seed .. ": takes too long in Lua, so it isn't compared")
	return true
end
outside.print("=== expected.txt\n" .. table.concat(lines, "\n"))
outside.print_error(("%d functions, %d refused"):format(count, refused))
return true
