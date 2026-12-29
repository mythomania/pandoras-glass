-- deep_test.lua: programs that go on for much longer than anybody would write them, or are nested as deep as the parser
-- allows. None may end in an error of the checker itself.
local outside = ...
local run = require("annotated_lua.tests.runner")(outside)

local function many(count, line)
	local list = {}
	for index = 1, count do
		list[index] = line(index)
	end
	return table.concat(list, "\n")
end
local function nested(count, open, inner, close)
	return open:rep(count) .. inner .. close:rep(count)
end

-- Name, whether it is accepted, program
local programs = {
	{ "sum", true, "return 1" .. ("+1"):rep(20000) },
	{ "comparisons", false, "return 1" .. ("<1"):rep(20000) },
	{ "and", true, "local a = 1 return a" .. (" and a"):rep(20000) },
	{ "or in a condition", true, "local function f(a) if a" .. (" or a"):rep(5000) .. " then return a end end return f" },
	{ "fields", false, "local function f(a) return a" .. (".a"):rep(10000) .. " end return f" },
	{ "calls", true, "local function f(a) return a" .. ("()"):rep(3000) .. " end return f" },
	{ "methods", true, 'return ("a")' .. (":upper()"):rep(20000) },
	{ "safe fields", false, "local a = {} return a" .. ("?.a"):rep(20000) },
	{ "functions in functions", true, nested(90, "return function() ", "", "end ") },
	{ "conditions in conditions", true, "local a = 1 " .. nested(190, "if a then ", "", "end ") },
	{ "loops in loops", true, "local a = 1 " .. nested(150, "while a do a = a + 1 ", "", "end ") },
	{ "elseif", true, "local a = 1 if a then " .. ("elseif a then "):rep(5000) .. "end" },
	{ "types in types", true, "local x = nil --: is(x, " .. nested(80, "Optional(List(", "Number", "))") .. ")" },
	{ "cases", true, "local x = nil --: is(x, Optional(OneOf(String" .. (", String"):rep(20000) .. ")))" },
	{ "functions defined further down", true, "local M = {} " .. many(1500, function(index)
		return ("function M.f%d(x) return M.f%d(x) end"):format(index, index + 1)
	end) .. " function M.f1501(x) return x + 1 end return M" },
	{ "fields that hold the one before", true, "local M = {} M.a0 = {} " .. many(5000, function(index)
		return ("M.a%d = { M.a%d }"):format(index, index - 1)
	end) .. " return M" },
	{ "a local in its own list", true, "local a = {} " .. ("a = { a } "):rep(5000) .. "return a" },
	{ "a function that uses the one before", true, "local a = nil " .. ("a = function() return a end "):rep(3000) .. "return a" },
	{ "arguments", true, "local function f(...) return ... end return f(1" .. (", 1"):rep(20000) .. ")" },
	{ "items", true, "return { 1" .. (", 1"):rep(50000) .. " }" },
	{ "assignments", true, "local a = 1 " .. ("a = a + 1 "):rep(20000) .. "return a" },
	{ "tests of a field", true, "local a = { b = nil } " .. ("if a.b then a.b = nil end "):rep(2000) .. "return a" },
}

local failures = 0
for _, program in ipairs(programs) do
	local name, is_accepted, source = unpack(program)
	local outcome = run({ main = source }, true)
	if outcome.broken or (#outcome.errors == 0) ~= is_accepted then
		failures = failures + 1
		outside.print("FAIL: " .. name .. ": " .. (outcome.broken or outcome.text):sub(1, 300))
	end
end
outside.print(("%d programs, %d failures"):format(#programs, failures))
return failures == 0
