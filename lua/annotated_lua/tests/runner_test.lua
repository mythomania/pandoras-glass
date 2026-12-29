-- runner_test.lua: whether the runner notices when a program uses a wrong value. What it overlooks, no other test finds.
local outside = ...
local run = require("annotated_lua.tests.runner")(outside)

-- Programs that use a value of the wrong kind, whether LuaJIT says so or not.
local CRASHES = {
	"for i = nil, 2 do end", "for i = 1, nil do end", "for i = 1, 2, {} do end", "for x in nil do end", "for x in 1 do end",
	"local x = ({}).x.y", "local x = nil + 1", "local x = {} .. 'a'", "local x = 1 < 'a'", "local x = #nil", "local x = -{}",
	"local t = {} t[nil] = 1", "local x = ('a').rep()", "local x = ('a'):rep()", "local x = ('a'):rep({})", "local x = ('%d'):format()",
	"local x = ('%d'):format('x')", "local x = table.concat({ 1, {} })", "local x = table.concat({ true })",
	"local x = ('a'):gsub('a', nil)", "local x = ('a'):gsub('a', function() return {} end)", "local x = tostring()",
	"local x = math.max()", "local x = bit.bor('x')", "table.insert({}, 1, 2, 3)", "table.insert({})", "table.insert({}, 'a', 1)",
	"table.sort({ 1, 'a' })", "table.sort({ {}, {} })", "table.sort({ 1 }, 1)", "local x = (5):x()", "local x = ('a').x.y",
	"attempt(function() return nil + 1 end)", "attempt(function() for i = 1, nil do end end)",
	"local x = 1 --: is(x, String)", "local x = '1' --: is(x, Number)", "local x = nil --: is(x, Number)",
	"local x = { 1, 'a' } --: is(x, List(Number))", "local x = { a = 1 } --: is(x, Map(String, String))",
	"--: T = { a = Number }\nlocal x = { a = 'b' } --: is(x, T)", "--: T = { a = Number }\nlocal x = {} --: is(x, Optional(T))",
	"local function f(a, b) --: is(a, Number); is(b, String)\nend\nf(1, 2)",
	"local x = 1 --: is(x, OneOf(String, List(Number)))", "local x = 'c' --: is(x, OneOf(\"a\", \"b\"))",
	"--: T = { kind = \"a\", next = Optional(T) }\nlocal x = { kind = 'a', next = { kind = 'b' } } --: is(x, T)",
	"local x = {} --: is(x, Function({}, {}))",
}
local RUNS = {
	"error('a')", "error('attempt to call')", "error('attempt to call', 0)", "error({})", "error()", "assert(false)", "assert(nil, 'bad argument')",
	"local function f() error('attempt to', 2) end f()", "attempt(function() error('attempt to index') end)",
	"local x = ('a'):find('[')", "local x = string.char(300)", "table.sort({ 1, nil, 2 })", "while true do end",
	"local function f() return f() + 1 end f()", "local t = {} t[0 / 0] = 1", "local x = ('a'):gsub('a', '%2')",
	"local function f(n) attempt(function() return f(n + 1) end) return f(n + 1) end f(1)",
	"local x = nil --: is(x, Optional(Number))", "local x = 0 / 0 --: is(x, Number)", "local x = {} --: is(x, List(String))",
	"--: T = { a = Optional(Number) }\nlocal x = {} --: is(x, T)", "local x = 'b' --: is(x, OneOf(\"a\", \"b\"))",
}

local failures = 0
for index, list in ipairs({ CRASHES, RUNS }) do
	for _, source in ipairs(list) do
		local outcome = run({ main = source })
		if outcome.broken or (outcome.crash ~= nil) ~= (index == 1) then
			failures = failures + 1
			outside.print("FAIL " .. source .. "\n  " .. tostring(outcome.broken or outcome.crash or outcome.failed or "nothing happened"))
		end
	end
end
outside.print(("%d programs that crash or don't, %d failures"):format(#CRASHES + #RUNS, failures))
return failures == 0
