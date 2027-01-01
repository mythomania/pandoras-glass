-- names_test.lua <root>: the declarations that names lead to, the files that are required, every error of names.lua,
-- and that its lists are what exists. <root>: the repository
local outside = ...
local checker = require("annotated_lua.names")
local compare = require("annotated_lua.tests.compare")(outside)
local provided = require("annotated_lua.luajit")
local repository = require("pdog.conventions")
local syntax = require("annotated_lua.syntax")
local tree = require("annotated_lua.tests.tree")

local tests = 0
local function expect(name, condition, message)
	tests = tests + 1
	if not condition then
		compare.report(name, tostring(message))
	end
end

local files = { "lua/a.lua", "lua/geom.lua", "lua/draw/display_list.lua", "lua/dotted.name.lua", "tests/support.lua",
	"tests/geom.lua", "lua/start.lua" }
local data = {
	provided = provided,
	annotation_names = { is = true, List = true },
	module_roots = { { "lua/", "lua/" }, { "tests/", "lua/", "tests/" } },
	unrestricted_files = { ["lua/start.lua"] = true },
}
local function check(source, file)
	local chunk = assert(syntax.parse(source))
	local result, errors = checker(data, outside.names, files)(file or "lua/a.lua", chunk)
	return result, errors, chunk
end

-- The errors as "text: message", one a line; text: the bytes that the error is about.
local function show_errors(source, errors)
	local lines = {}
	for index, problem in ipairs(errors) do
		lines[index] = source:sub(problem.from, problem.to) .. ": " .. problem.message
	end
	return table.concat(lines, "\n")
end

-- Each of `wanted` is { text the error is about, part of its message }.
local function expect_errors(source, wanted, file)
	local _, errors = check(source, file)
	local shown = show_errors(source, errors)
	expect(source, #errors == #wanted, "errors: " .. shown)
	for index, problem in ipairs(errors) do
		local text, message = (wanted[index] or {})[1], (wanted[index] or {})[2]
		expect(source, text == source:sub(problem.from, problem.to) and problem.message:find(message, 1, true),
			"errors: " .. shown)
	end
end

-- Declarations ------------------------------------------------------------------------------------------------------
-- All Names of the source in order, each with the byte its declaration starts at, or the name that was handed in.
for _, case in ipairs({
	{ "local a = 1 local b = a", "a>7" },
	{ "local x --: is(x, A)\n--: A = { b = List(A) }", "is>is x>7 A>26 A>26 List>List A>26" },
	{ "local A --: A = {}", "A>7" },
	{ "local a = 1 local a = a a = a", "a>7 a>19 a>19" },
	{ "local a, a = 1 a = 1", "a>10" },
	{ "local function f() return f end", "f>16" },
	{ "local f function f() return f end", "f>7 f>7" },
	{ "local a function a.b() return a end", "a>7 a>7" },
	{ "local a function a:b(c) return self, c end", "a>7 self>9 c>22" },
	{ "local a function a:b(self) return self end", "a>7 self>22" },
	{ "local a function a.b() local self return self end", "a>7 self>30" },
	{ "local x = 1 local f = function(x) return x end x = 2", "x>32 x>7" },
	{ "local f = x -> x", "x>11" },
	{ "local f = |x, y| -> do return y end", "y>15" },
	{ "local i = 1 for i = i, i, i do i = 1 end i = 2", "i>7 i>7 i>7 i>17 i>7" },
	{ "local k = 1 for k, v in k do v = k end k = 2", "k>7 v>20 k>17 k>7" },
	{ "local a = 1 repeat local a = 2 until a a = 3", "a>26 a>7" },
	{ "local a = 1 do local a = 2 a = 3 end a = 4", "a>22 a>7" },
	{ "local a = 1 if a then local a a = 1 elseif a then local a a = 1 else local a a = 1 end a = 1",
		"a>7 a>29 a>7 a>57 a>76 a>7" },
	{ "local a = 1 while a do local a a = 1 end a = 1", "a>7 a>30 a>7" },
	{ "local t = {} t.a.b[t]:c(t)", "t>7 t>7 t>7" },
	{ "local t = { t = 1, [type] = pcall?.x }", "type>type pcall>pcall" },
	{ "local a = 1 local b = (a ? a : a) + -a", "a>7 a>7 a>7 a>7" },
	{ "local print = 1 local b = print", "print>7" },
	{ "local a = 1 a += a", "a>7 a>7" },
	-- Annotations.
	{ "local a = 1\n--: local b = a", "a>7" },
	{ "--: local a\nlocal a\na = 1 --: a = 2", "a>19 a>19" },
	{ "local a\n--: local a\na = 1 --: a = 2", "a>7 a>19" },
	{ "local a\n--: local a\n--: --: local a\na = 1 --: a = 2\n--: --: a = 3", "a>7 a>19 a>35" },
	{ "--: local type\nlocal a = type --: a = type", "type>type a>22 type>11" },
	{ "--: is(List)", "is>is List>List" },
	{ "--: --: is(type)", "is>is type>type" },
	{ "local is\n--: is()", "is>is" },
	{ "local function f(a) --: is(a)\nend", "is>is a>18" },
	{ "do --: local a\n--: a = 1\nend local a --: a = 2", "a>14 a>36" },
	{ "local a repeat --: local a\nuntil a\n--: a = 1", "a>7 a>7" },
	{ "--: local T = {} function T:m() return self end", "T>11 self>18" },
}) do
	local source, wanted = case[1], case[2]
	local result, _, chunk = check(source)
	local parts = {}
	tree.each(chunk, function(node)
		if node.type == "Name" then
			local declaration = result.declarations[node]
			parts[#parts + 1] = node.name .. ">" .. (type(declaration) == "table" and declaration.from or tostring(declaration))
		end
	end)
	local shown = table.concat(parts, " ")
	expect(source, shown == wanted, shown)
end

-- Names that lead nowhere -------------------------------------------------------------------------------------------
local undeclared = "' is not declared"
for _, case in ipairs({
	{ "a = 1", { "a", undeclared } }, { "a.b = 1", { "a", undeclared } }, { "a += 1", { "a", undeclared } },
	{ "function a() end", { "a", undeclared } }, { "function a.b() end", { "a", undeclared } },
	{ "function a:b() end", { "a", undeclared } }, { "a()", { "a", undeclared } }, { "a:b()", { "a", undeclared } },
	{ "a?.b()", { "a", undeclared } }, { "local a = a", { "a", undeclared } },
	{ "local a = b, c", { "b", undeclared }, { "c", undeclared } },
	{ "local a = { b = c, [d] = 1, e }", { "c", undeclared }, { "d", undeclared }, { "e", undeclared } },
	{ "for i = a, b, c do end i = 1", { "a", undeclared }, { "b", undeclared }, { "c", undeclared }, { "i", undeclared } },
	{ "for k in a do end k = 1", { "a", undeclared }, { "k", undeclared } },
	{ "while a do end", { "a", undeclared } }, { "do local a end a = 1", { "a", undeclared } },
	{ "if a then elseif b then else c = 1 end", { "a", undeclared }, { "b", undeclared }, { "c", undeclared } },
	{ "repeat until a", { "a", undeclared } }, { "return a", { "a", undeclared } },
	{ "local f = function(a) end a = 1", { "a", undeclared } }, { "local f = a -> a + b", { "b", undeclared } },
	{ "return a ? b : -c", { "a", undeclared }, { "b", undeclared }, { "c", undeclared } },
	{ "local t t[a] = b", { "a", undeclared }, { "b", undeclared } },
	{ "return a(b)(c).d[e] + f", { "a", undeclared }, { "b", undeclared }, { "c", undeclared }, { "e", undeclared },
		{ "f", undeclared } },
	{ "--: a = 1", { "a", undeclared } }, { "--: --: is(a)", { "a", undeclared } },
	-- Types that annotations declare.
	{ "--: A = { b = B }\n--: B = OneOf(A)", { "OneOf", undeclared } }, { "--: A = {}\nA()", { "A", undeclared } },
	{ "--: A = {}\nlocal x --: A = {}", { "A", "the type 'A' is declared twice" } },
	{ "--: Aa, Bb = {}, {}", { "Aa", undeclared }, { "Bb", undeclared } }, { "A = {} --: is(1, Ab)", { "A", undeclared },
		{ "Ab", undeclared } },
	{ "local a = b --: a = c", { "b", undeclared }, { "c", undeclared } },
	-- What only annotations declare.
	{ "--: local a\na = 1", { "a", "only an annotation of level 1 declares it" } },
	{ "--: local function a() end\nreturn a", { "a", "only an annotation of level 1 declares it" } },
	{ "local t --: local geom = require('geom')\nt = geom.x", { "geom", "only an annotation of level 1 declares it" } },
	{ "--: --: local a\n--: a = 1\n--: --: a = 2", { "a", "for annotation level 1: only an annotation of level 2" } },
	{ "--: --: --: local a\n--: --: is(a)", { "a", "for annotation level 2: only an annotation of level 3" } },
	-- Not a letter that stands for any type
	{ "--: --: local T\nlocal x = 1 --: is(x, T)", { "T", "for annotation level 1: only an annotation of level 2" } },
	{ "return List", { "List", "only annotations have it" } }, { "is(1)", { "is", "only annotations have it" } },
	{ "is = 1", { "is", "only annotations have it" } },
	{ "repeat --: local a\nuntil a", { "a", "only an annotation of level 1 declares it" } },
	{ "local f = function() --: local a\nreturn a end", { "a", "only an annotation of level 1 declares it" } },
	{ "do --: local a\nend a = 1", { "a", undeclared } },
}) do
	local wanted = {}
	for index = 2, #case do
		wanted[index - 1] = case[index]
	end
	expect_errors(case[1], wanted)
end
do
	local _, errors = check("--: local abc\nabc = 1")
	expect("declared", errors[1].places[1].from == 11 and errors[1].places[1].to == 13, errors[1].places[1].from)
end

-- require -----------------------------------------------------------------------------------------------------------
for _, case in ipairs({
	{ "local g = require('geom') local l = require 'draw.display_list'", "geom.lua 0 11, draw/display_list.lua 0 37" },
	{ "--: local geom = require('geom') is(geom.Point)", "geom.lua 1 18" },
	{ "--: is(require('geom').Point)", "geom.lua 1 8" }, { "--: --: is(require('geom').Point)", "geom.lua 2 12" },
	{ "return (require)('geom').x(require('draw.display_list'))", "geom.lua 0 8, draw/display_list.lua 0 28" },
	{ "return require('geom'):f().x + require('draw.display_list')", "geom.lua 0 8, draw/display_list.lua 0 32" },
	{ "local bit = require('bit')", "" },
	{ "local require = type require('no.' .. 'module')", "" },
}) do
	local source, wanted = case[1], case[2]
	local result, errors = check(source)
	local shown = {}
	for index, required in ipairs(result.requires) do
		shown[index] = required.file:gsub("^lua/", "") .. " " .. required.level .. " " .. required.call.from
	end
	expect(source, #errors == 0, show_errors(source, errors))
	expect(source, table.concat(shown, ", ") == wanted, table.concat(shown, ", "))
end
do
	local result = check("return require('geom'), require('support')", "tests/support.lua")
	expect("roots", result.requires[1].file == "lua/geom.lua" and result.requires[2].file == "tests/support.lua")
	local _, errors = check("return require('geom')", "tools/x.lua")
	expect("no roots", #errors == 1)
end
local literal, only_called = "must be one literal string", "can only be called"
for _, case in ipairs({
	{ "return require(X)", "require(X)", literal }, { "return require('a' .. 'b')", "require('a' .. 'b')", literal },
	{ "return require()", "require()", literal }, { "return require('geom', 1)", "require('geom', 1)", literal },
	{ "return require(('geom'))", "require(('geom'))", literal }, { "return require { 'geom' }", "require { 'geom' }", literal },
	{ "return require('nowhere')", "'nowhere'", "not a module" },
	{ "return require('support')", "'support'", "not a module" },
	{ "return require('draw/display_list')", "'draw/display_list'", "not a module" },
	{ "return require('dotted.name')", "'dotted.name'", "not a module" },
	{ "return require('string')", "'string'", "not a module" },
	{ "return require('start')", "'start'", "can't be required: lua/start.lua is outside the program" },
	{ "return require('jit.dump')", "'jit.dump'", "not a module" }, { "return require('')", "''", "not a module" },
	{ "local r = require", "require", only_called }, { "local require = require", "require", only_called },
	{ "return pcall(require, 'geom')", "require", only_called }, { "return { require }", "require", only_called },
	{ "return require.x", "require", only_called }, { "return require:x()", "require", only_called },
	{ "return (require or 1)('geom')", "require", only_called }, { "return X -> require", "require", only_called },
	{ "require = 1", "require", "can't be assigned" }, { "function require() end", "require", "can't be assigned" },
}) do
	for _, before in ipairs({ "local X ", "--: local X ", "--: --: local X " }) do
		expect_errors(before .. case[1], { { case[2], case[3] } })
	end
end

-- Access ------------------------------------------------------------------------------------------------------------
-- Every name that doesn't exist inside is refused there and free outside, in every way to write it, at every level.
local access = "reaches outside the program"
local levels = { "", "--: ", "--: --: " }
local function expect_refused(path, source, text)
	for _, before in ipairs(levels) do
		expect_errors(before .. source, { { text, "'" .. path .. "' " .. access } })
		expect_errors(before .. source, {}, "lua/start.lua")
	end
end
for name in pairs(provided.globals) do
	if not outside.names.globals[name] then
		expect_refused(name, "return " .. name, name)
		expect_refused(name, "return pcall(" .. name .. ")", name)
		expect_refused(name, name .. " = 1", name)
	end
end
-- inside: the names of the library that exist inside, or nil when it doesn't exist there itself.
local function expect_library(library, object, fields, inside)
	for name in pairs(fields) do
		local refused = not inside and library or not inside[name] and library .. "." .. name
		if refused then
			for _, text in ipairs({ object .. "." .. name, object .. "['" .. name .. "']", object .. "?." .. name,
				"(" .. object .. ")." .. name }) do
				expect_refused(refused, "return " .. text, inside and text or object)
			end
			expect_refused(refused, object .. "." .. name .. " = 1", inside and object .. "." .. name or object)
			expect_refused(refused, "local l = " .. object .. " return l." .. name, inside and "l." .. name or object)
		end
	end
end
for name, value in pairs(provided.globals) do
	if type(value) == "table" then
		expect_library(name, name, value, outside.names.globals[name])
	end
end
for name, value in pairs(provided.modules) do
	-- What exists as a global is no module by the same name.
	if not outside.names.globals[name] then
		for _, before in ipairs(levels) do
			local source = before .. "return require('" .. name .. "').x"
			expect_errors(source, { { "'" .. name .. "'", "'" .. name .. "' " .. access } })
			expect_errors(source, value == true and {} or { { "require('" .. name .. "').x", "has no 'x'" } }, "lua/start.lua")
		end
	end
end

-- What is free.
for _, before in ipairs(levels) do
	for _, source in ipairs({
		"local s, t = string, table return s.format('x'), t.concat({}), (s).rep, s['rep']",
		"local bit = require('bit') local f = function() return bit.band(1, 2) end",
		"local bit = bit local b = bit return b.bor", "return ('x'):rep(2), ('x').rep",
		"local a, b = ...", "local string = {} string.x = 1 string = nil", "local print = type print(1) print = nil",
		-- A library is the file's own.
		"return string", "return { string }, pcall(rawset, table, 'insert', 1)", "local a, b = 1, {}, string return a",
		"return string['x' .. 1], (string)", "return setmetatable({}, { __index = string })", "table:insert(1)",
	}) do
		expect_errors(before .. source, {})
	end
	expect_errors(before .. "return math.nothing, os.nothing",
		{ { "math.nothing", "'math' has no 'nothing'" }, { "os", "'os' " .. access } })
	expect_errors(before .. "local o = require('ffi') return math.nothing, os.nothing, o.nothing, nothing", {
		{ "math.nothing", "'math' has no 'nothing'" }, { "os.nothing", "'os' has no 'nothing'" },
		{ "o.nothing", "'ffi' has no 'nothing'" }, { "nothing", undeclared } }, "lua/start.lua")
	expect_errors(before .. "return require('start')", { { "'start'", "is outside the program" } }, "lua/start.lua")
	expect_errors(before .. "string.dump = nil package.loaders = {} print = 1", {}, "lua/start.lua")
end

local assigned = "can't be assigned to"
for _, before in ipairs(levels) do
	for _, case in ipairs({
		{ "string.format = X", "string.format" }, { "string.new = X", "string.new" }, { "string['new'] = X", "string['new']" },
		{ "function string.trim() end", "string.trim" }, { "function string:trim() end", "string:trim" },
		{ "type = X", "type" }, { "function type() end", "type" }, { "type += 1", "type" }, { "string = X", "string" },
		{ "X, math.floor = 1, 2", "math.floor" }, { "string?.format = X", "string?.format" }, { "math.pi += 1", "math.pi" },
		{ "local s = string s.format = X", "s.format" }, { "local s = string s = X", "s" },
		{ "local bit = require('bit') bit = X", "bit" }, { "require('bit').band = X", "require('bit').band" },
	}) do
		expect_errors(before .. "local X " .. before .. case[1], { { case[2], assigned } })
	end
end
expect_errors("--: List = 1", { { "List", assigned } })

-- Tables ------------------------------------------------------------------------------------------------------------
-- A key that is written twice is refused at every level, inside and outside.
for _, before in ipairs(levels) do
	for _, file in ipairs({ "lua/a.lua", "lua/start.lua" }) do
		for _, case in ipairs({
			{ "{ a = 1, a = 1 }", "a" }, { "{ a = nil, b = 1, ['a'] = 2 }", "'a'", "a" }, { "{ 'x', [1] = 'y' }", "1" }, { "{ [2] = 'x', 'y', 'z' }", "'z'", "2" },
			{ "{ [1] = 'x', [1.0] = 'y' }", "1.0", "1" }, { "{ [true] = 1, [true] = 2 }", "true" }, { "{ [false] = 1, [false] = 2 }", "false" }, { "{ [-1] = 1, [-1] = 2 }", "-1" },
			{ "{ a = { b = 1 }, b = { a = 1, a = 2 } }", "a" },
		}) do
			expect_errors(before .. "local X = " .. case[1], { { case[2], "the key '" .. (case[3] or case[2]) .. "' is in this table twice" } }, file)
		end
		expect_errors(before .. "local X = { a = 1, a = 2, a = 3 }", { { "a", "twice" }, { "a", "twice" } }, file)
		for _, source in ipairs({ "{ a = 1, b = { a = 1 } }", "{ a = { a = 1 }, b = { a = 1 } }", "{ 'x', ['1'] = 'y', [2] = 'z', ['true'] = 1, [true] = 2, [false] = 3 }", "{ [1] = 1, [1LL] = 2, [-1] = 3 }",
			"{ [-1] = 1, [-1LL] = 2, [~1] = 3, [-(1)] = 4, [2 - 3] = 5 }" }) do
			expect_errors(before .. "local X = " .. source, {}, file)
		end
	end
end

-- The first one is shown, too: its key, or all of it if it has none.
for source, first in pairs({ ["return { a = 1, ['a'] = 2 }"] = "a", ["return { ['a'] = 1, a = 2 }"] = "'a'", ["return { 'x', [1] = 'y' }"] = "'x'" }) do
	local _, errors = check(source)
	local place = errors[1].places[1]
	expect(source, source:sub(place.from, place.to) == first, "the first is shown as " .. source:sub(place.from, place.to))
end

-- Data that contradicts itself.
do
	local both = setmetatable({ annotation_names = { type = true } }, { __index = data })
	expect("name of both", not pcall(checker, both, outside.names, files))
end

-- Length and depth --------------------------------------------------------------------------------------------------
for name, source in pairs({
	operators = "local a = 1 a = a" .. (" + a"):rep(100000) .. " + b", suffixes = "local a = b" .. (".c(1)[2]:d()"):rep(50000),
	annotations = ("--: "):rep(100000) .. "b()", functions = ("return function() "):rep(95) .. "b()" .. (" end"):rep(95),
	calls = "return " .. ("type("):rep(190) .. "b" .. (")"):rep(190),
}) do
	local ran, _, errors = pcall(check, source)
	expect(name, ran and #errors == 1 and source:sub(errors[1].from, errors[1].to) == "b", ran and #errors or "failed")
end

-- The state of one file does not reach the next.
do
	local check_file = checker(data, outside.names, files)
	check_file("lua/start.lua", syntax.parse("local a print(a)"))
	local _, errors = check_file("lua/geom.lua", syntax.parse("return a, print"))
	expect("state", #errors == 2)
end

-- The data ----------------------------------------------------------------------------------------------------------
local function same_names(path, listed, present)
	for name in pairs(present) do
		expect(path, listed[name] ~= nil, path .. "." .. tostring(name) .. " is not listed")
	end
	for name, value in pairs(listed) do
		expect(path, present[name] ~= nil, path .. "." .. name .. " does not exist")
		if type(value) == "table" and present[name] then
			expect(path, type(present[name]) == "table", path .. "." .. name .. " is no table")
			same_names(path .. "." .. name, value, type(present[name]) == "table" and present[name] or {})
		end
	end
end
same_names("LuaJIT", provided.globals, outside.luajit.globals)
same_names("LuaJIT's modules", provided.modules, outside.luajit.modules)
-- What the checker takes to exist inside is what a file finds there, and nothing else is.
same_names("inside", outside.names.globals, outside.inside.globals)
same_names("inside", outside.inside.globals, outside.names.globals)
same_names("inside, modules", outside.names.modules, outside.inside.modules)
-- What sandbox.lua adds is there inside, and nowhere else.
for name in pairs(outside.names.globals) do
	if not provided.globals[name] then
		expect(name, name == "weak_map" or name == "create_step_function", name .. " is not in LuaJIT")
		expect_errors("return " .. name, {})
		expect_errors("return " .. name, { { name, "'" .. name .. "' is not declared" } }, "lua/start.lua")
	end
end

-- Every file that is outside has to be.
for file in pairs(repository.unrestricted_files) do
	local chunk = assert(syntax.parse(outside.read(outside.arguments[1] .. "/" .. file)))
	local as_inside = setmetatable({ unrestricted_files = {} }, { __index = repository })
	local _, errors = checker(as_inside, outside.names, {})(file, chunk)
	expect(file, show_errors("", errors):find(access, 1, true), "could be inside")
end

outside.print(tests .. " tests, " .. compare.failures .. " failures")
return compare.failures == 0
