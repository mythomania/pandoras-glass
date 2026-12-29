-- readonly_growth_test.lua: as growth_test.lua, for programs whose readonly views are many or deep. Prints for each the work with
-- all types changeable, and with readonly, at three sizes, each four times the one before.
local outside = ...
local checker, readonly, repository = require("annotated_lua.checker"), require("annotated_lua.readonly"), require("pdog.conventions")
local MOST_GROWTH = 8
local function each(size, make, between)
	local list = {}
	for index = 1, size do list[index] = make(index) end
	return table.concat(list, between or "\n") .. (between and "" or "\n")
end
local PROGRAMS = {
	{ "types in a chain, read to the end", 25, function(n)
		return each(n, function(i) return "--: T" .. i .. " = { next = Mutable(T" .. i + 1 .. "), list = Mutable(List(Mutable(T" .. i + 1 .. "))) }" end)
			.. "--: T" .. n + 1 .. " = { a = Number }\nlocal function f(t)\n--: is(t, T1)\n" .. "return t" .. each(n, function() return ".next" end, "") .. ".a\nend\nreturn f\n" end },
	{ "a type with many fields of its own kind, walked in a loop", 15, function(n)
		return "--: Node = { a = Number, " .. each(n, function(i) return "f" .. i .. " = Optional(Mutable(Node))" end, ", ") .. " }\nlocal function f(node)\n--: is(node, Node)\nlocal at, sum = node, 0\nwhile at do\nsum = sum + at.a\n"
			.. each(n, function(i) return (i > 1 and "else" or "") .. "if sum == " .. i .. " then at = at.f" .. i end) .. "else at = nil end\nend\nreturn sum\nend\nreturn f\n" end },
	{ "a OneOf with many cases that contain it", 12, function(n)
		return each(n, function(i) return "--: C" .. i .. " = { kind = 'c" .. i .. "', left = Mutable(E), all = Mutable(List(Mutable(E))) }" end)
			.. "--: E = OneOf(" .. each(n, function(i) return "C" .. i end, ", ") .. ")\n"
			.. "local M = {}\n" .. each(n, function(i) return "function M.f" .. i .. "(e)\n--: is(e, E)\nif e.kind == 'c" .. i .. "' then return e.left.kind else return e.all[1] end\nend" end) end },
	{ "types with parameters, each made of the one before", 12, function(n)
		return "--: function B0(T) return { value = T, get = Function({}, { T }) } end\n" .. each(n, function(i) return "--: function B" .. i .. "(T) return { value = T, inner = Mutable(B" .. i - 1 .. "(T)), list = List(B" .. i - 1 .. "(T)), get = Function({ T }, {}) } end" end)
			.. "local M = {}\n" .. each(n, function(i) return "function M.f" .. i .. "(b) return b.inner end\n--: is_function(M.f" .. i .. ", { B" .. i .. "(T) }, { B" .. i - 1 .. "(T) })\nfunction M.g" .. i .. "(b) return M.f" .. i .. "(b) end\n--: is_function(M.g" .. i .. ", { B" .. i .. "(Number) }, { B" .. i - 1 .. "(Number) })" end) .. "return M\n" end },
	{ "functions that hand on what they get", 40, function(n)
		return "--: T = { a = Number, l = Mutable(List(Mutable(T))) }\nlocal M = {}\n" .. each(n, function(i) return "function M.f" .. i .. "(x) return M.f" .. i + 1 .. "(x) end" end)
			.. "function M.f" .. n + 1 .. "(x)\n--: is(x, T)\nreturn x.l[1] end\nlocal function g(x)\n--: is(x, T)\nreturn M.f1(x) end\nreturn g\n" end },
	{ "a class with many fields and methods that read them", 25, function(n)
		return "--: T = { a = Number, l = Mutable(List(Mutable(T))) }\nlocal C = {}\nC.__index = C\nfunction C.new(t)\n--: is(t, Mutable(T))\nreturn setmetatable({ " .. each(n, function(i) return "f" .. i .. " = t" end, ", ") .. " }, C)\nend\n"
			.. each(n, function(i) return "function C:m" .. i .. "() return self.f" .. i .. ".l[1], self.f" .. i % n + 1 .. ".a end" end) .. "return C\n" end },
}
local failures = 0
for _, program in ipairs(PROGRAMS) do
	local line, last = {}, {}
	for _, times in ipairs({ 1, 4, 16 }) do
		local source = program[3](program[2] * times)
		for _, mode in ipairs({ "off", "check" }) do
			readonly.mode = mode == "check" and mode or nil
			local errors
			local took = outside.steps(function()
				local check = checker(setmetatable({ module_roots = { { "", "" } }, outside = {} }, { __index = repository }), outside.names, { "main.lua" }, function() return source end)
				check("main.lua")
				errors = check.errors()
			end)
			readonly.mode = nil
			line[#line + 1] = ("%s %.0f%s"):format(mode, took, last[mode] and (" (x%.1f)"):format(took / last[mode]) or "")
			if #errors > 0 then failures = failures + 1 outside.print("FAIL " .. program[1] .. " " .. mode .. ": " .. errors[1].message) end
			if mode == "check" and last[mode] and took / last[mode] > math.max(MOST_GROWTH, 1.3 * last.off_growth) then failures = failures + 1 outside.print("FAIL " .. program[1] .. " grows too fast") end
			if mode == "off" then last.off_growth = last.off and took / last.off or 0 end
			last[mode] = took
		end
	end
	outside.print(program[1] .. ": " .. table.concat(line, ", "))
end
return failures == 0
