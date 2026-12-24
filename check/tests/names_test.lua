-- names_test.lua: the declarations that names lead to, the files that are required, and every error of names.lua.
local checker = require("names")
local compare = require("tests.compare")
local provided = require("luajit")
local repository = require("repository")
local source_file = require("source_file")
local syntax = require("syntax")
local tree = require("tests.tree")

local tests = 0
local function expect(name, condition, message)
	tests = tests + 1
	if not condition then
		compare.report(name, tostring(message))
	end
end

local files = { "lua/a.lua", "lua/geom.lua", "lua/draw/list.lua", "lua/dotted.name.lua", "tests/support.lua",
	"tests/geom.lua" }
local function data(grants)
	return {
		provided = provided,
		annotation_names = { is = true, List = true },
		module_roots = { { "lua/", "lua/" }, { "tests/", "lua/", "tests/" } },
		grants = { ["lua/a.lua"] = grants },
	}
end
local function check(source, grants, file)
	local chunk = assert(syntax.parse(source))
	local result, errors = checker(data(grants), files)(file or "lua/a.lua", chunk)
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
local function expect_errors(source, grants, wanted)
	local _, errors = check(source, grants)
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
	{ "local t = { t = 1, [type] = print?.x }", "type>type print>print" },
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
	{ "local is\n--: is()", "is>7" },
	{ "local function f(a) --: is(a)\nend", "is>is a>18" },
	{ "do --: local a\n--: a = 1\nend local a --: a = 2", "a>14 a>36" },
	{ "local a repeat --: local a\nuntil a\n--: a = 1", "a>7 a>7" },
	{ "--: local T = {} function T:m() return self end", "T>11 self>18" },
}) do
	local source, wanted = case[1], case[2]
	local result, _, chunk = check(source, { "print" })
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
	{ "local a = b --: a = c", { "b", undeclared }, { "c", undeclared } },
	-- What only annotations declare.
	{ "--: local a\na = 1", { "a", "only an annotation of level 1 declares it" } },
	{ "--: local function a() end\nreturn a", { "a", "only an annotation of level 1 declares it" } },
	{ "local t --: local geom = require('geom')\nt = geom.x", { "geom", "only an annotation of level 1 declares it" } },
	{ "--: --: local a\n--: a = 1\n--: --: a = 2", { "a", "for annotation level 1: only an annotation of level 2" } },
	{ "--: --: --: local a\n--: --: is(a)", { "a", "for annotation level 2: only an annotation of level 3" } },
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
	expect_errors(case[1], nil, wanted)
end
do
	local _, errors = check("--: local abc\nabc = 1")
	expect("declared", errors[1].declared == 11, errors[1].declared)
end

-- require -----------------------------------------------------------------------------------------------------------
for _, case in ipairs({
	{ "local g = require('geom') local l = require 'draw.list'", "geom.lua 0 11, draw/list.lua 0 37" },
	{ "--: local geom = require('geom') is(geom.Point)", "geom.lua 1 18" },
	{ "--: is(require('geom').Point)", "geom.lua 1 8" }, { "--: --: is(require('geom').Point)", "geom.lua 2 12" },
	{ "return (require)('geom').x(require('draw.list'))", "geom.lua 0 8, draw/list.lua 0 28" },
	{ "return require('geom'):f().x + require('draw.list')", "geom.lua 0 8, draw/list.lua 0 32" },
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
	local result = check("return require('geom'), require('support')", nil, "tests/support.lua")
	expect("roots", result.requires[1].file == "lua/geom.lua" and result.requires[2].file == "tests/support.lua")
	local _, errors = check("return require('geom')", nil, "tools/x.lua")
	expect("no roots", #errors == 1)
end
local literal, only_called = "must be one literal string", "can only be called"
for _, case in ipairs({
	{ "return require(X)", "require(X)", literal }, { "return require('a' .. 'b')", "require('a' .. 'b')", literal },
	{ "return require()", "require()", literal }, { "return require('geom', 1)", "require('geom', 1)", literal },
	{ "return require(('geom'))", "require(('geom'))", literal }, { "return require { 'geom' }", "require { 'geom' }", literal },
	{ "return require('nowhere')", "'nowhere'", "not a module" },
	{ "return require('support')", "'support'", "not a module" },
	{ "return require('draw/list')", "'draw/list'", "not a module" },
	{ "return require('dotted.name')", "'dotted.name'", "not a module" },
	{ "return require('jit.dump')", "'jit.dump'", "not a module" }, { "return require('')", "''", "not a module" },
	{ "local r = require", "require", only_called }, { "local require = require", "require", only_called },
	{ "return pcall(require, 'geom')", "require", only_called }, { "return { require }", "require", only_called },
	{ "return require.x", "require", only_called }, { "return require:x()", "require", only_called },
	{ "return (require or 1)('geom')", "require", only_called }, { "return X -> require", "require", only_called },
	{ "require = 1", "require", "can't be assigned" }, { "function require() end", "require", "can't be assigned" },
}) do
	for _, before in ipairs({ "local X ", "--: local X ", "--: --: local X " }) do
		expect_errors(before .. case[1], nil, { { case[2], case[3] } })
	end
end

-- Access ------------------------------------------------------------------------------------------------------------
-- Every name that gives access, in every way to write it, at every level.
local access = "gives access to what is outside the program"
local levels = { "", "--: ", "--: --: " }
local function expect_refused(path, source, text, grants)
	for _, before in ipairs(levels) do
		expect_errors(before .. source, nil, { { text, "'" .. path .. "' " .. access } })
		for _, grant in ipairs(grants) do
			expect_errors(before .. source, { grant }, {})
		end
	end
end
for name, value in pairs(provided.globals) do
	if value == false then
		expect_refused(name, "return " .. name, name, { name })
		expect_refused(name, "return pcall(" .. name .. ")", name, { name })
		if name ~= "..." then
			expect_refused(name, name .. " = 1", name, { name })
			expect_refused(name, "local a = { (" .. name .. ").x }", name, { name })
		end
	end
end
local function expect_library(library, object, fields)
	for name, value in pairs(fields) do
		local path = library .. "." .. name
		if value == false then
			for _, text in ipairs({ object .. "." .. name, object .. "['" .. name .. "']", object .. "?." .. name,
				"(" .. object .. ")." .. name }) do
				expect_refused(path, "return " .. text, text, { path, library })
			end
			expect_refused(path, object .. "." .. name .. " = 1", object .. "." .. name, { path, library })
			-- Without any grant for the library, already the local is refused.
			expect_refused(library, "local l = " .. object .. " return l." .. name, object, { path, library })
		end
	end
end
for name, value in pairs(provided.globals) do
	if type(value) == "table" then
		expect_library(name, name, value)
	end
end
expect_library("jit.opt", "jit.opt", provided.globals.jit.opt)
for name, value in pairs(provided.modules) do
	local call = "require('" .. name .. "')"
	if value == false then
		expect_refused(name, "return " .. call .. ".x", call, { name })
	elseif type(value) == "table" then
		expect_library(name, call, value)
	end
end

-- What is free, and what a grant does not cover.
for _, before in ipairs(levels) do
	for _, source in ipairs({
		"local s, t = string, table return s.format('x'), t.concat({}), (s).rep, s['rep']",
		"local bit = require('bit') local f = function() return bit.band(1, 2) end",
		"local bit = bit local b = bit return b.bor", "return ('x'):rep(2), ('x').rep", "return require('table.new')(1, 2)",
		"local f = function(...) return ... end", "local string = {} string.x = 1 string = nil",
		"local print = type print(1) print = nil",
	}) do
		expect_errors(before .. source, nil, {})
	end
	expect_errors(before .. "local o = os return o.getenv('A'), os.execute('b'), o", { "os.getenv" }, {
		{ "os.execute", "'os.execute' " .. access }, { "o", "the library 'os' is not granted as a whole" } })
	expect_errors(before .. "local o = require('ffi') return o.string, o.C", { "ffi.string" },
		{ { "o.C", "'ffi.C' " .. access } })
	expect_errors(before .. "return os, require('ffi')", nil,
		{ { "os", "'os' " .. access }, { "require('ffi')", "'ffi' " .. access } })
	expect_errors(before .. "local o, f = os, require('ffi')", nil,
		{ { "os", "'os' " .. access }, { "require('ffi')", "'ffi' " .. access } })
	expect_errors(before .. "local ffi = require('ffi') ffi = ffi.new", { "ffi" }, {})
	expect_errors(before .. "return math.nothing, os.nothing", nil,
		{ { "math.nothing", "'math' has no 'nothing'" }, { "os.nothing", "'os' has no 'nothing'" } })
end

-- What gets hold of a library, or changes one for all files.
local as_value, assigned = "is not granted as a whole", "can't be assigned to"
for _, before in ipairs(levels) do
	for _, case in ipairs({
		{ "return string", "string" }, { "return pcall(rawset, table, 'insert', X)", "table" }, { "table:insert(X)", "table" },
		{ "return { string }", "string" }, { "local a, b = X, {}, string", "string" }, { "string[X] = 1", "string" },
		{ "return string[X]", "string" }, { "return string['x' .. X]", "string" }, { "return X or string", "string" },
		{ "return (string)", "(string)" }, { "return require('bit')", "require('bit')" }, { "X.a = string", "string" },
		{ "X = string", "string" }, { "local a = string return a", "a", 2 }, { "for k in pairs(string) do end", "string" },
		{ "return setmetatable({}, { __index = string })", "string" }, { "return X -> string", "string" },
		{ "string()", "string" }, { "return package[X]", "package" },
	}) do
		expect_errors(before .. "local X " .. before .. case[1], nil,
			{ { case[2], case[2] == "package" and "'package' is" .. as_value:sub(3) or as_value } })
	end
	for _, case in ipairs({
		{ "string.format = X", "string.format" }, { "string.new = X", "string.new" }, { "string['new'] = X", "string['new']" },
		{ "function string.trim() end", "string.trim" }, { "function string:trim() end", "string:trim" },
		{ "type = X", "type" }, { "function type() end", "type" }, { "type += 1", "type" }, { "string = X", "string" },
		{ "X, math.floor = 1, 2", "math.floor" }, { "string?.format = X", "string?.format" }, { "math.pi += 1", "math.pi" },
		{ "local s = string s.format = X", "s.format" }, { "local s = string s = X", "s" },
		{ "local bit = require('bit') bit = X", "bit" }, { "require('bit').band = X", "require('bit').band" },
	}) do
		expect_errors(before .. "local X " .. before .. case[1], nil, { { case[2], assigned } })
	end
end
expect_errors("--: List = 1", nil, { { "List", assigned } })

-- Data that contradicts itself.
expect("grant", not pcall(check, "", { "os.nothing" }) and not pcall(check, "", { "require" }))
do
	local both = data()
	both.annotation_names = { type = true }
	expect("name of both", not pcall(checker, both, files))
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
	local check_file = checker(data({ "print" }), files)
	check_file("lua/a.lua", syntax.parse("local a print(a)"))
	local _, errors = check_file("lua/geom.lua", syntax.parse("return a, print"))
	expect("state", #errors == 2)
end

-- The data ----------------------------------------------------------------------------------------------------------
-- What luajit.lua lists is what this LuaJIT has.
local function same_names(path, listed, present, ignored)
	for name in pairs(present) do
		expect(path, listed[name] ~= nil or ignored[name], path .. "." .. tostring(name) .. " is not listed")
	end
	for name, value in pairs(listed) do
		expect(path, present[name] ~= nil or ignored[name], path .. "." .. name .. " is not in LuaJIT")
		if type(value) == "table" and present[name] then
			same_names(path .. "." .. name, value, present[name], {})
		end
	end
end
same_names("_G", provided.globals, _G, { ["..."] = true })
local present = {}
for name in pairs(package.preload) do
	present[name] = true
end
for name in pairs(provided.modules) do
	expect(name, _G[name] or name == "jit.opt" or present[name], "no module " .. name)
end
for name in pairs(present) do
	expect(name, provided.modules[name] ~= nil, "module " .. name .. " is not listed")
end
same_names("ffi", provided.modules.ffi, require("ffi"), {})
same_names("jit.util", provided.modules["jit.util"], require("jit.util"), {})
same_names("jit.profile", provided.modules["jit.profile"], require("jit.profile"), {})
same_names("string.buffer", provided.modules["string.buffer"], require("string.buffer"), {})

-- The files use each of their grants.
for file, grants in pairs(repository.grants) do
	local chunk = assert(syntax.parse(source_file.read(arg[1] .. "/" .. file)))
	-- Without the files, what they require is an error either way.
	local _, with = checker(repository, {})(file, chunk)
	for index, grant in ipairs(grants) do
		local others = {}
		for other, path in ipairs(grants) do
			if other ~= index then
				others[#others + 1] = path
			end
		end
		local without = setmetatable({ grants = { [file] = others } }, { __index = repository })
		local _, errors = checker(without, {})(file, chunk)
		expect(file, #errors > #with, "does not need the grant " .. grant)
	end
end

print(tests .. " tests, " .. compare.failures .. " failures")
os.exit(compare.failures == 0 and 0 or 1)
