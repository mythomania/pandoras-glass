-- hostile_test.lua [size | times]: programs that are made to take the checker forever. Each has to end with what
-- is expected of it, within SECONDS of processor time. size: how many times as large they are, 1 without it. times:
-- prints how long each takes, also at twice the size.
local outside = ...
local run = require("annotated_lua.tests.runner")(outside)

local SECONDS = 4
local times = outside.arguments[1] == "times"
local size = not times and tonumber(outside.arguments[1]) or 1

local function lines(first, last, format)
	local list = {}
	for index = first, last, first <= last and 1 or -1 do
		list[#list + 1] = (format:gsub("%$([-+]?%d*)", function(offset)
			return tostring(index + (tonumber(offset) or 0))
		end))
	end
	return table.concat(list, "\n") .. "\n"
end

-- f(f(...f(Number)))
local function nested(name, count, inner)
	return (name .. "("):rep(count) .. inner .. (")"):rep(count)
end
-- A function that hands on what has one type as the other
local function used_as(type, other)
	return "local function a(x) --: is(x, " .. other .. ")\nreturn x end\nlocal function b(x) --: is(x, " .. type
		.. ")\nreturn a(x) end\n"
end

-- { name, size, make(size) -> source, "passes" or a part of the message, how many errors? }
local CASES = {
	{ "fields of fields", 90, function(n)
		return lines(1, n, "--: T$ = { next$ = T$+1 }") .. "--: T" .. n + 1 .. " = { last = Number }\n"
			.. "local function f(x1) --: is(x1, T1)\n" .. lines(1, n, "local x$+1 = x$.next$") .. "return x" .. n + 1 .. ".last\nend\n"
	end, "passes" },
	{ "fields of fields in one expression", 300, function(n)
		return lines(1, n, "--: T$ = { next$ = T$+1 }") .. "--: T" .. n + 1 .. " = { last = Number }\n"
			.. "local function f(x) --: is(x, T1)\nreturn x" .. lines(1, n, ".next$"):gsub("\n", "") .. ".last\nend\n"
	end, "passes" },
	{ "a type in itself, by its fields", 300, function(n)
		return "--: T = { next = T, last = Number }\nlocal function f(x) --: is(x, T)\nreturn x" .. (".next"):rep(n) .. ".last\nend\n"
	end, "passes" },
	{ "a chain of calls", 400, function(n)
		return "--: T = { a = Number }\nlocal M = {}\n" .. lines(1, n, "function M.f$(x) return M.f$+1(x) end")
			.. "function M.f" .. n + 1 .. "(x) --: is(x, T)\nreturn x.a end\nlocal y = M.f1({ a = 1 })\n"
	end, "passes" },
	{ "a chain that gets nil at its start", 60, function(n)
		return "local M = {}\n" .. lines(1, n, "function M.f$(x) M.f$+1(x) end")
			.. "function M.f" .. n + 1 .. "(x) local y = (x ?? 1) + 1 end\nM.f1(nil)\n"
	end, "passes" },
	{ "a chain that returns nil at its end", 60, function(n)
		return "local M = {}\n" .. lines(1, n, "function M.f$() return M.f$+1() end")
			.. "function M.f" .. n + 1 .. "() if #\"a\" == 1 then return 1 end return nil end\nlocal y = (M.f1() ?? 1) + 1\n"
	end, "passes" },
	{ "a group of functions that all call each other", 40, function(n)
		local calls = {}
		for index = 1, n do
			calls[index] = "M.f" .. index .. "(x, n - 1)"
		end
		return "--: T = { a = Number }\nlocal M = {}\n" .. lines(1, n, "function M.f$(x, n) --: is(x, T)\nif n > 0 then\n"
			.. table.concat(calls, "\n") .. "\nend\nreturn x.a + n\nend") .. "local y = M.f1({ a = 1 }, 1)\n"
	end, "passes" },
	{ "a large circle of functions", 400, function(n)
		return "local M = {}\n" .. lines(1, n - 1, "function M.f$(x) return M.f$+1(x) end")
			.. "function M.f" .. n .. "(x) if x == 0 then return x end return M.f1(x - 1) end\nlocal y = M.f1(3)\n"
	end, "passes" },
	{ "a circle whose numbers of results grow", 50, function(n)
		return "local M = {}\n" .. lines(1, n - 1, "function M.f$() return 1, M.f$+1() end")
			.. "function M.f" .. n .. "() return M.f1() end\n"
	end, "passes" },
	{ "a function that returns itself", 1, function()
		return "local function f() return f end\n"
	end, "passes" },
	{ "a list in itself", 1, function()
		return "local function f()\nlocal x = {}\nx[1] = x\nreturn #x\nend\n"
	end, "passes" },
	{ "a function that takes itself", 1, function()
		return "local function f(x) return x(x) end\nlocal y = f(f)\n"
	end, "passes" },
	{ "lists in lists", 100, function(n)
		return "local x = " .. ("{ "):rep(n) .. "1" .. (" }"):rep(n) .. " --: is(x, " .. ("List("):rep(n) .. "Number"
			.. (")"):rep(n) .. ")\n"
	end, "passes" },
	{ "lists in lists, unwritten", 30, function(n)
		return "local function f(x)\n" .. lines(1, n, "for _, x in ipairs(x) do") .. "local y = x + 1\n" .. ("end\n"):rep(n)
			.. "end\n"
	end, "passes" },
	{ "generic functions that double a type", 20, function(n)
		return "local function f0(x) return function() return x, x end end\n"
			.. lines(1, n, "local function f$(x) return f$-1(f$-1(x)) end")
	end, "too large" },
	{ "tables that double with each function", 20, function(n)
		return "local function f0(x) return { a = x, b = x } end\n"
			.. lines(1, n, "local function f$(x) return { a = f$-1(x), b = f$-1(x) } end")
	end, "too large", 1 },
	{ "declared functions that double", 40, function(n)
		return "--: A0 = Function({ Number }, {})\n--: B0 = Function({ Number }, {})\n"
			.. lines(1, n, "--: A$ = Function({ A$-1, A$-1 }, { A$-1 })\n--: B$ = Function({ B$-1, B$-1 }, { B$-1 })")
			.. used_as("A" .. n, "B" .. n)
	end, "not a B39" },
	{ "functions with a parameter that double", 40, function(n)
		return "--: function A(T) return Function({ T, T }, { T }) end\n--: function B(T) return Function({ T, T }, { T }) end\n"
			.. used_as(nested("A", n, "Number"), nested("B", n, "Number"))
	end, "not a B(" },
	{ "tables with a parameter that double", 60, function(n)
		return "--: function A(T) return { a = T, b = T } end\n" .. used_as(nested("A", n, "Number"), nested("A", n, "String"))
	end, "needs an A" },
	{ "cases with a parameter that double", 60, function(n)
		return "--: function A(T) return OneOf({ is = \"a\", x = T, y = T }, { is = \"b\", x = T }) end\n"
			.. used_as(nested("A", n, "Number"), nested("A", n, "String"))
	end, "needs an A" },
	{ "a function type that is spelled out for more types each time", 40, function(n)
		return "--: function A0(T) return Function({ T }, {}) end\n"
			.. lines(1, n, "--: function A$(T) return Function({ A$-1(List(T)), A$-1(Function({ T }, {})) }, {}) end")
			.. used_as("A" .. n .. "(Number)", "A" .. n .. "(Number)")
	end, "too large" },
	{ "a table for more types each time", 40, function(n)
		return "--: function A0(T) return { a = T } end\n"
			.. lines(1, n, "--: function A$(T) return { a = A$-1(List(T)), b = A$-1(Optional(T)), c = A$-1({ T }) } end")
			.. used_as("A" .. n .. "(Number)", "A" .. n .. "(Number)")
	end, "passes" },
	{ "parameters that change places in each turn", 9, function(n)
		local names, turned, swapped, types = {}, {}, {}, {}
		for index = 1, n do
			names[index], turned[index], swapped[index] = "P" .. index, "P" .. index % n + 1, "P" .. index
			types[index] = nested("List", index, "Number")
		end
		swapped[1], swapped[2] = "P2", "P1"
		local source = ""
		for _, name in ipairs({ "A", "B" }) do
			source = source .. ("--: function %s(%s) return { get = Method({}, { P1 }), a = Method({}, { %s(%s) }), b = Method({}, { %s(%s) }) } end\n")
				:format(name, table.concat(names, ", "), name, table.concat(turned, ", "), name, table.concat(swapped, ", "))
		end
		names, types = table.concat(names, ", "), table.concat(types, ", ")
		return source .. "--: extends(A(" .. names .. "), B(" .. names .. "))\n"
			.. used_as("A(" .. types .. ")", "B(" .. types .. ")")
	end, "passes" },
	{ "a long chain of types with a parameter", 1000, function(n)
		return "--: function A0(T) return { a = T } end\n"
			.. lines(1, n, "--: function A$(T) return { a = A$-1(T), b = Optional(A$+1(T)) } end")
			.. "--: function A" .. n + 1 .. "(T) return { a = T } end\n" .. used_as("A" .. n .. "(Number)", "A" .. n .. "(Number)")
	end, "passes" },
	{ "a type that a function wraps again and again", 100, function(n)
		return "--: function Pair(A, B) return { a = A, b = B } end\n"
			.. "local function pair(a, b)\n\t--: is(a, A); is(b, B)\n\t--: returns(Pair(A, B))\n\treturn { a = a, b = b }\nend\nlocal x0 = 1\n"
			.. lines(1, n, "local x$ = pair(x$-1, x$-1)") .. "return x" .. n .. "\n"
	end, "passes" },
	{ "pairs of pairs", 14, function(n)
		return "local function pair(x) return function() return x, x end end\nlocal function f(x0)\n"
			.. lines(1, n, "local x$ = pair(x$-1)") .. "return x" .. n .. "\nend\nlocal y = f(1)\n"
	end, "passes" },
	{ "variables that hand nil on in a loop", 50, function(n)
		return "local i, " .. ("x0"):gsub("x0", function()
			local names = {}
			for index = 1, n do
				names[index] = "x" .. index
			end
			return table.concat(names, ", ")
		end) .. " = 0" .. (", 1"):rep(n) .. "\nlocal function f()\nend\nwhile i < 3 do\ni = i + 1\n"
			.. lines(1, n - 1, "x$ = x$+1") .. "x" .. n .. " = nil\nend\n"
	end, "passes" },
	{ "many types with the same fields", 400, function(n)
		return lines(1, n, "--: T$ = { a = Number, b = Number, own$ = Number }") .. "local M = {}\n"
			.. lines(1, n, "function M.f$(x) --: is(x, T$)\nreturn x.a + x.b + x.own$ end")
	end, "passes" },
	{ "captured locals that no type fits", 90, function(n)
		return lines(1, n, "local x$ = false\nlocal function f$()\n" .. ("if x$ then x$ = 3 end\n"):rep(5) .. "end\nf$()")
	end, "passes" },
	{ "functions that double, in a type with a parameter", 40, function(n)
		return lines(1, n, "--: F$ = Function({ F$+1, F$+1 }, {})") .. "--: F" .. n + 1 .. " = Function({}, {})\n"
			.. "--: function A(T) return { f = F1, a = T } end\n" .. used_as("A(Number)", "A(String)")
	end, "needs an A(String)" },
	{ "a type with a parameter, spelled out for many types", 1100, function(n)
		return "--: function May(T) return Optional(T) end\n" .. lines(1, n, "--: T$ = { a = Number }") .. "local M = {}\n"
			.. lines(1, n, "function M.f$(x) --: is(x, May(T$))\nreturn x end")
	end, "passes" },
	{ "a class with many fields", 150, function(n)
		return "local C = {}\nC.__index = C\nlocal function new() return setmetatable({}, C) end\n"
			.. lines(1, n, "function C:m$() self.k$ = 1 local y = self.k$+1 self:m$+1() end")
			.. "function C:m" .. n + 1 .. "() self.k" .. n + 1 .. " = 2 end\nlocal c = new()\nc:m1()\n"
	end, "passes" },
}

local failures = 0
for _, case in ipairs(CASES) do
	local name, first, make, expected, errors = unpack(case)
	local took = {}
	for turn = 1, times and 2 or 1 do
		local source = make(first * size * turn)
		local start = outside.clock()
		local outcome = run({ main = source }, true)
		took[turn] = outside.clock() - start
		local text = outcome.broken or #outcome.errors == 0 and "passes" or outcome.text
		if turn == 1 and not (text .. (outcome.broken and " broken" or "")):find(expected, 1, true) or outcome.broken
			or turn == 1 and errors and #outcome.errors ~= errors
			or took[turn] > SECONDS and not times then
			failures = failures + 1
			outside.print(("FAIL %s: %.1f s, %s"):format(name, took[turn], text:sub(1, 300)))
		end
		if times then
			outside.print(("%-50s %5d: %7.0f ms  %s"):format(name, first * turn, took[turn] * 1000, text:sub(1, 90)))
		end
	end
end
outside.print(("%d hostile programs, %d failures"):format(#CASES, failures))
return failures == 0
