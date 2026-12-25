-- Every kind of value that JavaScript has more than one form for, by every way that it can take, to every use of it: short
-- pieces of Lua, for forms_test.lua. docs/javascript.md, section 3, says what decides each form.
--
-- forms() -> { here, other?, is_good? }[]: here: the body of a function that has call(text); other: what stands in another file that
-- it requires, as `two`. Names of that file end with "_", for which the test puts a number.
-- is_good: the compiler has to take it; what comes from the lists can be refused.
local pieces = {}

local function fill(text, values)
	return (text:gsub("%$(%w+)", values))
end
-- ways and uses: texts. What stands behind " @@ " in a way goes into the other file.
local function add(head, ways, uses, values)
	for _, way in ipairs(ways) do
		for _, use in ipairs(uses) do
			local here, other = way:match("^(.-) @@ (.*)$")
			-- Used at its end, or where it says.
			local at_end = way:find("$use", 1, true) and "" or " " .. use
			values.use = use
			pieces[#pieces + 1] = { here = head .. fill(here or way, values) .. at_end, other = other and fill(other, values) }
		end
	end
end

-- What a table is ------------------------------------------------------------------------------------------------------------

-- a and b are two values of the kind, T is how an annotation writes it.
local MADE = {
	"local x = $a", "local x = $b if on then x = $a end", "local x = $a if on then x = $b end", "local x = on and $a or $b", "local x = not on and $a or $b",
	"local function f(q) if q then return $a end return $b end local x = f(not on)", "local function f() return $b end local x = f()",
	"local function f(q) if q then return \"s\", $a end return \"t\", $b end local s, x = f(not on)",
	"local function f(p) return p end local x = f($b) f($a)", "local o = { v = $a } o.v = $b local x = o.v",
	"local function f(q) if q then return { v = $a } end return { v = $b } end local x = f(not on).v", "local all = { $a, $b } local x = all[2]",
	"local all = {} all[k] = $b local x = all[k]", "local function f(g) return g(not on) end local x = f(function(q) if q then return $a end return $b end)",
	"local x = attempt(function() if not on then return $a end return $b end)", "local x = $a local function f() x = $b end f()",
	"local x = $b --: is(x, $T)\n",
	"local function f(q) if q then return $a end return $b end\n--: is_function(f, { Boolean }, { $T })\nlocal x = f(not on)",
	"local function f(p) --: is(p, $T)\nreturn p end local x = f($b)",
	"local x = two.f_(false) @@ function M.f_(q) if q then return $a end return $b end", "local x = two.f_() @@ function M.f_() return $b end",
	"local x = two.f_(false) @@ function M.f_(q) if q then return $a end return $b end\n--: is_function(M.f_, { Boolean }, { $T })\n",
	"local x = two.v_ @@ M.v_ = $b", "local x = two.o_.v @@ M.o_ = { v = $b }", "local x = two.f_($b) two.f_($a) @@ function M.f_(p) return p end",
	"two.set_() local x = two.get_() @@ local h_ = $a function M.set_() h_ = $b end function M.get_() return h_ end",
	"local x = two.new_():get() @@ local C_ = {} C_.__index = C_ function M.new_() return setmetatable({ v = $b }, C_) end function C_:get() return self.v end",
}
local LENGTH, EACH = "call(tostring(#x))", "local n = 0 for _ in pairs(x) do n = n + 1 end call(tostring(n))"
local NEXT, IN_ORDER = 'call(next(x) == nil and "none" or "some")', 'for i, v in ipairs(x) do call("i") end'
local FILLED, KEY = 'if next(x) then call("some") end', 'call(x[k] == nil and "nil" or x[k] == true and "true" or "it")'
local HEAD = 'local k, on = "k", #{ 1 } == 1 '
for _, kind in ipairs({
	{ "{ 1, 2 }", "{}", "List(Number)", LENGTH, IN_ORDER, EACH, NEXT, FILLED, "x[#x + 1] = 9 call(tostring(#x))", "table.sort(x) call(tostring(#x))" },
	{ "{ 1, 2 }", "{ 3 }", "List(Number)", LENGTH, IN_ORDER, EACH, NEXT },
	{ "{ [k] = 1 }", "{}", "Map(String, Number)", EACH, NEXT, FILLED, KEY, 'x[k] = nil call(next(x) == nil and "none" or "some")' },
	{ "{ [k] = 1 }", '{ [k .. "b"] = 2 }', "Map(String, Number)", EACH, NEXT, KEY },
	{ "{ [k] = true }", "{}", "Set(String)", EACH, NEXT, KEY, 'if x[k] then call("in") end x[k] = true call(x[k] and "in" or "out")' },
	{ "{ [k] = true }", "{ [k] = false }", "Map(String, Boolean)", EACH, NEXT, KEY },
	{ "{ a = 1 }", "{ a = 2 }", "{ a = Number }", EACH, "call(x.a == 2 and \"2\" or \"1\")", "x.a = 5 call(x.a == 5 and \"5\" or \"other\")" },
	{ '"7"', "8", "OneOf(String, Number)", 'call(x == "7" and "text" or x == 8 and "number" or "other")', "call(tostring(x))", 'call("v" .. x)' },
	{ "{ { 1 } }", "{ {} }", "List(List(Number))", LENGTH, "local y = x[1] if y then call(tostring(#y)) end" },
}) do
	add(HEAD, MADE, { unpack(kind, 4) }, { a = kind[1], b = kind[2], T = kind[3] })
end

-- Where two forms are allowed.
for _, pair in ipairs({ { "Map(String, Number)", "{ [k] = 1 }", "{ a = Number }", "{ a = 1 }" }, { "List(String)", '{ "a" }', "{ a = Number }", "{ a = 1 }" },
	{ "List(String)", "{}", "{ a = Optional(Number) }", "{ a = 1 }" }, { "List(String)", "{}", "Set(String)", "{ [k] = true }" } }) do
	local either = "--: E_ = OneOf(" .. pair[1] .. ", " .. pair[3] .. ")\n"
	for _, value in ipairs({ pair[2], pair[4] }) do
		add(HEAD, { either .. "local x = " .. value .. " --: is(x, E_)\n", either .. "local function f(x) --: is(x, E_)\n$use end f(" .. value .. ")",
			either .. "local o = { v = " .. value .. " } --: is(o, { v = E_ })\n local x = o.v" },
			{ 'if x.a then call("a") else call("none") end', EACH, NEXT, KEY, LENGTH }, {})
	end
end

-- What is in something -------------------------------------------------------------------------------------------------------

-- v is there first, and w is put there.
local PUT = {
	"local l = { $v } table.insert(l, $w) local x = l[2]", "local l = { $v } table.insert(l, 1, $w) local x = l[1]", "local l = { $v } l[#l + 1] = $w local x = l[2]",
	"local l = { $v, $v } l[i] = $w local x = l[2]", "local l = { $v } local o = { l = l } table.insert(o.l, $w) local x = l[2]",
	"local l = { $v } local function put(p) p[1] = $w end put(l) local x = l[1]", "local l = { $v } local function put(q) l[1] = q end put($w) local x = l[1]",
	"local l = { $v } local function get() return l end get()[1] = $w local x = l[1]", "local m = {} m[k] = $v m[k] = $w local x = m[k]",
	"local o = { a = $v } local function put(p) p.a = $w end put(o) local x = o.a", "local function new(q) return { a = q } end local o, y = new($v), new($w) local x = y.a",
	"local u = $v local function put(q) u = q end put($w) local x = u", "local function f(q) return q end f($v) local x = f($w)", "local a, b = $v, $w a, b = b, a local x = a",
	"local x for _, y in ipairs({ $v, $w }) do x = y end", "local x = $v for _, y in pairs({ [k] = $w }) do x = y end", "local all = { { $v }, { $w } } local x = all[2][1]",
	"local l = { $v, $w } local x = table.remove(l)", "local function f() return $v, $w end local _, x = f()",
	"table.insert(two.l_, $w) local x = two.l_[2] @@ M.l_ = { $v }", "two.o_.a = $w local x = two.o_.a @@ M.o_ = { a = $v }",
	"two.l_[1] = $w two.get_(call) @@ M.l_ = { $v } function M.get_(call) --: is(call, Function({ String }, {}))\nlocal x = M.l_[1] $use end",
	"two.all_()[1] = $w two.get_(call) @@ local h_ = { $v } function M.all_() return h_ end function M.get_(call) --: is(call, Function({ String }, {}))\nlocal x = h_[1] $use end",
	"local l = { $v } two.put_(l) local x = l[1] @@ function M.put_(p) table.insert(p, 1, $w) end",
	"two.set_($w) local x = two.get_() @@ local h_ = $v function M.set_(q) h_ = q end function M.get_() return h_ end",
	"local a = two.new_() a:put() local x = a.v @@ local C_ = {} C_.__index = C_ function M.new_() return setmetatable({ v = $v }, C_) end function C_:put() self.v = $w end",
	"local a, b = two.new_($v), two.new_($w) local x = b.v @@ local C_ = {} C_.__index = C_ function M.new_(q) return setmetatable({ v = q }, C_) end",
}
for _, pair in ipairs({ { "true", "false" }, { '"a"', "false" }, { "1", '"b"' }, { '"a"', "1e15" }, { "true", "nil" }, { "{ 1 }", "false" } }) do
	add('local k, i, on = "k", 2, true ', PUT, { 'local y = x or "z" call(y == "z" and "z" or "it")', 'if x then call("yes") else call("no") end',
		'call(x == nil and "nil" or not x and "not" or "it")', 'local y = x and "s" call(y == "s" and "s" or y == nil and "nil" or "false")',
		'if x then call(x .. "!") end' }, { v = pair[1], w = pair[2] })
end

-- How many values a function gives ---------------------------------------------------------------------------------------------

local HELD = { "local x = $f", "local o = { x = $f } local x = o.x", "local o = { $f } local x = o[1]", "local x = on and $f or g2", "local x = not on and g2 or $f",
	"local x = g1 local function set(v) x = v end set($f)", "local function make() return $f end local x = make()", "local x = g1 if on then x = $f end",
	"local x = $f\n--: is_function(x, {}, { Optional(String) })\n", "local x = $f\n--: is_function(x, {}, { Optional(String), Optional(String) })\n",
	"local function through(v) --: is(v, Function({}, { Optional(String), Optional(String) }))\nreturn v end local x = through($f)",
	"local function through(v) --: is(v, Function({}, { Optional(String) }))\nreturn v end local x = through($f)", "local x = two.x_ @@ M.x_ = $f",
	"local x = two.x_() @@ function M.x_() return $f end" }
local BOTH = ' call(a == nil and "nil" or "it") call(b == nil and "nil" or "it")'
local USED = { "local a = x() local b = nil" .. BOTH, "local a, b = x()" .. BOTH, "local a, b = (x())" .. BOTH, "local l = { x() } call(tostring(#l))",
	"local function h(a, b)" .. BOTH .. " end h(x())", 'local function h(a, b)' .. BOTH .. ' end h(x(), "k")', "local function r() return x() end local a, b = r()" .. BOTH,
	'if x() then call("yes") else call("no") end', 'local a = x() or "none" call(a == "none" and "none" or "it")', "local o = {} o.a, o.b = x() local a, b = o.a, o.b" .. BOTH,
	"local a, b = x(), \"m\"" .. BOTH, "local function h(f) local a, b = f()" .. BOTH .. " end h(x)", 'x() call("done")' }
for _, func in ipairs({ "function() end", 'function() return "a" end', 'function() return "a", "b" end', 'function() if on then return "a" end return "a", "b" end',
	'function() if on then return end return "a" end', 'function() return nil, "b" end' }) do
	add('local on = #{ 1 } == 1 local function g2() return "p", "q" end local function g1() return "p" end ', HELD, USED, { f = func })
end

-- Whether a function has its object as `this` ------------------------------------------------------------------------------------

local CLASS = " @@ local C_ = {} C_.__index = C_ function M.new_() return setmetatable({ n = \"o\" }, C_) end "
add("", { "local o = {} o.f = function(a, b) return b or \"none\" end", "local function g(a, b) return b or \"none\" end local o = { f = g }",
	"local o = two.new_()" .. CLASS .. 'function C_:f(b) return b or "none" end', "local o = two.C_" .. CLASS .. 'function C_.f(a, b) return b or a end M.C_ = C_',
	"local o = two.new_()" .. CLASS .. 'function C_.f(a, b) return b or "none" end', "local o = two.new_()" .. CLASS .. 'function C_:f(b) return (b or "none") .. (self.n == "o" and "o" or "?") end',
}, { 'call(o:f("x"))', 'call(o.f("x"))', 'call(o.f(o, "x"))', 'local g = o.f call(g("x"))', "call(o:f())" }, {})

-- What has to compile, too ------------------------------------------------------------------------------------------------------

-- One of each that planted mistakes went through.
for _, one in ipairs({
	{ [=[
--: T_ = OneOf({ is = "a" }, { is = "b", n = Number })
local function f(x) --: is(x, T_)
if x.is == "a" then return 1 elseif x.is == "b" then return x.n end end call(f({ is = "a" }) == 1 and "1" or "?") call(f({ is = "b", n = 2 }) == 2 and "2" or "?")]=] },
	{ [=[
--: T_ = OneOf(String, Number)
local function f(x) --: is(x, T_)
if type(x) == "string" then return "s" elseif type(x) == "number" then return "n" end end call(f("a") or "none") call(f(1) or "none")]=] },
	{ [=[
--: T_ = OneOf(String, Number, Boolean)
local function f(x) --: is(x, T_)
if type(x) == "string" then call("s") elseif type(x) == "number" then call("n") end end f("a") f(1) f(false)]=] },
	{ [=[
--: T_ = OneOf(String, Boolean)
local function f(x) --: is(x, T_)
if type(x) == "string" then return "s" elseif type(x) == "boolean" then return "b" end end call(f("a") or "none") call(f(true) or "none") call(f(false) or "none")]=] },
	{ [=[
--: T_ = OneOf(String, Number)
local function f(x) --: is(x, Optional(T_))
if type(x) == "string" then call("s") elseif type(x) == "number" then call("n") end end f("a") f(1) f(nil)]=] },
	{ [=[
--: T_ = OneOf(String, Boolean)
local function f(x) --: is(x, T_)
if type(x) == "string" then call("s") elseif x == true then call("t") end end f("a") f(true) f(false)]=] },
	{ [=[
local function f(x) --: is(x, Optional(String))
if x == nil then call("nil") elseif type(x) == "string" then call("s") end end f("a") f(nil)]=] },
	{ [=[
call(("a+c"):find("a%+c") ~= nil and "yes" or "no") call(("b"):find("a%+c") and "yes" or "no")]=] },
	{ [=[
local n = 0 local function f() n = n + 1 return n end local a = f(), f() call(a == 1 and "1" or "?") call(n == 2 and "2" or "?")]=] },
	{ [=[
local s = { a = true } --: is(s, Set(String))
local function add(k) --: is(k, String)
s[k] = s[k] or true end add("a") add("b") local n = 0 for _ in pairs(s) do n = n + 1 end call(tostring(n))]=] },
	{ [=[
local function f(v) --: is(v, Boolean)
if v == true then call("true") elseif v == false then call("false") end end f(true) f(false)]=] },
	{ [=[
local function f(v) --: is(v, Optional(Boolean))
call(v == nil and "nil" or v == true and "true" or "false") end f(true) f(false) f(nil)]=] },
	{ [=[
local function down(n) --: is(n, Number)
if n > 3 then call("big") return down(n - 1) end call("small") end down(5)]=] },
	{ [=[
local function down(n, by) --: is(n, Number)
--: is(by, Number)
if n > 3 then return down(n - by, n) end return n * 100 + by end call(down(9, 2) == -193 and "right" or "wrong") call(down(9, 6) == 309 and "right" or "wrong")]=] },
	{ [=[
local function down(n, l) --: is(n, Number)
--: is(l, List(Number))
if n > 0 then l[#l + 1] = n return down(n - 1, l) end return #l end local l = {} --: is(l, List(Number))
down(3, l) for _, n in ipairs(l) do call(n == 2 and "two" or "other") end]=] },
	{ [=[
local function f() return 1, 2, 3 end local _, b = f() call(("%d"):format(b)) local _, _, c = f() call(("%d"):format(c))]=] },
	{ [=[
local function f() return 1, 2 end local a, b, c = f(), 5 call(("%d%d"):format(a, b)) call(c == nil and "nil" or "it")]=] },
	{ [=[
local a, b = 1, 2 a, b = b, a call(("%d%d"):format(a, b))]=] },
	{ [=[
local l = { 3, 1, 2 } table.sort(l, function(a, b) return a > b end) for _, n in ipairs(l) do call(("%d"):format(n)) end]=] },
	{ [=[
local o = { n = 1 } o.n = o.n + 1 o.n = o.n * 3 o.n = 10 - o.n call(tostring(o.n == 4))]=] },
	{ [=[
local o = { s = "a" } o.s = o.s .. "b" o.s = "c" .. o.s call(o.s)]=] },
	{ [=[
local l = { 1, 2, 3, 4, 5 } for i = #l, 1, -1 do if i % 2 == 0 then table.remove(l, i) end end call(tostring(#l)) for i = 1, #l do local n = l[i] if n then call(tostring(n == i * 2 - 1)) end end]=] },
	{ [=[
local text = "" for i = 3, 1, -1 do text = text .. ("%d"):format(i) end for i = 1, 6, 2 do text = text .. ("%d"):format(i) end call(text)]=] },
	{ [=[
local text = "" for i = 1, 3 do local i = i * 2 text = text .. ("%d"):format(i) end call(text)]=] },
	{ [=[
local x, y = 1, 2 call(tostring(x < y)) call(tostring(not (x < y))) call(tostring(x - (y - 3) == 2)) call(tostring((x + y) * 2 == 6)) call(tostring(-(x - y) == 1)) call(tostring(2 ^ 3 ^ 2 == 512)) call(tostring(-2 ^ 2 == -4))]=] },
	{ [=[
local n = 7 call(tostring(n - 1 - 1 == 5)) call(tostring(n - (1 - 1) == 7)) call(tostring(n / 7 * 2 == 2)) call(tostring(n / (7 * 1) == 1)) call(tostring(n - 1 + 1 == 7)) call(tostring(n - (1 + 1) == 5))]=] },
	{ [=[
for word, n in ("a1 b2"):gmatch("(%a)(%d)") do call(word .. "-" .. n) end for word in ("x y"):gmatch("%a") do call(word) end]=] },
	{ [=[
local a, b = ("k=v"):match("^(%w+)=(%w+)$") call((a or "?") .. (b or "?")) call(("a-b"):gsub("%-", "+") .. "") call((("a b c"):gsub(" ", "_")))]=] },
	{ [=[
call(("%03d"):format(7)) call(("%d%%"):format(5)) call(("%s-%s"):format("a", "b"))]=] },
	{ [=[
local n = 0 local function next_one() n = n + 1 return n end local l = { next_one(), next_one() } call(tostring(l[1] == 1 and l[2] == 2)) l[#l + 1] = next_one() call(tostring(#l))]=] },
	{ [=[
local n = 0 while true do n = n + 1 if n > 4 then break end end call(tostring(n)) repeat local m = n n = n - 1 until m < 3 call(tostring(n))]=] },
	{ [=[
local ok = attempt(function() error("why", 0) return true end) call(ok and "good" or "bad") local _, why = attempt(function() error("why", 0) return true end) call(why or "none")]=] },
	{ [=[
local m = {} for _, k in ipairs({ "a", "b", "a" }) do m[k] = (m[k] or 0) + 1 end call(tostring(m.a == 2)) call(tostring(m["b"] == 1))]=] },
	{ [=[
local m = { a = 1 } --: is(m, Map(String, Number))
local gone = nil for k, v in pairs(m) do gone = k m[k] = nil end call(gone or "none") call(next(m) == nil and "empty" or "not")]=] },
	{ [=[
local last = 0 local function each(l, f) --: is(l, List(Number))
--: is(f, Function({ Number }, { Boolean }))
for _, x in ipairs(l) do if f(x) then return x end end return nil end call(each({ 1, 2, 3 }, function(x) last = x return x == 2 end) == 2 and "two" or "?") call(("%d"):format(last))]=] },
	{ [=[
local x = nil --: is(x, Optional(String))
local function set() x = "set" end if not x then set() end call(x or "none")]=] },
	{ [=[
local a, b, c = nil, false, "c" call(a == b and "same" or "other") call(tostring(a or b or c)) call(tostring(not a and not b and c ~= nil))]=] },
	{ [=[
assert(1 == 1, "no") local v = assert(("a"):match("a"), "none") call(v)]=] },
	{ [=[
local o = { a = { b = { c = "deep" } } } local p = o.a.b p.c = p.c .. "er" call(o.a.b.c) local q = o.a q.b = { c = "new" } call(p.c) call(o.a.b.c)]=] },
	{ [=[
local l = { "a", "b" } --: is(l, List(String))
for i, x in ipairs(l) do if i < 3 then l[#l + 1] = x .. x end end call(table.concat(l, ","))]=] },
	{ [=[
local x = math.floor(7 / 2) call(("%d"):format(x)) call(("%d"):format(math.max(1, 5, 3) - math.min(4, 2))) call(tostring(math.abs(-3) == 3)) call(tostring(math.huge > 1))]=] },
	{ [=[
local a, b = two.new_(1), two.new_(2) call(tostring(a:is(two.new_(1)))) call(tostring(a:is(b)))]=], [=[
local C_ = {} C_.__index = C_ local function same(self, other) --: is(self, C_)
--: is(other, Optional(C_))
if other then return other.n == self.n and not same(other) end return false end
--: is_function(same, { C_, Optional(C_) }, { Boolean })
function M.new_(n) --: is(n, Number)
return setmetatable({ n = n }, C_) end function C_:is(other) --: is(other, C_)
return same(self, other) end M.C__ = C_]=] },
	{ [=[
local a = two.new_(1):next():next() call(tostring(a.n == 3))]=], [=[
local C_ = {} C_.__index = C_ local function new(n) return setmetatable({ n = n }, C_) end function C_:next() return new(self.n + 1) end M.new_ = new M.C__ = C_]=] },
	{ [=[
local a = two.new_(1):add(2):add(3) call(tostring(a:sum() == 6 and a.n == 6))]=], [=[
local C_ = {} C_.__index = C_ function M.new_(n) --: is(n, Number)
local self = setmetatable({ n = n, l = {} }, C_) --: is(self.l, List(Number))
self.l[1] = n return self end function C_:add(k) --: is(k, Number)
self.l[#self.l + 1] = k self.n = self.n + k return self end function C_:sum() local s = 0 for _, k in ipairs(self.l) do s = s + k end return s end M.C__ = C_]=] },
	{ [=[
call(two.B_) two.up_() call(tostring(two.also_() == 2))]=], [=[
M.A_ = "a" M.B_ = M.A_ .. "b" local n = 0 function M.up_() n = n + 1 return n end M.also_ = M.up_]=] },
}) do
	pieces[#pieces + 1] = { here = one[1], other = one[2], is_good = true }
end

return function()
	return pieces
end
