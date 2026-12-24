-- What the compiler says of what it can't compile.
--
-- refused: { { name in refusals.lua, code, the place that it points at, the file "two" that it requires? } }.
--   Code without `return M` stands in the function f of a module, with parameters whose names say their types: the frame.
local M = {}

M.frame = [[
local texts = require("unicode.texts")
local M = {}
--: Circle = { kind = "circle", r = Number }
--: Text = { kind = "text", s = String }
--: Shape = OneOf(Circle, Text)
--: Rec = { n = Optional(Number), s = Optional(String), on = Boolean, inner = Optional(Rec) }
function M.f(text, n, list, words, map, set, on, maybe, maybe_n, rec, shape, call, get)
	--: is(text, String)
	--: is(n, Number)
	--: is(list, List(Number))
	--: is(words, List(String))
	--: is(map, Map(String, Number))
	--: is(set, Set(String))
	--: is(on, Boolean)
	--: is(maybe, Optional(String))
	--: is(maybe_n, Optional(Number))
	--: is(rec, Rec)
	--: is(shape, Shape)
	--: is(call, Function({ String }, {}))
	--: is(get, Function({}, { Number }))
%s
end
return M
]]

local CLASS = [[
local M = {}
local C = {}
C.__index = C
function M.new(n)
	--: is(n, Number)
	return setmetatable({ n = n }, C)
end
%s
M.C = C
return M
]]
local function in_class(text)
	return (CLASS:gsub("%%s", function() return text end))
end

M.refused = {
	{ "text_length", "return #text", "#text" },
	{ "text_function", "return text:sub(1, 2)", "text:sub(1, 2)" },
	{ "text_function", "return text:lower()", "text:lower()" },
	{ "text_position", "return (text:find(\"a\"))", "text:find(\"a\")" },
	{ "text_position", "if text:find(\"a\", 3) then call(text) end", "3" },
	{ "pattern", "return text:match(\"%f[a]\")", "\"%f[a]\"" },
	{ "pattern", "return text:match(\"^.\")", "\"^.\"" },
	{ "pattern", "return (text:gsub(\"%s*\", \"\"))", "\"%s*\"" },
	{ "computed_pattern", "return text:match(text)", "text" },
	{ "captures", "for a, b in text:gmatch(\"%a+\") do call(a .. (b or \"\")) end", "b" },
	{ "replacement", "return (text:gsub(\"a\", function() return \"b\" end))", "function() return \"b\" end" },
	{ "count_of_gsub", "local new, count = text:gsub(\"a\", \"b\") call(new) return count", "text:gsub(\"a\", \"b\")" },
	{ "format", "return (\"%5.2f\"):format(n)", "(\"%5.2f\"):format(n)" },
	{ "format", "return (\"%02d\"):format(n)", "n" },
	{ "format_number", "return (\"%s\"):format(n)", "n" },
	{ "number_in_text", "return text .. n", "n" },
	{ "to_text", "return tostring(n)", "tostring(n)" },
	{ "unknown_order", "table.sort(list, function(a, b) return a < b end) local function less(a, b) return a < b end return less", "a < b" },
	{ "unknown_table", "local t = {} return #t", "#t" },
	{ "unknown_operand", "local function dotted(a) return a .. \".\" end return dotted", "a" },
	{ "two_tables", "local t = { 1, 2, size = 3 } return t.size", "size = 3" },
	{ "to_text", "return tostring(maybe)", "tostring(maybe)" },
	{ "to_text", "return tostring(maybe_n)", "tostring(maybe_n)" },
	{ "to_text", "return tostring(words)", "tostring(words)" },
	{ "other_table", "local numbers = {} --: is(numbers, Map(Number, Number))\nnumbers = list return numbers[1]", "list" },
	{ "other_table", "local function first(l) --: is(l, List(Number))\nreturn l[1] end local m = {} --: is(m, Map(Number, Number))\nreturn first(m)", "m" },
	{ "other_table", "local function get_it() return list end local m = get_it() --: is(m, Map(Number, Number))\nreturn m[1]", "get_it()" },
	{ "other_table", "local r = { m = {} } --: is(r, { m = Map(Number, Number) })\nr.m = list", "list" },
	{ "other_table", "local r = { m = list } --: is(r, { m = Map(Number, Number) })\nreturn r.m[1]", "list" },
	{ "other_table", "local function g(l) --: is(l, List(List(Number)))\nreturn l[1] end local t = {} --: is(t, List(Map(Number, Number)))\nreturn g(t)", "t" },
	{ "other_table", "local function g(m) --: is(m, OneOf(Map(Number, Number), String))\nreturn m end return g(list)", "list" },
	{ "other_table", "local function g(f) --: is(f, Function({ Map(Number, Number) }, { Number }))\nreturn f({}) end return g(function(l) --: is(l, List(Number))\nreturn #l end)", nil },
	{ "text_function", "return text:rep(n)", "text:rep(n)" },
	{ "count_of_map", "return #map", "#map" },
	{ "keyed_list", "local names = { [1] = \"one\", [7] = \"seven\" } return names", "[1] = \"one\"" },
	{ "twice", "local function f(g) --: is(g, Function({}, { Optional(OneOf(Number, Boolean)) }))\nreturn n > 1 and (g() or 1) end return f", "g()" },
	{ "item_twice", "return get() > 1 and list[n] and list[n] + 1", "list[n]" },
	{ "item_after_set", "if list[n] then list[n] = 1 return list[n] + 1 end", "list[n]" },
	{ "gap", "list[1] = nil", "list[1]" },
	{ "maybe_gap", "list[1] = maybe_n", "maybe_n" },
	{ "maybe_gap", "local new = { n, maybe_n } return new", "maybe_n" },
	{ "iterator", "local function next_one() return maybe_n end for one in next_one do call((\"%d\"):format(one)) end", "next_one" },
	{ "step", "for i = 1, 9, n do call((\"%d\"):format(i)) end", "n" },
	{ "library", "return tonumber(text)", "tonumber(text)" },
	{ "library", "return next(map)", "next(map)" },
	{ "library", "return math.log(n, 2)", "math.log(n, 2)" },
	{ "library_value", "local lower = { f = math.floor } return lower", "math.floor" },
	{ "concat", "return table.concat(list, \",\")", "table.concat(list, \",\")" },
	{ "error_level", "error(\"no\")", "error(\"no\")" },
	{ "assert_message", "local function why() return text end assert(on, why())", "why()" },
	{ "syntax", "return function(...) return ... end", "function(...) return ... end" },
	{ "syntax", "repeat local x = n if x > 3 then continue end n = n + 1 until x > 5", "repeat local x = n if x > 3 then continue end n = n + 1 until x > 5" },
	{ "bytes", "return text == \"\\255\"", "\"\\255\"" },
	{ "define_here", "local t = { } function t.g() return 1 end return t.g()", "t.g" },
	{ "require_here", "local late = require(\"unicode.texts\") return late.fold(text)", "require(\"unicode.texts\")" },
	{ "captured_parameter", "local function go(k, f) --: is(k, Number)\n--: is(f, Function({}, { Number }))\nif k < 1 then return f() end return go(k - 1, function() return k end) end return go(n, get)", "k" },
	{ "endless", [[
local M = {}
local even = nil
--: is(even, Optional(Function({ Number }, { Boolean })))
local function odd(n)
	--: is(n, Number)
	if n == 0 or not even then return false end
	return even(n - 1)
end
even = function(n)
	if n == 0 then return true end
	return odd(n - 1)
end
function M.f(n)
	--: is(n, Number)
	return odd(n)
end
return M
]], "return odd(n - 1)" },
	{ "class_inside", "local C = {} C.__index = C return setmetatable({ n = n }, C)", "setmetatable({ n = n }, C)" },
	{ "class_field", in_class("C.limit = 3"), "C.limit = 3" },
	{ "only_nil", [[
local M = {}
local C = {}
C.__index = C
function M.new() return setmetatable({ held = nil }, C) end
function C:has() return self.held ~= nil end
M.C = C
return M
]], "nil" },
	{ "foreign_field or the checker", [[
local two = require("two")
local M = {}
function M.f()
	local one = two.new(1)
	one.n = "text"
	return one
end
return M
]], "one.n", in_class("function C:get() return self.n end") },
	{ "method_value", in_class("function C:get() return self.n end\nfunction C:give() return C.get end"), "C.get" },
	{ "self_set", in_class("function C:other(one) --: is(one, C)\nself = one return self.n end"), "self" },
	{ "constructor_value", in_class("function M.maker() return M.new end"), "M.new" },
	{ "module_value", in_class("function M.all() return M end"), "M" },
	{ "module_field", in_class("M.count = 0\nfunction M.set() M.count = 1 end"), "M.count" },
	{ "module_result", "local M = 1\nreturn M + 1\n", "M + 1" },
}

return M
