-- hostile_test.lua [size | times]: programs that are made to take the type checker forever. Each has to end with what
-- is expected of it, within SECONDS of processor time. size: how many times as large they are, 1 without it. times:
-- prints how long each takes, also at twice the size.
local outside = ...
local both = require("tests.both")(outside)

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

-- { name, size, make(size) -> source, "passes" or a part of the message }
local CASES = {
	{ "fields of fields", 90, function(n)
		return lines(1, n, "--: T$ = { next$ = T$+1 }") .. "--: T" .. n + 1 .. " = { last = Number }\n"
			.. "local function f(x1)\n" .. lines(1, n, "local x$+1 = x$.next$") .. "return x" .. n + 1 .. ".last\nend\n"
	end, "passes" },
	{ "fields of fields in one expression", 300, function(n)
		return lines(1, n, "--: T$ = { next$ = T$+1 }") .. "--: T" .. n + 1 .. " = { last = Number }\n"
			.. "local function f(x)\nreturn x" .. lines(1, n, ".next$"):gsub("\n", "") .. ".last\nend\n"
	end, "passes" },
	{ "a type in itself, by its fields", 300, function(n)
		return "--: T = { next = T, last = Number }\nlocal function f(x)\nreturn x" .. (".next"):rep(n) .. ".last\nend\n"
	end, "passes" },
	{ "a chain of calls", 400, function(n)
		return "--: T = { a = Number }\nlocal M = {}\n" .. lines(1, n, "function M.f$(x) return M.f$+1(x) end")
			.. "function M.f" .. n + 1 .. "(x) return x.a end\nlocal y = M.f1({ a = 1 })\n"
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
		return "--: T = { a = Number }\nlocal M = {}\n" .. lines(1, n, "function M.f$(x, n)\nif n > 0 then\n"
			.. table.concat(calls, "\n") .. "\nend\nreturn x.a + n\nend") .. "local y = M.f1({ a = 1 }, 1)\n"
	end, "passes" },
	{ "a large circle of functions", 400, function(n)
		return "local M = {}\n" .. lines(1, n - 1, "function M.f$(x) return M.f$+1(x) end")
			.. "function M.f" .. n .. "(x) if x == 0 then return x end return M.f1(x - 1) end\nlocal y = M.f1(3)\n"
	end, "passes" },
	{ "a circle whose numbers of results grow", 50, function(n)
		return "local M = {}\n" .. lines(1, n - 1, "function M.f$() return 1, M.f$+1() end")
			.. "function M.f" .. n .. "() return M.f1() end\n"
	end, "would have to give more results than it gives itself" },
	{ "a function that returns itself", 1, function()
		return "local function f() return f end\n"
	end, "contain itself" },
	{ "a list in itself", 1, function()
		return "local function f()\nlocal x = {}\nx[1] = x\nreturn #x\nend\n"
	end, "contain itself" },
	{ "a function that takes itself", 1, function()
		return "local function f(x) return x(x) end\nlocal y = f(f)\n"
	end, "contain itself" },
	{ "lists in lists", 100, function(n)
		return "local x = " .. ("{ "):rep(n) .. "1" .. (" }"):rep(n) .. " --: is(x, " .. ("List("):rep(n) .. "Number"
			.. (")"):rep(n) .. ")\n"
	end, "passes" },
	{ "lists in lists, unwritten", 30, function(n)
		return "local function f(x)\n" .. lines(1, n, "for _, x in ipairs(x) do") .. "local y = x + 1\n" .. ("end\n"):rep(n)
			.. "end\n"
	end, "passes" },
	{ "shorthands in shorthands", 6, function(n)
		return "--: local function P1(x) return Function({ x }, { x }) end\n"
			.. lines(2, n, "--: local function P$(x) return P$-1(P$-1(x)) end")
			.. "local x --: is(x, Optional(P" .. n .. "(Number)))\n"
	end, "unfolds to more than" },
	{ "shorthands in shorthands, deeper", 20, function(n)
		return "--: local function P1(x) return Function({ x }, { x }) end\n"
			.. lines(2, n, "--: local function P$(x) return P$-1(P$-1(x)) end")
			.. "local x --: is(x, Optional(P" .. n .. "(Number)))\n"
	end, "unfolds to more than" },
	{ "generic functions that double a type", 20, function(n)
		return "local function f0(x) return function() return x, x end end\n"
			.. lines(1, n, "local function f$(x) return f$-1(f$-1(x)) end")
	end, "this type is too large" },
	{ "pairs of pairs", 14, function(n)
		return "local function pair(x) return function() return x, x end end\nlocal function f(x0)\n"
			.. lines(1, n, "local x$ = pair(x$-1)") .. "return x" .. n .. "\nend\nlocal y = f(1)\n"
	end, "this type is too large" },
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
			.. lines(1, n, "function M.f$(x) return x.a + x.b + x.own$ end")
	end, "passes" },
	{ "captured locals that no type fits", 90, function(n)
		return lines(1, n, "local x$ = false\nlocal function f$()\n" .. ("if x$ then x$ = 3 end\n"):rep(5) .. "end\nf$()")
	end, "would be a Boolean or a Number here" },
	{ "a class with many fields", 150, function(n)
		return "local C = {}\nC.__index = C\nlocal function new() return setmetatable({}, C) end\n"
			.. lines(1, n, "function C:m$() self.k$ = 1 local y = self.k$+1 self:m$+1() end")
			.. "function C:m" .. n + 1 .. "() self.k" .. n + 1 .. " = 2 end\nlocal c = new()\nc:m1()\n"
	end, "passes" },
}

local failures = 0
for _, case in ipairs(CASES) do
	local name, first, make, expected = unpack(case)
	local took = {}
	for turn = 1, times and 2 or 1 do
		local source = make(first * size * turn)
		local start = outside.clock()
		local outcome = both({ main = source })
		took[turn] = outside.clock() - start
		local text = outcome.passed and (outcome.difference or "passes") or outcome.text
		if turn == 1 and not (text .. (outcome.broken and " broken" or "")):find(expected, 1, true) or outcome.broken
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
