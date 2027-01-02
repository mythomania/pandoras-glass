-- undeclared_functions_test.lua: which functions of a file undeclared_functions.lua says that other files can get without declared types.
local outside = ...
local checker = require("annotated_lua.checker")
local repository = require("pdog.conventions")

local CLASS = "local Queue = {}\nQueue.__index = Queue\nfunction Queue:size() return 1 end\n"
local OPERATION = "--: Operation = { cancel = Function({}, {}) }\n"

-- { what it is about, source, the names that are expected, with what each lacks }
local CASES = {
	{ "nothing is declared", "local M = {}\nfunction M.take(a) return a end\nreturn M", "M.take: a, results" },
	{ "all is declared", "local M = {}\nfunction M.take(a)\n\t--: is(a, Number)\n\t--: returns(Number)\n\treturn a\nend\nreturn M", "" },
	{ "only the parameters", "local M = {}\nfunction M.take(a)\n\t--: is(a, Number)\n\treturn a\nend\nreturn M", "M.take: results" },
	{ "only the results", "local M = {}\nfunction M.take(a, b)\n\t--: is(b, Number)\n\t--: returns(Number)\n\treturn b\nend\nreturn M", "M.take: a" },
	{ "nothing is returned", "local M = {}\nfunction M.take() end\nreturn M", "M.take: no results" },
	{ "it says that nothing is returned", "local M = {}\nfunction M.take()\n\t--: returns()\nend\nreturn M", "" },
	{ "it only fails", "local M = {}\nfunction M.take() error(\"no\") end\nreturn M", "M.take: no results" },
	{ "further values", "local M = {}\nfunction M.take(...)\n\t--: returns()\nend\nreturn M", "M.take: ..." },
	{ "further values that are declared", "local M = {}\nfunction M.take(...)\n\t--: is(..., Number)\n\t--: returns()\nend\nreturn M", "" },
	{ "parameters that nobody uses", "local M = {}\nfunction M.take(_, _)\n\t--: is(_, Number)\n\t--: returns()\nend\nreturn M", "M.take: _" },
	{ "the returned function", "local function take() return 1 end\nreturn take", "take: results" },
	{ "a returned function without a name", "return function(a) return a end", "return: a, results" },
	{ "a local that nobody gets", "local function take(a) return a end\ntake(1)\nreturn {}", "" },
	{ "a local in the returned table", "local function take() return 1 end\nreturn { take = take }", "take: results" },
	{ "written in the returned table", "return { take = function() return 1 end }", "take: results" },
	{ "a table in the returned one", "local inner = {}\nfunction inner.take() return 1 end\nreturn { inner = inner }", "inner.take: results" },
	{ "an arrow", "local M = {}\nM.twice = |n| -> n * 2\nreturn M", "M.twice: n, results" },
	{ "under two names", "local M = {}\nfunction M.take() return 1 end\nM.get = M.take\nreturn M", "M.take: results" },
	{ "one of two functions", "local function one() return 1 end\nlocal function two() return 2 end\nlocal M = {}\nM.take = #_VERSION > 9 and one or two\nreturn M", "one: results; two: results" },
	{ "made by another function", "local function make() return function() return 1 end end\nlocal M = {}\nM.take = make()\nreturn M", "M.take: results" },
	{ "set in a function", "local M = { take = function() return 1 end }\nlocal function change() M.take = function() return 2 end end\nchange()\nreturn M", "M.take: results" },

	{ "a named type", "--: Count = Function({ String }, { Number })\nlocal function f(s) return #s end\n--: is(f, Count)\nreturn f", "" },
	{ "a named type of a field", "--: Count = Function({ String }, { Number })\nlocal M = {}\nfunction M.f(s) return #s end\n--: is(M.f, Count)\nreturn M", "" },
	{ "the type of the table", "--: Module = { f = Function({ String }, { Number }) }\nlocal M = { f = function(s) return #s end } --: is(M, Module)\nreturn M", "" },
	{ "a local in a table with a declared type", "--: Module = { f = Function({ String }, { Number }) }\nlocal function f(s) return #s end\nlocal M = { f = f } --: is(M, Module)\nreturn M", "" },
	{ "written as an argument", "local function keep(f)\n\t--: is(f, Function({ Number }, { Number }))\n\t--: returns(Function({ Number }, { Number }))\n\treturn f\nend\nreturn { take = keep(function(a) return a end) }", "" },
	{ "one of the values of an argument", "local function keep(f)\n\t--: is(f, Optional(Function({ Number }, { Number })))\n\t--: returns(Optional(Function({ Number }, { Number })))\n\treturn f\nend\nreturn { take = keep(#_VERSION > 9 and function(a) return a end or nil) }", "" },
	{ "a field that a method sets", "local Queue = {}\nQueue.__index = Queue\nlocal M = {}\nfunction M.new()\n\t--: returns(Queue)\n\tlocal self = setmetatable({ run = nil }, Queue)\n\tfunction self.run() end\n\treturn self\nend\nreturn M", "Queue.run: no results" },
	{ "handed to a callback", "local M = {}\nfunction M.each(visit)\n\t--: is(visit, Function({ Function({}, {}) }, {}))\n\t--: returns()\n\tlocal function stop() end\n\tvisit(stop)\nend\nreturn M", "" },
	{ "written in declared results", OPERATION .. "local M = {}\nfunction M.start()\n\t--: returns(Operation)\n\treturn { cancel = function() end }\nend\nreturn M", "" },
	{ "in results that aren't declared, only the function that others get", "local M = {}\nfunction M.start()\n\tlocal function stop() end\n\treturn { stop = stop }\nend\nreturn M", "M.start: results" },

	{ "a method of a returned class", CLASS .. "return Queue", "Queue.size: results" },
	{ "a class by an instance", CLASS .. "local M = {}\nfunction M.new()\n\t--: returns(Queue)\n\treturn setmetatable({}, Queue)\nend\nreturn M", "Queue.size: results" },
	{ "a class in results that aren't declared", CLASS .. "local M = {}\nfunction M.new() return setmetatable({}, Queue) end\nreturn M", "Queue.size: results; M.new: results" },
	{ "a class in a declared type", CLASS .. "--: Holder = { queue = Queue }\nlocal M = {}\nfunction M.new()\n\t--: returns(Holder)\n\treturn { queue = setmetatable({}, Queue) }\nend\nreturn M", "Queue.size: results" },
	{ "a class in a type with parameters", CLASS .. "--: function Box(T) return { held = T } end\nlocal M = {}\nfunction M.new()\n\t--: returns(Box(Queue))\n\treturn { held = setmetatable({}, Queue) }\nend\nreturn M", "Queue.size: results" },
	{ "a class in a list", CLASS .. "local M = {}\nfunction M.all()\n\t--: returns(List(Queue))\n\treturn { setmetatable({}, Queue) }\nend\nreturn M", "Queue.size: results" },
	{ "a class that a callback gets", CLASS .. "local M = {}\nfunction M.each(visit)\n\t--: is(visit, Function({ Queue }, {}))\n\t--: returns()\n\tvisit(setmetatable({}, Queue))\nend\nreturn M", "Queue.size: results" },
	{ "a class that a callback without a type gets", CLASS .. "local M = {}\nfunction M.each(visit)\n\t--: returns()\n\tvisit(setmetatable({}, Queue))\nend\nreturn M", "Queue.size: results; M.each: visit" },
	{ "a class that nobody gets", CLASS .. "local queue = setmetatable({}, Queue)\nreturn { size = queue:size() }", "" },
	{ "a function in an instance", "local Queue = {}\nQueue.__index = Queue\nlocal M = {}\nfunction M.new()\n\t--: returns(Queue)\n\treturn setmetatable({ run = function() return 1 end }, Queue)\nend\nreturn M", "Queue.run: results" },
	{ "a field of an instance that gets its type below", "local Queue = {}\nQueue.__index = Queue\nlocal M = {}\nfunction M.new()\n\t--: returns(Queue)\n\tlocal self = setmetatable({ run = function() end }, Queue)\n\t--: is(self.run, Function({}, {}))\n\treturn self\nend\nreturn M", "" },
	{ "a method that extends a declared one", "--: Sized = { size = Method({}, { Number }) }\n" .. CLASS .. "--: extends(Queue, Sized)\nreturn Queue", "Queue.size: results" },

	{ "a function of another file", "local other = require(\"other\")\nreturn { take = other.take }", "" },
	{ "a generated file", "-- Generated by lua/bind/from_headers/write_bindings.lua\nlocal M = {}\nfunction M.take() return 1 end\nreturn M", "" },
}
local OTHER = "local M = {}\nfunction M.take() return 1 end\nreturn M"

local config = { provided = outside.names, annotation_names = repository.annotation_names, module_roots = { { "", "" } }, unrestricted_files = {}, generated_file_patterns = repository.generated_file_patterns }
local failures = 0
for _, case in ipairs(CASES) do
	local name, source, wanted = case[1], case[2], case[3]
	-- keeps_all: as for the compiler, which keeps the files whole
	for _, keeps_all in ipairs({ false, true }) do
		local check = checker(config, outside.names, { "main.lua", "other.lua" }, function(path) return path == "main.lua" and source or OTHER end, keeps_all)
		check("main.lua")
		local found = {}
		for _, one in ipairs(check.convention_declarations()["function"]) do
			if one.file == "main.lua" then
				local lacks = {}
				for parameter in one.message:gmatch("is%(([^,]+), %.%.%.%)") do lacks[#lacks + 1] = parameter end
				lacks[#lacks + 1] = one.message:find("returns(...)", 1, true) and "results" or one.message:find("returns()", 1, true) and "no results" or nil
				found[#found + 1] = one.name .. ": " .. table.concat(lacks, ", ")
			end
		end
		local got, problem = table.concat(found, "; "), check.errors()[1]
		if got ~= wanted or problem then
			failures = failures + 1
			outside.print(("FAIL %s%s\n  expected: %s\n  got: %s%s"):format(name, keeps_all and ", kept whole" or "", wanted, got, problem and "\n  error: " .. problem.message or ""))
		end
	end
end

local check = checker(config, outside.names, { "main.lua" }, function() return "local M = {}\nfunction M.take(a, b)\n\t--: is(b, Number)\n\treturn b\nend\nreturn M" end)
check("main.lua")
local one = check.convention_declarations()["function"][1]
local expected = "other files get 'M.take', but its parameter 'a' and results have no declared type: add --: is(a, ...); returns(...)"
if one.message ~= expected or one.from ~= 23 or one.to ~= 28 then
	failures = failures + 1
	outside.print(("FAIL the message: %d to %d: %s"):format(one.from, one.to, one.message))
end
outside.print(("undeclared functions: %d programs, %d failures"):format(#CASES, failures))
return failures == 0
