-- library_test.lua <seed> <calls>: whether the types of lua/annotated_lua/lua_library.lua hold for what LuaJIT does. Calls the functions
-- with random arguments, unusual ones among them. What the checker accepts, of a call and of the types of its results,
-- has to hold when it runs. The other way around, each argument that LuaJIT looks at has to be a parameter there.
local outside = ...
local library = require("annotated_lua.library")
local declared = require("annotated_lua.declared_library")(outside.names.library.source)
local run = require("annotated_lua.tests.runner")(outside)

local seed, count = tonumber(outside.arguments[1]), tonumber(outside.arguments[2])
local BATCH = 60

local NUMBERS = { "0", "1", "2", "3", "-1", "-2", "0.5", "-0.5", "1.5", "40", "64", "255", "256", "1e15", "2 ^ 53", "-(2 ^ 53)", "2 ^ 31",
	"1e300", "1 / 0", "-1 / 0", "0 / 0", "-0" }
local STRINGS = { '""', '"a"', '"abc"', '"10"', '"0x1p4"', '" 7 "', '"\\0a"', '"a\\nb"', '"ä"', '"%a"', '"%a+"', '"()"', '"(a)()"', '"(b)(c)"',
	'"^"', '"^a"', '"$"', '"."', '"b*"', '"b-"', '"%f[%w]"', '"(%a)%1"', '"%bab"', '"%"', '"["', '"("', '"%2"', '"%1"', '"%0"', '"%d"', '"%5.1f"',
	'"%s"', '"%c"', '"%q"', '"%x"', '"%%"', '"%z"', '"nan"', '"inf"' }
local FUNCTIONS = { "function() end", "function(...) return ... end", "|| -> nil", "|| -> 1", '|| -> "a"', "|| -> true", "|| -> {}", "|x| -> x",
	"|x| -> { x }", "|a, b| -> a", "|a, b| -> b", "|a, b| -> a < b", "|a, b| -> a > b", "|a, b| -> true", "|a, b| -> b ~= nil", '|x| -> x .. "b"',
	"|a, b| -> b and 1", "function() return 1, 2 end", 'function() error("own") end', "string.upper", "tostring", "tonumber", "type", "error",
	"math.max", "assert", "next", "table.insert", "string.byte", "table.remove", "unpack" }
local TABLES = { "{}", "{ 1, 2, 3 }", "{ 3, 1, 2 }", "{ 0 / 0, 1 }", '{ "a", "b" }', '{ "b", "a", "c" }', "{ 1, nil, 3 }", '{ "a", nil, "c", nil }', "{ nil }",
	"{ nil, 2 }", "{ {}, {} }", "{ { 1 }, { 2 } }", '{ 1, "a" }', '{ "a", 1 }', "{ true, false }", "{ a = 1 }", '{ a = "b", b = "c" }', '{ [0] = "a", "b" }',
	"{ [0] = 5 }", "{ [-1] = 1 }", "{ [0.5] = 1 }", '{ ["1"] = 1 }', "{ [3] = 1 }", "{ function() end }", "{ a = false }", "{ a = {} }", '{ [1] = 2, x = "a" }' }
local OTHERS = { "nil", "nil", "true", "false", "(nothing())", "nothing()", "two()", "words()", "maybe(1)", "maybe()", "list", "map", "gaps", "text" }
local FROM = {
	Number = NUMBERS, String = STRINGS, Written = STRINGS, Function = FUNCTIONS, Reads = TABLES, Items = TABLES, List = TABLES,
	Boolean = { "true", "false" }, Iteration = { "nil" },
}
local START = [[
local function nothing() end
local function two() return 1, 2 end
local function words() return "a", "b", "c" end
local function maybe(x) if x then return x end end
local list = { 5, 4 } --: is(list, List(Number))
local map = { k = 1 } --: is(map, Map(String, Number))
local gaps = {} --: is(gaps, List(String))
gaps[1], gaps[3] = "a", "c"
local text = tostring(12)
]]
local _, HEAD = START:gsub("\n", "")

-- What is asked of a call: whether it runs, and which types its results have. %s: the call
local QUESTIONS = { "local _ = %s", "%s", "local _ = tostring(%s)", "table.insert(list, %s)", "local _ = string.char(%s)", "for _ in %s do break end" }
for _, type in ipairs({ "Number", "String", "Boolean", "OneOf(String, Number)", "List(Number)", "List(String)", "Map(String, Number)" }) do
	for _, wanted in ipairs({ type, "Optional(" .. type .. ")" }) do
		for index, names in ipairs({ "r", "_, r", "_, _, r" }) do
			if index == 1 or type == "Number" or type == "String" or type == "OneOf(String, Number)" then
				QUESTIONS[#QUESTIONS + 1] = "local " .. names .. " = %s --: is(r, " .. wanted .. ")"
			end
		end
	end
	QUESTIONS[#QUESTIONS + 1] = "local r = { %s } --: is(r, List(" .. type .. "))"
end
QUESTIONS[#QUESTIONS + 1] = "local r = { list, %s } --: is(r[1], List(Number))"

-- { path, params: for each form a list of names of types, `rest`? } of all functions
local functions = {}
-- What a use of those can be made from that take and give only Numbers and Strings: { path, takes, gives }, both a list of "n" and "s"
local simple = {}
local LETTER = { Number = "n", String = "s" }
for _, one in ipairs(declared) do
	local params, takes, gives = {}, {}, {}
	for index, param in ipairs(one.params or {}) do
		local value, is_optional = param.type, false
		while value.type == "Call" and value.callee.name == "Optional" do
			value, is_optional = value.args[1], true
		end
		params[index] = { from = value.type == "Call" and value.callee.name or value.name, is_rest = param.is_rest, is_optional = is_optional }
		takes[index] = not is_optional and LETTER[param.type.name] or nil
	end
	for index, item in ipairs(one.func and one.type.args[2].items or {}) do
		gives[index] = LETTER[item.value.name]
	end
	if one.func then
		functions[#functions + 1] = { path = one.path, params = params }
		if #params > 0 and #takes == #params and #gives == 1 and #one.type.args[2].items == 1 then
			simple[#simple + 1] = { path = one.path, takes = takes, gives = gives[1] }
		end
	end
end
table.sort(functions, function(a, b) return a.path .. #a.params < b.path .. #b.params end)

-- Uses of each function that are right, with and without all that is optional, and what each result certainly is. n, s:
-- a Number and a String; ns, ss: lists of them; m: a Map(String, Number)
local RIGHT = {
	"s = _VERSION", "n = assert(n)", "local a, b = assert(n, s) n = a s = b", "assert(n, n)", "pcall(|| -> error(s))", "pcall(|| -> error(s, 2))",
	"s = tostring(nil)", "s = tostring(n)", "s = type(nil)", "s = type(ns)", "n = tonumber(s) ?? 1", "n = tonumber(n) ?? 1",
	"n = tonumber(ns) ?? 1", "n = tonumber(s, 16) ?? 1", "n = tonumber(n, 16) ?? 1", "n = tonumber(s, nil) ?? 1", "s = tostring(tonumber(s))",
	"local k, v = next(m) if k then s = k end if v then n = v end", "local k, v = next(m, s) if k then s = k end if v then n = v end",
	"local k, v = next(ns, nil) if k then n = k end if v then n = v end", "s = tostring(next(m))", "for k, v in pairs(m) do s = k n = v end",
	"for i, x in ipairs(ss) do n = i s = x end", "local f, state, at = pairs(m) local k = f(state, nil) if k then s = k end",
	"local f, state, at = ipairs(ss) local k, x = f(state, 0) if k and x then n = k s = x end", "for k, x in next, m do s = k n = x end",
	"local a, b = unpack(ns) if a and b then n = a + b end", "local a = unpack(ns, 1) if a then n = a end", "local a = unpack(ns, 1, 2) if a then n = a end",
	"local worked, x = pcall(|| -> n) if worked then n = x else s = x end", "local worked, why = pcall(function() end) if not worked then s = why end",
	"s = tostring(pcall(function() end))", "local w = weak_map() --: is(w, Map(List(Number), Number))\nw[ns] = n",
	"local go_on = create_step_function(function(pause) pause() n = 1 end) if go_on() then n = 2 end",
	"local a = s:byte() if a then n = a end", "local a = s:byte(1) if a then n = a end", "local a = s:byte(nil) if a then n = a end",
	"local a, b = s:byte(1, 2) if a and b then n = a + b end", "local a, b = s:byte(nil, nil) if a and b then n = a + b end",
	"local l = { s:byte(1, -1) } --: is(l, List(Number))", "s = string.char()", "s = string.char(1, 2, 3)", "s = string.char(s:byte(1, -1))",
	"local a, b = s:find(s) if a and b then n = a + b end", "local a = s:find(s, 1) if a then n = a end", "local a = s:find(s, 1, true) if a then n = a end",
	"local a = s:find(s, nil, nil) if a then n = a end", "s = tostring(s:find(s))", 'local _, _, c = s:find("(a)") if c then s = c end',
	'local _, _, c = s:find(s) if type(c) == "string" then s = c end', 's = ("%s %d %5.1f %q %x %%"):format(nil, 1, n, s, n)', "s = string.format(\"%s\", ns)",
	'for a, b in s:gmatch("(a)(b)") do s = a .. b end', 'for a in s:gmatch("a") do s = a end', 'for at in s:gmatch("()a") do n = at end',
	's = s:gmatch(s)() == nil ? "a" : "b"', "local r, k = s:gsub(s, s) s = r n = k", "s = (s:gsub(s, n))", "s = (s:gsub(s, { a = s }))",
	's = (s:gsub("a", m, 1))', 's = (s:gsub("a", |c| -> c:upper()))', 's = (s:gsub("()", |c| -> c + 1))', 's = (s:gsub("a", function() end, nil))',
	's = (s:gsub("(a)(b)", |a, b| -> b .. a))', "n = s:len()", 'local a, b = s:match("(a)(b)") if a and b then s = a .. b end', "local a = s:match(\"a\", 2) if a then s = a end",
	's = tostring(s:match("a", nil))', "s = s:rep(2)", "s = s:rep(2, s)", "s = s:rep(2, nil)", "s = s:sub(1)", "s = s:sub(1, 2)", "s = s:sub(1, nil)",
	"s = s:lower() .. s:reverse() .. s:upper()", "s = table.concat(ns)", "s = table.concat(ss, s)", "s = table.concat(ss, nil)",
	"s = table.concat(ns, s, 1)", "s = table.concat(ns, s, 1, 2)", "s = table.concat(ss, nil, nil, math.min(#ss, 1))",
	"local mixed = {} --: is(mixed, List(OneOf(String, Number)))\ns = table.concat(mixed)", "table.insert(ns, n)", "table.insert(ns, 1, n)",
	"local function one() return s end local x = (\"%s\"):format(one()) .. string.format(\"%d%s\", 1, one()) .. s:rep(n, one())",
	"table.insert(ns, m[s])", "table.insert(ns, 1, m[s])", "ns = table.move(ns, 1, 2, 3)", "ns = table.move(ns, 1, 2, 3, {})", "ns = table.move(ns, 1, 2, 3, nil)", "local x = table.remove(ns) if x then n = x end",
	"local x = table.remove(ss, 1) if x then s = x end", "local x = table.remove(ns, nil) if x then n = x end", "table.sort(ns)", "table.sort(ss)",
	"table.sort(ss, |a, b| -> a:len() < b:len())", "table.sort(ns, |a, b| -> a > b)", "table.sort(ns, |a, b| -> nil)", "n = math.huge + math.pi", "local f, state, at = ipairs(ss) n = at", "local f, state, at = pairs(m) if at then s = at end",
	"local a, b = math.frexp(n) n = a + b", "local a, b = math.modf(n) n = a + b", "n = math.log(n) + math.log(n, 2)", "s = bit.tohex(n) .. bit.tohex(n, 4)",
	"n = math.max(n) + math.max(n, n, n) + math.min(n) + math.min(n, n)", "n = bit.band(n) + bit.bor(n, n) + bit.bxor(n, n, n)",
}
-- Uses that aren't, or whose results aren't certain.
local WRONG = {
	"ss = table.move(ns, 1, 1, 1, ss)", 
	"s = assert(s, n) + 1", "assert()", "error(s, s)", "local x = tostring()", "n = tostring(n)", "local x = type()", "n = type(n)", "n = tonumber(s)", "local x = tonumber()",
	"local x = tonumber(ns, 16)", "local x = tonumber(s, s)", "s = tonumber(s) ?? s", "local x = next(n)", "local x = next(m, n)", "s = next(m)",
	"local k, v = next(m) n = v", "local x = pairs(n)", "local x = ipairs(m)", "for k, v in pairs(m) do n = k end", "for k, v in pairs(m) do s = v end",
	"for i, x in ipairs(ss) do s = i end", "for i, x in ipairs(ss) do n = x end", "local f, state, at = pairs(m) n = at", "local f, state, at = ipairs(ss) s = at",
	"local f, state = pairs(m) local k = f(state, nil) s = k",
	"local f, state = pairs(m) local k = f(m, nil)", "local f, state = pairs(m) local k, v = f(state, nil) n = v",
	"local f, state = ipairs(ss) local k = f(state, nil) n = k", "local f, state = ipairs(ss) local k, v = f(state, nil) s = v",
	"local f, state = pairs(m) local k = f(state, ns)", "local f, state = ipairs(ss) local k = f(state, s)",
	"local f, state = ipairs(ss) s = tostring(f(state, 0))", "n = unpack(ns)", "local x = unpack(m)", "local x = unpack(ns, s)", "local x = unpack(ns, 1, s)",
	"local a, b = unpack(ns) n = b", "n = pcall(|| -> n)", "local worked, why = pcall(|| -> n) s = why", "local worked, x = pcall(|| -> n) n = x", "pcall(n)",
	"pcall(|| -> error(ns, 2))", "pcall(|| -> error(nil))", "pcall(|| -> error())", "assert(n, ns)", "assert(n, nil)", "local a, b = assert(n, s) n = b",
	"n = s:byte()", "n = s:byte(1)", "n = s:byte(1, 1)", "local a = s:byte(s)", "local a = s:byte(1, s)", "local a = s:byte(1, 1) if a then s = a end",
	"local a = s:byte(1) if a then s = a end", "local a = s:byte() if a then s = a end", "s = tostring(s:byte())", "s = tostring(s:byte(1))",
	"s = tostring(s:byte(1, 1))", "s = string.char(s)", "s = string.char(1, 2, s)", "n = string.char(1)", "local a = s:find(n)", "local a = s:find(s, s)", "local a = s:find(s, 1, n)",
	"n = s:find(s)", "local a, b = s:find(s) n = b", 'local a, b, c = s:find("(a)") s = c', "local a, b, c = s:find(s) if c then s = c end",
	"local a, b, c = s:find(s) if c then n = c end", "s = string.format(s)", "s = string.format(s, n)", 's = ("%d"):format(s)', 's = ("%d"):format()', 's = ("%s"):format()',
	'n = ("%d"):format(n)', "for a in s:gmatch(n) do end", 'for a, b in s:gmatch("(a)(b)") do n = a end', "for a in s:gmatch(s) do s = a end",
	"for a in s:gmatch(s) do n = a end", "s = s:gsub(n, s)", "s = s:gsub(s, { a = true })", "s = s:gsub(s, s, s)", "s = s:gsub(s)", "s = s:gsub(s, { a = true })",
	's = s:gsub("a", |c| -> true)', 's = s:gsub("()", |c| -> c:upper())', "local r, k = s:gsub(s, s) s = k", "n = s:gsub(s, s)", "s = s:len()", "local a = s:match(n)",
	"local a = s:match(s, s)", 's = s:match("a")', 'local a = s:match("a") if a then n = a end', "local a = s:match(s) if a then s = a end", "local a = s:match(s) if a then n = a end",
	"s = s:rep(s)", "s = s:rep()", "s = s:rep(1, n)", "n = s:rep(1)", "s = s:sub()", "s = s:sub(s)", "s = s:sub(1, s)", "n = s:sub(1)", "n = s:upper()", "s = string.upper(n)",
	"s = table.concat(n)", "s = table.concat({ ns })", "s = table.concat({ true })", "s = table.concat(ns, n)", "s = table.concat(ns, s, s)", "s = table.concat(ns, s, 1, s)", "s = table.concat(ns, s, 1, 2, 3)", "s = table.concat(ns, s, 1, 2, math.min(n))", "n = table.concat(ns)", "s = table.concat(m)",
	"table.insert(ns)", "table.insert(ns, s)", "table.insert(ns, 1, s)", "table.insert(ns, s, n)", "table.insert(m, n)",
	"table.insert(n, n)", "table.insert(ns, 1, n, n)", "local x = table.insert(ns, n) + 1", "local x = table.move(ns, 1, 2, 3, ss)", "local x = table.move(ns, 1, 2)", "local x = table.move(ns, 1, 2, s)",
	"local x = table.move(ns, 1, s, 1)", "local x = table.move(ns, s, 1, 1)", "ss = table.move(ns, 1, 2, 3)", "n = table.remove(ns)", "n = table.remove(ns, 1)", "local x = table.remove(m)",
	"local x = table.remove(ns, s)", "local x = table.remove(ns) if x then s = x end", "s = tostring(table.remove(ns))", "table.sort({ ns })", "table.sort({ 1, s })", "table.sort(m)",
	"table.sort(ns, |a, b| -> a:len() < 1)", "table.sort(ns, n)", "local x = table.sort(ns) + 1", "s = math.huge", "s = math.pi",
	"local a = math.frexp(s)", "local a, b = math.frexp(n) s = b", "local a = math.frexp(n) s = a", "local a = math.modf(s)", "local a, b = math.modf(n) s = b", "local a = math.modf(n) s = a",
	"n = math.log(s)", "n = math.log(n, s)", "s = math.log(n)", "s = math.log(n, n)", "s = bit.tohex(s)", "s = bit.tohex(n, s)", "n = bit.tohex(n)", "n = bit.tohex(n, 1)", "n = math.max()",
	"n = math.max(s)", "n = math.max(n, s)", "s = math.max(n)", "n = bit.band(s)", "n = bit.band()", "local w = weak_map() --: is(w, Map(String, Number))\ns = w[s]",
	"create_step_function(function(pause) n = pause() end)", "create_step_function(function(pause) pause.x = 1 end)", "s = create_step_function(function() end)()", "create_step_function(n)",
	"local x = setmetatable(n, {})",
}
for _, one in ipairs(simple) do
	local arguments = table.concat(one.takes, ", ")
	RIGHT[#RIGHT + 1] = one.gives .. " = " .. one.path .. "(" .. arguments .. ")"
	WRONG[#WRONG + 1] = (one.gives == "n" and "s" or "n") .. " = " .. one.path .. "(" .. arguments .. ")"
	WRONG[#WRONG + 1] = "local x = " .. one.path .. "(" .. arguments:gsub("%a", { n = "s", s = "n" }) .. ")"
	-- `string.char` takes any number of them.
	WRONG[#WRONG + 1] = one.path ~= "string.char" and "local x = " .. one.path .. "()" or nil
end
for name in pairs(library.instead) do
	WRONG[#WRONG + 1] = "local x = " .. name
end

local failures = 0
local SURROUNDING = [[
local function f(n, s, ns, ss, m) --: is(n, Number); is(s, String); is(ns, List(Number)); is(ss, List(String)); is(m, Map(String, Number))
]]
-- What LuaJIT has and lua_library.lua doesn't: random numbers depend on when they are asked for, and the others are old.
local ABSENT = { ["math.random"] = true, ["math.randomseed"] = true, ["string.dump"] = true, ["table.foreach"] = true,
	["table.foreachi"] = true, ["table.getn"] = true, ["table.maxn"] = true }
local has = {}
for _, one in ipairs(declared) do
	has[one.path] = true
end
for _, of in ipairs({ "bit", "math", "string", "table" }) do
	for name in pairs(require("annotated_lua.luajit").globals[of]) do
		if (has[of .. "." .. name] or false) == (ABSENT[of .. "." .. name] or false) then
			outside.print("FAIL lua_library.lua and " .. of .. "." .. name)
			failures = failures + 1
		end
	end
end

-- Whether each function takes what LuaJIT looks at. A place whose argument only some values fit is a parameter; one that
-- can be left out or nil is optional.
local FITS = { Number = 1, String = "a", Written = "a", Function = function() end }
-- Here nil has to be a mistake: a value that isn't there, and an order for which the items need no type,
-- and a metatable, which nothing but a class can be.
local REFUSED = { ["table.insert 3"] = true, ["table.sort 2"] = true, ["pcall 1"] = true, ["setmetatable 2"] = true, ["assert 2"] = true }
local PROBES = { false, 1, "a", {}, true, function() end }
local forms, inside = {}, outside.globals()
for _, one in ipairs(functions) do
	local form = forms[one.path]
	if not form or #one.params > #form.params then
		one.least = form and form.least
		forms[one.path], form = one, one
	end
	for index = #one.params, 0, -1 do
		local param = one.params[index]
		if not param or not (param.is_optional or param.is_rest or param.from == "Top") then
			form.least = math.min(form.least or index, index)
			break
		end
	end
end
for path, form in pairs(forms) do
	local library_name, name = path:match("^(%w+)%.(%w+)$")
	local library_table = library_name == "bit" and inside.require("bit") or inside[library_name]
	local func, params = library_name and library_table[name] or inside[path], form.params
	-- given: the values by place, or nil for those that fit
	local function runs(length, at, value)
		local args = {}
		for index = 1, length do
			args[index] = params[index] and (FITS[params[index].from] or { 1 })
		end
		if at then
			args[at] = value
		end
		return (pcall(function()
			func(unpack(args, 1, length))
		end))
	end
	local last = params[#params]
	for at = #params + 1, last and last.is_rest and 0 or #params + 3 do
		local ran, failed = false, false
		for _, value in ipairs(PROBES) do
			local is_run = runs(at, at, value or nil)
			ran, failed = ran or is_run, failed or not is_run
		end
		if ran and failed then
			outside.print("FAIL lua_library.lua: " .. path .. " takes an argument #" .. at)
			failures = failures + 1
		end
	end
	for at = 1, #params do
		local is_needed = not (params[at].is_optional or params[at].is_rest or params[at].from == "Top")
		if (is_needed and runs(#params, at, nil) or at <= form.least and runs(at - 1)) and not REFUSED[path .. " " .. at] then
			outside.print("FAIL lua_library.lua: " .. path .. " doesn't need argument #" .. at)
			failures = failures + 1
		end
	end
end

for index, list in ipairs({ RIGHT, WRONG }) do
	for _, line in ipairs(list) do
		local outcome = run({ main = SURROUNDING .. line .. '\nend\nf(1, "ab", { 1, 2 }, { "a", "b" }, { ab = 1 })' })
		if outcome.broken or index == 1 and (#outcome.errors > 0 or outcome.failed) or index == 2 and #outcome.errors == 0 then
			failures = failures + 1
			outside.print("FAIL " .. (index == 1 and "right: " or "wrong: ") .. line .. "\n  "
				.. (outcome.broken or #outcome.errors > 0 and outcome.text or outcome.failed or "accepted"))
		end
	end
end

local random = outside.random(seed)
local function pick(list)
	return list[random(#list)]
end
local ALL = { NUMBERS, STRINGS, TABLES, FUNCTIONS, OTHERS }

local function argument(param)
	if random() < 0.12 or not param then
		return pick(pick(ALL))
	elseif param.is_optional and random() < 0.3 then
		return "nil"
	end
	return pick(FROM[param.from] or pick(ALL))
end

local function call(func)
	local args = {}
	for _, param in ipairs(func.params) do
		if (param.is_optional or param.is_rest) and random() < 0.4 then
			break
		end
		for _ = 1, param.is_rest and random(0, 3) or 1 do
			args[#args + 1] = argument(param)
		end
	end
	if random() < 0.07 then
		args[#args + 1] = argument()
	elseif random() < 0.05 then
		args[#args] = nil
	end
	local name = func.path:match("^string%.(%w+)$")
	-- As a method, `rep` isn't the one that the runner stops before it makes gigabytes.
	if name and name ~= "rep" and args[1] and random() < 0.3 then
		return "(" .. table.remove(args, 1) .. "):" .. name .. "(" .. table.concat(args, ", ") .. ")"
	end
	return func.path .. "(" .. table.concat(args, ", ") .. ")"
end

-- What of these lines the checker accepts.
local function accepted(lines)
	while #lines > 0 do
		local result = run({ main = START .. table.concat(lines, "\n") }, true)
		if result.broken then
			return lines
		elseif #result.errors == 0 then
			break
		end
		local wrong, left, at = {}, {}, HEAD
		for line in ("\n" .. result.text):gmatch("\nmain%.lua:(%d+):") do
			wrong[tonumber(line)] = true
		end
		for _, line in ipairs(lines) do
			local _, breaks = line:gsub("\n", "")
			left[#left + 1] = not (wrong[at + 1] or wrong[at + 1 + breaks]) and line or nil
			at = at + 1 + breaks
		end
		assert(#left < #lines, result.text)
		lines = left
	end
	return lines
end

local tried, allowed = 0, 0
local function fail(line, outcome)
	failures = failures + 1
	outside.print("FAIL " .. line .. "\n  " .. (outcome.broken or outcome.crash))
end

for from = 1, count, BATCH do
	local lines, calls = {}, {}
	for index = 1, math.min(BATCH, count - from + 1) do
		calls[index] = call(functions[(seed + from + index) % #functions + 1])
		lines[index] = "pcall(function() local _ = " .. calls[index] .. " end)"
		calls[lines[index]] = calls[index]
	end
	tried = tried + #lines
	for _, line in ipairs((accepted(lines))) do
		allowed = allowed + 1
		local asked = {}
		for index, question in ipairs(QUESTIONS) do
			local code, type = question:match("^(.-) %-%-: (.*)$")
			code = (code or question):gsub("%%s", function() return calls[line] end)
			asked[index] = "pcall(function() " .. code .. (type and " --: " .. type .. "\n" or "") .. " end)"
		end
		asked = accepted(asked)
		local outcome = run({ main = START .. table.concat(asked, "\n") })
		if outcome.broken or outcome.crash then
			for _, one in ipairs(asked) do
				local alone = run({ main = START .. one })
				if #alone.errors == 0 and (alone.broken or alone.crash) then
					fail(one:match("^pcall%(function%(%) (.*) end%)$"), alone)
					break
				end
			end
		end
	end
end
outside.print(("%d calls of the library, %d allowed, %d failures"):format(tried + #RIGHT + #WRONG, allowed + #RIGHT, failures))
return failures == 0
