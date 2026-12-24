-- Programs written to get past the checker: { name, outcome, source }. outcome: "refused", or "passes", for good programs
-- that are easily refused; or "hole": accepted although it uses a value as the wrong kind.
return {
{ "a closure before the field is set", "refused", [[
local t = {}
local function f() return t.x + 1 end
f()
t.x = 1]] },
{ "a definition used before it is there", "refused", [[
local M = {}
function M.a() return M.b() end
M.a()
function M.b() return 1 end]] },
{ "the same through a local", "refused", [[
local M = {}
function M.a() return M.b() end
local go = M.a
local x = go() + 1
function M.b() return 1 end]] },
{ "the same through sort", "refused", [[
local M = {}
function M.a(x, y) return M.b(x, y) end
table.sort({ 3, 2, 1 }, M.a)
function M.b(x, y) return x < y end]] },
{ "the same through a string method", "refused", [[
local M = {}
function M.a(x) return M.b(x) end
local s = ("abc"):gsub("a", M.a)
function M.b(x) return x end]] },
{ "the same through for", "refused", [[
local M = {}
function M.a() return M.b() end
for x in M.a do local _ = x end
function M.b() return nil end]] },
{ "mutual recursion", "passes", [[
local M = {}
function M.even(n) if n == 0 then return true end return M.odd(n - 1) end
function M.odd(n) if n == 0 then return false end return M.even(n - 1) end
return M.even(4)]] },
{ "a field set in one branch", "refused", [[
local t = {}
if #"a" > 1 then t.x = 1 end
return t.x + 1]] },
{ "a field set in a loop", "refused", [[
local t = {}
for i = 1, 0 do t.x = i end
return t.x + 1]] },
{ "a field set in a function that isn't called", "refused", [[
local t = {}
local function set() t.x = 1 end
return t.x + 1]] },
{ "a field removed through an alias", "refused", [[
local t = { x = 1 }
local u = t
u.x = nil
return t.x + 1]] },
{ "a field removed in a function", "refused", [[
local t = { x = 1 }
local function clear(any) any.x = nil end
clear(t)
return t.x + 1]] },
{ "a field removed later, in a loop", "refused", [[
local t = { x = 1 }
for i = 1, 2 do
	local y = t.x + 1
	t.x = nil
end]] },
{ "a field changed to another kind", "refused", [[
local t = { x = 1 }
local function f(any) any.x = "a" end
f(t)
return t.x + 1]] },
{ "a list as a table with fields", "refused", [[
local t = { 1, 2 }
table.remove(t)
return t[2] + 1]] },
{ "a field removed by a computed key", "refused", [[
local t = { a = 1 }
local k = "a"
t[k] = nil
return t.a + 1]] },
{ "a field changed by a computed key", "refused", [[
local t = { a = 1, b = "x" }
for k in pairs(t) do t[k] = "y" end
return t.a + 1]] },
{ "a field changed after an insert", "refused", [[
local t = { 1, "a" }
table.insert(t, 1, "b")
return t[1] + 1]] },
{ "a generic function that keeps its argument", "refused", [[
local kept
local function keep(x) local before = kept; kept = x; return before end
keep("a")
local n = keep(1)
return n + 1]] },
{ "a table shared by calls of a generic function", "refused", [[
local cache = {}
local function put(k, v) cache[k] = v end
local function get(k) return cache[k] end
put("a", "x")
local v = get("a")
if v then return v + 1 end]] },
{ "a table made in a function, for each call", "passes", [[
local function new() return { items = {} } end
local a, b = new(), new()
a.items[1] = 1
b.items[1] = "x"
return a.items[1] ]] },
{ "a table made outside of the function", "refused", [[
local shared = { items = {} }
local function new() return shared end
local a, b = new(), new()
a.items[1] = 1
b.items[1] = "x"
local v = a.items[1]
if v then return v + 1 end]] },
{ "a generic function in a field", "refused", [[
local function same(x) return x end
local t = { f = same }
t.f = function(x) return x + 1 end
return t.f("a")]] },
{ "a definition replaced", "refused", [[
local M = {}
function M.f(x) return x end
M.f = function(x) return x + 1 end
return M.f("a")]] },
{ "a definition replaced by a computed key", "refused", [[
local M = {}
function M.f() return 1 end
local k = "f"
M[k] = nil
return M.f()]] },
{ "a definition replaced by a computed key first", "refused", [[
local M = {}
local k = "f"
M[k] = 1
function M.f() return "a" end
M[k] = 1
return M.f():upper()]] },
{ "a tag changed", "refused", [[
--: A = { type = "a", n = Number }
--: B = { type = "b", s = String }
local x = { type = "a", n = 1 } --: is(x, OneOf(A, B))
x.type = "b"
if x.type == "b" then return x.s:upper() else return x.n end]] },
{ "a tag of an unwritten table changed after a test", "refused", [[
local function f(x) if x.type == "a" then return x.n + 1 else return x.s end end
local t = { type = "a", n = 1 }
f(t)
t.type = "b"
local u = { type = "b", s = "x" }
t = u
return f(t):upper()]] },
{ "a tag of an unwritten table changed before the test", "refused", [[
local t = { type = "a", s = "x" }
t.type = "b"
local function f(x) if x.type == "a" then return 1 end return x.n + 1 end
return f(t)]] },
{ "a case with the tag of another", "refused", [[
--: A = { type = "a", n = Number }
--: B = { type = "b", s = String }
local function f(x) --: is(x, OneOf(A, B))
	if x.type == "a" then return x.n else return #x.s end
end
return f({ type = "a", s = "x" })]] },
{ "a Gun for a Song", "refused", [[
--: Song = { name = String }
--: Gun = { name = String }
local function play(x) --: is(x, Song)
	return x.name
end
local function f(g) --: is(g, Gun)
	return play(g)
end
return f({ name = "a" })]] },
{ "one table as two types", "refused", [[
--: Song = { name = String }
--: Gun = { name = String }
local t = { name = "a" }
local s, g = t, t --: is(s, Song) is(g, Gun)
return s, g]] },
{ "an Optional field of a literal set through its type", "refused", [[
--: Song = { name = String, next = Optional(String) }
local function set(s) --: is(s, Song)
	s.next = "x"
end
local t = { name = "a" }
set(t)
return t.next + 1]] },
{ "a list of a subtype", "refused", [[
--: Named = { name = String }
--: Song = { name = String, seconds = Number }
--: extends(Song, Named)
local function add(xs) --: is(xs, List(Named))
	xs[1] = { name = "a" }
end
local songs = {} --: is(songs, List(Song))
add(songs)
local s = songs[1]
if s then return s.seconds + 1 end]] },
{ "a function on a subtype", "refused", [[
--: Named = { name = String }
--: Song = { name = String, seconds = Number }
--: extends(Song, Named)
local f = function(s) --: is(s, Song)
	return s.seconds + 1
end
--: is(f, Function({ Named }, { Number }))
return f({ name = "a" })]] },
{ "a captured local assigned later", "refused", [[
local x = "a"
local function f() return x:upper() end
x = nil
return f()]] },
{ "a tested local assigned in a function", "refused", [[
local x = "a"
local function clear() x = nil end
if x then clear() return x:upper() end]] },
{ "a local assigned in a loop", "refused", [[
local x = "a"
for i = 1, 2 do
	x:upper()
	x = nil
end]] },
{ "a local after continue", "refused", [[
local x = "a"
for i = 1, 3 do
	if i == 1 then x = nil continue end
	x:upper()
	x = "b"
end]] },
{ "a local after break", "refused", [[
local x = "a"
while true do
	x = nil
	if #"a" == 1 then break end
	x = "b"
end
return x:upper()]] },
{ "a local in repeat", "refused", [[
local x = "a"
repeat x = nil until x or #"a" == 1
return x:upper()]] },
{ "a test in a function", "refused", [[
local function has(t) return t.x ~= nil end
local t = { x = nil }
if has(t) then return t.x + 1 end
return t.x + 1]] },
{ "and, or", "refused", [[
local function f(a, b) return (a and b or nil) + 1 end
return f(1, 2)]] },
{ "false isn't nil", "refused", [[
local x = false
local y = x or nil
return y + 1]] },
{ "not enough results", "refused", [[
local function f(x) if x then return 1, 2 end return 1 end
local a, b = f(false)
return a + b]] },
{ "results of an unknown function", "refused", [[
local function call(g) local a, b = g() return a + b end
return call(function() return 1 end)]] },
{ "arguments of an unknown function", "refused", [[
local function call(g) return g(1) end
return call(function(a, b) return a + b end)]] },
{ "varargs", "refused", [[
local function sum(...) local a, b = ... return a + b end
return sum(1)]] },
{ "varargs in a table", "refused", [[
local function first(...) local t = { ... } return t[1] + 1 end
return first(1)]] },
{ "a method with a dot", "refused", [[
local C = {}
C.__index = C
function C:get() return self.x + 1 end
local c = setmetatable({ x = 1 }, C)
return c.get()]] },
{ "a method on another table", "refused", [[
local C = {}
C.__index = C
function C:get() return self.x + 1 end
return C.get({ y = 1 })]] },
{ "a field that one instance lacks", "refused", [[
local C = {}
C.__index = C
function C:get() return self.x + 1 end
local a, b = setmetatable({ x = 1 }, C), setmetatable({}, C)
return b:get()]] },
{ "a field that one instance lacks, made in a function", "refused", [[
local C = {}
C.__index = C
local function new() return setmetatable({}, C) end
function C:set() self.x = 1 end
function C:get() return self.x + 1 end
return new():get()]] },
{ "a method used before it is defined", "refused", [[
local C = {}
C.__index = C
local c = setmetatable({}, C)
c:go()
function C:go() return 1 end]] },
{ "an instance made before the class is one", "refused", [[
local C = {}
local c = setmetatable({}, C)
C.__index = C
function C:go() return 1 end
return c:go()]] },
{ "a class in a function, instances of two calls", "refused", [[
local function class(first)
	local C = {}
	C.__index = C
	function C:get() return self.x end
	return setmetatable({ x = first }, C)
end
local a, b = class(1), class("a")
return a:get() + b:get()]] },
{ "comparing kinds", "refused", "local function less(a, b) return a < b end\nreturn less(1, 'a')" },
{ "comparing kinds, each by itself", "passes", "local function less(a, b) return a < b end\nreturn less(1, 2), less('a', 'b')" },
{ "comparing kinds through a list", "refused", "local t = { 1, 'a' }\ntable.sort(t)" },
{ "a nil key", "refused", "local t, k = {}, nil\nt[k] = 1" },
{ "a missing key", "refused", "local t, ks = {}, { 'a' }\nlocal i = 2\nt[ks[i]] = 1" },
{ "string arithmetic", "refused", "return ('a') + 1" },
{ "a literal that calls what isn't there", "refused", "local M = {}\nlocal t = { M.f() }\nfunction M.f() return 1 end" },
{ "recursion with another type", "passes", [[
local function f(x, n) if n == 0 then return n end return f({ x }, n - 1) end
return f(1, 3) + 1]] },
{ "a recursive type that nobody states", "refused", [[
local function count(t) if t then return 1 + count(t.next) end return 0 end
return count({ next = { next = nil } })]] },
{ "a list in itself", "passes", "local t = {}\nt[1] = t\nlocal u = t[1]\nif u then u[1] = nil end" },
{ "a table that a branch made, and a loop after it", "passes", [[
local M = {}
function M.next(n) return n + 1 end
function M.run()
	local count = 0
	if true then
		local list, key = {}, 1
		list[key] = "a"
		list[1] = "b"
	end
	while count < 4 do count = M.next(count) end
	return count
end
return M.run() + 1]] },
{ "a key that a branch made, and a loop after it", "passes", [[
local M = {}
function M.next(n) return n + 1 end
function M.run()
	local count, list = 0, {}
	if true then
		local key = 1
		list[key] = "a"
	end
	while count < 4 do count = M.next(count) end
	return count
end
return M.run() + 1]] },
{ "gmatch", "refused", "for k, v in ('a'):gmatch('(a)') do return k .. v end" },
{ "gmatch with two", "passes", "for k, v in ('a=b'):gmatch('(%w)=(%w)') do return k .. v end" },
{ "gmatch with two and three", "refused", "for k, v, w in ('a=b'):gmatch('(%w)=(%w)') do return k .. v .. w end" },
{ "pairs on a declared type", "refused", [[
--: Song = { name = String }
local function f(s) --: is(s, Song)
	for k, v in pairs(s) do return v + 1 end
end
return f({ name = "a" })]] },
{ "pairs on a table that got more", "refused", [[
--: Song = { name = String, seconds = Optional(Number) }
local function f(s) --: is(s, Song)
	s.seconds = 1
end
local t = { name = "a" }
f(t)
for k, v in pairs(t) do v:upper() end]] },
{ "assert on a field", "refused", [[
local t = { x = nil }
assert(t.x == nil)
return t.x + 1]] },
{ "a field tested, then used", "refused", [[
local t = { x = nil }
if #"a" == 1 then t.x = 1 end
local function clear() t.x = nil end
if t.x then clear() return t.x + 1 end]] },
{ "next", "refused", "local k = next({})\nreturn k:upper()" },
{ "the iterator of pairs", "refused", "local f = pairs({ a = 1 })\nlocal k, v = f()\nreturn v + 1" },
{ "a weak map", "refused", "local m = weak_map()\nm[{}] = 1\nlocal v = m[{}]\nreturn v + 1" },
{ "a changed loop variable", "refused", "for i = 1, 2 do i = nil local x = i + 1 end" },
{ "a file's table changed in a function of another type", "refused", [[
local M = { limit = 1 }
local function f(m) m.limit = "a" end
f(M)
return M.limit + 1]] },
{ "attempt gives nil", "refused", "return attempt(function() error('x') return 1 end) + 1" },
{ "attempt undoes nothing", "refused", [[
local x = { y = 1 }
attempt(function() x.y = nil error("a") end)
return x.y + 1]] },
{ "assigned in attempt", "refused", [[
local x = 1
attempt(function() x = nil error("a") end)
return x + 1]] },
{ "a definition in a branch", "refused", [[
local f
if #"a" == 2 then f = function() return 1 end end
return f()]] },
{ "a definition in a function that isn't called", "refused", [[
local f
local function set() f = function() return 1 end end
return f()]] },
{ "a position from a pattern", "refused", "local at = ('a'):match('()a')\nif at then return at:upper() end" },
{ "a sorting function that isn't one", "passes", "table.sort({ 3, 1, 2 }, function(a, b) return a < b end)" },
{ "a list with a gap, sorted", "passes", "local t = { 1, 2 }\nt[5] = 1\ntable.sort(t)" },
{ "unpack", "refused", "local a, b = unpack({ 1 })\nreturn a + b" },
{ "a value of an instance's list part", "refused", [[
local C = {}
C.__index = C
function C:last() return self[#self] + 1 end
return setmetatable({}, C):last()]] },
{ "a string's length as a field", "refused", "return ('a').len + 1" },
{ "type() of a generic value", "refused", [[
local function f(x) if type(x) == "string" then return x + 1 end return 0 end
return f("a")]] },
{ "type() tells tables apart", "passes", [[
local function f(x) if type(x) == "table" then return #x elseif type(x) == "string" then return x:len() end return x + 1 end
return f({}) + f("a") + f(1)]] },
{ "a definition table through another name", "refused", [[
local M = {}
local N = M
function N.f() return 1 end
N.f = nil
return M.f()]] },
{ "a number as a key of an instance", "refused", [[
local C = {}
C.__index = C
function C:f() return 1 end
local c, k = setmetatable({}, C), "f"
c[k] = 1
return c:f()]] },
{ "a local function assigned later", "refused", [[
local function f() return 1 end
local function g() return f() end
f = nil
return g()]] },
{ "a parameter assigned in a closure", "refused", [[
local function f(x)
	local function g() x = nil end
	g()
	return x + 1
end
return f(1)]] },
{ "a swap", "refused", "local a, b = 1, 'a'\na, b = b, a\nreturn a + 1" },
{ "a function that gets out before the field is set", "refused", [[
local function make(early)
	local t = {}
	local function g() return t.x + 1 end
	if early then return g end
	t.x = 1
	return g
end
return make(true)()]] },
{ "the same by an error", "refused", [[
local kept
attempt(function()
	local t = {}
	kept = function() return t.x + 1 end
	if #"a" == 1 then error("a") end
	t.x = 1
	return 1
end)
if kept then return kept() end]] },
{ "the same by an error of the library", "refused", [[
local kept
attempt(function()
	local t = {}
	kept = function() return t.x + 1 end
	local s = ("a"):find("[")
	t.x = 1
	return 1
end)
if kept then return kept() end]] },
{ "the same by break", "refused", [[
local kept
while true do
	local t = {}
	kept = function() return t.x + 1 end
	if #"a" == 1 then break end
	t.x = 1
end
if kept then return kept() end]] },
{ "a local function that gets out before it is defined", "refused", [[
local function make(early)
	local f
	local function g() return f() end
	if early then return g end
	f = function() return 1 end
	return g
end
return make(true)()]] },
{ "a field of the class behind one of the instance", "refused", [[
local C = {}
C.__index = C
function C:get() return self.x end
local c = setmetatable({ x = "a" }, C)
C.x = 1
c.x = nil
local v = c:get()
if v then return v:upper() end]] },
{ "a constant of a class", "passes", [[
local C = {}
C.__index = C
C.limit = 3
function C:get() return self.limit + 1 end
return setmetatable({}, C):get()]] },
{ "a constant of a class, set after its use", "refused", [[
local C = {}
C.__index = C
function C:get() return self.limit:upper() end
C.limit = 3
return setmetatable({}, C):get()]] },
{ "a computed key, then a declared type", "refused", [[
--: Song = { name = Optional(String) }
local t, k = {}, "name"
t[k] = 1
--: is(t, Song)
local n = t.name
if n then return n:upper() end]] },
{ "a declared type, then a computed key", "refused", [[
--: Song = { name = Optional(String) }
local t, k = {}, "name"
local s = t --: is(s, Song)
t[k] = 1
local n = s.name
if n then return n:upper() end]] },
{ "a definition after a loop over the table", "refused", [[
local M = {}
for k in pairs(M) do local _ = k end
function M.f() return 1 end
return M.f()]] },
{ "a loop over definitions", "refused", [[
local M = {}
local function all() for _, f in pairs(M) do return f(1) + 1 end end
function M.f() return "a" end
return all()]] },
{ "an instance as a list, with fields", "passes", [[
local C = {}
C.__index = C
function C:add(x) self.n = self.n + 1 self[self.n] = x end
local c = setmetatable({ n = 0 }, C)
c:add("a")
local x = c[1]
if x then return x:upper() end]] },
{ "an instance as a list, read as another kind", "refused", [[
local C = {}
C.__index = C
function C:add(i, x) self[i] = x end
local c = setmetatable({}, C)
c[1] = 1
c:add(1, "a")
local x = c[1]
if x then return x + 1 end]] },
{ "a function whose parameter is a table that it changes", "refused", [[
local function set(t, v) t.x = v end
local t = { x = 1 }
set(t, "a")
return t.x + 1]] },
{ "two variables that must be one", "refused", [[
local function copy(from, to) to.x = from.x end
local a, b = { x = "a" }, { x = 1 }
copy(a, b)
return b.x + 1]] },
{ "a compared parameter", "refused", [[
local function between(x, a, b) return a < x and x < b end
return between(1, 0, "z")]] },
{ "a callback stored in a class", "refused", [[
local C = {}
C.__index = C
local function new(f) return setmetatable({ f = f }, C) end
function C:run(x) return self.f(x) end
local a, b = new(function(x) return x + 1 end), new(function(x) return x:upper() end)
return a:run("a"), b:run("a")]] },
{ "a method of either of two classes", "passes", [[
local A, B = {}, {}
A.__index = A
B.__index = B
function A:n() return self.x end
function B:n() return #self.s end
local v = setmetatable({ x = 1 }, A)
if #"a" == 1 then v = setmetatable({ s = "a" }, B) end
return v:n() + 1]] },
{ "a table in a table in itself, changed inside", "refused", [[
local t = { x = 1 }
t.me = t
local me = t.me
if me then me.x = "a" end
return t.x + 1]] },
{ "a nested function's result kept and changed", "refused", [[
local function box(v) local b = { v = v } return b, function() b.v = nil end end
local b, clear = box(1)
clear()
return b.v + 1]] },
{ "the same table from a generic function twice", "refused", [[
local function same(x) return x end
local t = { x = 1 }
same(t).x = "a"
return same(t).x + 1]] },
{ "an entry of a list of tables", "refused", [[
local list = { { x = 1 } }
for _, one in ipairs(list) do one.x = nil end
return list[1].x + 1]] },
{ "a string method that isn't there", "refused", "return ('a'):trim()" },
{ "a field named like a string method", "refused", [[
local function size(x) return x:len() + 1 end
return size({ len = 1 })]] },
{ "an argument that isn't there", "refused", "local function f() end\nreturn tostring(f())" },
{ "?. on what isn't there", "refused", "local x = nil\nlocal y = x?.y\nreturn y + 1" },
{ "an unset field of a declared type", "refused", [[
--: Song = { name = String, next = Optional(Number) }
local s = { name = "a" } --: is(s, Song)
return s.next + 1]] },
{ "a function's result, with a method after it", "refused", [[
local m = {}
function m.f() local x = assert("") return x end
function m:g() end
return m.f() + 1]] },
{ "a function's parameter, with a method after it", "refused", [[
local m = {}
function m.f(x) local y = x return y + 1 end
function m:g() end
return m.f("a")]] },
{ "a generic function, with a method after it", "passes", [[
local m = {}
function m.f(x) local y = x return y end
function m:g() return self.f(1) + 1 end
return m.f("a"):upper(), m:g()]] },
{ "a function in a function, with a method after it", "refused", [[
local function make(z)
	local m = {}
	function m.f() local x = z return x end
	function m:g() end
	return m
end
return make("a").f() + 1]] },
{ "a function of a class, with an instance passed on", "refused", [[
local C = {}
C.__index = C
local function id(x) return x end
function C.name() return id("a") end
function C:me() return id(self) end
function C:again() return self:me() end
return setmetatable({}, C):again().name() + 1]] },
{ "a function made for each call, kept by a method", "refused", [[
local C = {}
C.__index = C
function C:on(f) self.f = f end
function C:go(x) local f = self.f if f then return f(x) end end
local c = setmetatable({}, C)
c:on(function(x) return x + 1 end)
return c:go("a")]] },
{ "a table of functions, passed to a generic function", "refused", [[
local function id(x) return x end
local m = { f = function() return id("a") end }
local function use(t) return t end
return use(m).f() + 1]] },
{ "a method that gives its self a generic function", "refused", [[
local m = {}
function m.id(x) local y = x return y end
function m:give() return self.id end
return m:give()("a") + 1]] },
{ "a module table passed to a function, then extended", "refused", [[
local m = {}
function m.f() local function id(x) return x end return id("a") end
local function touch(t) return t.f end
touch(m)
function m.g() return m.f() + 1 end
return m.g()]] },
{ "a generic function in a list", "refused", [[
local function id(x) return x end
local fs = { id }
local f = fs[1]
if f then f("a") return f(1) + #f(2) end]] },
{ "a closure over a generic parameter", "refused", [[
local function hold(x) return function() return x end end
local a, b = hold(1), hold("a")
return a() + b()]] },
{ "a cell made by a generic function", "refused", [[
local function cell(x) local c = { v = x } return { get = function() return c.v end, set = function(y) c.v = y end } end
local c = cell(1)
c.set("a")
return c.get() + 1]] },
{ "two cells made by a generic function", "passes", [[
local function cell(x) local c = { v = x } return { get = function() return c.v end, set = function(y) c.v = y end } end
local c, d = cell(1), cell("a")
c.set(2)
d.set("b")
return c.get() + #d.get()]] },
{ "a function nested in a generic one that keeps its argument", "refused", [[
local function outer(x)
	local kept = { v = x }
	local function put(y) kept.v = y end
	return put, kept
end
local put, kept = outer(1)
put("a")
return kept.v + 1]] },
{ "a parameter used by an inner definition at two types", "refused", [[
local function outer(f)
	local function inner(x) return f(x) end
	return inner(1), inner("a")
end
return outer(function(x) return x + 1 end)]] },
{ "a method defined after an instance is used generically", "refused", [[
local C = {}
C.__index = C
local function new(x) return setmetatable({ x = x }, C) end
function C:get() return self.x end
function C:twice() return self:get() + self:get() end
return new("a"):twice()]] },
{ "a field that a method widens", "refused", [[
local C = {}
C.__index = C
local function new() return setmetatable({ x = 1 }, C) end
function C:get() return self.x + 1 end
function C:set(v) self.x = v end
local c = new()
c:set("a")
return c:get()]] },
{ "a recursive function that changes its argument's field", "refused", [[
local function f(t, n) if n == 0 then t.x = "a" return end f(t, n - 1) end
local t = { x = 1 }
f(t, 2)
return t.x + 1]] },
{ "a module function assigned through self", "refused", [[
local m = {}
function m.f() return 1 end
function m:replace() self.f = nil end
m:replace()
return m.f()]] },
-- 1. A parameter that is only known by its fields has to be stated.
{ "1 only a field", "refused", "--: Song = { name = String }\nlocal function shout(x) return x.name:upper() end" },
{ "1 stated", "passes", [[
--: Song = { name = String }
local function shout(x) return x.name:upper() end --: is(shout, Function({ Song }, { String }))
local function again(x) --: is(x, Song)
	return shout(x)
end
return again({ name = "a" })]] },
{ "1 a typo in a function that nobody calls", "refused", [[
--: Song = { name = String }
local function shout(x) return x.nmae end]] },
{ "1 a method", "refused", "local function draw(x) x:draw() end" },
{ "1 a field that is assigned", "refused", "local function clear(x) x.name = 'a' end" },
{ "1 no field is touched", "passes", [[
local function same(x) return x end
local function first(xs, i) return xs[i] end
local function count(xs) local n = 0 for _ in pairs(xs) do n = n + 1 end return n + #xs end
return same(1) + (first({ 1 }, 1) or 0) + count({ 1 })]] },
{ "1 used as a Number, a String and a Song", "passes", [[
--: Song = { name = String }
local function play(song) --: is(song, Song)
	return song.name
end
local function all(n, s, song) return n + 1, s .. "", ("a"):rep(n, s), play(song), song.name end
return (all(1, "a", { name = "a" }))]] },
{ "1 the elements of a list", "refused", "local function all(xs) for _, x in ipairs(xs) do local _ = x.name end end" },
{ "1 the elements of a list, by index", "refused", "local function all(xs) local x = xs[1] if x then return x.name end end" },
{ "1 the elements of a list, stated", "passes", [[
--: Song = { name = String }
local function all(xs) --: is(xs, List(Song))
	for _, x in ipairs(xs) do local _ = x.name end
end
all({ { name = "a" } })]] },
{ "1 after a test for nil", "refused", "local function f(x) if x then return x.name end end" },
{ "1 after another local", "refused", "local function f(x) local y = x or nil if y then return y.name end end" },
{ "1 a String by its test", "passes", "local function f(x) if type(x) == 'string' then return x:len() end return 0 end\nreturn f('a') + f(1)" },
{ "1 a table by its test", "refused", "local function f(x) if type(x) == 'table' then return x.n end return 0 end" },
{ "1 self is known", "passes", [[
local C = {}
C.__index = C
function C:get() return self.x end
return setmetatable({ x = 1 }, C):get() + 1]] },
{ "1 self with a dot", "refused", [[
local C = {}
C.__index = C
function C.get(self) return self.x end
return C.get(setmetatable({ x = 1 }, C))]] },
{ "1 self with a dot, stated", "passes", [[
local C = {}
C.__index = C
function C.get(self) --: is(self, C)
	return self.x + 1
end
return C.get(setmetatable({ x = 1 }, C))]] },
{ "1 a callback gets it from the call", "passes", [[
--: Song = { name = String, seconds = Number }
local songs = {} --: is(songs, List(Song))
table.sort(songs, function(a, b) return a.seconds < b.seconds end)
local function each(list, run) for _, one in ipairs(list) do run(one) end end
each(songs, function(song) return song.name:upper() end)]] },
{ "1 a callback with a typo", "refused", [[
--: Song = { name = String, seconds = Number }
local songs = {} --: is(songs, List(Song))
table.sort(songs, function(a, b) return a.secs < b.secs end)]] },
{ "1 a callback before the list", "passes", [[
--: Song = { name = String }
local function each(run, list) for _, one in ipairs(list) do run(one) end end
local songs = {} --: is(songs, List(Song))
each(function(song) return song.name:upper() end, songs)]] },
{ "1 a callback of a function that gets it from its own parameter: asked once, there", "refused", [[
local function by_name(songs) table.sort(songs, function(a, b) return a.name < b.name end) end]] },
{ "1 a callback that nobody gives anything", "refused", [[
local function keep(f) return f end
local f = keep(function(x) return x.name end)]] },
{ "1 what a callback gives", "refused", "local function f(make) return make().name end" },
{ "1 a callback that is stated", "passes", [[
--: Song = { name = String }
local function f(make) --: is(make, Function({}, { Song }))
	return make().name
end
return f(function() return { name = "a" } end)]] },
{ "1 a returned function", "refused", "local function get() return function(x) return x.name end end" },
{ "1 a returned function whose type is stated", "passes", [[
--: Song = { name = String }
local function get() return function(x) return x.name end end --: is(get, Function({}, { Function({ Song }, { String }) }))
return get()({ name = "a" })]] },
{ "1 a local that holds a function", "refused", "local f = function(x) return x.name end" },
{ "1 a local that holds a function later", "refused", "local f\nlocal function g() if f then f({ name = 'a' }) end end\nf = function(x) return x.name end" },
{ "1 a field that holds a function", "refused", "local t = { get = function(x) return x.name end }" },
{ "1 a field of a declared type that holds a function", "passes", [[
--: Song = { name = String }
--: View = { get = Function({ Song }, { String }) }
local view = { get = function(x) return x.name end } --: is(view, View)
view.get = function(y) return y.name:upper() end
return view.get({ name = "a" })]] },
{ "1 kept in a field, used by another method", "passes", [[
local C = {}
C.__index = C
function C:set(song) self.song = song end
function C:title() local song = self.song if song then return song.name end end
local c = setmetatable({}, C)]] },
{ "1 varargs", "refused", "local function f(...) for _, x in ipairs({ ... }) do local _ = x.name end end" },
{ "1 a recursive type", "passes", [[
--: Node = { next = Optional(Node) }
local function count(t) --: is(t, Optional(Node))
	if t then return 1 + count(t.next) end
	return 0
end
return count({ next = { next = nil } })]] },
{ "1 a call of itself says nothing", "refused", "local function f(x) if x.done then return 1 end return f({ done = true }) end" },
-- 2. A literal is checked where it is written.
{ "2 as an argument, a result, a field, an element and a local", "passes", [[
--: Song = { name = String, next = Optional(Song) }
local function play(song) --: is(song, Song)
	return song.name
end
local function new() return { name = "a" } end --: is(new, Function({}, { Song }))
local song = { name = "a", next = { name = "b" } } --: is(song, Song)
song.next = { name = "c" }
local songs = { { name = "a" } } --: is(songs, List(Song))
songs[2] = { name = "b" }
songs[#songs + 1] = { name = "c" }
table.insert(songs, { name = "d" })
song = { name = "e" }
return play({ name = "a" }), play(new()), play(song), play(#"a" == 1 and { name = "f" } or { name = "g" })]] },
{ "2 bound to a local first", "refused", [[
--: Song = { name = String }
local function play(song) --: is(song, Song)
	return song.name
end
local song = { name = "a" }
return play(song)]] },
{ "2 bound to a local first, then stated", "passes", [[
--: Song = { name = String }
local function play(song) --: is(song, Song)
	return song.name
end
local song = { name = "a" }
--: is(song, Song)
return play(song)]] },
{ "2 the order of uses", "refused", [[
--: A = { x = Number }
--: B = { x = Number }
--: AB = { x = Number }
--: extends(AB, A) extends(AB, B)
local function a(v) --: is(v, A)
end
local function b(v) --: is(v, B)
end
local t = { x = 1 }
a(t)
b(t)]] },
{ "2 two parents", "passes", [[
--: A = { x = Number }
--: B = { x = Number }
--: AB = { x = Number }
--: extends(AB, A) extends(AB, B)
local function a(v) --: is(v, A)
end
local function b(v) --: is(v, B)
end
local t = { x = 1 } --: is(t, AB)
a(t)
b(t)]] },
{ "2 stated as two types", "refused", [[
--: A = { x = Number }
--: B = { x = Number }
local t = { x = 1 }
local u = t
--: is(t, A) is(u, B)]] },
{ "2 field by field, then stated", "passes", [[
--: Song = { name = String, seconds = Number }
local song = {}
song.name = "a"
song.seconds = 1
--: is(song, Song)
return song.seconds + 1]] },
{ "2 field by field, stated too early", "refused", [[
--: Song = { name = String, seconds = Number }
local song = {}
song.name = "a"
--: is(song, Song)
song.seconds = 1]] },
{ "2 field by field, not on each path", "refused", [[
--: Song = { name = String }
local song = {}
if #"a" == 2 then song.name = "a" end
--: is(song, Song)
return song.name:upper()]] },
{ "2 field by field, on each path", "passes", [[
--: Song = { name = String }
local song = {}
if #"a" == 2 then song.name = "a" else song.name = "b" end
--: is(song, Song)
return song.name:upper()]] },
{ "2 a case, by its tag", "passes", [[
--: A = { type = "a", n = Number }
--: B = { type = "b", s = String }
local function f(x) --: is(x, OneOf(A, B))
	if x.type == "a" then return x.n else return #x.s end
end
return f({ type = "a", n = 1 }) + f({ type = "b", s = "a" })]] },
{ "2 a field too many", "refused", [[
--: Song = { name = String }
local song = { name = "a", nmae = "b" } --: is(song, Song)]] },
{ "2 the result of an undeclared function, stated", "passes", [[
--: Song = { name = String }
local function new() return { name = "a" } end
local song = new() --: is(song, Song)]] },
-- 3. Definite assignment.
{ "3 a definition before the function that uses it", "passes", "local M = {}\nfunction M.b() return 1 end\nfunction M.a() return M.b() + 1 end\nreturn M.a()" },
{ "3 a definition after the function that uses it", "passes", "local M = {}\nfunction M.a() return M.b() end\nfunction M.b() return 1 end\nreturn M.a()" },
{ "3 a method after the one that uses it", "passes", [[
local C = {}
C.__index = C
function C:a() return self:b() end
function C:b() return 1 end
return setmetatable({}, C):a()]] },
{ "3 in both branches", "passes", "local t = {}\nif #'a' == 1 then t.x = 1 else t.x = 2 end\nreturn t.x + 1" },
{ "3 in a branch, the other ends", "passes", "local t = {}\nif #'a' == 1 then t.x = 1 else error('a') end\nreturn t.x + 1" },
{ "3 in repeat", "passes", "local t = {}\nrepeat t.x = 1 until #'a' == 1\nreturn t.x + 1" },
{ "3 in repeat, after break", "refused", "local t = {}\nrepeat if #'a' == 1 then break end t.x = 1 until #'a' == 1\nreturn t.x + 1" },
{ "3 before break", "passes", "local t = {}\nwhile true do t.x = 1 break end\nreturn t.x + 1" },
{ "3 in while", "refused", "local t = {}\nwhile #'a' == 2 do t.x = 1 end\nreturn t.x + 1" },
{ "3 made anew in each round, set at its end", "refused", [[
local last
for i = 1, 3 do
	local t = {}
	if last then local _ = last.x + 1 end
	last = t
	t.x = 1
end]] },
{ "3 made anew in each round, but not set in each", "refused", "local last\nfor i = 1, 3 do\n\tlocal t = {}\n\tif last then local _ = last.x + 1 end\n\tlast = t\n\tif i == 2 then continue end\n\tt.x = 1\nend" },
{ "1 a number as a key counts as a field", "refused", "local function first(xs) return xs[1] end" },
{ "3 made anew in each round, set before it is kept", "passes", [[
local last
for i = 1, 3 do
	local t = {}
	t.x = i
	if last then local _ = last.x + 1 end
	last = t
end
if last then return last.x + 1 end]] },
{ "3 kept by another before it is set", "refused", [[
local kept, hook
local function use() if kept then return kept.x + 1 end end
local function make()
	local t = {}
	kept = t
	if hook then hook() end
	t.x = 1
	return t
end
hook = use
return make().x]] },
{ "3 kept by another before it is set, used by a function made later", "refused", [[
local kept, hook
local function make()
	local t = {}
	kept = t
	if hook then hook() end
	t.x = 1
end
make()
hook = function() if kept then return kept.x + 1 end end
make()]] },
{ "3 made by a function, extended by who called it", "refused", [[
local function new() return {} end
local t = new()
local u = t
t.x = 1
local list = { t }
local first = list[1]
if first then return first.x + 1 end]] },
{ "3 a class whose instances get out before a method is defined", "refused", [[
local kept, hook
local function make()
	local C = {}
	C.__index = C
	kept = setmetatable({}, C)
	if hook then hook() end
	function C:b() return 1 end
end
make()
hook = function() if kept then return kept:b() end end
make()]] },
{ "3 a local before the function", "passes", "local x\nx = 'a'\nlocal function f() return x:upper() end\nx = 'b'\nreturn f()" },
{ "3 a local after the function", "passes", "local x\nlocal function f() return x:upper() end\nx = 'a'\nreturn f()" },
{ "3 a local in both branches", "passes", "local x\nif #'a' == 1 then x = 1 else x = 2 end\nlocal function f() x = x + 1 return x end\nreturn f() + x" },
-- 4. The library.
{ "4 match with a position", "passes", "local name, at = ('ab=1'):match('(%a+)()')\nif name and at then return name:upper(), at + 1 end" },
{ "4 match with a position as text", "refused", "local name, at = ('ab=1'):match('(%a+)()')\nif at then return at:upper() end" },
{ "4 gmatch with a position as text", "refused", "for at in ('ab'):gmatch('()b') do return at:upper() end" },
{ "4 find with a position as text", "refused", "local _, _, at = ('ab'):find('()b')\nif at then return at:upper() end" },
{ "4 gsub with a position as text", "refused", "return (('ab'):gsub('()b', function(at) return at:upper() end))" },
{ "4 gsub with captures", "passes", "return (('ab'):gsub('(a)()', function(a, at) return a:upper() .. at + 1 end))" },
{ "4 gsub with a map by position", "refused", "local map = {} --: is(map, Map(String, String))\nreturn (('ab'):gsub('()b', map))" },
{ "4 a pattern that isn't known", "refused", "local function f(p) return (('ab'):match(p)) end\nlocal x = f('()b')\nif x then return x:upper() end" },
{ "4 a pattern that isn't known, tested", "passes", "local function f(p) return (('ab'):match(p)) end\nlocal x = f('()b')\nif type(x) == 'string' then return x:upper() elseif x then return x + 1 end" },
{ "4 no positions", "passes", "local a = ('(x)'):match('%b()')\nlocal b = ('('):match('[()]')\nlocal c = (')'):match('[]()]')\nlocal d = ('()'):match('%(%)')\nreturn (a or ''):upper() .. (b or ''):upper() .. (c or ''):upper() .. (d or ''):upper()" },
{ "4 a format that wants a Number", "refused", "return ('%d'):format('x')" },
{ "4 a format with nil for a Number", "refused", "return string.format('%5.2f', nil)" },
{ "4 a format with too few values", "refused", "return ('%s %s'):format('a')" },
{ "4 a format with a call that gives nothing", "refused", "local function f() end\nreturn ('%s'):format(f())" },
{ "4 a format that isn't known", "refused", "local function f(s) return s:format('a') end --: is(f, Function({ String }, { String }))\nreturn f('%d')" },
{ "4 formats", "passes", "return ('%s %d%% %q %-5.2f %x %c'):format(nil, 1, 'a', 2, 3, 65)" },
{ "4 concat beyond the list", "refused", "return table.concat({ 'a' }, ',', 1, 3)" },
{ "3 a definition that uses itself", "passes", "local M = {}\nfunction M.f(n) if n > 0 then return M.f(n - 1) end return n end\nM.g = function(n) if n > 0 then return M.g(n - 1) end return n end\nreturn M.f(2) + M.g(2)" },
{ "3 a method that uses itself", "passes", "local C = {}\nC.__index = C\nfunction C:f(n) if n > 0 then return self:f(n - 1) end return n end\nreturn setmetatable({}, C):f(2) + 1" },
{ "1 what a method takes is written behind it", "passes", [[
--: Song = { name = String }
local C = {}
C.__index = C
function C:play(song) return song.name end --: is(C.play, Function({ C, Song }, { String }))
return setmetatable({}, C):play({ name = "a" })]] },
{ "2 a stated local is assigned something else", "refused", "local x = 1 --: is(x, Number)\nx = \"a\"\nreturn x" },
{ "2 a stated local is assigned another table", "refused", "--: T = { x = Number }\nlocal function other(t) --: is(t, T)\n\treturn { x = t.x }\nend\nlocal a = { x = 1 } --: is(a, T)\nwhile a.x < 3 do a = other(a) end\nreturn a" },
{ "2 a stated optional local is assigned", "passes", "local x = nil --: is(x, Optional(Number))\nx = 1\nreturn x + 1" },
{ "5 methods in any order", "passes", [[
local C = {}
C.__index = C
function C.new(n) return setmetatable({ n = n }, C) end
function C:first() return self:second() + 1 end
local STEP = 2
function C:second() return self:third() * STEP end
C.third = function(self) --: is(self, C)
	return self.n
end
return C.new(3):first() + 1]] },
{ "5 methods in a circle", "passes", [[
local C = {}
C.__index = C
function C.new() return setmetatable({}, C) end
function C:is_even(n) if n == 0 then return true end return self:is_odd(n - 1) end
function C:is_odd(n) if n == 0 then return false end return self:is_even(n - 1) end
return C.new():is_even(4)]] },
{ "5 local functions in a circle", "passes", [[
local is_odd
local function is_even(n) if n == 0 then return true end return is_odd(n - 1) end
function is_odd(n) if n == 0 then return false end return is_even(n - 1) end
return is_even(4)]] },
{ "5 the same by assignment", "passes", [[
local is_odd
local function is_even(n) if n == 0 then return true end return is_odd(n - 1) end
is_odd = function(n) if n == 0 then return false end return is_even(n - 1) end
return is_even(4)]] },
{ "5 a result in a circle, used wrongly", "refused", [[
local M = {}
function M.a(n) if n == 0 then return 1 end return M.b(n - 1) end
function M.b(n) return M.a(n) end
return M.a(3):upper()]] },
{ "5 an argument in a circle, given wrongly", "refused", [[
local M = {}
function M.a(n) return M.b(n) end
function M.b(n) return n + 1 end
return M.a("x")]] },
{ "5 a generic function further down", "passes", [[
local M = {}
function M.both() return M.same(1) + 1, M.same("a"):upper() end
function M.same(x) return x end
return M.both()]] },
{ "5 a generic function that uses one further down", "passes", [[
local M = {}
function M.map(list, f) return M.map_from(list, f, 1) end
function M.map_from(list, f, from)
	local out = {}
	for i, x in ipairs(list) do if i >= from then out[#out + 1] = f(x) end end
	return out
end
local a, b = M.map({ 1 }, function(x) return x + 1 end), M.map({ "a" }, function(x) return x:upper() end)
local x, y = a[1], b[1]
return x and x + 1, y and y:upper()]] },
{ "5 a generic circle", "passes", [[
local M = {}
function M.a(n, x) if n == 0 then return x end return M.b(n - 1, x) end
function M.b(n, x) return M.a(n, x) end
return M.a(3, "x"):upper(), M.a(3, 1) + 1, M.b(3, "x"):upper()]] },
{ "5 a generic circle, used wrongly", "refused", [[
local M = {}
function M.a(n, x) if n == 0 then return x end return M.b(n - 1, x) end
function M.b(n, x) return M.a(n, x) end
return M.a(3, "x"):upper(), M.b(3, "x") + 1]] },
{ "5 code between that uses one too early", "refused", [[
local M = {}
function M.a() return M.b() end
local x = M.a()
function M.b() return 1 end
return x]] },
{ "5 code between that uses a local one too early", "refused", [[
local b
local function a() return b() end
local x = a()
function b() return 1 end
return x]] },
{ "5 code between that only uses what is there", "refused", [[
local M = {}
function M.a() return 1 end
local x = M.a()
M.x = M.y()
function M.y() return 1 end
return x]] },
{ "5 code between that uses a finished one", "passes", [[
local function helper() return 1 end
local M = {}
function M.a() return M.b() end
M.x = helper()
function M.b() return M.x end
return M.a() + 1]] },
{ "5 one used in a branch before the other is there", "refused", [[
local M = {}
function M.a() return M.b() end
if #"a" == 1 then M.a() end
function M.b() return 1 end
return M]] },
{ "5 a field that is only set in the branch that calls", "refused", [[
local limit
local function f() return limit + 1 end
if #"a" == 2 then limit = 1 f() end
return f()]] },
{ "5 a method that an instance made between calls", "refused", [[
local C = {}
C.__index = C
function C:a() return self:b() end
local c = setmetatable({}, C)
c:a()
function C:b() return 1 end
return c]] },
{ "5 handed to a library function before the other is there", "refused", [[
local M = {}
function M.a(x) return M.b(x) end
local s = ("x"):gsub("x", M.a)
function M.b(x) return x end
return s]] },
{ "5 two names for one before the other is there", "refused", [[
local M = {}
local function a() return M.b() end
M.c = a
local x = M.c()
function M.b() return 1 end
return x]] },
{ "5 two names for one, used later", "passes", [[
local M = {}
local function a() return M.b() end
M.c = a
function M.b() return 1 end
return M.c() + 1]] },
{ "5 inner functions that use the outer one", "passes", [[
local M = {}
function M.a(n)
	local g
	local function f(k) if k == 0 then return M.b(0) end return g(k - 1) end
	function g(k) return f(k) end
	return f(n)
end
function M.b(n) if n == 0 then return 1 end return M.a(n - 1) end
return M.a(3) + 1]] },
{ "5 three in overlapping circles", "refused", [[
local M = {}
function M.a(n, x) if n == 0 then return x end return M.b(n - 1, x) end
function M.b(n, x) if n == 1 then return M.a(n - 1, x) end return M.c(n, x) end
function M.c(n, x) if n == 5 then return "s" end return M.b(n - 1, x) end
return M.a(9, 1) + 1]] },
{ "5 a stated function further down", "refused", [[
local M = {}
function M.a() return M.b() + 1 end
function M.b() return "x" end --: is(M.b, Function({}, { Number }))
return M.a()]] },
{ "5 stated functions in any order", "passes", [[
--: Song = { name = String }
local M = {}
function M.a(song) return M.b(song) end --: is(M.a, Function({ Song }, { String }))
function M.b(song) return song.name end --: is(M.b, Function({ Song }, { String }))
return M.a({ name = "x" }):upper()]] },
{ "5 a tested local that the function captures", "refused", [[
local x = ({ 1 })[2]
local M = {}
function M.a() return x + 1 end
if x then M.a() end
return M.a()]] },
{ "6 passed on before a field is set", "refused", [[
local function keep(t) return t end
local t = { a = 1 }
keep(t)
t.b = 2
return t]] },
{ "6 returned before a field is set on every path", "refused", "local function f(c) local t = {} if c then t.x = 1 end return t end\nreturn f(true)" },
{ "6 the same with nil written", "passes", "local function f(c) local t = { x = nil } if c then t.x = 1 end return t end\nreturn f(true).x" },
{ "6 stored before a field is set", "refused", "local all = {}\nlocal t = {}\nall[1] = t\nt.x = 1\nreturn all" },
{ "6 captured before a field is set", "refused", "local t = {}\nlocal function f() return t.y end\nt.y = 1\nlocal x = f()\nt.x = x\nreturn t" },
{ "6 captured by a callback before a field is set", "refused", "local t = {}\nlocal s = (\"a\"):gsub(\"a\", function(x) return t.x end)\nt.x = s\nreturn t" },
{ "6 another name before a field is set", "refused", "local t = {}\nlocal u = t\nt.x = 1\nreturn u.x + 1" },
{ "6 fields set in order, then returned", "passes", "local function f() local t = {} t.x = 1 t.y = t.x + 1 return t end\nreturn f().y + 1" },
{ "6 fields of a module after its functions", "passes", "local M = {}\nfunction M.f() return M.limit + 1 end\nM.limit = 1\nreturn M" },
{ "6 a list that grows after it is passed on", "passes", "local function keep(t) return t end\nlocal t = {}\nkeep(t)\nt[1] = 2\nt[#t + 1] = 3\nreturn t" },
{ "6 a field that is added elsewhere", "refused", "local M = {}\nfunction M.start() M.running = true end\nreturn M" },
{ "7 is on a table that another name holds", "refused", [[
--: T = { x = Optional(Number) }
local a = { x = 1 }
local b = a
--: is(a, T)
a.x = nil
return b.x + 1]] },
{ "7 is on a table that a list holds", "refused", [[
--: T = { x = Optional(Number) }
local a = { x = 1 }
local list = { a }
--: is(a, T)
a.x = nil
local b = list[1]
return b and b.x + 1]] },
{ "7 is on a table that a function holds", "refused", [[
--: T = { x = Optional(Number) }
local a = { x = 1 }
local s = ("a"):gsub("a", function(c) return c .. (a.x + 1) end)
--: is(a, T)
a.x = nil
return s]] },
{ "7 is after its field was read", "refused", [[
--: T = { x = Optional(Number) }
local a = { x = 1 }
local x = a.x
--: is(a, T)
return x + 1]] },
{ "7 is after a test of its tag", "refused", [[
--: A = { kind = "a", n = Number }
--: B = { kind = "b", s = String }
--: T = OneOf(A, B)
local t = { kind = "a", n = 1 }
if t.kind == "a" then t.kind = "b" end
--: is(t, T)
if t.kind == "b" then return t.s:upper() else return t.n end]] },
{ "7 is after two branches made it", "refused", [[
--: T = { x = Number }
local a
if #"a" == 1 then a = { x = 1 } else a = { x = "b" } end
--: is(a, T)
return a.x + 1]] },
{ "7 is once all fields are set", "passes", "--: T = { x = Number, y = Optional(String) }\nlocal a = {}\na.x = 1\na.y = nil\n--: is(a, T)\na.y = \"b\"\nreturn a" },
{ "5 a result that only the circle gives", "refused", [[
local M = {}
function M.a(n) if n == 0 then return 1 end return M.b(n - 1) end
function M.b(n) return M.a(n) end
return M.b(3):upper()]] },
{ "5 the same, used in another function", "refused", [[
local M = {}
function M.a(n) if n == 0 then return 1 end return M.b(n - 1) end
function M.b(n) return M.a(n) end
function M.c() return M.b(1):upper() end
return M.c()]] },
{ "5 two circles that share one function, found last", "refused", [[
local M = {}
function M.a(n) if n == 0 then return M.b(n) elseif n == 1 then return M.d(n - 1) end return 1 end
function M.b(n) if n == 9 then return M.c(n) end return M.a(n + 1) end
function M.c(n) return M.b(n + 1) end
function M.d(n) return M.c(n + 1) end
return M.d(3):upper() .. M.c(1):upper()]] },
{ "5 an argument that only the circle uses", "refused", [[
local M = {}
function M.a(n, x) if n == 0 then return x + 1 end return M.b(n - 1, x) end
function M.b(n, x) return M.a(n, x) end
return M.b(3, "x")]] },
{ "5 a result used inside of its own circle", "refused", [[
local M = {}
function M.a(n)
	if n == 0 then return 1 end
	local s = M.b(n - 1):upper()
	return 2
end
function M.b(n) return M.a(n) end
return M.a(3)]] },
{ "5 the same, through circles that turn out to be one", "refused", [[
local M = {}
function M.a(n)
	if n == 0 then return 1 end
	M.b(n - 1)
	local s = M.d(n - 1):upper()
	return 2
end
function M.b(n) if n == 9 then return M.c(n) end return M.a(n) end
function M.c(n) return M.b(n) end
function M.d(n) return M.c(n) end
return M.a(3)]] },
{ "8 is_function", "passes", [[
local M = {}
function M.f(x) return x end
--: is_function(M.f, { Number }, { Number })
local function g(x) return x end
--: is_function(g, { String }, { String })
return M.f(1) + #g("a")]] },
{ "8 is_function, called with something else", "refused", [[
local function g(x) return x end
--: is_function(g, { Number }, { Number })
return g("a")]] },
{ "8 is_function, for a function that gives something else", "refused", [[
local function g(x) return "a" end
--: is_function(g, { Number }, { Number })
return g(1) + 1]] },
{ "8 names with __ that aren't metamethods", "passes", [[
local known = { __signed__ = true, __GNUC__ = 1 }
return known]] },
{ "8 a pattern of a text that is only known later", "passes", [[
local function first(text)
	for word in text:gmatch("[a-z]+") do
		return word:upper()
	end
	return string.rep(text, 2)
end
return first("a b")]] },
{ "8 the same with a position", "refused", [[
local function first(text)
	for word in text:gmatch("()[a-z]+") do
		return word:upper()
	end
	return ""
end
return first("a b")]] },
{ "8 two calls of an unknown function with literals", "passes", [[
local function both(f)
	return { f("a", function(x) return x end), f("b", function(x) return x end) }
end
return both(function(name, g) return g(#name) end)]] },
{ "8 a key of the wrong type", "refused", [[
local M = {}
function M.f(sizes)
	--: is(sizes, Map(String, Number))
	return sizes[3]
end
return M.f({ a = 1 })]] },
{ "9 a tested field", "passes", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
if song.album then return song.album.title end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 a tested field of a tested field", "passes", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
if song.album and song.album.next then return song.album.next.title end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 tested against nil", "passes", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
if song.album ~= nil then return song.album.title end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 left when it is missing", "passes", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
if not song.album then return end
return song.album.title
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 left when it is nil", "passes", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
if song.album == nil then return end
return song.album.title
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 set when it is missing", "passes", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
if not song.album then song.album = { title = "new" } end
return song.album.title
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 set with or", "passes", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
song.album = song.album or { title = "new" }
return song.album.title
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 in a condition", "passes", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
return song.album and song.album.title or "none"
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 with assert", "passes", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
assert(song.album)
return song.album.title
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 in a ternary's place", "passes", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
local t = song.album and #song.album.title or 0
return t + 1
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 harmless functions between", "passes", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
if song.album then
	local n = math.max(1, #list)
	list[#list + 1] = tostring(n):upper()
	table.insert(list, "b")
	for _, one in ipairs(list) do n = n + #one end
	for key in pairs(names) do names[key] = nil end
	return song.album.title
end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 a function that clears it", "refused", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
if song.album then
	clear(song)
	return song.album.title
end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 cleared directly", "refused", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
if song.album then
	song.album = nil
	return song.album.title
end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 cleared by another name", "refused", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
if song.album then
	more.album = nil
	return song.album.title
end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 cleared by a local of the same table", "refused", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
local same = song
if song.album then
	same.album = nil
	return song.album.title
end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 another field of another name", "passes", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
if song.album then
	more.other = nil
	return song.album.title
end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 cleared inside of what it leads through", "refused", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
if song.album and song.album.next then
	song.album = { title = "x" }
	return song.album.next.title
end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
s.album.next = { title = "n" }
return M.f(s, s, {}, {})]] },
{ "9 cleared in one branch", "refused", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
if song.album then
	if song.n > 0 then song.album = nil end
	return song.album.title
end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 cleared in a branch that returns", "passes", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
if song.album then
	if song.n > 5 then song.album = nil return end
	return song.album.title
end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 cleared at the end of a round", "refused", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
if song.album then
	for i = 1, 2 do
		local t = song.album.title
		song.album = nil
	end
end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 cleared by a call at the end of a round", "refused", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
if song.album then
	local i = 0
	while i < 2 do
		local t = song.album.title
		i = i + 1
		clear(song)
	end
end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 cleared before continue", "refused", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
if song.album then
	local i = 0
	while i < 3 do
		i = i + 1
		local t = song.album.title
		if i == 1 then song.album = nil continue end
		song.album = { title = t }
	end
end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 cleared before break", "refused", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
if song.album then
	for i = 1, 3 do
		if i == 2 then song.album = nil break end
	end
	return song.album.title
end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 kept through a loop", "passes", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
if song.album then
	local n = 0
	for i = 1, 3 do n = n + #song.album.title end
	return song.album.title
end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 the deeper field in a loop", "refused", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
if song.album and song.album.next then
	for i = 1, 2 do
		local t = song.album.next.title
		song.album = { title = "x" }
	end
end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
s.album.next = { title = "n" }
return M.f(s, s, {}, {})]] },
{ "9 tested anew in each round", "passes", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
local n = 0
while song.album do
	n = n + #song.album.title
	song.album = song.album.next
end
return n
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 a local that goes on in a loop", "refused", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
local at = song.album
if at and at.next then
	for i = 1, 2 do
		local t = at.next.title
		at = at.next
	end
end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
s.album.next = { title = "n" }
return M.f(s, s, {}, {})]] },
{ "9 a local that goes on, with a test", "passes", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
local at = song.album
local n = 0
while at and at.next do
	n = n + #at.next.title
	at = at.next
end
return n
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 the table is another one now", "refused", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
if song.album then
	song = { n = 2 }
	return song.album.title
end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 used in a function that runs later", "refused", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
if song.album then
	local function later() return song.album.title end
	song.album = nil
	return later()
end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 used in a function literal that runs later", "refused", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
local run
if song.album then
	run = { function() return song.album.title end }
	song.album = nil
	return run[1]()
end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 cleared by a closure", "refused", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
local function drop() song.album = nil end
if song.album then
	drop()
	return song.album.title
end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 cleared by a function in the condition", "refused", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
local function drop() song.album = nil return true end
if song.album and drop() and song.album.title then return 1 end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 cleared by a function after the test in a condition", "refused", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
local function drop() song.album = nil return true end
if song.album and drop() then return song.album.title end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 cleared in the test of a later branch", "refused", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
local function drop() song.album = nil return true end
if not song.album then return
elseif drop() then return song.album.title end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 cleared on the right of ??", "refused", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
local function drop() song.album = nil return "x" end
if song.album then
	local x = names.none ?? drop()
	return song.album.title
end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 cleared by an argument", "refused", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
local function drop() song.album = nil return 1 end
if song.album then
	local x = math.max(drop(), 2)
	return song.album.title
end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 cleared by the function of gsub", "refused", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
if song.album then
	local x = ("a"):gsub("a", function() song.album = nil return "b" end)
	return song.album.title
end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 gsub with a text", "passes", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
if song.album then
	local x = ("a"):gsub("a", "b")
	return song.album.title
end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 cleared by the function of sort", "refused", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
if song.album then
	table.sort(list, function(a, b) song.album = nil return a < b end)
	return song.album.title
end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "b", "a", "c" }, {})]] },
{ "9 sort without a function", "passes", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
if song.album then
	table.sort(list)
	return song.album.title
end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 cleared by the function of attempt", "refused", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
if song.album then
	attempt(function() song.album = nil return 1 end)
	return song.album.title
end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 cleared by an iterator", "refused", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
local function each() song.album = nil return nil end
if song.album then
	for x in each do end
	return song.album.title
end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 cleared by an iterator, used in the loop", "refused", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
local i = 0
local function each() i = i + 1 song.album = nil if i < 3 then return i end end
if song.album then
	for x in each do local t = song.album.title end
end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 cleared by a method", "refused", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
local C = {}
C.__index = C
function C:go() song.album = nil end
local c = setmetatable({}, C)
if song.album then
	c:go()
	return song.album.title
end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 cleared by several assignments", "refused", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
if song.album then
	song.n, song.album = 1, nil
	return song.album.title
end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 swapped", "refused", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
if song.album then
	song.album, song.other = song.other, song.album
	return song.album.title
end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 what is assigned counts", "passes", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
song.album = { title = "x" }
return song.album.title
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 an assigned nil counts", "refused", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
song.album = nil
return song.album.title
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 a map by a tested key", "passes", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
if names.a then return names.a:upper() end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 a map by a tested key, cleared by an unknown one", "refused", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
local key = "a"
if names.a then
	names[key] = nil
	return names.a:upper()
end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 a map by a key in a local", "passes", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
local key = "a"
if names[key] then return names[key]:upper() end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 the same, with another key now", "refused", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
local key = "a"
if names[key] then
	key = "b"
	return names[key]:upper()
end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 the same, cleared by a written key", "refused", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
local key = "a"
if names[key] then
	names.a = nil
	return names[key]:upper()
end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 the same, cleared by another key", "refused", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
local key, other = "a", "a"
if names[key] then
	names[other] = nil
	return names[key]:upper()
end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 an item of a list, cleared by its number", "refused", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
if list[1] then
	list[#list] = nil
	return list[1]:upper()
end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 an item of a list, removed", "refused", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
if list[1] then
	table.remove(list)
	return list[1]:upper()
end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 an item of a list by a key that a loop changes", "refused", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
local i = 1
if list[i] then
	for _ = 1, 2 do
		local t = list[i]:upper()
		i = i + 1
	end
end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 a field of a record, and a map that is assigned", "passes", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
local key = "a"
if song.album then
	names[key] = "x"
	return song.album.title
end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 a local that a function assigns", "passes", [[
local cache = nil
local function set() cache = "a" end
local function get()
	if cache then return cache:upper() end
	return ""
end
set()
return get()]] },
{ "9 the same, cleared by a call", "refused", [[
local cache = nil
local function set(x) cache = x and "a" or nil end
local function get()
	if cache then
		set(false)
		return cache:upper()
	end
	return ""
end
set(true)
return get()]] },
{ "9 a local that is read after a later operand clears it", "refused", [[
local x = nil
local function drop() x = nil return 1 end
local function fill() x = 1 end
fill()
if x then return x + drop() end]] },
{ "9 the same with a key", "refused", [[
local x = nil
local function drop() x = nil return 1 end
local function fill() x = { 1 } end
fill()
if x then return x[drop()] end]] },
{ "9 the same in a comparison", "refused", [[
local x = nil
local function drop() x = nil return 1 end
local function fill() x = 1 end
fill()
if x then return x < drop() end]] },
{ "9 the same as an assigned table", "refused", [[
local x = nil
local function drop() x = nil return 1 end
local function fill() x = { a = 1 } end
fill()
if x then x.a = drop() end]] },
{ "9 the same as a key of an assigned table", "refused", [[
local x = nil
local t = {}
local function drop() x = nil return 1 end
local function fill() x = "k" end
fill()
if x then t[x] = drop() end]] },
{ "9 the same as a key in a table", "refused", [[
local x = nil
local function drop() x = nil return 1 end
local function fill() x = "k" end
fill()
if x then return { [x] = drop() } end]] },
{ "9 an assigned table that leads to a place", "passes", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
if song.album then song.album.title = tostring(song.n) end
end
local s = { album = { title = "a" }, n = 1 }
--: is(s, Song)
return M.f(s, s, { "a" }, { a = "b" })]] },
{ "9 a circle of tables", "refused", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
function M.f(a) --: is(a, Album)
	if a.next then
		a.next.next = { title = "x" }
		a.next.next.next = nil
		a.next.next = nil
		return a.next.title
	end
end
local a = { title = "a" }
--: is(a, Album)
a.next = a
return M.f(a)]] },
{ "9 a circle, assigned through itself", "refused", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
function M.f(a) --: is(a, Album)
	if a.next then
		a.next.next = { title = "x" }
		return a.next.next.title
	end
end
local a = { title = "a" }
--: is(a, Album)
a.next = a
return M.f(a)]] },
{ "9 a case of a field", "passes", [[
local M = {}
--: Key = { type = "key", key = String }; Scroll = { type = "scroll", by = Number }; Holder = { event = OneOf(Key, Scroll) }
function M.f(h) --: is(h, Holder)
	if h.event.type == "key" then return h.event.key else return tostring(h.event.by + 1) end
end
return M.f({ event = { type = "scroll", by = 1 } })]] },
{ "9 a case of a field, exchanged", "refused", [[
local M = {}
--: Key = { type = "key", key = String }; Scroll = { type = "scroll", by = Number }; Holder = { event = OneOf(Key, Scroll) }
function M.f(h) --: is(h, Holder)
	if h.event.type == "key" then
		h.event = { type = "scroll", by = 1 }
		return h.event.key:upper()
	end
end
return M.f({ event = { type = "key", key = "a" } })]] },
{ "9 a case of a field, exchanged by a call", "refused", [[
local M = {}
--: Key = { type = "key", key = String }; Scroll = { type = "scroll", by = Number }; Holder = { event = OneOf(Key, Scroll) }
local function swap(h) --: is(h, Holder)
	h.event = { type = "scroll", by = 1 }
end
function M.f(h) --: is(h, Holder)
	if h.event.type == "key" then
		swap(h)
		return h.event.key:upper()
	end
end
return M.f({ event = { type = "key", key = "a" } })]] },
{ "9 map: items that are written and computed", "passes", [[
local key = "b"
local t = { a = 1 }
t[key] = 2
t.c = 3
return (t.a or 0) + (t.c or 0)]] },
{ "9 map: an item isn't known to be there", "refused", [[
local key = "a"
local t = { a = 1 }
t[key] = nil
return t.a + 1]] },
{ "9 map: an item of another type", "refused", [[
local key = "a"
local t = { a = 1 }
t[key] = "x"
return (t.a or 0) + 1]] },
{ "9 map: an item of another type, written further down", "refused", [[
local key = "a"
local t = {}
t[key] = 1
t.a = "x"
return (t[key] or 0) + 1]] },
{ "9 map: a function before it", "refused", [[
local key = "a"
local t = {}
function t.f(x) return x end
t[key] = function(x) return x end
return t]] },
{ "9 map: a function after it", "refused", [[
local key = "a"
local t = {}
t[key] = function(x) return x end
function t.f(x) return x end
return t]] },
{ "9 map: functions as items", "passes", [[
local key = "a"
local t = {}
t.f = function(x) return x + 1 end
t[key] = function(x) return x + 2 end
local f = t.f
return f and f(1) or 0]] },
{ "9 map: written by a function that gets it", "refused", [[
local function clear(t, key) t[key] = nil end
local t = { a = 1 }
clear(t, "a")
return t.a + 1]] },
{ "9 map: a declared type", "refused", [[
local M = {}
--: Song = { n = Number }
local key = "n"
local t = { n = 1 }
t[key] = nil
--: is(t, Song)
return t.n + 1]] },
{ "9 two names in one assignment, nil stored last", "refused", [[
local M = {}
--: Node = { name = String, next = Optional(Node) }
function M.f(a, b) --: is(a, Node); is(b, Node)
b.next, a.next = nil, b
return a.next.name
end
local n = { name = "n" }
--: is(n, Node)
return M.f(n, n)]] },
{ "9 two names in one assignment, nil stored first", "passes", [[
local M = {}
--: Node = { name = String, next = Optional(Node) }
function M.f(a, b) --: is(a, Node); is(b, Node)
b.next, a.next = b, nil
return b.next.name
end
local n = { name = "n" }
--: is(n, Node)
return M.f(n, n)]] },
{ "9 a local twice in one assignment", "refused", [[
local a = nil
a, a = nil, 1
return a + 1]] },
{ "9 a circle, assigned through itself, and tested again", "refused", [[
local M = {}
--: Node = { name = String, next = Optional(Node) }
function M.f(a) --: is(a, Node)
	if a.next then
		a.next.next = { name = "x" }
		if a.next then return a.next.next.name end
	end
end
local n = { name = "n" }
--: is(n, Node)
n.next = n
return M.f(n)]] },
{ "10 loops between definitions", "passes", [[
local M = {}
M.NONE = 0
local function lookup(cp) return cp end
for cp = 0, 1 do lookup(cp) end
function M.a(cp) return cp end
for _, cp in ipairs({ 1 }) do lookup(cp) end
function M.b(cp) return cp end
local i = 0
while i < 2 do i = i + 1; lookup(i) end
function M.c(cp) return cp end
repeat i = i - 1; lookup(i) until i == 0
function M.d(cp) return cp end
if i == 0 then lookup(i) else lookup(1) end
function M.e(cp) return cp + M.NONE end
return M.a(1) + M.b(1) + M.c(1) + M.d(1) + M.e(1)]] },
{ "10 a loop that uses the table before a definition", "refused", [[
local M = {}
M.NONE = 0
local function use(m) return m.f() end
for _ = 1, 2 do use(M) end
function M.f() return 1 end
return M]] },
{ "10 a field that a loop loses", "refused", [[
--: Box = { at = Optional(Number) }
local function clear(box) --: is(box, Box)
	box.at = nil
end
local box = {} --: is(box, Box)
box.at = 1
local sum = 0
for _ = 1, 2 do
	sum = sum + box.at
	clear(box)
end
return sum]] },
{ "10 a field with the name of a keyword", "passes", [[
--: Key = { ["repeat"] = Boolean, ["end"] = Number }
local key = { ["repeat"] = true, ["end"] = 1 }
--: is(key, Key)
return key["repeat"] and key["end"] + 1]] },
{ "10 a field with the name of a keyword, of the wrong type", "refused", [[
--: Key = { ["repeat"] = Boolean }
local key = { ["repeat"] = 1 }
--: is(key, Key)
return key["repeat"] ]] },
{ "10 a type that contains itself through a OneOf", "passes", [[
--: Expr = OneOf(Int, Unary, Many)
--: Int = { t = "int", v = Number }
--: Unary = { t = "unary", a = Expr }
--: Many = { t = "many", list = List(Expr), last = Optional(Expr) }
local function eval(e) --: is(e, Expr)
	if e.t == "int" then return e.v
	elseif e.t == "unary" then return -eval(e.a)
	else
		local sum = 0
		for _, one in ipairs(e.list) do sum = sum + eval(one) end
		return sum + (e.last and eval(e.last) or 0)
	end
end
return eval({ t = "many", list = { { t = "int", v = 3 }, { t = "unary", a = { t = "int", v = 1 } } } })]] },
{ "10 a type that contains itself, declared from the inside", "passes", [[
--: Unary = { t = "unary", a = Optional(Expr) }
--: Expr = OneOf(Int, Unary)
--: Int = { t = "int", v = Number }
local e = { t = "unary", a = { t = "int", v = 1 } } --: is(e, Expr)
return e.t]] },
{ "10 a type that contains itself, wrong deep inside", "refused", [[
--: Expr = OneOf(Int, Unary)
--: Int = { t = "int", v = Number }
--: Unary = { t = "unary", a = Expr }
local function eval(e) --: is(e, Expr)
	if e.t == "int" then return e.v + 1 end
	return eval(e.a)
end
return eval({ t = "unary", a = { t = "unary", a = { t = "int", v = "x" } } })]] },
{ "10 a type that contains itself, a case forgotten", "refused", [[
--: Expr = OneOf(Int, Unary)
--: Int = { t = "int", v = Number }
--: Unary = { t = "unary", a = Expr }
local function eval(e) --: is(e, Expr)
	if e.t == "int" then return e.v end
	return e.a.v + 1
end
return eval({ t = "unary", a = { t = "unary", a = { t = "int", v = 1 } } })]] },
{ "10 a type that contains itself, its Optional used without a test", "refused", [[
--: Expr = OneOf(Number, Unary)
--: Unary = { t = "unary", a = Optional(Expr) }
local function eval(e) --: is(e, Expr)
	if type(e) == "number" then return e end
	return eval(e.a)
end
return eval({ t = "unary" }) + 1]] },
{ "10 lists of themselves are the same type", "passes", [[
--: A = OneOf(String, List(A))
--: B = OneOf(String, List(B))
local function f(a) --: is(a, A)
	local b = a --: is(b, B)
	return b
end
return f({ "a", { "b", {} } })]] },
{ "10 lists of themselves are different types", "refused", [[
--: A = OneOf(String, List(A))
--: B = OneOf(Number, List(B))
local function f(a) --: is(a, A)
	local b = a --: is(b, B)
	if type(b) == "table" then
		local first = b[1]
		return type(first) == "number" and first + 1 or first
	end
	return 1
end
return f({ "a" })]] },
{ "10 lists that differ further inside", "refused", [[
--: A = OneOf(String, List(A), { t = "a", v = String })
--: B = OneOf(String, List(B), { t = "a", v = String })
--: C = OneOf(String, List(C))
local function f(a) --: is(a, A)
	local c = a --: is(c, C)
	return c
end
return f({ { "x" } })]] },
{ "10 a map of itself", "refused", [[
--: Json = OneOf(String, Number, Map(String, Json))
local function sum(json) --: is(json, Json)
	if type(json) ~= "table" then return 1 end
	local count = 0
	for _, one in pairs(json) do count = count + sum(one) end
	return count
end
return sum({ a = { b = { c = true } } })]] },
{ "10 a function that takes itself", "refused", [[
--: F = OneOf(Number, Function({ F }, { F }))
local function run(f) --: is(f, F)
	if type(f) == "number" then return f + 1 end
	return run(f(f))
end
return run(function() return "a" end)]] },
{ "10 a type that is only itself", "refused", "--: A = OneOf(A, String)\nreturn 1" },
{ "10 a type that is its own Optional", "refused", "--: A = Optional(A)\nreturn 1" },
{ "10 two types that are only each other", "refused", "--: A = OneOf(B, String)\n--: B = OneOf(A, Number)\nreturn 1" },
{ "10 a OneOf in itself by way of Optional", "refused", "--: A = OneOf(Optional(A), String)\nreturn 1" },
{ "10 cases that contain the OneOf and can't be told apart", "refused", [[
--: Expr = OneOf(Int, Unary)
--: Int = { v = Number, next = Optional(Expr) }
--: Unary = { a = Expr }
return 1]] },
{ "10 a class in a type that contains itself", "refused", [[
local P = {}
P.__index = P
--: Q = OneOf(P, List(Q))
function P.new() return setmetatable({ q = nil }, P) end
function P:set(q) --: is(q, Q)
	self.q = q
end
local p = P.new()
p:set({ p, { p } })
p:set({ { 3 } })
return p]] },
{ "10 several values from calls, in one local statement", "passes", [[
local M = { k = 1 }
local function pair() return 1, "a" end
local function f(x) return x end
local a, b, c = pair()
local id, k, n, s = f, M.k, pair()
return id(1) + id(2) + k + n, id("x") .. s .. b, a, c]] },
{ "11 a second result through a method of a field", "passes", [[
local Inner = {}
Inner.__index = Inner
function Inner.new() return setmetatable({ x = 1 }, Inner) end
function Inner:two(a) --: is(a, Number)
	return a, self.x
end
local Outer = {}
Outer.__index = Outer
--: Two = { two = Method({ Number }, { Number, Number }) }
function Outer.new() return setmetatable({ inner = Inner.new() }, Outer) end
function Outer:two(a) return self.inner:two(a) end
--: extends(Outer, Two)
local first, second = Outer.new():two(3)
return first + second]] },
{ "11 a second result that isn't there", "refused", [[
local Inner = {}
Inner.__index = Inner
function Inner.new() return setmetatable({ x = 1 }, Inner) end
function Inner:one(a) return a end
local Outer = {}
Outer.__index = Outer
function Outer.new() return setmetatable({ inner = Inner.new() }, Outer) end
function Outer:one(a) return self.inner:one(a) end
local first, second = Outer.new():one(3)
return first + second]] },
{ "11 a second result of a function that is handed over", "passes", [[
local function call(f, a) return f(a) end
local a, b, c = call(function(x) return x, x + 1, "c" end, 1)
return a + b, c:upper()]] },
{ "11 a second result of the wrong type, of a function that is handed over", "refused", [[
local function call(f, a) return f(a) end
local a, b = call(function(x) return x, "b" end, 1)
return a + b]] },
{ "11 a second result that only one of two functions has", "refused", [[
local function call(f) return f() end
local f = call
local function two() return 1, 2 end
local function one() return 1 end
local list = { two, one }
local sum = 0
for _, g in ipairs(list) do
	local a, b = call(g)
	sum = sum + a + b
end
return sum]] },
{ "11 a second result on one path only", "refused", [[
local function call(f, is_short)
	if is_short then return 1 end
	return f()
end
local a, b = call(function() return 1, 2 end, true)
return a + b]] },
{ "11 results behind others", "passes", [[
local function call(f) return "x", f() end
local x, a, b = call(function() return 1, 2 end)
return x:upper(), a + b]] },
{ "11 results behind others, one too far", "refused", [[
local function call(f) return "x", f() end
local x, a, b, c = call(function() return 1, 2 end)
return x:upper(), a + b + c]] },
{ "11 all results as arguments", "refused", [[
local function add(a, b) return a + b end
local function call(f) return add(f()) end
return call(function() return 1, 2 end) + call(function() return 1 end)]] },
{ "11 all results as arguments, enough", "passes", [[
local function add(a, b) return a + b end
local function call(f) return add(f()) end
return call(function() return 1, 2 end) + call(function() return 3, 4 end)]] },
{ "11 results of a call after ?.", "refused", [[
local function call(object) return object?.two() end
local a, b = call({ two = function() return 1, 2 end })
return a + b]] },
{ "11 a function that hands on its own results", "refused", [[
local function f(n)
	if n == 0 then return 1 end
	return f(n - 1)
end
local a, b = f(2)
return a + b]] },
{ "11 a function that hands on its own results and those of another", "passes", [[
local function f(g, n)
	if n == 0 then return g(1) end
	return f(g, n - 1)
end
local a, b = f(function(x) return x, x + 1 end, 2)
return a + b]] },
{ "11 a function that puts one before its own results", "passes", [[
local function f(g, n)
	if n == 0 then return g() end
	return n, f(g, n - 1)
end
local a, b = f(function() return 1, 2 end, 2)
return a + b]] },
{ "11 results used in one place, and more of them in another", "refused", [[
local function call(f) return f() end
local a = call(function() return 1 end)
local b, c = call(function() return 1, "c" end)
return a + b + c]] },
{ "11 results of a call that doesn't return", "passes", [[
local function call(f) return f() end
local function f(is_bad)
	if is_bad then return call(function() error("no") end) end
	return 1, 2
end
local a, b = f(false)
return a + b]] },
{ "11 a pattern that isn't a literal", "refused", [[
local function f(text, pattern)
	--: is(text, String)
	--: is(pattern, String)
	local a = text:match(pattern)
	return a and a + 1
end
return f("a", "a")]] },
{ "11 a pattern that isn't a literal, tested", "passes", [[
local function f(text, pattern)
	--: is(text, String)
	--: is(pattern, String)
	local a = text:match(pattern)
	if type(a) == "number" then return a + 1 end
	return a and #a or 0
end
return f("a", "()a") + f("a", "a") + f("a", "b")]] },
{ "11 a pattern that isn't a literal, all methods", "refused", [[
local function f(text, pattern)
	--: is(text, String)
	--: is(pattern, String)
	local count = 0
	for a, b in text:gmatch(pattern) do count = count + 1; if b then b = b:upper() end end
	return count
end
return f("abc", "(.)()")]] },
{ "11 a replacement for a pattern that isn't a literal", "refused", [[
local function f(text, pattern)
	--: is(text, String)
	--: is(pattern, String)
	return (text:gsub(pattern, function(a) return a:upper() end))
end
return f("abc", "()")]] },
{ "12 a stated Rest", "passes", [[
--: Item = { size = Number }
local function f(...)
	local n = 0
	for _, v in ipairs({ ... }) do n = n + v.size end
	return n
end
--: is_function(f, { Rest(Item) }, { Number })
return f({ size = 1 }, { size = 2 })]] },
{ "12 a wrong value among a stated Rest", "refused", [[
--: Item = { size = Number }
local function f(...)
	local n = 0
	for _, v in ipairs({ ... }) do n = n + v.size end
	return n
end
--: is_function(f, { Rest(Item) }, { Number })
return f({ size = 1 }, 2)]] },
{ "12 nil among a stated Rest", "refused", [[
--: Item = { size = Number }
local function f(...)
	local n = 0
	for _, v in ipairs({ ... }) do n = n + v.size end
	return n
end
--: is_function(f, { Rest(Item) }, { Number })
return f({ size = 1 }, nil)]] },
{ "12 a stated Rest that the function contradicts", "refused", [[
local function f(...)
	local b = ...
	return b and b:upper()
end
--: is_function(f, { Rest(Number) }, { Optional(String) })
return f(1)]] },
{ "12 something after Rest", "refused", [[
local function f(x)
	--: is(x, Function({ Rest(Number), String }, {}))
	return x
end
return f]] },
{ "12 Rest without a type", "refused", [[
local function f(x)
	--: is(x, Function({ Rest() }, {}))
	return x
end
return f]] },
{ "13 table.sort of a list with a gap", "passes", [[
--: Song = { title = String }
local list = {} --: is(list, List(Song))
list[1], list[2], list[4] = { title = "a" }, { title = "c" }, { title = "b" }
table.sort(list, function(a, b) return a.title < b.title end)]] },
{ "13 table.sort of numbers with a gap", "passes", [[
local list = {} --: is(list, List(Number))
list[1] = 3
list[2] = 1
list[4] = 2
table.sort(list)]] },
{ "13 table.sort by an order that contradicts itself", "passes", [[
local list = {} --: is(list, List({ size = Number }))
for i = 1, 60 do
	list[i] = { size = 1 }
end
table.sort(list, function(a, b) return a.size + b.size > 0 end)]] },
{ "13 table.sort of numbers with NaN", "passes", [[
local list = {} --: is(list, List(Number))
for i = 1, 100 do
	list[i] = i % 3 == 0 and 0 / 0 or -i
end
table.sort(list)]] },
{ "13 table.sort of a list that the order changes", "passes", [[
local list = {} --: is(list, List(Number))
for i = 1, 20 do
	list[i] = -i
end
table.sort(list, function(a, b)
	table.remove(list)
	return a < b
end)]] },
{ "13 unpack of a list with a gap, to the library", "refused", [[
local list = {} --: is(list, List(Number))
list[1] = 3
list[2] = 1
list[4] = 2
return string.char(unpack(list))]] },
{ "13 unpack of a list with a gap, to a function", "refused", [[
local list = {} --: is(list, List(Number))
list[1] = 3
list[2] = 1
list[4] = 2
local function add(...)
	local sum = 0
	for _, value in ipairs({ ... }) do
		sum = sum + value
	end
	return sum
end
--: is_function(add, { Rest(Number) }, { Number })
return add(unpack(list))]] },
{ "13 unpack into a table", "passes", [[
local list = {} --: is(list, List(Number))
list[1] = 3
list[2] = 1
list[4] = 2
local sum = 0
for _, value in ipairs({ unpack(list) }) do
	sum = sum + value
end
return sum]] },
{ "14 a local set for every case", "passes", [[
--: Key = { kind = "key", key = String }
--: Scroll = { kind = "scroll", distance = Number }
--: Event = OneOf(Key, Scroll)
local function f(event)
	--: is(event, Event)
	local text
	if event.kind == "key" then
		text = event.key
	elseif event.kind == "scroll" then
		text = "by " .. event.distance
	end
	return text:upper()
end
return f({ kind = "key", key = "a" }) .. f({ kind = "scroll", distance = 1 })]] },
{ "14 a return for every case", "passes", [[
--: Key = { kind = "key", key = String }
--: Scroll = { kind = "scroll", distance = Number }
--: Event = OneOf(Key, Scroll)
local function f(event)
	--: is(event, Event)
	if event.kind == "key" then
		return event.key
	elseif event.kind == "scroll" then
		return "by"
	end
end
return f({ kind = "key", key = "a" }) .. f({ kind = "scroll", distance = 1 })]] },
{ "14 a return for one case", "refused", [[
--: Key = { kind = "key", key = String }
--: Scroll = { kind = "scroll", distance = Number }
--: Event = OneOf(Key, Scroll)
local function f(event)
	--: is(event, Event)
	if event.kind == "key" then
		return event.key
	end
end
return f({ kind = "key", key = "a" }) .. f({ kind = "scroll", distance = 1 })]] },
{ "14 every kind of value", "passes", [[
local function f(value)
	--: is(value, OneOf(String, Number, List(Number)))
	local text
	if type(value) == "string" then
		text = value
	elseif type(value) == "number" then
		text = "a number"
	elseif type(value) == "table" then
		text = "a list"
	end
	return text:upper()
end
return f("a") .. f(1) .. f({ 1 })]] },
{ "14 a kind of value is left", "refused", [[
local function f(value)
	--: is(value, OneOf(String, Number, List(Number)))
	local text
	if type(value) == "string" then
		text = value
	elseif type(value) == "number" then
		text = "a number"
	end
	return text:upper()
end
return f("a") .. f(1) .. f({ 1 })]] },
{ "14 nil is left", "refused", [[
local function f(value)
	--: is(value, Optional(OneOf(String, Number)))
	local text
	if type(value) == "string" then
		text = value
	elseif type(value) == "number" then
		text = "a number"
	end
	return text:upper()
end
return f("a") .. f(nil)]] },
{ "14 the kinds of a value that callers choose", "refused", [[
local function f(value)
	local text
	if type(value) == "string" then
		text = "a"
	elseif type(value) == "number" then
		text = "b"
	end
	return text:upper()
end
return f("a") .. f(true)]] },
{ "14 the case changes between two tests", "refused", [[
--: Key = { kind = "key", key = String }
--: Scroll = { kind = "scroll", distance = Number }
--: Event = OneOf(Key, Scroll)
--: Box = { event = Event }
local function f(box)
	--: is(box, Box)
	local function change()
		box.event = { kind = "key", key = "b" }
		return false
	end
	local text
	if box.event.kind == "key" then
		text = "a"
	elseif change() then
		text = "b"
	elseif box.event.kind == "scroll" then
		text = "c"
	end
	return text:upper()
end
return f({ event = { kind = "scroll", distance = 1 } })]] },
{ "14 a captured case changes between two tests", "refused", [[
--: Key = { kind = "key", key = String }
--: Scroll = { kind = "scroll", distance = Number }
--: Event = OneOf(Key, Scroll)
local function f(event)
	--: is(event, Event)
	local function change()
		event = { kind = "key", key = "b" }
		return false
	end
	local text
	if event.kind == "key" then
		text = "a"
	elseif change() then
		text = "b"
	elseif event.kind == "scroll" then
		text = "c"
	end
	return text:upper()
end
return f({ kind = "key", key = "a" }) .. f({ kind = "scroll", distance = 1 })]] },
{ "14 the same case twice", "refused", [[
--: Key = { kind = "key", key = String }
--: Scroll = { kind = "scroll", distance = Number }
--: Event = OneOf(Key, Scroll)
local function f(event)
	--: is(event, Event)
	local text = nil
	if event.kind == "key" then
		text = "a"
	elseif event.kind == "key" then
		text = "b"
	end
	return text:upper()
end
return f({ kind = "key", key = "a" }) .. f({ kind = "scroll", distance = 1 })]] },
{ "14 a test that is only half about the case", "refused", [[
--: Key = { kind = "key", key = String }
--: Scroll = { kind = "scroll", distance = Number }
--: Event = OneOf(Key, Scroll)
local function f(event, flag)
	--: is(event, Event)
	local text = nil
	if event.kind == "key" and flag then
		text = "a"
	elseif event.kind == "scroll" then
		text = "b"
	end
	return text:upper()
end
return f({ kind = "key", key = "a" }, false)]] },
}
