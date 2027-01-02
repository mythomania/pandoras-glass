-- Programs written to get past the checker: { name, outcome, source }. source: of main.lua, or { main, [module] }.
-- outcome: "refused", or "passes", for good programs that are easily refused; or "hole": accepted although it uses a value as the wrong kind.
local REPOSITORY = [==[
local Repository = {} --: is_interface(Repository(T))
function Repository.add(item)
	--: is(item, T)
	--: returns(Number)
end
function Repository.get(id)
	--: is(id, Number)
	--: returns(Optional(T))
end
Repository.label = {} --: is_interface_field(Repository.label, String)
Repository.first = {} --: is_interface_field(Repository.first, Optional(T))
local M = { Repository = Repository }
function M.memory_repository(label)
	--: is(label, String)
	--: returns(Repository(T))
	local items = {} --: is(items, List(T))
	return { label = label, first = nil,
		add = function(item) items[#items + 1] = item return #items end,
		get = function(id) return items[id] end }
end
return M
]==]
local USES_REPOSITORY = [==[
local r = require("repo")
--: Song = { name = String }
--: Film = { title = String }
]==]
local function with_repository(code) return { repo = REPOSITORY, main = USES_REPOSITORY .. code } end

local STORE = [==[
--: Song = { name = String }
--: Film = { title = String }
local Store = {} --: is_interface(Store(T))
function Store.put(item)
	--: is(item, T)
	--: returns()
end
function Store.take()
	--: returns(Optional(T))
end
]==]
local function with_store(name, wanted, code) return { "102 interface with a type parameter: " .. name, wanted, STORE .. code } end

local STORES_MODULE = [==[
local M = {}
local Store = {} --: is_interface(Store(T))
function Store.put(item)
	--: is(item, T)
	--: returns()
end
function Store.take()
	--: returns(Optional(T))
end
M.Store = Store
function M.memory()
	--: returns(Store(T))
	local items = {} --: is(items, List(T))
	return { put = function(item) items[#items + 1] = item end, take = function() return items[#items] end }
end
return M
]==]
local SHARED_STORE_MODULE = [==[
local stores = require("stores")
local M = {}
M.shared = stores.memory()
return M
]==]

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
{ "pcall gives nil", "refused", "local _, x = pcall(function() error('x') return 1 end) return x + 1" },
{ "pcall undoes nothing", "refused", [[
local x = { y = 1 }
pcall(function() x.y = nil error("a") end)
return x.y + 1]] },
{ "assigned in pcall", "refused", [[
local x = 1
pcall(function() x = nil error("a") end)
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
pcall(function()
	local t = {}
	kept = function() return t.x + 1 end
	if #"a" == 1 then error("a") end
	t.x = 1
	return 1
end)
if kept then return kept() end]] },
{ "the same by an error of the library", "refused", [[
local kept
pcall(function()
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
{ "an instance as a list, with fields", "refused", [[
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
local function shout(x)
	--: is(x, Song)
	--: returns(String)
	return x.name:upper()
end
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
local function get()
	--: returns(Function({ Song }, { String }))
	return function(x) return x.name end
end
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
local function new()
	--: returns(Song)
	return { name = "a" }
end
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
{ "4 a format that isn't known", "refused", "local function f(s)\n\t--: is(s, String)\n\t--: returns(String)\n\treturn s:format('a')\nend\nreturn f('%d')" },
{ "4 formats", "passes", "return ('%s %d%% %q %-5.2f %x %c'):format(nil, 1, 'a', 2, 3, 65)" },
{ "4 concat beyond the list, which ends with an error like one at a gap", "passes", "return table.concat({ 'a' }, ',', 1, 3)" },
{ "3 a definition that uses itself", "passes", "local M = {}\nfunction M.f(n) if n > 0 then return M.f(n - 1) end return n end\nM.g = function(n) if n > 0 then return M.g(n - 1) end return n end\nreturn M.f(2) + M.g(2)" },
{ "3 a method that uses itself", "passes", "local C = {}\nC.__index = C\nfunction C:f(n) if n > 0 then return self:f(n - 1) end return n end\nreturn setmetatable({}, C):f(2) + 1" },
{ "1 what a method takes is written behind it", "passes", [[
--: Song = { name = String }
local C = {}
C.__index = C
function C:play(song)
	--: is(song, Song)
	--: returns(String)
	return song.name
end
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
function M.b()
	--: returns(Number)
	return "x"
end
return M.a()]] },
{ "5 stated functions in any order", "passes", [[
--: Song = { name = String }
local M = {}
function M.a(song)
	--: is(song, Song)
	--: returns(String)
	return M.b(song)
end
function M.b(song)
	--: is(song, Song)
	--: returns(String)
	return song.name
end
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
function M.f(x)
	--: is(x, Number)
	--: returns(Number)
	return x
end
local function g(x)
	--: is(x, String)
	--: returns(String)
	return x
end
return M.f(1) + #g("a")]] },
{ "8 is_function, called with something else", "refused", [[
local function g(x)
	--: is(x, Number)
	--: returns(Number)
	return x
end
return g("a")]] },
{ "8 is_function, for a function that gives something else", "refused", [[
local function g(x)
	--: is(x, Number)
	--: returns(Number)
	return "a"
end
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
{ "9 harmless functions between", "refused", [[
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
{ "9 kept through a loop", "refused", [[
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
{ "9 gsub with a text", "refused", [[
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
{ "9 sort without a function", "refused", [[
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
{ "9 cleared by the function of pcall", "refused", [[
local M = {}
--: Album = { title = String, next = Optional(Album) }; Song = { album = Optional(Album), other = Optional(Album), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
function M.f(song, more, list, names) --: is(song, Song); is(more, Song); is(list, List(String)); is(names, Map(String, String))
if song.album then
	pcall(function() song.album = nil return 1 end)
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
{ "9 a field of a record, and a map that is assigned", "refused", [[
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
{ "9 map: a function after it", "passes", [[
local key = "a"
local t = {}
t[key] = function(x) return x end
function t.f(x) return x end
return t]] },
{ "9 map: functions as items", "refused", [[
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
	--: is(..., Item)
	--: returns(Number)
	local n = 0
	for _, v in ipairs({ ... }) do n = n + v.size end
	return n
end
return f({ size = 1 }, { size = 2 })]] },
{ "12 a wrong value among a stated Rest", "refused", [[
--: Item = { size = Number }
local function f(...)
	--: is(..., Item)
	--: returns(Number)
	local n = 0
	for _, v in ipairs({ ... }) do n = n + v.size end
	return n
end
return f({ size = 1 }, 2)]] },
{ "12 nil among a stated Rest", "refused", [[
--: Item = { size = Number }
local function f(...)
	--: is(..., Item)
	--: returns(Number)
	local n = 0
	for _, v in ipairs({ ... }) do n = n + v.size end
	return n
end
return f({ size = 1 }, nil)]] },
{ "12 a stated Rest that the function contradicts", "refused", [[
local function f(...)
	--: is(..., Number)
	--: returns(Optional(String))
	local b = ...
	return b and b:upper()
end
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
	--: is(..., Number)
	--: returns(Number)
	local sum = 0
	for _, value in ipairs({ ... }) do
		sum = sum + value
	end
	return sum
end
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
{ "15 no result where the type says Optional", "refused", [[
local function none() end
local f = none --: is(f, Function({}, { Optional(Number) }))
local s = tostring(f())]] },
{ "15 a result more than the type says, passed on", "refused", [[
local bad = function()
	--: returns(Number)
	return 1, 2
end
local function h(a, b) --: is(a, Number); is(b, Optional(String))
	if b then b:upper() end
end
h(bad())]] },
{ "15 a result more than the type says, in a list", "refused", [[
local bad = function()
	--: returns(Number)
	return 1, "a"
end
local list = { bad() } --: is(list, List(Number))]] },
{ "15 a result more than is_function says", "refused", [[
local function f()
	--: returns(Number)
	return 1, "a"
end
local t = { f() } --: is(t, List(Number))]] },
{ "15 what a function without results gives", "refused", [[
--: T = { f = Function({}, {}) }
local t = { f = function() return "a" end } --: is(t, T)
local s = tonumber(5, t.f())]] },
{ "15 how many arguments a call gives isn't known", "refused", [[
local function h(cb)
	return ("a"):byte(cb())
end
h(function() return 1, "a" end)]] },
{ "15 tostring without an argument, as a value", "refused", [[
local function g(f) return f() end
local s = g(tostring)]] },
{ "15 a type for type() without a parameter", "refused", [[
local f = type --: is(f, Function({}, { String }))
local s = f()]] },
{ "15 a type for type() with an optional parameter", "refused", [[
local f = type --: is(f, Function({ Optional(Number) }, { String }))
local s = f()]] },
{ "15 table.insert with one argument, as a value", "refused", [[
local t = {} --: is(t, List(Number))
local function g(f) f(t) end
g(table.insert)]] },
{ "15 table.insert with four arguments, as a value", "refused", [[
local t = {} --: is(t, List(Number))
local function h(k) k(t, 1, 3, 3) end
h(table.insert)]] },
{ "15 table.insert with all results of a call", "refused", [[
local t = {} --: is(t, List(Number))
local f = function()
	--: returns(Number)
	return 1, 2, 3
end
table.insert(t, f())]] },
{ "15 assert without an argument, as a value", "refused", [[
local function g(f) f() end
g(assert)]] },
{ "15 two results or none", "refused", [[
local function f(x) --: is(x, Boolean)
	if x then return 1, 2 end
end
local s = tostring(f(false))]] },
{ "15 string.byte beyond the end gives nothing", "refused", [[
local s = tostring((""):byte())]] },
{ "15 table.remove of an empty list gives nothing", "refused", [[
local t = {} --: is(t, List(Number))
local s = tostring(table.remove(t))]] },
{ "15 an argument more than the type says", "refused", [[
local f = function(a, b) --: is(a, Number); is(b, Optional(String))
	if b then b:upper() end
end --: is(f, Function({ Number }, {}))
local function two() return 1, 2 end
f(two())]] },
{ "15 an argument more than the type says, through a parameter", "refused", [[
local f = function(a, b) --: is(a, Number); is(b, Optional(String))
	if b then b:upper() end
end --: is(f, Function({ Number }, {}))
local function g(k) k(1, 2) end
g(f)]] },
{ "15 an argument more than the type says, through another type", "refused", [[
local f = function(a, b) --: is(a, Number); is(b, Optional(String))
	if b then b:upper() end
end --: is(f, Function({ Number }, {}))
local g = f --: is(g, Function({ Number, Number }, {}))
g(1, 2)]] },
{ "15 the iterator of pairs, called at the end", "refused", [[
local f, s, c = pairs({ a = 1 })
local k, v = f(s, "a")
local x = v + 1]] },
{ "15 the iterator of ipairs, called at the end", "refused", [[
local f, s, c = ipairs({ 1 })
local k, v = f(s, 1)
local x = v + 1]] },
{ "15 the iterator of ipairs gives nothing at the end", "refused", [[
local f, s, c = ipairs({ 1 })
local x = tostring(f(s, 1))]] },
{ "15 tonumber of no value", "refused", [[
local function none() end
local x = tonumber(none())]] },
{ "15 results through a function that calls itself", "passes", [[
local function a(x) --: is(x, Number)
	if x > 3 then return 1, "a" end
	return a(x + 1)
end
local f = a --: is(f, Function({ Number }, { Number, String }))
local n, s = f(1)
s:upper()]] },
{ "15 a result too many through a function that calls itself", "refused", [[
local function a(x) --: is(x, Number)
	if x > 3 then return 1, "a", 3 end
	return a(x + 1)
end
local f = a --: is(f, Function({ Number }, { Number, String }))
local l = { f(1) }]] },
{ "15 the results of a call returned", "passes", [[
local function thru(cb) return cb() end
local f = function()
	--: returns(Number)
	return thru(function() return 1 end)
end
local l = { f() } --: is(l, List(Number))]] },
{ "15 a result too many through a call that is returned", "refused", [[
local function thru(cb) return cb() end
local f = function()
	--: returns(Number)
	return thru(function() return 1, "a" end)
end
local l = { f() } --: is(l, List(Number))]] },
{ "15 a result too many from a parameter", "refused", [[
local function use(cb)
	local f = function()
		--: returns(Number)
		return cb()
	end
	return { f() }
end
for _, x in ipairs(use(function() return 1, "a" end)) do local y = x + 1 end]] },
{ "15 gsub gives two results", "refused", [[
local f = function(s)
	--: is(s, String)
	--: returns(String)
	return s:gsub("a", "b")
end
local l = { f("a") } --: is(l, List(String))]] },
{ "15 a function without results as one with", "refused", [[
local function run(go)
	--: is(go, Function({}, {}))
	--: returns()
	return go()
end
local f = function()
	--: returns()
	return run(function() return "a" end)
end
local g = f --: is(g, Function({}, { Number }))
local x = g() + 1]] },
{ "15 a function whose results nobody uses", "passes", [[
local f = function()
	--: returns(String)
	return "a"
end
local g = f --: is(g, Function({}, {}))
g()]] },
{ "15 returns() on a function that returns something", "refused", [[
local f = function()
	--: returns()
	return "a"
end
f()]] },
{ "15 returns() on a function that returns something on one path", "refused", [[
local f = function(is_late)
	--: is(is_late, Boolean)
	--: returns()
	if is_late then return 1 end
end
f(true)]] },
{ "15 returns() on a function that hands on what a call gives", "refused", [[
local function count()
	--: returns(Number)
	return 1
end
local f = function()
	--: returns()
	return count()
end
f()]] },
{ "15 returns() on a function that gives a second result", "refused", [[
local f = function()
	--: returns()
	return nil, "a"
end
f()]] },
{ "15 returns() on a function that returns nil", "passes", [[
local f = function(is_late)
	--: is(is_late, Boolean)
	--: returns()
	if is_late then return nil end
	return
end
f(true)]] },
{ "15 returns() on a function that ends in calls of such functions", "passes", [[
local function go_on(count, done)
	--: is(count, Number); is(done, Function({}, {}))
	--: returns()
	if count == 0 then return done() end
	return go_on(count - 1, done)
end
go_on(100000, function() end)]] },
{ "15 tonumber where it could get a base", "refused", [[
local function map(list, f) --: is(list, List(String)); is(f, Function({ String }, { Optional(Number) }))
	for _, x in ipairs(list) do f(x) end
end
map({ "1" }, tonumber)
map({ "1" }, |x| -> tonumber(x))]] },
{ "15 a function that ignores an argument", "passes", [[
local f = function(a)
	--: is(a, Number)
	--: returns(Number)
	return a + 1
end
local g = f --: is(g, Function({ Number, String }, { Number }))
g(1, "a")]] },
{ "15 a table as a format", "refused", [[
local s = string.format({})]] },
{ "15 a table as what ipairs hands over", "refused", [[
local f = pairs({}) local s = f({})]] },
{ "15 table.concat with all results of a call", "refused", [[
local function w() return "a", "b" end
local s = table.concat({ 1, 2 }, w())]] },
{ "15 table.insert with exactly the results of a call", "passes", [[
local function w() return 1, 2 end
local t = {} --: is(t, List(Number))
table.insert(t, w())
table.insert(t, 5)
local x = table.concat(t, ("a"):upper())]] },
{ "15 tonumber of a table with a base", "refused", [[
return tonumber({}, 16)]] },
{ "16 a table used as a whole in one branch", "refused", [[
local t = {}
if #"a" == 2 then
	t.x = 1
	local s = { t }
end
return t.x + 1]] },
{ "16 the same, handed on afterwards", "refused", [[
local t = {}
if #"a" == 2 then
	t.x = 1
	local s = { t }
end
local list = { t }
for _, one in ipairs(list) do
	local y = one.x + 1
end]] },
{ "16 the same in a loop that ends early", "refused", [[
local t = {}
repeat
	if #"a" == 1 then break end
	t.x = 1
until tostring(t) == ""
return t.x + 1]] },
{ "16 a table used as a whole in both branches", "passes", [[
local t = {}
if #"a" == 2 then
	t.x = 1
	local s = { t }
else
	t.x = 2
end
return t.x + 1]] },
{ "16 a table made after an early return", "passes", [[
local function make(n) --: is(n, Number)
	if n < 0 then return nil end
	local file = {}
	file.size = n
	function file.close() return n end
	return file
end
local file = make(1)
if file then return file.close() + file.size end]] },
{ "16 an item after a computed key", "refused", [[
local k = 1
local xs = { [k] = "a", { 1 } } --: is(xs, List(String))]] },
{ "16 a named entry after a computed key", "refused", [[
local k = "k"
local xs = { [k] = "a", x = 1 } --: is(xs, Map(String, String))]] },
{ "16 next in a loop", "passes", [[
local sum, m = 0, { a = 1 } --: is(m, Map(String, Number))
for key, value in next, m do
	sum += value + #key
end
return sum]] },
{ "16 a method with an argument more than its type says", "refused", [[
local C = {}
C.__index = C
--: Two = { go = Method({ Number }, {}) }
function C.new() return setmetatable({}, C) end
function C:go(a, b) --: is(a, Number); is(b, Optional(String))
	if b then local x = b:upper() end
end
--: extends(C, Two)
local function use(t, f) --: is(t, Two)
	t:go(f())
end
use(C.new(), function() return 1, 2 end)]] },
{ "16 a method with a result more than its type says", "refused", [[
local C = {}
C.__index = C
--: Two = { go = Method({}, { Number }) }
function C.new() return setmetatable({}, C) end
function C:go() return 1, "a" end
--: extends(C, Two)
local function use(t) --: is(t, Two)
	local l = { t:go() } --: is(l, List(Number))
end
use(C.new())]] },
{ "16 a method without the result that may be nil", "refused", [[
local C = {}
C.__index = C
--: Two = { go = Method({}, { Optional(Number) }) }
function C.new() return setmetatable({}, C) end
function C:go() end
--: extends(C, Two)
local function use(t) --: is(t, Two)
	local l = tostring(t:go())
end
use(C.new())]] },
{ "16 what a method without results gives", "refused", [[
local C = {}
C.__index = C
--: Two = { go = Method({}, {}) }
function C.new() return setmetatable({}, C) end
function C:go() return 5 end
--: extends(C, Two)
local function use(t, s) --: is(t, Two); is(s, String)
	local l = s:sub(1, t:go())
end
use(C.new(), "a")]] },
{ "16 is on a field of a type", "refused", [[
--: Song = { name = String }
--: is(Song.name, Number)]] },
{ "16 the iterator of ipairs, given something else", "refused", [[
local f, list = ipairs({ 1 })
f(list, "a")]] },
{ "16 a loop over a table in a circle of its functions", "refused", [[
local M = {}
local function all()
	for _, f in pairs(M) do return f + 1 end
end
function M.f() return all end
all()]] },
{ "17 two functions in a OneOf", "refused", [[
--: A = OneOf(Function({}, {}), Function({ String }, {}))]] },
{ "17 a list and a map in a OneOf", "refused", [[
--: A = OneOf(List(String), Map(String, Number))]] },
{ "17 a list, a function and tables with a tag in a OneOf", "refused", [[
--: B = { kind = "b", x = Number }
--: C = { kind = "c", y = Number }
--: A = OneOf(List(String), Function({}, {}), B, C, Number)
local function f(a) --: is(a, A)
	if type(a) == "number" then return a + 1 end
	return nil
end
return f(1), f({ kind = "b", x = 1 })]] },
{ "17 two cases with the same tag", "refused", [[
--: B = { kind = "b", x = Number }
--: C = { kind = "b", y = Number }
--: A = OneOf(B, C)]] },
{ "17 a circle of OneOfs with two lists", "refused", [[
--: A = OneOf(C, List(A), {})
--: C = OneOf(String, List(C))]] },
{ "17 the wrong number of types", "refused", [[
--: A = { a = List(String, Number) }
--: B = { b = Map(String) }
--: C = { c = Optional() }]] },
{ "17 a type with other keys than names", "refused", [[
--: A = { ["a".."b"] = Number }
--: B = { [1] = Number }
--: C = { [true] = Number }]] },
{ "17 a type with a key in brackets", "passes", [[
--: A = { ["a b"] = Number }
local a = { ["a b"] = 1 } --: is(a, A)
return a["a b"] + 1]] },
{ "17 a type with items", "refused", [[
--: A = { Number, String }
local a = { 1, "a" } --: is(a, A)
return a[1] + 1, a[2]:upper(), a[2] + 1]] },
{ "17 values where types belong", "refused", [[
--: A = { false }
--: B = { 5 }
--: C = { ("a")() }
--: D = { a.b() }]] },
{ "17 a capture after a set with a bracket", "refused", [[
local a, b = ("x]y"):match("([]x])()")
if a and b then return b + 1, a:upper(), a + 1 end]] },
{ "17 a capture after a set without some characters", "refused", [==[
local a, b = ("x]y"):match("[^]x]()([%]]+)")
if a and b then return a + 1, b:upper(), b + 1 end]==] },
{ "17 captures inside of sets and after a percent sign", "refused", [[
local a, b = ("x(y"):match("[()]()%((%b())")
if a and b then return a + 1, b:upper(), b + 1 end]] },
{ "17 a frontier and a set with a range", "refused", [[
local a, b = ("x(y"):match("%f[(]()[a-z(]*()")
if a and b then return a + 1, b + 1, b:upper() end]] },
{ "17 the whole match", "refused", [[
local a = ("x"):match("x")
if a then return a:upper(), a + 1 end]] },
{ "17 string.find as a value", "refused", [[
local find = string.find
local a, b, c = find("abc", "(b)", 1, true)
if a and b then a = a + b end
find(1, "a")
find("a", 1)
find("a", "a", "a")
find("a", "a", 1, 1)
return c:upper()]] },
{ "17 string.gmatch as a value", "refused", [[
local gmatch = string.gmatch
for a in gmatch("abc", "%a") do local x = a .. "b" end
for a in gmatch("abc", 1) do end
for a in gmatch(1, "a") do end
local f = gmatch("a", "a")
f(1, 2)]] },
{ "17 string.match as a value", "refused", [[
local match = string.match
local a = match("abc", "%a", 1)
if a then a = a .. "b" end
match("abc", "a", "b")]] },
{ "17 string.gsub as a value", "refused", [[
local gsub = string.gsub
local a, n = gsub("abc", "%a", "b", 1)
a = a:upper() n = n + 1
a = gsub("abc", "a", { a = 1 })
gsub("abc", "a", { a = true })
gsub("abc", "a", "b", "c")]] },
{ "17 assert gives all that it gets", "refused", [[
local a, b, c = assert(1, "a", nil)
a = a + 1 b = b:upper()
return b + 1]] },
{ "17 assert with something that may be nil", "passes", [[
local function f(x) --: is(x, Optional(String))
	local y = assert(x, "none")
	return y:upper()
end
return f("a")]] },
{ "17 assert as a value", "refused", [[
local check = assert
local function f(x) --: is(x, Optional(String))
	return check(x):upper(), check(x) + 1
end
return f("a")]] },
{ "17 tonumber with a base", "refused", [[
local function f(base) --: is(base, Optional(Number))
	return tonumber("12", base)
end
return f(8) + 1]] },
{ "17 setmetatable of something else", "refused", [[
local t = setmetatable({}, {})
local s = setmetatable("a", {})]] },
{ "17 table.move into a list that was tested", "refused", [[
local function f(from, to) --: is(from, List(Number)); is(to, List(Number))
	if to[1] then
		table.move(from, 1, 1, 1, to)
		return to[1] + 1
	end
	return 0
end
return f({}, { 1 })]] },
{ "17 table.move gives the list that it fills", "refused", [[
local b = table.move({ 1 }, 1, 1, 2, {})
local x = b[1]
if x then return x + 1, x:upper() end]] },
{ "17 table.remove and a list that was tested", "refused", [[
local function f(to) --: is(to, List(Number))
	if to[1] then
		table.remove(to, 1)
		return to[1] + 1
	end
	return 0
end
return f({ 1 })]] },
{ "17 table.sort and a list that was tested", "refused", [[
local function f(to) --: is(to, List(Number))
	if to[1] then
		table.sort(to, |a, b| -> a > b)
		return to[1] + 1
	end
	return 0
end
return f({ 1 })]] },
{ "17 table.insert and a list that was tested", "refused", [[
local function f(to) --: is(to, List(Number))
	if to[1] then
		table.insert(to, 1, 5)
		return to[1] + 1
	end
	return 0
end
return f({ 1 })]] },
{ "17 a function that changes a list while it is sorted", "refused", [[
local function f(to, other) --: is(to, List(Number)); is(other, { x = Optional(Number) })
	if other.x then
		table.sort(to, function(a, b) other.x = nil return a < b end)
		return other.x + 1
	end
	return 0
end
return f({ 1, 2 }, { x = 1 })]] },
{ "17 what isn't there", "refused", [[
rawget({}, 1)
rawset({}, 1, 2)
rawequal(1, 2)
pcall(print)
xpcall(print)
select(1, 2)]] },
{ "17 a type that is only fitting with a method", "refused", [[
--: Song = { name = String }
local C = {}
C.__index = C
function C.new() return setmetatable({ x = 1 }, C) end
function C:play() end
function C:stop() end
local function f(a) a:play() a:stop() end
local function g(b) return b.name, b.x end
local function h(c) return c.x end
f(C.new())]] },
{ "17 a parameter with a field that no type has", "refused", [[
--: Song = { name = String, seconds = Number }
--: Album = { title = String }
local function f(a) return a.name, a.secnds end
local function g(a) return a.titel end
local function h(a) return a.zzz end
return f, g, h]] },
{ "17 a parameter with the tag of some cases", "refused", [[
--: B = { kind = "b", x = Number }
--: C = { kind = "c", y = Number }
--: A = OneOf(B, C)
local function f(a) return a.kind == "b" and a.x end
local function g(a) return a.x end
return f, g]] },
{ "17 further parameters with fields", "refused", [[
local function f(...)
	local a = ...
	return a.name
end
return f]] },
{ "17 a parameter that is only used by another function", "passes", [[
--: Song = { name = String }
local function name(song) --: is(song, Song)
	return song.name
end
local function f(a) return name(a) end
local function g(list) for _, one in ipairs(list) do name(one) end end
f({ name = "a" })
g({ { name = "a" } })]] },
{ "17 a parameter with fields in a function inside", "refused", [[
local function f(a)
	return function() return a.name end
end
return f]] },
{ "17 a parameter with a called field at its end", "refused", [[
local function f(a) return a.name end
local function g(a) a.go() end
local function h(a) return a() .. a().x end
return f, g, h]] },
{ "17 an assignment with an optional chain", "refused", [[
local t = {} --: is(t, Map(String, Number))
local key = "a"
t[key] += 1]] },
{ "17 a map that is made with += alone", "refused", [[
local function f(key) --: is(key, String)
	local t = { a = 1 }
	t[key] += 1
	return t.a + 1
end
return f("a")]] },
{ "17 a map that is made with a computed key", "refused", [[
local function f(key) --: is(key, String)
	local t = { a = 1 }
	t[key] = 1
	return t.a + 1
end
return f("a")]] },
{ "17 a local captured by the target of a function", "refused", [[
local M = { x = 1 }
local function f() function M.g() return 1 end end
M = { x = 2 }
f()
return M.g() + 1]] },
{ "17 two functions assigned at once", "refused", [[
local f, g
local function h() return f() end
f, g = function() return 1 end, function() return 2 end
return h() + g(), f():upper()]] },
{ "17 a function and something else assigned at once", "refused", [[
local f, g
local function h() return f() end
f, g = function() return "a" end, 1
return h() + g]] },
{ "17 a late function without the others", "refused", [[
local f, g
local function h() return f() end
f, g = 1, 2
return h()]] },
{ "17 the first of two definitions", "refused", [[
local M = {}
local function f() return M.g() end
function M.g() return 1 end
function M.g() return "a" end
return f() + 1]] },
{ "17 paths with keys that change", "refused", [[
local function f(t, k) --: is(t, Map(String, Number)); is(k, String)
	if t[k] then
		local x = t[k] + 1
		k = "b"
		return t[k] + 1
	end
end
return f({}, "a")]] },
{ "17 paths with keys that functions change", "refused", [[
local function f(t, k) --: is(t, Map(String, Number)); is(k, String)
	local function next_one() k = k .. "b" end
	if t[k] then
		next_one()
		return t[k] + 1
	end
end
return f({ a = 1 }, "a")]] },
{ "17 paths through two keys", "refused", [[
local function f(t, k, l) --: is(t, Map(String, Map(String, Number))); is(k, String); is(l, String)
	if t[k] and t[k][l] and t[l] then
		local x = t[k][l] + 1
		t[l][k] = 5
		x = t[k][l] + 1
		t[l] = {}
		x = t[k][l] + 1
	end
end
return f({}, "a", "b")]] },
{ "17 a list doesn't change the fields of a record", "passes", [[
--: Song = { name = Optional(String), list = List(String) }
local function f(song, i) --: is(song, Song); is(i, Number)
	if song.name then
		song.list[i] = "a"
		return song.name:upper()
	end
end
return f({ list = {} }, 1)]] },
{ "17 a computed key can be that of a map's field", "refused", [[
local function f(m, k) --: is(m, Map(String, Number)); is(k, String)
	if m.name then
		m[k] = nil
		return m.name + 1
	end
end
return f({ name = 1 }, "name")]] },
{ "17 a computed number and a key that is a name", "refused", [[
local function f(m, k, i) --: is(m, Map(OneOf(String, Number), Number)); is(k, String); is(i, Number)
	if m.name and m[1] then
		m[i] = nil
		local x = m.name + 1
		return m[1] + 1
	end
end
return f({ name = 1 }, "name", 1)]] },
{ "17 what may be nil, optional once more", "refused", [[
local function f(x) --: is(x, Optional(Optional(String)))
	if x == nil then return nil end
	return x:upper()
end
local a = f(nil)
return f("a"):upper()]] },
{ "17 one function given to two types with other results", "refused", [[
local function go(f)
	local g = function()
		--: returns(String, Optional(String))
		return f()
	end
	--: is(g, Function({}, { String }))
	return g
end
go(function() return "a", "b" end)]] },
{ "17 the third result through a function", "refused", [[
local function go(f)
	local g = function() return f() end
	local a, b, c = g()
	return c
end
local x = go(function() return 1, 2, "a" end) .. "b"
return go(function() return 1, 2, 3 end):upper()]] },
{ "17 the second result of a parameter in a function inside", "refused", [[
local function go(f)
	local function g() return f() end
	local function h() local a, b = g() return b end
	local x = h() + 1
	return h():upper()
end
return go(function() return 1, 2 end)]] },
{ "17 a function that makes generic ones", "refused", [[
local function make()
	local M = {}
	function M.id(x) return x end
	return M
end
local m = make()
local a, b = m.id(1) + 1, m.id("a"):upper()
return m.id("a") + 1]] },
{ "17 a generic function in one that keeps its parameter", "refused", [[
local function make(first)
	local M = {}
	function M.pair(x) return first, x end
	return M
end
local m, n = make(1), make("a")
local a, b = m.pair("b")
local c, d = n.pair(1)
local e = a + 1 .. b .. c .. d + 1
return c + 1]] },
{ "17 lists with items of a generic type", "refused", [[
local function wrap(x) return { { x }, first = nil } end
local a, b = wrap(1), wrap("a")
local c = b[1][1]
return a[1][1] + 1, c:upper(), c + 1]] },
{ "17 a class that a function makes", "refused", [[
local function make(value)
	local C = {}
	C.__index = C
	function C.new() return setmetatable({ x = value }, C) end
	function C:get() return self.x end
	return C
end
local A, B = make(1), make("a")
local a, b = A.new(), B.new()
return a:get() + 1, b:get():upper(), b:get() + 1]] },
{ "17 a string or a number, tested", "refused", [[
local function f(x) --: is(x, OneOf("left", "right", Number))
	if type(x) == "string" then return x:upper() end
	return x + 1, x:upper()
end
return f("left"), f(1), f("up")]] },
{ "17 a literal where one of two strings belongs", "refused", [[
local side = "left" --: is(side, OneOf("left", "right"))
side = "right"
side = "up"]] },
{ "17 a table literal for one of many cases", "refused", [[
--: Song = { name = String }
local function f(x) --: is(x, OneOf(Song, Number))
	return type(x) == "table" and x.name
end
return f({ name = "a" }), f(1), f({ nmae = "a" })]] },
{ "17 an instance for one of many cases", "refused", [[
--: Song = { name = String }
local C = {}
C.__index = C
function C.new() return setmetatable({ name = "a" }, C) end
local function f(x) --: is(x, OneOf(Song, Number))
	return x
end
return f(C.new())]] },
{ "17 a method called on one of two classes", "refused", [[
local A = {}
A.__index = A
function A.new() return setmetatable({ kind = "a", x = 1 }, A) end
function A:get() return self.x end
local s = A.new()
s.x = 2
s.kind = "b"
return s:get() + 1, s:got()]] },
{ "17 a list of numbers as a sorted one", "refused", [[
local t = { 3, 1 }
table.sort(t)
local s = { "b", 1 }
table.sort(s)
local u = { {}, {} }
table.sort(u)]] },
{ "17 comparing what a function is given", "refused", [[
local function less(a, b) return a < b end
return less(1, 2), less("a", "b"), less(1, "b"), less({}, {})]] },
{ "17 concat of what a function is given", "refused", [[
local function both(a, b) return a .. b end
return both(1, "a"), both("a", nil)]] },
{ "17 a callback with parameters that aren't used", "refused", [[
local function go(f) --: is(f, Function({ Number, String }, {}))
	f(1, "a")
end
go(function() end)
go(function(a) local x = a + 1 end)
go(function(a, b, c) if c then local x = c:upper() end end)]] },
{ "17 a library function where another belongs", "refused", [[
local function go(f) --: is(f, Function({ String }, { Optional(String) }))
	return f("a")
end
go(string.upper)
go(tostring)
go(type)
go(string.rep)]] },
{ "17 a function with any arguments for a type", "refused", [[
local function go(f) --: is(f, Function({ Number }, { Number }))
	return f(1)
end
go(function(...) return ... end)
go(math.max)
go(function(...) local a, b = ... return b end)]] },
{ "17 a type with any number of results", "refused", [[
local function go(f) --: is(f, Function({}, { Rest(Number) }))
	local a, b = f()
	return { f() }
end
go(function() return 1, 2 end)
go(function() end)
go(function() return 1, "a" end)]] },
{ "17 any number of results into any number", "refused", [[
local function go(f) --: is(f, Function({}, { Rest(Number) }))
	return { f() }
end
local function words(...) --: is(..., String)
--: returns(Rest(String))
	return ...
end
go(function() return words("a") end)]] },
{ "17 any number of arguments into any number", "refused", [[
local function sum(...) --: is(..., Number)
--: returns(Number)
	return math.max(1, ...)
end
local function go(f) --: is(f, Function({ Rest(String) }, { Number }))
	return f("a")
end
go(sum)]] },
{ "17 a table used before all of its fields", "refused", [[
local t = { a = 1 }
local list = { t }
t.b = 1
return list[1].b]] },
{ "17 a table with items, then handed on", "refused", [[
local t = {}
if #"a" > 0 then t[1] = "a" end
local l = t --: is(l, List(String))
return t[1]:upper()]] },
{ "17 a map with a field that only one branch sets", "refused", [[
local t = {} --: is(t, Map(String, Number))
if #"a" > 1 then t.a = 1 end
return t.a + 1]] },
{ "17 a field that only one branch sets", "refused", [[
local t = {}
if #"a" > 1 then t.a = 1 end
return t.a + 1]] },
{ "17 two fields that aren't set yet", "refused", [[
local t = {}
local function f() return t.a + t.b end
f()
t.a = 1
t.b = 2]] },
{ "17 a number as a key of an instance", "refused", [[
local C = {}
C.__index = C
function C.new() return setmetatable({ n = 0 }, C) end
function C:add(x) self.n = self.n + 1 self[self.n] = x end
function C:first() return self[1] end
local c = C.new()
c:add("a")
local x = c:first()
if x then x = x:upper() end
c[2] = "b"
return c[1] + 1]] },
{ "17 a list of a class and its names", "refused", [[
local C = {}
C.__index = C
function C.new() return setmetatable({ n = 0 }, C) end
local c = C.new()
c[1] = "a"
for i, x in ipairs(c) do local y = x:upper() + i end
for k, v in pairs(c) do end]] },
{ "17 a field that instances don't get", "refused", [[
local C = {}
C.__index = C
function C.new() return setmetatable({ n = 0 }, C) end
function C.other() return setmetatable({ m = 0 }, C) end
function C:sum() return self.n + self.m end
return C.new():sum()]] },
{ "17 a field that only a method sets", "refused", [[
local C = {}
C.__index = C
function C.new() return setmetatable({ n = 0 }, C) end
function C:set() self.m = 1 end
function C:get() return self.m + 1 end
return C.new():get()]] },
{ "17 a table that is a class and a map", "refused", [[
local C = {}
C.__index = C
function C.new() return setmetatable({ n = 0 }, C) end
local function f(k) --: is(k, String)
	C[k] = 1
end
f("a")]] },
{ "17 a map made of a declared table", "refused", [[
--: Song = { name = String }
local song = { name = "a" } --: is(song, Song)
local function f(k) --: is(k, String)
	song[k] = "b"
end
f("a")]] },
{ "17 a map made of a table with functions", "refused", [[
local M = {}
function M.f() end
local function g(k) --: is(k, String)
	M[k] = 1
end
g("a")]] },
{ "17 what is read before a table becomes a map", "refused", [[
local t = { a = 1 }
local function get() return t.a end
local function set(k) --: is(k, String)
	t[k] = "x"
end
set("a")
return get() + 1]] },
{ "17 a field that tells cases apart, changed", "refused", [[
--: B = { kind = "b", x = Number }
--: C = { kind = "c", y = Number }
--: A = OneOf(B, C)
local function f(a) --: is(a, A)
	if a.kind == "b" then a.kind = "c" end
	if a.kind == "b" then a.kind = "b" end
	return a.kind == "c" and a.y or 0
end
return f({ kind = "b", x = 1 })]] },
{ "17 a field that would be read-only", "refused", [[
--: Song = { kind = String }
--: Tagged = { kind = "a" }
local t = { kind = "a" } --: is(t, Tagged)
local s = t --: is(s, Song)
--: extends(Tagged, Song)
s.kind = "b"]] },
{ "17 a declared field that the table defines as a function", "refused", [[
--: Go = { go = Function({}, { Number }) }
local M = {}
function M.go() return 1 end
local g = M --: is(g, Go)
g.go = function() return 2 end
return g.go() + 1]] },
{ "17 a method where a field is meant", "refused", [[
--: Song = { name = Method({}, { String }) }
local function f(s) --: is(s, Song)
	local n = s.name
	return s:name():upper() .. s.name()
end
return f]] },
{ "17 a table bound to a type with a missing field", "refused", [[
--: Song = { name = String, size = Number }
local a = {}
a.name = "a"
--: is(a, Song)
local b = { name = "b" }
b.size = 1
--: is(b, Song)
local c = { name = "c", size = 1, other = 2 } --: is(c, Song)
local d = { name = 1, size = 1 } --: is(d, Song)]] },
{ "17 a table bound twice", "refused", [[
--: Song = { name = String }
--: Other = { name = String }
local a = { name = "a" } --: is(a, Song)
local b = a --: is(b, Other)]] },
{ "17 a list in a declared type", "refused", [[
--: Song = { names = List(String), sizes = Map(String, Number) }
local a = { names = { "a" }, sizes = { a = 1 } } --: is(a, Song)
a.names[2] = "b"
a.sizes.b = 2
a.names[3] = 1
a.sizes.c = "c"
a.names.x = "a"
a.sizes[1] = 1]] },
{ "17 keys of a list and a map", "refused", [==[
local list = { "a" } --: is(list, List(String))
local map = { a = 1 } --: is(map, Map(String, Number))
local x = list["a"]
local y = map[1]
local z = list[{}]]==] },
{ "17 a large table", "refused", [[
local t = { a1 = 1, a2 = 2, a3 = 3, a4 = 4, a5 = 5, a6 = 6 }
return t + 1]] },
{ "17 a number with an ending as a key", "refused", [==[
local t = { "a" }
return t[1]:upper(), t[1.5]]==] },
{ "17 a local that gets another type in a branch", "refused", [[
local x = 1
if #"a" > 0 then x = "a" end
local y = x
if type(y) == "string" then y = y:upper() else y = y + 1 end
return x + 1]] },
{ "17 a table for each round of a loop", "passes", [==[
local list = {}
for i = 1, 3 do
	local t = {}
	t.x = i
	list[i] = t
end
local one = { x = 1 }
for i = 1, 3 do
	one.y = i
	if i == 3 then
		list[i] = one
		break
	end
end
return list[1]]==] },
{ "17 one table for all rounds of a loop", "refused", [[
local list = {}
local one = { x = 1 }
for i = 1, 3 do
	one.y = i
	list[i] = one
end
return list[1] ]] },
{ "17 a field set to what is a map there", "passes", [[
local function f(k) --: is(k, String)
	local M = {}
	M[k] = 1
	M.a = 2
	M.b = "b"
	return M
end
return f("a")]] },
{ "17 two modules that need each other", "refused", { main = [[
local a = require("a")
return a]], a = [[
local b = require("b")
return b]], b = [[
local a = require("a")
return a]] } },
{ "17 a module that needs itself", "refused", { main = [[
local main = require("main")
return main]] } },
{ "17 a module that can't be read", "refused", { main = [[
local a = require("a")
local x = a.b + 1
return 1 + nil]], a = [[
local = 1]] } },
{ "17 errors in three files", "refused", { main = [[
local function f() return require("b") end
local a = require("a")
return a.x + 1, a.x:upper(), 1 + nil, f]], a = [[
local b = require("b")
local x = 1 + {}
return { x = b.y }]], b = [[
local M = {}
M.y = "a"
local z = M.y + 1
return M]] } },
{ "17 a module that is required inside of a function", "refused", { main = [[
local function f(x)
	local a = require("a")
	return a.id(x), a.id(1) + 1
end
return f("a"):upper(), f(1) + 1, f("a") + 1]], a = [[
local M = {}
function M.id(x) return x end
return M]] } },
{ "17 types of another file", "refused", { main = [[
local a = require("a")
local s = { name = "a" } --: is(s, a.Song)
a.play(s)
a.play({ name = 1 })
a.play({ nam = "a" })
local t = s --: is(t, a.Sogn)]], a = [[
--: Song = { name = String }
local M = {}
function M.play(song) --: is(song, Song)
	return song.name
end
return M]] } },
{ "17 a name in an annotation that isn't there", "refused", [[
--: Song = { name = Strng }
--: Album = { song = Sonk }
local function f(a) --: is(a, Albun); is(b, Song)
	return a, c
end
return f, c, String]] },
{ "17 a type declared twice", "refused", [[
--: Song = { name = String }
--: Song = { name = Number }
--: List = { name = Number }
local a = { name = "a" } --: is(a, Song)]] },
{ "18 a function that is only handed on, by name", "passes", [[
local function all(f) f(1) f("a", 2) end
all(tostring)
all(assert)]] },
{ "18 library functions as values with their results", "refused", [[
local tests = { ("a"):find("a") }
local find, match, gmatch = string.find, string.match, string.gmatch
local function use(f) --: is(f, Function({ String, String }, { Optional(Number), Optional(Number), Rest(OneOf(String, Number)) }))
	local a, b, c = f("a", "a")
	return c
end
use(function(a, b) return find(a, b) end)
use(function(a, b) return match(a, b) end)
use(function(a, b) return a, b end)]] },
{ "18 find, as something else", "refused", [[
local function use(f) --: is(f, Function({ String, String }, { Optional(String) }))
	return f("a", "a")
end
use(function(a, b) return (string.find(a, b)) end)]] },
{ "18 find handed on", "refused", [[
local function use(f) --: is(f, Function({ String, Number }, { Optional(Number), Optional(Number), Rest(OneOf(String, Number)) }))
end
use(string.find)]] },
{ "18 match handed on", "refused", [[
local function use(f) --: is(f, Function({ Number, String }, { Rest(OneOf(String, Number)) }))
end
use(string.match)]] },
{ "18 gmatch handed on", "refused", [[
local function use(f) --: is(f, Function({ String, Number }, { Function({}, { Rest(OneOf(String, Number)) }) }))
end
use(string.gmatch)
local function use2(f) --: is(f, Function({ String, String }, { Function({ Number, Number }, { Rest(OneOf(String, Number)) }) }))
end
use2(string.gmatch)
local function use3(f) --: is(f, Function({ String, String }, { Function({ Number, Number }, { Rest(Number) }) }))
end
use3(string.gmatch)]] },
{ "18 all that find gives, from a value", "refused", [[
local function use(f) --: is(f, Function({ String, String, Optional(Number), Optional(Boolean) }, { Optional(Number), Optional(Number), Rest(Number) }))
end
use(string.find)
local function use2(f) --: is(f, Function({ String, String, Optional(Number), Optional(Boolean) }, { Optional(Number), Optional(Number), Rest(String) }))
end
use2(string.find)
local function use3(f) --: is(f, Function({ String, String, Optional(Number), Optional(Boolean) }, { Optional(Number), Optional(Number), Rest(OneOf(String, Number)) }))
end
use3(string.find)
local function use4(f) --: is(f, Function({ String, String, Optional(Number), Boolean }, { Optional(Number) }))
end
use4(string.find)]] },
{ "18 assert handed on", "refused", [[
local function use(f) --: is(f, Function({ Optional(Number), String }, { Number, Rest(String) }))
end
use(assert)
local function use2(f) --: is(f, Function({ Optional(Number), String }, { Number, Rest(Number) }))
end
use2(assert)]] },
{ "18 table.move with other items in its source", "refused", [[
local a, b = {}, {} --: is(a, List(Number)); is(b, List(OneOf(String, Number)))
table.move(a, 1, 2, 3, b)]] },
{ "18 the control of pairs is never nil in the loop", "refused", [[
local f, state, first = pairs({ a = 1 })
local k = f(state, first)
if k then k = k:upper() end
local x = f(state, "a")
return first:upper()]] },
{ "18 a parameter used by type", "refused", [[
local function f(a)
	if type(a) == "string" then return a:upper() end
	if type(a) == "table" then return a.name end
	return a
end
return f("a")]] },
{ "18 a parameter that is a string, a list or a call", "refused", [[
local function f(a) return #a end
local function g(a) for _, x in ipairs(a) do local y = x.name end end
local function h(a) for k, x in pairs(a) do local y = k.name end end
local function i(a) return a().name end
local function j(a) return (a or {}).name end
return f, g, h, i, j]] },
{ "18 a parameter for a type of cases", "refused", [[
--: Song = { kind = "song", name = String, size = Number }
--: Album = { kind = "album", name = String, songs = List(Song) }
--: Any = OneOf(Song, Album)
local function f(a) return a.name end
local function g(a) return a.nmae end
local function h(a) return a.name, a.songz end
return f, g, h]] },
{ "18 more types than can be shown", "refused", [[
--: A1 = { name = String }
--: A2 = { name = String }
--: A3 = { name = String }
--: A4 = { name = String }
--: A5 = { name = String }
local function f(a) return a.name end
return f]] },
{ "18 four types that fit", "refused", [[
--: A1 = { name = String }
--: A2 = { name = String }
--: A3 = { name = String }
--: A4 = { name = String }
local function f(a) return a.name end
return f]] },
{ "18 a parameter with fields that are set", "refused", [[
local function f(a) a.name = "b" end
local function g(a) a.x.y = 1 end
local function h(a, k) a[k].z = 1 end
return f, g, h]] },
{ "18 the last expression of a function uses a parameter", "refused", [[
return |a| -> a.name]] },
{ "18 a function with fields handed to one that wants them", "refused", [[
local function inner(a) return a.name end
local function outer(b) return inner(b), b end
return outer]] },
{ "18 a chain with a key that isn't written there", "refused", [[
local function f(t, k) --: is(t, Optional(Map(String, Number))); is(k, String)
	return t?.[k]
end
local x = f(nil, "a")
return x + 1]] },
{ "18 a captured local and a function that sets it", "passes", [[
local x = nil
local function f() return x end
function x() return 1 end
return f()]] },
{ "18 functions and values assigned together", "refused", [[
local f
local function h() return f(1) end
f = 1, function() end
return h()]] },
{ "18 a function assigned late, in the same block", "passes", [[
local f
local function h() return f() end
do f = function() return 1 end end
return h() + 1]] },
{ "18 a sum assigned to an item before it is a map", "refused", [[
local t = { a = 1, b = 2 }
local function f(k) --: is(k, String)
	t[k] += 1
end
local x = t.a + 1
f("c")
return t.c + 1]] },
{ "18 the third result, of a function that gives any number", "refused", [[
local function go(f)
	local a = { f() }
	local b, c, d = f()
	return b, c, d
end
local a, b, c = go(function() return 1, "a", true end)
return a + 1, b:upper(), c + 1]] },
{ "18 a function that adds arguments", "refused", [[
local function with(f, ...) return f(1, ...) end
return with(function(a, b) return a + b end, 2) + 1, with(function(a, b) return a + b end, "a")]] },
{ "18 a function that takes results apart", "refused", [[
local function rest(a, ...) return ... end
local x = rest(1, 2, "a")
local y, z = rest(1, 2, "a")
return x + 1, z:upper(), y:upper()]] },
{ "18 a class with a table that is given", "refused", [[
local function make(value)
	local C = {}
	C.__index = C
	function C.new(x) return setmetatable({ x = x, v = value }, C) end
	return C
end
local A = make(1)
local a = A.new("a")
a.x = 5
a.y = 1
return a.x:upper(), a.v + 1, a.v:upper()]] },
{ "18 a test in a circle", "refused", [[
local function f(a, n)
	if a then return f(a, n - 1) end
	return n
end
return f(nil, 1) + 1, f(true, 1):upper()]] },
{ "18 one local tested in two ways", "refused", [[
local function f(a) --: is(a, Optional(OneOf(String, Number, Boolean)))
	if a and type(a) ~= "boolean" then
		if type(a) == "number" then return a + 1 end
		return a:upper()
	end
	if a == nil then return 0 end
	return a + 1
end
return f(1)]] },
{ "18 a list of numbers and a key", "refused", [[
local list = {}
for i = 1, 3 do list[i] = i * 2 end
for i in ipairs(list) do local x = list[i] if x then x = x + 1 end end
list[1.5] = 1
list[#list + 1] = "a"
return list[1]:upper()]] },
{ "18 a function that may be given nothing", "refused", [[
local function f(x) --: is(x, Function({ Optional(Number) }, {}))
	x() x(1) x(nil) x("a")
end
f(function() end)
f(function(a) return a + 1 end)]] },
{ "18 a function that gives any number, where one is needed", "refused", [[
local function use(f) --: is(f, Function({}, { Optional(Number) }))
	return f()
end
local function any(...) return ... end
use(function() return any() end)
use(any)
use(function() return any(1, 2) end)
use(function() return (any(1, 2)) end)]] },
{ "18 two instances in a loop", "refused", [[
local C = {}
C.__index = C
function C.new(n) return setmetatable({ n = n, next = nil }, C) end
local last
for i = 1, 3 do
	local c = C.new(i)
	c.next = last
	last = c
end
if last then return last.next.n end]] },
{ "18 a table made again and again that gets a field", "refused", [[
local function make(a)
	local t = {}
	t.a = a
	t.f = function() return t.a, t.b end
	t.b = a
	return t
end
local t, s = make(1), make("a")
return t.a + 1, s.b:upper(), s.b + 1]] },
{ "18 a field set in a function, before the literal has it", "refused", [[
local M = {}
local function set() M.x = 1 end
M.x = nil
set()
return M.x + 1]] },
{ "18 fields of a table that is a list as well", "refused", [[
local t = { "a", "b", n = 2 }
t[3] = "c"
t.n = t.n + 1
for i, x in ipairs(t) do local y = x:upper() end
for k, x in pairs(t) do local y = x:upper() end]] },
{ "18 a record that becomes a list", "refused", [[
local t = { n = 0 }
t[1] = "a"
t[2] = 5
for i, x in ipairs(t) do local y = x:upper() end
return t[1]:upper(), t.n + 1]] },
{ "18 an instance that becomes a list of two kinds", "refused", [[
local C = {}
C.__index = C
function C.new() return setmetatable({ n = 0 }, C) end
function C:add(x, i) self[i] = x end
local c = C.new()
c:add("a", 1)
c:add(1, 2)
c[3] = "b"
c.n = 1
local x = c[1]
return x and x:upper()]] },
{ "18 a class with a list in it", "passes", [[
local C = { "a" }
C.__index = C
function C.new() return setmetatable({ n = 0 }, C) end
return C.new()[1]:upper()]] },
{ "18 a declared list with names", "refused", [[
--: Row = { Number, String }
local r = { 1, "a" } --: is(r, Row)
r[1] = 2
r[2] = 3
r[3] = 1
local i = 1
return r[i], r.x]] },
{ "18 a literal with a tag that changes", "refused", [[
local t = { kind = "a" }
t.kind = "b"
if t.kind == "a" then t.kind = "c" end
local s = { kind = "a" }
if s.kind == "a" then local x = 1 end
s.kind = "b"]] },
{ "18 tags and a field set to the same", "refused", [[
--: B = { kind = "b", x = Number }
--: C = { kind = "c", y = Number }
--: A = OneOf(B, C)
local t = { kind = "b", x = 1 } --: is(t, B)
local a = t --: is(a, A)
t.kind = "b"
if a.kind == "b" then return a.x + 1, a.y else return a.y + 1 end]] },
{ "18 a function defined in a table and called with a colon", "refused", [[
local M = {}
function M.f(self, a) return a end
function M:g(a) return self.f(self, a) end
return M:f(1) + 1, M:g("a"):upper(), M:g("a") + 1]] },
{ "18 a stated table with fields before it", "refused", [[
--: Song = { name = String, go = Optional(Function({}, { Number })), list = List(Number) }
local s = { list = {} }
s.name = "a"
s.go = function() return 1 end
--: is(s, Song)
s.name = nil
s.go = nil
s.go = function() return "a" end]] },
{ "18 a map that is stated", "refused", [[
--: Songs = { all = Map(String, Number) }
local function f(k) --: is(k, String)
	local t = {}
	t[k] = 1
	--: is(t, Map(String, Number))
	local s = { all = t } --: is(s, Songs)
	local u = {}
	u[k] = "a"
	local v = { all = u } --: is(v, Songs)
	return s
end
return f("a")]] },
{ "18 a map where a record belongs", "refused", [[
--: Song = { name = String }
local function f(k) --: is(k, String)
	local t = {}
	t[k] = "a"
	--: is(t, Song)
	return t
end
return f("a")]] },
{ "18 a list with a computed item where a tuple belongs", "refused", [[
--: Pair = { Number, Number }
local t = { 1, 2 }
local x = t[1]
for i = 1, 2 do x = t[i] end
local p = t --: is(p, Pair)]] },
{ "18 a library as a value", "refused", [[
local s, m = string, math
return s.upper("a"), m.floor(1.5):upper()]] },
{ "18 fields of a library, set and declared", "refused", [[
--: Math = { pi = Number }
local m = math --: is(m, Math)
return m.pi]] },
{ "18 a function called before it is a method", "refused", [[
local C = {}
C.__index = C
function C.new() return setmetatable({ n = 1 }, C) end
function C:inc(by) self.n = self.n + by return self end
local c = C.new()
c:inc(1):inc(2)
c:inc()
c:inc("a")
C.inc(c, 1)
C.inc(1)
c.inc(1)]] },
{ "18 a method that needs its argument, through a type", "refused", [[
local C = {}
C.__index = C
--: Shown = { show = Method({ Number }, { String }) }
function C.new() return setmetatable({ n = 1 }, C) end
function C:show(by) return tostring(self.n + by) end
--: extends(C, Shown)
local function f(s) --: is(s, Shown)
	s:show(1):upper()
	s:show()
	s:show("a")
	return s:show(1) + 1
end
f(C.new())]] },
{ "18 a field and a method read together", "refused", [[
local function all(list) --: is(list, List({ name = String }))
	for _, one in ipairs(list) do local x = one.name:upper() + one.size end
end
all({ { name = "a" } })
all({ { name = 1 } })]] },
{ "18 a long list as an example", "refused", [[
local function f(x) --: is(x, String)
end
f({ "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb" })
f({
	1,
})]] },
{ "18 which value gave a local its type", "refused", [[
local x = 1
if #"a" > 0 then x = "a" elseif #"b" > 1 then x = {} end
return x + 1]] },
{ "18 a table from another branch", "refused", [[
local t = { a = 1 }
if #"a" > 0 then t = { a = "a" } t.b = 1 else t.b = 2 end
return t.a + 1, t.b + 1]] },
{ "18 further results of a wrong type", "refused", [[
local function f() --: returns(Number, String)
	if #"a" > 1 then return 1 end
	if #"a" > 2 then return 1, "a", 2 end
	return "a", 1
end
return f]] },
{ "19 a list of all results, with a wrong second one", "refused", [[
local function go(f) return { f() } end
local l = go(function() return 1, "a" end)
local x = l[2]
if x then return x + 1 end]] },
{ "19 a list item that one branch sets and uses", "passes", [[
local function use(l) --: is(l, List(String))
	return #l
end
local t = {}
if #"a" > 0 then t[1] = "a" use(t) end
return use(t)]] },
{ "19 a map item that one branch sets and uses", "passes", [[
local function use(l) --: is(l, Map(String, Number))
	return l.a
end
local t = {}
if #"a" > 0 then t.a = 1 use(t) end
return use(t)]] },
{ "19 a list item that one branch sets, read after it", "refused", [[
local function use(l) --: is(l, List(String))
	return #l
end
local t = {}
if #"a" > 1 then t[1] = "a" use(t) end
use(t)
return t[1]:upper()]] },
{ "19 a field written to what a function made", "refused", [[
local function make()
	local t = { v = 1 }
	t.f = function() return t.v + 1 end
	return t
end
local t = make()
t.v = "a"
t.f()]] },
{ "19 a method defined after a field of an instance", "refused", [[
local function make(value)
	local C = {}
	C.__index = C
	function C.new() return setmetatable({ x = value }, C) end
	return C
end
local A = make(1)
local a, b = A.new(), A.new()
a.z = 1
function A.z() end
if b.z then return b.z + 1 end]] },
{ "19 a method defined after a field of an instance, in one function", "refused", [[
local C = {}
C.__index = C
function C.new() return setmetatable({ x = 1 }, C) end
local a, b = C.new(), C.new()
a.z = 1
function C.z() end
if b.z then return b.z + 1 end]] },
{ "19 a function with one parameter for any number", "refused", [[
local function go(f) --: is(f, Function({ Rest(Number) }, {}))
	f(1, 2)
end
go(function(a) if a then local x = a + 1 end end)
go(function(a) local x = a + 1 end)]] },
{ "19 table.concat through another function", "passes", [[
local function call(f, t) return f(t) end
return call(table.concat, { "a" }):upper()]] },
{ "19 table.concat with arguments from elsewhere", "refused", [[
local function call(f, ...) return f(...) end
return call(table.concat, { "a" }, ",")]] },
{ "19 table.concat with one argument too many", "refused", [[
local function call(f, t) return f(t, "a", "b") end
return call(table.concat, { "a" })]] },
{ "19 table.concat where a caller can add arguments", "refused", [[
local function words() return "a", "b" end
local function go(f) --: is(f, Function({ List(String), Optional(String) }, { String }))
	return f({}, words())
end
return go(table.concat)]] },
{ "19 two fields that are missing", "refused", [[
local t = {}
local l = { t }
t.b = 1
t.a = 1
return l]] },
{ "19 a tag set to what it is", "passes", [[
local t = { kind = "a" }
if t.kind == "a" then local x = 1 end
t.kind = "a"
return t]] },
{ "19 a tag set again, and one that changes", "refused", [[
local t = { kind = "a" }
if #"a" > 1 then t.kind = "a" end
if t.kind == "b" then t() end
local s = { kind = "a" }
if #"a" > 1 then s.kind = "b" end
if s.kind == "b" then s() end]] },
{ "19 a class that becomes a map after it has instances", "refused", [[
local C = {}
C.__index = C
local c = setmetatable({ x = 1 }, C)
local function fill(m, k) m[k] = 1 end
fill(C, "x")]] },
{ "19 a declared table that another function fills", "refused", [[
--: Song = { name = String }
local song = { name = "a" } --: is(song, Song)
local function fill(m, k) m[k] = 1 end
fill(song, "name")]] },
{ "19 a table with a tag that another function fills", "refused", [[
local t = { kind = "a" }
if t.kind == "a" then local x = 1 end
local function fill(m, k) m[k] = "b" end
fill(t, "kind")]] },
{ "19 a table with functions that another function fills", "refused", [[
local M = {}
function M.f() return 1 end
local function fill(m, k) m[k] = 1 end
fill(M, "f")
return M.f()]] },
{ "19 a table that another function fills with other values", "refused", [[
local t = { a = 1 }
local function get() return t.a end
local function fill(m, k) m[k] = "x" end
fill(t, "a")
return get() + 1]] },
{ "19 a table that another function fills, read there before", "passes", [[
local t = { a = 1 }
local x = { t.a }
local function fill(m, k, v) m[k] = v end
fill(t, "b", 2)
fill(t, "c", "c")
return t.a]] },
{ "19 a table with two types stated", "refused", [[
--: Song = { name = String }
--: Other = { name = String }
local a = { name = "a" } --: is(a, Song); is(a, Other)]] },
{ "19 a table with two types stated, one after the other", "refused", [[
--: Song = { name = String }
--: Other = { name = String }
local a = { name = "a" } --: is(a, Song)
a.name = "b"
--: is(a, Other)]] },
{ "19 a pair that was read with a computed key", "passes", [[
--: Pair = { Number, Number }
local t = { 1, 2 }
local i = #"a"
local x = t[i]
--: is(t, Pair)
return t[1] + 1]] },
{ "19 a pair that was filled with a computed key", "refused", [[
--: Pair = { Number, Number }
local t = {}
for i = 1, 2 do t[i] = i end
--: is(t, Pair)
return t[1] + 1]] },
{ "19 a capture right behind a set", "refused", [[
local a, b = ("xy"):match("[x]()%a(.)")
if a and b then return a + 1, b:upper(), b + 1 end]] },
{ "19 an assignment through an optional chain", "passes", [[
local function f(t, k) --: is(t, Optional(Map(String, Number))); is(k, String)
	t?.[k] = 1
	t?.a = 1
end
return f]] },
{ "19 a function and a value more", "passes", [[
local f
local function h() return f() end
f = function() return 1 end, 2
return h() + 1]] },
{ "19 two locals and one function", "refused", [[
local f, g
local function h() return f() + g() end
f, g = function() return 1 end
return h()]] },
{ "19 string.find as a function with two arguments", "refused", [[
local function use(f) --: is(f, Function({ String, String, Optional(Number), Optional(Boolean) }, { Optional(Number), Optional(Number) }))
end
use(string.find)]] },
{ "19 string.match with a start, as a function", "refused", [[
local function use(f) --: is(f, Function({ String, String, Optional(Number) }, { Rest(OneOf(String, Number)) }))
end
use(string.match)
local function use2(f) --: is(f, Function({ String, String, Optional(String) }, { Rest(OneOf(String, Number)) }))
end
use2(string.match)
local function use3(f) --: is(f, Function({ String, Number, Optional(Number) }, { Rest(OneOf(String, Number)) }))
end
use3(string.match)]] },
{ "19 a parameter that is one of two things", "refused", [[
local function f(a)
	local b = a or { x = 1 }
	return b.x
end
local function g(a, c)
	local b = c and a or |x| -> { y = x }
	return b(1).y
end
return f, g]] },
{ "19 what is assigned to something wrong", "refused", [[
local t = { x = 1 }
missing.x = t.x
missing.y.z = nil
local a = missing.w + 1
a = "b"
missing(a, 1 + a)]] },
{ "19 a value handed to what has an error", "refused", [[
local function f(g, x) g(x) return x + 1 end
f(missing, "a")
f(function() end, 1)
missing = f(missing, 1)]] },
{ "19 a key with an ending", "refused", [==[
local t = { a = 1 }
return t[1LL], t[2i]]==] },
{ "19 two inner functions that share a result", "refused", [[
local function outer(f)
	local function middle()
		local function inner() return f() end
		local a, b = inner()
		return b
	end
	local x = middle() + 1
	return middle():upper()
end
return outer(function() return 1, 2 end)]] },
{ "19 a function defined again and again in a loop", "refused", [[
local M = {}
for _ = 1, 2 do function M.a() return M end end
return M.a]] },
{ "19 an item of a number that is known through a local", "passes", [==[
local list, n = {}, 1
local function add(x) list[n] = x n = n + 1 end
add("a")
local i = n
local x = list[i - 1]
return x and x:upper(), list["a"]]==] },
{ "19 fields set after a table is read with any key", "refused", [[
local t = { a = 1 }
local function read(k) --: is(k, String)
	return t[k]
end
t.b = "b"
local x = read("a")
if x then return x + 1 end]] },
{ "20 a name set in a list after it was read", "refused", [[
local t = { "a" }
for _, x in ipairs(t) do local y = x:upper() end
t.n = 1
return t.n + 1]] },
{ "20 a name set in a list by a function", "refused", [[
local t = { "a" }
local function f() t.n = 1 end
for _, x in ipairs(t) do local y = x:upper() end
f()
for _, x in ipairs(t) do local y = x:upper() end]] },
{ "20 a name set in a list by a function that gets it", "refused", [[
local t = { "a" }
local function f(l) l.n = 1 end
for _, x in ipairs(t) do local y = x:upper() end
f(t)]] },
{ "20 a name set in a map that was read", "refused", [[
local t = { a = 1 }
for k, x in pairs(t) do local y = x + 1 end
t.b = "b"
for k, x in pairs(t) do local y = x + 1 end]] },
{ "20 a name set in a map that a branch read", "refused", [[
local t = { a = 1 }
if #"a" > 0 then for k, x in pairs(t) do local y = x + 1 end end
t.b = "b"
return t.b:upper()]] },
{ "20 a name set in a loop in what the loop reads", "refused", [[
local t = { a = 1 }
for _ = 1, 2 do
	for k, x in pairs(t) do local y = x + 1 end
	t.b = "b"
end]] },
{ "20 a name set in what a function reads as a map", "refused", [[
local t = { a = 1 }
local function read() for k, x in pairs(t) do local y = x + 1 end end
t.b = "b"
read()]] },
{ "20 a method of a library in a variable", "refused", [[
local C = {}
C.__index = C
function C.new() return setmetatable({ x = 1 }, C) end
function C:go() return self.x end
--: T = { go = Method({}, { Number }) }
--: extends(C, T)
local function f(t) --: is(t, T)
	return t.go
end
return f(C.new())]] },
{ "20 a method in a condition", "refused", [[
--: T = { go = Method({}, { Number }) }
local function f(t) --: is(t, T)
	if t.go then return t:go() + 1 end
	return t.go == nil
end
return f]] },
{ "20 a method in a loop over a declared table", "refused", [[
--: T = { go = Method({}, { Number }) }
local function f(t) --: is(t, T)
	for k, v in pairs(t) do local x = v + 1 end
end
return f]] },
{ "21 a value in parentheses, changed later in the expression", "refused", [[
local x = nil
local function f() x = nil return 1 end
x = 1
return (x) + f()]] },
{ "21 a method of a local that its arguments change", "refused", [[
local x = "a"
local function f() x = nil return 1 end
if #"a" > 0 then return x:sub(f()) end]] },
{ "21 a list that its key changes", "refused", [[
local t = { 1 }
local function f() t = nil return 1 end
if t then return t[f()] end]] },
{ "21 a list that its value changes", "refused", [[
local t = { 1 }
local function f() t = nil return 1 end
if t then t[1] = f() end]] },
{ "21 a key that its value changes", "refused", [[
local t, k = { a = 1 }, "a"
local function f() k = nil return 1 end
if k then t[k] = f() end]] },
{ "21 a key in a literal that its value changes", "refused", [[
local k = "a"
local function f() k = nil return 1 end
if k then local t = { [k] = f() } end]] },
{ "21 what both branches say", "passes", [[
local function f(a, b) --: is(a, Optional(String)); is(b, Optional(String))
	if not a or not b then return "" end
	if a and b then return a .. b end
	return a:upper()
end
return f("a", nil)]] },
{ "21 one of two tests is enough", "refused", [[
local function f(a, b) --: is(a, Optional(String)); is(b, Optional(String))
	if a or b then return a:upper() end
	return ""
end
return f("a", nil)]] },
{ "21 a test that is known, or another", "refused", [[
local function f(a) --: is(a, Optional(String))
	if a and true then a = a:upper() end
	if false or a then a = a:upper() end
	if a or false then a = a:upper() end
	if not (not a or false) then a = a:upper() end
	if true or a then return a:upper() end
end
return f("a")]] },
{ "21 cases of a test with something else", "passes", [[
--: B = { kind = "b", x = Number }
--: C = { kind = "c", y = Number }
--: A = OneOf(B, C)
local function f(a, z) --: is(a, A); is(z, Boolean)
	if a.kind == "b" and z then return a.x
	elseif z and a.kind == "c" then return a.y
	elseif a.kind == "c" then return a.y
	end
end
local function g(a, z) --: is(a, A); is(z, Boolean)
	if (a.kind == "b") then return a.x
	elseif z then return 1 end
end
return f, g]] },
{ "21 a place that one branch loses", "refused", [[
--: T = { x = Optional(Number) }
local function f(t, z) --: is(t, T); is(z, Boolean)
	if t.x then
		if z then t.x = nil end
		return t.x + 1
	end
end
local function g(t, z) --: is(t, T); is(z, Boolean)
	if not t.x then
		if z then t.x = 1 else t.x = 2 end
		return t.x + 1
	end
end
local function h(t, z) --: is(t, T); is(z, Boolean)
	if not t.x then
		if z then t.x = 1 end
		return t.x + 1
	end
end
return f, g, h]] },
{ "21 a place that one branch learns, where the others end", "refused", [[
--: T = { x = Optional(Number) }
local function f(t) --: is(t, T)
	if not t.x then return 0 end
	return t.x + 1
end
local function g(t, z) --: is(t, T); is(z, Boolean)
	if z then return 0 elseif t.x then local a = 1 end
	return t.x + 1
end
return f, g]] },
{ "21 a place with a local of a branch", "refused", [[
--: T = { x = Optional(Number) }
local function f(l, z) --: is(l, List(T)); is(z, Boolean)
	if z then
		local i = 1
		if l[i] and l[i].x then l[i].x = 5 end
	else
		local t = l[1]
		if t then t.x = 5 end
	end
	local i = 1
	return l[i].x
end
return f]] },
{ "21 what an argument of and loses", "refused", [[
--: T = { x = Optional(Number) }
local function f(t) --: is(t, T)
	local function clear() t.x = nil return true end
	if t.x and clear() then return t.x + 1 end
	if t.x and (t.x > 1 or clear()) then return t.x + 1 end
end
return f]] },
{ "21 what an argument of ?? loses", "refused", [[
--: T = { x = Optional(Number) }
local function f(t, y) --: is(t, T); is(y, Optional(Number))
	local function clear() t.x = nil return 1 end
	if t.x then
		local z = y ?? clear()
		return t.x + 1
	end
end
return f]] },
{ "21 what a part of ?: loses", "refused", [[
--: T = { x = Optional(Number) }
local function f(t, y) --: is(t, T); is(y, Boolean)
	local function clear() t.x = nil return 1 end
	if t.x then
		local z = y ? clear() : 1
		return t.x + 1
	end
end
return f]] },
{ "21 what the value of a compound assignment loses", "refused", [[
--: T = { x = Optional(Number), y = Number }
local function f(t) --: is(t, T)
	local function clear() t.x = nil return 1 end
	if t.x then
		t.y += clear()
		return t.x + 1
	end
end
local function g(t) --: is(t, T)
	local function clear() t.x = nil return 1 end
	if t.x then
		t.x += clear()
		return t.x + 1
	end
end
return f, g]] },
{ "21 ?? with an end on the right", "refused", [[
local function f(x) --: is(x, Optional(Number))
	local y = x ?? error("none")
	return y + 1, y:upper()
end
return f(1)]] },
{ "21 ?? and its right side", "refused", [[
local function f(x) --: is(x, Optional(Number))
	return (x ?? "a") + 1
end
return f(1)]] },
{ "21 and with an end on the right", "refused", [[
local function f(x) --: is(x, Optional(Number))
	local y = x and error("some")
	return y + 1
end
local function g(x) --: is(x, Optional(Number))
	local y = x or error("none")
	return y + 1
end
return f(1)]] },
{ "21 comparing with a text on the left", "refused", [[
--: B = { kind = "b", x = Number }
--: C = { kind = "c", y = Number }
--: A = OneOf(B, C)
local function f(a, b) --: is(a, A); is(b, Optional(Number))
	if "b" == a.kind then return a.x end
	if nil ~= b then return a.y + b end
	if "number" == type(b) then return b + 1 end
	return a.x
end
return f]] },
{ "21 type of a number, compared with a number", "refused", [[
local function f(a) --: is(a, OneOf(Number, String))
	if type(a) == 1 then return a:upper() end
	if type(a) == type("a") then return a:upper() end
end
return f]] },
{ "21 a union in a union by a branch", "refused", [[
local function f(z) --: is(z, Boolean)
	local a = nil --: is(a, Optional(OneOf(Number, String)))
	if z then a = 1 end
	if a then return a + 1 end
end
return f]] },
{ "21 a stated local that gets one of its types", "refused", [[
local a = 1 --: is(a, OneOf(Number, String))
local b = a + 1
a = "a"
b = a:upper()
a = 1
return a:upper()]] },
{ "21 a stated local that gets nil", "refused", [[
local a = 1 --: is(a, Optional(Number))
a = nil
return a + 1]] },
{ "21 a stated captured local that gets nil", "refused", [[
local a = 1 --: is(a, Optional(Number))
local function f() a = nil end
a = 2
local b = a + 1
f()
return a + 1]] },
{ "21 a captured local that isn't set yet", "refused", [[
local a
local function f() return a + 1 end
local function g() a = 1 end
g()
return a + f()]] },
{ "21 assert of a call", "refused", [[
local function f() return nil, "why" end
local function g() return 1, "a" end
local a, b = assert(g())
local c = assert(f())
return a + 1, b:upper(), b + 1]] },
{ "21 assert of a method", "refused", [[
local a, b = assert(("a"):gsub("a", "b"))
return a:upper(), b + 1, b:upper()]] },
{ "21 assert with nothing true", "passes", [[
local function f(x) --: is(x, Number)
	if x > 1 then return 1 end
	assert(false, "none")
end
return f(1) + 1]] },
{ "21 assert of a comparison", "refused", [[
local function f(x) --: is(x, OneOf(Number, String))
	assert(type(x) == "number", "none")
	return x + 1, x:upper()
end
return f(1)]] },
{ "21 pcall of what isn't known to be a function", "refused", [[
local function f(run, t) --: is(t, { x = Optional(Number) })
	if t.x then
		pcall(run)
		return t.x + 1
	end
end
return f]] },
{ "21 gsub with a table, a text and a function", "refused", [[
--: T = { x = Optional(Number) }
local function f(t, by) --: is(t, T); is(by, Function({ OneOf(String, Number) }, {}))
	if t.x then
		local a = ("a"):gsub("a", { a = "b" })
		local b = ("a"):gsub("a", "b")
		local c = t.x + 1
		local d = ("a"):gsub("a", by)
		return t.x + 1
	end
end
return f]] },
{ "21 a call with more arguments than can be", "refused", [[
local function f(a) return a end
f(1, 2, 3)
local C = {}
C.__index = C
function C.new() return setmetatable({ x = 1 }, C) end
function C:go(a) return self.x + a end
C.new():go(1, 2, 3)
C.new():go()]] },
{ "21 a table given to a function that wants its fields", "refused", [[
--: P = { x = Number, go = Function({ Number }, {}) }
local function f(p) --: is(p, P)
	p.go(p.x)
end
f({ x = 1, go = function(a) local b = a + 1 end })
f({ x = "a", go = function(a) local b = a:upper() end })]] },
{ "21 a list of tables in a literal", "refused", [[
--: P = { x = Number }
local l = { { x = 1 }, { x = 2 }, { x = "a" } } --: is(l, List(P))
local m = { a = { x = 1 }, b = { y = 1 } } --: is(m, Map(String, P))]] },
{ "21 items after a named one in a literal", "refused", [[
local t = { "a", n = 1, 5, "c" }
return t[1]:upper(), t[2] + 1, t[3]:upper(), t.n + 1, t[2]:upper()]] },
{ "21 the last items of a literal are results", "refused", [[
local function f() return 1, "a" end
local t = { true, f() }
return t[2] + 1, t[3]:upper(), t[3] + 1]] },
{ "21 a list as an instance", "refused", [[
local C = {}
C.__index = C
local a = setmetatable({ 1, 2 }, C)
local b = setmetatable({ x = 1, __index = 1 }, C)
local k = "a" .. "b"
local c = setmetatable({ [k] = 1 }, C)]] },
{ "21 a class made by another name", "refused", [[
local C, D = {}, {}
D.__index = C
local E = {}
E.__index = E
E.__index = E]] },
{ "21 a class in a function, with a field of its own", "refused", [[
local function make(x)
	local C = {}
	C.__index = C
	function C.new() return setmetatable({ x = x }, C) end
	return C.new()
end
return make(1).x + 1, make("a").x:upper(), make("a").x + 1]] },
{ "21 a function given another name in a table", "refused", [[
local function id(x) return x end
local M = {}
M.id = id
M.same = M.id
local a = M.id(1) + 1
local b = M.same("a"):upper()
return M.same("a") + 1]] },
{ "21 a function given another name after that is read", "refused", [[
local M = {}
local function f() return M.g(1) + 1 end
M.g = function(x) return x end
f()
M.h = M.g
return M.h("a") + 1]] },
{ "21 a function with a map in its table", "refused", [[
local M = {}
function M.f() return 1 end
for k, v in pairs(M) do local x = v + 1 end
function M.g() return 2 end]] },
{ "21 a function that a table has for any name", "refused", [[
local M = { a = function() return 1 end }
local k = "a" .. ""
local f = M[k]
M.b = function() return "b" end
if f then return f() + 1 end]] },
{ "21 a module that is no name", "refused", [[
local a = require("bit").band(1, "a")
local b = require("bit")
return b.band(1, 2):upper()]] },
{ "21 a name in a loop that a test leaves", "refused", [[
local function f(l) --: is(l, List(Number))
	local last = nil
	for _, x in ipairs(l) do
		if x > 1 then last = x break end
		last = nil
	end
	return last + 1
end
return f({ 2 })]] },
{ "21 what a loop loses in the end", "refused", [[
--: T = { x = Optional(Number) }
local function f(t) --: is(t, T)
	while t.x do
		local a = t.x + 1
		if a > 1 then break end
		t.x = nil
	end
	return t.x + 1
end
local function g(t) --: is(t, T)
	while not t.x do t.x = 1 end
	return t.x + 1
end
local function h(t) --: is(t, T)
	repeat t.x = nil until t.x
	return t.x + 1
end
return f, g, h]] },
{ "21 a loop with a path through a local key", "refused", [[
--: T = { next = Optional(T), x = Number }
local function f(l, k) --: is(l, Map(String, T)); is(k, String)
	if l[k] then
		for _ = 1, 3 do
			local a = l[k].x + 1
			l[k] = l[k].next
		end
	end
end
local function g(t) --: is(t, T)
	while t.next do
		local a = t.next.x
		t.next = t.next.next
	end
	return t.next.x
end
return f, g]] },
{ "21 calls through a chain", "refused", [[
--: T = { go = Optional(Function({ Number }, { Number, String })), name = String }
local function f(t) --: is(t, Optional(T))
	local a, b = t?.go?.(1)
	local c = t?.name
	local d = t?.name:upper()
	if a and b and c and d then return a + 1, b .. c .. d end
	return a + 1
end
return f]] },
{ "21 a chain with a call at its end", "refused", [[
--: T = { x = Optional(Number) }
local function f(t, go) --: is(t, T); is(go, Optional(Function({}, {})))
	if t.x then
		go?.()
		return t.x + 1
	end
end
return f]] },
{ "21 methods with a literal for an argument", "refused", [[
--: P = { x = Number }
local C = {}
C.__index = C
function C.new() return setmetatable({ n = 1 }, C) end
function C:add(p) --: is(p, P)
	return p.x + self.n
end
local function f(c) --: is(c, C)
	return c:add({ x = 1 }) + c:add({ y = 1 })
end
return f(C.new())]] },
{ "21 a method called on what a function is given, with a literal", "refused", [[
--: P = { x = Number }
--: T = { add = Method({ P }, { Number }) }
local function f(t) --: is(t, Optional(T))
	local u = t
	if u then return u:add({ x = 1 }), u:add({ x = "a" }) end
end
return f]] },
{ "21 an unknown type of a module", "refused", { main = [[
local a = require("a")
--: local Song = a.Song
--: local Sing = a.Sing
local function f(s, t) --: is(s, Song); is(t, a.Song)
	return s.name:upper() .. t.name
end
return f({ name = "a" }, { name = "b" })]], a = [[
--: Song = { name = String }
return {}]] } },
{ "21 a type with the name of a local", "refused", [[
local Song = 1
--: is(Song, Number)
local function f(s) --: is(s, Song)
	return s
end
local function g(List) --: is(List, List(Number)); is(List, List)
	return List[1]
end
return f, g]] },
{ "21 types for a parameter from another file", "refused", { main = [[
local a = require("a")
local function f(s) return s.name, s.size end
local function g(s) return s.nme end
local function h(c) return c.count end
return f, g, h, a]], a = [[
--: Song = { name = String, size = Number }
--: Other = OneOf(Song, String)
local M = { }
local C = {}
C.__index = C
function C.new() return setmetatable({ count = 1 }, C) end
M.C = C
return M]] } },
{ "21 extends with something else", "refused", [[
--: A = { x = Number }
--: B = { x = Number, y = Number }
--: C = OneOf(A, String)
local t = { x = 1 }
local n = 1
--: extends(B, A)
--: extends(A, B)
--: extends(C, A)
--: extends(A, C)
--: extends(n, A)
--: extends(A, t)
--: extends(t, A)
--: extends(A, A)]] },
{ "21 extends in steps", "refused", [[
--: A = { x = Number }
--: B = { x = Number, y = Number }
--: C = { x = Number, y = Number, z = Number }
--: extends(B, A)
--: extends(C, B)
local function f(a) --: is(a, A)
	return a.x
end
local c = { x = 1, y = 1, z = 1 } --: is(c, C)
f(c)
--: extends(A, C)]] },
{ "21 a wrong annotation reported once", "refused", [[
local x = {} --: is(x, Lst(Number))
x[1] = "a"
local y = x --: is(y, Foo)
return y + 1]] },
{ "21 is on a captured local", "refused", [[
local x = 1 --: is(x, Optional(Number))
local function f() x = nil end
f()
return x + 1]] },
{ "21 is on a field", "refused", [[
local t = { x = nil, f = function() return 1 end }
t.x = 1 --: is(t.x, Optional(Number))
local a = t.x
t.x = nil
function t.g()
	--: returns(String)
	return 1
end
return a + 1]] },
{ "21 an if with all cases that ends in each", "passes", [[
local function f(x) --: is(x, OneOf(Number, String))
	if type(x) == "number" then return 1
	elseif type(x) == "string" then return 2 end
end
return f(1) + 1]] },
{ "21 an if where one case can't be", "passes", [[
local function f(x) --: is(x, OneOf(Number, String))
	if type(x) == "number" then return 1
	elseif type(x) == "string" then return 2
	else return x:foo() end
end
return f(1) + 1]] },
{ "21 a function that ends always", "passes", [[
local function fail() error("a") end
local function f(x) --: is(x, Optional(Number))
	if not x then fail() end
	return x + 1
end
return f(1)]] },
{ "21 more wrong things after a dead end", "refused", [[
local function f(x) --: is(x, Optional(Number))
	do return 1 end
	return x + 1
end
local function g()
	while true do end
	return nil + 1
end
return f, g]] },
{ "22 a parameter with a type that is called with a colon", "refused", [[
local function f(b) --: is(b, Optional(String))
	if b then b:b() end
end
return f]] },
{ "22 a parameter with one field in several places", "refused", [[
return function(t)
	if t.x then t.x "" end
	t.kind = t.x
	t.a = 1
end]] },
{ "22 a function by itself", "refused", [[
function s() end
function s.a() end
s = function() end]] },
{ "22 a long name of a type", "refused", [[
local x = 1
--: is(x, (x("left", "right", Number))("left", "right", Number))
--: is(x, 5)]] },
{ "22 branches that end and one that doesn't", "refused", [[
local M = {}
function M.a()
	if 0 then elseif function() end then return M end
end
return M.a() .. ""]] },
{ "22 two conditions, one of them never true", "refused", [[
local function f(a) --: is(a, Optional(Number))
	if a and nil then return a:upper() end
	if a and nil or not a then return 0 end
	return a + 1
end
return f(1)]] },
{ "22 all arguments in a list", "refused", [[
local function f(...)
	local l = { ... }
	local m = { 1, ... }
	local n = { (...) }
	return l, m, n
end
local l, m, n = f("a", "b")
return l + 1, m + 1, n + 1]] },
{ "22 parameters that are used in ways that say what they are", "refused", [[
local function a(x) return x .. "", x.name end
local function b(x) return x + 1, x.name end
local function c(x) return x == "a", x.name end
local function d(x) if type(x) == "string" then return x.name end return 1 end
local function e(x) if type(x) == "table" then return x.name end return 1 end
local function f(x) if x then return x.name end return 1 end
local function g(x) if x == nil then return 1 end return x.name end
local function h(x) if x.kind == "a" then return x.name end return 1 end
return a, b, c, d, e, f, g, h]] },
{ "22 parameters that others say the type of", "passes", [[
--: Song = { name = String }
local function play(song) --: is(song, Song)
	return song.name
end
local function either(x) --: is(x, OneOf(Song, String))
	return x
end
local function a(x) play(x) return x.name end
local function b(x) either(x) return x.name end
local function c(x) either(x) if type(x) == "table" then return x.name end end
local function d(x) either(x) return x.nmae end
return a, b, c, d]] },
{ "22 parameters that hold others", "refused", [[
local function a(x) x[1].name = 1 end
local function b(x) return x[1] and x[1].name end
local function c(x, k) return x[k] and x[k].name, k.id end
local function d(x) for i, y in ipairs(x) do for j, z in ipairs(y) do local n = z.name end end end
local function e(x) return x()().name end
local function f(x) return x(1, |y| -> y.name) end
local function g(x) x.all[1].name = 1 end
return a, b, c, d, e, f, g]] },
{ "22 a literal function whose parameter is given a type", "refused", [[
--: Song = { name = String }
local songs = {} --: is(songs, List(Song))
table.sort(songs, |a, b| -> a.name < b.name)
local function each(list, f)
	for _, one in ipairs(list) do f(one) end
end
each(songs, |s| -> s.name:upper())
each({ 1 }, |s| -> s.name)
each({}, |s| -> s.name)]] },
{ "22 a parameter that is only ever nil", "refused", [[
local function f(g) return g(nil) end
return f(|a| -> a.name)]] },
{ "22 a parameter with fields of a class and its instances", "refused", [[
--: Row = { size = Number }
local C = {}
C.__index = C
function C.new() return setmetatable({ x = 1, y = 2 }, C) end
function C:size() return self.x end
local function a(c) return c:size() + c.x end
local function b(c) return c:sise() end
local function c(c) return c.size end
local function d(c) return c.x, c.zz end
return a, b, c, d]] },
{ "22 names that are far from each other", "refused", [[
--: Song = { name = String, id = Number, seconds = Number }
local function f(s) --: is(s, Song)
	return s.nmae, s.naem, s.nam, s.names, s.xame, s.i, s.idd, s.zz, s.secnods, s.sceonds, s.n
end
return f]] },
{ "22 a method of a class that is misspelled", "refused", [[
local C = {}
C.__index = C
function C.new() return setmetatable({ x = 1 }, C) end
function C:size() return self.x end
local c = C.new()
return c:sise(), C.neu(), c.y]] },
{ "22 names of annotations and code", "refused", [[
local String = 1
local x = String + 1
--: is(x, String)
--: local y = 1
--: Other = { x = Number }
local z = Other, y
--: is(z, Unknown)]] },
{ "22 names in inner blocks and annotations", "refused", [[
do
	--: Song = { name = String }
	local a = 1
end
local s = { name = "a" } --: is(s, Song)
local function f(p) --: is(p, Number)
	return a, p
end
--: is(p, Number)
return f]] },
{ "22 what libraries can't do", "refused", [[
math.pi = 1
math.new = 1
string = 1
local m = math
m.pi = 2
m = 1
local s = string.uper("a")
local r = require
local t = require(s)
local u = require("nothing")
os.exit()
io.write("a")
print("a")
local v = string.dump(s)
return m, v, _G]] },
{ "22 every way to use a name that isn't there", "refused", [[
a1.b.c = 1
a2[a3] = a4
a5 += 1
function a6.b() end
function a7() end
local x = { a8, [a9] = 1, y = b1 }
for i = b2, b3, b4 do b5() end
for _ in b6 do end
if b7 then elseif b8 then else b9() end
while c1 do end
repeat local c2 = 1 until c3 and c2
return -c4, c5 ? c6 : c7, function(c8) return c8, c9 end, d1:go(d2), d3?.x, (d4)]] },
{ "22 a misspelled method, and one that some instances have", "refused", [[
local C = {}
C.__index = C
function C.new() return setmetatable({ x = 1 }, C) end
function C.other() return setmetatable({ x = 1, go = function(self) end }, C) end
function C:size() return self:sizz() end
local c = C.new()
c:sise()
c:go()
c:x()]] },
{ "23 an inner block's function in a circle", "refused", [[
local M = {}
function M.a() return M.b end
do function M.b() return M.a() end end
M.b():upper()]] },
{ "23 circles through two inner blocks", "refused", [[
local M = {}
function M.a(x) if #"a" > 1 then return M.b(x) end return x end
do
	function M.b(x) return M.c(x) end
	do function M.c(x) return M.a(x) end end
end
return M.a(1) + 1, M.c("a"):upper()]] },
{ "23 removing from what isn't a list", "refused", [[
--: Pair = { Number, Number }
local p = { 1, 2 } --: is(p, Pair)
table.remove(p)
local t = { 1, 2 }
table.remove(t)
return t[1] + 1]] },
{ "23 a field set by a function that isn't called", "refused", [[
local t = {}
if #"a" > 1 then t.x = 1 end
local function f() t.x = 2 end
return t.x + 1]] },
{ "23 a class's own value, set in an instance", "refused", [[
local C = {}
C.__index = C
C.count = 0
function C.new() return setmetatable({ x = 1 }, C) end
local c = C.new()
c.count = 5
C.count = 1
c.count = "a"]] },
{ "23 a text that a type makes any text", "refused", [[
--: Rec = { kind = String }
local t = { kind = "a" } --: is(t, Rec)
if t.kind == "b" then t() end
local s = {}
s.kind = "a"
--: is(s, Rec)
if s.kind == "b" then s() end]] },
{ "23 a type given after a function took the table", "passes", [[
--: A = { x = Number }
--: B = { x = Number, y = Number }
--: extends(B, A)
local function f(a) --: is(a, A)
	return a.x
end
local t = {}
t.x = 1
t.y = 2
local function g() return t end
--: is(t, B)
return f(g()), f(t)]] },
{ "23 a table around a parameter isn't generic", "refused", [[
local function outer(x)
	local t = { v = x, l = { x } }
	local function get() return t.v end
	local function first() return t.l[1] end
	local a, b = get() + 1, first()
	return get():upper(), b
end
return outer(1)]] },
{ "23 an instance around a parameter isn't generic", "refused", [[
local function outer(x)
	local C = {}
	C.__index = C
	function C.new() return setmetatable({ v = x }, C) end
	local c = C.new()
	local function get() return c.v end
	local a = get() + 1
	return get():upper()
end
return outer(1)]] },
{ "23 a function around a parameter isn't generic", "refused", [[
local function outer(x)
	local function get(y) return x, y end
	local M = { get = get }
	local a = M.get(1) + 1
	local b, c = M.get("a")
	return b + c:len(), b:upper()
end
return outer]] },
{ "23 a field set after the table, in a generic function", "refused", [[
local function make(x)
	local t = {}
	t.v = x
	return t
end
local a, b = make(1), make("a")
return a.v + 1, b.v:upper(), b.v + 1]] },
{ "23 a captured table with a field that is set later", "refused", [[
local function make(x)
	local t = {}
	t.v = x
	local function get() return t.v end
	return get
end
return make(1)() + 1, make("a")():upper(), make("a")() + 1]] },
{ "23 table.concat with all of its arguments through another", "passes", [[
local function call(f, a, b) return f(a, b) end
return call(table.concat, { "a" }, ","):upper()]] },
{ "23 a function read a field before another fills the table", "refused", [[
local t = { a = 1 }
local function get() return t.a end
local function fill(m, k) m[k] = "x" end
local before = get() + 1
fill(t, "a")
return get() + before]] },
{ "23 a map literal for a type", "refused", [[
--: Song = { name = String }
local function f(s) --: is(s, Song)
	return s.name:upper()
end
local k = "na" .. "me"
f({ [k] = 1 })
local s = { [k] = 1 } --: is(s, Song)]] },
{ "23 calling what is no constructor", "refused", [[
--: Song = { name = String }
--: A = { x = Song(Number) }
--: B = { x = foo(Number) }
local n = 1
--: C = { x = n(Number) }
--: D = { x = List }]] },
{ "23 functions written wrongly in types", "refused", [[
--: A = { f = Function(Number, { String }) }
--: B = { f = Function({}, Number) }
--: C = { f = Function({ a = Number }, {}) }
--: D = { f = Function({ Rest(Number), String }, {}) }
--: E = { f = Function({}) }
local function f()
	--: returns(Number)
end
local g = tostring --: is_function(g, Number, {})]] },
{ "23 string.find as a function that always finds", "refused", [[
local function use(f) --: is(f, Function({ String, String, Optional(Number), Optional(Boolean) }, { Number, Optional(Number), Rest(OneOf(String, Number)) }))
end
use(string.find)
local function use2(f) --: is(f, Function({ String, String, Optional(Number), Optional(Boolean) }, { Optional(Number), Number, Rest(OneOf(String, Number)) }))
end
use2(string.find)]] },
{ "23 string.find as a function with a capture", "refused", [[
local function use(f) --: is(f, Function({ String, String, Optional(Number), Optional(Boolean) }, { Optional(Number), Optional(Number), OneOf(String, Number) }))
end
use(string.find)]] },
{ "23 what is used as two declared types", "refused", [[
--: A = { x = Number }
--: B = { x = Number, y = Number }
--: extends(B, A)
local function a(t) --: is(t, A)
end
local function b(t) --: is(t, B)
end
local function both(t) a(t) b(t) return t.x end
local function both2(t) b(t) a(t) return t.y end
both({ x = 1, y = 2 })
both2({ x = 1, y = 2 })
both({ x = 1 })]] },
{ "23 a number where text or a table belongs", "refused", [==[
local function f(x) return #x end
f(1) f("a") f({}) f(nil) f(true)
local s = "a"
local t = s.x
s.x = 1
local u = s[1]]==] },
{ "23 a boolean, nil and any value in tests", "refused", [[
local function f(a, b, c) --: is(a, Boolean); is(b, Optional(Boolean))
	if a == true then return 1 end
	if b then return b end
	if b == nil then return a end
	return not c
end
local x = f(true, nil, 1)
if x then return x + 1 end]] },
{ "23 a declared type compared with a list", "refused", [[
--: Song = { name = String }
local song = { name = "a" } --: is(song, Song)
local function f(l) --: is(l, List(String))
end
f(song)
for _, x in ipairs(song) do end
local n = #song]] },
{ "23 a circle of declared types", "refused", [[
--: A = A
--: B = OneOf(B, String)
--: C = OneOf(D, String)
--: D = OneOf(C, Number)
--: E = List(E)]] },
{ "23 deep types in a message", "refused", [[
local x = { { { { 1 } } } } --: is(x, List(List(List(List(Number)))))
return x + 1, { x } + 1, |a| -> a + x]] },
{ "24 a branch assigns a local and asserts it", "refused", [[
local function f(z) --: is(z, Boolean)
	local x = 1
	if z then
		x = "a"
		assert(x)
	end
	return x + 1
end
return f(true)]] },
{ "24 a branch assigns a field and asserts it", "refused", [[
--: T = { x = Optional(OneOf(Number, String)) }
local function f(t, z) --: is(t, T); is(z, Boolean)
	t.x = 1
	if z then
		t.x = "a"
		assert(t.x)
	end
	return t.x + 1
end
return f({}, true)]] },
{ "24 a generic function of a table, by another name", "refused", [[
local M = {}
function M.id(x) return x end
local f = M.id
return f(1) + 1, f("a"):upper(), f("a") + 1]] },
{ "24 a captured local set by a function that isn't called", "refused", [[
local x
local function f() x = 1 end
return x + 1]] },
{ "24 a captured local set by one that is called", "refused", [[
local x
local function f() x = 1 end
f()
return x + 1]] },
{ "24 the names of functions in a circle", "refused", [[
local M = {}
function M.f()
	for k in pairs(M) do return k + 1 end
end
M.f()]] },
{ "24 another name for a function in a circle", "refused", [[
local M = {}
function M.f(x)
	for _, g in pairs(M) do return g(x) + 1 end
end
M.g = function(x) return x end
M.h = M.g
local id = function(x) return "a" end
M.i = id
M.f(1)]] },
{ "24 no arguments to pass on", "refused", [[
local function f(...) return tostring(...) end
f(1)
f()]] },
{ "24 further arguments for table.concat", "refused", [[
local function f(...) return table.concat({ "a" }, ...) end
return f(",", "a")]] },
{ "24 setmetatable with one argument more", "refused", [[
local C = {}
C.__index = C
function C.new() return setmetatable({ x = 1 }, C, 1) end
function C.other() return setmetatable({ x = 1 }) end
return C.new()]] },
{ "24 a field of an instance with the name of a method", "refused", [[
local C = {}
C.__index = C
function C.go() end
function C.new() return setmetatable({ go = 1 }, C) end
return C.new().go + 1]] },
{ "24 instances of a class with any value", "refused", [[
local C = {}
C.__index = C
function C.new(x) return setmetatable({ x = x }, C) end
local a, b = C.new(1), C.new("a")
return b.x + 1]] },
{ "24 instances of a class with any value in two fields", "refused", [[
local C = {}
C.__index = C
function C.new(x, y)
	local self = setmetatable({ x = x }, C)
	self.y = y
	return self
end
local a, b = C.new(1, "a"), C.new("a", 1)
return a.x + 1, a.y:upper()]] },
{ "24 a format that doesn't exist", "refused", [[
return ("%y"):format(1), ("%d %"):format(1), ("%5"):format(1), string.format("%123d", 1), ("%%"):format()]] },
{ "24 a list set while a field of the instance is known", "passes", [[
--: T = { x = Optional(Number), list = List(Number) }
local C = {}
C.__index = C
function C.new() return setmetatable({ next = nil, list = {}, x = 1 }, C) end
function C:go(i, t) --: is(i, Number); is(t, T)
	if self.next and t.x then
		self.list[i] = 1
		t.list[i] = 1
		return self.next.x + t.x
	end
	self.next = C.new()
	return 0
end
return C.new():go(1, { list = {} })]] },
{ "24 an item that the round before took away", "refused", [[
--: T = { x = Number }
local function f(l, k) --: is(l, Map(String, T)); is(k, String)
	if l[k] then
		for _ = 1, 2 do
			local a = l[k].x + 1
			l["b"] = nil
		end
	end
end
return f({ b = { x = 1 } }, "b")]] },
{ "24 a loop without an end that returns", "passes", [[
local function f()
	while true do return 1 end
end
local function g()
	repeat return 1 until false
end
return f() + 1, g() + 1]] },
{ "24 a function field set to another function", "refused", [[
local M = { a = nil }
function M.f() return 1 end
M.a = M.f
M.a = M.f
return M.f() + 1, M.a() + 1]] },
{ "24 three cases, the second of which returns", "refused", [[
--: B = { kind = "b", x = Number }
--: C = { kind = "c", y = Number }
--: D = { kind = "d", z = Number }
--: A = OneOf(B, C, D)
local function f(a) --: is(a, A)
	local x = 0
	if a.kind == "b" then x = 1
	elseif a.kind == "c" then return 1 end
	return x
end
local function g(a) --: is(a, A)
	if a.kind == "b" then return 1
	elseif a.kind == "c" then return 1 end
	return a.z
end
return f, g]] },
{ "24 fields of a parameter whose type is misspelled", "refused", { main = [[
local a = require("a")
--: Song = { name = String }
local function f(s) --: is(s, Sonk)
	return s.name
end
local function g(s) --: is(s, a.Sonk)
	return s.name
end
local function h(s) --: is(s, List(5))
	return s[1].name
end
local function i(s) --: is(s, a.Song)
	return s.name
end
return f, g, h, i]], a = [[
--: Song = { name = String }
return {}]] } },
{ "24 a module that only annotations need", "refused", { main = [[
--: local a = require("a")
--: local b = require("nothing")
local function f(s) --: is(s, a.Song)
	return s.name + 1
end
return f]], a = [[
--: Song = { name = String }
return {}]] } },
{ "24 types that aren't declared rightly", "refused", [[
--: Song = 5
--: a.b = { x = Number }
--: a, b = {}, {}
--: Song = String
local x = 1
--: x = { y = Number }
--: if x then end
--: is(x)
--: extends(x)
--: is_function(x, {})
--: foo(x)]] },
{ "24 assigning inside of a library", "refused", [[
string.x.y = 1
string.format.y = 1
local s = string
s.x.y = 1
s.upper = nil]] },
{ "24 a number and a text as keys at once", "refused", [[
local t = { ["1"] = "a", [1] = 1 }
return t[1] + 1, t["1"]:upper(), t["1"] + 1]] },
{ "24 a table in a loop that a branch makes a class", "refused", [[
local C = {}
if #"a" > 0 then C.__index = C end
function C.new() return setmetatable({}, C) end]] },
{ "24 a condition with something that always ends", "passes", [[
local function f(x) --: is(x, Optional(Number))
	if x or error("a") then return x + 1 end
end
local function g(x) --: is(x, Optional(Number))
	local y = (x and 1) or (not x and error("a")) or 2
	return y + 1
end
return f(1), g(1)]] },
{ "24 a list in what a function returns or nil", "refused", [[
--: P = { x = Number }
local function f() --: returns(Optional(List(P)))
	if #"a" > 1 then return nil end
	return { { x = 1 }, { x = "a" } }
end
local g = nil --: is(g, Optional(Function({ P }, { P })))
g = function(p) return { x = p.x, y = 1 } end
return f, g]] },
{ "25 widths and precisions of formats", "refused", [[
local a = ("%5d %-5.2f %05.1f %.3s %0000005d %99d %.99f"):format(1, 1, 1, "a", 1, 1, 1)
local b = ("%123d"):format(1)
local c = ("%5.123f"):format(1)
local d = ("%0123d"):format(1)
local e = ("%5%"):format(1)
local f = ("%1.2.3d"):format(1)]] },
{ "26 a field assigned twice in one branch", "refused", [[
local t = {}
if "" == 2 then
	t.x = 1
	t.x = 1
end
return t.x + 1]] },
{ "26 a captured local that a loop assigns", "refused", [[
local x = ""
local function f() return x:upper() end
for _ = 1, 2 do x = nil end
return f()]] },
{ "26 a parameter that may be of a type, stated in a loop", "passes", [[
--: T = {}
local function f(t)
	for _ = 1, 2 do --: is(t, Optional(T))
	end
	if t then t:add({}) end
end
return f]] },
{ "26 a field that is set twice in a parameter", "refused", [[
return function(x) x.name = nil x.name = nil end]] },
{ "26 a type that is called in itself", "refused", [[
--: Node = { next = Node() }
--: Album = { next = (Album)() }
local a = {}
for _ = 1, 2 do --: is(a, Album)
end
a.next = a]] },
{ "26 a method handed to a type that isn't there", "refused", [[
local C = {}
C.__index = C
function C.new() return setmetatable({}, C) end
function C:go(b) --: is(b, Optional(String))
end
local function use(t, f) --: is(t, Two)
	t:go(f)
end
use(C.new(), function() end)]] },
{ "26 a wrong word among the cases", "refused", [[
local function f(x) --: is(x, OneOf(is, String))
	if type(x) == "string" then local y = x:upper() end
end
return f]] },
{ "26 a field that no case has, compared with a text", "refused", [[
--: Box = {}
local function f(box) --: is(box, Box)
	if box.kind == "" then return 1 end
end
return f]] },
{ "26 a table with a wrong part for a type that isn't there", "refused", [[
local function eval(e) --: is(e, Expr)
	return e.v + 1
end
eval({ t {} })]] },
{ "26 a local that may be nil, called twice", "refused", [[
local f = nil
if {} == 2 then f = function() end end
f()
f()]] },
{ "26 cases, one of which isn't there", "refused", [[
--: C = { type = "c" }
local function f(e) --: is(e, OneOf(A, C))
	if e.type == "a" then return 1 elseif nil == "" then return 2 end
end
return f]] },
{ "26 functions for a function without parameters", "refused", [[
local function f() end
f(1, 2, function(...) return ... end)
f({}, |x| -> x.y)]] },
{ "26 table.concat of what isn't there", "refused", [[
table.concat(missing())
table.concat({ "a" }, missing())]] },
{ "26 calls without arguments", "refused", [[
tostring()
assert()
type()
table.insert({})
tonumber()]] },
{ "26 setmetatable as a metamethod", "refused", [[
local Node = {}
Node.__index = setmetatable({})]] },
{ "26 words of annotations with parentheses", "refused", [[
local function f()
	--: returns((Number), Number)
end
local h = tostring --: is_function(h, { String }, { Function({}, (OneOf)) })
local a --: is(a, a)
--: Event = is()
local function g(event) --: is(event, Event)
	return event.kind
end
--: song.album = nil
return g]] },
{ "27 assert as a value with more texts", "passes", [[
local check = assert
local a = check(1, "a", "b") + 1
return check(1, "a", 2)]] },
{ "27 a class that a function makes, with a field set later", "refused", [[
local function class()
	local C = {}
	C.__index = C
	function C.new() return setmetatable({}, C) end
	return C
end
local function outer()
	local C = class()
	local c = C.new()
	local function set(v) c.y = v end
	local function get() return c.y end
	set(1)
	local x = get()
	if x then return x:upper() end
end
return outer()]] },
{ "27 an item that a branch sets, in a loop over the list", "refused", [[
local t = {}
if #"a" > 0 then t[1] = "a" end
for _, x in ipairs(t) do local y = x + 1 end]] },
{ "27 an item that a branch sets, in a loop over the map", "refused", [[
local t = { b = 1 }
if #"a" > 0 then t[1] = "a" end
for k, x in pairs(t) do local y = x + 1 end
return t.b + 1]] },
{ "27 the first of no arguments", "refused", [[
local function f(...)
	local n = (...)
	return n + 1
end
return f()]] },
{ "27 the first of some arguments", "refused", [[
local function f(...) --: is(..., Number)
--: returns(Number)
	local n, m = ...
	return (...) + 1
end
return f(1)]] },
{ "27 an item of one kind that a loop changes to another", "refused", [[
local function f(l, k) --: is(l, Map(String, OneOf(Number, String))); is(k, String)
	if type(l[k]) == "number" then
		for _ = 1, 2 do
			local a = l[k] + 1
			l["b"] = "a"
		end
	end
end
return f({ b = 1 }, "b")]] },
{ "27 a field of a field that a loop changes", "refused", [[
--: B = { b = Optional(Number) }
--: T = { a = Optional(B) }
local function f(t) --: is(t, T)
	if t.a and t.a.b then
		for _ = 1, 2 do
			local x = t.a.b + 1
			t.a = { b = nil }
		end
	end
end
local function g(t) --: is(t, T)
	if t.a and t.a.b then
		for _ = 1, 2 do
			local x = t.a.b + 1
			t.a.b = nil
		end
	end
end
return f, g]] },
{ "27 a parameter kept in a function outside", "refused", [[
local kept = nil
local function put(v) kept = function() return v end end
put(1)
if kept then kept():upper() end]] },
{ "27 a parameter kept in a list outside", "refused", [[
local kept = nil
local function put(v) kept = { v } end
put(1)
if kept and kept[1] then kept[1]:upper() end]] },
{ "27 a parameter kept in a field outside", "refused", [[
local kept = { f = nil, l = {} }
local function put(v)
	kept.f = |x| -> v
	kept.l[1] = { v = v }
end
put(1)
if kept.f then kept.f(1):upper() end
if kept.l[1] then kept.l[1].v:upper() end]] },
{ "27 a loop until a local is there", "passes", [[
local function f(next_one) --: is(next_one, Function({}, { Optional(Number) }))
	local x = nil
	repeat x = next_one() until x
	local y = nil
	while not y do y = next_one() end
	return x + y
end
return f(|| -> 1)]] },
{ "27 a loop that goes on while a local isn't there", "passes", [[
local function f(next_one) --: is(next_one, Function({}, { Optional(Number) }))
	local x = 1
	repeat
		local y = x + 1
		x = next_one()
	until not x
	return x
end
return f(|| -> nil)]] },
{ "28 a unary minus, 'not' and a length of wrong values", "refused", [[
local function f(s) --: is(s, String)
	local a = -{}
	local b = not s.nome
	return a, b
end
return f]] },
{ "28 minus as a statement's part, of a boolean", "refused", [[
local x = -true
local y = -nil
return x, y]] },
{ "28 the parts of a 'for'", "refused", [[
for i = "a", 2 do end
for i = 1, {} do end
for i = 1, 2, true do end
for i = nil, 2 do end]] },
{ "28 a captured local with a first value", "refused", [[
local x = 1
local function f() return x:upper() end
local function g() x = "a" end
return f, g]] },
{ "28 a captured compound assignment", "refused", [[
local x = 1
local function f() x += 1 return x end
local y = "a"
local function g() y += 1 return y end
return f, g]] },
{ "28 a captured local that a compound assignment changes to a text", "refused", [[
local x = 1
local function show() return x + 1 end
x ..= "a"
return show()]] },
{ "28 a loop with a compound assignment to a text", "refused", [[
local x = 1
for _ = 1, 2 do
	local y = x + 1
	x ..= "a"
end]] },
{ "28 a hand-written iterator with a wrong first control value", "refused", [[
local function next_one(limit, i)
	if i < limit then return i + 1 end
	return nil
end
for i in next_one, 3, "a" do local x = i + 1 end]] },
{ "28 a hand-written iterator without a control value", "refused", [[
local function next_one(limit, i)
	if i < limit then return i + 1 end
	return nil
end
for i in next_one, 3 do local x = i + 1 end]] },
{ "28 a hand-written iterator that gives another kind than it takes", "refused", [[
local function next_one(limit, i)
	if i + 0 < limit then return "a" end
	return nil
end
for i in next_one, 3, 0 do local x = i end]] },
{ "28 a right hand-written iterator", "passes", [[
local function next_one(limit, i)
	if i < limit then return i + 1 end
	return nil
end
for i in next_one, 3, 0 do local x = i + 1 end]] },
{ "28 a wrong list passed on by '...'", "refused", [[
local function each(f) --: is(f, Function({ Rest(Number) }, {}))
	f(1, 2)
end
each(function(...)
	local a = ...
	if a then a:upper() end
end)]] },
{ "28 '...' of two functions", "refused", [[
local function b(...)
	local x = ...
	if x then return x:upper() end
end
local function a(...) return b(...) end
return a(1)]] },
{ "28 '...' of two functions, the second value", "refused", [[
local function b(x, ...)
	local y = ...
	if y then return y:upper() end
end
local function a(...) return b("a", ...) end
return a(1)]] },
{ "28 '...' of two functions, by select", "refused", [[
local function b(x, y)
	return y:upper()
end
local function a(...) return b(...) end
return a("a", 1)]] },
{ "28 what can't be written in a library", "refused", [[
string["foo"] = 1
math.pi = 3
local function set(t, k) t[k] = 1 end
set(math, "pi")]] },
{ "28 writing by any key in a text", "refused", [[
local s = "a"
s[1] = "b"
return s[1] ]] },
{ "28 writing by any key in a type with fields only", "refused", [[
--: Song = { name = String }
local function f(song, key) --: is(song, Song); is(key, String)
	song[key] = 1
	return song[key]
end
return f]] },
{ "28 nil and wrong values in a list, by insert", "passes", [[
local l = { 1 }
table.insert(l, nil)
table.insert(l, 1, nil)
return l[1] ]] },
{ "28 nil in a list of a type, by insert", "passes", [[
local function f(l) --: is(l, List(Number))
	table.insert(l, nil)
end
local function g(l) --: is(l, List(Number))
	table.insert(l, 1, nil)
end
return f, g]] },
{ "28 table.remove of a list with holes", "refused", [[
local function f(l) --: is(l, Map(String, Number))
	return table.remove(l)
end
return f]] },
{ "28 the comparison of a sort gets no nil", "passes", [[
local l = { { n = 1 }, { n = 2 } }
table.sort(l, |a, b| -> a.n < b.n)
return l]] },
{ "28 unpack of a list, then used", "refused", [[
local a = unpack({ "a" })
return a:upper()]] },
{ "28 pcall gives the results of the function, then used", "refused", [[
local ok, a = pcall(function() return 1 end)
if ok then return a:upper() end]] },
{ "28 an item before a use as a list, of another kind", "refused", [[
local t = {}
t[1] = "a"
if #"a" > 1 then t[2] = 1 end
for _, x in ipairs(t) do local y = x:upper() end]] },
{ "28 a safe call of a method that isn't there", "refused", [[
local function f(s) --: is(s, String)
	return s:shout?()
end
return f]] },
{ "28 a table with functions, a field set in a function defined later", "refused", [[
local M = {}
function M.a() return M.n + 1 end
M.n = "a"
return M]] },
{ "28 a map with a name set by a field and a number key", "refused", [[
local t = {}
t[1] = 1
t.a = 2
for k in pairs(t) do local x = k + 1 end]] },
{ "28 a branch after an operand that never returns", "refused", [[
local function f(x) --: is(x, Optional(Number))
	local y = x or error("no number")
	return y + 1
end
local function g(x) --: is(x, Optional(Number))
	local y = x and error("a number")
	return y + 1
end
return f, g]] },
{ "28 break and continue end the block", "passes", [[
local function f(l) --: is(l, List(Optional(Number)))
	for i = 1, 3 do
		local x = l[i]
		if not x then break end
		local y = x + 1
	end
	for i = 1, 3 do
		local x = l[i]
		if not x then continue end
		local y = x + 1
	end
end
return f]] },
{ "28 goto", "refused", [[
do goto done end
::done::]] },
{ "29 a method that may be missing, called safely", "refused", [[
--: T = { go = Optional(Function({ T, Number }, { Number })) }
local function f(t) --: is(t, T)
	local x = t:go?.(1)
	return x + 1
end
local function g(t) --: is(t, T)
	local x = t:go?.("a")
	if x then return x + 1 end
end
return f, g]] },
{ "29 a local function that another replaces", "refused", [[
local function f() return 1 end
local function g() f = nil end
g()
return f()]] },
{ "29 a captured function that is defined again", "refused", [[
local f = nil
local function use() return f() end
function f() return 1 end
local x = use()
return x:upper()]] },
{ "29 a captured local that is a function of another kind later", "refused", [[
local f = 1
local function use() if f then return f + 1 end end
function f() return 1 end
return use()]] },
{ "29 annotations in annotations", "refused", [[
--: A = { a = Number }
--: B = { b = A }
local function f(b) --: is(b, B)
	return b.b.a:upper()
end
return f]] },
{ "29 a captured local only used as a key that is written to", "refused", [[
local k = "a"
local t = { a = 1 }
local function f() t[k] = 2 end
k = 3
f()
for x in pairs(t) do local y = x .. "" end
return t.a + 1]] },
{ "29 a list item kept by a compound assignment", "refused", [[
local t = { n = 1, l = { 1 } }
t.n += 1
t.n ..= "a"
t.l[1] += 1
return t.n + 1]] },
{ "29 a path that a closure changes between the test and the use", "refused", [[
--: T = { a = Optional(Number) }
local function f(t, l) --: is(t, T); is(l, List(T))
	if t.a then
		for _, one in ipairs(l) do one.a = nil end
		return t.a + 1
	end
end
return f]] },
{ "29 two tests of the same field in nested loops", "refused", [[
--: T = { a = Optional(Number), n = Optional(T) }
local function f(t) --: is(t, T)
	while t.n do
		while t.a do
			local x = t.a + 1
			t.a = nil
		end
		local y = t.a + 1
		t = t.n
	end
end
return f]] },
{ "29 a tag told apart in both parts of 'and' and 'or'", "refused", [[
--: A = { type = "a", a = Number }
--: B = { type = "b", b = Number }
--: C = { type = "c" }
local function f(x, y) --: is(x, OneOf(A, B, C)); is(y, Boolean)
	if x.type == "a" or x.type == "b" then return 1 end
	if x.type == "a" and y then return x.a end
	return x.b
end
local function g(x, y) --: is(x, OneOf(A, B, C)); is(y, Boolean)
	if y and x.type == "a" then return x.a
	elseif y and x.type == "b" then return x.b end
	return x.b
end
return f, g]] },
{ "29 a tag told apart by a local that isn't changed", "refused", [[
--: A = { type = "a", a = Number }
--: B = { type = "b", b = Number }
local function f(x) --: is(x, OneOf(A, B))
	if x.type == "a" then
		return x.a
	else
		x.type = "a"
		return x.b
	end
end
return f]] },
{ "29 a map with parts of a wrong kind after a use", "refused", [[
local t = {}
local function add(k, v) t[k] = v end
add("a", 1)
add(2, "b")
for k, v in pairs(t) do local x = v + 1 end]] },
{ "29 a class of a class in a field, set later", "refused", [[
local A = {}
A.__index = A
function A.new() return setmetatable({ n = 1 }, A) end
function A:get() return self.n end
local B = {}
B.__index = B
function B.new() return setmetatable({ a = A.new() }, B) end
function B:get() return self.a:get():upper() end
return B]] },
{ "29 a method on a class whose instance lacks a field in one place", "refused", [[
local A = {}
A.__index = A
function A.new() return setmetatable({ n = 1 }, A) end
function A.other() return setmetatable({}, A) end
function A:get() return self.n + 1 end
return A.other():get()]] },
{ "29 the same function used with two kinds of lists", "refused", [[
local function first(l) return l[1] end
local a = first({ 1 })
local b = first({ "a" })
if a and b then return b:upper(), a:upper() end]] },
{ "29 a function in a table, used with two kinds", "refused", [[
local M = {}
function M.first(l) return l[1] end
local a = M.first({ 1 })
local b = M.first({ "a" })
if a and b then return b:upper(), a:upper() end]] },
{ "29 a function that keeps what it gets, used with two kinds", "refused", [[
local kept = {}
local function keep(x) kept[#kept + 1] = x end
keep(1)
keep("a")
for _, x in ipairs(kept) do local y = x + 1 end]] },
{ "29 a function that makes a list, used with two kinds", "passes", [[
local function make(x) local l = {} l[1] = x return l end
local a = make(1)
local b = make("a")
a[1] = "b"
return b[1] ]] },
{ "29 a function that makes functions, used with two kinds", "passes", [[
local function counter(x)
	local n = x
	return { get = function() return n end, set = function(v) n = v end }
end
local a = counter(1)
local b = counter("a")
b.set("b")
a.set("c")
return a.get()]] },
{ "30 writing by a key into what isn't a table", "refused", [[
local f = function() end
local k = "a"
f[k] = 1
local n = 1
n[k] = 1
local s = "a"
s[k] = 1
local t = nil
t[k] = 1
local b = true
b[k] = f]] },
{ "30 writing by a key into what may not be a table", "refused", [[
local M = {}
local k = "a"
if #k > 1 then M = 2 end
M[k] = 1]] },
{ "30 writing a wrong value by a key", "refused", [[
local function f(m, l, o, k) --: is(m, Map(String, Number)); is(l, List(Number)); is(o, Optional(List(Number))); is(k, String)
	m[k] = "a"
	l[#l + 1] = "a"
	l[k] = 1
	o[1] = 1
	m[k] = { 1 }
end
return f]] },
{ "30 writing by a key into a parameter that gets another thing", "refused", [[
local function set(t, k) t[k] = 1 end
set(1, 2)
set(nil, 2)
set({}, nil)]] },
{ "30 a local for a function, used in a function that a table holds", "refused", [[
local hook
local M = { f = function() if hook then hook() end end }
hook = function() end
return M]] },
{ "31 found by a search, 1", "refused", [[
function v() return self end]] },
{ "31 found by a search, 2", "refused", [[
 function f(t) function never() --: is(t, Optional(Map(String, Number))) is()
 end
	t.a = 1
end]] },
{ "31 found by a search, 3", "refused", [[
local function get()
	--: returns(Function({ Song }, { }))
	return function(x) return x.name end
end]] },
{ "31 found by a search, 4", "refused", [==[
local list = 1 function never() function add(x) list = x list = 1 end end x = list[ 1]]==] },
{ "31 found by a search, 5", "refused", [[
local function name(song) --: is(song, Song)
	return song.name
end function f(a) name(a) end]] },
{ "31 found by a search, 6", "refused", [[
 function count(t) if t then end
t[key] = function() end end]] },
{ "31 found by a search, 7", "refused", [[
 function use() is(({(( Number)) }))
end
string.find()]] },
{ "31 found by a search, 8", "refused", [[
for k in (''):gmatch(function(...) return ... end) do return k .. v end]] },
{ "31 found by a search, 9", "refused", [[
local M = {}
pcall(function() function M.a() end end) x = M.a
function M.y() end]] },
{ "31 found by a search, 10", "refused", [[
local kept, hook function make()
	for _ = 1, 2 do C {}
 end
	if hook then hook() end
end
hook = function() end]] },
{ "31 found by a search, 11", "passes", [[
--: C = { }
--: A = OneOf(C, C)]] },
{ "31 found by a search, 12", "refused", [[
--: A = OneOf( C)]] },
{ "31 found by a search, 13", "refused", [[
--: A = { }
--: B = { }
local function f(a) --: is(a, A)
end
local t = {}
local function g() return t end
 --: is(t, B)
return f(g())()]] },
{ "31 found by a search, 14", "refused", [[
local kept = nil
local function put(v) kept = { v } end
put(1)
if kept[1] then kept[1]() end]] },
{ "31 found by a search, 15", "refused", [[
 function f(a) --: is(a, Optional(OneOf((((String))), Number, Boolean)))
	if a and type(a) ~= "boolean" then
		if type(a) == "number" then return end a:upper()
	end
end]] },
{ "31 found by a search, 16", "refused", [[
 function f(a) --
	if a then return a:upper() end
	return a + 1
end]] },
{ "31 found by a search, 17", "refused", [[
 function f()
	local text
	if event "" then
		text = ""
	end text:upper()
end]] },
{ "31 found by a search, 18", "refused", [[
 function f( b) --: is(b, Optional(Number))
	if "" == b.kind then end
end]] },
{ "31 found by a search, 19", "refused", [[
local function go(f) f( words())
end go(table.concat)]] },
{ "31 found by a search, 20", "refused", [[
local M = {}
for _ = 1, 2 do function M.a()b(M.c()) end end
function M.b() M.a() end
function Mc() M.b() end]] },
{ "31 found by a search, 21", "refused", [[
local t = {}
if"" > 1 then t[1] = "" use(t) end
use(t)]] },
{ "31 found by a search, 22", "refused", [[
local t = {}
if"" > 0 then t[1] = "" end l = t t[1]:t()]] },
{ "31 found by a search, 23", "refused", [[
local t = {}
if"" > 0 then t[1] = "" end l = t --
return t:t()]] },
{ "31 found by a search, 24", "refused", [[
local r = { } 
return r[i], r.x]] },
{ "31 found by a search, 25", "refused", [[
--: Row = { }
local r = { 1, "" } for _ in ipairs do --: is(r, Row)
 end
r[3] = 1]] },
{ "31 found by a search, 26", "refused", [[
local C = {}
C.__index = C
--: Two = { }
function C.new() return setmetatable({}, C) end
local function use(t) --: is(t, Two)
end
use(C.new())]] },
{ "31 found by a search, 27", "refused", [[
local kept = { f = nil }
local function put(v)
	kept.f = || -> v
end
put()
if kept.f then kept.f()() end]] },
{ "31 found by a search, 28", "refused", [[
--: C = { kind = "" }
--: A = OneOf( C)
local function f()
end function g(a) --: is(a, A)
	if (a.kind == "b") then 
	elseif z then end
end]] },
{ "31 found by a search, 29", "refused", [[
--: Album = more Song {(Album) }
local function clear() --
end]] },
{ "31 found by a search, 30", "refused", [[
 function f(t, k)
	if t[k] then
		if not nil then t[l] = 5 end
		x = t[k] + 1
	end
end]] },
{ "31 found by a search, 31", "refused", [[
local last
for i = 1, 3 do
	local t = {}
	t.x = i
	if last then _ () end
	last = t
end
if last then  end]] },
{ "31 found by a search, 32", "refused", [[
--: C = { kind = "" }
--: A = OneOf( C)
local function f()
end function g(a, z) --: is() is(a, A) is()
	if (a.kind == "b") then 
	elseif z then end
end]] },
{ "31 found by a search, 33", "refused", [[
--: A = OneOf(({ })) function never() A = OneOf(({})) end]] },
{ "31 found by a search, 34", "refused", [[
--: Album = { next = Optional(Album),(Album) }
function M(a) --: is(a, Album)
	if a.next then
		a.next.next =f()
	end
end]] },
{ "31 found by a search, 35", "refused", [[
function M(song) 
if song then
	song.album = { "" }
	return song.album.title
end
end]] },
{ "31 found by a search, 36", "refused", [[
 function sum()
	if type({ x }) "" then end
end]] },
{ "31 found by a search, 37", "refused", [[
 function f(...) for x in { ... } do
 end end]] },
{ "31 found by a search, 38", "refused", [[
--: Rec = { }
local s = function() end
s ""
--: is(s, Rec)]] },
{ "31 found by a search, 39", "refused", [[
local M = {}
function Ma() M() end s ()
function M.b() end function M.b() end]] },
{ "31 found by a search, 40", "refused", [[
local function inner()  end
local function outer() return inner(), b end]] },
{ "31 found by a search, 41", "refused", [[
local t = { }
local function fill(m, k) m[k] "" end
fill(t, t.a)]] },
{ "31 found by a search, 42", "refused", [[
local Queue = {}
function Queue:push(item)
end
Queue.__index = Queue
local function new() return setmetatable({ }, Queue) end queue = new():push({ "", seconds = 61 })]] },
{ "31 found by a search, 43", "refused", [[
local t = ipairs
t[2] = 5
for i, x in ipairs() do y = x() end]] },
{ "31 found by a search, 44", "refused", [[
 function f()
	local d t?.()
	if nil and d then return a .. d end
end]] },
{ "31 found by a search, 45", "refused", [[
 function f(...) --
	return (...) + 1
end]] },
{ "31 found by a search, 46", "refused", [[
local C = {}
C.__index = C
function Cnew() setmetatable({ }, C) end
function C:go() --
	if self.next and t then
		t[i] = 1
		return self.next.x
	end
end]] },
{ "31 found by a search, 47", "refused", [[
if"" > 0 then if nil then x(not nil) end elseif 1 then end]] },
{ "31 found by a search, 48", "refused", [[
local function eval() --
	if e == "" then
	elseif e then return -eval()
	end
end]] },
{ "31 found by a search, 49", "refused", [[
--: A = { x = Number }
--: B = { x = Number }
local function f(a) --: is(a, A)
end
local t = {}
local function g() return t end
 --: is(t, B)
return f(g())]] },
{ "31 found by a search, 50", "refused", [[
local t
 --: is(t.x,(Number))]] },
{ "31 found by a search, 51", "refused", [[
local t, k = { }, ""
local function f() k = nil end
if k then f[k] = f end]] },
{ "31 found by a search, 52", "refused", [[
 function f(l, k) --: is(l, Map(String, OneOf(Number, String))) is()
	if type(l[k]) == "" then
		for _ = type, 2 do a = l[k] ""
		end
	end
end]] },
{ "31 found by a search, 53", "refused", [[
 function f()
	local y
	while not y do y = next_one end
	return x + y
end]] },
{ "31 found by a search, 54", "refused", [[
local M = {}
function M() end
M[k] = 1]] },
{ "31 found by a search, 55", "refused", [[
local C = { "" }
C.new = C
function C.new() setmetatable({ }, C) end]] },
{ "31 found by a search, 56", "refused", [[
local M function M.f(song) --
if song.album then
end
end M.f( { "" }, { })]] },
{ "31 found by a search, 57", "refused", [[
local function fill(m, k, v) m[k][k] = v end
fill( "", 2)]] },
{ "31 found by a search, 58", "refused", [[
for _ = 1, pairs do
end]] },
{ "31 found by a search, 59", "refused", [[
 function map(list) --: is(list, List(String)) is(f, Function({ }, { list }))
end]] },
{ "31 found by a search, 60", "refused", [[
 function use() --: t:go()
end]] },
{ "31 found by a search, 61", "refused", [[
local a = { [""] = 1 } --: is(a, { })]] },
{ "31 found by a search, 62", "refused", [[
return(unpack())]] },
{ "31 found by a search, 63", "refused", [[
local key = { [""] = 1 }
--: is(key, Key)]] },
{ "31 found by a search, 64", "refused", [[
--: is_function(M.f, { }, { })]] },
{ "31 found by a search, 65", "refused", [[
--: A = { { } }
--: T = OneOf(A, B)
local t = { }
if tn then tkind "" end
--: is(t, T)]] },
{ "31 found by a search, 66", "refused", [[
--: Song = { } Song = { name = String }
local function shout(x) x.name:upper() end function shout() return {} end]] },
{ "31 found by a search, 67", "refused", [[
local function f(to) --: is(to, is)
	if to[1] then
		table.remove(to)
		return to[1] + 1
	end
end f({ 1 })]] },
{ "31 found by a search, 68", "refused", [[
 do seen = table.remove({ x = 1 }) end]] },
{ "31 found by a search, 69", "refused", [[
table.sort((nil), function() end)]] },
{ "31 found by a search, 70", "refused", [[
--: T = { }
local function f(t) for one in({ }) do --: is(t, Optional(T))
 end
	local u = t
	if u then u:add({ }) end
end]] },
{ "31 found by a search, 71", "refused", [[
 function clear(x) x.name = nil x.name = nil end]] },
{ "31 found by a search, 72", "refused", [[
--: Node = { Node() }
function M()
end]] },
{ "31 found by a search, 73", "refused", [[
local kept, hook function make()
	for _ = 1, 2 do kept = t end
	if hook then hook() end
end
hook = function() end]] },
{ "31 found by a search, 74", "refused", [[
local C = {}
C.__index = C
function C.new() return setmetatable({}, C) end
function C:go( b) --: is() is(b, Optional(String))
end
local function use(t, f) --: is(t, Two)
	t:go(f)
end
use(C.new(), function() end)]] },
{ "31 found by a search, 75", "refused", [[
local function f(x) --: is(x, OneOf(is, String))
	if type(x) == "string" then end
end f()]] },
{ "31 found by a search, 76", "refused", [[
local t = {}
if"" == 2 then
	t.x = 1 t.x = 1
end list { t }]] },
{ "31 found by a search, 77", "refused", [[
--: Box = { }
local function f(box)
	--: is(box, Box)
	local function change()
	end
	if box.kind == "" then
	end
end]] },
{ "31 found by a search, 78", "refused", [[
--: Album = { next =(Album)() }
function M() --
end
local a = { }
for _ = 1, 2 do --: is(a, Album)
 end
a.next = a]] },
{ "31 found by a search, 79", "refused", [[
local function eval(e) --: is(e, Expr)
	return e.v + 1
end eval({ t { } })]] },
{ "31 found by a search, 80", "refused", [[
local f
if { x = 1 } == 2 then f = function() end end
f() f()]] },
{ "31 found by a search, 81", "refused", [[
--: C = { type = "" }
local function f(e) --: is(e, OneOf(A, C))
	if e.type == "a" then elseif (nil) == "" then end
end]] },
{ "31 found by a search, 82", "refused", [[
local function f() end
f(1, 2, function(...) return ... end)]] },
{ "31 found by a search, 83", "refused", [[
 table.concat( w())]] },
{ "31 found by a search, 84", "refused", [[
 s(tostring())]] },
{ "31 found by a search, 85", "refused", [[
local x = "" function f() x:upper() end
for _ = 1, 2 do x = nil end]] },
{ "31 found by a search, 86", "refused", [[
local Node = {}
Node.__index = setmetatable({ })]] },
{ "31 found by a search, 87", "refused", [[
 function use2() --: is(f, Function({ String() }, {(Number) }))
end]] },
{ "31 found by a search, 88", "refused", [[
--: Song = { }
local a --: is(a, Song) is(a, a)]] },
{ "31 found by a search, 89", "refused", [[
--: Event = is()
local function f(event)
	--: is(event, Event)
	if event.kind "" then
	end
end]] },
{ "31 found by a search, 90", "refused", [[
 function clear() --: song.album = nil
end]] },
{ "31 found by a search, 91", "refused", [[
 function use2() use3() --: is(f, Function({ }, { Function({ },(OneOf)) }))
end]] },
{ "31 found by a search, 92", "refused", [[
 function f() --
	if to[1] then
		table.move(from, 1, 1, 1, table)
	end
end]] },
{ "32 a literal type given a wrong case", "refused", [[
--: T = { k = "a", n = Number }
--: U = { k = "b", m = Number }
local function f(x) --: is(x, OneOf(T, U))
	if x.k == "a" then return x.n end
	return x.m
end
f({ k = "a", m = 1 })
f({ k = "c", m = 1 })
f({ m = 1 })
local k = "a"
return f({ k = k, n = 1 })]] },
{ "32 cases told apart by a flag", "refused", [[
--: T = { ok = true, n = Number }
--: U = { ok = false, why = String }
local function f(x) --: is(x, OneOf(T, U))
	if x.ok then return x.n end
	return x.why:upper()
end
local function g(x) --: is(x, OneOf(T, U))
	if x.ok == false then return x.n end
	return x.why
end
return f({ ok = true, n = 1 }), g]] },
{ "32 a table in a table with a declared type", "refused", [[
--: In = { n = Number }
--: Out = { list = List(In), one = Optional(In), by = Map(String, In) }
local function f(o) --: is(o, Out)
	return o
end
f({ list = { { n = 1 }, { n = "a" } }, by = {} })
f({ list = {}, one = { n = "a" }, by = {} })
f({ list = {}, by = { a = { n = "a" } } })
f({ list = {}, by = { [1] = { n = 1 } } })
f({ list = {}, by = {}, more = 1 })
f({ list = {} })]] },
{ "32 a type with more fields for one with fewer", "refused", [[
--: A = { a = Number }
--: B = { a = Number, b = Number }
local function a(x) --: is(x, A)
	return x.a
end
local function f(b) --: is(b, B)
	return a(b)
end
return f]] },
{ "32 a function for one that takes less", "refused", [[
local function run(f) --: is(f, Function({ Number }, { Number }))
	return f(1)
end
run(function() return 1 end)
run(function(a, b) return a + b end)
run(function(a) return "a" end)
run(function(a) return a, 1 end)
run(function(a) end)]] },
{ "32 a list of one kind for a list of more", "refused", [[
local function add(l) --: is(l, List(OneOf(Number, String)))
	l[#l + 1] = "a"
end
local n = { 1 } --: is(n, List(Number))
add(n)]] },
{ "32 a map read by a key of another kind", "refused", [[
local function f(m) --: is(m, Map(String, Number))
	local x = m[1]
	for k, v in pairs(m) do local y = k + v end
	for i, v in ipairs(m) do local y = v end
	return #m
end
return f]] },
{ "32 a value that comes back changed from '??' and a ternary", "refused", [[
local function f(x, y) --: is(x, Optional(Number)); is(y, Optional(Number))
	local a = (x ?? "a") + 1
	local b = (x ?? y) + 1
	local c = (x ? x : y) + 1
	local d = (x ? x : 1) + 1
	return a + b + c + d
end
return f]] },
{ "32 nil from a loop that may not run", "refused", [[
local last = nil
for _, x in ipairs({ 1 }) do last = x end
local y = last + 1
local first
for _, x in ipairs({ 1 }) do first = x break end
return first + 1]] },
{ "32 a repeat whose condition reads a local of the body", "refused", [[
local n = 0
repeat
	local x = nil
	n = n + 1
	if n > 1 then x = n end
until x and x > 1
repeat
	local y = nil
	n = n + 1
	if n > 1 then y = n end
until y > 1]] },
{ "32 a while that ends only by break", "refused", [[
local x = nil
while true do
	x = 1
	if x then break end
end
local y = x + 1
local z = nil
while true do
	if y > 1 then break end
	z = 1
end
return z + 1]] },
{ "32 returns of several counts", "refused", [[
local function f(x)
	if x then return 1, "a" end
	return 2
end
local a, b = f(true)
local c = a + 1
return b:upper()]] },
{ "32 methods of texts and of numbers", "refused", [[
local s = "a"
local a = s:upper():len() + 1
local b = s:len():upper()
local c = (5):upper()
local d = s:rep("a")
local e = ("a").upper(1)
return s.upper(s):nope()]] },
{ "32 varargs in the middle and at the end", "refused", [[
local function f(...) --: is(..., Number)
--: returns(Number)
	local a, b = 1, ...
	local t = { ..., "a" }
	local u = { "a", ... }
	local c = a + b
	return u[2] + 1
end
return f]] },
{ "32 a recursive type, one part of which is wrong", "refused", [[
--: Tree = { value = Number, left = Optional(Tree), right = Optional(Tree) }
local function sum(t) --: is(t, Optional(Tree))
	if not t then return 0 end
	return t.value + sum(t.left) + sum(t.right)
end
sum({ value = 1, left = { value = 2, left = { value = "a" } } })
return sum(nil).x]] },
{ "33 library functions as iterators", "refused", [[
for word in string.rep do end
for word in string.rep, "a", 2 do local x = word + 1 end
for a in next, {} do end
for a, b in next, { x = 1 }, nil do local c = a + b end
for a in tostring do end
for a in math.max, 1, 2 do local b = a:upper() end
for a in ("a").gsub, "a" do end]] },
{ "33 functions with several parameters as iterators", "refused", [[
local function three(a, b, c) return a + b + c end
for x in three, 1, 2 do local y = x end
local function none() return nil end
for x in none, 1, 2 do local y = x end
local function two() return 1, 2 end
for x in three, two() do local y = x end
for x in two() do local y = x end]] },
{ "34 a parameter kept outside, passed two kinds", "passes", [[
local kept = nil
local function put(f) kept = f return f() end
local a = put(function() return 1 end)
local b = put(function() return "a" end)
return a + 1]] },
{ "34 a parameter kept outside in a table, passed two kinds", "refused", [[
local kept = {}
local function put(f) kept[#kept + 1] = { f = f, r = f() } return kept[1] end
put(function() return 1 end)
local b = put(function() return "a" end)
if b then return b.f() + 1, b.r + 1 end]] },
{ "34 a parameter kept outside, whose result is returned", "refused", [[
local kept = nil
local function put(f) kept = f return f() end
return put(function() return 1 end):upper()]] },
{ "34 a parameter kept outside, an item of which is returned", "refused", [[
local kept = {}
local function put(l) kept[#kept + 1] = l return l[1] end
local x = put({ 1 })
if x then return x:upper() end]] },
{ "34 a parameter kept outside that is called with what another gets", "refused", [[
local kept = nil
local function put(f, x) kept = f f(x) return x end
put(function(s) return s:upper() end, 1)]] },
{ "34 a parameter kept outside, called later with another kind", "refused", [[
local kept = nil
local function put(f) kept = f end
put(function(s) return s:upper() end)
if kept then kept(1) end]] },
{ "34 a list kept outside that is written to later", "refused", [[
local kept = nil
local function keep(l, x) kept = l l[1] = x return l end
local a = keep({}, 1)
local b = keep({}, "a")
for _, x in ipairs(a) do local y = x + 1 end]] },
{ "34 a function in a function, whose list is outside", "refused", [[
local function outer(x)
	local l = {}
	local function add(v) l[#l + 1] = v return l end
	add(x)
	add("a")
	return l
end
for _, x in ipairs(outer(1)) do local y = x + 1 end]] },
{ "34 a function of two levels that gives what the outer one gets", "refused", [[
local function outer(f)
	local function inner(x) return f(x) end
	return inner
end
local a = outer(function(s) return s:upper() end)
return a(1)]] },
{ "34 a result of two levels", "refused", [[
local function outer(f)
	local function inner() return f() end
	return inner
end
return outer(function() return 1 end)():upper()]] },
{ "34 a table of two levels", "refused", [[
local function outer(f)
	local function inner() return { f(), g = f } end
	return inner
end
local t = outer(function() return 1 end)()
return t.g():upper()]] },
{ "34 two uses of a function of two levels don't mix", "passes", [[
local function outer(f)
	local function inner() return f() end
	return inner
end
local a = outer(function() return 1 end)() + 1
return outer(function() return "a" end)():upper()]] },
{ "34 a local of the outer function that the inner one tests", "refused", [[
local function outer(f)
	local x = f()
	local function inner()
		if type(x) == "string" then return x:upper() end
		return x
	end
	return inner
end
return outer(function() return 1 end)():upper()]] },
{ "34 what all arguments give, two levels", "refused", [[
local function outer(f)
	local function inner(...) return f(...) end
	return inner
end
outer(function(a, b) return a + b end)(1, "a")]] },
{ "34 a local function made in a loop and kept", "refused", [[
local all = {}
local function add(f)
	local g = function(x) return f(x) end
	all[#all + 1] = g
	return g
end
add(function(n) return n + 1 end)
add(function(n) return n + 2 end)("a")]] },
{ "34 all kept ones called with a wrong kind", "refused", [[
local all = {}
local function add(f)
	local g = function(x) return f(x) end
	all[#all + 1] = g
	return g
end
add(function(n) return n + 1 end)
for _, f in ipairs(all) do f("a") end]] },
{ "34 a table with a function kept in a table", "refused", [[
local all = {}
local function add(name, f)
	all[name] = { run = f, last = f(1) }
	return all[name]
end
add("a", function(n) return n + 1 end)
local a = all.a
if a then return a.last:upper() end]] },
{ "34 a function that gives itself", "refused", [[
local function f(g) return function(x) return g(g, x) end end
return f(function(self, x) return x end)(1):upper()]] },
{ "35 a parameter kept in a table outside, whose result is returned", "refused", [[
local kept = {}
local function put(f) kept[#kept + 1] = { f = f } return f() end
return put(function() return 1 end):upper()]] },
{ "35 a parameter kept in a function outside, whose result is returned", "refused", [[
local kept = nil
local function put(f) kept = function() return f end return f() end
return put(function() return 1 end):upper()]] },
{ "35 a parameter kept in a table outside, called with another's argument", "refused", [[
local kept = {}
local function put(f, x) kept[#kept + 1] = { f = f } f(x) return x end
put(function(n) return n + 1 end, "a")]] },
{ "35 a parameter kept in a table outside, whose results are packed", "refused", [[
local kept = {}
local function put(f) kept[#kept + 1] = { f = f } local t = { f() } return t end
local t = put(function() return 1, 2 end)
for _, x in ipairs(t) do x:upper() end]] },
{ "35 a parameter kept in a table outside, all of whose results are returned", "refused", [[
local kept = {}
local function put(f) kept[#kept + 1] = { f = f } return f() end
local a, b = put(function() return "a", 1 end)
return b:upper()]] },
{ "35 a parameter kept in a table outside, called with all arguments", "refused", [[
local kept = {}
local function put(f, ...) kept[#kept + 1] = { f = f } return f(...) end
put(function(a, b) if b then return b + 1 end end, 1, "a")]] },
{ "35 a parameter kept in a table outside that is tested", "refused", [[
local kept = {}
local function put(v)
	kept[#kept + 1] = { v = v }
	if type(v) == "string" then return "a" end
	return v
end
return put(1):upper()]] },
{ "35 a parameter kept in a table outside, or another value", "refused", [[
local kept = {}
local function put(v, w)
	local x = v ?? w
	kept[#kept + 1] = { x = x }
	return x
end
put(nil, "a")
local a = kept[1]
if a and a.x then return a.x + 1 end]] },
{ "35 a function kept in a table outside that has another's result", "refused", [[
local kept = {}
local function put(f) kept[#kept + 1] = { run = function() return f() end } return f end
put(function() return 1 end)
local a = kept[1]
if a then return a.run():upper() end]] },
{ "35 a generic function kept in a table outside", "refused", [[
local kept = {}
local function put(v)
	local function give() return v end
	kept[#kept + 1] = { give = give }
	return give
end
put(1)
local a = kept[1]
if a then return a.give():upper() end]] },
{ "35 a function of a function kept in a table outside", "refused", [[
local kept = {}
local function put(f)
	local function with(x) return f(x) end
	kept[#kept + 1] = { with = with }
	return with
end
put(function(n) return n + 1 end)("a")]] },
{ "35 a list of a parameter kept outside", "refused", [[
local kept = {}
local function put(v) local l = { v } kept[#kept + 1] = l return l end
local l = put(1)
l[#l + 1] = "a"
for _, one in ipairs(kept) do for _, x in ipairs(one) do local y = x + 1 end end]] },
{ "36 a repeat that sets a local to nil for the next round", "refused", [[
local x = 1
repeat
	local y = x + 1
	x = nil
until y > 5]] },
{ "36 a repeat that sets a local to another kind for the next round", "refused", [[
local x = 1
repeat
	local y = x + 1
	x = "a"
until y > 5]] },
{ "36 a repeat that takes a field away for the next round", "refused", [[
--: T = { a = Optional(Number) }
local function f(t) --: is(t, T)
	if not t.a then return end
	repeat
		local y = t.a + 1
		t.a = nil
	until y > 5
end
return f]] },
{ "36 a repeat whose test tells something for the next round", "refused", [[
local function f(get) --: is(get, Function({}, { Optional(Number) }))
	local x = get()
	repeat
		local y = x + 1
		x = get()
	until x
	return x + 1
end
return f]] },
{ "36 a captured local function used as another kind", "refused", [[
local function f() return 1 end
local function g() f = nil end
if f then return f():upper() end]] },
{ "36 an else for what no case is left for", "passes", [[
--: A = { type = "a", a = Number }
--: B = { type = "b", b = Number }
local function f(x) --: is(x, OneOf(A, B))
	if x.type == "a" then return x.a
	elseif x.type == "b" then return x.b
	else return x.a end
end
return f]] },
{ "36 an if over cases after a new one is added", "refused", [[
--: A = { type = "a", a = Number }
--: B = { type = "b", b = Number }
--: C = { type = "c", c = Number }
local function f(x) --: is(x, OneOf(A, B, C))
	local r = 0
	if x.type == "a" then r = x.a
	elseif x.type == "b" then r = x.b end
	return r
end
local function g(x) --: is(x, Optional(OneOf(A, B)))
	local r = 0
	if type(x) == "nil" then r = 1
	elseif x.type == "b" then r = x.b end
	return r
end
return f, g]] },
{ "36 a library in a map and written to by any key", "refused", [[
local function set(t, k) --: is(k, String)
	t[k] = 1
end
set(string, "a")
local m = math
for k, v in pairs(m) do local x = v + 1 end
m["pi"] = 3
local k = "pi"
m[k] = 3]] },
{ "36 statement about a field of what isn't a table", "refused", [[
local n = 1
--: is(n.x, Number)
local t = { x = nil }
--: is(t.x, Optional(Number))
t.x = "a"
--: is(t.y, Number)
math.pi = 3 --: is(math.pi, String)]] },
{ "36 a tag of texts by another key with the same text", "refused", [[
--: A = { type = "a", name = String }
--: B = { type = "b", name = Number }
local function f(x) --: is(x, OneOf(A, B))
	if x.name == "a" then return x.name:upper() end
	return x.type
end
return f({ type = "a", name = "a" })]] },
{ "37 two locals, only one of which gets a function", "refused", [[
local f, g
local function h() return g() end
f, g = function() return 1 end
return h()]] },
{ "37 two locals, one function, both used", "refused", [[
local f, g
local function h() return f() + g() end
f, g = function() return 1 end
return h()]] },
{ "37 two locals and one result", "refused", [[
local function one() return 1 end
local a, b = nil, nil
local function h() return b + 1 end
a, b = one()
return h()]] },
{ "37 two locals of one value, not captured", "refused", [[
local a, b
a, b = 1
return b + 1]] },
{ "38 found again by a search, 1", "refused", [[
 --: T = { }
local function f() --: is(x, OneOf(T, { }))
end]] },
{ "38 found again by a search, 2", "refused", [[
local kept, hook function make()
	if hook then end
end
hook = function() if kept then end end hook = function() end]] },
{ "38 found again by a search, 3", "refused", [[
--: A = OneOf( C)
local function f()
end function g(a) 
	if (a.kind == "") then 
	elseif z then end
end]] },
{ "38 found again by a search, 4", "refused", [[
local function use(l) --: is(l, Map(String, Number))
end
local t = {}
if"" > 0 then t.a = use use(t) end use(t)]] },
{ "38 found again by a search, 5", "refused", [[
local function longest(songs)
	local best
	for _, song in ipairs(songs) do
		if best.seconds then best = song end
	end
	return best
end]] },
{ "38 found again by a search, 6", "refused", [[
local function use(f) f("", use(function(a, b) end))
end
use(function(a, b) return (string.find( b)) end)]] },
{ "38 found again by a search, 7", "passes", [[
local function class()
	local C = {}
	C.__index = C
	function C:get() return { } end
	return setmetatable({ }, C)
end class():get()]] },
{ "38 found again by a search, 8", "refused", [[
--: Song = { }
local C = {}
C.__index = C
function C.new() return C end
local function f(x) --: is(x, OneOf(Song, Number))
end f(C.new())]] },
{ "38 found again by a search, 9", "refused", [[
local C = {}
C.__index = C
function C.new() return setmetatable({ }, C) end
function C:add() self = self self[n] = x end
local c = C.new() x = c:first()]] },
{ "38 found again by a search, 10", "refused", [[
local x = nil function drop() x = nil end function later() if x then return x + drop() end end]] },
{ "38 found again by a search, 11", "refused", [[
--: B = { type = "" }
local function f(e, x) --: is(e, OneOf(A, B))
	if "" and x then elseif e.type == "" and x then end
end]] },
{ "38 found again by a search, 12", "refused", [[
--: Other = { }
local a = { "" } --: is(a, Song)
a = ""
--: is(a, Other)]] },
{ "38 found again by a search, 13", "refused", [[
local t = {}
if"" > 0 then t = { } t.b = 0 end]] },
{ "38 found again by a search, 14", "refused", [[
local k = { }
local xs = { [k] = function() end } --: is(xs, Map(String, String))]] },
{ "38 found again by a search, 15", "refused", [[
 (' %x %c'):format(nil, ('% %q %-5.2f %x %c'):format(nil, 1, 'a', 2, 3, 65))]] },
{ "38 found again by a search, 16", "refused", [[
 function f(to, other) --: is(other, { x = Optional(Number) })
	if other.x then
		table.sort(to, 1)
		return other.x + 1
	end
end]] },
{ "38 found again by a search, 17", "refused", [[
 --: Rec = { }
local s = { }
s ""
--: is(s, Rec)]] },
{ "38 found again by a search, 18", "refused", [[
 function f(t, k) --
	if t[k] then
		t[l] {}
		local function never() x = t[k] + 1 end
	end
end]] },
{ "38 found again by a search, 19", "refused", [[
setmetatable(a, B)(a, B).__index = A]] },
{ "38 found again by a search, 20", "refused", [[
 function outer()
	local function middle()
		local a, b = function() end
		return b
	end middle():upper()
end]] },
{ "38 found again by a search, 21", "refused", [[
local M = {} function clear() --
end
repeat function M.f() --
end until M.f(s, { })]] },
{ "38 found again by a search, 22", "refused", [[
local f, g
local function h() return f() + g() end
f, g = function()  end]] },
{ "38 found again by a search, 23", "refused", [[
--: Key = { kind = "" }
--: Event = OneOf(Key, Scroll)
local function f(event)
	--: is(event, Event)
	if function() end then
	elseif event.kind == "scroll" then
	end
end]] },
{ "38 found again by a search, 24", "refused", [[
--: Key { "" } Scroll = { type = "" } Holder = { event = OneOf( Scroll) }
function M(h) --: is(h, Holder)
	if h.event.type == "key" then  else end
end]] },
{ "38 found again by a search, 25", "refused", [[
 names { } --: local name = names[1]
if name then
end]] },
{ "38 found again by a search, 26", "refused", [[
 function longest()
	--: local best
end]] },
{ "38 found again by a search, 27", "refused", [[
while true do 
--: A4 = { name = String }
 break end function f(a) return a.name end]] },
{ "38 found again by a search, 28", "refused", [[
local M = {}
do
	function Mb() end function M.b() M() end
	do function M.c() end end
end]] },
{ "38 found again by a search, 29", "refused", [[
 ("").gsub ""]] },
{ "40 a call as the last argument of a format", "passes", [[
local function hex(value) --: is(value, Number)
	return ("#%06x"):format(value)
end
local function quoted(text)
	--: is(text, String)
	--: returns(String)
	return (text:gsub("a", "b"))
end
local function two() return "a", 1 end
local a = ("%s %s"):format("a", hex(1))
local b = ('%s="%s"'):format("a", quoted("b"))
local c = ("%s"):format(hex(1)) .. string.format("%s", hex(1))
local d = ("%s %d"):format(two()) .. string.format("%s %d", two())
return a .. b .. c .. d]] },
{ "40 a call that gives too few values for a format", "refused", [[
local function none() end
local function one() return "a" end
local function some(x) if x then return "a" end end
local a = ("%s"):format(none())
local b = ("%s %s"):format(one())
local c = string.format("%s %s", one())
local d = ("%s"):format(some(true))]] },
{ "40 a call as the last argument of a method", "refused", [[
local List = {}
List.__index = List
function List.new() return setmetatable({ n = 0 }, List) end
function List:add(a, b) self.n = self.n + a + b return self end
local function two() return 1, 2 end
local function one() return 1 end
List.new():add(two()):add(1, one())
List.new():add(one())]] },
{ "41 a set", "passes", [[
local function f(seen, key) --: is(seen, Set(String)); is(key, String)
	if seen[key] then return true end
	seen[key] = true
	seen[key] = nil
	for one, is_in in pairs(seen) do local x = one:upper() if is_in then return true end end
	return false
end
local a = {} --: is(a, Set(String))
f(a, "a")
f({ a = true, b = true }, "a")
f({}, "a")]] },
{ "41 a set with a wrong key and wrong values", "refused", [[
local function f(seen) --: is(seen, Set(String))
	seen[1] = true
	seen.a = false
	seen.b = "b"
	return seen.a.b
end
f({ a = 1 })
f({ "a" })]] },
{ "41 a set of tables", "refused", [==[
--: Song = { name = String }
local function f(songs) --: is(songs, List(Song))
	local seen = {} --: is(seen, Set(Song))
	for _, song in ipairs(songs) do
		if not seen[song] then seen[song] = true end
	end
	for song in pairs(seen) do local x = song.nam end
	seen[songs[1]] = true
end
return f]==] },
{ "41 a set and a map", "refused", [[
local function set(s) --: is(s, Set(String))
	s.a = true
end
local function map(m) --: is(m, Map(String, Boolean))
	m.a = false
end
local function f(s, m) --: is(s, Set(String)); is(m, Map(String, Boolean))
	set(m)
	map(s)
end
return f]] },
{ "41 Set with two types", "refused", [[
local a = {} --: is(a, Set(String, Number))
local b = {} --: is(b, Set)
return a, b]] },
{ "43 a range of a list", "passes", [[
local function f(names, count) --: is(names, List(String)); is(count, Number)
	return table.concat(names, ", ", 1, math.min(count, #names)) .. table.concat(names, ",", 2)
end
f({ "a", "b" }, 1)]] },
{ "43 too many arguments, the last a call", "refused", [[
local function f(names) --: is(names, List(String))
	local a = table.concat(names, ", ", 1, 2, math.min(1, 2))
	local b = table.concat(names, ", ", 1, 2, unpack(names))
	return a .. b
end
return f]] },
{ "44 a list that another file fills", "refused", { main = [[
local m = require("m")
m.put(1)
m.put("a")
local x = m.first()
if x then return x + 1 end]], m = [[
local kept = {}
local M = {}
function M.put(x) kept[#kept + 1] = x end
function M.first() return kept[1] end
return M]] } },
{ "44 a list whose items the file itself uses", "refused", { main = [[
local m = require("m")
m.put(1)
m.put("a")]], m = [[
local kept = {}
local M = {}
function M.put(x) kept[#kept + 1] = x end
function M.total() local sum = 0 for _, x in ipairs(kept) do sum = sum + x end return sum end
function M.first() return kept[1] end
return M]] } },
{ "44 fields that another file sets", "refused", { main = [[
local m = require("m")
m.last = "a"
m.on = true
m.title = "b"
m.size = 2
m.limit = 3
m.fresh = 1]], m = [[
local M = { on = false, title = "", size = 1, last = nil }
M.limit = nil --: is(M.limit, Optional(Number))
return M]] } },
{ "44 an object that another file changes", "refused", { main = [[
local m = require("m")
local one = m.new(1)
one.value = 2
one.held = 3
one.other = 4
one:set("a")]], m = [[
local C = {}
C.__index = C
function C:set(x) self.value = x end
local M = {}
function M.new(value) return setmetatable({ value = value, held = nil }, C) end
return M]] } },
{ "44 functions that another file replaces", "refused", { main = [[
local m = require("m")
m.change = function(x) return x + 1 end
m.stated = function(x) return x + 1 end
m.stated = function(x) return x:upper() end
function m.first() return 1 end]], m = [[
local M = { change = function(x) return x end, stated = nil }
--: is(M.stated, Optional(Function({ Number }, { Number })))
function M.first() return 2 end
return M]] } },
{ "44 what a function of another file returns is kept", "refused", { main = [[
local m = require("m")
local x = m.memo("a", |k| -> k:len())
return x + 1]], m = [[
local cache = {}
local M = {}
function M.memo(k, f) if not cache[k] then cache[k] = f(k) end return cache[k] end
return M]] } },
{ "44 the order of another file's values", "refused", { main = [[
local m = require("m")
return m.tools.less(1, 2), m.tools.less("a", "b")]], m = [[
return { tools = { less = function(a, b) return a < b end } }]] } },
{ "44 a list of another file with a further item", "refused", { main = [[
local m = require("m")
table.insert(m.items, 3)
m.items[4] = 4
table.insert(m.items, "a")
table.insert(m.empty, 1)
m.record["a" .. "b"] = 1
for k, v in pairs(m.record) do local x = k:upper() local y = v + 1 end]], m = [[
return { items = { 1, 2 }, empty = {}, record = { a = 1 } }]] } },
{ "44 a table of another file without a declared type", "refused", { main = [[
--: Song = { name = String }
local m = require("m")
local function f(song) --: is(song, Song)
	return song.name
end
return f(m.song)]], m = [[
return { song = { name = "a" } }]] } },
{ "44 a wrong argument that another file uses deep inside", "refused", { main = [[
local m = require("m")
m.each({ "a" }, |x| -> x)
m.each({ 1 }, |x| -> x:upper())]], m = [[
local M = {}
function M.each(list, f) for _, x in ipairs(list) do local y = f(x) + 1 end end
return M]] } },
{ "44 extends in a file that isn't required", "refused", { main = [[
local a = require("a")
require("b")
return a]], a = [[
local types = require("types")
local function f(x, g) --: is(x, types.Dog); is(g, Function({ types.Animal }, {}))
	g(x)
end
return f]], b = [[
local types = require("types")
--: extends(types.Dog, types.Animal)
return 1]], types = [[
--: Dog = { name = String }
--: Animal = { name = String }
return 1]] } },
{ "44 extends in a file that another one requires", "passes", { main = [[
require("a")
local types = require("types")
local function f(x, g) --: is(x, types.Dog); is(g, Function({ types.Animal }, {}))
	g(x)
end
return f]], a = [[
return require("b")]], b = [[
local types = require("types")
--: extends(types.Dog, types.Animal)
return 1]], types = [[
--: Dog = { name = String }
--: Animal = { name = String }
return 1]] } },
{ "45 a table of another file as a type", "passes", { main = [[
local m = require("m")
local function f(x) --: is(x, m.kept)
	x[1] = "a"
end
local function g(x) --: is(x, m.C)
	return x.value + 1
end
return g(m.new())]], m = [[
local kept = {}
local C = {}
C.__index = C
local M = {}
function M.new() kept[#kept + 1] = 1 return setmetatable({ value = 1 }, C) end
return M]] } },
{ "45 keys that another file reads", "refused", { main = [[
local m = require("m")
m.set("a")
for k in pairs(m.by) do local x = k + 1 end]], m = [[
local M = { by = {} }
function M.set(k) M.by[k] = true end
return M]] } },
{ "46 a number that another file sets", "passes", { main = [[
local m = require("m")
m.v = 1
return m.use()]], m = [[
local M = {}
M.v = nil
function M.use() return M.v and M.v + 1 end
return M]] } },
{ "46 a number that another file sets wrongly", "refused", { main = [[
local m = require("m")
m.v = "a"
return m.use()]], m = [[
local M = {}
M.v = nil
function M.use() return M.v and M.v + 1 end
return M]] } },
{ "46 a number, by comparing that another file sets", "passes", { main = [[
local m = require("m")
m.v = 1
return m.use()]], m = [[
local M = {}
M.v = nil
function M.use() return M.v and M.v < 3 end
return M]] } },
{ "46 a number, by comparing that another file sets wrongly", "refused", { main = [[
local m = require("m")
m.v = "a"
return m.use()]], m = [[
local M = {}
M.v = nil
function M.use() return M.v and M.v < 3 end
return M]] } },
{ "46 a text, by comparing that another file sets", "passes", { main = [[
local m = require("m")
m.v = "a"
return m.use()]], m = [[
local M = {}
M.v = nil
function M.use() return M.v and M.v < "c" end
return M]] } },
{ "46 a text, by comparing that another file sets wrongly", "refused", { main = [[
local m = require("m")
m.v = 1
return m.use()]], m = [[
local M = {}
M.v = nil
function M.use() return M.v and M.v < "c" end
return M]] } },
{ "46 two that are compared that another file sets", "passes", { main = [[
local m = require("m")
m.v = 1
return m.use()]], m = [[
local M = {}
M.v = nil
M.w = nil
function M.use() return M.v and M.w and M.v < M.w and M.v + 1 end
return M]] } },
{ "46 two that are compared that another file sets wrongly", "refused", { main = [[
local m = require("m")
m.v = "a"
return m.use()]], m = [[
local M = {}
M.v = nil
M.w = nil
function M.use() return M.v and M.w and M.v < M.w and M.v + 1 end
return M]] } },
{ "46 compared, then compared with a third that another file sets", "refused", { main = [[
local m = require("m")
m.v = 1
return m.use()]], m = [[
local M = {}
M.v = nil
M.w = nil
M.u = nil
function M.use() return M.v and M.w and M.u and M.w < M.u and M.v < M.w and M.u + 1 end
return M]] } },
{ "46 compared, then compared with a third that another file sets wrongly", "refused", { main = [[
local m = require("m")
m.v = "a"
return m.use()]], m = [[
local M = {}
M.v = nil
M.w = nil
M.u = nil
function M.use() return M.v and M.w and M.u and M.w < M.u and M.v < M.w and M.u + 1 end
return M]] } },
{ "46 a declared type that another file sets", "passes", { main = [[
local m = require("m")
m.v = m.Song("a")
return m.use()]], m = [[
local M = {}
--: Song = { name = String }
local function f(s) --: is(s, Song)
	return s.name
end
M.Song = function(n) local s = { name = n } --: is(s, Song)
	return s
end
M.v = nil
function M.use() return M.v and f(M.v) end
return M]] } },
{ "46 a declared type that another file sets wrongly", "refused", { main = [[
local m = require("m")
m.v = { name = 1 }
return m.use()]], m = [[
local M = {}
--: Song = { name = String }
local function f(s) --: is(s, Song)
	return s.name
end
M.Song = function(n) local s = { name = n } --: is(s, Song)
	return s
end
M.v = nil
function M.use() return M.v and f(M.v) end
return M]] } },
{ "46 a type and one that extends it that another file sets", "passes", { main = [[
local m = require("m")
m.v = m.dog()
return m.use()]], m = [[
local M = {}
--: Animal = { name = String }
--: Dog = { name = String }
--: extends(Dog, Animal)
local function f(a) --: is(a, Animal)
	return a.name
end
local function g(d) --: is(d, Dog)
	return d.name
end
M.v = nil
function M.use() local v = M.v return v and g(v) .. f(v) end
function M.animal() local a = { name = "a" } --: is(a, Animal)
	return a
end
function M.dog() local d = { name = "a" } --: is(d, Dog)
	return d
end
return M]] } },
{ "46 a type and one that extends it that another file sets wrongly", "refused", { main = [[
local m = require("m")
m.v = m.animal()
return m.use()]], m = [[
local M = {}
--: Animal = { name = String }
--: Dog = { name = String }
--: extends(Dog, Animal)
local function f(a) --: is(a, Animal)
	return a.name
end
local function g(d) --: is(d, Dog)
	return d.name
end
M.v = nil
function M.use() local v = M.v return v and g(v) .. f(v) end
function M.animal() local a = { name = "a" } --: is(a, Animal)
	return a
end
function M.dog() local d = { name = "a" } --: is(d, Dog)
	return d
end
return M]] } },
{ "46 the same, the other way around that another file sets", "passes", { main = [[
local m = require("m")
m.v = m.dog()
return m.use()]], m = [[
local M = {}
--: Animal = { name = String }
--: Dog = { name = String }
--: extends(Dog, Animal)
local function f(a) --: is(a, Animal)
	return a.name
end
local function g(d) --: is(d, Dog)
	return d.name
end
M.v = nil
function M.use() local v = M.v return v and f(v) .. g(v) end
function M.animal() local a = { name = "a" } --: is(a, Animal)
	return a
end
function M.dog() local d = { name = "a" } --: is(d, Dog)
	return d
end
return M]] } },
{ "46 the same, the other way around that another file sets wrongly", "refused", { main = [[
local m = require("m")
m.v = m.animal()
return m.use()]], m = [[
local M = {}
--: Animal = { name = String }
--: Dog = { name = String }
--: extends(Dog, Animal)
local function f(a) --: is(a, Animal)
	return a.name
end
local function g(d) --: is(d, Dog)
	return d.name
end
M.v = nil
function M.use() local v = M.v return v and f(v) .. g(v) end
function M.animal() local a = { name = "a" } --: is(a, Animal)
	return a
end
function M.dog() local d = { name = "a" } --: is(d, Dog)
	return d
end
return M]] } },
{ "46 one of two types that another file sets", "passes", { main = [[
local m = require("m")
m.v = 1
return m.use()]], m = [[
local M = {}
local function f(x) --: is(x, OneOf(String, Number))
	return x
end
M.v = nil
function M.use() return M.v and f(M.v) end
return M]] } },
{ "46 one of two types that another file sets wrongly", "refused", { main = [[
local m = require("m")
m.v = {}
return m.use()]], m = [[
local M = {}
local function f(x) --: is(x, OneOf(String, Number))
	return x
end
M.v = nil
function M.use() return M.v and f(M.v) end
return M]] } },
{ "46 one of two types, and then only one that another file sets", "passes", { main = [[
local m = require("m")
m.v = 1
return m.use()]], m = [[
local M = {}
local function f(x) --: is(x, OneOf(String, Number))
	return x
end
M.v = nil
function M.use() local v = M.v return v and (tostring(f(v)) .. v + 1) end
return M]] } },
{ "46 one of two types, and then only one that another file sets wrongly", "refused", { main = [[
local m = require("m")
m.v = "a"
return m.use()]], m = [[
local M = {}
local function f(x) --: is(x, OneOf(String, Number))
	return x
end
M.v = nil
function M.use() local v = M.v return v and (tostring(f(v)) .. v + 1) end
return M]] } },
{ "46 one of two types, and one of two others that another file sets", "passes", { main = [[
local m = require("m")
m.v = 1
return m.use()]], m = [[
local M = {}
local function f(x) --: is(x, OneOf(String, Number))
	return x
end
local function g(x) --: is(x, OneOf(Boolean, Number))
	return x
end
M.v = nil
function M.use() local v = M.v return v and f(v) and g(v) end
return M]] } },
{ "46 one of two types, and one of two others that another file sets wrongly", "refused", { main = [[
local m = require("m")
m.v = "a"
return m.use()]], m = [[
local M = {}
local function f(x) --: is(x, OneOf(String, Number))
	return x
end
local function g(x) --: is(x, OneOf(Boolean, Number))
	return x
end
M.v = nil
function M.use() local v = M.v return v and f(v) and g(v) end
return M]] } },
{ "46 tested for a type that another file sets", "passes", { main = [[
local m = require("m")
m.v = 1
return m.use()]], m = [[
local M = {}
M.v = nil
function M.use() if type(M.v) == "number" then return M.v + 1 end return 0 end
return M]] } },
{ "46 tested for a type that another file sets wrongly", "refused", { main = [[
local m = require("m")
m.v = "a"
return m.use()]], m = [[
local M = {}
M.v = nil
function M.use() if type(M.v) == "number" then return M.v + 1 end return 0 end
return M]] } },
{ "46 tested for a type, with something for each that another file sets", "refused", { main = [[
local m = require("m")
m.v = "a"
return m.use()]], m = [[
local M = {}
M.v = nil
function M.use() local v = M.v if type(v) == "number" then return v + 1 elseif v then return #v:upper() end return 0 end
return M]] } },
{ "46 tested for a type, with something for each that another file sets wrongly", "refused", { main = [[
local m = require("m")
m.v = {}
return m.use()]], m = [[
local M = {}
M.v = nil
function M.use() local v = M.v if type(v) == "number" then return v + 1 elseif v then return #v:upper() end return 0 end
return M]] } },
{ "46 a list that another file sets", "passes", { main = [[
local m = require("m")
m.v = { 1 }
return m.use()]], m = [[
local M = {}
local function f(l) --: is(l, List(Number))
	return #l
end
M.v = nil
function M.use() return M.v and f(M.v) end
return M]] } },
{ "46 a list that another file sets wrongly", "refused", { main = [[
local m = require("m")
m.v = { "a" }
return m.use()]], m = [[
local M = {}
local function f(l) --: is(l, List(Number))
	return #l
end
M.v = nil
function M.use() return M.v and f(M.v) end
return M]] } },
{ "46 a function of a stated type that another file sets", "passes", { main = [[
local m = require("m")
m.v = |x| -> x + 1
return m.use()]], m = [[
local M = {}
local function f(g) --: is(g, Function({ Number }, { Number }))
	return g(1)
end
M.v = nil
function M.use() return M.v and f(M.v) end
return M]] } },
{ "46 a function of a stated type that another file sets wrongly", "refused", { main = [[
local m = require("m")
m.v = |x| -> x .. "a"
return m.use()]], m = [[
local M = {}
local function f(g) --: is(g, Function({ Number }, { Number }))
	return g(1)
end
M.v = nil
function M.use() return M.v and f(M.v) end
return M]] } },
{ "46 a function that is only called that another file sets wrongly", "refused", { main = [[
local m = require("m")
m.v = |x| -> x + 1
return m.use()]], m = [[
local M = {}
M.v = nil
function M.use() return M.v and M.v(1) end
return M]] } },
{ "46 one of some texts that another file sets", "refused", { main = [[
local m = require("m")
m.v = "a"
return m.use()]], m = [[
local M = {}
local function f(s) --: is(s, OneOf("a", "b"))
	return s
end
M.v = nil
function M.use() local v = M.v return v and f(v) and v:upper() end
return M]] } },
{ "46 one of some texts that another file sets wrongly", "refused", { main = [[
local m = require("m")
m.v = "c"
return m.use()]], m = [[
local M = {}
local function f(s) --: is(s, OneOf("a", "b"))
	return s
end
M.v = nil
function M.use() local v = M.v return v and f(v) and v:upper() end
return M]] } },
{ "46 on and off that another file sets", "passes", { main = [[
local m = require("m")
m.v = true
return m.use()]], m = [[
local M = {}
M.v = false
function M.use() return M.v and 1 end
return M]] } },
{ "46 on and off that another file sets wrongly", "refused", { main = [[
local m = require("m")
m.v = 1
return m.use()]], m = [[
local M = {}
M.v = false
function M.use() return M.v and 1 end
return M]] } },
{ "46 on and off, by way of a local that another file sets", "passes", { main = [[
local m = require("m")
m.v = true
return m.use()]], m = [[
local M = {}
local is = false
M.v = is
function M.use() return M.v and 1 end
return M]] } },
{ "46 on and off, by way of a local that another file sets wrongly", "refused", { main = [[
local m = require("m")
m.v = 1
return m.use()]], m = [[
local M = {}
local is = false
M.v = is
function M.use() return M.v and 1 end
return M]] } },
{ "46 nil by way of a function that another file sets", "passes", { main = [[
local m = require("m")
m.v = 1
return m.use()]], m = [[
local M = {}
local function none() return nil end
M.v = none()
function M.use() return M.v and M.v + 1 end
return M]] } },
{ "46 nil by way of a function that another file sets wrongly", "refused", { main = [[
local m = require("m")
m.v = "a"
return m.use()]], m = [[
local M = {}
local function none() return nil end
M.v = none()
function M.use() return M.v and M.v + 1 end
return M]] } },
{ "46 on, or a number that another file sets", "passes", { main = [[
local m = require("m")
m.v = 1
return m.use()]], m = [[
local M = {}
M.v = false
if M.v then M.v = 1 end
function M.use() return 1 end
return M]] } },
{ "46 on, or a number that another file sets wrongly", "refused", { main = [[
local m = require("m")
m.v = "a"
return m.use()]], m = [[
local M = {}
M.v = false
if M.v then M.v = 1 end
function M.use() return 1 end
return M]] } },
{ "46 anything but nil that another file sets", "passes", { main = [[
local m = require("m")
m.v = 1
return m.use()]], m = [[
local M = {}
local held = {} --: is(held, Map(Number, Boolean))
M.v = nil
function M.use() if M.v then held[M.v] = true end end
return M]] } },
{ "46 anything but nil that another file sets wrongly", "refused", { main = [[
local m = require("m")
m.v = "a"
return m.use()]], m = [[
local M = {}
local held = {} --: is(held, Map(Number, Boolean))
M.v = nil
function M.use() if M.v then held[M.v] = true end end
return M]] } },
{ "46 a value that is handed on to another function that another file sets", "passes", { main = [[
local m = require("m")
m.v = 1
return m.use()]], m = [[
local M = {}
local function f(x) return x + 1 end
M.v = nil
function M.use() local v = M.v local w = v return w and f(w) end
return M]] } },
{ "46 a value that is handed on to another function that another file sets wrongly", "refused", { main = [[
local m = require("m")
m.v = "a"
return m.use()]], m = [[
local M = {}
local function f(x) return x + 1 end
M.v = nil
function M.use() local v = M.v local w = v return w and f(w) end
return M]] } },
{ "46 a value that is only printed that another file sets wrongly", "refused", { main = [[
local m = require("m")
m.v = 1
return m.use()]], m = [[
local M = {}
M.v = nil
function M.use() return tostring(M.v) end
return M]] } },
{ "46 an object of a class that another file sets", "passes", { main = [[
local m = require("m")
m.v = m.new(2)
return m.use()]], m = [[
local M = {}
local C = {}
C.__index = C
function C:get() return self.n end
function M.new(n) return setmetatable({ n = n }, C) end
local function f(c) --: is(c, C)
	return c:get()
end
M.v = nil
function M.use() return M.v and f(M.v) end
M.first = M.new(1)
return M]] } },
{ "46 an object of a class that another file sets wrongly", "refused", { main = [[
local m = require("m")
m.v = { n = 1 }
return m.use()]], m = [[
local M = {}
local C = {}
C.__index = C
function C:get() return self.n end
function M.new(n) return setmetatable({ n = n }, C) end
local function f(c) --: is(c, C)
	return c:get()
end
M.v = nil
function M.use() return M.v and f(M.v) end
M.first = M.new(1)
return M]] } },
{ "47 a list for a map with numbers", "refused", { main = [[
local function f(m) --: is(m, Map(Number, String))
	return m[1]
end
local function g(l) --: is(l, List(String))
	return f(l)
end
return g({ "a" })]] } },
{ "47 a map with numbers for a list", "refused", { main = [[
local function f(l) --: is(l, List(String))
	return #l
end
local function g(m) --: is(m, Map(Number, String))
	return f(m)
end
return g({ [5] = "a" })]] } },
{ "47 '#', ipairs and table.insert with a map with numbers", "refused", { main = [[
local function f(m) --: is(m, Map(Number, String))
	for _, x in ipairs(m) do print(x) end
	table.insert(m, "a")
	return #m
end
return f({})]] } },
{ "47 pairs and keys with a map with numbers", "passes", { main = [[
local function f(m) --: is(m, Map(Number, String))
	for k, x in pairs(m) do m[k] = x .. "a" end
	m[7] = nil
	return m[5] or next(m)
end
return f({ [5] = "a" })]] } },
{ "47 one table as a list and as a map", "refused", { main = [[
local function f(m) --: is(m, Map(Number, String))
	return m[1]
end
local function g(l) --: is(l, List(String))
	return #l
end
local t = { "a" }
return g(t) .. f(t)]] } },
{ "47 one table as a map and counted", "refused", { main = [[
local function f(m) --: is(m, Map(Number, String))
	return m[1]
end
local t = {}
t[5] = "a"
f(t)
return #t]] } },
{ "47 a list with numbers that aren't in order", "passes", { main = [[
local t = {}
t[2] = "b"
t[1] = "a"
return #t .. table.concat(t)]] } },
{ "47 a list of another file as a map", "refused", { main = [[
local m = require("m")
local function f(t) --: is(t, Map(Number, Number))
	return t[1]
end
return f(m.all)]], m = [[
local M = { all = {} }
function M.put(x) --: is(x, Number)
	M.all[#M.all + 1] = x
end
return M]] } },
{ "47 a table of another file with numbers, as a list", "passes", { main = [[
local m = require("m")
m.put(1, "a")
return #m.all]], m = [[
local M = { all = {} }
function M.put(i, x) --: is(i, Number); is(x, String)
	M.all[i] = x
end
return M]] } },
{ "47 a table of another file with numbers, as a map", "refused", { main = [[
local m = require("m")
local function f(t) --: is(t, Map(Number, String))
	return t[1]
end
return f(m.all)]], m = [[
local M = { all = {} }
function M.put(i, x) --: is(i, Number); is(x, String)
	M.all[i] = x
end
return M]] } },
{ "47 a map of another file with texts, as a map", "refused", { main = [[
local m = require("m")
local function f(t) --: is(t, Map(String, Number))
	return t.a
end
m.put("a", 1)
return f(m.all)]], m = [[
local M = { all = {} }
function M.put(i, x) --: is(i, String); is(x, Number)
	M.all[i] = x
end
return M]] } },
{ "47 a set for a map and a map for a set", "refused", { main = [[
local function f(m) --: is(m, Map(String, Boolean))
	m.a = false
end
local function g(s) --: is(s, Set(String))
	s.a = true
end
local function h(s, m) --: is(s, Set(String)); is(m, Map(String, Boolean))
	f(s)
	g(m)
end
return h({}, {})]] } },
{ "47 a table that is made as a list and used as a declared type", "refused", { main = [[
--: Song = { name = String }
local function f(s) --: is(s, Song)
	return s.name
end
local t = { name = "a" }
for i = 1, 3 do t[i] = "b" end
return f(t)]] } },
{ "47 a declared type and then a list", "refused", { main = [==[
--: Song = { name = String }
local function f(s) --: is(s, Song)
	return s.name
end
local t = { name = "a" }
f(t)
t[#t + 1] = "b"
return t[1]]==] } },
{ "48 a function with one result for a type with two", "refused", { main = [[
local function f(g) --: is(g, Function({}, { Number, Optional(String) }))
	local a, b = g()
	return a, b
end
local function one() return 1 end
return f(one)]] } },
{ "48 a function that returns what another one returns", "refused", { main = [[
local function f(g) --: is(g, Function({}, { Number, Optional(String) }))
	local a, b = g()
	return a, b
end
local function one() return 1 end
local function two() return 1, "a" end
f(function() return two() end)
return f(function() return one() end)]] } },
{ "48 a function without a result for a type with an optional one", "refused", { main = [[
local function f(g) --: is(g, Function({}, { Optional(Number) }))
	local a = g()
	return a
end
f(function() end)
return f(function() return 1 end)]] } },
{ "48 a function that never returns for a type with two results", "passes", { main = [[
local function f(g, is) --: is(g, Function({}, { Number, String })); is(is, Boolean)
	if is then return g() end
	return 1, "a"
end
return f(function() error("no") end, false)]] } },
{ "48 a function with some results for a type without any", "passes", { main = [[
local function f(g) --: is(g, Function({}, {}))
	g()
end
return f(function() return 1, 2 end)]] } },
{ "48 a call of functions with one and two results", "refused", { main = [[
local f = function() return 1 end
if tostring(f) == "x" then f = function() return 1, 2 end end
local a = f()
return a]] } },
{ "48 a call of functions with no result and one", "passes", { main = [[
local f = function() end
if tostring(f) == "x" then f = function() return 1 end end
f()]] } },
{ "48 a call of functions of which one never returns", "passes", { main = [[
local f = function() error("no") end
if tostring(f) ~= "x" then f = function() return 1, 2 end end
local a, b = f()
return a + b]] } },
{ "48 functions with another number of results in another file", "refused", { main = [[
local m = require("m")
m.run = function() return 1 end
return m.go()]], m = [[
local M = {}
M.run = function() return 1, 2 end
function M.go() return M.run() end
return M]] } },
{ "48 a function that calls itself", "passes", { main = [[
local function f(g) --: is(g, Function({ Number }, { Number, Number }))
	return g(3)
end
local function down(n) if n > 0 then return down(n - 1) end return 1, 2 end
return f(down)]] } },
{ "49 a test that can't fail, and code after it", "passes", { main = [[
--: A = { name = Optional(String) }
local function g(f, a) --: is(f, A); is(a, Optional(String))
	if type(f) ~= "function" then error("no") end
	if not a then return 0 end
	local function inner() return #a end
	return inner() + #a
end
return g]] } },
{ "49 code after all cases are handled", "passes", { main = [[
local function g(f, a) --: is(f, OneOf(String, Number)); is(a, Optional(String))
	if type(f) == "string" then return 1 elseif type(f) == "number" then return 2 end
	if not a then return 0 end
	local function inner() return #a end
	return inner()
end
return g(1, "a")]] } },
{ "49 a test of what the type says already", "passes", { main = [[
local function g(f, a) --: is(f, Number); is(a, Optional(String))
	if type(f) ~= "number" then error("no") end
	if not a then return 0 end
	return #a
end
return g(1, "a")]] } },
{ "49 a mistake after a test that can't fail", "passes", { main = [[
local function g(f) --: is(f, Number)
	if f then return 1 end
	return f.name
end
return g(1)]] } },
{ "49 a test that can't fail of a field", "passes", { main = [[
--: A = { kind = "a", name = String }
local function g(f) --: is(f, A)
	if type(f.name) == "string" then return 1 end
	return 2
end
return g({ kind = "a", name = "b" })]] } },
{ "50 a list in a field that is a map", "refused", { main = [[
local function f(r, l) --: is(r, { m = Map(Number, Number) }); is(l, List(Number))
	r.m = l
end
return f({ m = {} }, {})]] } },
{ "51 a test for nil of what was just set", "passes", { main = [[
local map = {} --: is(map, Map(String, Number))
map.a = 5
local value = map.a
if value ~= nil then return value + 1 end
return nil]] } },
{ "52 either, and tested for one", "passes", { main = [[
require("a")
require("b")
return 1]], a = [[
local m = require("m")
m.v = 1
return 1]], b = [[
local m = require("m")
m.v = "a"
return 1]], m = [[
local M = {}
M.v = nil
local function either(x) --: is(x, OneOf(Number, String))
	return x
end
local function text(x) --: is(x, String)
	return x
end
local function letter(x) --: is(x, OneOf("a", "b"))
	return x
end
function M.use()
	local v = M.v
	if v then
		either(v)
		if type(v) == "number" then return v + 1 end
	end
	return 0
end
return M]] } },
{ "52 letters where a text will do", "refused", { main = [[
require("a")
require("b")
return 1]], a = [[
local m = require("m")
m.v = "a"
return 1]], b = [[
local m = require("m")
m.v = "c"
return 1]], m = [[
local M = {}
M.v = nil
local function either(x) --: is(x, OneOf(Number, String))
	return x
end
local function text(x) --: is(x, String)
	return x
end
local function letter(x) --: is(x, OneOf("a", "b"))
	return x
end
function M.use() local v = M.v if v then text(v) letter(v) end return 1 end
return M]] } },
{ "52 items by a key that isn't set yet", "refused", { main = [[
require("a")
require("b")
return 1]], a = [[
local m = require("m")
return #m.all]], b = [[
local m = require("m")
m.key = "a"
return 1]], m = [[
local M = { all = {} }
M.key = nil
function M.put(value) if M.key then M.all[M.key] = value end end
return M]] } },
{ "52 a field handed on by another module", "refused", { main = [[
local a = require("a")
require("m").v = "a"
return (a.get() or 1) + 1]], a = [[
local m = require("m")
return { get = function() return m.v end }]], m = [[
local M = {}
M.v = nil
local function either(x) --: is(x, OneOf(Number, String))
	return x
end
local function text(x) --: is(x, String)
	return x
end
local function letter(x) --: is(x, OneOf("a", "b"))
	return x
end
return M]] } },
{ "52 a handler that others give and others call", "refused", { main = [[
require("a")
require("b")
return 1]], a = [[
local m = require("m")
m.on = |x| -> x + 1
return 1]], b = [[
local m = require("m")
m.fire("a")
return 1]], m = [[
local M = {}
M.on = nil
function M.fire(...) if M.on then M.on(...) end end
return M]] } },
{ "52 compared with what is held", "refused", { main = [[
require("a")
require("b")
return 1]], a = [[
local m = require("m")
return m.less(1)]], b = [[
local m = require("m")
return m.less("b")]], m = [[
local M = {}
M.v = nil
function M.less(a) return M.v and a < M.v end
return M]] } },
{ "52 either, and then a number, after a test", "refused", { main = [[
require("a")
require("b")
return 1]], a = [[
local m = require("m")
m.v = 1
return 1]], b = [[
local m = require("m")
m.v = "a"
return 1]], m = [[
local M = {}
M.v = nil
local function either(x) --: is(x, OneOf(Number, String))
	return x
end
local function text(x) --: is(x, String)
	return x
end
local function number(x) --: is(x, Number)
	return x
end
function M.use() local v = M.v if v then either(v) number(v) end return 1 end
return M]] } },
{ "52 either, tested, and something for the rest", "refused", { main = [[
require("a")
require("b")
return 1]], a = [[
local m = require("m")
m.v = 1
return 1]], b = [[
local m = require("m")
m.v = "a"
return 1]], m = [[
local M = {}
M.v = nil
local function either(x) --: is(x, OneOf(Number, String))
	return x
end
local function text(x) --: is(x, String)
	return x
end
local function number(x) --: is(x, Number)
	return x
end
function M.use() local v = M.v if v then either(v) if type(v) == "number" then return 1 else return number(v) end end return 1 end
return M]] } },
{ "52 put here, read there, by way of a table", "refused", { main = [[
require("a")
require("b")
return 1]], a = [[
local m = require("m")
m.put("a")
return 1]], b = [[
local m = require("m")
local kept = m.kept
local at = kept and kept.at
return at and at + 1]], m = [[
local M = {}
local held = nil
M.kept = nil
function M.put(x) held = x end
function M.make() local box = { at = held } M.kept = box end
return M]] } },
{ "52 a type that is only named, read and set", "passes", { main = [[
require("a")
require("b")
return 1]], a = [[
local m = require("m")
local function f(s) --: is(s, m.State)
	return s.value and s.value + 1
end
return { f = f }]], b = [[
local m = require("m")
local function f(s) --: is(s, m.State)
	s.value = "a"
end
return { f = f }]], m = [[
local State = { value = nil }
return { n = State.value and 1 or 2 }]] } },
{ "52 a type that is handed to a function that others give", "refused", { main = [[
require("a")
require("b")
return 1]], a = [[
local m = require("m")
m.each(|s| -> s.value and s.value + 1)
return 1]], b = [[
local m = require("m")
m.each(function(s) s.value = "a" end)
return 1]], m = [[
local M = {}
local State = { value = nil }
function M.each(f) f(State) end
return M]] } },
{ "52 a list that each call makes", "refused", { main = [[
require("a")
require("b")
return 1]], a = [[
local m = require("m")
local t = m.make()
t[1] = 1
return #t]], b = [[
local m = require("m")
local t = m.make()
t.a = "a"
return t.a]], m = [[
local M = {}
function M.make() return {} end
return M]] } },
{ "52 a number that others set, read wrongly", "refused", { main = [[
require("a")
require("b")
return 1]], a = [[
local m = require("m")
m.v = 1
return 1]], b = [[
local m = require("m")
return m.v and #m.v]], m = [[
local M = {}
M.v = nil
local function either(x) --: is(x, OneOf(Number, String))
	return x
end
local function text(x) --: is(x, String)
	return x
end
local function number(x) --: is(x, Number)
	return x
end
function M.use() local v = M.v if v then number(v) end return 1 end
return M]] } },
{ "52 a map with numbers that others use as one", "refused", { main = [[
require("a")
require("b")
return 1]], a = [[
local m = require("m")
local function f(t) --: is(t, Map(Number, String))
	return t[1]
end
return f(m.all)]], b = [[
local m = require("m")
return #m.all]], m = [[
local M = { all = {} }
local function f(t) --: is(t, Map(Number, String))
	return t[1]
end
function M.use() return f(M.all) end
return M]] } },
{ "52 a table with items by a held text", "refused", { main = [[
require("a")
require("b")
return 1]], a = [[
local m = require("m")
return m.all and #m.all]], b = [[
local m = require("m")
local function f(t) --: is(t, Map(String, String))
	return t.a
end
return m.all and f(m.all)]], m = [[
local M = {}
M.all = nil
local at = nil
function M.go() at = "b" end
function M.make() local t = {} if at then t[at] = "a" end M.all = t end
return M]] } },
{ "52 on or off, or a number, asked for", "refused", { main = [[
require("a")
require("b")
return 1]], a = [[
local m = require("m")
m.v = true
return 1]], b = [[
local m = require("m")
m.v = 1
return 1]], m = [[
local M = {}
M.v = nil
local function either(x) --: is(x, OneOf(Number, String))
	return x
end
local function text(x) --: is(x, String)
	return x
end
local function number(x) --: is(x, Number)
	return x
end
M.v = false
function M.use() local v = M.v if v then number(v) end return 1 end
return M]] } },
{ "52 a class that others only get by an object", "refused", { main = [[
require("a")
require("b")
return 1]], a = [[
local m = require("m")
local l = m.first.limit
return l and l + 1]], b = [[
local m = require("m")
m.first.set("a")
return 1]], m = [[
local C = {}
C.__index = C
C.limit = nil
function C.set(n) C.limit = n end
return { first = setmetatable({ n = 1 }, C) }]] } },
{ "52 known by way of a table, asked for either", "refused", { main = [[
require("a")
require("b")
return 1]], a = [[
local m = require("m")
if m.kept then m.kept.at = "a" end
return 1]], b = [[
local m = require("m")
if m.kept then m.kept.at = 1 end
return 1]], m = [[
local M = {}
local held = nil
M.kept = nil
local function either(x) --: is(x, OneOf(Number, String))
	return x
end
function M.put() held = 1 end
function M.make() local box = { at = held } M.kept = box end
function M.use() local at = M.kept and M.kept.at return at and either(at) end
return M]] } },
{ "52 what a handler returns, always handed on", "refused", { main = [[
require("a")
require("b")
return 1]], a = [[
local m = require("m")
local x = m.twice()
return x + 1]], b = [[
local m = require("m")
m.set(|| -> "a")
return 1]], m = [[
local M = {}
local on = nil
function M.set(f) on = f end
function M.twice() if not on then error("none") end return on() end
function M.check() local x, y = M.twice() return x and y and 1 end
return M]] } },
{ "53 a field after ?. whose value clears the local", "refused", [[
--: T = { n = Number }
local t = nil --: is(t, Optional(T))
t = { n = 1 }
local function clear() t = nil return 1 end
t?.n = clear()
return 1]] },
{ "53 the same with +=", "refused", [[
--: T = { n = Number }
local t = nil --: is(t, Optional(T))
t = { n = 1 }
local function clear() t = nil return 1 end
t?.n += clear()
return 1]] },
{ "53 an item after ?. whose key clears the local", "refused", [[
local t = nil --: is(t, Optional(List(Number)))
t = { 1 }
local function clear() t = nil return 1 end
t?.[clear()] = 1
return 1]] },
{ "54 a number that is cleared later, asked for either", "refused", { main = [[
require("a")
require("b")
return 1]], a = [[
local m = require("m")
m.v = 2
return 1]], b = [[
local m = require("m")
m.v = "a"
return 1]], m = [[
local M = {}
M.v = 1
local function either(x) --: is(x, OneOf(Number, String))
	return x
end
function M.clear() M.v = nil end
function M.use() local v = M.v return v and either(v) end
return M]] } },
{ "54 off, and cleared later", "refused", { main = [[
require("a")
require("b")
return 1]], a = [[
local m = require("m")
m.v = true
return 1]], b = [[
local m = require("m")
m.v = 1
return 1]], m = [[
local M = {}
M.v = false
function M.clear() M.v = nil end
return M]] } },
{ "55 a field that only a later object has: read directly", "refused", { main = [[
local C = {}
C.__index = C
local c = setmetatable({}, C)
local d = setmetatable({ name = "a" }, C)
return c.name:upper()]] } },
{ "55 a field that only a later object has: in a list", "refused", { main = [[
local C = {}
C.__index = C
local all = { setmetatable({}, C), setmetatable({ name = "a" }, C) }
return all[1] and all[1].name:upper()]] } },
{ "55 a field that only a later object has: used as a type that it extends", "refused", { main = [[
--: Shape = { name = String }
local function use(s) --: is(s, Shape)
	return s.name:upper()
end
local C = {}
C.__index = C
local c = setmetatable({ n = 1 }, C)
local d = setmetatable({ n = 1, name = "a" }, C)
--: extends(C, Shape)
return use(c)]] } },
{ "56 extends: the method is missing", "refused", { main = [[
--: Shape = { name = String, area = Method({ Number }, { Number }) }
local C = {}
C.__index = C
local c = setmetatable({ name = "a" }, C)
--: extends(C, Shape)
return 1]] } },
{ "56 extends: the field is missing", "refused", { main = [[
--: Shape = { name = String, area = Method({ Number }, { Number }) }
local C = {}
C.__index = C
function C:area(n) --: is(n, Number)
	return n
end
local c = setmetatable({}, C)
--: extends(C, Shape)
return 1]] } },
{ "56 extends: the field is missing in one of two", "refused", { main = [[
--: Shape = { name = String, area = Method({ Number }, { Number }) }
local C = {}
C.__index = C
function C:area(n) --: is(n, Number)
	return n
end
local c = setmetatable({}, C)
local d = setmetatable({ name = "a" }, C)
--: extends(C, Shape)
return 1]] } },
{ "56 extends: the field is nil", "refused", { main = [[
--: Shape = { name = String, area = Method({ Number }, { Number }) }
local C = {}
C.__index = C
function C:area(n) --: is(n, Number)
	return n
end
local c = setmetatable({ name = nil }, C)
--: extends(C, Shape)
return 1]] } },
{ "56 extends: the field has another type", "refused", { main = [[
--: Shape = { name = String, area = Method({ Number }, { Number }) }
local C = {}
C.__index = C
function C:area(n) --: is(n, Number)
	return n
end
local c = setmetatable({ name = 1 }, C)
--: extends(C, Shape)
return 1]] } },
{ "56 extends: the field has another type inside", "refused", { main = [[
--: Shape = { name = List(String) }
local C = {}
C.__index = C
local c = setmetatable({ name = { 1 } }, C)
--: extends(C, Shape)
return 1]] } },
{ "56 extends: the method returns another type", "refused", { main = [[
--: Shape = { name = String, area = Method({ Number }, { Number }) }
local C = {}
C.__index = C
function C:area(n) --: is(n, Number)
	return "a"
end
local c = setmetatable({ name = "a" }, C)
--: extends(C, Shape)
return 1]] } },
{ "56 extends: the method may return nil", "refused", { main = [[
--: Shape = { name = String, area = Method({ Number }, { Number }) }
local C = {}
C.__index = C
function C:area(n) --: is(n, Number)
	if n > 1 then return n end
	return nil
end
local c = setmetatable({ name = "a" }, C)
--: extends(C, Shape)
return 1]] } },
{ "56 extends: the method takes another type", "refused", { main = [[
--: Shape = { name = String, area = Method({ Number }, { Number }) }
local C = {}
C.__index = C
function C:area(n) --: is(n, String)
	return 1
end
local c = setmetatable({ name = "a" }, C)
--: extends(C, Shape)
return 1]] } },
{ "56 extends: a field instead of a method", "refused", { main = [[
--: Shape = { name = String, area = Method({ Number }, { Number }) }
local C = {}
C.__index = C
local c = setmetatable({ name = "a", area = 1 }, C)
--: extends(C, Shape)
return 1]] } },
{ "56 extends: a method instead of a field", "refused", { main = [[
--: Shape = { name = String, area = Method({ Number }, { Number }) }
local C = {}
C.__index = C
function C:area(n) --: is(n, Number)
	return n
end
function C:name() return "a" end
--: extends(C, Shape)
return 1]] } },
{ "56 extends: a declared type with a method that is missing", "refused", { main = [[
--: Shape = { name = String, area = Method({ Number }, { Number }) }
--: C = { name = String }
--: extends(C, Shape)
return 1]] } },
{ "56 extends: a class that is only a table", "refused", { main = [[
--: Shape = { name = String, area = Method({ Number }, { Number }) }
local C = { name = 'a' }
--: extends(C, Shape)
return 1]] } },
{ "57 an item after ?. of a local that a function clears", "passes", { main = [[
local t = { 1 } --: is(t, Optional(List(Number)))
local function clear() t = nil return 1 end
local v = t?.[1]
clear()
return v]] } },
{ "57 fields after ?. of a local that a function clears", "passes", { main = [[
local C = {}
C.__index = C
function C:get(n) return self.n + n end
local o = setmetatable({ n = 1 }, C) --: is(o, Optional(C))
local function clear() o = nil return 1 end
return o?.get and o?.n]] } },
{ "57 two ?. and a local that a function clears", "passes", { main = [[
--: T = { n = Number, sub = Optional(T) }
local t = nil --: is(t, Optional(T))
t = { n = 1, sub = { n = 2 } }
local function clear() t = nil return 1 end
local r = t?.sub?.n
clear()
return r]] } },
{ "57 an item after ?. that is set, cleared by its key", "refused", { main = [[
local t = nil --: is(t, Optional(List(Number)))
t = { 1 }
local function clear() t = nil return 1 end
t?.[clear()] = 1
return 1]] } },
{ "58 either a number or a text, and compared", "refused", { main = [[
require("a")
require("b")
return 1]], a = [[
local m = require("m")
m.v = 1
return 1]], b = [[
local m = require("m")
m.v = "a"
return 1]], m = [[
local M = {}
M.v = nil
M.w = nil
local function either(x) --: is(x, OneOf(Number, String))
	return x
end
function M.use() local v, w = M.v, M.w return v and w and either(v) and v < w end
return M]] } },
{ "60 the first result of a type is always there", "passes", { main = [[
--: Lib = { make = Function({ Number }, { Optional(Number) }), two = Function({ Number }, { Optional(Number), Optional(String) }) }
local function use(lib, n) --: is(lib, Lib); is(n, Number)
	local _, a = pcall(function() return assert(lib.make(n)) end)
	local _, b = pcall(function() return assert((lib.two(n))) end)
	return tostring(lib.make(n)) .. tostring(lib.two(n)) .. tostring(a) .. tostring(b)
end
return use({ make = |n| -> n, two = function(n) if n > 1 then return n end return nil, "why" end }, 1)]] } },
{ "60 a function of a type that gives nothing on one path", "refused", { main = [[
--: Lib = { make = Function({ Number }, { Optional(Number) }), two = Function({ Number }, { Optional(Number), Optional(String) }) }
local function use(lib, n) --: is(lib, Lib); is(n, Number)
	local _, a = pcall(function() return assert(lib.make(n)) end)
	local _, b = pcall(function() return assert((lib.two(n))) end)
	return tostring(lib.make(n)) .. tostring(lib.two(n)) .. tostring(a) .. tostring(b)
end
return use({ make = function(n) if n > 1 then return n end end, two = function(n) return n, "a" end }, 1)]] } },
{ "60 the same by way of another function", "refused", { main = [[
--: Lib = { make = Function({ Number }, { Optional(Number) }), two = Function({ Number }, { Optional(Number), Optional(String) }) }
local function use(lib, n) --: is(lib, Lib); is(n, Number)
	local _, a = pcall(function() return assert(lib.make(n)) end)
	local _, b = pcall(function() return assert((lib.two(n))) end)
	return tostring(lib.make(n)) .. tostring(lib.two(n)) .. tostring(a) .. tostring(b)
end
local function inner(n) if n > 1 then return n end end
return use({ make = function(n) return inner(n) end, two = function(n) return n, "a" end }, 1)]] } },
{ "60 the same by way of a function that is handed in", "refused", { main = [[
--: Lib = { make = Function({ Number }, { Optional(Number) }), two = Function({ Number }, { Optional(Number), Optional(String) }) }
local function use(lib, n) --: is(lib, Lib); is(n, Number)
	local _, a = pcall(function() return assert(lib.make(n)) end)
	local _, b = pcall(function() return assert((lib.two(n))) end)
	return tostring(lib.make(n)) .. tostring(lib.two(n)) .. tostring(a) .. tostring(b)
end
local function call(f, n) return f(n) end
return use({ make = function(n) return call(function(m) if m > 1 then return m end end, n) end, two = function(n) return n, "a" end }, 1)]] } },
{ "60 a circle that ends with nothing", "refused", { main = [[
--: Lib = { make = Function({ Number }, { Optional(Number) }), two = Function({ Number }, { Optional(Number), Optional(String) }) }
local function use(lib, n) --: is(lib, Lib); is(n, Number)
	local _, a = pcall(function() return assert(lib.make(n)) end)
	local _, b = pcall(function() return assert((lib.two(n))) end)
	return tostring(lib.make(n)) .. tostring(lib.two(n)) .. tostring(a) .. tostring(b)
end
local function down(n) --: is(n, Number)
	if n > 3 then return down(n - 1) elseif n > 2 then return n end
end
return use({ make = down, two = function(n) return n, "a" end }, 1)]] } },
{ "60 a circle that ends with nil", "passes", { main = [[
--: Lib = { make = Function({ Number }, { Optional(Number) }), two = Function({ Number }, { Optional(Number), Optional(String) }) }
local function use(lib, n) --: is(lib, Lib); is(n, Number)
	local _, a = pcall(function() return assert(lib.make(n)) end)
	local _, b = pcall(function() return assert((lib.two(n))) end)
	return tostring(lib.make(n)) .. tostring(lib.two(n)) .. tostring(a) .. tostring(b)
end
local function down(n) --: is(n, Number)
	if n > 3 then return down(n - 1) elseif n > 2 then return n end
	return nil
end
return use({ make = down, two = function(n) return n, "a" end }, 1)]] } },
{ "60 one that hands its arguments on", "refused", { main = [[
--: Lib = { make = Function({ Number }, { Optional(Number) }), two = Function({ Number }, { Optional(Number), Optional(String) }) }
local function use(lib, n) --: is(lib, Lib); is(n, Number)
	local _, a = pcall(function() return assert(lib.make(n)) end)
	local _, b = pcall(function() return assert((lib.two(n))) end)
	return tostring(lib.make(n)) .. tostring(lib.two(n)) .. tostring(a) .. tostring(b)
end
local function all(...) return ... end
local function none() return all() end
return use({ make = function(n) return none() end, two = function(n) return n, "a" end }, 1)]] } },
{ "60 a function of the library that can give nothing", "refused", { main = [[
local function use(take) --: is(take, Function({ String }, { Optional(Number) }))
	return tostring(take(""))
end
return use(string.byte)]] } },
{ "60 one of the library that can give nothing, returned", "refused", { main = [[
local function take(list) --: is(list, List(Number))
	--: returns(Optional(Number))
	return table.remove(list)
end
return tostring(take({}))]] } },
{ "60 one of the library that gives nil", "passes", { main = [[
local function find(text) --: is(text, String)
	--: returns(Optional(String))
	return text:match("a")
end
local function number(text) --: is(text, String)
	--: returns(Optional(Number))
	return tonumber(text)
end
return tostring(find("b")) .. tostring(number("b"))]] } },
{ "60 one that never returns", "passes", { main = [[
--: Lib = { make = Function({ Number }, { Optional(Number) }), two = Function({ Number }, { Optional(Number), Optional(String) }) }
local function use(lib, n) --: is(lib, Lib); is(n, Number)
	local _, a = pcall(function() return assert(lib.make(n)) end)
	local _, b = pcall(function() return assert((lib.two(n))) end)
	return tostring(lib.make(n)) .. tostring(lib.two(n)) .. tostring(a) .. tostring(b)
end
return use({ make = function(n) if n > 1 then return n end error("no") end, two = function(n) while true do if n > 0 then return n, "a" end end end }, 2)]] } },
{ "60 a method that gives nothing on one path", "refused", { main = [[
--: Shape = { size = Method({}, { Optional(Number) }) }
local C = {}
C.__index = C
function C:size() if self.n > 1 then return self.n end end
--: extends(C, Shape)
local function use(s) --: is(s, Shape)
	return tostring(s:size())
end
return use(setmetatable({ n = 1 }, C))]] } },
{ "60 the first without a type may give nothing", "refused", { main = [[
local function f(n) if n > 1 then return n end end
return tostring(f(1))]] } },
{ "61 a pattern in a parameter, its first result", "passes", { main = [[
local function f(a, b) --: is(a, String); is(b, String)
	return a:match(b)
end
return tostring(f("a", "b"))]] } },
{ "61 a pattern in a parameter, with a capture", "passes", { main = [[
local function f(a, b) --: is(a, String); is(b, String)
	return a:match(b)
end
return tostring(f("a", "(a)"))]] } },
{ "61 a match in parentheses of a function with a type", "passes", { main = [[
local function f(a) --: is(a, String)
	--: returns(Optional(String))
	return (a:match("^a(.*)$"))
end
return tostring(f("a"))]] } },
{ "62 a test that can't fail, whose code goes on", "passes", { main = [[
local n = 0
local function count() n = n + 1 end
local text = "a"
if text then count() end
return n]] } },
{ "62 the same with a type", "passes", { main = [[
local n = 0
local function count() n = n + 1 end
local function f(x) --: is(x, Number)
	if x ~= nil then count() end
	return n
end
return f(1)]] } },
{ "63 a function that always ends in an error, for one with a result", "passes", { main = [[
--: Two = Function({ Number }, { Optional(Number), Number })
--: Many = Function({ Number }, { Optional(Number), Rest(Number) })
--: One = Function({ Number }, { Optional(Number) })
local function use(f) --: is(f, One)
	return pcall(function() return tostring(f(1)) end)
end
return tostring((use(function(n) error("no") end)))]] } },
{ "63 the same by way of another function", "passes", { main = [[
--: Two = Function({ Number }, { Optional(Number), Number })
--: Many = Function({ Number }, { Optional(Number), Rest(Number) })
--: One = Function({ Number }, { Optional(Number) })
local function fail(n) error("no") end
local function use(f) --: is(f, One)
	return pcall(function() return tostring(f(1)) end)
end
return tostring((use(function(n) if n > 5 then return n end return fail(n) end)))]] } },
{ "63 nothing, where more may follow the first", "refused", { main = [[
--: Two = Function({ Number }, { Optional(Number), Number })
--: Many = Function({ Number }, { Optional(Number), Rest(Number) })
--: One = Function({ Number }, { Optional(Number) })
local function use(f) --: is(f, Many)
	return tostring(f(1))
end
return use(function(n) if n > 5 then return n, n end end)]] } },
{ "63 nothing, where the second can't be nil", "refused", { main = [[
--: Two = Function({ Number }, { Optional(Number), Number })
--: Many = Function({ Number }, { Optional(Number), Rest(Number) })
--: One = Function({ Number }, { Optional(Number) })
local function use(f) --: is(f, Two)
	return tostring(f(1))
end
return use(function(n) if n > 5 then return n, n end end)]] } },
{ "63 nothing at all, where the second can't be nil", "refused", { main = [[
--: Two = Function({ Number }, { Optional(Number), Number })
--: Many = Function({ Number }, { Optional(Number), Rest(Number) })
--: One = Function({ Number }, { Optional(Number) })
local function use(f) --: is(f, Two)
	return tostring(f(1))
end
return use(function(n) end)]] } },
{ "63 nothing for a function without results", "passes", { main = [[
local function use(f) --: is(f, Function({}, {}))
	f()
end
use(function() end)
return 1]] } },
{ "63 a class that is a declared type", "refused", { main = [[
--: Named = { name = String }
local C = { name = "c" }
C.__index = C
--: is(C, Named)
return C.name]] } },
{ "64 one of two missing results can't be nil", "refused", { main = [[
--: Three = Function({ Number }, { Number, Number, Optional(Number) })
local function use(f) --: is(f, Three)
	return f(1)
end
return (use(function(n) return n end))]] } },
{ "66 a local between functions of the library", "passes", [[
local M = {}
--: Album = { title = String }; Song = { album = Optional(Album) }
function M.f(song, list, names) --: is(song, Song); is(list, List(String)); is(names, Map(String, String))
	local album = song.album
	if album then
		local n = math.max(1, #list)
		table.insert(list, tostring(n):upper())
		return album.title
	end
	return nil
end
local s = { album = { title = "a" } } --: is(s, Song)
return M.f(s, { "a" }, { a = "b" })]] },
{ "66 a local in a loop and after it", "passes", [[
local M = {}
--: Album = { title = String }; Song = { album = Optional(Album) }
function M.f(song, list, names) --: is(song, Song); is(list, List(String)); is(names, Map(String, String))
	local album = song.album
	if album then
		for _ = 1, 3 do table.insert(list, album.title) end
		return album.title
	end
	return nil
end
local s = { album = { title = "a" } } --: is(s, Song)
return M.f(s, { "a" }, { a = "b" })]] },
{ "66 a local after gsub", "passes", [[
local M = {}
--: Album = { title = String }; Song = { album = Optional(Album) }
function M.f(song, list, names) --: is(song, Song); is(list, List(String)); is(names, Map(String, String))
	local album = song.album
	if album then
		local _ = ("a"):gsub("a", "b")
		return album.title
	end
	return nil
end
local s = { album = { title = "a" } } --: is(s, Song)
return M.f(s, { "a" }, { a = "b" })]] },
{ "66 a local after sort", "passes", [[
local M = {}
--: Album = { title = String }; Song = { album = Optional(Album) }
function M.f(song, list, names) --: is(song, Song); is(list, List(String)); is(names, Map(String, String))
	local album = song.album
	if album then
		table.sort(list)
		return album.title
	end
	return nil
end
local s = { album = { title = "a" } } --: is(s, Song)
return M.f(s, { "a" }, { a = "b" })]] },
{ "66 a local after a map is assigned", "passes", [[
local M = {}
--: Album = { title = String }; Song = { album = Optional(Album) }
function M.f(song, list, names) --: is(song, Song); is(list, List(String)); is(names, Map(String, String))
	local album = song.album
	if album then
		for key in pairs(names) do names[key] = "x" end
		return album.title
	end
	return nil
end
local s = { album = { title = "a" } } --: is(s, Song)
return M.f(s, { "a" }, { a = "b" })]] },
{ "66 a table for the functions with computed keys", "passes", [[
local key = "a"
local t, by_key = {}, {}
t.f = function(x) return x + 1 end
by_key[key] = function(x) return x + 2 end
local f = by_key.a
return t.f(1) + (f and f(1) or 0)]] },
{ "66 the items of an instance in a field", "passes", [[
local C = {}
C.__index = C
function C:add(x) self.items[#self.items + 1] = x end
local c = setmetatable({ items = {} }, C)
c:add("a")
local x = c.items[1]
if x then return x:upper() end]] },
{ "66 items of an instance in the literal", "refused", [[
local C = {}
C.__index = C
local c = setmetatable({ 1, 2 }, C)
return c]] },
{ "66 pairs over an instance", "refused", [[
local C = {}
C.__index = C
local c = setmetatable({ a = 1 }, C)
for k, v in pairs(c) do local _ = k, v end
return 1]] },
{ "66 the length of an instance", "refused", [[
local C = {}
C.__index = C
local c = setmetatable({ a = 1 }, C)
return #c]] },
{ "66 compared with a third that another file sets, with a type", "passes", { main = [[
local m = require("m")
m.v = 1
return m.use()]], m = [[
local M = {}
M.v = nil --: is(M.v, Optional(Number))
M.w = nil
M.u = nil
function M.use() return M.v and M.w and M.u and M.w < M.u and M.v < M.w and M.u + 1 end
return M]] } },
{ "66 a loop that tests again in each round", "passes", [[
--: Node = { next = Optional(Node), n = Number }
local function sum(node) --: is(node, Node)
	local total = 0
	while node.next do
		total = total + node.next.n
		node = node.next
	end
	for _ = 1, 2 do
		if node.next then total = total + node.next.n end
	end
	return total
end
return sum({ n = 1, next = { n = 2, next = nil } })]] },
{ "66 a field that a loop sets", "refused", [[
local t = { at = nil } --: is(t, { at = Optional(Number) })
for i = 1, 2 do t.at = i end
return t.at + 1]] },
{ "66 a captured local that a loop sets", "refused", [[
local last = nil
local function get() return last end
last = 1
for i = 1, 2 do last = i end
return last + 1, get()]] },
{ "66 either a text or a number, and compared with another field", "passes", { main = [[
local m = require("m")
return m.use()]], m = [[
local M = {}
M.v = nil
M.w = nil
local function either(x) --: is(x, OneOf(String, Number))
	return x
end
function M.use() local v, w = M.v, M.w return v and w and either(v) and v < w end
return M]] } },
{ "67 a key that is a number or a name", "refused", [[
local function f(t, x) --: is(t, Map(OneOf(String, Number), Number)); is(x, Boolean)
	local k = 1
	if x then k = "name" end
	if t.name then
		t[k] = nil
		return t.name + 1
	end
	return 0
end
return f({ name = 1 }, true)]] },
{ "67 a number as a key leaves the names alone", "passes", [[
local function f(t, x) --: is(t, Map(OneOf(String, Number), Number)); is(x, Boolean)
	local k = 1
	if x then k = 2 end
	if t.name then
		t[k] = nil
		return t.name + 1
	end
	return 0
end
return f({ name = 1 }, true)]] },
{ "67 the second class that a field holds, set by another file", "passes", { main = [[
local m = require("m")
m.v = m.b()
return 1]], m = [[
local M = {}
local A, B = {}, {}
A.__index = A
B.__index = B
function M.a() return setmetatable({ x = 1 }, A) end
function M.b() return setmetatable({ x = "a" }, B) end
M.v = M.a()
M.v = M.b()
return M]] } },
{ "67 a third class that a field doesn't hold, set by another file", "refused", { main = [[
local m = require("m")
m.v = m.c()
return 1]], m = [[
local M = {}
local A, B, C = {}, {}, {}
A.__index = A
B.__index = B
C.__index = C
function M.a() return setmetatable({ x = 1 }, A) end
function M.b() return setmetatable({ x = "a" }, B) end
function M.c() return setmetatable({ x = "a" }, C) end
M.v = M.a()
M.v = M.b()
return M]] } },
{ "67 a function of the library that others replace by one without a result", "refused", { main = [[
local m = require("m")
m.set(function(a) end)
return tostring(m.get()("1"))]], m = [[
local M, kept = {}, nil
kept = tonumber
function M.set(f) kept = f end
function M.get() return kept end
return M]] } },
{ "67 a field that is a declared type, set by one that extends it", "passes", { main = [[
local m = require("m")
m.v = m.dog()
return m.v.name]], m = [[
--: Animal = { name = String }
--: Dog = { name = String }
--: extends(Dog, Animal)
local M = {}
function M.animal() local a = { name = "a" } --: is(a, Animal)
	return a end
function M.dog() local a = { name = "a" } --: is(a, Dog)
	return a end
M.v = M.animal()
return M]] } },
{ "67 a field that is a declared type, set by the one that it extends", "refused", { main = [[
local m = require("m")
m.v = m.animal()
return m.v.name]], m = [[
--: Animal = { name = String }
--: Dog = { name = String }
--: extends(Dog, Animal)
local M = {}
function M.animal() local a = { name = "a" } --: is(a, Animal)
	return a end
function M.dog() local a = { name = "a" } --: is(a, Dog)
	return a end
M.v = M.dog()
return M]] } },
{ "68 a second result that another file hands in", "refused", { main = [[
local m = require("m")
m.set(function() return 1, "x" end)
local _, x = m.get()
return x]], m = [[
local kept, M = nil, {}
function M.set(f) kept = f end
function M.get() if kept then return kept() end return nil end
local _, second = M.get()
M.second = second
return M]] } },
{ "68 a second result of what others set, that is used", "refused", { main = [[
local m = require("m")
m.reply = function() return 1, 2, 3 end
local _, x = m.asked()
return x]], m = [[
local M = {}
M.reply = nil
function M.ask() if M.reply then local _, b = M.reply() return b end return nil end
function M.asked() if M.reply then return M.reply() end return nil end
return M]] } },
{ "69 an assignment in a loop is the cause", "refused", [[
--: Song = { album = Optional(String), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
local function f(song, list) --: is(song, Song); is(list, List(Song))
	if song.album then
		for _, other in ipairs(list) do other.album = nil end
		return song.album:upper()
	end
	return ""
end
local s = { album = "a", n = 1 } --: is(s, Song)
clear({ album = nil, n = 1 })
return f(s, { s })]] },
{ "69 an assignment in a loop inside a loop is the cause", "refused", [[
--: Song = { album = Optional(String), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
local function f(song, list) --: is(song, Song); is(list, List(Song))
	if song.album then
		for _ = 1, 2 do for _, other in ipairs(list) do if other.n > 1 then other.album = nil end end end
		return song.album:upper()
	end
	return ""
end
local s = { album = "a", n = 1 } --: is(s, Song)
clear({ album = nil, n = 1 })
return f(s, { s })]] },
{ "69 a loop that changes nothing", "refused", [[
--: Song = { album = Optional(String), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
local function f(song, list) --: is(song, Song); is(list, List(Song))
	if song.album then
		local n = 0
		for _, other in ipairs(list) do n = n + other.n end
		return song.album:upper()
	end
	return ""
end
local s = { album = "a", n = 1 } --: is(s, Song)
clear({ album = nil, n = 1 })
return f(s, { s })]] },
{ "69 a loop with a call", "refused", [[
--: Song = { album = Optional(String), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
local function f(song, list) --: is(song, Song); is(list, List(Song))
	if song.album then
		for _, other in ipairs(list) do clear(other) end
		return song.album:upper()
	end
	return ""
end
local s = { album = "a", n = 1 } --: is(s, Song)
clear({ album = nil, n = 1 })
return f(s, { s })]] },
{ "69 a call of our own after one of the library", "refused", [[
--: Song = { album = Optional(String), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
local function f(song, list) --: is(song, Song); is(list, List(Song))
	if song.album then
		local n = math.max(1, 2)
		clear(song)
		return song.album:upper()
	end
	return ""
end
local s = { album = "a", n = 1 } --: is(s, Song)
clear({ album = nil, n = 1 })
return f(s, { s })]] },
{ "69 a call of our own before one of the library", "refused", [[
--: Song = { album = Optional(String), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
local function f(song, list) --: is(song, Song); is(list, List(Song))
	if song.album then
		clear(song)
		local n = math.max(1, 2)
		return song.album:upper()
	end
	return ""
end
local s = { album = "a", n = 1 } --: is(s, Song)
clear({ album = nil, n = 1 })
return f(s, { s })]] },
{ "69 a call of the library", "refused", [[
--: Song = { album = Optional(String), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
local function f(song, list) --: is(song, Song); is(list, List(Song))
	if song.album then
		local n = math.max(1, 2)
		return song.album:upper()
	end
	return ""
end
local s = { album = "a", n = 1 } --: is(s, Song)
clear({ album = nil, n = 1 })
return f(s, { s })]] },
{ "69 a call of the library with a function", "refused", [[
--: Song = { album = Optional(String), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
local function f(song, list) --: is(song, Song); is(list, List(Song))
	if song.album then
		local _, n = pcall(function() clear(song) return 1 end)
		return song.album:upper()
	end
	return ""
end
local s = { album = "a", n = 1 } --: is(s, Song)
clear({ album = nil, n = 1 })
return f(s, { s })]] },
{ "69 an assignment after a call", "refused", [[
--: Song = { album = Optional(String), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
local function f(song, list) --: is(song, Song); is(list, List(Song))
	if song.album then
		clear(list[1] or song)
		song.n = 2
		(list[1] or song).album = nil
		return song.album:upper()
	end
	return ""
end
local s = { album = "a", n = 1 } --: is(s, Song)
clear({ album = nil, n = 1 })
return f(s, { s })]] },
{ "69 an assignment on one branch, a call on the other", "refused", [[
--: Song = { album = Optional(String), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
local function f(song, list) --: is(song, Song); is(list, List(Song))
	if song.album then
		if song.n > 1 then clear(song) else (list[1] or song).album = nil end
		return song.album:upper()
	end
	return ""
end
local s = { album = "a", n = 1 } --: is(s, Song)
clear({ album = nil, n = 1 })
return f(s, { s })]] },
{ "69 an assignment on one branch, read on the other", "refused", [[
--: Song = { album = Optional(String), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
local function f(song, list) --: is(song, Song); is(list, List(Song))
	if song.album then
		local n = math.max(1, 2)
		if song.n > 1 then (list[1] or song).album = nil else return song.album:upper() end
		return song.album:upper()
	end
	return ""
end
local s = { album = "a", n = 1 } --: is(s, Song)
clear({ album = nil, n = 1 })
return f(s, { s })]] },
{ "69 an assignment below the use in a loop", "refused", [[
--: Song = { album = Optional(String), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
local function f(song, list) --: is(song, Song); is(list, List(Song))
	if song.album then
		for _, other in ipairs(list) do
			local x = song.album:upper()
			other.album = nil
		end
		return song.album:upper()
	end
	return ""
end
local s = { album = "a", n = 1 } --: is(s, Song)
clear({ album = nil, n = 1 })
return f(s, { s })]] },
{ "69 in a function after a call", "refused", [[
--: Song = { album = Optional(String), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
local function f(song, list) --: is(song, Song); is(list, List(Song))
	if song.album then
		local n = math.max(1, 2)
		local function g() return song.album:upper() end
		return song.album:upper()
	end
	return ""
end
local s = { album = "a", n = 1 } --: is(s, Song)
clear({ album = nil, n = 1 })
return f(s, { s })]] },
{ "69 an iterator of our own", "refused", [[
--: Song = { album = Optional(String), n = Number }
local function clear(song) --: is(song, Song)
	song.album = nil
end
local function f(song, list) --: is(song, Song); is(list, List(Song))
	if song.album then
		local function step() clear(song) return nil end
		for _ in step do end
		return song.album:upper()
	end
	return ""
end
local s = { album = "a", n = 1 } --: is(s, Song)
clear({ album = nil, n = 1 })
return f(s, { s })]] },
{ "70 lost on one branch, never tested on the other", "refused", [[
--: Song = { album = Optional(String) }
local function f(song, other, on) --: is(song, Song); is(other, Song); is(on, Boolean)
	if on then
		if song.album then other.album = nil end
	else
		song.album = "b"
	end
	return song.album:upper()
end
return f({ album = "a" }, { album = "a" }, true)]] },
{ "70 never tested on the first branch, lost on the other", "refused", [[
--: Song = { album = Optional(String) }
local function f(song, other, on) --: is(song, Song); is(other, Song); is(on, Boolean)
	if on then
		other = song
	else
		song.album = "b"
		other.album = nil
	end
	return song.album:upper()
end
return f({ album = "a" }, { album = "a" }, true)]] },
{ "70 lost on both branches, by an assignment on the second", "refused", [[
--: Song = { album = Optional(String) }
local function f(song, other, on) --: is(song, Song); is(other, Song); is(on, Boolean)
	if not song.album then return "" end
	if on then
		math.max(1, 2)
	else
		other.album = nil
	end
	return song.album:upper()
end
return f({ album = "a" }, { album = "a" }, true)]] },
{ "71 a loop after a repeat that always continues", "refused", [[
local n = 0
repeat
	n += 1
	if n then continue end
	n += 1
until n > 1
for _ = 1, 2 do
	local bad = ({ "a" })[1]
	while true do
		n = n + #bad
		bad = nil
	end
end
return n]] },
{ "71 the test after a continue, of a local before the loop", "refused", [[
local x, n = 1, 0 --: is(x, Optional(Number))
repeat
	n += 1
	if n == 1 then x = nil continue end
	x = 2
until x > 1
return n]] },
{ "71 the test after a continue, of a local in the loop", "refused", [[
local n = 0
repeat
	n += 1
	local x = nil
	if n == 1 then continue end
	x = 2
until x > 1
return n]] },
{ "71 after a repeat that is left from a continue", "refused", [[
local x, n = 1, 0 --: is(x, Optional(Number))
repeat
	n += 1
	if n == 2 then x = nil continue end
	x = 2
until n == 2
return x + 1]] },
{ "71 the test after a continue, of a field", "refused", [[
--: T = { x = Optional(Number) }
local n = 0
local function f(t) --: is(t, T)
	repeat
		n += 1
		if n == 1 then t.x = nil continue end
		t.x = 2
	until t.x > 1
end
f({ x = 1 })
return n]] },
{ "71 a function that a local gets after a continue", "refused", [[
local n = 0
local go
repeat
	n += 1
	if n == 1 then continue end
	go = function() return 1 end
until go() == 1
return n]] },
{ "71 a captured local that is assigned after a continue", "refused", [[
local n = 0
local x --: is(x, Number)
local function get() return x end
repeat
	n += 1
	if n == 1 then continue end
	x = 2
until get() + n > 1
return n]] },
{ "71 a local declared after a continue, in the test", "refused", [[
local n = 0
repeat
	n += 1
	if n == 1 then continue end
	local y = 2
until y > 1
return n]] },
{ "71 a repeat with a continue that is right", "passes", [[
local x, n = nil, 0 --: is(x, Optional(Number))
repeat
	n += 1
	if n == 1 then x = 1 continue end
	x = 2
until x > 1
return x + 1]] },
{ "71 a repeat that only a continue leaves", "passes", [[
local n = 0
repeat
	n += 1
	if n > 2 then continue end
	return n
until n > 1
return n + 1]] },
{ "71 a continue in a loop inside a repeat", "passes", [[
local x, n = 1, 0 --: is(x, Optional(Number))
repeat
	n += 1
	for i = 1, 2 do if i == 1 then x = nil continue end x = 3 end
	x = 2
until x > 1
return x + 1]] },
{ "72 a local after a continue that the test doesn't use", "refused", [[
local n = 0
repeat
	n += 1
	if n == 1 then continue end
	local y = "a"
	y = nil
	n += 1
until n > 1
return n]] },
{ "72 a local after a continue that a function in the test uses", "refused", [[
local n = 0
repeat
	n += 1
	if n == 1 then continue end
	local y = nil
	y = 2
	local function get() return y end
	n += get()
until n > 1
return n]] },
{ "72 two continues, a value for each", "refused", [[
local n, x = 0, nil --: is(x, Optional(Number))
repeat
	n += 1
	if n == 1 then x = 1 continue end
	if n == 2 then x = "a" continue end
	x = 3
until n > 2 and #x > 0
return n]] },
{ "72 a continue in a repeat inside a repeat", "refused", [[
local n, x = 0, 1 --: is(x, Optional(Number))
repeat
	repeat
		n += 1
		if n == 1 then x = nil continue end
		x = 1
	until n > 0
until x > 0
return n]] },
{ "72 a field tested in a repeat after a continue", "refused", [[
--: T = { x = Optional(Number) }
local n = 0
local function f(t) --: is(t, T)
	repeat
		n += 1
		if n == 1 then continue end
		if not t.x then return end
	until t.x > 1
end
f({ })
return n]] },
{ "72 a field that has a value at each way to the test", "passes", [[
--: T = { x = Optional(Number) }
local n = 0
local function f(t) --: is(t, T)
	repeat
		n += 1
		if n == 1 then t.x = 1 continue end
		t.x = 2
	until t.x > 1
end
f({ })
return n]] },
{ "72 a table that gets a field after a continue", "refused", [[
local n = 0
repeat
	n += 1
	local t = {}
	if n == 1 then continue end
	t.x = 1
until t.x > 0
return n]] },
{ "72 a block after a continue", "passes", [[
local n = 0
repeat
	n += 1
	if n == 1 then continue end
	do
		local y = 1
		n += y
	end
until n > 1
return n]] },
{ "74 a case of a union that is only read further down", "refused", [[
--: A = { type = "a", f = Number }
--: B = { type = "b", f = String }
--: E = OneOf(A, B)
local C = {}
C.__index = C
function C:write()
	self.k = { type = "a", f = 1 }
end
function C:read()
	local v = self.k --: is(v, E)
	return v.type
end
return 1]] },
{ "74 a case of a union that is only read further down, with its type", "passes", [[
--: A = { type = "a", f = Number }
--: B = { type = "b", f = String }
--: E = OneOf(A, B)
local C = {}
C.__index = C
function C:write()
	local k = { type = "a", f = 1 } --: is(k, E)
	self.k = k
end
function C:read()
	local v = self.k --: is(v, E)
	return v.type
end
return 1]] },
{ "74 a case of a union in a local", "refused", [[
--: A = { type = "a", f = Number }
--: B = { type = "b", f = String }
--: E = OneOf(A, B)
local C = {}
C.__index = C
function C:write()
	local k = { type = "a", f = 1 }
	self.k = k
end
function C:read()
	local v = self.k --: is(v, E)
	return v.type
end
return 1]] },
{ "74 a wrong case of a union that is only read further down", "refused", [[
--: A = { type = "a", f = Number }
--: B = { type = "b", f = String }
--: E = OneOf(A, B)
local C = {}
C.__index = C
function C:write()
	self.k = { type = "a", f = "x" }
end
function C:read()
	local v = self.k --: is(v, E)
	return v.type
end
return 1]] },
{ "74 a case of a union without the field", "refused", [[
--: A = { type = "a", f = Number }
--: B = { type = "b", f = String }
--: E = OneOf(A, B)
local C = {}
C.__index = C
function C:write()
	self.k = { f = 1 }
end
function C:read()
	local v = self.k --: is(v, E)
	return v.type
end
return 1]] },
{ "74 a case of a union with a computed text", "refused", [[
--: A = { type = "a", f = Number }
--: B = { type = "b", f = String }
--: E = OneOf(A, B)
local C = {}
C.__index = C
function C:write()
	self.k = { type = tostring(1), f = 1 }
end
function C:read()
	local v = self.k --: is(v, E)
	return v.type
end
return 1]] },
{ "75 a call inside a function that its type doesn't allow", "refused", [[
local function f(s, n)
	--: is(s, String); is(n, Number)
	--: returns()
	if s then n = n - 1 end
	if n > 0 then f(false, n - 1) end
end
return f]] },
{ "75 a call inside a function that its type allows", "passes", [[
local function f(s, n)
	--: is(s, String); is(n, Number)
	--: returns()
	if s then n = n - 1 end
	if n > 0 then f("a", n - 1) end
end
return f]] },
{ "75 a function further down that its type doesn't allow", "refused", [[
local function g()
	f(false)
end
local function f(s)
	--: is(s, String)
	--: returns(Number)
	if s then return 1 end
	return 2
end
return g]] },
{ "75 two that call each other, and one has a type", "refused", [[
local f
local function g(n)
	if n > 0 then f(false, n - 1) end
end
f = function(s, n)
	--: is(s, String); is(n, Number)
	--: returns()
	if s then g(n) end
end
return g]] },
{ "75 a function of a module that calls itself", "refused", [[
local M = {}
function M.f(s, n)
	--: is(s, String); is(n, Number)
	--: returns()
	if s then n = n - 1 end
	if n > 0 then M.f(false, n - 1) end
end
return M]] },
{ "75 a function of a module above another", "refused", [[
local M = {}
function M.g() M.f(false) end
function M.f(s)
	--: is(s, String)
	--: returns()
	if s then return end
end
return M]] },
{ "75 a method above another", "refused", [[
local C = {}
C.__index = C
function C:g() self:f(false) end
function C:f(s)
	--: is(s, String)
	--: returns()
	if s then return end
end
return C]] },
{ "75 a method that calls itself", "refused", [[
local C = {}
C.__index = C
function C:f(s, n)
	--: is(s, String); is(n, Number)
	--: returns()
	if s then n = n - 1 end
	if n > 0 then self:f(false, n - 1) end
end
return C]] },
{ "75 a method of an instance above it", "refused", [[
local C = {}
C.__index = C
local function g() setmetatable({}, C):f(false) end
function C:f(s)
	--: is(s, String)
	--: returns()
	if s then return end
end
return g]] },
{ "75 a type two lines further down", "refused", [[
--: Hear = Function({ String }, {})
local function f(s) if s then return end end
local function g() f(false) end
--: is(f, Hear)
return g]] },
{ "75 a type after a call", "refused", [[
--: Hear = Function({ String }, {})
local function f(s) if s then return end end
f(false)
--: is(f, Hear)
return f]] },
{ "75 a type of a field after a function that is in it", "refused", [[
--: Hear = Function({ String }, {})
local M = {}
M.f = function(s) if s then return end end
function M.g() M.f(false) end
--: is(M.f, Hear)
return M]] },
{ "75 a local that gets its type later", "refused", [[
local x = nil
local function get() x = false return x end
x = "a"
--: is(x, Optional(String))
return get]] },
{ "75 a captured local with a type", "refused", [[
local x = "a" --: is(x, String)
local function set() x = false end
return set]] },
{ "75 a captured local with a type below its use", "refused", [[
local x = nil
local function set() x = false end
local function get() if x then return 1 end return 2 end
--: is(x, Optional(String))
return { set = set, get = get }]] },
{ "75 a field with a type below its use", "refused", [[
local M = {}
M.x = nil
function M.set() M.x = false end
--: is(M.x, Optional(String))
return M]] },
{ "75 a field with a type, set above it", "refused", [[
local M = {}
M.x = false
M.x = "a"
--: is(M.x, String)
return M]] },
{ "75 a parameter with a type after an assignment", "refused", [[
local function f(p)
	p = p or false
	--: is(p, String)
	return p
end
return f]] },
{ "75 a type that others get for a function that calls itself", "refused", [[
local function f(s, n)
	--: is(s, String); is(n, Number)
	--: returns()
	if n > 0 then f(nil, n - 1) end
end
f("a", 1)
return 1]] },
{ "75 results inside that the type doesn't tell", "passes", [[
local function f(n)
	--: is(n, Number)
	--: returns(Optional(String))
	if n > 0 then local x = f(n - 1) return x end
	return "a"
end
return f]] },
{ "75 results inside that are used as more than the type tells", "refused", [[
local function f(n)
	--: is(n, Number)
	--: returns(Optional(String))
	if n > 0 then return f(n - 1):upper() end
	return "a"
end
return f]] },
{ "76 a field that is another function, with a type", "refused", [[
local M = {}
function M.go() M.f(false) end
local function g(s) if s then return end end
M.f = g --: is(M.f, Function({ String }, {}))
return M]] },
{ "76 a field that is another function, checked before, with a wrong type", "refused", [[
local M = {}
local function g(s) return #s end
g("a")
M.f = g --: is(M.f, Function({ String }, { String }))
return M]] },
{ "76 a field that is another function, with a wrong type", "refused", [[
local M = {}
local function g() return 1 end
M.f = g --: is(M.f, Function({}, { String }))
return M]] },
{ "76 a function that is assigned twice, with a type", "refused", [[
local f = function(s, n)
	if s then return end
end
--: is(f, Function({ String, Number }, {}))
local function go() f(false, 1) end
f = function(s, n) if n > 1 then go() end end
return go]] },
{ "76 a type at the head of the function", "refused", [[
local function f(s, n) --: is(s, String); is(n, Number)
--: returns()
	if s then n = n - 1 end
	if n > 0 then f(false, n - 1) end
end
return f]] },
{ "76 a type at the head of a method", "refused", [[
local C = {}
C.__index = C
function C:f(s) --: is(s, String)
--: returns()
	if s then return end
	self:f(false)
end
return C]] },
{ "76 a type at the head that isn't true", "refused", [[
local function f(s) --: is(s, String)
--: returns(Number)
	return s
end
return f]] },
{ "76 a function in a table literal, with a type", "refused", [[
local M = { f = function(s) if s then return end end } --: is(M.f, Function({ String }, {}))
function M.go() M.f(false) end
return M]] },
{ "76 a field of an instance, with a type below", "refused", [[
local C = {}
C.__index = C
local function new() return setmetatable({ x = false }, C) end
function C:set()
	self.x = "a" --: is(self.x, String)
end
return { new = new, C = C }]] },
{ "76 a function without a name that gets one, with a type", "refused", [[
local f
f = function(s)
	--: is(s, String)
	--: returns()
	if s then f(false) end
end
return f]] },
{ "76 a type of a local before its function", "refused", [[
local f --: is(f, Function({ String }, {}))
f = function(s) if s then f(false) end end
return f]] },
{ "76 another name for a function, with a type", "refused", [[
local function g(s) if s then return end end
local f = g --: is(f, Function({ String }, {}))
f(false)
return f]] },
{ "76 functions in a circle, one with a type", "refused", [[
local M = {}
function M.a(n) if n > 0 then M.b(false) end end
function M.b(s)
	--: is(s, String)
	--: returns()
	if s then M.a(1) end
end
return M]] },
{ "76 a function with a type that another file calls wrongly", "refused", { main = [[
local m = require("m")
m.f(false)
return 1]], m = [[
local M = {}
function M.f(s)
	--: is(s, String)
	--: returns()
	if s then return end
end
return M]] } },
{ "76 a function with a type that a map holds", "refused", [[
local M, name = {}, "f"
function M.f(s)
	--: is(s, String)
	--: returns()
	if s then return end
end
local f = M[name]
if f then f(false) end
return M]] },
{ "76 an item with a type after another", "refused", [[
local t = {}
t[1] = false
t[1] = "a" --: is(t[1], String)
return #t[1] ]] },
{ "76 a type for a function in a table that is passed", "refused", [[
local M = {}
function M.f(s)
	--: is(s, String)
	--: returns()
	if s then return end
end
local function use(m) --: is(m, { f = Function({ Boolean }, {}) })
	m.f(false)
end
use(M)
return M]] },
{ "77 a local with a type before its function", "refused", [[
local f --: is(f, Function({ Number }, { Number }))
local function g(n) return f(n) end
f = function(n) if n > 0 then return g(n - 1) end return n end
return g(1)]] },
{ "77 a local with a type before its function, which it isn't", "refused", [[
local f --: is(f, Function({ Number }, { Number }))
f = function(n) return tostring(n) end
return f(1)]] },
{ "77 a local with a type before its function, called before", "refused", [[
local f --: is(f, Function({ Number }, { Number }))
f(1)
f = function(n) return n end
return f(1)]] },
{ "77 a local with a type that isn't one of a function, before its function", "refused", [[
local f --: is(f, Number)
f = function(n) return n end
return f + 1]] },
{ "77 a local with a type before its function and another behind it", "refused", [[
local f --: is(f, Function({ Number }, { Number }))
f = function(n)
	--: is(n, String)
	--: returns(String)
	return n
end
return f("a")]] },
{ "77 a local with a type before a named function", "refused", [[
local f --: is(f, Function({ Number }, { Number }))
local function g(n) return f(n) end
function f(n) if n > 0 then return g(n - 1) end return n end
return g(1)]] },
{ "77 a function that is used where its type is too far", "refused", [[
--: Count = Function({ String }, { Number })
local function f(s) return #s end
local n = f("a")
--: is(f, Count)
return n]] },
{ "78 a wrong type of a function that calls itself", "refused", [[
local function f(n)
	if n > 0 then return f(n - 1) end
	return 1
end
--: is_function(f, Number, { Number })
return f(2)]] },
{ "78 a wrong type of a method that calls itself", "refused", [[
local M = {}
function M.f(n)
	if n > 0 then return M.f(n - 1) end
	return 1
end
--: is_function(M.f, Number, { Number })
return M.f(2)]] },
{ "78 a type that isn't one, of a function that calls itself", "refused", [[
local M = {}
function M.f(n)
	--: is(n, Nubmer)
	--: returns(Number)
	if n > 0 then return M.f(n - 1) end
	return 1
end
return M.f(2)]] },
{ "78 a wrong type that is too far from the function", "refused", [[
local function f(n) return n + 1 end
f(1)
--: is_function(f, Number, { Number })
return f(2)]] },
{ "78 a type that isn't one, too far from the function", "refused", [[
local function f(n) return n + 1 end
f(1)
--: is(f, Functoin)
return f(2)]] },
{ "78 a type that isn't one, of a function", "refused", [[
local function f(n) return n + 1 end
--: is(f, Functoin)
return f(2)]] },
{ "80 found by a search, 1", "refused", { main = [[
--: A = OneOf(A, OneOf)]] } },
{ "80 found by a search, 2", "refused", { main = [[
require("b")]], b = [[
local m = require("m")
do if x then localupper()
end end
m.add(true)]], m = [[
local M = {}
local all = {}
function M.add(x) all[all + 1] = x end
function M.each(f) for _, x in ipairs(all) do f(x) end end
return M]] } },
{ "80 found by a search, 3", "refused", { main = [[
require("b")]], b = [[
local m = require("m")
m.map[1] = nil]], m = [[
local M = {}
M.map = {}
function Mhas() return M.map[k] ~= nil end
return M]] } },
{ "80 found by a search, 4", "refused", { main = [[
require("a")
require("b")]], a = [[
 require("m").set_many(function() return {}, tostring end)]], b = [[
local m = require("m")
do local x, x = m.many() do for k in pairs(x) do y() end
end end]], m = [[
local M = {}
local many = nil
function M.set_many(f) many = f end
function M.many() if many then return many() end end _, second = M.many()
return M]] } },
{ "80 found by a search, 5", "refused", { main = [[
require("b")]], b = [[
local m = require("m")
do local x = m.use() if x then x()
end end]], m = [[
local M = {}
M.u = nil
function M.use() return M.u and M < M and M end
return M]] } },
{ "80 found by a search, 6", "refused", { main = [[
require("b")]], b = [[
 require("m")]], m = [[
local M = {}
M("")
local function sum(l) --: is(l, List(Number))
end
M.v = nil
function Muse() sum(M.v) end
return M]] } },
{ "80 found by a search, 7", "refused", { main = [[
require("b")]], b = [[
local m = require("m")
do if x then local x --
end end
m.reply = tostring]], m = [[
local M = {}
M.reply = nil
function M.ask() if M then local _, b = M.reply(x) return b end end
return M]] } },
{ "80 found by a search, 8", "refused", { main = [[
require("a")]], a = [[
local m = require("m")
do local _, x = m.asked() if x then y = x.name
end end
m.reply = function() return || -> x, true end]], m = [[
local M = {}
M.reply = nil
function M.asked() if M then return M.reply() end end
return M]] } },
{ "81 two captured locals that get each other's value", "refused", { main = [[
local m = require("m")
m.set("a")
return m.get()]], m = [[
local M, a, b = {}, nil, nil
function M.set(v) a = v end
function M.there() b = a end
function M.back() a = b end
function M.get() return b end
return M]] } },
{ "81 two captured locals in a circle, used as String", "refused", { main = [[
local m = require("m")
m.set(1)
return m.get()]], m = [[
local M, a, b = {}, nil, nil
function M.set(v) a = v end
function M.there() b = a end
function M.back() a = b end
function M.get() if b then return b:upper() end return "" end
return M]] } },
{ "81 a field that flows into another, which is used as String", "refused", { main = [[
local m = require("m")
m.x = 5
m.copy()
return m.y()]], m = [[
local M, y = { x = nil }, nil
function M.copy() y = M.x end
function M.y() if y then return y:upper() end return "" end
return M]] } },
{ "81 a field that flows into another, which is used as String, set rightly", "refused", { main = [[
local m = require("m")
m.x = "a"
m.copy()
return m.y()]], m = [[
local M, y = { x = nil }, nil
function M.copy() y = M.x end
function M.y() if y then return y:upper() end return "" end
return M]] } },
{ "81 a field that flows into two others with their own uses", "refused", { main = [[
local m = require("m")
m.x = 5
return 1]], m = [[
local M, y, z = { x = nil }, nil, nil
function M.copy() y = M.x z = M.x end
function M.y() if y then return y + 1 end return 1 end
function M.z() if z then return z:upper() end return "" end
return M]] } },
{ "81 a field of one text only", "refused", { main = [[
local m = require("m")
m.mode = "b"
return 1]], m = [[
local M = { mode = nil }
local function go(mode) --: is(mode, "a")
	return mode
end
function M.go() if M.mode then return go(M.mode) end return "" end
return M]] } },
{ "81 a field of one text only, set rightly", "passes", { main = [[
local m = require("m")
m.mode = "a"
return m.go()]], m = [[
local M = { mode = nil }
local function go(mode) --: is(mode, "a")
	return mode
end
function M.go() if M.mode then return go(M.mode) end return "" end
return M]] } },
{ "81 a field used as a list and compared", "refused", { main = [[
local m = require("m")
m.v = { 1 }
return 1]], m = [[
local M = { v = nil }
local function sum(l) --: is(l, List(Number))
	return #l
end
function M.go() if M.v then return M.v < M.v and sum(M.v) end return 1 end
return M]] } },
{ "81 a module that hands on a field of another", "refused", { main = [[
local a, b = require("a"), require("b")
a.x = 5
return b.get()]], a = [[
return { x = nil }]], b = [[
local a = require("a")
return { get = function() return a.x end }]] } },
{ "81 a module that keeps what it gets from another", "refused", { main = [[
local a, b = require("a"), require("b")
a.set("a")
b.take()
return b.kept()]], a = [[
local M, x = {}, nil
function M.set(v) x = v end
function M.get() return x end
return M]], b = [[
local a = require("a")
local M, y = {}, nil
function M.take() y = a.get() end
function M.kept() return y end
return M]] } },
{ "81 a module that uses what it gets from another as String", "refused", { main = [[
local a, b = require("a"), require("b")
a.set(1)
b.take()
return b.kept()]], a = [[
local M, x = {}, nil
function M.set(v) x = v end
function M.get() return x end
return M]], b = [[
local a = require("a")
local M, y = {}, nil
function M.take() y = a.get() end
function M.kept() if y then return y:upper() end return "" end
return M]] } },
{ "81 a module that uses a field of another as String", "refused", { main = [[
local a, b = require("a"), require("b")
a.x = 1
return b.up()]], a = [[
return { x = nil }]], b = [[
local a = require("a")
return { up = function() if a.x then return a.x:upper() end return "" end }]] } },
{ "81 the same empty table as a list and as a map, in two files", "refused", { main = [[
require("a")
require("b")
return 1]], a = [[
local m = require("m")
local function use(l) --: is(l, List(Number))
	l[1] = 1
end
use(m.t)
return 1]], b = [[
local m = require("m")
local function use(l) --: is(l, Map(String, Number))
	l.a = 1
end
use(m.t)
return 1]], m = [[
return { t = {} }]] } },
{ "81 a number for a field that holds an instance", "refused", { main = [[
local m = require("m")
m.c = 5
return 1]], m = [[
local C = {}
C.__index = C
local M = { c = nil }
function M.start() M.c = setmetatable({ n = 1 }, C) end
function M.n() if M.c then return M.c.n end return 1 end
return M]] } },
{ "81 a circle of extends in two files", "refused", { main = [[
local a, b = require("a"), require("b")
local function use(x) --: is(x, a.C)
	return x.n
end
local d = { n = 1 } --: is(d, a.D)
return use(d) ]], a = [[
--: A = { n = Number }
--: B = { n = Number }
--: C = { n = Number }
--: D = { n = Number }
--: extends(A, B)
return 1]], b = [[
local a = require("a")
--: extends(a.B, a.A)
local function use(x) --: is(x, a.C)
	return x.n
end
local d = { n = 1 } --: is(d, a.A)
return use(d)]] } },
{ "81 a function that a function of a field returns, needs a type", "refused", { main = [[
local m = require("m")
return m.make(1)(2)]], m = [[
local M, kept = {}, nil
function M.make(a) return function(b) kept = b return a end end
function M.kept() return kept end
return M]] } },
{ "81 a field that a field of an instance flows into", "refused", { main = [[
local m = require("m")
local c = m.new()
c.x = 5
return m.up(c)]], m = [[
local C = {}
C.__index = C
local M = {}
function M.new() return setmetatable({ x = nil }, C) end
function M.up(c) --: is(c, C)
	if c.x then return c.x:upper() end
	return ""
end
return M]] } },
{ "81 a boolean field that another file sets to a number", "refused", { main = [[
local m = require("m")
m.on = 1
return 1]], m = [[
local M = { on = false }
function M.is_on() return M.on end
return M]] } },
{ "81 one set twice to the same wrong value in one file", "refused", { main = [[
local m = require("m")
local v = 5
m.x = v
m.x = v
return 1]], m = [[
local M = { x = nil }
function M.up() if M.x then return M.x:upper() end return "" end
return M]] } },
{ "81 a list that holds itself through another file", "refused", { main = [[
local m = require("m")
m.add({})
return #m.all()]], m = [[
local M, all = {}, {}
function M.add(x) all[#all + 1] = x end
function M.all() return all end
return M]] } },
{ "79 any number on one path, where one call can call two", "passes", [[
local function any(...) if #"a" > 1 then return ... end return 1, 2 end
local function one() return 1 end
local pick = #"a" > 0 and any or one
local x = pick()
return x]] },
{ "79 any number on the first path, two on the second", "passes", [[
local function any(...) if #"a" > 1 then return 1, 2 end return ... end
local function one() return 1 end
local pick = #"a" > 0 and any or one
local x = pick()
return x]] },
{ "79 two on each path, through others", "refused", [[
local function two() return 1, 2 end
local function three() return 1, 2, 3 end
local function f(c) if c then return two() end return three() end
local function one() return 1 end
local pick = #"a" > 0 and f or one
local x = pick(true)
return x]] },
{ "79 as many through others as its type says", "passes", [[
local function two() return 1, 2 end
local function f(c)
	--: is(c, Boolean)
	--: returns(Number, Number, Optional(Number))
	if c then return two() end return 1, two()
end
return f]] },
{ "79 more through others than its type says", "refused", [[
local function two() return 1, 2 end
local function f(c)
	--: is(c, Boolean)
	--: returns(Number, Number)
	if c then return two() end return 1, two()
end
return f]] },
{ "79 fewer through others than its type says", "refused", [[
local function two() return 1, 2 end
local function f(c)
	--: is(c, Boolean)
	--: returns(Number, Number, Optional(Number))
	if c then return two() end return two()
end
return f]] },
{ "79 a function that calls itself on one path, counted", "passes", [[
local function f(n)
	--: is(n, Number)
	--: returns(Number, Number, Optional(Number))
	if n > 0 then return f(n - 1) end return 1, 2
end
return f]] },
{ "79 two that call each other, counted", "passes", [[
local M = {}
function M.f(n) if n > 0 then return M.g(n - 1) end return 1, 2 end
function M.g(n) if n > 0 then return M.f(n - 1) end return 1, 2 end
local function use(h) --: is(h, Function({ Number }, { Number, Number, Optional(Number) }))
	return h(1)
end
use(M.f)
return 1]] },
{ "79 two that call each other, with one more", "refused", [[
local M = {}
function M.f(n) if n > 0 then return 1, M.g(n - 1) end return 1, 2 end
function M.g(n) if n > 0 then return M.f(n - 1) end return 1, 2 end
local function use(h) --: is(h, Function({ Number }, { Number, Number }))
	return h(1)
end
use(M.f)
return 1]] },
{ "79 one that never returns on a path", "passes", [[
local function stop() error("x") end
local function f(c)
	--: is(c, Boolean)
	--: returns(Number, Number)
	if c then return stop() end return 1, 2
end
return f]] },
{ "79 the same function twice in what a call can call", "passes", [[
local function f() return 1, 2 end
local pick = #"a" > 0 and f or f
local x = pick()
return x]] },
{ "79 one result through a call and a first", "refused", [[
local function none() end
local function f(c)
	--: is(c, Boolean)
	--: returns(Optional(Number))
	if c then return none() end return 1
end
return f]] },
{ "79 one path is without a result, through two others", "refused", [[
local function none() end
local function again() return none() end
local function f(c)
	--: is(c, Boolean)
	--: returns(Optional(Number))
	if c then return again() end return 1
end
return f]] },
{ "82 found by a search, 2", "refused", { main = [[
--: local first =new()()
return first]] } },
{ "82 found by a search, 3", "refused", { main = [[
 string.gmatch((( log[ 3])), "(") do
repeat
while true do
do
if nil then
if v19 then
end
end
end
end
until false i44 =log do why47(function()
end)
end
end]] } },
{ "82 found by a search, 4", "refused", { main = [[
 function count() if { } then end end]] } },
{ "82 found by a search, 5", "refused", { main = [[
require("c")]], c = [[
local m = require("m")
do x() if x then x = 1
end end
m.hold({ })]], m = [[
local M = {}
local held = weak_map()
function M.hold( v) held[k] = v M() return held[k] end
return M]] } },
{ "82 found by a search, 6", "refused", { main = [[
local kept = {}
local function put(v) local l = { v } kept = l end l = put(function() end)
for _, one in ipairs(kept) do for _, x in(one) do y = x + 1 end end]] } },
{ "82 found by a search, 7", "refused", { main = [[
require("c")]], c = [[
local m = require("m")
do x = m if x then y = 1
end end
m.set_many(function() end)]], m = [[
local M = {}
local many = nil
function M.set_many(f) many = f end
function M.many() if many then return many() end end
return M]] } },
{ "82 found by a search, 8", "passes", { main = [[
local function class() local C = {}
	C.__index = C
	function C:get() return { } end
	return setmetatable({ }, C)
end class():get()]] } },
{ "82 found by a search, 9", "refused", { main = [[
require("c")]], c = [[
 require("m")]], m = [[
local M = {}
local function has(l) --: is(l, Map(String, Number))
end
M.v = nil
function Muse() return M.v and has(M.v) end]] } },
{ "82 found by a search, 10", "refused", { main = [[
--: R1 = { }
local function make37()
local made = { 7 }                 
return made
end
if nil then
if false then
repeat do
do function f12() i13 = 1 do
if ( false) then function f17()                
end
end
end
end
end
end
until false
if false then
local v35, v36 = v8, make37() --:                 is(v36, Optional(R1))
end
end
do do
if (g_swap()) then
if nil then
if (false and false) then function f61() is(p62, Map())
end
end
end
end
end
end
local v46 pcall(function()
if p44 then
end
end)
end]] } },
{ "82 found by a search, 11", "refused", { main = [[
 function make13()
local made = function()
	--: returns(Number)
end
end]] } },
{ "82 found by a search, 12", "refused", { main = [[
--: Song = { name = String }
local song = {}
if"" == 2 then song.name = "" end
--: is() is(song, Song)]] } },
{ "82 found by a search, 13", "refused", { main = [[
require("a")]], a = [[
local m = require("m")
do local x = m.v if x then for k in pairs(x) do localupper() end
end end]], m = [[
local M = {}
--: Song = { }
local function named(s) --: is(s, Song)
end
M.v = nil
function Muse() return M and named(M.v) end
return M]] } },
{ "82 found by a search, 14", "refused", { main = [[
if('') > 1 then
 end
local Queue = {}
Queue.__index = Queue
function Queue:push()
	self.items["" + 1] = item() setmetatable({ items = Queue }, Queue) end]] } },
{ "82 found by a search, 15", "refused", { main = [==[
local Main = {}
function Main:d29(p30, p31) --: is(p30, String) is((String))
while n94 do function f98()
if v53 then
if nil then do
f67 = function()
end
end
end
end
end
end
end
table( (Main:d29({ }, (string([[]], "")))))]==] } },
{ "82 found by a search, 16", "refused", { main = [[
local C = {} function C.new() return setmetatable({ }, C) end _ = 1
return C.new() + 1]] } },
{ "82 found by a search, 17", "passes", { main = [[
local C = {}
C.__index = C]] } },
{ "82 found by a search, 18", "refused", { main = [[
local t = {}
t[key] = function() end]] } },
{ "82 found by a search, 19", "refused", { main = [[
require("c")]], c = [[
 require("m")]], m = [[
local M = {}
M.to_number = tonumber
function Mset_to_number() M.to_number = f end]] } },
{ "82 found by a search, 20", "refused", { main = [[
--: R1 = { c1 = Number }
local v9 = 0
for i7 in(make10) do
if "" then
if ((nil) and false) then
if "" then v20(function() v22(function()
local v28 = weak_map --: is(v28, Map(Number, R1))
v28[ nil] = { c1 = v9 }
end)
end)
end
end
end --
v9 = {  }, ((make44))
return function() i45 = 1, 3 do
end
end, v9
end --
function Main() --
f68 = function() --
if v71 ~ nil then
while 3 do
for i81 in string( "") do v83 = { function()
do
end
end } is((Function({(Number), }))) v91 = function()
end --
end
end
end
end
end]] } },
{ "82 found by a search, 21", "refused", { main = [[
function Main()
if v42 then
do i69 = 2
end why89(function()
end)
end
p91?.d1 -= v42
end]] } },
{ "82 found by a search, 22", "refused", { main = [[
local C2 = {}
function C2:m2()
	--: returns(String)
	v14(function()
end)
do
while make17() do
end
end
end]] } },
{ "82 found by a search, 23", "refused", { main = [[
require("a")
require("c")]], a = [[
 require("m")]], c = [[
local m = require("m")
do local x = m do x.name = 1
end end]] } },
{ "82 found by a search, 24", "refused", { main = [[
 function call(f) f() end]] } },
{ "82 found by a search, 25", "refused", { main = [[
local a, b = (""):match("()")
if a then return a:upper(), 1 end]] } },
{ "82 found by a search, 26", "refused", { main = [[
 function make151() made = function(p152, p153)
if true then string.gmatch(log[ (m1())], "+") do do
if v50 then
if (true or (true or make51())) then
repeat
until i52 > 2
end
end                                                 
end
end                                                                      
end
if ((nil or p85) or false) then v86(function()
if ~ nil then
repeat
until n90 > 1 or false
end
end)
for i91, x92 in((m1())) do
end
end
if m1({ a1R2, c1 = false }, m1) then do
end
end
if v147 ~ nil then
if v148 ~ nil then
end
end
end
return (true ? function(p111, p112)
end : (nil)), nil
end --
if nil then
if (false and true) then
if (make33() and nil) then why169 =(function() i170 = 0, 4 do
if nil then
end
end
end)
end --
end
end]] } },
{ "82 found by a search, 27", "refused", { main = [[
local function use(cb)
	local f = function()
		--: returns(Number)
		return cb()
	end
end
for x in(use(function() return 1, "" end)) do function use() end
 end]] } },
{ "82 found by a search, 28", "refused", { main = [[
 function make151() made = function(p152, p153)
if true then string(log "") do do
if v50 then
if (true or (true or make51())) then
repeat
until i52 > 2
end
end                                                 
end
end                                                                      
end
if ((nil or p85) or false) then v86, why87 =(function()
if v88 ~ nil then
repeat
until n90 > 1 or false
end
end)
for i91, x92 in((m1())) do
end
end
if v147 ~ nil then
if v148 ~ nil then
if v149 ~ nil then
while n156 < 3 and false do
end
end
end
end
end
return (true ? function(p111, p112)
end : (nil)), nil
end --
if nil then
if (false and true) then
if (make33() and nil) then why169 = pcall(function() i170 = 0, 4 do
if nil then
end
end
if "" then error( 0) end
end)
local v198 pcall(function()
if nil then
end
end)
end is(f197,( { Map() }))
end
end]] } },
{ "82 found by a search, 29", "refused", { main = [[
local t = { 1 }
local function get() return t.a end function set()
	t[k] = ""
end]] } },
{ "82 found by a search, 30", "refused", { main = [[
 function f()
	if {upper() } then a:upper() end
end]] } },
{ "82 found by a search, 31", "refused", { main = [[
require("a")]], a = [[
 require("m").hold("", function() end)]], m = [[
local M = {}
local held = weak_map()
function M.hold( v) held[k] = v M() return held[k] end
return M]] } },
{ "82 found by a search, 32", "passes", { main = [[
local function class()
	local C = {}
	C.__index = C
	function C:get() return { } end
	return setmetatable({ }, C)
end class()]] } },
{ "82 found by a search, 33", "refused", { main = [[
local function make()
	local M = {}
	function M.id(x) return x end
	return M
end
local m = make() a = m.id() m.id("")()]] } },
{ "82 found by a search, 34", "refused", { main = [[
require("c")]], c = [[
 require("m")]], m = [[
local seen = {}
function M() for k in pairs(seen) do f() end end
function M(k) seen[k] = v end]] } },
{ "82 found by a search, 35", "refused", { main = [[
require("c")]], c = [[
 require("m")]], m = [[
function M(l) --: is(l, List(Number))
	if M then table.sort(l,compare) end
end]] } },
{ "82 found by a search, 36", "refused", { main = [[
require("b")]], b = [[
local m = require("m")
do if x then y()
end end
m.items[3] = ""]], m = [[
local M = {}
M.items = { 2 }
return M]] } },
{ "82 found by a search, 37", "refused", { main = [[
local C83 = {}
C83.__index = C83
function C83:m2()               
if v100 then
if v105 == "" then
repeat
if v107 then do
if v116 == "" then
end
end
end
until n106
if(false) then
end
if true then
if v100 then
for i145 in(self.k2) do
end v156(function()
end)
end
end
end
end
end]] } },
{ "82 found by a search, 38", "refused", { main = [[
require("c")]], c = [[
 require("m")]], m = [[
 function has(l) --: is(l, Map(String, Number))
	return l.a
end]] } },
{ "82 found by a search, 39", "refused", { main = [[
require("c")]], c = [[
local m = require("m")
do x = m if x then for z in(x) do y = 1 end
end end
do local x = m.all(m) if x then local y = x --: is(y, List(Number))
end end]], m = [[
local M = {} function has() --
end
M.all = function(...) return ... end
return M]] } },
{ "82 found by a search, 40", "refused", { main = [[
require("b")
require("c")]], b = [[
local m = require("m")
do x = m.record.c if x then for k in(x) do y() end
end end]], c = [[
local m = require("m")
do x = m.record.c if x then local x --
end end]], m = [[
local M = {}
M.record = { "" }
return M]] } },
{ "82 found by a search, 41", "refused", { main = [[
require("b")]], b = [[
local m require("")
m.v = {}
do local x = m.v do x.name = 1
end end]] } },
{ "82 found by a search, 42", "refused", { main = [[
require("a")]], a = [[
 require("m")
do x = m if x then y = x
end end]], m = [[
local C = {}
function C:set() self.value = x end]] } },
{ "82 found by a search, 43", "refused", { main = [[
require("c")]], c = [[
 require("m")
do x((true)) if x then y()
end end]], m = [[
local M = {} function either() --
end
M.to_number = tonumber
function Mset_to_number() M.to_number = f end]] } },
{ "82 found by a search, 44", "refused", { main = [[
 function f128() is(({ }))
repeat
do
if "" then
if true then
end
end
end
until n131()
end                                                                                  
v163?.a2R2 -= (( (function()
end)))]] } },
{ "82 found by a search, 45", "refused", { main = [[
--: Song = { }
local a --: is(a, Song) is(a, a)]] } },
{ "82 found by a search, 46", "refused", { main = [[
local m1 = require("m1") function make97()
local made = { } --: is(made, m1.E2)
do
repeat
if "" then
if nil then
if v135 == nil then
if v142 then
end
end
end
end
until 2
end
end]], m1 = [[
--: E2 = OneOf(K3, K4)
--: K3 = { type = "", }
local function make31() function step36()
for i37 in ipairs do
end is((({ })))
repeat
until n30
end
end]] } },
{ "82 found by a search, 47", "refused", { main = [[
 require("m1")
function C122()
do
repeat
until i133
end
end]], m1 = [[
--: K3 = { type = "",(Number) }
--: K4 = { type = "" }
--: E2 = OneOf(K3, K4)
local function make37() made = function()
end                                         
for i85 in((( "")) "") do
if nil then
if v81 then
end
end
if "" then
do
end
end
end
end                                    
function m1( p25)                                
if "" then
if v27 == "" then
for x32 in( "") do
end
if p25.type then
if nil then
if v35 then
if true then do
repeat
until true
end
end
end
end
if v64 then
for x66 in(make68) do
end
end
end
end
end
end]] } },
{ "82 found by a search, 48", "refused", { main = [[
 function f() --: local t = {}
	local s = { t }
end]] } },
{ "82 found by a search, 49", "refused", { main = [[
local a = (""):match("()")
if b then end if b then a() end]] } },
{ "82 found by a search, 50", "refused", { main = [[
function C119()
v150[ ("")] = function()
do
for x161 in(make162) do
end
end
end v200(function()
end)
if string.format("%", "") then
f226 = function()
end
end
end]] } },
{ "82 found by a search, 51", "refused", { main = [[
require("c")]], c = [[
local m = require("m")
m.reply = function() return m end]], m = [[
local M = {}
M.reply = nil
function Mask() if M then local _ M.reply() end end function id()
end
return M]] } },
{ "82 found by a search, 52", "refused", { main = [[
require("a")]], a = [[
local m = require("m")
m.v = false m()]], m = [[
local M = {} function f() --
end
M.v = nil
function M.use() local v = M.v return v and(v) ..(v) end
return M]] } },
{ "82 found by a search, 53", "refused", { main = [[
require("a")]], a = [[
 require("m").see(true)]], m = [[
local M = {}
local seen = {}
function M.each_seen(f) for v in pairs(seen) do f(k, v) end end
function M.see(k, v) seen[k] = v end
return M]] } },
{ "82 found by a search, 54", "refused", { main = [[
require("c")]], c = [[
 m = require("m").hold("")]], m = [[
local M = {}
local held = weak_map()
function M.hold( v) held[k] = v M() return held[k] end
return M]] } },
{ "82 found by a search, 55", "refused", { main = [[
require("b")]], b = [[
local m = require("m")
do local x = m.memo("", || -> 1) if x then local y = x --: is(y, List(Number))
end end]], m = [[
local M = {}
local cache = {}
function M.memo(k, f) if cache[k] then cache[k] = f() end return cache[k] end
return M]] } },
{ "82 found by a search, 56", "refused", { main = [[
require("c")]], c = [[
local m = require("m")
do x = m[1] do y= 1
end end]], m = [[
local M = {} function call() --
end
return M]] } },
{ "82 found by a search, 57", "refused", { main = [[
 m1 = require("m1") function make33()
if ((false)) then
if p42 then
if nil then
end
end
end
end]], m1 = [[
local log = {} --
local m1 = {}
function m1.d4()
	--: returns(Map(String, Boolean), Map)
return m1, { }
end
function m1d7()
end
m1.log = log]] } },
{ "82 found by a search, 58", "refused", { main = [[
require("c")]], c = [[
 require("m").counter:more(function() end)]], m = [[
local M = {}
local D = {}
D.__index = D
function D:more(x) self = self + x end
local d = setmetatable({ sum = 0 }, D)
M.counter = d
return M]] } },
{ "82 found by a search, 59", "refused", { main = [[
 ipairs
{}(function() t[2] = 5 end)]] } },
{ "82 found by a search, 60", "refused", { main = [[
local t = {}
if 0 then t = { } t. other()
end]] } },
{ "82 found by a search, 61", "passes", { main = [[
require("c")]], c = [[
 require("m")]], m = [[
local M = {}
M.to_number = tonumber]] } },
{ "82 found by a search, 62", "refused", { main = [[
require("c")]], c = [[
local m = require("m")
do x = m.both.pass(tostring) if x then
end end]], m = [[
local M = {} function walk() --
end
M.both = { pass = function(...) return ... end }
return M]] } },
{ "82 found by a search, 63", "refused", { main = [[
local hook M { function() if hook then end end }
hook = function() end]] } },
{ "82 found by a search, 64", "refused", { main = [[
local x
local function f() x() end
x = '']] } },
{ "82 found by a search, 65", "refused", { main = [[
require("c")]], c = [[
 require("m").set_adds(table)]], m = [[
local M = {}
function M.set_adds() adds = f end
return M]] } },
{ "82 found by a search, 66", "refused", { main = [[
t?.n += clear()]] } },
{ "82 found by a search, 67", "refused", { main = [[
if (false and true) then
local v8 pcall(function()
end)
if (v7 or true) then i18 = 3 % 4 do
do
if false then function f21() --
local function f23(p24, p25) is(p25(({ })))
end is(f23, Function({ R1() }, {(R2) }))
end
end
end
end
end
if nil then
if v53 == "" then
if false then
local v54 pcall(function()
f56 = function()
if v57 then
table(log, function()
end)
if nil then
end
do
end
if v58 then
end
end
end
end)
end
end
end
for i87 in step90 do function step105()
if "" then
if v118 then
do
local v119, v120 is(v119())
if (not v119 and true or false) then function step124()
end
else v125(function() function f128()
end
if v119 then error("", 0) end
end)
end
end
end
end
end
end
end is(Main,({  }))]] } },
{ "82 found by a search, 68", "refused", { main = [[
require("b")]], b = [[
do x() do local y = x --: is(y, String)
end end]] } },
{ "82 found by a search, 69", "refused", { main = [[
local C4 = {}
C4.__index = C4
local function new5(a_k1, R1)
return setmetatable({ k1 = a_k1 }, C4)
end --
--: I21 = { m2 = Method({  }, {({ Optional }) }) }
local function f22() --
for i72 = 1, 3 do
end
return function()
if v76 then
while i77 < 3 do
end
local v78 pcall(function()
end)
end
end, { false }
end --
function Main() --
local function f31(p32, p33) is(p32())(p33, Map())
do
for i34, x35 in pairs do
end v37, why38 =(function()
end) --
for i42 = 3 % 4, 1 do
if p30 then i47 = 1, 3 do
local v68 = new5() --: is(v68, I21)
end
end
end
end --
end v81 =(function()
end)
end]] } },
{ "82 found by a search, 70", "refused", { main = [[
local find, match = string, string.match, string
local function use(f) --: is(f, Function({ }, { Optional(Number) }))
end
use(function() return match() end)]] } },
{ "82 found by a search, 71", "refused", { main = [[
require("b")]], b = [[
local m = require("m")
do local _, x = m.many() if x then y = x < 2
end end
m.set_many(function() return m, || -> x end)]], m = [[
local M = {}
local many = nil
function M.set_many(f) many = f end
function M.many() if many then return many() end end _, second = M.many()
return M]] } },
{ "82 found by a search, 72", "refused", { main = [[
 l { { x "" } }]] } },
{ "82 found by a search, 73", "refused", { main = [[
require("c")]], c = [[
local m = require("m")
do m.all(m) if x then for k in(x) do k() end
end end]], m = [[
local M = {}
M.all = function(...) return ... end
return M]] } },
{ "82 found by a search, 74", "passes", { main = [[
--: T = { Optional(Function({ T }, { })) }
local function f(t) --: is(t, T)
end
return f]] } },
{ "82 found by a search, 75", "passes", { main = [[
local function make()
	local C = {}
	function C.new() return({ }) end
	return C
end]] } },
{ "82 found by a search, 76", "refused", { main = [[
local function cell() c { } return { function() end } end]] } },
{ "82 found by a search, 77", "refused", { main = [[
require("b")]], b = [[
local m = require("m")
local n = m.by_name --: is(n, Map(String, Number))]], m = [[
local M = {}
M.by_name = {}
function M.name_it(k, x) M.by_name[k] = x end
M.name_it("")
return M]] } },
{ "82 found by a search, 78", "passes", { main = [[
require("b")]], b = [[
 require("m")]], m = [[
local M = {}
M.on = false]] } },
{ "82 found by a search, 79", "refused", { main = [[
require("a")]], a = [[
local m = require("m")
m.shared = 1]], m = [[
local M = {}
local C = {}
C.__index = C
function M.new() return setmetatable({ }, C) end
M.shared = M.new() function has()
end
return M]] } },
{ "82 found by a search, 80", "refused", { main = [[
function M.y() end]] } },
{ "82 found by a search, 81", "refused", { main = [[
function C72() i116 = 4 do
v118[ (false)] = function() function f119()
end
end
end
if v174 then
end
end]] } },
{ "82 found by a search, 82", "refused", { main = [[
function M()((String))((String))
	if album then
		for key in pairs(names) do names[key] "" end
	end
end]] } },
{ "82 found by a search, 83", "refused", { main = [[
require("b")]], b = [[
 require("m")
do if x then if x == true then end
end end]], m = [[
local E = {}
E.__index = E
function M() setmetatable({ }, E)
end]] } },
{ "82 found by a search, 84", "refused", { main = [[
 m2 = require("m2") function make136()
repeat
if (false and ( true)) then
end
until false
do
for i156 in ipairs(three) do
end
end
if ((false) and false) then
if v173 ~= nil then
for i174 = 1, 3 do
while n175 do
end
end
end function step218()
do
if v222 ~= nil then
if (false or not v221) then
for x226 in string.gmatch( "()") do
end
end
end
end
if v229 ~= nil then
local v230 = pcall(function()
local v232 = pcall(function()
local v234 = ( function()
end) - is( Optional(Function({  }, { Boolean })))
end)
end)
end
end
end
if ((truetrue or false)) then
f274 = function()
for i275 in ipairs(three) do
do
end
end
end -- 1 do
do
if v265 "t1" then
if v320 "t1" then
end
end
end
end
end --: is( Function({ Number(Boolean) }, { Number }))]], m2 = [[
 function make81() made { function()
end }
if ( true) then v86 { p84, math.rad() } --
for i87 =5, 4 do
end
end
end]] } },
{ "82 found by a search, 85", "refused", { main = [[
local m2 = require("m2") function make107() made =( Function({  }, { })) made = function() m1( { function()
end })
end                                                
end
if((false)) then
const v87 = (m2.new58() or nil)
do do function f89()
if v92 then function step96()
if nil then
v87:m1({ }, p90[ i88])
if p90 then
if nil then
end
end
end
if nil then
if v121 then
end
end
end
end
end
end
end
end v143 =(function()
end)
if v143 then function f152() --
end
end]], m2 = [[
--: R56 = {(Boolean) }
local C57 = {}
C57.__index = C57
local function new58()                                
return setmetatable({ }, C57)
end
function C57:m1(p59) --: is(p59, Optional(R56))                 
if nil then
end C57()
end
local m2 = {}
m2.new58 = new58
return m2]] } },
{ "82 found by a search, 86", "refused", { main = [[
 function make7() made { { d1 = function()
end, b2 = 10 } } --
end
local v10
if nil then
for i13 in ipairs do function f14()
v10 = log
end
end
end
return log, v19, v10]] } },
{ "82 found by a search, 87", "refused", { main = [[
function Queue:push()
end
local function new() setmetatable() end]] } },
{ "82 found by a search, 88", "refused", { main = [[
require("b")]], b = [[
 require("m")]], m = [[
local M = {}
M.lib = string.upper
function Mset_lib() M.lib = f end]] } },
{ "82 found by a search, 89", "refused", { main = [[
 require("m1") function make102() do ipairs()
end
end]], m1 = [[
local m1 = {}
function m1d17()
if nil then function f50() --
end
end
end
function m1d23()
local v25 --: is(v25, Optional(m1))
end --: is(m1.d23,({ }))]] } },
{ "82 found by a search, 90", "refused", { main = [[
require("b")]], b = [[
 require("m")]], m = [[
local M = {}
--: Animal = { name = String } Dog = { }
local function f(a) --: is(a, Animal)
end
local function g(d) --: is(d, Dog)
end
M.v = nil
function Muse() local v = M.v return v and f(v) .. g(v) end
function Msong() local a = { "" } --: is(a, Animal)
end
return M]] } },
{ "83 found by a search, 1", "refused", { main = [[
local function use(f) f("", use(function(a, b) end))
end
use(function(a, b) return (string.find( b)) end)]] } },
{ "83 found by a search, 2", "passes", { main = [[
local function make()
	local C = {}
	C.__index = C
	function C.new(x) return setmetatable({ }, C) end
	return C
end]] } },
{ "83 found by a search, 3", "refused", { main = [[
local function wrap(x) return { { x } } end
local a, b = wrap(1) wrap()
return a[1][1] + c(), c]] } },
{ "84 a function that a call can call besides one that returns nothing", "passes", [[
local function maybe(c) if c then return 1 end return nil end
local function none() end
local pick = #"a" > 0 and maybe or none
local x = pick(true)
return x]] },
{ "84 one that returns nothing besides a function that a call can call", "passes", [[
local function maybe(c) if c then return 1 end return nil end
local function none(_) end
local pick = #"a" > 1 and none or maybe
local x = pick(true)
return x]] },
{ "84 assert with a condition that isn't known", "refused", [[
local function f(...) assert(...) return 1 end
return f(1)]] },
{ "84 more arguments than table.insert takes, from a call", "refused", [[
local function two() return 1, 2 end
local t = {}
table.insert(t, 1, two())
return t]] },
{ "84 as many arguments as table.insert takes, from a call", "passes", [[
local function two() return 1, "a" end
local t = { "b" }
table.insert(t, two())
return #t]] },
{ "84 table.insert with any number of arguments", "refused", [[
local t = {}
local function f(...) table.insert(t, ...) end
f(1)
return t]] },
{ "84 a map as a list that a function writes", "refused", [[
local function fill(l) --: is(l, List(Number))
	l[1] = 1
end
local t = {}
t.a = 1
local k = "b"
t[k] = 2
fill(t)
return t]] },
{ "84 a field that is only read with a computed key", "refused", [[
local t = { a = 1, b = "x" }
local function get(k) --: is(k, String)
	return t[k]
end
local v = get("a")
if v then return v + 1 end
return 1]] },
{ "84 a table read with a computed key, then set", "refused", [[
local t = { a = 1 }
local function get(k) --: is(k, String)
	return t[k]
end
t.a = "x"
local v = get("a")
if v then return v + 1 end
return 1]] },
{ "85 assert with any number of arguments, called with none", "refused", [[
local function f(...) assert(...) return 1 end
return f()]] },
{ "85 assert with what may be nothing", "refused", [[
local function none() end
assert(none())
return 1]] },
{ "85 assert with what is always there", "passes", [[
local function one() return 1 end
assert(one())
assert(tonumber('1'))
return assert(#'a', 'b')]] },
{ "85 assert with the results of a function that is passed", "passes", [[
local function f(g) --: is(g, Function({}, { Optional(Number), String }))
	return assert(g())
end
return f(function() return 1, "" end)]] },
{ "85 assert with a call that returns any number", "refused", [[
local function any(...) return ... end
assert(any())
return 1]] },
{ "85 assert with any number in parentheses", "passes", [[
local function f(...) assert((...)) return 1 end
return f(1)]] },
{ "85 assert without arguments", "refused", [[
assert()
return 1]] },
{ "85 assert with string.byte", "refused", [[
return assert((""):byte(1))]] },
{ "85 assert with a value and any further ones", "passes", [[
local function f(...) return assert(1, "", ...) end
return f()]] },
{ "86 a map with numbers as keys that another file gets", "passes", { main = [[
local m = require("m")
local function use(t) --: is(t, Map(Number, String))
	t[7] = "a"
end
use(m.t)
return 1]], m = [[
local M = { t = {} }
local function first(t) --: is(t, Map(Number, String))
	t[5] = "b"
end
first(M.t)
return M]] } },
{ "86 a list that another file gets as a map", "refused", { main = [[
local m = require("m")
local function use(t) --: is(t, Map(Number, String))
	t[7] = "a"
end
use(m.t)
return 1]], m = [[
local M = { t = {} }
local function first(t) --: is(t, List(String))
	t[1] = "b"
end
first(M.t)
return M]] } },
{ "86 a call after an assignment, in a loop", "refused", [[
--: T = { x = Optional(Number) }
local function f(t, u) --: is(t, T); is(u, T)
	if t.x then
		for _ = 1, 2 do
			u.x = nil
			math.max(1, 2)
		end
		return t.x + 1
	end
	return 1
end
return f({ x = 1 }, { x = 1 })]] },
{ "86 an assignment that is never reached, in a loop", "refused", [[
--: T = { x = Optional(Number) }
local function f(t, u) --: is(t, T); is(u, T)
	if t.x then
		for _ = 1, 2 do
			do break end
			u.x = nil
		end
		return t.x + 1
	end
	return 1
end
return f({ x = 1 }, { x = 1 })]] },
{ "86 two assignments that may change a field", "refused", [[
--: T = { x = Optional(Number) }
local function f(t, u, v) --: is(t, T); is(u, T); is(v, T)
	if t.x then
		u.x = nil
		v.x = nil
		return t.x + 1
	end
	return 1
end
return f({ x = 1 }, { x = 1 }, { x = 1 })]] },
{ "86 two assignments in a loop that may change a field", "refused", [[
--: T = { x = Optional(Number) }
local function f(t, u, v) --: is(t, T); is(u, T); is(v, T)
	if t.x then
		for _ = 1, 2 do
			u.x = nil
			v.x = nil
		end
		return t.x + 1
	end
	return 1
end
return f({ x = 1 }, { x = 1 }, { x = 1 })]] },
{ "86 an assignment on each branch that may change a field", "refused", [[
--: T = { x = Optional(Number) }
local function f(t, u, v) --: is(t, T); is(u, T); is(v, T)
	if t.x then
		if #"a" > 1 then u.x = nil else v.x = nil end
		return t.x + 1
	end
	return 1
end
return f({ x = 1 }, { x = 1 }, { x = 1 })]] },
{ "87 a function that a local of the loop gets after a continue", "refused", [[
local n = 0
repeat
	n += 1
	local go
	if n == 1 then continue end
	go = function() return 1 end
until go() == 1
return n]] },
{ "87 a function that a local of the loop gets before a continue", "passes", [[
local n = 0
repeat
	n += 1
	local go
	go = function() return 1 end
	if n == 1 then continue end
until go() == 1
return n]] },
{ "87 a local function of the loop before a continue", "passes", [[
local n = 0
repeat
	n += 1
	local function go() return n end
	if n == 1 then continue end
	n += 1
until go() > 1
return n]] },
{ "87 a local function outside of the loop, used in its test", "passes", [[
local n = 0
local function go() return n end
repeat
	n += 1
	if n == 1 then continue end
	n += 1
until go() > 1
return n]] },
{ "87 a function for a field with a type, without types of its own", "passes", [[
--: Song = { name = String, album = Optional(String) }
--: Row = { title = Function({ Song }, { String }) }
local row = { title = function(s) return s.name end } --: is(row, Row)
function row.title(s) return s.name:upper() end
return row.title({ name = "a", album = nil })]] },
{ "87 a function for a field with a type, that uses it wrongly", "refused", [[
--: Song = { name = String, album = Optional(String) }
--: Row = { title = Function({ Song }, { String }) }
local row = { title = function(s) return s.name end } --: is(row, Row)
function row.title(s) return s.album:upper() end
return row.title({ name = "a", album = nil })]] },
{ "87 a function assigned to a field with a type", "passes", [[
--: Song = { name = String, album = Optional(String) }
--: Row = { title = Function({ Song }, { String }) }
local row = { title = function(s) return s.name end } --: is(row, Row)
row.title = function(s) return s.name:upper() end
return row.title({ name = "a", album = nil })]] },
{ "87 a function with its type below, without types of its own", "passes", [[
--: Song = { name = String, album = Optional(String) }
local M = {}
M.title = function(s)
	--: is(s, Song)
	--: returns(String)
	return s.name:upper()
end
return M.title({ name = "a", album = nil })]] },
{ "87 a named function with its type below, without types of its own", "passes", [[
--: Song = { name = String, album = Optional(String) }
local M = {}
function M.title(s)
	--: is(s, Song)
	--: returns(String)
	return s.name:upper()
end
return M.title({ name = "a", album = nil })]] },
{ "87 a field of a declared type, tested and then stated", "passes", [[
--: Song = { name = String, album = Optional(String) }
local function f(s) --: is(s, Song)
	if s.album then
		--: is(s.album, String)
		return s.album:upper()
	end
	return ""
end
return f({ name = "a", album = "b" })]] },
{ "87 a field of a declared type, stated without a test", "refused", [[
--: Song = { name = String, album = Optional(String) }
local function f(s) --: is(s, Song)
	--: is(s.album, String)
	return s.album:upper()
end
return f({ name = "a", album = "b" })]] },
{ "87 a field tested before a sort with a function", "refused", [[
--: Song = { name = String, album = Optional(String) }
local function f(s, list) --: is(s, Song); is(list, List(Number))
	if s.album then
		table.sort(list, function(a, b) return a < b end)
		return s.album:upper()
	end
	return ""
end
return f({ name = "a", album = "b" }, { 2, 1 })]] },
{ "87 a field tested before a sort with a local function", "refused", [[
--: Song = { name = String, album = Optional(String) }
local function less(a, b) return a < b end
local function f(s, list) --: is(s, Song); is(list, List(Number))
	if s.album then
		table.sort(list, less)
		return s.album:upper()
	end
	return ""
end
return f({ name = "a", album = "b" }, { 2, 1 })]] },
{ "87 a field with the type of a map that has a wrong function in it", "refused", [[
--: Song = { name = String, album = Optional(String) }
local M, k = {}, "title"
function M.title(s)
	--: is(s, Song)
	--: returns(String)
	return s.name
end
local f = M[k]
if f then return f(1) end
return M]] },
{ "88 found by a search, 1", "refused", { main = [[
 m1 = require("m1") function make85() made { function()
end, next { } } --
local made = function() v117 =( Function({(String) }, {( Number) }))
end --
for i65 = 1, 3 do function f66() --
for i68 = 1, 0 do
end
end
end Main()
if true then function f79()
end
f83 = function()
end is( Function({  }, { }))
do
if v124 ~ nil then i125 = 1, 3 do
end
end
end
end
end]], m1 = [[
local C2 = {}
C2.__index = C2
function C2:m2()
f15 = function() --
if self.k1 then return end
if true then function f21()
end
self.k1 = self.k1
end
end
end
local function new3(a_k1) --: is(a_k1, Boolean)
return setmetatable({ k1 = a_k1 }, C2)
end
local m1 = {}
function m1() function f40()
while n41 () do
end
if v44 ~ nil then function f46() --
end --
end
end
end
m1 = new3
return m1]] } },
{ "88 found by a search, 2", "refused", { main = [[
local function use(cb)
	local f = function()
		--: returns(Number)
		return cb()
	end
end
for x in(use(function() return 1, "" end)) do y = 1 end]] } },
{ "88 found by a search, 3", "refused", { main = [[
if nil then
repeat
if v35 then
do
end
end
until n34 function f52() pcall(function()
return (assert((false)))
end) function f68()
end
end
repeat v73 = function()
end                                                                     
until(function()
repeat
until ""
end)
if true then
end
end]] } },
{ "88 found by a search, 4", "refused", { main = [[
require("a")]], a = [[
local m = require("m")
m.reply = function() return x, { "" } end]], m = [[
local M = {}
M.reply = nil
function M.asked() if M then return M.reply() end end
return M]] } },
{ "88 found by a search, 5", "passes", { main = [[
local function make()
	local C = {}
	function C.new() return({ }) end
	return C
end]] } },
{ "88 found by a search, 6", "refused", { main = [[
 function d(x) for i in ipairs(x) do for j, z in ipairs() do n = z.name end end end]] } },
{ "88 found by a search, 8", "passes", { main = [[
require("c")]], c = [[
local m = require("m")
do local x = m.shared.value if x then x:upper()
end end]], m = [[
local M = {}
local C = {}
C.__index = C
function M.new(x) return setmetatable({ value = x }, C) end
M.shared = M.new()
return M]] } },
{ "88 found by a search, 9", "refused", { main = [[
 require("m1") function make85()
end
if make85 then
if ((true)) then
end
end]], m1 = [[
local C6 = {}
C6.__index = C6
function C6:m2()
while p25 do
local v29 --: is(v29, List(Number))
if v34 == "" then
v35[ self.k2]() function step40()
v29[ nil] = self.k2
end
end
end
end                                                                                      
local function new7() --                              
return setmetatable({ k1, k2 = a_k2 }, C6)
end
local m1 = function() function f52()
end
end
m1 = new7
return m1]] } },
{ "88 found by a search, 10", "refused", { main = [[
if nil then
if (( false)) then function f10()
if true then function f12()
end
end
end
end
end
function Main:d39(p40) --: is(p40, Optional(Function({ }, { Boolean })))
end --: is(Main.d39, Function({ Main, Optional(Function({ }, { })) }, {  }))
function Main()
return function()
if v42 then
if nil then why47(function()
end)
end
if nil then
if nil then
end
end
end
end, { }
end v52(function() function f54()
if p55 then
if (type) then
if nil then
if v73 then
end
end
end
end
end --
end)
if nil then function f81()                    
end
end]] } },
{ "88 found by a search, 11", "refused", { main = [[
local id = function()
end function set() id = function(x) return x + 1 end end
set() id()]] } },
{ "88 found by a search, 12", "refused", { main = [[
local C34 = {}
function C34m1() --
local v39 pcall(function()
if nil then
if "" then
if nil then
end
end
end
end)
end --
function C34:m3(p56, p57) --
if nil then
if nil then
if nil then
end
end
end
end --
local v73 = ((new35)) --: is(v73, C34)
Main = function() --
local v76 pcall(function()
if nil then
if "" then
v73:m3() do
end
end
end
end)
if v82 ~ nil then
if v76 then
v73 = new35( (p75 ? { } : ({ })))
end
if v87 == "" then i88 = 2 do
end
end
end
if v95 ~ nil then
do
log[ ( 100)] =(((gsub( function()
end))))
end
end
end --]] } },
{ "88 found by a search, 13", "refused", { main = [[
 m1 = require("m1")
f120 = function()
do
if (d33()) then function f123() --
if true then function f125() --
end --
end
end
end
end
local why182 pcall(function()
end)(m2(m2(nil, { }) ( ({ })))) do
if v135 ~ nil then
repeat
do
if "" then
if v137 ~ nil then
end --
end v152 =(function()
if "" then
end
end)
end
until n136
end
end
end --]], m1 = [[
 function make36() make42() made = function()
end is(({(Number) }))() made = function() v67 (( p66) ? new7() : (( new7())))
end --
local v10 = nil function f11()
v10= 2
end (v10 or 1)(function()
log[ v10] =k1
do function f20()
end
end
end)
end]] } },
{ "88 found by a search, 14", "refused", { main = [[
 require("m2") function make204() made = function()
end why143(function()
end)
if false then
end
end]], m2 = [[
 function make75() made = function()
end                                                                            
end
function C50(p68, p69) --: is(p68, Optional(Number)) is()
local
f70 = function() --
p68 = p72
if ((false)) then i73 = 1
end make75 ((make67() > p68))
end
if nil then
if nil then return log[ ( p68)] end
end C50() --                       
if (( p52)) then function f64()
end
end
end
m2 = function() function f107()
do
if v109 == "" then
if ((nil)) then
if make110() then
end
end
end
repeat
until ""
end
end
end]] } },
{ "88 found by a search, 15", "refused", { main = [[
local v26                                 
do
for i31 in(three) do
do
if nil then
repeat
until i33
do why39()
end
end
end
if (nil == 3) then
if v65 then
f66 = function()
end == nil
end
end
local v86
if nil then why88(function()
if (v26 == nil or v86.type == "") then error() end
end)
end
end
end]] } },
{ "88 found by a search, 16", "refused", { main = [[
local m1 = require("m1") function make65() i80 = 1
local v152 --: is(v152, List(m1.C2))
end]], m1 = [[
local C2 = {}
C2.__index = C2                                                                                   
function C2() function f16()
for i18 in(three) do
end
end                                                                                                      
end]] } },
{ "88 found by a search, 17", "refused", { main = [[
--: local M = {}, ""
function M.title() end]] } },
{ "88 found by a search, 18", "refused", { main = [[
if v67 then
while true do string.match((""), ")") function f72()
end m1(function()
end)
end
end m1( '')]] } },
{ "88 found by a search, 19", "refused", { main = [[
local t = { 1 }
local function get() return t.a end
local function fill(m, k) m[k] = "" end
fill(t)]] } },
{ "88 found by a search, 20", "refused", { main = [[
local function f(...) u { "", ... }
end]] } },
{ "88 found by a search, 21", "refused", { main = [[
require("c")]], c = [[
 require("m")]], m = [[
local seen = {}
function M() for k in pairs(seen) do f() end end
function M(k) seen[k] = v end]] } },
{ "88 found by a search, 22", "refused", { main = [[
require("b")]], b = [[
local m = require("m")
m.v = function() end m()]], m = [[
local M = {}
local is = false
M.v = is
return M]] } },
{ "88 found by a search, 23", "refused", { main = [[
--: Song = { name = String }
local song = {}
if false then song.name = "" end
--: is(song, Song)]] } },
{ "88 found by a search, 24", "refused", { main = [[
require("b")]], b = [[
 require("m")]], m = [[
local M = {} function f() --
end
M.v = nil
function M()
end]] } },
{ "88 found by a search, 25", "refused", { main = [[
require("c")]], c = [[
 require("m").see()]], m = [[
local M = {}
local seen = {}
function Meach_seen() for k in pairs(seen) do end end
function M.see(k) seen[k] = v end
return M]] } },
{ "88 found by a search, 26", "refused", { main = [[
require("b")]], b = [[
do x() if x then x.name = 1
end end]] } },
{ "88 found by a search, 27", "refused", { main = [[
 function make98()
if ( 0x10) then
end
if v84 then i85(function()
end) function step73()
end
end
end]] } },
{ "88 found by a search, 28", "refused", { main = [[
require("c")]], c = [[
 require("m")]], m = [[
function M() for k in pairs(seen) do f() end end]] } },
{ "88 found by a search, 29", "refused", { main = [[
local m1 = require("m1") function make115()
if (3) then v108(function()
if ( false) then
repeat
until i110
end
end)
end
if ( true) then
end
end --
function Main(p162) --: is(p162, m1.C4)                 
if ( false) then why165(function()
end)
if (( false) ()) then
repeat
do
local function f172()                                                     
p162 = p162
for x176 in(p162:m1({ })) do
end
end
end
until f180()
end                                        
end
end]], m1 = [[
--: R1 = {(R1) }
local function make11()
end
local C4 = {}
function C4:m1(p6) --: is(p6, R1)
for i7 = 0, 0 do
end
end --
function m1()                     
if (true == false) then function step27() function f28()                                                                          
end --
end
end
return {(10), C4.twice(), next { } }, (function()
if ((v16) and v16) then why18 =(function()
end)
end
end)
end --]] } },
{ "88 found by a search, 30", "passes", { main = [[
require("b")]], b = [[
 require("m")]], m = [[
local M = {}
M.to_number = tonumber]] } },
{ "88 found by a search, 31", "refused", { main = [[
local function g_pick(any, maybe) return(any) end function g_first()
end
local log = {} --: is(log, List(String))
local C6 = {}
function C6:m1(p8, p9)                                            
for x11 in((((7)))) do
if (g_swap) then
if v18 == "" then
for i19 in ipairs do
log[ 1] = g_pick(((p8)), log[ i19])
end
end
local v20 pcall(function()
do
if (v18) then
repeat
until 2
end
end
end)
end
end
end                                                                      
function C6:m2() pcall(function()
end)
self:m1({  }, { })
end]] } },
{ "88 found by a search, 32", "refused", { main = [[
local C = {}
function C.new() return setmetatable({ }, self + by) end
local function f(s) --: is(s, Shown)
	return s:show() + 1
end
f(C.new())]] } },
{ "88 found by a search, 33", "refused", { main = [[
 m1 = require("m1")
if true then
end]], m1 = [[
function m1() --
if v9 == "" then
if ( p7 and false or false) then v10 { type, f2 = function()
end } --
end
end
local function f25()
	--: returns(Number, Optional(List(Number)))
	is(p26( {  }))
if (5) then
if (true or true) then
if "" then
end
if (false and true or false) then return assert(((2 & 10))) { 7, (10 and 3 or 0x10) } end ((true and function(p40, p41)
end or nil) or function()
end)(v39, Function())()
end --
end
end
end --]] } },
{ "88 found by a search, 34", "refused", { main = [[
local kept, hook function make()
	if hook then end
end
 hook = function() end]] } },
{ "88 found by a search, 35", "refused", { main = [[
local f, g
local function h() return f() + g() end
f, g = function() end]] } },
{ "88 found by a search, 36", "refused", { main = [[
if v248 then
if m1() then
if ( false) then
if true then n271 () do
end
if v278 then function f280()
end
end
end is(({(Number) }))
end
end
end
function Main(p311, p312) --: is(p311, String)
p311 = ((( { p311, }))), make314()
end]] } },
{ "88 found by a search, 37", "refused", { main = [[
 function make54() made = function()
end is( Function({  }, {  }))
for i11 = 1, 3 do function f12()
while 3 do
do function f16() --
end
end
end
end
end
end --
local v61 =(( ""))()
function Main() do
if (v61) then
if p68 ~ nil then v94 =(function()
v61 = 0
if (v61) then error() end
end)
if v96 ~ nil then
if v94 then v97 =(function()
end) v107 = new8((v94 == nil), p68) --
end
end
end
end
end
end v157 = { [ (Main)] = function()
if make104 then function f158() --
while i160 do
end v161 = ( function()
end or (v49 ? function()
return new8( function()
end, nil) {  }
end : ({ { type "" } })))(( {(Boolean) }))
end
end
end } is((Function({  }, {(Number) })))]] } },
{ "88 found by a search, 38", "refused", { main = [[
 require("m1") function make105()
f77 = function() --
local function f81()
end
end
end
repeat
if v89 then
if (n88) then
end
end
until(function()
f97 = function()
end
end) function step109()
v134[ (v94 .. 3)] = function()
if true then
if nil then
if false then
if nil then
end
repeat
if v123 == nil then i155 = 3 do
for i157 in(three) do
end v158((f125(( function()
end), function()
end)))
end
end
until 2
end
for i163 in((d33())) do
for i165 in(make168) do
end
end
end
end
end
end]], m1 = [[
local m1 = {}
function m1d33()
if (false) then function f45()
end function f50( p52) --:                 is(p52, m1)
local v53 p52.d26({ c1 { } }) function f54()
end
end
end
end]] } },
{ "88 found by a search, 39", "refused", { main = [[
--: K6 = { f1 = K5 }
--: K5 = { "", f1 =(Boolean) } E4 = OneOf(K5, K6)
function C9( p12)                      
for i13 in(((((make15)) ""))) do
if nil then
do
do function f17()
end
end
end v36 (make37()< p12.f1)
end
end
end]] } },
{ "88 found by a search, 40", "refused", { main = [[
 function f(e) --
	if e.type == "" then seen "" elseif function() end then  end
end]] } },
{ "88 found by a search, 41", "refused", { main = [[
if v51 then v54( (string.match("", "(")))
end]] } },
{ "88 found by a search, 42", "refused", { main = [[
 function make48() made = function()
end(function()
end)()
if true then
if (1 == nil) then function f57() --                                                                                
if v54 then v75(function() do
log[ 1] (byte(string.format("%"), i77))
end
end)
end
end
end
end
end]] } },
{ "88 found by a search, 43", "refused", { main = [[
require("a")]], a = [[
local m = require("m")
do x = m do y = 2
end end
m.set_many(function() end)]], m = [[
local M = {}
local many = nil
function M.set_many(f) many = f end
function M.many() if many then return many() end end
return M]] } },
{ "88 found by a search, 44", "refused", { main = [[
require("b")]], b = [[
local m = require("m")
do x =inner do y = 1
end end
m.deep.inner.v = 1]], m = [[
local M = {}
M.deep = { inner = { v = nil } }
function M.dig() return M.deep.inner.v end
return M]] } },
{ "88 found by a search, 45", "refused", { main = [[
require("c")
require("b")]], b = [[
local m = require("m")
do do for k in pairs do k() end
end end
do local x = m.counter if x then y = x + 1
end end]], c = [[
local m = require("m")
do local x = m.counter if x then y = x + 1
end end]], m = [[
local M = {}
local D = {}
D.__index = D
local d = setmetatable({ }, D)
M.counter = d
return M]] } },
{ "88 found by a search, 46", "refused", { main = [[
 require("m1") function make77()
end
if true then i57 = 1 do
for x60 in(((m1))) do
end
end
if ( ( nil)) then v66(function()
repeat
until v64
end)
end pcall(function()gmatch(log[ true]) do i92 = 3 do
end
end
end)
end]], m1 = [[
function C3:m1(p5, p6)
	--: is(p5, R1); is(p6, Map(String, Boolean))
	--: returns(({(Number) }))
	function f7() --                
while 3 do
end
end
return function()
v18[("")] = function()
p6[ ""] = {  }
end
end
end
function m1()
end]] } },
{ "88 found by a search, 47", "refused", { main = [[
local C2 = {}
C2.__index = C2
function C2m1()
if ( false) then
end
end is(C2({({ }) }, { }))
function C2:m2() is( Map())
if nil then do
do
return function()
end
end                                                                                  
end
end ( (self:m1(function()
end))) { ((function()
end)) }
end]] } },
{ "88 found by a search, 48", "refused", { main = [[
require("a")]], a = [[
local m = require("m")
do local x = m.counter do for k in pairs(x) do y() end
end end]], m = [[
local M = {}
local D = {}
D.__index = D
local d = setmetatable({ }, D)
M.counter = d
return M]] } },
{ "88 found by a search, 49", "refused", { main = [==[
local C9 = {}
C9.__index = C9
function C9: is()
do i23 =5 do i26 = 1 do
if (false) then function step35()
end
end
end
end
end
end --: is(C9.m3, Function({ Boolean, Function({ Boolean, Optional(Boolean) }, { }) }, { }))
function C9m1() string([[]]) do function f14() is()
end
end
end
local function new10() --
return setmetatable({ k1 }, C9)
end
local v41 = new10()
do log[ v41] = ( (v41:m3(false)))
repeat why49(function() v41 = log
end)
until [[]]
end]==] } },
{ "88 found by a search, 50", "refused", { main = [[
--: K4 = { "" }
local function make10()
for i18 in(make20()) do
if nil then
if v22 then i25 =5 do
local v28 --: is(v28, List(K4))
v28[ make15] = { f1 = {  } }
end
end
end
end
end is(({ }))]] } },
{ "88 found by a search, 51", "refused", { main = [[
local v3 = (0 >> nil) function Main()                                                                        
v3 = (tonumber()) v27 = log[ v3]
end
if (Main({ }, 7)) then
if nil then v42(function() function f44()                    
if nil then why48(function()
end)
end
end
return ((v41> v3))
end)
end
end]] } },
{ "88 found by a search, 52", "refused", { main = [[
local log = {}                          
function C4() --                
local v61 = function()
local n63 = 0
repeat
n63= 1
if nil then function step68()
end
for i65 in step68 do
log[ ((""))], log[ i65] = n63, ((((make69)) ""))
end
end
until false
do
if ( true) then
if nil then
end
end
end
end
end
local Main = {}
function Main:d163()
return log[ make10], nil
end --: is(Main.d163, Function({ }, { Optional(String), Optional(Function({  }, { })) }))]] } },
{ "88 found by a search, 53", "refused", { main = [==[
local log = {} --: is(log, List(String))
function C31() do
repeat
until(function()
end)
end --
local v104 = "" function f105()
v104= 1
end
v104 = f105
return { [ log[ v104]] = m1(), [ make36] = v106[ v104] }
end]==] } },
{ "88 found by a search, 54", "refused", { main = [[
local C31 = {}
function C31:m1() i33 = 0 do
repeat
until (false) i37 = 3 do
log[log] ((("" .. "" ? function()
end : (function()
end))))
end
end
end --: is(C31.m1, Function({ }, { Optional(Number), Function({ }, {  }) }))
function C31:m3()
if (self:m1()) then end
end]] } },
{ "88 found by a search, 55", "refused", { main = [==[
for i77 in(log[ v76] "") do
if v79 == "" then
if "" then
if v100 then
if nil then
repeat
until true
end
end
end
end
end
local v107
function Main()
if v120 then
end Main()
repeat
if v128 then function f133() --
v107 = 1
if v136 then function f143()
end
end
end
end
until ""
end
log[log] = log[ ( "" ? v107 : (false))]]==] } },
{ "88 found by a search, 56", "refused", { main = [[
repeat v111 = function()
local v112 string((true))
if nil then why115(function()
if v112 == nil then error() end
end)
if (n110) then
if ( v105) then
end
end
end
end
until n110]] } },
{ "88 found by a search, 57", "passes", { main = [[
--: R1 = { b1 = String }
local function make24()
end
local C6 = {}
C6.__index = C6
--: extends(C6, R1)]] } },
{ "88 found by a search, 58", "refused", { main = [[
require("a")]], a = [[
 require("m")
do if x then if x == true then end
end end]], m = [[
 function call(g) --: is(g, Function({ }, { }))
end]] } },
{ "88 found by a search, 59", "refused", { main = [[
require("a")]], a = [[
 require("m")]], m = [[
local M = {}
--: Animal = { name = String } Dog = { }
local function f(a) --: is(a, Animal)
end
local function g(d) --: is(d, Dog)
end
M.v = nil
function Muse() local v = M.v return v and f(v) .. g(v) end
function Msong() local a = { "" } --: is(a, Animal)
end
return M]] } },
{ "88 found by a search, 60", "refused", { main = [[
--: Row = { Function({ }, { }) }
local row = { title = function() end } --: is(row, Row)]] } },
{ "88 found by a search, 61", "refused", { main = [[
--: R1 = { }
local function make11()
if false then
if.5 then
if ((v3 or true) ()) then
if make25() then
for i28 in step31 do
f32 = function(p33, p34)
end
end
end
end
end
end why54(function()
local v55 pcall(function()
end)
end)
if (v3 > p52) then
do
end
end
local v66 pcall(function()
if nil then
end
end)
end
local Main = {}
function Maind78(p79, p80) --
if nil then
end
end --
function Main:d81(p82, R2) is(p83()) i84 = 0, 1 do
if p83 then
if p83 then function f97() --
if nil then
end
end
end
local function f119() --
	--: returns(Number, Optional(Map(String, Boolean)))
v3 = self
end
end
end
end]] } },
{ "88 found by a search, 62", "refused", { main = [[
--: local s = { }
s ""]] } },
{ "88 found by a search, 63", "refused", { main = [[
 call( { call() })]] } },
{ "88 found by a search, 64", "refused", { main = [[
v23[ nil] = function()
if true then v24(function()
end) function step29()
end
end
if v66 then function f79(p80, p81)                                          
if v82 then
if (make83) then
p80, log[ p80] = ((false or true) and (string.find("", "")) or function()
if m1 then
end
end)
p80 %= p81
end
end
end                                                            
end
end]] } },
{ "88 found by a search, 65", "refused", { main = [[
require("c")]], c = [[
local m = require("m")
do local x = m[1] if x then for _ in ipairs(x) do y = z end
end end]], m = [[
local M = {}
--: Song = { }
local function named(s) --: is(s, Song)
end
M.v = nil
function Muse() return M and named(M.v) end
return M]] } },
{ "88 found by a search, 66", "refused", { main = [[
require("c")]], c = [[
 require("m")]], m = [[
local E = {}
E.__index = E
function M() setmetatable({ }, E)
end]] } },
{ "88 found by a search, 67", "refused", { main = [[
 function make33() made = function()
end --
local made = { d1R3 = function()
end }
end
local function g_id() end function g_first()
end
function C8() is(p84, Map())[ (table())] = function() function f88() v89 { (string()), g_id() } --
end
end
end --
function is(p10, Number)
if nil then
if v14 == "" then i16 = 3, 4, 1 do
local v18 pcall(function()
while i20 < 3 do
end
end)
while i29 < 3 do
end
end
end
end
if (false or ("" and nil)) then
f36 = function() --
do
if nil then
do
if (false or false) then
if ((nil or true) or false) then function f60()
end
end
end
end
end
end
end
if v66 == "" then
v67[ assert()] = function() function f70()
end
end
if v74 == "" then
for i75, x76 in ipairs do
while i77 < 3 do
end
end
end
end
end
end]] } },
{ "88 found by a search, 68", "refused", { main = [[
require("b")]], b = [[
local m = require("m")
do m.both.pass(|| -> 1) if x then
end end]], m = [[
local M = {} function call() --
end
M.both = { pass = function(...) return ... end }
return M]] } },
{ "88 found by a search, 69", "passes", { main = [[
local C = {}
function C:f() --
end]] } },
{ "88 found by a search, 70", "refused", { main = [[
require("b")]], b = [[
local m = require("m")
do m.memo( m) if x then y = 2
end end]], m = [[
local M = {}
function M.memo() if cache[k] then f() end --
end
return M]] } },
{ "88 found by a search, 71", "refused", { main = [[
 require("m2") function make112()
end
repeat
do
if nil then function f120()
end
end
end
until n111 > 2 or nil
if v134 then
if (m1(false, v134) or nil) then
if ((true or true)) then
end
end
end]], m1 = [[
--: K4 = { type = "",(( Number)) }
--: E7 = OneOf( K4)
local function make16()( p32)() function f33()
if v17 then
if nil then
end why23 =(function()
if v24 ~ nil then
end
end)
end
end
end]], m2 = [[
local m1 = require("m1") function make70() i56 = 1, 4 do
end
if (nil == 7) then
if v64 ~ nil ~ nil then
local v66 --: is(v66, m1.E7)
local function f67() --
if (p68 and v66.type == "") then
if v69 ~ nil then v71 =(function()
end)
end
end
end --
end
end why102 = pcall() (p100("", function()
end)), nil
end]] } },
{ "89 a number for a format, from a function in a table", "passes", [[
local t = { f = function() return 1 end }
return ("%d"):format(t.f())]] },
{ "89 the same from a function that gives nothing", "refused", [[
local t = { f = function() end }
return ("%d"):format(t.f())]] },
{ "89 a number for a format, from a parameter", "passes", [[
local function show(f) return ("%d"):format(f()) end
return show(function() return 1 end)]] },
{ "89 the same with a function that gives nothing", "refused", [[
local function show(f) return ("%d"):format(f()) end
return show(function() end)]] },
{ "89 one of two functions, the later one gives nothing", "refused", [[
local function show(f, c)
	local g = function() return 1 end
	if c then g = f end
	return ("%d"):format(g())
end
return show(function() end, true)]] },
{ "89 two numbers for a format, the call gives one", "refused", [[
local t = { f = function() return 1 end }
return ("%d %d"):format(t.f())]] },
{ "89 two numbers for a format, the call gives both", "passes", [[
local t = { f = function() return 1, 2 end }
return ("%d %d"):format(t.f())]] },
{ "89 any value and a number for a format, the call gives nothing", "refused", [[
local t = { f = function() end }
return ("%s %d"):format(t.f())]] },
{ "89 any value and a number for a format, the call gives nil only", "refused", [[
local t = { f = function() return nil end }
return ("%s %d"):format(t.f())]] },
{ "89 a number and any value for a format, the call gives one", "refused", [[
local t = { f = function() return 1 end }
return ("%d %s"):format(t.f())]] },
{ "89 two functions of a module that call each other, with a format", "passes", [[
local M = {}
function M.a(n)
	if n == 0 then return 1 end
	return #("%d"):format(M.b(n - 1))
end
function M.b(n)
	if n == 0 then return 2 end
	return #("%d"):format(M.a(n - 1))
end
return M.a(3)]] },
{ "89 the same where one can give nothing", "refused", [[
local M = {}
function M.a(n)
	if n == 0 then return end
	return #("%d"):format(M.b(n - 1))
end
function M.b(n)
	if n == 0 then return 2 end
	return #("%d"):format(M.a(n - 1))
end
return M.a(3)]] },
{ "89 a function without a result, as text", "refused", [[
local function show(f) return tostring(f()) end
return show(function() end)]] },
{ "89 a number for a format, from a function without results", "refused", [[
local function f() end
return ("%d"):format(f())]] },
{ "89 a format without its number", "refused", [[
return ("%d"):format()]] },
{ "89 a number for a format, from a function that another file hands in", "refused", { main = [[
local m = require("m")
return m.show(function() end)]], m = [[
local M = {}
function M.show(f) return ("%d"):format(f()) end
return M]] } },
{ "89 any two values for a format, from a call of a table's function", "refused", [[
local t = { f = function() return 1 end }
return ("%s %s"):format(t.f())]] },
{ "89 a call after a value for a format", "refused", [[
local t = { f = function() return 1 end }
return ("%s %s"):format(1, t.f())]] },
{ "89 table.insert with a call that may give nothing", "refused", [[
local t, list = { f = function() end }, {}
table.insert(list, t.f())
return list]] },
{ "89 table.insert with nothing but a call", "refused", [[
local t = { f = function() return {}, 1 end }
table.insert(t.f())
return t]] },
{ "90 two arguments that are missing", "refused", [[
return ("%d %d"):format()]] },
{ "90 two arguments that are missing, any value", "refused", [[
return ("%s %s"):format()]] },
{ "90 two arguments of an open call that are missing", "refused", [[
local t = { f = function() return 1 end }
return ("%s %s %s"):format(t.f())]] },
{ "90 a call that isn't about any number of values", "passes", [[
local t = { f = function() return "a" end }
return ("abc"):find(t.f())]] },
-- Types with parameters
{ "91 a parameter in a field can be written, 1", "refused", [[
--: Animal = { name = String }
--: Dog = { name = String, age = Number }
--: extends(Dog, Animal)
--: function Box(T) return { value = T } end
local function fill(box) --: is(box, Box(Animal))
	box.value = { name = "Tom" }
end
local kennel = { value = { name = "Rex", age = 3 } } --: is(kennel, Box(Dog))
fill(kennel)
return kennel.value.age + 1]] },
{ "91 a parameter in a field can be written, 2", "refused", [[
--: Animal = { name = String }
--: Dog = { name = String, age = Number }
--: extends(Dog, Animal)
--: function Signal(T) return { get = Function({}, { T }) } end
local dogs = { get = function() return { name = "Rex", age = 3 } end } --: is(dogs, Signal(Dog))
local function change(animals) --: is(animals, Signal(Animal))
	animals.get = function() return { name = "Tom" } end
end
change(dogs)
return dogs.get().age + 1]] },
{ "91 what only comes out of a method, 3", "passes", [[
--: Animal = { name = String }
--: Dog = { name = String, age = Number }
--: extends(Dog, Animal)
--: function Source(T) return { get = Method({}, { T }) } end
local Dogs = {}
Dogs.__index = Dogs
function Dogs:get()
	--: returns(Dog)
	return { name = "Rex", age = 3 }
end
--: extends(Dogs, Source(Dog))
local function name(source) --: is(source, Source(Animal))
	return source:get().name
end
return name(setmetatable({}, Dogs)):upper()]] },
{ "91 the wrong way round, 4", "refused", [[
--: Animal = { name = String }
--: Dog = { name = String, age = Number }
--: extends(Dog, Animal)
--: function Listener(T) return Function({ T }, {}) end
local function hear(listener) --: is(listener, Listener(Animal))
	listener({ name = "Tom" })
end
local function age(dog) --: is(dog, Dog)
	local _ = dog.age + 1
end
hear(age)]] },
{ "91 a listener of animals hears dogs, 5", "passes", [[
--: Animal = { name = String }
--: Dog = { name = String, age = Number }
--: extends(Dog, Animal)
--: function Listener(T) return Function({ T }, {}) end
local function hear(listener) --: is(listener, Listener(Dog))
	listener({ name = "Rex", age = 3 })
end
local function name(animal)
	local _ = animal.name:upper()
end --: is(name, Listener(Animal))
hear(name)]] },
{ "91 through a parent, 6", "refused", [[
--: Animal = { name = String }
--: Dog = { name = String, age = Number }
--: extends(Dog, Animal)
--: function Box(T) return { value = T } end
--: function Big(T) return { value = T, size = Number } end
--: extends(Big(T), Box(T))
local function fill(box) --: is(box, Box(Animal))
	box.value = { name = "Tom" }
end
local big = { value = { name = "Rex", age = 3 }, size = 2 } --: is(big, Big(Dog))
fill(big)
return big.value.age + 1]] },
{ "91 a parent of other parameters, 7", "refused", [[
--: function Box(T) return { value = T } end
--: function Pair(A, B) return { value = A, other = B } end
--: extends(Pair(A, B), Box(B))
return 1]] },
{ "91 a parent of other parameters, 8", "passes", [[
--: function Box(T) return { value = T } end
--: function Pair(A, B) return { value = A, other = B } end
--: extends(Pair(A, B), Box(A))
local function get(box)
	--: is(box, Box(T))
	--: returns(T)
	return box.value
end
local pair = { value = "a", other = 1 } --: is(pair, Pair(String, Number))
return get(pair):upper()]] },
{ "91 a parent of other parameters, 9", "refused", [[
--: function Box(T) return { value = T } end
--: function Pair(A, B) return { value = A, other = B } end
--: extends(Pair(A, B), Box(A))
local function get(box)
	--: is(box, Box(T))
	--: returns(T)
	return box.value
end
local pair = { value = "a", other = 1 } --: is(pair, Pair(String, Number))
return get(pair) + 1]] },
{ "91 a value of another call, 10", "refused", [[
local last = {} --: is(last, List(Number))
local function both(x) --: is(x, T)
	--: returns(T)
	local seen = nil
	local function inner(y)
		--: is(y, U)
		--: returns(U)
		seen = y return seen
	end
	inner(5)
	inner("a")
	return x
end
return both(1) + 1]] },
{ "91 a value of another call, 11", "refused", [[
local box = {}
local function swap(x)
	--: is(x, T)
	--: returns(T)
	local old = box.value
	box.value = x
	return old or x
end
swap("a")
return swap(1) + 1]] },
{ "91 a value of another call, 12", "refused", [[
local all = {}
local function swap(x)
	--: is(x, T)
	--: returns(T)
	table.insert(all, x)
	return all[1] or x
end
swap("a")
return swap(1) + 1]] },
{ "91 the T of the function around, 13", "refused", [[
local function outer(x)
	--: is(x, T)
	--: returns(T)
	local function inner(y)
		--: is(y, T)
		--: returns(T)
		return x
	end
	return inner("a")
end
return outer(1) + 1]] },
{ "91 the T of the function around, 14", "passes", [[
local function outer(x)
	--: is(x, T)
	--: returns(T)
	local function inner(y)
		--: is(y, T)
		--: returns(T)
		return y
	end
	return inner(x)
end
return outer(1) + 1]] },
{ "91 a U of its own, 15", "refused", [[
local function outer(x)
	--: is(x, T)
	--: returns(T)
	local function inner(y)
		--: is(y, U)
		--: returns(U)
		return x
	end
	return inner("a")
end
return outer(1)]] },
{ "91 false isn't nil, 16", "refused", [[
local function first(x, y)
	--: is(x, T); is(y, String)
	--: returns(OneOf(String, Number))
	if x then return x end
	return y .. ""
end
return first(1, "a")]] },
{ "91 what was tested is there, 17", "passes", [[
local function count(list)
	--: is(list, List(T))
	--: returns(Map(T, Number))
	local counts = {} --: is(counts, Map(T, Number))
	for _, one in ipairs(list) do
		counts[one] = (counts[one] or 0) + 1
	end
	return counts
end
return (count({ "a", "b", "a" }).a or 0) + 1]] },
{ "91 what wasn't tested may be nil, 18", "refused", [[
local function key(x)
	--: is(x, T)
	--: returns(Map(T, Number))
	local t = {} --: is(t, Map(T, Number))
	t[x] = 1
	return t
end
return key(nil)]] },
{ "91 what was tested is there, 19", "passes", [[
local function key(x)
	--: is(x, T)
	--: returns(Map(T, Number))
	local t = {} --: is(t, Map(T, Number))
	if x ~= nil then t[x] = 1 end
	return t
end
return key(false), key("a"), key(nil)]] },
{ "91 an Optional of T, 20", "refused", [[
local function get(list)
	--: is(list, List(T))
	--: returns(T)
	return list[1]
end
return get({ 1 }) + 1]] },
{ "91 an Optional of T, 21", "refused", [[
local function get(list)
	--: is(list, List(T))
	--: returns(Optional(T))
	return list[1]
end
return get({ 1 }) + 1]] },
{ "91 an Optional of T, 22", "passes", [[
local function get(list)
	--: is(list, List(T))
	--: returns(Optional(T))
	return list[1]
end
return (get({ 1 }) or 2) + 1]] },
{ "91 two parameters that take turns, 23", "refused", [[
--: function Swap(A, B) return { a = A, b = B, other = Optional(Swap(B, A)) } end
local function get(swap) --: is(swap, Swap(Number, String))
	local other = swap.other
	return other and other.a + 1 or 0
end
return get({ a = 1, b = "a", other = { a = "x", b = 2 } })]] },
{ "91 two parameters that take turns, 24", "passes", [[
--: function Swap(A, B) return { a = A, b = B, other = Optional(Swap(B, A)) } end
local function get(swap) --: is(swap, Swap(Number, String))
	local other = swap.other
	return other and other.b + 1 or 0
end
return get({ a = 1, b = "a", other = { a = "x", b = 2 } })]] },
{ "91 a tree, 25", "refused", [[
--: function Tree(T) return { value = T, children = List(Tree(T)) } end
local function deep(tree) --: is(tree, Tree(Number))
	local child = tree.children[1]
	return child and child.value + 1 or 0
end
return deep({ value = 1, children = { { value = "a", children = {} } } })]] },
{ "91 only a part of a field, 26", "refused", [[
--: function Box(T) return { value = T } end
local function put(box) --: is(box, Box(Optional(Number)))
	box.value = nil
end
local box = { value = 1 } --: is(box, Box(Number))
put(box)
return box.value + 1]] },
{ "91 a parameter that isn't used, 27", "refused", [[
--: function Id(T) return { id = Number } end
--: User = { name = String }
--: Song = { title = String }
local function rename(id) --: is(id, Id(User))
	return id.id
end
local song = { id = 1 } --: is(song, Id(Song))
return rename(song)]] },
{ "91 a class in a type, 28", "passes", [[
--: function Signal(T) return { get = Function({}, { T }) } end
local Point = {}
Point.__index = Point
function Point.new(x)
	--: is(x, Number)
	--: returns(Point)
	return setmetatable({ x = x }, Point)
end
local function x(signal) --: is(signal, Signal(Point))
	return signal.get().x + 1
end
return x({ get = function() return Point.new(1) end })]] },
{ "91 of another file, 29", "refused", { m1 = [[
--: function Signal(T) return { get = Function({}, { T }) } end
local M = {}
function M.of(value)
	--: is(value, T)
	--: returns(Signal(T))
	return { get = function() return value end }
end
return M]], main = [[
local m1 = require("m1")
local function twice(signal) --: is(signal, m1.Signal(Number))
	return signal.get() * 2
end
return twice(m1.of("a"))]] } },
{ "91 of another file, 30", "passes", { m1 = [[
--: function Signal(T) return { get = Function({}, { T }) } end
local M = {}
function M.of(value)
	--: is(value, T)
	--: returns(Signal(T))
	return { get = function() return value end }
end
return M]], main = [[
local m1 = require("m1")
--: function Own(T) return { all = List(m1.Signal(T)), first = m1.Signal(T) } end
local function twice(own) --: is(own, Own(Number))
	return own.first.get() * 2
end
return twice({ all = {}, first = m1.of(2) })]] } },
{ "91 a table without a type, 31", "passes", [[
--: function Pair(A, B) return { a = A, b = B } end
local function swap(pair)
	--: is(pair, Pair(A, B))
	--: returns(Pair(B, A))
	return { a = pair.b, b = pair.a }
end
return swap({ a = 1, b = "x" }).a:upper()]] },
{ "91 a table without a type, 32", "refused", [[
--: function Pair(A, B) return { a = A, b = B } end
local function swap(pair)
	--: is(pair, Pair(A, B))
	--: returns(Pair(B, A))
	return { a = pair.b, b = pair.a }
end
return swap({ a = 1, b = "x" }).b:upper()]] },
{ "91 a table without a type, 33", "refused", [[
--: function Pair(A, B) return { a = A, b = B } end
local function swap(pair)
	--: is(pair, Pair(A, B))
	--: returns(Pair(B, A))
	return { a = pair.a, b = pair.b }
end
return swap({ a = 1, b = "x" }).a]] },
{ "91 a record in an annotation, 34", "passes", [[
local function wrap(x)
	--: is(x, T)
	--: returns({ value = T })
	return { value = x }
end
return wrap(1).value + wrap(2).value, wrap("a").value:upper()]] },
{ "91 a record in an annotation, 35", "refused", [[
local function wrap(x)
	--: is(x, T)
	--: returns({ value = T })
	return { value = x }
end
return wrap("a").value + 1]] },
{ "91 a parameter in cases, 36", "passes", [[
--: function Result(T) return OneOf({ kind = "ok", value = T }, { kind = "no", why = String }) end
local function map(result, f)
	--: is(result, Result(T)); is(f, Function({ T }, { U }))
	--: returns(Result(U))
	if result.kind == "ok" then return { kind = "ok", value = f(result.value) } end
	return { kind = "no", why = result.why }
end
local text = map({ kind = "ok", value = 1 }, function(n) return n .. "!" end)
if text.kind == "ok" then return text.value:upper() end
return text.why:upper()]] },
{ "91 a parameter in cases, 37", "refused", [[
--: function Result(T) return OneOf({ kind = "ok", value = T }, { kind = "no", why = String }) end
local function map(result, f)
	--: is(result, Result(T)); is(f, Function({ T }, { U }))
	--: returns(Result(U))
	if result.kind == "ok" then return { kind = "ok", value = f(result.value) } end
	return { kind = "no", why = result.why }
end
local text = map({ kind = "ok", value = 1 }, function(n) return n .. "!" end)
if text.kind == "ok" then return text.value + 1 end
return 1]] },
{ "91 T where a result is optional, 38", "refused", [[
--: function Result(T) return OneOf({ kind = "ok", value = T }, { kind = "no", why = String }) end
local function map(result, f)
	--: is(result, Result(T)); is(f, Function({ T }, { U }))
	--: returns(Result(U))
	if result.kind == "ok" then return { kind = "ok", value = result.value } end
	return { kind = "no", why = result.why }
end
return map]] },
{ "91 equal and not, 39", "passes", [[
local function has(list, x)
	--: is(list, List(T)); is(x, T)
	--: returns(Boolean)
	for _, one in ipairs(list) do if one == x then return true end end
	return false
end
return has({ 1, 2 }, 2), has({ "a" }, "b")]] },
{ "91 sorted by what comes with it, 40", "passes", [[
local function sorted(list, less)
	--: is(list, List(T)); is(less, Function({ T, T }, { Boolean }))
	--: returns(List(T))
	local all = {} --: is(all, List(T))
	for _, one in ipairs(list) do table.insert(all, one) end
	table.sort(all, less)
	return all
end
local first = sorted({ 3, 1, 2 }, function(a, b) return a < b end)[1]
return first and first + 1]] },
{ "91 sorted without that, 41", "refused", [[
local function sorted(list)
	--: is(list, List(T))
	--: returns(List(T))
	table.sort(list) return list
end
return sorted({ {}, {} })]] },
{ "91 joined, 42", "refused", [[
local function joined(list)
	--: is(list, List(T))
	--: returns(String)
	return table.concat(list)
end
return joined({ true, {} })]] },
{ "91 the type of it, 43", "refused", [[
local function describe(x)
	--: is(x, T)
	--: returns(String)
	if type(x) == "number" then return "number" .. x end
	return type(x)
end
return describe(1), describe({}), describe("a")]] },
{ "91 the type of it, 44", "refused", [[
local function describe(x)
	--: is(x, T)
	--: returns(String)
	if type(x) == "number" then return x:upper() end
	return type(x)
end
return describe(1), describe({}), describe("a")]] },
{ "91 through a field of a module, 45", "refused", [[
local M = {}
function M.id(x)
	--: is(x, T)
	--: returns(T)
	return x
end
local f = M.id
return f(1) + 1, f("a") + 1]] },
{ "91 a method, 46", "passes", [[
local C = {}
C.__index = C
function C.new() return setmetatable({ count = 0 }, C) end
function C:pass(x)
	--: is(x, T)
	--: returns(T)
	self.count = self.count + 1 return x
end
local c = C.new()
return c:pass(1) + 1, c:pass("a"):upper()]] },
{ "91 a method keeps it, 47", "refused", [[
local C = {}
C.__index = C
function C.new() return setmetatable({ last = nil }, C) end
function C:pass(x)
	--: is(x, T)
	--: returns(T)
	local old = self.last self.last = x return old or x
end
local c = C.new()
c:pass("a")
return c:pass(1) + 1]] },
{ "91 a circle of extends, 48", "refused", [[
--: function A1(T) return { v = T } end
--: function B1(T) return { v = T } end
--: extends(A1(T), B1(T))
--: extends(B1(T), A1(T))
return 1]] },
{ "91 a parent that ends, 49", "passes", [[
--: function Up(T) return { v = Number } end
--: function Down(T) return { v = Number, next = Optional(Up(Down(T))) } end
--: extends(Down(T), Up(List(Down(T))))
return 1]] },
{ "91 number is not its letter, 50", "refused", [[
local function f(x, y)
	--: is(x, T); is(y, T)
	--: returns(T)
	return x
end
return f(1, "a") + 1]] },
{ "92 what is told to a listener comes out, 1", "passes", [[
--: Animal = { name = String }
--: Dog = { name = String, age = Number }
--: extends(Dog, Animal)
--: function Listener(T) return Function({ T }, {}) end
--: function Source(T) return { on = Method({ Listener(T) }, {}) } end
local Dogs = {}
Dogs.__index = Dogs
function Dogs:on(listener)
	--: is(listener, Listener(Dog))
	--: returns()
	listener({ name = "Rex", age = 3 })
end
--: extends(Dogs, Source(Dog))
local function hear(source) --: is(source, Source(Dog))
	local function animals(from) --: is(from, Source(Animal))
		from:on(function(animal) local _ = animal.name:upper() end)
	end
	animals(source)
end
hear(setmetatable({}, Dogs))]] },
{ "92 what is told to a listener comes out, 2", "refused", [[
--: Animal = { name = String }
--: Dog = { name = String, age = Number }
--: extends(Dog, Animal)
--: function Listener(T) return Function({ T }, {}) end
--: function Source(T) return { on = Method({ Listener(T) }, {}) } end
local Animals = {}
Animals.__index = Animals
function Animals:on(listener)
	--: is(listener, Listener(Animal))
	--: returns()
	listener({ name = "Tom" })
end
--: extends(Animals, Source(Animal))
local function hear(source) --: is(source, Source(Animal))
	local function dogs(from) --: is(from, Source(Dog))
		from:on(function(dog) local _ = dog.age + 1 end)
	end
	dogs(source)
end
hear(setmetatable({}, Animals))]] },
{ "92 kept in a table by a function without a type, 3", "refused", [[
--: function Box(T) return { v = T } end
local function box(x)
	--: is(x, T)
	--: returns(Box(T))
	return { v = x }
end
local kept = nil
local function keep(x)
	local old = kept
	kept = box(x)
	return old
end
keep("a")
local old = keep(1)
return old and old.v + 1]] },
{ "92 kept in a table by a function without a type, 4", "refused", [[
--: function Box(T) return { v = T } end
local function box(x)
	--: is(x, T)
	--: returns(Box(T))
	return { v = x }
end
local kept = box(nil)
local function keep(x)
	local old = kept.v
	kept.v = x
	return old or x
end
keep("a")
return keep(1) + 1]] },
{ "92 a new one for each call, 5", "passes", [[
--: function Box(T) return { v = Optional(T) } end
local function new()
	--: returns(Box(T))
	return { v = nil }
end
local a, b = new(), new()
a.v, b.v = 1, "a"
return (a.v or 1) + 1, (b.v or "b"):upper()]] },
{ "92 one for two calls, 6", "refused", [[
--: function Box(T) return { v = Optional(T) } end
local function new()
	--: returns(Box(T))
	return { v = nil }
end
local a = new()
local function set(x) a.v = x end
set(1)
set("a")
return (a.v or 1) + 1]] },
{ "92 one for all calls, 7", "refused", [[
--: function Box(T) return { v = Optional(T) } end
local one = { v = nil } --: is(one, Box(Number))
local function new()
	--: returns(Box(T))
	return one
end
return new()]] },
{ "92 a method that gives its own kind, 8", "passes", [[
--: function Base(T) return { get = Method({}, { T }), same = Method({}, { Base(T) }) } end
--: function More(T) return { get = Method({}, { T }), same = Method({}, { More(T) }), size = Number } end
--: extends(More(T), Base(T))
local function get(base)
	--: is(base, Base(T))
	--: returns(T)
	return base:same():get()
end
local function both(more)
	--: is(more, More(Number))
	--: returns(Number)
	return get(more) + more:same().size
end
return both]] },
{ "92 nil where T is, 9", "refused", [[
--: function Box(T) return { v = Optional(T) } end
local function get(box)
	--: is(box, Box(T))
	--: returns(T)
	return box.v
end
return get({ v = nil }) + 1]] },
{ "92 nil where T is, 10", "refused", [[
local function none(x)
	--: is(x, T)
	--: returns(T)
	local y = nil return y
end
return none(1) + 1]] },
{ "92 nil where T is, 11", "refused", [[
local function none(x, y)
	--: is(x, T); is(y, Boolean)
	--: returns(T)
	if y then return x end
end
return none(1, false) + 1]] },
{ "92 not nil and of type T, 12", "passes", [[
local function or_else(x, y)
	--: is(x, Optional(T)); is(y, T)
	--: returns(T)
	if x ~= nil then return x end
	return y
end
return or_else(nil, 1) + 1, or_else("a", "b"):upper()]] },
{ "92 false or what comes then, 13", "refused", [[
local function or_else(x, y)
	--: is(x, Optional(T)); is(y, U)
	--: returns(U)
	return x or y
end
return or_else("a", 1) + 1]] },
{ "92 the and of a T, 14", "refused", [[
local function both(x, y)
	--: is(x, T); is(y, U)
	--: returns(U)
	return x and y
end
return both(false, 1) + 1]] },
{ "92 an argument that isn't there, 15", "refused", [[
local function id(x)
	--: is(x, T)
	--: returns(T)
	return x
end
return id() + 1]] },
{ "92 any number of T, 16", "passes", [[
local function last(...)
	--: is(..., T)
	--: returns(Optional(T))
	local all = { ... } --: is(all, List(T))
	return all[#all]
end
return (last(1, 2) or 0) + 1]] },
{ "92 any number of T, 17", "refused", [[
local function last(...)
	--: is(..., T)
	--: returns(Optional(T))
	local all = { ... } --: is(all, List(T))
	return all[#all]
end
return (last(1, "a") or 0) + 1]] },
{ "92 two of one name that are different, 18", "refused", { m1 = [[
--: function Box(T) return { v = T } end
local M = {}
function M.of(x)
	--: is(x, T)
	--: returns(Box(T))
	return { v = x }
end
return M]], main = [[
local m1 = require("m1")
--: function Box(T) return { v = T } end
local function get(box)
	--: is(box, Box(T))
	--: returns(T)
	return box.v
end
return get(m1.of(1))]] } },
{ "92 extends in another file, 19", "passes", { m1 = [[
--: function Box(T) return { v = T } end
local M = {}
function M.get(box)
	--: is(box, Box(T))
	--: returns(T)
	return box.v
end
return M]], main = [[
local m1 = require("m1")
--: function Big(T) return { v = T, size = Number } end
--: extends(Big(T), m1.Box(T))
local big = { v = "a", size = 1 } --: is(big, Big(String))
return m1.get(big):upper()]] } },
{ "92 only in a file that says it, 20", "refused", { m1 = [[
--: function Box(T) return { v = T } end
--: function Big(T) return { v = T, size = Number } end
local M = {}
function M.big(x)
	--: is(x, T)
	--: returns(Big(T))
	return { v = x, size = 1 }
end
return M]], main = [[
local m1 = require("m1")
local function get(box)
	--: is(box, m1.Box(T))
	--: returns(T)
	return box.v
end
return get(m1.big(1))]] } },
{ "92 a list of them, 21", "refused", [[
--: Animal = { name = String }
--: Dog = { name = String, age = Number }
--: extends(Dog, Animal)
local function add(list)
	--: is(list, List(Animal))
	--: returns()
	table.insert(list, { name = "Tom" })
end --: function Kennel(T) return { all = List(T) } end
local kennel = { all = {} } --: is(kennel, Kennel(Dog))
add(kennel.all)
for _, dog in ipairs(kennel.all) do local _ = dog.age + 1 end]] },
{ "92 a function that hands T on, 22", "passes", [[
local function twice(f, x)
	--: is(f, Function({ T }, { T })); is(x, T)
	--: returns(T)
	return f(f(x))
end
return twice(function(n) return n + 1 end, 1) + 1, twice(function(s) return s .. "a" end, "b"):upper()]] },
{ "92 a function that hands T on, 23", "refused", [[
local function twice(f, x)
	--: is(f, Function({ T }, { U })); is(x, T)
	--: returns(U)
	return f(f(x))
end
return twice(function(n) return n .. "" end, 1)]] },
{ "92 the letters of a method, 24", "refused", [[
local Stack = {}
Stack.__index = Stack
function Stack.new() return setmetatable({ items = {} }, Stack) end
function Stack:push(x)
	--: is(x, T)
	--: returns()
	self.items[#self.items + 1] = x
end
local s = Stack.new()
s:push(1)
return s]] },
{ "92 a stack as a table of functions, 25", "passes", [[
--: function Stack(T) return { push = Function({ T }, {}), pop = Function({}, { Optional(T) }) } end
local function new()
	--: returns(Stack(T))
	local items = {} --: is(items, List(T))
	local stack = { push = function(x) items[#items + 1] = x end, pop = function() return (table.remove(items)) end }
	--: is(stack, Stack(T))
	return stack
end
local numbers, texts = new(), new()
numbers.push(1)
texts.push("a")
return (numbers.pop() or 0) + 1, (texts.pop() or ""):upper()]] },
{ "92 a stack as a table of functions, 26", "refused", [[
--: function Stack(T) return { push = Function({ T }, {}), pop = Function({}, { Optional(T) }) } end
local function new()
	--: returns(Stack(T))
	local items = {} --: is(items, List(T))
	local stack = { push = function(x) items[#items + 1] = x end, pop = function() return (table.remove(items)) end }
	--: is(stack, Stack(T))
	return stack
end
local numbers = new()
numbers.push(1)
numbers.push("a")
return (numbers.pop() or 0) + 1]] },
{ "93 declarations of types with parameters, 1", "refused", [[
--: function Nested(T) return { inner = Optional(Nested(List(T))) } end
--: function One(T) return { two = Optional(Two(List(T))) } end
--: function Two(T) return { one = Optional(One(T)) } end
--: function Bad(T) return OneOf(T, String) end
--: function Self(T) return Self(T) end
--: function None() return String end
--: function Same(T) return T end
--: Wrong = List(Signal)
--: function Signal(T) return { get = Function({}, { T }) } end
--: More = { a = Signal(Number, String), b = Signal, c = Same(Number), d = List(T) }
--: function Typo(T) return { a = U } end
--: extends(Signal(Number), More)
local kept = nil
local function keep(x)
	--: is(x, T)
	--: returns()
	kept = x
end
local function key(x)
	--: is(x, T)
	--: returns()
	local t = {} --: is(t, Map(T, Number))
	t[x] = 1 end
local function add(x)
	--: is(x, T)
	--: returns(Number)
	return x + 1
end
local function give(x)
	--: is(x, T)
	--: returns(T)
	return 5
end
local function call(x)
	--: is(x, T)
	--: returns(T)
	return x()
end
local function wrong(x, y)
	--: is(x, T); is(y, U)
	--: returns(T)
	return y
end
local f = function(x) return x end
--: is_function(f, { T }, { T })
f = function(x) return x end
local function id(x)
	--: is(x, T)
	--: returns(T)
	return x
end
return id(5):upper(), (id("a")):upper(), function(x) --: is(x, T)
	return x
end]] },
{ "93 a mistake in the cases of a parameter", "refused", [[
--: function Shape(T) return OneOf({ k = "a", v = T }, { k = "b", v = String }) end
local function a(x) --: is(x, Shape(Number))
	return x
end
local function b(x) --: is(x, Shape(String))
	return a(x)
end
return b]] },
{ "93 declarations of types with parameters, 2", "refused", [[
--: function S(T) return { v = T } end
--: A1 = OneOf(S(Number), S(String))
--: function B1(T) return OneOf(S(T), S(String)) end
--: function C1(T) return OneOf({ k = T }, { k = "b" }) end
--: function D1(T) return OneOf({ k = "a" }, Optional(T)) end
--: function E1(T) return OneOf(List(T), List(String)) end
--: function F1(T) return OneOf(List(T), String) end
--: G1 = { a = OneOf(String, S(Number)), b = F1(F1(String)), c = Optional(D1(String)) }
--: function H1(T, T) return { a = T } end
--: function I1(...) return String end
--: function J1(T) local x = 1 return String end
--: function K1(T) end
--: function L1(T) return { T, T } end
--: function L1(T) return { T } end
--: function M1(Number) return { a = Number } end
--: function String2(List) return List(Number) end
--: N1 = { S(Number)(String) }
return 1]] },
{ "93 declarations of types with parameters, 3", "refused", [[
--: function S(T) return { v = T } end
local f = 1
--: is(f, S)
--: is(f, Number(String))
--: is_function(f, S, S)
--: extends(S, S)
--: extends(S(T), S(T))
--: extends(S(T), S(List(T)))
--: extends(S(T), T)
--: is(S, Number)
--: is(S(Number), Number)
--: function f.x(T) return T end
--: function f(T) return T end
--: local function L2(T) return { a = T } end
--: function M.S(T) return T end
--: function M:S(T) return T end
--: X = function(T) return T end
S(1)
return S]] },
{ "93 the letter of a function in a type that it uses", "refused", [[
local function f(x)
	--: is(x, T)
	--: returns(T)
	return x
end --: X = { a = T }
return f(1, { a = 1 })]] },
{ "93 a parameter without a type, where one with parameters would do", "refused", [[
--: function Signal(T) return { get = Function({}, { T }), changed = Function({ Function({ T }, {}) }, {}) } end
--: function Many(A, B) return { first = A, second = B } end
--: S = OneOf(Many(S, S), List(String), List(Number))
local function read(signal) return signal.get() end
local function second(many) return many.second end
return read, second, (function(signal) return signal.get() end)]] },
{ "94 both parameters, one each way", "passes", [[
--: Animal = { name = String }
--: Dog = { name = String, age = Number }
--: extends(Dog, Animal)
--: function Change(A, B) return { go = Method({ A }, { B }) } end
local function f(x)
	--: is(x, Change(Animal, Dog))
	--: returns(Change(Dog, Animal))
	return x
end
return f
]] },
{ "94 both parameters, the wrong way", "refused", [[
--: Animal = { name = String }
--: Dog = { name = String, age = Number }
--: extends(Dog, Animal)
--: function Change(A, B) return { go = Method({ A }, { B }) } end
local function f(x)
	--: is(x, Change(Dog, Animal))
	--: returns(Change(Animal, Dog))
	return x
end
return f
]] },
{ "94 a circle of types, 1", "refused", [[
--: function A(T) return { x = Optional(B(T)) } end
--: function B(T) return { y = Optional(A(List(T))) } end
return 1
]] },
{ "94 a circle of types, 2", "refused", [[
--: function B(T) return { y = Optional(A(List(T))) } end
--: function A(T) return { x = Optional(B(T)) } end
return 1
]] },
{ "94 a circle of types, 3", "refused", [[
--: function A(T) return { x = Optional(B(T)) } end
--: function B(T) return { y = Optional(C(T)) } end
--: function C(T) return { z = Optional(A(List(T))) } end
return 1
]] },
{ "94 a circle of types, 4", "refused", [[
--: function C(T) return { z = Optional(A(List(T))) } end
--: function B(T) return { y = Optional(C(T)) } end
--: function A(T) return { x = Optional(B(T)) } end
return 1
]] },
{ "94 a circle of types, 5", "refused", [[
--: function A(T, U) return { x = Optional(A(U, List(T))) } end
return 1
]] },
{ "94 a circle of types, 6", "passes", [[
--: function A(T) return { x = Optional(B(A(T))) } end
--: function B(T) return { y = T } end
return 1
]] },
{ "94 a circle of types, 7", "refused", [[
--: function A(T) return { x = Optional(B(A(T))) } end
--: function B(T) return { y = Optional(A(T)) } end
return 1
]] },
{ "94 a circle of types, 8", "passes", [[
--: function A(T) return { x = Optional(B(List(T))) } end
--: function B(T) return { y = Optional(B(T)) } end
return 1
]] },
{ "94 a circle of types, 9", "passes", [[
--: function A(T, U) return { x = Optional(A(U, T)) } end
return 1
]] },
{ "94 a circle of types, 10", "passes", [[
--: function A(T, U) return { x = Optional(A(T, List(T))) } end
return 1
]] },
{ "94 a type that grows by what it extends", "refused", [[
--: function P(T) return {} end
--: function C(T) return {} end
--: extends(C(T), P(C(List(T))))
return 1
]] },
{ "94 a type that extends one of itself", "passes", [[
--: function P(T) return {} end
--: function C(T) return {} end
--: extends(C(T), P(C(T)))
local function f(x)
	--: is(x, C(Number))
	--: returns(P(C(Number)))
	return x
end
return f
]] },
{ "94 two ways up to one type", "passes", [[
--: Animal = { name = String }
--: Dog = { name = String, age = Number }
--: extends(Dog, Animal)
--: function Top(T) return { get = Method({}, { T }) } end
--: function L(T) return { get = Method({}, { T }) } end
--: function R(T) return { get = Method({}, { T }), more = Number } end
--: function Low(T) return { get = Method({}, { T }), more = Number } end
--: extends(L(T), Top(T))
--: extends(R(T), Top(T))
--: extends(Low(T), L(T)); extends(Low(T), R(T))
local function f(x)
	--: is(x, Low(Dog))
	--: returns(Top(Animal))
	return x
end
local function g(x)
	--: is(x, Low(Dog))
	--: returns(R(Animal))
	return x
end
return f, g
]] },
{ "94 an extends that is only in a file that isn't used", "refused", { a = [[
--: function P(T) return { v = T } end
--: function C(T) return { v = T } end
return {}
]],
b = [[
local a = require("a")
--: extends(a.C(T), a.P(T))
return {}
]],
main = [[
local a = require("a")
local function f(x)
	--: is(x, a.C(Number))
	--: returns(a.P(Number))
	return x
end
return f
]] } },
{ "94 an extends in a file that is used", "passes", { a = [[
--: function P(T) return { v = T } end
--: function C(T) return { v = T } end
return {}
]],
b = [[
local a = require("a")
--: extends(a.C(T), a.P(T))
return {}
]],
main = [[
local a = require("a")
require("b")
local function f(x)
	--: is(x, a.C(Number))
	--: returns(a.P(Number))
	return x
end
return f
]] } },
{ "94 extends with the letters swapped", "refused", [[
--: function P(A, B) return { a = A, b = B } end
--: function C(A, B) return { a = A, b = B } end
--: extends(C(A, B), P(B, A))
return 1
]] },
{ "94 extends with the letters in their order", "passes", [[
--: function P(X, Y) return { a = Y, b = X } end
--: function C(A, B) return { a = A, b = B } end
--: extends(C(U, T), P(T, U))
local function f(x)
	--: is(x, C(Number, String))
	--: returns(P(String, Number))
	return x
end
return f
]] },
{ "94 extends with the same letter twice", "refused", [[
--: function P(X) return { a = X } end
--: function C(A, B) return { a = A, b = B } end
--: extends(C(T, T), P(T))
return 1
]] },
{ "94 extends with a letter that only the second has", "refused", [[
--: function P(X) return { n = Number } end
--: function C(A) return { n = Number } end
--: extends(C(T), P(U))
return 1
]] },
{ "94 a letter in the extends of two types without parameters", "refused", [[
--: P = { n = Number }
--: C = { n = Number }
--: extends(C, P(T))
return 1
]] },
{ "94 a record in a record with a parameter", "refused", [[
--: function S(T) return { a = { b = { c = T } }, n = { m = Number } } end
local function f(x)
	--: is(x, S(Number))
	--: returns(Number)
	return x.a.b.c + x.n.m
end
local function g(x)
	--: is(x, S(String))
	--: returns(Number)
	return x.a.b.c + 1
end
return f, g
]] },
{ "94 a record in a record with two parameters", "passes", [[
--: function S(T, U) return { a = { t = T, u = { u = U, t = T } }, all = List({ u = U }), n = { m = Number } } end
local function f(x)
	--: is(x, S(Number, String))
	--: returns(Number)
	return x.a.t + #x.a.u.u + x.a.u.t + #x.all + x.n.m
end
local function g(x)
	--: is(x, S(String, Number))
	--: returns(Number)
	return #x.a.t + x.a.u.u
end
return f({ a = { t = 1, u = { u = "a", t = 2 } }, all = { { u = "" } }, n = { m = 1 } }), g
]] },
{ "94 a record in the annotation of a function", "refused", [[
local function f(x)
	--: is(x, { v = T })
	--: returns({ v = T })
	return { v = x.v }
end
local a = f({ v = 1 }).v + 1
return a, f({ v = "a" }).v + 1
]] },
{ "94 a record in a type after one with a parameter", "refused", [[
--: function S(T) return { a = { t = T }, b = { n = Number } } end
--: Plain = { a = { n = Number }, s = S({ n = Number }) }
local function f(x)
	--: is(x, Plain)
	--: returns(Number)
	return x.a.n + x.s.a.t.n + x.s.b.n
end
local function g(x)
	--: is(x, Plain)
	--: returns(Number)
	return x.s.a.t.m
end
return f, g
]] },
{ "94 T that was tested for nil stays T", "passes", [[
local function f(x, y)
	--: is(x, T); is(y, T)
	--: returns(T)
	if x == nil then return y end return x
end
local function g(x)
	--: is(x, T)
	--: returns(Optional(T))
	if x ~= nil then return x end return nil
end
local function h(x, s)
	--: is(x, T); is(s, Set(T))
	--: returns(Set(T))
	if x == nil then return s end s[x] = true return s
end
local function i(x, s)
	--: is(x, T); is(s, Set(T))
	--: returns(Set(T))
	if not x then return s end s[x] = true return s
end
return f(nil, 1), g(1), h(1, {}), i(2, {})
]] },
{ "94 T that is nil after a test isn't T without nil", "refused", [[
local function h(x, s)
	--: is(x, T); is(s, Set(T))
	--: returns(Set(T))
	if x == nil then s[x] = true end return s
end
return h
]] },
{ "94 T where it was false or nil", "refused", [[
local function h(x, s)
	--: is(x, T); is(s, Set(T))
	--: returns(Set(T))
	if x then return s end s[x] = true return s
end
return h(nil, {})
]] },
{ "94 T after a test for something else", "refused", [[
local function h(x, s)
	--: is(x, T); is(s, Set(T))
	--: returns(Set(T))
	if type(x) == "number" then return s end s[x] = true return s
end
return h(nil, {})
]] },
{ "94 a result that is there may be left out only if it can be nil", "refused", [[
local function h(x)
	--: is(x, T)
	--: returns(T)
	if x == nil then return end return x
end
return h
]] },
{ "94 a function in a table, with letters", "refused", [[
local M = {}
M.a = function(x)
	--: is(x, T)
	--: returns(List(T))
	return { x }
end
function M.b(x)
	--: is(x, T)
	--: returns(List(T))
	return { x }
end
local c
c = function(x)
	--: is(x, T)
	--: returns(List(T))
	return { x }
end
local d
function d(x)
	--: is(x, T)
	--: returns(List(T))
	return { x }
end
local n = 0
for _, f in ipairs({ 1 }) do
	n = n + (M.a(1)[1] or 0) + #(M.a("")[1] or "") + (M.b(1)[1] or 0) + #(M.b("")[1] or "")
	n = n + (c(1)[1] or 0) + #(c("")[1] or "") + (d(1)[1] or 0) + #(d("")[1] or "") + f
end
return M.a("")[1] + 1
]] },
{ "94 a function in a table, with letters, used well", "passes", [[
local M = {}
M.a = function(x)
	--: is(x, T)
	--: returns(List(T))
	return { x }
end
function M.b(x)
	--: is(x, T)
	--: returns(List(T))
	return { x }
end
local c
c = function(x)
	--: is(x, T)
	--: returns(List(T))
	return { x }
end
local d
function d(x)
	--: is(x, T)
	--: returns(List(T))
	return { x }
end
return (M.a(1)[1] or 0) + #(M.a("")[1] or "") + (M.b(1)[1] or 0) + #(M.b("")[1] or "")
	+ (c(1)[1] or 0) + #(c("")[1] or "") + (d(1)[1] or 0) + #(d("")[1] or "")
]] },
{ "94 a function of a table that is defined twice", "refused", [[
local M = {}
function M.a(x)
	--: is(x, T)
	--: returns(T)
	return x
end
function M.a(x)
	--: is(x, T)
	--: returns(T)
	return x
end
return M
]] },
{ "94 an annotation with letters before the function", "refused", [[
local M = {}
--: is_function(M.id, { T }, { T })
function M.id(x) return x end
return M.id(1) + #M.id("a")
]] },
{ "94 a function with letters in one with the same", "refused", [[
local function f(x)
	--: is(x, T)
	--: returns(Number)
	local function g(y)
		--: is(y, T)
		--: returns(T)
		return y
	end
	return g(1)
end
return f("a")
]] },
{ "94 a function with letters of its own in one with others", "passes", [[
local function f(x)
	--: is(x, T)
	--: returns(T, Number)
	local function g(y)
		--: is(y, U)
		--: returns(U)
		return y
	end
	return g(x), g(1)
end
local a, b = f("a")
return a:upper(), b + 1
]] },
{ "94 assigned twice", "refused", [[
local f = function(x) return x end
f = function(x)
	--: is(x, T)
	--: returns(T)
	return x
end
return f(1)]] },
{ "94 before", "refused", [[
local M = {}
--: is_function(M.id, { Number }, { T })
function M.id(x) return x end
return M.id(1)]] },
{ "94 before local", "refused", [[
--: is_function(id, { T }, { T })
local function id(x) return x end
return id(1)]] },
{ "94 a OneOf with itself for a certain type in it", "refused", [[
--: function Rose(T) return OneOf({ k = "a", v = T }, { k = "b", n = Rose(Number) }) end
local function f(x) --: is(x, Rose(String))
	if x.k == "b" then
		local n = x.n
		if n.k == "a" then return n.v + 1 end
		return 0
	end
	return x.v + 1
end
return f]] },
{ "94 a OneOf with itself for a certain type in it, used well", "passes", [[
--: function Rose(T) return OneOf({ k = "a", v = T }, { k = "b", n = Rose(Number) }) end
local function f(x) --: is(x, Rose(String))
	if x.k == "b" then
		local n = x.n
		if n.k == "a" then return n.v + 1 end
		return 0
	end
	return #x.v
end
return f({ k = "b", n = { k = "a", v = 1 } }) + f({ k = "a", v = "" })]] },
{ "94 a function with itself for a certain type in it", "passes", [[
--: function Then(T) return Function({ T }, { Optional(Then(Number)) }) end
local function f(g) --: is(g, Then(String))
	local h = g("a")
	return h and h(1)
end
return f]] },
{ "94 a function with itself for a certain type in it, used badly", "refused", [[
--: function Then(T) return Function({ T }, { Optional(Then(Number)) }) end
local function f(g) --: is(g, Then(String))
	local h = g("a")
	return h and h("a")
end
return f]] },
{ "94 one that is kept outside and given back", "refused", [[
--: function Cell(T) return { all = List(T) } end
local function empty()
	--: returns(Cell(T))
	return { all = {} }
end
local kept = { c = empty() }
local function set()
	local c = empty()
	kept.c = c
	return c
end
set().all[1] = 1
return (kept.c.all[1] or "a"):upper()]] },
{ "94 what reads one is kept outside", "refused", [[
--: function Cell(T) return { all = List(T) } end
--: function Reader(T) return { get = Method({}, { Optional(T) }) } end
local function empty()
	--: returns(Cell(T))
	return { all = {} }
end
local function reader(cell)
	--: is(cell, Cell(T))
	--: returns(Reader(T))
	error("none of " .. #cell.all)
end
local kept = { r = reader(empty()) }
local function set()
	local c = empty()
	kept.r = reader(c)
	return c
end
set().all[1] = 1
return (kept.r:get() or "a"):upper()]] },
{ "94 what writes one is kept outside", "refused", [[
--: function Cell(T) return { all = List(T) } end
--: function Writer(T) return { put = Method({ T }, {}) } end
local function empty()
	--: returns(Cell(T))
	return { all = {} }
end
local function writer(cell)
	--: is(cell, Cell(T))
	--: returns(Writer(T))
	error("none of " .. #cell.all)
end
local kept = { w = writer(empty()) }
local function set()
	local c = empty()
	kept.w = writer(c)
	return c
end
local c = set()
kept.w:put(1)
return (c.all[1] or "a"):upper()]] },
{ "94 letters in a function without an annotation of its own", "passes", [[
--: function Cell(T) return { all = List(T) } end
local function copy(x) --: is(x, Cell(T))
	local new = { all = x.all } --: is(new, Cell(T))
	return new
end
local function first(c)
	--: is(c, Cell(Number))
	--: returns(Optional(Number))
	return c.all[1]
end
local function text(c)
	--: is(c, Cell(String))
	--: returns(Optional(String))
	return c.all[1]
end
return first(copy({ all = { 1 } })), text(copy({ all = { "" } }))]] },
{ "94 letters in a function without an annotation of its own, used badly", "refused", [[
--: function Cell(T) return { all = List(T) } end
local function copy(x) --: is(x, Cell(T))
	local new = { all = x.all } --: is(new, Cell(T))
	return new
end
local function first(c)
	--: is(c, Cell(Number))
	--: returns(Optional(Number))
	return c.all[1]
end
return first(copy({ all = { "a" } }))]] },
{ "94 what isn't a declaration of a type with parameters, 1", "refused", "--: function A(T) return { a = T }, { b = T } end\nreturn 1" },
{ "94 what isn't a declaration of a type with parameters, 2", "refused", "--: function A(T, ...) return { a = T } end\nreturn 1" },
{ "94 what isn't a declaration of a type with parameters, 3", "refused", "local M = {}\n--: function M:a(T) return { a = T } end\nreturn M" },
{ "94 what isn't a declaration of a type with parameters, 4", "refused", "--: function A(T) return end\nreturn 1" },
{ "94 what isn't a declaration of a type with parameters, 5", "refused", "--: function A(T) if T then end end\nreturn 1" },
{ "94 what isn't a declaration of a type, 1", "refused", "--: Aa, Bb = { n = Number }\nreturn 1" },
{ "94 what isn't a declaration of a type, 2", "refused", "--: Aa = { n = Number }, { n = Number }\nreturn 1" },
{ "92 named functions, 1", "passes", [[
--: Image = { n = Number }
--: Blur = Function({ Image, Number }, { Image })
--: Sharpen = Function({ Image, Number }, { Image })
local function use(f) --: is(f, Blur)
	return f({ n = 1 }, 2).n + 1
end
return use(function(i, n) return { n = i.n + n } end)]] },
{ "92 named functions, 2", "refused", [[
--: Image = { n = Number }
--: Blur = Function({ Image, Number }, { Image })
--: Sharpen = Function({ Image, Number }, { Image })
local function use(f) --: is(f, Blur)
	return f({ n = 1 }, 2).n + 1
end
local function edges(i, n)
	i.n = n
	return i
end --: is(edges, Sharpen)
return use(edges)]] },
{ "92 named functions, 3", "refused", [[
--: Image = { n = Number }
--: Blur = Function({ Image, Number }, { Image })
--: Sharpen = Function({ Image, Number }, { Image })
local function use(f) --: is(f, Blur)
	return f({ n = 1 }, 2).n + 1
end
local function edges(i, n)
	--: is(i, Image); is(n, Number)
	--: returns(Image)
	i.n = n
	return i
end
return use(edges)]] },
{ "92 named functions, 4", "refused", [[
--: Image = { n = Number }
--: Blur = Function({ Image, Number }, { Image })
--: Sharpen = Function({ Image, Number }, { Image })
local function use(f) --: is(f, Blur)
	return f({ n = 1 }, 2).n + 1
end
local function edges(i) return i end
return use(edges)]] },
{ "92 named functions, 5", "passes", [[
--: Image = { n = Number }
--: Blur = Function({ Image, Number }, { Image })
--: Sharpen = Function({ Image, Number }, { Image })
local function use(f) --: is(f, Blur)
	return f({ n = 1 }, 2).n + 1
end
local function edges(i, n)
	i.n = n
	return i
end --: is(edges, Blur)
return use(edges)]] },
{ "92 named functions, 6", "passes", [[
--: Image = { n = Number }
--: Blur = Function({ Image, Number }, { Image })
--: Sharpen = Function({ Image, Number }, { Image })
local function use(f) --: is(f, Blur)
	return f({ n = 1 }, 2).n + 1
end
--: extends(Sharpen, Blur)
local function edges(i, n)
	i.n = n
	return i
end --: is(edges, Sharpen)
return use(edges)]] },
{ "92 named functions, 7", "refused", [[
--: Image = { n = Number }
--: Blur = Function({ Image, Number }, { Image })
--: Sharpen = Function({ Image, Number }, { Image })
local function use(f) --: is(f, Blur)
	return f({ n = 1 }, 2).n + 1
end
--: extends(Blur, Sharpen)
local function edges(i, n)
	i.n = n
	return i
end --: is(edges, Sharpen)
return use(edges)]] },
{ "92 named functions, 8", "refused", [[
--: Image = { n = Number }
--: Blur = Function({ Image, Number }, { Image })
--: Sharpen = Function({ Image, Number }, { Image })
local function use(f) --: is(f, Blur)
	return f({ n = 1 }, 2).n + 1
end
--: Text = Function({ Image, String }, { Image })
--: extends(Text, Blur)
return use]] },
{ "92 named functions, 9", "refused", [[
--: Image = { n = Number }
--: Blur = Function({ Image, Number }, { Image })
--: Sharpen = Function({ Image, Number }, { Image })
local function use(f) --: is(f, Blur)
	return f({ n = 1 }, 2).n + 1
end
--: Text = Function({ Image, Number }, { String })
--: extends(Text, Blur)
return use]] },
{ "92 named functions, 10", "refused", [[
--: Image = { n = Number }
--: Blur = Function({ Image, Number }, { Image })
--: Sharpen = Function({ Image, Number }, { Image })
local function use(f) --: is(f, Blur)
	return f({ n = 1 }, 2).n + 1
end
--: Text = Function({ Image, Number, String }, { Image })
--: extends(Text, Blur)
return use]] },
{ "92 named functions, 11", "passes", [[
--: Image = { n = Number }
--: Blur = Function({ Image, Number }, { Image })
--: Sharpen = Function({ Image, Number }, { Image })
local function use(f) --: is(f, Blur)
	return f({ n = 1 }, 2).n + 1
end
--: Short = Function({ Image }, { Image })
--: extends(Short, Blur)
local function same(i) return i end --: is(same, Short)
return use(same)]] },
{ "92 named functions, 12", "refused", [[
--: Image = { n = Number }
--: Blur = Function({ Image, Number }, { Image })
--: Sharpen = Function({ Image, Number }, { Image })
local function use(f) --: is(f, Blur)
	return f({ n = 1 }, 2).n + 1
end
--: extends(Blur, Image)
return use]] },
{ "92 named functions, 13", "refused", [[
--: Image = { n = Number }
--: Blur = Function({ Image, Number }, { Image })
--: Sharpen = Function({ Image, Number }, { Image })
local function use(f) --: is(f, Blur)
	return f({ n = 1 }, 2).n + 1
end
--: extends(Image, Blur)
return use]] },
{ "92 named functions, 14", "passes", [[
--: Image = { n = Number }
--: Blur = Function({ Image, Number }, { Image })
--: Sharpen = Function({ Image, Number }, { Image })
local function use(f) --: is(f, Blur)
	return f({ n = 1 }, 2).n + 1
end
local function plain(f) --: is(f, Function({ Image, Number }, { Image }))
	return f({ n = 1 }, 2).n + 1
end
local function edges(i, n)
	i.n = n
	return i
end --: is(edges, Blur)
return plain(edges)]] },
{ "92 named functions, 15", "refused", [[
--: Image = { n = Number }
--: Blur = Function({ Image, Number }, { Image })
--: Sharpen = Function({ Image, Number }, { Image })
local function use(f) --: is(f, Blur)
	return f({ n = 1 }, 2).n + 1
end
local function plain(f) --: is(f, Function({ Image, Number }, { Image }))
	return use(f)
end
return plain]] },
{ "92 named functions, 16", "refused", [[
--: Image = { n = Number }
--: Blur = Function({ Image, Number }, { Image })
--: Sharpen = Function({ Image, Number }, { Image })
local function use(f) --: is(f, Blur)
	return f({ n = 1 }, 2).n + 1
end
local function plain(f) --: is(f, Function({ Function({ Image, Number }, { Image }) }, { Number }))
	return f(function(i) return i end)
end
return plain(use)]] },
{ "92 named functions, 17", "refused", [[
--: Image = { n = Number }
--: Blur = Function({ Image, Number }, { Image })
--: Sharpen = Function({ Image, Number }, { Image })
local function use(f) --: is(f, Blur)
	return f({ n = 1 }, 2).n + 1
end
local all = {} --: is(all, List(Blur))
local function edges(i, n)
	i.n = n
	return i
end --: is(edges, Sharpen)
all[1] = edges
return all]] },
{ "92 named functions, 18", "passes", [[
--: Image = { n = Number }
--: Blur = Function({ Image, Number }, { Image })
--: Sharpen = Function({ Image, Number }, { Image })
local function use(f) --: is(f, Blur)
	return f({ n = 1 }, 2).n + 1
end
local all = {} --: is(all, List(Blur))
all[#all + 1] = function(i) return i end
table.insert(all, function(i, n) i.n = n return i end)
local s = 0
for _, f in ipairs(all) do s = s + use(f) end
return s]] },
{ "92 named functions, 19", "passes", [[
--: Image = { n = Number }
--: Blur = Function({ Image, Number }, { Image })
--: Sharpen = Function({ Image, Number }, { Image })
local function use(f) --: is(f, Blur)
	return f({ n = 1 }, 2).n + 1
end
local on = { f = nil } --: is(on, { f = Optional(Blur) })
on.f = function(i) return i end
if on.f then return use(on.f) end]] },
{ "92 named functions, 20", "refused", [[
--: Image = { n = Number }
--: Blur = Function({ Image, Number }, { Image })
--: Sharpen = Function({ Image, Number }, { Image })
local function use(f) --: is(f, Blur)
	return f({ n = 1 }, 2).n + 1
end
local on = { f = nil } --: is(on, { f = Optional(Blur) })
local function edges(i, n)
	i.n = n
	return i
end
on.f = edges
return on]] },
{ "92 named functions, 21", "refused", [[
--: Image = { n = Number }
--: Blur = Function({ Image, Number }, { Image })
--: Sharpen = Function({ Image, Number }, { Image })
local function use(f) --: is(f, Blur)
	return f({ n = 1 }, 2).n + 1
end
local on = { f = nil } --: is(on, { f = Optional(Blur) })
return use(on.f)]] },
{ "92 named functions, 22", "refused", [[
--: Image = { n = Number }
--: Blur = Function({ Image, Number }, { Image })
--: Sharpen = Function({ Image, Number }, { Image })
local function use(f) --: is(f, Blur)
	return f({ n = 1 }, 2).n + 1
end
local function sharp(f) --: is(f, Sharpen)
	return f
end
local function both(f) return use(f), sharp(f) end
return both(function(i) return i end)]] },
{ "92 named functions, 23", "refused", [[
--: Image = { n = Number }
--: Blur = Function({ Image, Number }, { Image })
--: Sharpen = Function({ Image, Number }, { Image })
local function use(f) --: is(f, Blur)
	return f({ n = 1 }, 2).n + 1
end
return use(function(i, n) return n end)]] },
{ "92 named functions, 24", "refused", [[
--: Image = { n = Number }
--: Blur = Function({ Image, Number }, { Image })
--: Sharpen = Function({ Image, Number }, { Image })
local function use(f) --: is(f, Blur)
	return f({ n = 1 }, 2).n + 1
end
return use(function(i, n) return n:upper() end)]] },
{ "92 named functions, 25", "passes", [[
--: Image = { n = Number }
--: Blur = Function({ Image, Number }, { Image })
--: Sharpen = Function({ Image, Number }, { Image })
local function use(f) --: is(f, Blur)
	return f({ n = 1 }, 2).n + 1
end
local function id(x) return x end
return use(id(function(i) return i end))]] },
{ "92 named functions, 26", "passes", [[
--: Image = { n = Number }
--: Blur = Function({ Image, Number }, { Image })
--: Sharpen = Function({ Image, Number }, { Image })
local function use(f) --: is(f, Blur)
	return f({ n = 1 }, 2).n + 1
end
local function make(k)
	--: is(k, Number)
	--: returns(Blur)
	return function(i, n) i.n = n + k return i end
end
return use(make(2))]] },
{ "92 named functions, 27", "refused", [[
--: Image = { n = Number }
--: Blur = Function({ Image, Number }, { Image })
--: Sharpen = Function({ Image, Number }, { Image })
local function use(f) --: is(f, Blur)
	return f({ n = 1 }, 2).n + 1
end
local function make(k)
	--: is(k, Number)
	--: returns(Sharpen)
	return function(i, n) i.n = n + k return i end
end
return use(make(2))]] },
{ "92 named functions, 28", "refused", [[
--: Image = { n = Number }
--: Blur = Function({ Image, Number }, { Image })
--: Sharpen = Function({ Image, Number }, { Image })
local function use(f) --: is(f, Blur)
	return f({ n = 1 }, 2).n + 1
end
local M = {}
function M.go(f)
	--: is(f, Sharpen)
	--: returns(Number)
	return use(f)
end
return M]] },
{ "92 named functions, 29", "passes", [[
--: Half = Function({ Number }, { Number })
local function use(f) --: is(f, Half)
	return f(3) + 1
end
return use(function(n) return math.floor(n) end)]] },
{ "92 named functions, 30", "refused", [[
--: Half = Function({ Number }, { Number })
local function use(f) --: is(f, Half)
	return f(3) + 1
end
return use(math.floor)]] },
{ "92 named functions, 31", "passes", [[
local C = {}
C.__index = C
--: Heard = Function({ Number }, {})
function C.new() return setmetatable({ all = {} }, C) end
function C:on(f) --: is(f, Heard)
	self.last = f
end
local c = C.new()
c:on(function(n) local _ = n + 1 end)
if c.last then c.last(2) end]] },
{ "92 named functions, 32", "passes", [[
--: function Listener(T) return Function({ T }, {}) end
--: function Other(T) return Function({ T }, {}) end
local function tell(l) --: is(l, Listener(Number))
	l(1)
end
tell(function(n) local _ = n + 1 end)]] },
{ "92 named functions, 33", "refused", [[
--: function Listener(T) return Function({ T }, {}) end
--: function Other(T) return Function({ T }, {}) end
local function tell(l) --: is(l, Listener(Number))
	l(1)
end
local function hear(n) local _ = n + 1 end --: is(hear, Other(Number))
tell(hear)]] },
{ "92 named functions, 34", "refused", [[
--: function Listener(T) return Function({ T }, {}) end
--: function Other(T) return Function({ T }, {}) end
local function tell(l) --: is(l, Listener(Number))
	l(1)
end
local function hear(n) local _ = n:upper() end --: is(hear, Listener(String))
tell(hear)]] },
{ "92 named functions, 35", "passes", [[
--: function Listener(T) return Function({ T }, {}) end
--: function Other(T) return Function({ T }, {}) end
local function tell(l) --: is(l, Listener(Number))
	l(1)
end
--: extends(Other(T), Listener(T))
local function hear(n) local _ = n + 1 end --: is(hear, Other(Number))
tell(hear)]] },
{ "92 named functions, 36", "refused", [[
--: function Listener(T) return Function({ T }, {}) end
--: function Other(T) return Function({ T }, {}) end
local function tell(l) --: is(l, Listener(Number))
	l(1)
end
--: extends(Other(T), Listener(T))
local function hear(n) local _ = n:upper() end --: is(hear, Other(String))
tell(hear)]] },
{ "92 named functions, 37", "refused", [[
--: function Get(T) return Function({}, { T }) end
--: function Put(T) return Function({ T }, {}) end
--: extends(Put(T), Get(T))]] },
{ "92 named functions, 38", "passes", [[
--: function Listener(T) return Function({ T }, {}) end
--: function Other(T) return Function({ T }, {}) end
local function tell(l) --: is(l, Listener(Number))
	l(1)
end
--: Volume = Listener(Number)
local function hear(n) local _ = n + 1 end --: is(hear, Volume)
tell(hear)]] },
{ "92 named functions, 39", "passes", [[
--: function Convert(A, B) return Function({ A }, { B }) end
local function same(x) return x end --: is(same, Convert(T, T))
local function use(c) --: is(c, Convert(Number, Number))
	return c(1) + 1
end
return use(same)]] },
{ "92 named functions, 40", "refused", [[
--: function Convert(A, B) return Function({ A }, { B }) end
local function same(x) return x end --: is(same, Convert(T, T))
local function use(c) --: is(c, Convert(Number, String))
	return c(1):upper()
end
return use(same)]] },
{ "92 named functions, 41", "refused", [[
--: function Convert(A, B) return Function({ A }, { B }) end
local function same(x) return x end --: is(same, Convert(T, U))
return same]] },
{ "92 named functions, 42", "refused", { main = [[
local m = require("m")
--: Blur = Function({ Number }, { Number })
local function b(n) return n end --: is(b, Blur)
return m.use(b)]], m = [[
--: Blur = Function({ Number }, { Number })
local m = {}
function m.use(f) --: is(f, Blur)
	return f(1)
end
return m]] } },
{ "92 named functions, 43", "passes", { main = [[
local m = require("m")
local function b(n) return n end --: is(b, m.Blur)
return m.use(b) + m.use(function(n) return n + 1 end)]], m = [[
--: Blur = Function({ Number }, { Number })
local m = {}
function m.use(f) --: is(f, Blur)
	return f(1)
end
return m]] } },
{ "92 named functions, 44", "passes", [[
--: Walk = Function({ Number }, { Optional(Walk) })
local function walk(n) if n > 2 then return nil end return walk end --: is(walk, Walk)
local at = walk(1)
if at then at(3) end]] },
{ "92 named functions, 45", "passes", [[
--: A = Function({ Number }, { Optional(A) })
--: B = Function({ Number }, { Optional(B) })
--: extends(A, B)
local function a(n) if n > 2 then return nil end return a end --: is(a, A)
local function run(b) --: is(b, B)
	return b(1)
end
return run(a)]] },
{ "92 named functions, 46", "refused", [[
--: A = Function({ Number }, { Optional(A) })
--: B = Function({ Number }, { Optional(B) })
local function a(n) if n > 2 then return nil end return a end --: is(a, A)
local function run(b) --: is(b, B)
	return b(1)
end
return run(a)]] },
{ "92 named functions, 47", "refused", [[
--: A = Function({ Number }, { Number })
--: B = Function({ Number }, { Number })
local kept = { f = nil } --: is(kept, { f = Optional(A) })
local function put(f) kept.f = f end
put(function(n) return n end)
local function b(n) return n end --: is(b, B)
put(b)]] },
{ "93 why one isn't the other, 1", "refused", [[
--: Image = { n = Number }
--: Blurrer = { blur = Function({ Image }, { Image }), size = Number }
--: Sharpener = { sharpen = Function({ Image }, { Image }), size = Number }
--: Other = { blur = Function({ Image }, { Image }), size = Number, more = String }
--: Wide = { blur = Function({ Image }, { Image }), size = String }
--: Far = { blur = Function({ String }, { Image }), size = Number }
--: Empty = {}
--: Many = { a = Number, b = Number, c = Number, d = Number, e = Number }
--: Blur = Function({ Image, Number }, { Image })
--: Sharpen = Function({ Image, Number }, { Image })
--: Write = Function({ Image, String }, {})
--: Ask = Function({ Image, Number }, { String })
--: Three = Function({ Image, Number, String }, { Image })
--: function Box(T) return { value = T } end
--: function Signal(T) return { get = Function({}, { T }) } end
--: function Listener(T) return Function({ T }, {}) end
local function soften(image, blurrer)
	--: is(image, Image); is(blurrer, Blurrer)
	--: returns(Image)
	return blurrer.blur(image)
end
local function perhaps(blurrer)
	--: is(blurrer, Optional(Blurrer))
	--: returns(Boolean)
	return blurrer ~= nil
end
local function many(x)
	--: is(x, Many)
	--: returns(Many)
	return x
end
local function use(image, blur)
	--: is(image, Image); is(blur, Blur)
	--: returns(Image)
	return blur(image, 1)
end
local function box(b)
	--: is(b, Box(Number))
	--: returns(Number)
	return b.value
end
local function listen(l)
	--: is(l, Listener(Number))
	--: returns()
	l(1)
end
local function all(list)
	--: is(list, List(Blurrer))
	--: returns(Number)
	return #list
end
local function test(i, sharpener, other, wide, far, empty, sharpen, write, ask, three, boxes, signal, words, list, maybe)
	--: is(i, Image); is(sharpener, Sharpener); is(other, Other); is(wide, Wide); is(far, Far); is(empty, Empty)
	--: is(sharpen, Sharpen); is(write, Write); is(ask, Ask); is(three, Three); is(boxes, List(Box(String))); is(signal, Signal(Number))
	--: is(words, Listener(String)); is(list, List(Other)); is(maybe, Optional(Blurrer))
	soften(i, sharpener)
	soften(i, other)
	soften(i, wide)
	soften(i, far)
	soften(i, empty)
	soften(i, 5)
	soften(i, "a text")
	soften(i, maybe)
	soften(i, nil)
	soften(i)
	soften(i, function(x) return x end)
	soften(i, { blur = function(x) return x end, size = "a" })
	soften(i, { size = 1 })
	perhaps(other)
	perhaps(sharpener)
	many(empty)
	use(i, sharpen)
	use(i, write)
	use(i, ask)
	use(i, three)
	use(i, 5)
	use(i, function(x, n) return n end)
	use(i, function(x, n) return x.m end)
	for _, one in ipairs(boxes) do
		box(one)
	end
	box(signal)
	listen(words)
	all(list)
	all({ other })
	local kept = nil --: is(kept, Optional(Blurrer))
	kept = other
	return 1 + sharpener, -"a", #5, ("x"):rep("y"), kept
end
local function made()
	--: returns(String)
	return 5
end
local function plain(image, by) return image end
local function said(image, by)
	--: is(image, Image); is(by, Number)
	--: returns(Image)
	return image
end
local function badly(image, by)
	--: is(image, Image); is(by, Number)
	--: returns(Number)
	return by
end
local i = { n = 1 } --: is(i, Image)
use(i, plain)
use(i, said)
use(i, badly)
use(i, print)
local loose = { blur = said, size = 1 }
soften(i, loose)
local o = { n = "a" } --: is(o, Image)
o.n = "b"
local t = i --: is(t, Blurrer)
return test, made, t
]] },
{ "93 why one isn't the other, 2", "refused", [[
--: Image = { n = Number }
--: Blur = Function({ Image }, { Image })
--: Named = { name = String, blur = Blur, tags = List(String) }
--: Mark = { kind = "mark", x = Number }
--: Line = { kind = "line", x = Number }
--: Shape = OneOf(Mark, Line)
local function use(f) --: is(f, Blur)
	return f
end
local C = {}
C.__index = C
function C.new() return setmetatable({ go = function(i) return i end }, C) end
function C:run() use(self.go) end
local function named(n) --: is(n, Named)
	return n.name
end
local function shape(s) --: is(s, Shape)
	return s.x
end
local function pick(n) --: is(n, OneOf("a", "b"))
	return n
end
local function inline(p) --: is(p, { x = Number, y = Number })
	return p.x
end
local function rest(list, a, b) --: is(list, List(Number)); is(a, Boolean); is(b, Map(String, Number))
	return #list
end
local m, i = { kind = "mark", x = 1 }, { n = 1 } --: is(m, Mark); is(i, Image)
local l = { ["a b"] = 1 } --: is(l, Map(String, Number))
named({ name = 5, blur = use, tags = { 1 } })
shape(m)
shape(i)
shape(3)
pick("c")
pick(m)
inline(m)
inline(i)
rest({ "a" }, "x", { 1 })
rest(l, true, l)
rest({ 1 }, not m, { a = "x" })
local s = i --: is(s, String)
local o = nil --: is(o, Optional(Number))
o = "x"
if o then named(o) end
for k, v in pairs(l) do rest(k, v, l) end
local fs = { use } --: is(fs, List(Blur))
use(string.rep)
m.x = i
return { s, fs, i < m, i .. "x", C, m + 1, l[i] }
]] },
{ "93 why one isn't the other, 3", "refused", [[
--: Tagged = { kind = "a", n = Number }
--: Other = { kind = "b", n = Number }
--: Plain = { kind = String, n = Number }
--: Talks = { say = Method({ String }, { String }), n = Number }
--: Shouts = { say = Method({ Number }, { String }), n = Number }
--: Bare = { say = Function({ String }, { String }), n = Number }
--: Two = Function({ Number }, { Number, Number })
--: One = Function({ Number }, { Number })
--: None = Function({ Number }, {})
--: Many = Function({ Rest(Number) }, { Number })
--: Words = Function({ Rest(String) }, { Number })
--: Taker = Function({ One }, { Number })
--: Any = Function({ Function({ Number }, { Number }) }, { Number })
local function tagged(x)
	--: is(x, Tagged)
	--: returns()
end --: is(x, Tagged)
local function plain(x)
	--: is(x, Plain)
	--: returns()
end
local function talks(x)
	--: is(x, Talks)
	--: returns()
end
local function two(x)
	--: is(x, Two)
	--: returns()
end
local function one(x)
	--: is(x, One)
	--: returns()
end
local function none(x)
	--: is(x, None)
	--: returns()
end
local function many(x)
	--: is(x, Many)
	--: returns()
end
local function any(x)
	--: is(x, Any)
	--: returns()
end
local function taker(x)
	--: is(x, Taker)
	--: returns()
end
local C = {}
C.__index = C
function C.new() return setmetatable({ n = 1 }, C) end
function C:say(t) --: is(t, String)
	return t .. self.n
end
local function all(a, b, c, d, e, f, g, h, i, j, k, l)
	--: is(a, Tagged); is(b, Other); is(c, Plain); is(d, Talks); is(e, Shouts); is(f, Bare)
	--: is(g, Two); is(h, One); is(i, None); is(j, Many); is(k, Words); is(l, Any)
	tagged(b) tagged(c) plain(a)
	talks(e) talks(f) talks(a) talks(C.new()) tagged(C.new())
	two(h) one(g) none(g) none(h) one(i)
	many(h) many(k) one(j)
	taker(l) any(h) taker(a) tagged(h)
end
local function late(l) --: is(l, Taker)
	any(l)
end
return all, late]] },
{ "93 why one isn't the other, 4", "refused", [[
--: Animal = { name = String }
--: Dog = { name = String, age = Number }
--: extends(Dog, Animal)
--: Cage = { inside = Animal, ask = Function({ Dog }, { Animal }) }
--: Kennel = { inside = Dog, ask = Function({ Animal }, { Dog }) }
--: Cat = { inside = Animal, ask = Function({ Animal }, { Dog }) }
local function open(c) --: is(c, Cage)
	return c.inside
end
local function all(a, b) --: is(a, Kennel); is(b, Cat)
	open(a)
	open(b)
end
return all]] },
{ "93 a list in a field, 1", "refused", [[
--: Named = { tags = List(String), by = Map(String, Number) }
local function named(n) --: is(n, Named)
	return n
end
named({ tags = { 1 }, by = {} })
named({ tags = {}, by = { a = "x" } })
named({ tags = 5, by = {} })
named({ tags = nil, by = {} })]] },
{ "93 a function as a case, 1", "passes", [[
--: Blur = Function({ Number }, { Number })
--: Mix = OneOf(Number, Blur)
local function go(m) --: is(m, Mix)
	if type(m) == "number" then return m end
	return m(1)
end
local kept = { m = 1 } --: is(kept, { m = Mix })
kept.m = function(n) return n + 1 end
return go(function(n) return n + 1 end) + go(2) + go(kept.m)]] },
{ "93 a function as a case, of another type, 1", "refused", [[
--: Blur = Function({ Number }, { Number })
--: Sharpen = Function({ Number }, { Number })
--: Mix = OneOf(Number, Blur)
local function go(m) --: is(m, Mix)
	return m
end
local function sharp(n) return n end --: is(sharp, Sharpen)
local function plain(n) return n end
go(sharp)
go(plain)
local function both(f)
	local function s(x)
		--: is(x, Sharpen)
		--: returns(Sharpen)
		return x
	end
	s(f)
	go(f)
end
both(function(n) return n end)]] },
{ "93 is without a function, 1", "refused", [[
--: Blur = Function({ T }, { T })
local x = 1
--: is(x, Function({ T }, { T }))
--: is(y, Function({ T }, { T }))
return x]] },
{ "93 extends with something else, 1", "refused", [[
--: Blur = Function({ Number }, { Number })
local t = {}
--: extends(Blur, t)
--: extends(t, Blur)
--: extends(Blur, Number)
--: extends(Number, Blur)
--: extends(Function({}, {}), Blur)
--: extends(Blur, Function({ Number }, { Number }))
return t]] },
{ "93 extends after a child, 1", "passes", [[
--: Animal = { name = String }
--: Dog = { name = String, age = Number }
--: extends(Dog, Animal)
--: Feed = Function({ Animal }, { Dog })
--: Walk = Function({ Dog }, { Animal })
--: Run = Function({ Dog }, { Animal })
--: extends(Feed, Walk); extends(Walk, Run)
local function go(f) --: is(f, Run)
	return f({ name = "a", age = 1 }).name
end
local rex = { name = "Rex", age = 3 } --: is(rex, Dog)
local function feed(a) local _ = a.name:upper() return rex end --: is(feed, Feed)
return go(feed):upper()]] },
{ "94 another name for a type with parameters, 1", "passes", [[
--: function Listener(T) return Function({ T }, {}) end
--: function Hearer(T) return Listener(T) end
--: Volume = Hearer(Number)
local function tell(l) --: is(l, Listener(Number))
	l(1)
end
local function hear(n) local _ = n + 1 end --: is(hear, Hearer(Number))
local function loud(n) local _ = n + 1 end --: is(loud, Volume)
tell(hear)
tell(loud)]] },
{ "94 another name for a type with parameters, 2", "refused", [[
--: function Listener(T) return Function({ T }, {}) end
--: function Hearer(T) return Listener(T) end
--: Volume = Hearer(Number)
local function tell(l) --: is(l, Listener(String))
	l("a")
end
local function hear(n) local _ = n + 1 end --: is(hear, Hearer(Number))
local function loud(n) local _ = n + 1 end --: is(loud, Volume)
tell(hear)
tell(loud)]] },
{ "93 what a function that is handed on gives", "refused", [[
--: Handler = Function({}, {})
--: Sockets = { wake = Function({ Handler, Optional(Number) }, {}) }
local function run(sockets) --: is(sockets, Sockets)
	local function some()
		return sockets.wake(some, 0)
	end
	some()
	local function other()
		return sockets.wake(other, "a")
	end
	other()
end
return run]] },
{ "93 a parent of a parent, and a field that takes less", "refused", [[
--: Cage = { ask = Function({ String }, { Number }) }
--: Kennel = { ask = Function({ Optional(String) }, { Number }) }
--: Hut = { ask = Function({ String, Number, String }, { Number }) }
--: Bin = { ask = Method({ String }, { Number }) }
--: Box = { ask = Method({ Number, String }, { Number }) }
local function open(c) --: is(c, Cage)
	return c
end
local function close(b) --: is(b, Bin)
	return b
end
local function all(a, b, c, d) --: is(a, Kennel); is(b, Hut); is(c, Bin); is(d, Box)
	open(a) open(b) open(c)
	close(a) close(d)
end
return all]] },
{ "93 a function as a case, of a method that isn't known yet", "passes", [[
--: Blur = Function({ Number }, { Number })
--: Mix = OneOf(Number, Blur)
local C = {}
C.__index = C
function C.new(d) return setmetatable({ d = d }, C) end
function C:run()
	self.d:go(function(n) return n + 1 end)
	self.d:maybe(function(n) return n + 1 end)
end
local D = {}
D.__index = D
function D.new() return setmetatable({}, D) end
function D:go(m) --: is(m, Mix)
	if type(m) == "number" then return m end
	return m(1)
end
function D:maybe(m) --: is(m, Optional(Blur))
	if m then return m(1) end
	return 0
end
C.new(D.new()):run()]] },
{ "93 a function that is used as two types, of methods that aren't known yet", "refused", [[
--: Blur = Function({ Number }, { Number })
--: Sharpen = Function({ Number }, { Number })
local C = {}
C.__index = C
function C.new(d) return setmetatable({ d = d }, C) end
function C:run()
	local function both(f)
		self.d:go(f)
		self.d:maybe(f)
	end
	both(function(n) return n + 1 end)
end
local D = {}
D.__index = D
function D.new() return setmetatable({}, D) end
function D:go(m) --: is(m, OneOf(Number, Blur))
	return m
end
function D:maybe(m) --: is(m, OneOf(Number, Sharpen))
	return m
end
C.new(D.new()):run()]] },
{ "94 a parameter set to nil by the value for its field", "refused", [[
--: Box = { f = Number, t = Map(Number, Number), next = Optional(Box) }
local function run(x) --: is(x, Optional(Box))
	local function g() x = nil return 2 end
	x?.f = g()
end
run({ f = 1, t = {} })]] },
{ "94 the same in the key", "refused", [[
--: Box = { f = Number, t = Map(Number, Number), next = Optional(Box) }
local function run(t) --: is(t, Optional(Map(Number, Number)))
	local function g() t = nil return 2 end
	t?.[g()] = 1
end
run({})]] },
{ "94 the same in a key that is read", "refused", [[
--: Box = { f = Number, t = Map(Number, Number), next = Optional(Box) }
local function run(t) --: is(t, Optional(Map(Number, Number)))
	local function g() t = nil return 2 end
	return t?.[g()]
end
run({})]] },
{ "94 the same with +=", "refused", [[
--: Box = { f = Number, t = Map(Number, Number), next = Optional(Box) }
local function run(x) --: is(x, Optional(Box))
	local function g() x = nil return 2 end
	x?.f += g()
end
run({ f = 1, t = {} })]] },
{ "94 the same with a loop variable", "refused", [[
--: Box = { f = Number, t = Map(Number, Number), next = Optional(Box) }
local function run(l) --: is(l, List(Box))
	for _, x in ipairs(l) do
		local function g() x = nil return 2 end
		if x then x.f = g() end
	end
end
run({ { f = 1, t = {} } })]] },
{ "94 the same through sort with a function from a parameter", "refused", [[
--: Box = { f = Number, t = Map(Number, Number), next = Optional(Box) }
local function run(x, l) --: is(x, Optional(Box)); is(l, List(Number))
	local cmp = function(a, b) x = nil return a < b end
	local function pair() return l, cmp end
	local function one() return 1 end
	x?.f = one(table.sort(l, cmp))
end
run({ f = 1, t = {} }, { 2, 1 })]] },
{ "94 the same through create_step_function", "refused", [[
--: Box = { f = Number, t = Map(Number, Number), next = Optional(Box) }
local function run(x) --: is(x, Optional(Box))
	local go = create_step_function(function(pause) pause() x = nil end)
	go()
	x?.f = go() and 1 or 2
end
run({ f = 1, t = {} })]] },
{ "94 a local used by an earlier target, copied after a call", "refused", [[
--: Box = { f = Number, t = Map(Number, Number), next = Optional(Box) }
local function run(x, o) --: is(x, Optional(Box)); is(o, Box)
	local function g() x = nil return 2 end
	if x then x.f, o.t[g()], x = 1, 1, o end
end
run({ f = 1, t = {} }, { f = 1, t = {} })]] },
{ "94 a local used by an earlier target, copied before a call", "passes", [[
--: Box = { f = Number, t = Map(Number, Number), next = Optional(Box) }
local function run(x, o) --: is(x, Optional(Box)); is(o, Box)
	local function g() x = nil return 2 end
	if x then x.f, x = g(), o end
end
run({ f = 1, t = {} }, { f = 1, t = {} })]] },
{ "94 a call with arguments that set to nil what is called", "passes", [[
--: Box = { f = Number, t = Map(Number, Number), next = Optional(Box) }
local function run(f) --: is(f, Optional(Function({ Number }, { Number })))
	local function g() f = nil return 2 end
	f?.(g())
end
run(function(n) return n end)]] },
{ "94 an operand of .. and the start of a loop, set to nil after", "passes", [[
--: Box = { f = Number, t = Map(Number, Number), next = Optional(Box) }
local function run(n) --: is(n, Optional(Number))
	local function g() n = nil return 2 end
	if n then local _ = n .. g() end
	if n then for _ = n, g() do end end
end
run(1)]] },
{ "94 a field of a field, set to nil by the value", "passes", [[
--: Box = { f = Number, t = Map(Number, Number), next = Optional(Box) }
local function run(o) --: is(o, Box)
	local function g() o.next = nil return 2 end
	o.next?.f = g()
end
run({ f = 1, t = {}, next = { f = 1, t = {} } })]] },
{ "94 a value for a field from the library", "passes", [[
--: Box = { f = Number, t = Map(Number, Number), next = Optional(Box) }
local function run(x) --: is(x, Optional(Box))
	local function g() x = nil return 2 end
	if x and x.f > 9 then g() end
	x?.f = math.floor(1.5)
end
run({ f = 1, t = {} })]] },
{ "94 a parameter that nothing assigns, with a call for its field", "passes", [[
--: Box = { f = Number, g = Function({}, { Number }) }
local function one() return 1 end
local function run(x) --: is(x, Optional(Box))
	x?.f = one()
end
run({ f = 1, g = one })]] },
{ "94 a function that sets a parameter to nil, only made for its field", "passes", [[
--: Box = { f = Number, g = Function({}, { Number }) }
local function one() return 1 end
local function run(x) --: is(x, Optional(Box))
	local function g() x = nil return 2 end
	x?.g = function() return g() end
end
run({ f = 1, g = one })]] },
{ "94 a parameter tested again after the call", "passes", [[
--: Box = { f = Number }
local function run(x, other) --: is(x, Optional(Box)); is(other, Box)
	local function g() x = other return 2 end
	x?.f = g() + assert(x).f
end
run({ f = 1 }, { f = 2 })]] },
{ "94 a parameter set to nil by the value for its field, with its type after the function", "refused", [[
--: Box = { f = Number }
local function run(x)
	--: is(x, Optional(Box))
	--: returns()
	local function g() x = nil; return 2 end
	x?.f = g()
end
run({ f = 1 })]] },
{ "94 a field and a key set in what can be nil, with the types after the function", "refused", [[
--: Box = { f = Number }
local function run(x, t, k)
	--: is(x, Optional(Box)); is(t, Optional(Map(String, Number))); is(k, String)
	--: returns()
	x.f = 1
	t[k] = 2
end
run(nil, nil, "a")]] },
{ "95 a function type extends another, both with a type that isn't declared", "refused", [[
--: Blur = Function({ Image, Number }, { Image })
--: Sharpen = Function({ Image, Number }, f)
local function use(f) --: is(f, Blur)
	return f({ n = 1 }, 2).n + 1
end
--: Short = Function({ Image }, { Image })
--: extends(Short, Blur)
local function same(i) return i end --: is(same, Short)
return use(same)]] },
{ "95 a type that isn't declared fits everything", "refused", [[
--: Blur = Function({ Image }, { Image })
--: Short = Function({ Image }, { String })
--: extends(Short, Blur)
local function use(f) --: is(f, Blur)
	return f({ n = 1 }).n
end
local function s(i) return "a" end --: is(s, Short)
return use(s)]] },
{ "95 a function type extends another, both with a table of the file", "passes", [[
local M = { n = 1 }
--: Blur = Function({ M }, { M })
--: Short = Function({ M }, { M })
--: extends(Short, Blur)
return M]] },
{ "95 the same where the table doesn't fit", "refused", [[
local M = { n = 1 }
--: Blur = Function({ M }, { Number })
--: Short = Function({ { n = String } }, { Number })
--: extends(Short, Blur)
return M]] },
{ "95 the same where the table gets another field later", "refused", [[
local M = { n = 1 }
--: Blur = Function({ Number }, { { n = Number, k = Number } })
--: Short = Function({ Number }, { M })
--: extends(Short, Blur)
M.k = "a"
return M]] },
{ "95 a type with parameters extends one, both with a type that isn't declared", "refused", [[
--: function F(T) return Function({ T, Image }, { T }) end
--: function G(T) return Function({ T, Image }, { String }) end
--: extends(G(T), F(T))
--: extends(G(T), F(String))
return 1]] },
{ "96 a record that takes a T twice, from a method", "passes", [[
--: Animal = { name = String }
--: Dog = { name = String, age = Number }
--: extends(Dog, Animal)
--: function Sinks(T) return { get = Method({}, { { put = Method({ T }, {}), take = Method({ T }, {}) } }) } end
local function same(x)
	--: is(x, Sinks(Animal))
	--: returns(Sinks(Dog))
	return x
end
return same]] },
{ "96 a record that takes a T twice, assigned", "passes", [[
--: Animal = { name = String }
--: Dog = { name = String, age = Number }
--: extends(Dog, Animal)
--: function Sinks(T) return { r = { put = Method({ T }, {}), take = Method({ T }, {}) } } end
local function f(a, b) --: is(a, Sinks(Animal)); is(b, Sinks(Dog))
--: returns()
	b.r = a.r
end
return f]] },
{ "96 a record whose records take the same T", "passes", [[
--: Animal = { name = String }
--: Dog = { name = String, age = Number }
--: extends(Dog, Animal)
--: function Sinks(T) return { r = { a = Method({}, { { put = Method({ T }, {}) } }), b = Method({}, { { put = Method({ T }, {}) } }) } } end
local function f(a, b) --: is(a, Sinks(Animal)); is(b, Sinks(Dog))
--: returns()
	b.r = a.r
end
return f]] },
{ "96 a table of a function in types that are still being read", "passes", [[
local function make()
	local M = { n = 1 }
	--: function Fx(T) return { r = { f = Gx(M) }, v = T } end
	--: function Gx(T) return { r = Optional(Fx(T)), v = T } end
	local function mine(x)
		--: is(x, M)
		--: returns()
	end
	return M, mine
end
local m, mine = make()
local p, pox = make()
mine(p)
pox(m)
return m]] },
{ "96 a table of a function in a type", "refused", [[
local function make()
	local M = {}
	--: Box = { m = M }
	local function box() --: returns(Box)
		local b = { m = M } --: is(b, Box)
		return b
	end
	return M, box
end
local m, box = make()
m.n = 1
local p, pox = make()
p.n = "a"
return box().m.n + 1]] },
{ "96 cases that are compared only when both are read, with a parameter", "passes", [[
--: function Aa(T) return { first = OneOf(Aa(T), { kind = "q" }), second = Bb(T), kind = "a" } end
--: function Bb(T) return { kind = "b", v = T } end
return 1]] },
{ "96 cases that are compared only when both are read", "passes", [[
--: Cc = { b = OneOf(Cc, { kind = "q" }), a = Bb, kind = "c" }
--: Bb = { v = Number }
return 1]] },
{ "96 a T and another case that it could be", "refused", [[
--: function May(T) return Optional(T) end
--: function Both(T) return OneOf(T, Number) end
local function f(x)
	--: is(x, May(Top))
	--: returns()
end
f("a", {})
local function g(x)
	--: is(x, May(Undeclared))
	--: returns()
end
g({})]] },
{ "96 a type that is only its parameter keeps its name", "refused", [[
--: function Id(T) return T end
local function f(x)
	--: is(x, Id(Optional(Number)))
	--: returns()
end
f("a")
local function g(x)
	--: is(x, Id(OneOf(Number, String)))
	--: returns()
end
g({})]] },
{ "96 a list in a list by a type with a parameter", "refused", [[
--: function L1(T) return List(T) end
local function f(x)
	--: is(x, L1(L1(Number)))
	--: returns()
end
f({ { "a" } })
f({ 1 })
local function g(x) --: is(x, L1(L1(Number)))
	x[1] = 2
	x[1] = { "a" }
end
return g]] },
{ "96 a type that uses one which is refused", "refused", [[
--: function Ff(T) return Optional({ next = Ff(List(T)), a = Aa }) end
--: Aa = { f = Ff(Number), g = Number }
local function f(a) --: is(a, Aa)
	a.f = nil
	return a.f + 1
end
return f]] },
{ "96 a type that reads one which is refused", "refused", [[
--: function F(T) return Optional({ next = F(List(T)), a = A }) end
--: A = { f = F(Number) }
local function f(a) --: is(a, A)
	return a.f + 1
end
return f]] },
{ "96 a T that was tested for nil goes around in a loop", "passes", [[
local function f(x) --: is(x, Optional(T))
--: returns(T)
	local y = x
	while y do
		local z = y
		y = z
		if y then return y end
	end
	error("none")
end
return f(1)]] },
{ "96 two of them that change places", "passes", [[
local function f(x, y) --: is(x, Optional(T)); is(y, Optional(T))
--: returns(T)
	while y ~= nil or x ~= nil do
		if y then x = y end
		if x then y = x end
		if y then x = y end
		if x then return x end
	end
	error("none")
end
return f(1, 2)]] },
{ "96 a T that was tested for nil is still that T", "refused", [[
local function must(a) --: is(a, Optional(T))
	if a ~= nil then return a end
	error("none")
end
return must("a") + 1]] },
{ "96 nothing is left of a T that was tested for nil and is nil", "passes", [[
local function f(x) --: is(x, Optional(T))
	if x ~= nil then
		if x == nil then return x + 1 end
		return 1
	end
	return 2
end
return f(1)]] },
{ "96 a T that was tested for nil can be used in no other way when it's true", "refused", [[
local function f(x) --: is(x, Optional(T))
	if x ~= nil then
		if x then return x + 1 end
	end
	return 1
end
return f(1)]] },
{ "96 a T that is nil can be used in no other way", "refused", [[
local function f(x) --: is(x, T)
	if x == nil then return x + 1 end
	return 1
end
return f(1)]] },
{ "96 a letter in code is no type", "refused", [[
local function f(T) return T end
--: is_function(f, { T }, { T })
return f(T)]] },
{ "96 letters for a key that isn't known", "refused", [[
local t, k = {}, tostring(1)
--: is_function(t[k], { T }, { T })
--: is(t[k], T)
return t]] },
{ "96 letters for a function that is assigned over another value", "refused", [[
local M = { f = 1, g = nil }
M.f = function(x)
	--: is(x, T)
	--: returns(T)
	return x
end
M.h = function(x) return x end
M.h = function(x)
	--: is(x, T)
	--: returns(T)
	return x
end
return M]] },
{ "96 a function type extends one with any number of results", "passes", [[
local M = { n = 1 }
--: A = Function({ M }, { Number, Number })
--: B = Function({ M }, { Number, Rest(Number) })
--: extends(A, B)
return M]] },
{ "96 a function returns more than its place needs", "refused", [[
--: One = Function({ String }, {})
local function run(f)
	--: is(f, One)
	--: returns()
end
local function a(x) return 1 end
run(a)]] },
{ "96 a function returns less than its place needs", "refused", [[
--: One = Function({ String }, { Number, Number })
local function run(f)
	--: is(f, One)
	--: returns()
end
local function a(x) return 1 end
run(a)]] },
{ "96 why a field doesn't fit", "refused", [[
--: Blur = Function({ String }, {})
--: A = { f = Function({ String }, {}) }
--: B = { f = Blur }
--: C = { f = Number }
--: D = { f = Function({}, { Rest(String) }) }
--: E = { f = Function({}, { Rest(Number) }) }
local function b(x)
	--: is(x, B)
	--: returns()
end
local function c(x)
	--: is(x, C)
	--: returns()
end
local function a(x)
	--: is(x, A)
	--: returns()
end
local function e(x)
	--: is(x, E)
	--: returns()
end
local function go(ga, gb, gc, gd, ge) --: is(ga, A); is(gb, B); is(gc, C); is(gd, D); is(ge, E)
--: returns()
	b(ga) c(ga) a(gc) e(gd) a(gb) b(gc)
end
return go]] },
{ "96 why a field with a text doesn't fit", "refused", [[
--: A = { kind = "a", n = Number }
--: B = { kind = "a", n = Number }
--: C = { kind = String, n = Number }
--: D = { kind = Number, n = Number }
--: E = { kind = "e", n = Number }
local function b(x)
	--: is(x, B)
	--: returns()
end
local function c(x)
	--: is(x, C)
	--: returns()
end
local function d(x)
	--: is(x, D)
	--: returns()
end
local function go(ga, gc, ge) --: is(ga, A); is(gc, C); is(ge, E)
--: returns()
	b(ga) c(ga) d(ga) b(gc) b(ge)
end
return go]] },
{ "96 two files that together make a circle", "refused", { main = [[
local a = require("a")
local b = require("b")
local m = require("m")
local function c(x)
	--: is(x, m.Cc)
	--: returns()
end
local function go(x) --: is(x, m.Aa)
	c(x)
end
return go]], a = [[
local m = require("m")
--: extends(m.Aa, m.Bb)
return 1]], b = [[
local m = require("m")
--: extends(m.Bb, m.Aa)
return 1]], m = [[
local M = {}
--: Aa = { n = Number }
--: Bb = { n = Number }
--: Cc = { n = Number }
--: function Fa(T) return { n = T } end
--: function Fb(T) return { n = T } end
--: function Fc(T) return { n = T } end
return M]] } },
{ "96 two files that together make a circle, with a parameter", "refused", { main = [[
local a = require("a")
local b = require("b")
local m = require("m")
local function c(x)
	--: is(x, m.Fc(Number))
	--: returns()
end
local function go(x) --: is(x, m.Fa(Number))
	c(x)
end
return go]], a = [[
local m = require("m")
--: extends(m.Fa(T), m.Fb(T))
return 1]], b = [[
local m = require("m")
--: extends(m.Fb(T), m.Fa(T))
return 1]], m = [[
local M = {}
--: Aa = { n = Number }
--: Bb = { n = Number }
--: Cc = { n = Number }
--: function Fa(T) return { n = T } end
--: function Fb(T) return { n = T } end
--: function Fc(T) return { n = T } end
return M]] } },
{ "96 what another file declares doesn't hold in one that doesn't require it", "refused", { main = [[
local a, c = require("a"), require("c")
return 1]], a = [[
local m = require("m")
--: extends(m.A, m.B)
return 1]], c = [[
local m = require("m")
local function b(x)
	--: is(x, m.B)
	--: returns()
end
local function go(x) --: is(x, m.A)
	b(x)
end
return go]], m = [[
local M = {}
--: A = { n = Number }
--: B = { n = Number }
return M]] } },
{ "96 a class whose method returns something else", "refused", [[
--: Two = { go = Method({}, { Number }), stop = Method({}, {}) }
local C = {} C.__index = C
function C.new() return setmetatable({}, C) end
function C:go() return "a" end
function C:stop() end
local function use(t)
	--: is(t, Two)
	--: returns()
end
use(C.new())]] },
{ "96 a table that was captured before it got its type", "refused", [[
--: function Cell(T) return { value = T } end
local function cell(v) --: is(v, T)
	local c = { value = v }
	local function get() return c end
	--: is(c, Cell(T))
	return get
end
local function use(c)
	--: is(c, Cell(Number))
	--: returns()
end
use(cell(1)())
use(cell("a")())]] },
{ "96 a table that was captured before it got its type isn't also a list", "refused", [[
--: Song = { name = String }
local function song()
	local c = { name = "a" }
	local function get() return c end
	--: is(c, Song)
	return get
end
local function take(x)
	--: is(x, OneOf(Number, List(Number)))
	--: returns()
end
local function take2(x)
	--: is(x, OneOf(Number, Map(String, String)))
	--: returns()
end
take(song()()) take2(song()())]] },
{ "96 a function without a name for its type is copied after it was compared", "refused", [[
local function id(x)
	--: is(x, T)
	--: returns(T)
	return x
end
local function first(f)
	--: is(f, Function({ Number }, { OneOf(Number, String) }))
	--: returns()
end
local function second(f)
	--: is(f, Function({ String }, { OneOf(Number, String) }))
	--: returns()
end
local function get()
	local g = id
	first(g)
	return g
end
local a = get()
second(a)
local b = get()
second(b)
return b(1) + 1]] },
{ "96 two types with the same parameter and other cases", "refused", [[
--: function May(T) return OneOf({ kind = "a", v = T }, { kind = "c" }) end
--: function Other(T) return OneOf({ kind = "a", v = T }, { kind = "b" }) end
local function other(x)
	--: is(x, Other(Number))
	--: returns()
end
local function go(m) --: is(m, May(Number))
	other(m)
end
return go]] },
{ "96 only the second parameter doesn't fit", "refused", [[
--: function Two(T, U) return { a = T, get = Method({}, { U }) } end
local function f(x)
	--: is(x, Two(Number, Number))
	--: returns()
end
local function g(x) --: is(x, Two(Number, String))
	f(x)
end
return g]] },
{ "96 a part that didn't fit doesn't fit by itself either", "refused", [[
--: function Cell(T) return { v = T } end
--: function Outer(T) return { o = T } end
local function f(x)
	--: is(x, Outer(Cell(String)))
	--: returns()
end
local function g(x)
	--: is(x, Cell(String))
	--: returns()
end
local function go(a, b) --: is(a, Outer(Cell(Number))); is(b, Cell(Number))
--: returns()
	f(a)
	g(b)
end
return go]] },
{ "96 a type with a parameter arrives in a list of another file", "refused", { main = [[
local m = require("m")
local function cell(v) --: is(v, T)
	local c = { v = v } --: is(c, m.Cell(T))
	return c
end
m.all[2] = cell("a")
return m.sum() + 1]], m = [[
local M = { all = {} }
--: function Cell(T) return { v = T } end
local function cell(v) --: is(v, T)
	local c = { v = v } --: is(c, Cell(T))
	return c
end
M.all[1] = cell(1)
function M.sum()
	local first = M.all[1]
	return first and first.v or 0
end
return M]] } },
{ "96 a wrong result after another mistake", "refused", [[
local function f(x) --: is(x, Number)
--: returns(String)
	local y = x .. {}
	return x
end
return f]] },
{ "96 a T would get into a table of the file by an extends", "refused", [[
local M = {}
--: function F1(T) return Function({ T }, { List(T) }) end
--: function G1(T) return Function({ T }, { M }) end
--: extends(G1(T), F1(T))
return M]] },
{ "96 a class extends a type for any T", "refused", [[
--: function Sink(T) return { put = Method({ T }, {}) } end
local C = {} C.__index = C
function C.new() return setmetatable({}, C) end
function C:put(x) end
--: extends(C, Sink(T))
local function use(s)
	--: is(s, Sink(Number))
	--: returns()
end
use(C.new())]] },
{ "96 a type for a function that comes later", "refused", [[
--: Blur = Function({ Number }, { Number })
local f --: is(f, Blur)
f = function(x) return x end
local function take(b)
	--: is(b, Blur)
	--: returns()
end
take(f)
local g
local function call() return g(1) end
g = function(x) return x end --: is(g, Blur)
take(g)
return call]] },
{ "96 a type that isn't declared for one of two fields", "refused", [[
local M = {}
function M.f(x)
	--: is(x, T)
	--: returns(T)
	return x
end
M.g = function(x)
	--: is(x, Tt)
	--: returns(T)
	return x
end
return M]] },
{ "96 a record where a list or a map is needed", "refused", [[
--: Dog = { name = String }
local function f(l)
	--: is(l, List(Number))
	--: returns()
end
local function g(l)
	--: is(l, Map(String, Number))
	--: returns()
end
local function go(d) --: is(d, Dog)
	f(d) g(d)
	local l = d --: is(l, List(Number))
	return d[1], d[tostring(1)]
end
return go]] },
{ "96 a parameter whose type isn't one, with calls", "refused", [[
local function a(x)
	--: is(x, (Number))
	--: returns()
	for _ in ipairs(x) do end
	ipairs(x.f)
end
a({})]] },
{ "96 a parameter whose type isn't declared, with calls", "refused", [[
local function a(x, y) --: is(x, Nothing); is(y, Number)
--: returns()
	return x.f.g + 1
end
a({}) a({ f = 1 })
a("b", 1)]] },
{ "96 functions that take what takes their tables", "refused", [[
local A = {}
--: F1 = Function({ Function({ A }, { A }) }, {})
A.f = function(x)
	--: is(x, Function({ A }, { A }))
	--: returns(Function({ A }, { A }))
	return x
end
local B = {}
B.f = function(x)
	--: is(x, Function({ B }, { B }))
	--: returns(Function({ B }, { B }))
	return x
end
A.f(B.f)
return A]] },
{ "96 a function in a type that contains itself extends another", "refused", [[
--: Node = { visit = Function({ Function({ Node }, {}) }, { Function({}, { Node }) }) }
--: Other = { visit = Function({ Function({ Other }, {}) }, { Function({}, { Other }) }) }
--: extends(Node, Other)
return 1]] },
{ "96 an extends of what has a mistake already", "refused", [[
--: Shape = { n = Number }
--: Short = List()
--: extends(Short, Shape)
--: function Aa() return 1 end
--: extends(Aa, Shape)
return 1]] },
{ "96 an extends of a field that is no type", "refused", [[
local M = {}
--: extends(M.id, M)
return M]] },
{ "96 an extends of types that another file doesn't have", "refused", { main = [[
local m = require("m")
--: Shape = { n = Number }
--: extends(Shape, m.Nothing)
--: extends(m.Nothing, Shape)
return m]], m = [[
return {}]] } },
{ "96 an extends of a type that is written out", "refused", [[
--: Animal = { name = String }
--: Dog = { name = String }
--: extends({ name = String }, Animal)
--: extends(Dog, { name = String })
return 1]] },
{ "96 a parameter that the type of the function doesn't have, as a key", "refused", [[
local function put(x, k) --: is_function(put, { Map(Number, Number) }, {})
	x[k] = 2
end
return put]] },
{ "96 a function that is written as an argument is of the first type that it is used as", "refused", [[
--: Blur = Function({}, {})
--: Sharpen = Function({}, {})
local function blur(f)
	--: is(f, Blur)
	--: returns()
end
local function sharp(f)
	--: is(f, Sharpen)
	--: returns()
end
local function both(f) return blur(f), sharp(f) end
both(function() end)]] },
{ "96 a function of the library that takes more than its place gives", "refused", [[
--: Done = Function({}, {})
local function on(f)
	--: is(f, Done)
	--: returns()
end
on(tostring)]] },
{ "96 an item of a list is read as a list and by a name", "refused", [[
local all = {}
for _, one in ipairs(all) do
	for _ in ipairs(one) do end
	if one.name then return one end
end
all[1] = {}
return all]] },
{ "96 a method of a list", "refused", [[
local names = { "a" }
for _ in ipairs(names) do end
names:push("b")
local function f(list) --: is(list, List(Number))
	return list:pop()
end
return f]] },
{ "96 a method of a map", "refused", [[
local counts = {}
counts[tostring(1)] = 1
return counts:get("1")]] },
{ "96 a function that fits by each parameter, but not by all of them", "refused", [[
--: Two = Function({ List(Number), List(String) }, {})
local function run(f)
	--: is(f, Two)
	--: returns()
end
local function same(a, b)
	--: is(a, List(T)); is(b, List(T))
	--: returns(Number)
	return 1
end
run(same)]] },
{ "96 a type of a type that contains itself", "passes", [[
--: function Nest(T) return List(Optional(Nest(T))) end
local function f(x)
	--: is(x, Nest(Nest(Number)))
	--: returns()
end
local function g(x) f(x) end
g({})]] },
{ "96 an extends of a type with parameters that is none", "refused", [[
--: function Aa() if Aa then end end
--: Shape = { n = Number }
--: extends(Aa(Number), Shape)
--: extends(Shape, Aa(Number))
return 1]] },
{ "96 an extends of a type that is declared as itself", "refused", [[
--: Aa = List(Aaa)
--: Bb = OneOf(Bb, String)
--: Cc = Cc
--: extends(Aa, Bb)
--: extends(Bb, Aa)
return 1]] },
{ "96 a type for an Optional doesn't name another Optional", "refused", [[
--: Short = Optional(Number)
local function f(a, b)
	--: is(a, Short); is(b, Optional(Number))
	--: returns()
end
f("a", "b")
f(1, "b")]] },
{ "96 a type for a list", "refused", [[
--: Songs = List(Number)
--: Names = Map(String, Number)
local function f(a, b)
	--: is(a, Songs); is(b, List(Number))
	--: returns()
end
f({ 1 }, { "b" })]] },
{ "96 a function type and a table in OneOf", "refused", [[
--: Image = { name = String }
--: Blur = Function({ Image }, { Image })
local function use(x)
	--: is(x, OneOf(Blur, Image))
	--: returns()
end
use(1)]] },
{ "96 a record in the annotation after an extends with a letter", "refused", [[
--: Shape = { n = Number }
--: function Circle(T) return { n = Number, v = T } end
--: extends(Circle(T), Shape)
--: Make = Function({}, { { n = Number } })
local function use(make) --: is(make, Make)
	return make().n
end
local function other(make) --: is(make, Make)
	return use(make) + make().v
end
return other]] },
{ "96 a function for a field that is nil at first", "passes", [[
local M = { a = nil }
function M.f() end
M.a = M.f
function M.g(x)
	--: is(x, T)
	--: returns(T)
	return x
end
return M]] },
{ "96 two types extended by one with a parameter", "passes", [[
--: function Top(T) return { get = Method({}, { T }) } end
--: function Left(T) return { get = Method({}, { T }) } end
--: function Right(T) return { get = Method({}, { T }) } end
--: function Low(T) return { get = Method({}, { T }) } end
--: extends(Left(T), Top(T)) extends(Low(T), Left(T)) extends(Low(T), Right(T))
local function f(x)
	--: is(x, Low(Number))
	--: returns(Top(Number))
	return x
end
local function g(x)
	--: is(x, Low(Number))
	--: returns(Right(Number))
	return x
end
return f, g]] },
{ "97 a field added after an index was read, in a loop", "refused", [[
local k = "b"
local t = { a = 1 }
for i = 1, 2 do
	local v = t[k]
	if v then local n = v + 1 end
	t.b = {}
end]] },
{ "97 totals by key, one more field, and pairs", "refused", [[
local function report(key)
	--: is(key, String)
	local totals = { songs = 2, albums = 1 }
	local known = totals[key]
	totals.title = "all"
	local sum = 0
	for _, count in pairs(totals) do sum = sum + count end
	return sum
end
return report("songs")]] },
{ "97 an item read by number, then one more item", "refused", [[
local function f(i)
	--: is(i, Number)
	local t = { 1, 2 }
	local first = t[i]
	t[3] = { 1 }
	local sum = 0
	for _, x in ipairs(t) do sum = sum + x end
	return sum
end
return f(1)]] },
{ "97 a field added after an index was read, and handed on", "refused", [[
local function make(k)
	--: is(k, String)
	local t = { a = 1 }
	local v = t[k]
	t.b = "x"
	return t
end
local sum = 0
for _, v in pairs(make("a")) do sum = sum + v end
return sum]] },
{ "97 a field added between an index that is read and one that is written", "refused", [[
local k = "a"
local t = { a = 1 }
local v = t[k]
t.b = "x"
t[k] = 2
for _, v in pairs(t) do local x = v + 1 end]] },
{ "97 a list that got something else after a computed key read it", "refused", [[
local k = 1
local t = { "a" }
local v = t[k]
t[2] = 5
--: is(t, List(String))
for _, s in ipairs(t) do local x = s:upper() end]] },
{ "97 a key added after an index was read", "refused", [[
local k = "x"
local t = { x = 1 }
local v = t[k]
t[1] = 5
for key in pairs(t) do local z = key:upper() end]] },
{ "97 a function added after an index was read", "refused", [[
local k = "x"
local t = { x = 1 }
local v = t[k]
function t.f() return 1 end
for _, n in pairs(t) do local z = n + 1 end]] },
{ "97 a field of the same type after an index was read", "passes", [[
local k = "b"
local t = { a = 1 }
local before = t[k]
t.b = 2
local sum = t.b
for _, n in pairs(t) do sum = sum + n end
return sum + (t[k] or 0)]] },
{ "97 a metamethod as a text key in a literal", "refused", [[
local C = { ["__newindex"] = function(t, k, v) end }
C.__index = C
function C:set()
	self.name = "x"
	return self.name:upper()
end
return setmetatable({ name = nil }, C):set()]] },
{ "97 __tostring as a text key", "refused", [[
local C = { ["__tostring"] = function() return nil end }
C.__index = C
return tostring(setmetatable({}, C)):upper()]] },
{ "97 __newindex in a multiple assignment", "refused", [[
local C = {}
C.__index = C
local x
C.__newindex, x = function(t, k, v) end, 1
function C:set()
	self.name = "x"
	return self.name:upper()
end
return setmetatable({ name = nil }, C):set()]] },
{ "97 __index in a multiple assignment, of what is a class", "refused", [[
local C = {}
C.__index = C
local x
C.__index, x = {}, 1
function C:get() return 1 end
return setmetatable({ name = nil }, C):get()]] },
{ "97 a metamethod by a declared type of the class", "refused", [[
--: P = { __newindex = Optional(Function({ Number }, {})), x = Optional(Number) }
local C = {}
--: is(C, P)
C.__newindex = function(n) end
return C]] },
{ "97 a metamethod through a parameter", "refused", [[
--: P = { __newindex = Optional(Function({ Number }, {})) }
local function put(p) --: is(p, P)
	p.__newindex = function(n) end
end
return put]] },
{ "97 setmetatable through a function that calls it", "refused", [[
local C = {}
C.__index = C
function C:name() return "x" end
local c = setmetatable({ n = 1 }, C)
local function apply(f, a, b) f(a, b) end
apply(setmetatable, c, nil)
return c:name()]] },
{ "97 setmetatable with a metamethod through a function that calls it", "refused", [[
--: Box = { name = Optional(String) }
local box = {} --: is(box, Box)
local function apply(f, a, b) f(a, b) end
apply(setmetatable, box, { new_index = function(t, k, v) end })
box.name = "a"
return box.name:upper()]] },
{ "97 setmetatable in a table", "refused", [[
local lib = { set = setmetatable }
local C = {}
C.__index = C
function C:get() return 1 end
local c = setmetatable({ x = 1 }, C)
lib.set(c, nil)
return c:get()]] },
{ "97 setmetatable where any function fits", "refused", [[
local function run(f)
	--: is(f, Function({}, {}))
	--: returns()
	f()
end
run(setmetatable)]] },
{ "97 assert in an argument after ?.", "refused", [[
--: Box = { set = Function({ String }, {}) }
local function show(box, name)
	--: is(box, Optional(Box))
	--: is(name, Optional(String))
	box?.set(assert(name))
	return name:upper()
end
return show(nil, nil)]] },
{ "97 assert in an argument after ?. of a call", "refused", [[
local function show(f, name)
	--: is(f, Optional(Function({ String }, {})))
	--: is(name, Optional(String))
	f?.(assert(name))
	return name:upper()
end
return show(nil, nil)]] },
{ "97 assert in a key after ?.", "refused", [[
--: Box = { items = Map(String, Number) }
local function show(box, name)
	--: is(box, Optional(Box))
	--: is(name, Optional(String))
	local n = box?.items[assert(name)]
	return name:upper()
end
return show(nil, nil)]] },
{ "97 assert in the value of an assignment after ?.", "refused", [[
--: Box = { name = String }
local function show(box, name)
	--: is(box, Optional(Box))
	--: is(name, Optional(String))
	box?.name = assert(name)
	return name:upper()
end
return show(nil, nil)]] },
{ "97 assert in a compound assignment after ?.", "refused", [[
--: Box = { n = Number }
local function show(box, n)
	--: is(box, Optional(Box))
	--: is(n, Optional(Number))
	box?.n += assert(n)
	return n + 1
end
return show(nil, nil)]] },
{ "97 assert in the argument of a method after ?. on an object", "refused", [[
--: Shape = { add = Method({ Number }, {}) }
local function show(shape, n)
	--: is(shape, Optional(Shape))
	--: is(n, Optional(Number))
	shape?.:add(assert(n))
	return n + 1
end
return show(nil, nil)]] },
{ "97 assert in an argument of a method that may be missing", "refused", [[
--: Box = { set = Optional(Function({ String }, {})) }
local function show(box, name)
	--: is(box, Box)
	--: is(name, Optional(String))
	box.set?.(assert(name))
	return name:upper()
end
return show({}, nil)]] },
{ "97 error in an argument after ?.", "refused", [[
--: Box = { set = Function({ String }, {}) }
local function show(box)
	--: is(box, Optional(Box))
	box?.set(error("no"))
	return nil
end
local function use(box) --: is(box, Optional(Box))
	local x = show(box)
	return x + 1
end
return use(nil)]] },
{ "97 a call that never returns after ?.", "refused", [[
local function fail() error("x") end
--: Box = { set = Function({}, {}) }
local function show(box)
	--: is(box, Optional(Box))
	local x = box?.set(fail())
	return nil
end
return show(nil) + 1]] },
{ "97 a branch that only ends after ?.", "refused", [[
--: Box = { set = Function({}, {}) }
local function fail() error("x") end
local function show(box, name)
	--: is(box, Optional(Box))
	--: is(name, Optional(String))
	if not name then
		box?.set(fail())
	end
	return name:upper()
end
return show(nil, nil)]] },
{ "97 a branch that only ends if a function is there", "refused", [[
local function fail() error("x") end
local function show(log, name)
	--: is(log, Optional(Function({}, {})))
	--: is(name, Optional(String))
	if not name then log?.(fail()) end
	return name:upper()
end
return show(nil, nil)]] },
{ "97 a log line after ?. with a guard in it", "refused", [[
--: Log = { write = Function({ String }, {}) }
local function load(log, path)
	--: is(log, Optional(Log))
	--: is(path, Optional(String))
	log?.write("loading " .. assert(path))
	return path .. ".lua"
end
return load(nil, nil)]] },
{ "97 a field set to nil after ?.", "refused", [[
--: Box = { name = Optional(String) }
local function f(box) --: is(box, Optional(Box))
	local other = box
	if box and box.name then
		box?.name = nil
		return box.name:upper()
	end
	return ""
end
return f({ name = "a" })]] },
{ "97 learned after a call behind 'and'", "refused", [[
--: X = { v = OneOf(Number, String) }
local x = { v = 1 } --: is(x, X)
local function f() x.v = "a" return 1 end
local function g(on) --: is(on, Boolean)
	x.v = 1
	local t = on and { f(), assert(x.v) }
	return x.v + 1
end
return g(true)]] },
{ "97 learned after a call in a ternary", "refused", [[
--: X = { v = OneOf(Number, String) }
local x = { v = 1 } --: is(x, X)
local function f() x.v = "a" return 1 end
local function g(on) --: is(on, Boolean)
	x.v = 1
	local t = on ? { f(), assert(x.v) } : 1
	return x.v + 1
end
return g(true)]] },
{ "97 learned after a call behind '??'", "refused", [[
--: X = { v = OneOf(Number, String) }
local x = { v = 1 } --: is(x, X)
local function f() x.v = "a" return 1 end
local function g(on) --: is(on, Optional(Number))
	x.v = 1
	local t = on ?? { f(), assert(x.v) }
	return x.v + 1
end
return g(nil)]] },
{ "97 learned after a call in the test of an 'if'", "refused", [[
--: X = { v = OneOf(Number, String) }
local x = { v = 1 } --: is(x, X)
local function f() x.v = "a" return 1 end
local function g()
	x.v = 1
	if #{ f(), assert(x.v) } == 5 then return 1 end
	return x.v + 1
end
return g()]] },
{ "97 what is before ?. is there in its arguments", "passes", [[
--: Box = { name = Optional(String), set = Function({ Optional(String) }, {}) }
local function f(box) --: is(box, Optional(Box))
	box?.set(box.name)
	return 1
end
return f(nil)]] },
{ "97 ordinary uses of ?.", "passes", [[
--: Box = { next = Optional(Box), n = Number, add = Function({ Number }, { Number }) }
local function f(box) --: is(box, Optional(Box))
	local a = box?.next?.n ?? 1
	local b = box?.next?.add(box?.n ?? 2) ?? 3
	box?.n = a
	box?.n += b
	return a + b + (box?.n ?? 1)
end
return f(nil)]] },
{ "97 two ?. and a guard behind the second", "refused", [[
--: Box = { next = Optional(Box), add = Function({ Number }, { Number }) }
local function f(box, x) --: is(box, Optional(Box)) is(x, Optional(Number))
	local y = box?.next?.add(assert(x))
	return x + 1
end
return f({ next = nil, add = |n| -> n }, nil)]] },
{ "97 a key assigned beside the item that it leads to", "refused", [[
--: Names = { items = Map(String, String) }
local t = {} --: is(t, Map(String, String))
local k = "a"
t[k], k = "x", "b"
return t[k]:upper()]] },
{ "97 an object assigned beside its field", "refused", [[
--: Box = { name = Optional(String) }
local a, b = { name = nil }, { name = nil } --: is(a, Box) is(b, Box)
a.name, a = "x", b
return a.name:upper()]] },
{ "97 a list of nodes that moves on in one assignment", "refused", [[
--: Node = { next = Optional(Node), name = Optional(String) }
local function link(a, b)
	--: is(a, Node)
	--: is(b, Node)
	a.next, a = b, b
	return a.next.name
end
return link({}, {})]] },
{ "97 a field of a field, whose value changes the field between", "refused", [[
--: In = { c = Optional(String) }
--: Out = { b = In }
local a = { b = { c = nil } } --: is(a, Out)
local other = { c = nil } --: is(other, In)
local function f() a.b = other return "x" end
a.b.c = f()
return a.b.c:upper()]] },
{ "97 a field of a captured local, which its value changes", "refused", [[
--: In = { c = Optional(String) }
local a = { c = nil } --: is(a, In)
local other = { c = nil } --: is(other, In)
local function f() a = other return "x" end
local function g()
	a.c = f()
	return a.c:upper()
end
return g()]] },
{ "97 a compound assignment whose value changes what leads there", "refused", [[
--: In = { c = Optional(String) }
--: Out = { b = In }
local a = { b = { c = nil } } --: is(a, Out)
local other = { c = nil } --: is(other, In)
local function f() a.b = other return "x" end
a.b.c = "u"
a.b.c ..= f()
return a.b.c:upper()]] },
{ "97 a field assigned beside a field of it", "refused", [[
--: In = { c = Optional(String) }
--: Out = { b = In }
local a = { b = { c = nil } } --: is(a, Out)
local other = { c = nil } --: is(other, In)
a.b.c, a.b = "x", other
return a.b.c:upper()]] },
{ "97 a field of a local that its value changes", "passes", [[
--: In = { c = Optional(String) }
local a = { c = nil } --: is(a, In)
local other = { c = nil } --: is(other, In)
local function f() a = other return "x" end
a.c = f()
return a.c:upper()]] },
{ "97 a field of a field, whose value is only computed", "passes", [[
--: In = { c = Optional(String) }
--: Out = { b = In, d = Optional(String) }
local a = { b = { c = nil }, d = nil } --: is(a, Out)
a.b.c, a.d = ("x"):rep(2), "y"
local d = a.d:upper()
a.b.c = ("x"):rep(2)
return d .. a.b.c:upper()]] },
{ "97 a key that is a number only in the first round", "refused", [[
local t = { name = "x" } --: is(t, Map(OneOf(String, Number), String))
local k = 1
for i = 1, 2 do
	if t.name then
		t[k] = nil
		local s = t.name:upper()
	end
	k = "name"
end]] },
{ "97 a key that is a number until the end of the first round", "refused", [[
local names = { title = "x", "a", "b" } --: is(names, Map(OneOf(String, Number), String))
local key = 1
while names.title do
	names[key] = nil
	local s = names.title:upper()
	key = "title"
end]] },
{ "97 a key that is a number or a name by a branch", "refused", [[
--: Names = Map(OneOf(String, Number), String)
local names = { title = "x" } --: is(names, Names)
local function f(on) --: is(on, Boolean)
	local key = 1
	if on then key = "title" end
	if names.title then
		names[key] = nil
		return names.title:upper()
	end
end
return f(true)]] },
{ "97 a counter as the key of a list keeps what is known of names", "passes", [[
--: S = { n = Optional(String), list = List(Number) }
local function f(s) --: is(s, S)
	local i = 1
	if s.n then
		while i < 3 do
			s.list[i] = i
			i = i + 1
		end
	end
	if s.n then
		s.list[i] = 1
		return s.n:upper()
	end
end
return f({ n = "a", list = {} })]] },
{ "97 a key that a function changes from a number to a name", "refused", [[
local t = { name = "x" } --: is(t, Map(OneOf(String, Number), String))
local k = 1
local function set() k = "name" end
if t.name then
	t[(set() or k)] = nil
	return t.name:upper()
end]] },
{ "97 a module that returns nothing", "refused", { main = [[
local m = require("empty")
if m then
	return m.foo.bar
end]],
empty = [[
local x = 1]] } },
{ "97 a module that returns nothing on one path", "refused", { main = [[
local m = require("maybe")
return m and m.name:upper()]],
maybe = [[
local M = { name = "x" }
if #("a") > 1 then return M end
return nil]] } },
{ "97 a module that returns nothing, compared with nil", "refused", { main = [[
local m = require("empty")
if m == nil then return 1 end
return m.foo.bar]],
empty = [[
local x = 1]] } },
{ "97 a module that returns what a function doesn't give", "refused", { main = [[
local m = require("m")
if m then return m.foo.bar end]],
m = [[
local function f() end
return f()]] } },
{ "97 a module that returns nothing is true", "passes", { main = [[
if require("empty") == true then return 1 end]],
empty = [[
local x = 1]] } },
{ "97 a module that returns nothing or a table", "passes", { main = [[
local m = require("maybe")
return type(m) == "table" and m.name:upper()]],
maybe = [[
local M = { name = "x" }
if #("a") > 1 then return M end]] } },
{ "97 the type of what pairs returns", "refused", [[
local f, s = pairs({ a = 1 })
if type(s) == "table" then
	return s.foo.bar
end]] },
{ "97 what pairs returns, used as a number in the branch of a table", "refused", [[
local f, s, c = pairs({ a = 1 })
if type(s) == "table" then return s + 1 end
return 1]] },
{ "97 what ipairs returns, tested the other way around", "refused", [[
local f, s = ipairs({ 1 })
if type(s) ~= "table" then return 1 else return s.x.y end]] },
{ "97 a class that is called String is a table", "passes", { main = [[
local M = require("m")
local function f(x) --: is(x, OneOf(M.String, Number))
	if type(x) == "string" then return x + 1 end
	if type(x) == "table" then return x.n + 1 end
	return x + 1
end
return f(M.new())]],
m = [[
local String = {}
String.__index = String
local M = {}
function M.new() return setmetatable({ n = 1 }, String) end
function String:get() return self.n end
return M]] } },
{ "97 a key twice in a literal, the first with a value that isn't constant", "refused", [[
local s = ("a"):upper()
local t = { kind = s, kind = "b" }
if t.kind == "b" then
	return 1
else
	return t.foo.bar
end]] },
{ "97 an item twice in a literal, by its place and by its key", "refused", [[
local s = ("a"):upper()
local t = { s, [1] = "b" }
if t[1] == "b" then return 1 else return t.foo.bar end]] },
{ "97 a key twice in a literal, the last with a value that isn't constant", "refused", [[
local s = ("a"):upper()
local t = { kind = "b", kind = s }
if t.kind == "b" then return 1 else return t.foo.bar end]] },
{ "97 tests of two fields that read the same with spaces", "refused", [[
--: A = { ["a b"] = "c", a = "x", n = Number }
--: B = { ["a b"] = "d", a = "b c", n = String }
local function f(e) --: is(e, OneOf(A, B))
	local r = 0
	if e["a b"] == "c" then r = e.n + 1 else r = 0 end
	if e.a == "b c" then r = e.n + 1 else r = 0 end
	return r
end
return f({ ["a b"] = "d", a = "b c", n = "x" })]] },
{ "97 tests of the item 1 and the field that is called 1", "refused", [[
--: A = { ["1"] = "c", "x", n = Number }
--: B = { ["1"] = "d", "c", n = String }
local function f(e) --: is(e, OneOf(A, B))
	local r = 0
	if e["1"] == "c" then r = e.n + 1 else r = 0 end
	if e[1] == "c" then r = e.n + 1 else r = 0 end
	return r
end
local b = { ["1"] = "d", "c", n = "x" } --: is(b, B)
return f(b)]] },
{ "97 a pattern in a local", "passes", [[
local PAIR = "(%a)=(%a)"
for k, v in ("a=b"):gmatch(PAIR) do local x = v:upper() end]] },
{ "97 a pattern and a format of another file", "passes", { main = [[
local P = require("p")
for k, v in ("a=b"):gmatch(P.PAIR) do local x = k:upper() .. v:upper() end
return P.FORMAT:format(1), string.format(P.FORMAT, 2)]],
p = [[
--: Texts = { PAIR = "(%a)=(%a)", FORMAT = "%d" }
local texts = { PAIR = "(%a)=(%a)", FORMAT = "%d" } --: is(texts, Texts)
return texts]] } },
{ "97 a wrong argument for a format in a local", "refused", [[
local FORMAT = "%d"
return FORMAT:format("x")]] },
{ "97 a pattern in a local that a function uses", "passes", [[
local WORD = "()%a"
local function f(s) --: is(s, String)
	local at = s:match(WORD)
	return at and at + 1
end
return f("abc")]] },
{ "97 a pattern that a call changes before it is used", "refused", [[
local P = "()"
local function f() P = "(a)" return "abc" end
P = "()"
local a = string.match(f(), P)
if a then return a + 1 end]] },
{ "97 a pattern in a field that a call changes before it is used", "refused", [[
local t = { P = "()" }
local function f() t.P = "(a)" return "abc" end
t.P = "()"
local a = string.match(f(), t.P)
if a then return a + 1 end]] },
{ "97 a pattern that a branch decides", "refused", [[
local P = "()"
if #"a" == 1 then P = "(a)" end
local a = ("abc"):match(P)
if a then return a + 1 end]] },
{ "97 a pattern that the end of a loop changes", "refused", [[
local P = "()"
for i = 1, 2 do
	local a = ("abc"):match(P)
	if a then local b = a + 1 end
	P = "(a)"
end]] },
{ "97 a setter and a getter around a local without a value", "passes", [[
local value
local function set(v) value = v end
local function get() return value end
set(1)
return get()]] },
{ "97 a getter of a local without a value, before it is set", "refused", [[
local value
local function get() return value end
local x = get() + 1
value = 1]] },
{ "97 a captured local that every path sets first", "passes", [[
local value
if #"a" > 0 then value = 1 else value = 2 end
local function get() return value + 1 end
return get()]] },
{ "97 a captured local that one path sets", "refused", [[
local value
if #"a" > 1 then value = 1 end
local function get() return value + 1 end
return get()]] },
{ "97 an iterator of ours that returns two values or nil twice", "passes", [[
local function each(xs)
	--: is(xs, List(String))
	local i = 0
	return function()
		i = i + 1
		local x = xs[i]
		if x then return i, x end
		return nil, nil
	end
end
for i, x in each({ "a" }) do local y = x:upper() end]] },
{ "97 pairs returned by a function of ours", "passes", [[
local function each(m)
	--: is(m, Map(String, Number))
	return pairs(m)
end
for k, v in each({ a = 1 }) do local y = v + 1 end]] },
{ "97 one of two gmatch by a condition", "passes", [[
local s = "a=b"
local step = #s > 1 and s:gmatch("(%a)=(%a)") or s:gmatch("(%a):(%a)")
for k, v in step do local x = v:upper() end]] },
{ "97 an iterator of another file", "passes", { main = [[
local M = require("m")
for i, x in M.each({ "a" }) do local y = x:upper() .. i + 1 end]],
m = [[
local M = {}
function M.each(xs) --: is(xs, List(String))
	local i = 0
	return function()
		i = i + 1
		local x = xs[i]
		if x ~= nil then return i, x end
		return nil, nil
	end
end
return M]] } },
{ "97 an iterator whose second value is nil beside a first", "refused", [[
local n = 0
local function step()
	n = n + 1
	local list = { 1, 2 }
	if n > 3 then return nil, nil end
	return list[n], nil
end
for i, x in step do local y = x:upper() end]] },
{ "97 an iterator with a second value on some of its paths", "refused", [[
local n = 0
local function step()
	n = n + 1
	if n == 1 then return 1, "a" elseif n == 2 then return 2, nil end
	return nil, nil
end
for i, x in step do local y = x:upper() end]] },
{ "97 one of two iterators, of which one has no second value", "refused", [[
local n = 0
local function step()
	n = n + 1
	if n == 1 then return 1, nil end
	return nil, nil
end
local go = #"a" == 1 and step or ("a b"):gmatch("(a) (b)")
for i, x in go do local y = x:upper() end]] },
{ "97 what an iterator of ours returns, called without a loop", "refused", [[
local n = 0
local function step()
	n = n + 1
	if n == 1 then return nil, nil end
	return 1, "a"
end
local i, x = step()
return x:upper()]] },
{ "97 a third variable of a loop over two values", "refused", [[
local n = 0
local function step()
	n = n + 1
	if n == 1 then return 1, "a" end
	return nil, nil
end
for i, x, z in step do local y = z:upper() end]] },
{ "97 a text that another file sets to another one", "passes", { main = [[
local M = require("m")
M.state.mode = "busy"
if M.state.mode == "idle" then return 1 end
return M.is_idle()]],
m = [[
local M = { state = { mode = "idle" } }
function M.is_idle() return M.state.mode == "idle" end
return M]] } },
{ "97 a text that a function sets for another file", "passes", { main = [[
local M = require("m")
M.set("busy")
return M.get()]],
m = [[
local M = {}
local mode = "idle"
function M.set(to) mode = to end
function M.get() return mode end
return M]] } },
{ "97 a text that has to be one of two, set by another file", "refused", { main = [[
local M = require("m")
M.state.mode = "x"]],
m = [[
local M = { state = { mode = "idle" } }
local function f(way) --: is(way, OneOf("idle", "busy"))
end
function M.go() f(M.state.mode) end
return M]] } },
{ "97 a tag from a field that any file can assign", "refused", { main = [[
local M = require("m")
--: Song = { kind = "song", n = Number }
local s = { kind = M.SONG, n = 1 } --: is(s, Song)
return s]],
m = [[
return { SONG = "song" }]] } },
{ "97 a constant of another file that has a type", "passes", { main = [[
local M = require("m")
local function f(way) --: is(way, OneOf("up", "down"))
	return way == "up" and 1 or 2
end
return f(M.UP)]],
m = [[
--: Ways = { UP = "up", DOWN = "down" }
local ways = { UP = "up", DOWN = "down" } --: is(ways, Ways)
return ways]] } },
{ "97 a tag that another file assigns", "refused", { main = [[
local M = require("m")
M.item.kind = "other"
if M.item.kind == "song" then return 1 else return M.item.foo.bar end]],
m = [[
return { item = { kind = "song" } }]] } },
{ "97 a tag that a third file assigns", "refused", { main = [[
local M = require("m")
local b = require("b")
b.go()
if M.item.kind == "song" then return 1 else return M.item.foo.bar end]],
b = [[
local M = require("m")
return { go = function() M.item.kind = "other" end }]],
m = [[
return { item = { kind = "song" } }]] } },
{ "97 a tag that its own file tests, assigned by another", "refused", { main = [[
local M = require("m")
M.item.kind = "other"]],
m = [[
local M = { item = { kind = "song" } }
if M.item.kind == "song" then M.x = 1 else M.x = 2 end
return M]] } },
{ "97 a captured local set by the outer of two functions", "refused", [[
local v
local function outer()
	local function inner() return v end
	v = "a"
	return inner():upper()
end
local function other() return v end
return outer(), other():upper()]] },
{ "97 a captured local that keeps what was last given", "refused", [[
local cached
local function keep(x)
	local old = cached
	cached = x
	return old
end
keep(1)
local y = keep("a")
return y + 1]] },
{ "97 an iterator whose first value is false once", "passes", [[
local n = 0
local function step()
	n = n + 1
	if n == 1 then return false, "a" elseif n == 2 then return nil, nil end
	return nil, 1
end
for a, b in step do local c = b:upper() end]] },
{ "97 an iterator that returns the same possibly missing value twice", "refused", [[
local list = { "a" }
local n = 0
local function step()
	n = n + 1
	local x = list[n]
	return x, x
end
for a, b in step do local c = b:upper() end]] },
{ "97 an iterator that calls itself", "refused", [[
local n = 0
local function step()
	n = n + 1
	if n == 1 then return 1, nil end
	if n > 3 then return nil, nil end
	return step()
end
for a, b in step do local c = b:upper() end]] },
{ "97 an iterator for any value, given nil", "refused", [[
local function make(x)
	local n = 0
	return function()
		n = n + 1
		if n > 1 then return nil, nil end
		return n, x
	end
end
for a, b in make("a") do local c = b:upper() end
for a, b in make(1) do local c = b + 1 end
for a, b in make(nil) do local c = b + 1 end]] },
{ "97 a pattern in a field that an alias changes", "refused", [[
local t = { P = "()" }
local u = t
u.P = "(a)"
local a = ("abc"):match(t.P)
if a then return a + 1 end]] },
{ "97 a pattern that a test tells apart", "refused", [[
local P = tostring("(a)")
if P == "()" then return 1 end
local a = ("abc"):match(P)
if a then return a + 1 end]] },
{ "97 an item without the fields of the others, from another file", "refused", { main = [[
local M = require("m")
M.items[1] = { k = "b" }
for _, i in ipairs(M.items) do if i.k == "a" then local x = i.n + 1 end end]],
m = [[
return { items = { { k = "a", n = 1 } } }]] } },
{ "97 a function of ours through assert, called after a test", "refused", [[
local t = { x = 1 }
local function f() t.x = nil end
local g = assert(f)
if t.x then g() return t.x + 1 end]] },
{ "97 what is after two ?. in a row", "refused", [[
--: P = { q = Optional({ r = Optional(Number) }), n = Optional(Number) }
local function f(p) --: is(p, Optional(P))
	local x = p?.q?.r
	return p.n
end
return f(nil)]] },
{ "97 a field after a call behind ?.", "refused", [[
--: P = { go = Optional(Function({ Number }, { Number })), n = Optional(Number) }
local function f(p) --: is(p, P)
	if p.n then
		p.go?.(1)
		return p.n + 1
	end
end
return f]] },
{ "97 a key assigned beside the field that it leads to", "refused", [[
local t = {} --: is(t, Map(String, Number))
local k = "a"
t[k], k = 1, "b"
return t[k] + 1]] },
{ "97 a module that returns nil on some paths", "refused", { main = [[
local m = require("m")
return m.x]],
m = [[
if #"a" == 1 then return { x = 1 } end
return nil]] } },
{ "97 two names of one field assigned at once", "passes", [[
local a = { x = 1 } --: is(a, { x = Optional(Number) })
local b = a
a.x, b.x = 1, nil
return a.x + 1]] },
{ "97 the else of a test with ?.", "refused", [[
--: P = { n = Optional(Number) }
local function f(p) --: is(p, Optional(P))
	if not p?.n then return p.n end
	return p.n + 1
end
return f(nil)]] },
{ "97 a test for nil of what is after ?.", "refused", [[
--: P = { n = Optional(Number) }
local function f(p) --: is(p, Optional(P))
	if p?.n == nil then return p.n end
	return 1
end
return f(nil)]] },
{ "97 an object after a compound assignment behind ?.", "refused", [[
--: P = { n = Number, m = Optional(Number) }
local function f(p) --: is(p, Optional(P))
	p?.n += 1
	return p.n
end
return f(nil)]] },
{ "97 a local that an argument behind ?. assigns", "refused", [[
--: P = { set = Function({ Number }, {}) }
local x --: is(x, Optional(Number))
local function g() x = 1 return 1 end
local function f(p) --: is(p, Optional(P))
	p?.set(g())
	return x + 1
end
return f(nil)]] },
{ "97 a computed metamethod before the class is made", "refused", [[
local C = {}
local K = tostring("__add")
C[K] = function() return "x" end
C.__index = C
function C.new() return setmetatable({}, C) end
return (C.new() + 1)]] },
{ "97 a class changed by a function that takes a map", "refused", [[
local C = {}
local function f(m, v) --: is(m, Map(String, T)); is(v, T)
	m["__index"] = v
end
C.__index = C
f(C, 1)
function C.new() return setmetatable({ a = 1 }, C) end
return C.new()]] },
{ "97 a computed metamethod for the class of another file", "refused", { main = [[
local C = require("m")
C[tostring("__lt")] = function() return true end
return C.new() ]],
m = [[
local C = {}
C.__index = C
function C.new() return setmetatable({ a = 1 }, C) end
return C]] } },
{ "97 next and its table from another file", "passes", { main = [[
local M = require("m")
for k, v in M.all() do local x = k:upper() .. (v + 1) end]],
m = [[
local M = {}
function M.all() return next, { a = 1 } end
return M]] } },
{ "97 an iterator with two ways to go on, for any value", "passes", [[
local function make(x, y)
	local n = 0
	return function()
		n = n + 1
		if n == 1 then return n, x elseif n == 2 then return n, y end
		return nil, nil
	end
end
for _, b in make("a", "b") do local c = b:upper() end
for _, b in make(1, 2) do local c = b + 1 end]] },
{ "97 an iterator with two ways to go on, and a wrong value", "refused", [[
local function make(x, y)
	local n = 0
	return function()
		n = n + 1
		if n == 1 then return n, x elseif n == 2 then return n, y end
		return nil, nil
	end
end
for _, b in make("a", "b") do local c = b:upper() end
for _, b in make(1, 2) do local c = b:upper() end]] },
{ "97 an iterator with two ways to go on, from another file", "refused", { main = [[
local M = require("m")
for _, b in M.make("a", 2) do local c = b:upper() end]],
m = [[
local M = {}
function M.make(x, y)
	local n = 0
	return function()
		n = n + 1
		if n == 1 then return n, x elseif n == 2 then return n, y end
		return nil, nil
	end
end
return M]] } },
{ "97 two tests of the type of one value", "passes", [[
local function f(x)
	if type(x) == "string" then x = 1 end
	return x
end
local function g(x)
	local a = type(x) == "string" ? x : "a"
	local b = type(x) == "number" ? x : 1
	return a:upper(), b + 1
end
return g(1), g("a")]] },
{ "97 a tag that the file of the table tests", "passes", { main = [[
local M = require("m")
if M.item.kind == "a" then return M.item.n + 1 else return M.item.foo.bar end]],
m = [[
local M = { item = { kind = "a", n = 1 } }
if M.item.kind == "a" then M.x = 1 else M.x = 2 end
return M]] } },
{ "97 an iterator called by a function that takes it", "refused", [[
local n = 0
local function step()
	n = n + 1
	if n == 2 then return 1, "a" end
	return nil, nil
end
local function use(f)
	local i, x = f()
	return x:upper()
end
return use(step)]] },
{ "97 a ?. in an argument behind another one", "refused", [[
--: Q = { n = Number, x = Number }
--: P = { go = Function({ Optional(Number) }, { Optional(Q) }), n = Number }
local function f(p, q) --: is(p, Optional(P)); is(q, Optional(Q))
	local x = p?.go(q?.n)?.x
	return p.n
end
return f(nil, nil)]] },
{ "97 an argument for a method that may be missing", "refused", [[
--: P = { go = Optional(Function({ P, String }, {})) }
local function f(p, s) --: is(p, P); is(s, Optional(String))
	p:go?.(assert(s))
	return s:upper()
end
return f({ go = nil }, nil)]] },
{ "97 what is learned anew behind a call and an and", "refused", [[
--: P = { n = Optional(Number) }
local p = { n = 1 } --: is(p, P)
local function clear() p.n = nil return true end
local function f(b) --: is(b, Boolean)
	if p.n then
		local x = b and clear() and p.n ~= nil
		return p.n + 1
	end
end
return f(true)]] },
{ "97 a list of numbers or nil in pairs", "passes", [[
local l = {} --: is(l, List(Optional(Number)))
l[2] = 1
for i, v in pairs(l) do local x = v + i end]] },
{ "97 the captures of a pattern, looped over in another file", "passes", { main = [[
local M = require("m")
for a, b in M.words("a b") do local x = a:upper() .. b:upper() end]],
m = [[
local M = {}
function M.words(text) --: is(text, String)
	return text:gmatch("(%a) (%a)")
end
return M]] } },
{ "97 a computed and then a named key in a literal", "refused", [[
local t = { [tostring("k")] = 1, a = "x" }
for _, v in pairs(t) do local y = v + 1 end]] },
{ "97 a named and then a computed key in a literal", "refused", [[
local t = { a = "x", [tostring("k")] = 1 }
for _, v in pairs(t) do local y = v + 1 end]] },
{ "97 a local assigned beside a field that it isn't the key of", "passes", [[
local t = { x = nil } --: is(t, { x = Optional(Number) })
local y = 1
t.x, y = 1, 2
return t.x + y]] },
{ "97 a stated field of a table that is read with any key", "refused", [[
local M = {}
local v = M[tostring("a")]
M.a = "x" --: is(M.a, Optional(String))
for _, w in pairs(M) do local y = w + 1 end
return v]] },
{ "97 a function of a table that is read with any key", "refused", [[
local M = {}
local v = M[tostring("a")]
function M.go() return 1 end
for _, w in pairs(M) do local y = w + 1 end
return v]] },
{ "97 a function that never returns, from another file", "passes", { main = [[
local M = require("m")
local function f(x) --: is(x, Optional(Number))
	if not x then M.fail() end
	return x + 1
end
return f(1)]],
m = [[
local M = {}
function M.fail() error("no") end
return M]] } },
{ "98 one of several results tells the other", "passes", [[
--: Song = { name = String }
local function find(songs, name)
	--: is(songs, List(Song)); is(name, String)
	--: returns(Song, Nil)
	--: returns(Nil, String)
	for _, song in ipairs(songs) do
		if song.name == name then return song, nil end
	end
	return nil, "there is no " .. name
end
local song, why = find({}, "a")
if song then return song.name:upper() end
return why:upper()]] },
{ "98 one of several results that wasn't tested", "refused", [[
--: Song = { name = String }
local function find(songs, name)
	--: is(songs, List(Song)); is(name, String)
	--: returns(Song, Nil)
	--: returns(Nil, String)
	for _, song in ipairs(songs) do
		if song.name == name then return song, nil end
	end
	return nil, "there is no " .. name
end
local song, why = find({}, "a")
return why:upper()]] },
{ "98 one of several results after another value", "refused", [[
--: Song = { name = String }
local function find(songs, name)
	--: is(songs, List(Song)); is(name, String)
	--: returns(Song, Nil)
	--: returns(Nil, String)
	for _, song in ipairs(songs) do
		if song.name == name then return song, nil end
	end
	return nil, "there is no " .. name
end
local song, why = find({}, "a")
song = nil
if not song then return why:upper() end]] },
{ "98 one of several results after a loop gave it another value", "refused", [[
--: Song = { name = String }
local function find(songs, name)
	--: is(songs, List(Song)); is(name, String)
	--: returns(Song, Nil)
	--: returns(Nil, String)
	for _, song in ipairs(songs) do
		if song.name == name then return song, nil end
	end
	return nil, "there is no " .. name
end
local song, why = find({ { name = "a" } }, "a")
for _ = 1, 2 do
	if not song then return why:upper() end
	song = nil
end]] },
{ "98 one of several results that a function gives another value", "refused", [[
--: Song = { name = String }
local function find(songs, name)
	--: is(songs, List(Song)); is(name, String)
	--: returns(Song, Nil)
	--: returns(Nil, String)
	for _, song in ipairs(songs) do
		if song.name == name then return song, nil end
	end
	return nil, "there is no " .. name
end
local song, why = find({ { name = "a" } }, "a")
local function forget() song = nil end
forget()
if not song then return why:upper() end]] },
{ "98 results of two calls", "refused", [[
--: Song = { name = String }
local function find(songs, name)
	--: is(songs, List(Song)); is(name, String)
	--: returns(Song, Nil)
	--: returns(Nil, String)
	for _, song in ipairs(songs) do
		if song.name == name then return song, nil end
	end
	return nil, "there is no " .. name
end
local song, why = find({}, "a")
local other, why_not = find({ { name = "a" } }, "a")
if not song then return why_not:upper() end]] },
{ "98 results of one call in one local twice", "refused", [[
--: Song = { name = String }
local function find(songs, name)
	--: is(songs, List(Song)); is(name, String)
	--: returns(Song, Nil)
	--: returns(Nil, String)
	for _, song in ipairs(songs) do
		if song.name == name then return song, nil end
	end
	return nil, "there is no " .. name
end
local song, why
song, song = find({ { name = "a" } }, "a")
if not song then return why:upper() end]] },
{ "98 a return that no line says", "refused", [[
--: Song = { name = String }
local function find(songs, name)
	--: is(songs, List(Song)); is(name, String)
	--: returns(Song, Nil)
	--: returns(Nil, String)
	for _, song in ipairs(songs) do
		if song.name == name then return song, nil end
	end
	return nil, "there is no " .. name
end
local function other(name)
	--: is(name, String)
	--: returns(Song, Nil)
	--: returns(Nil, String)
	return nil, nil
end
return other("a")]] },
{ "98 a call in a return with the same lines", "passes", [[
--: Song = { name = String }
local function find(songs, name)
	--: is(songs, List(Song)); is(name, String)
	--: returns(Song, Nil)
	--: returns(Nil, String)
	for _, song in ipairs(songs) do
		if song.name == name then return song, nil end
	end
	return nil, "there is no " .. name
end
local function other(name)
	--: is(name, String)
	--: returns(Song, Nil)
	--: returns(Nil, String)
	return find({}, name)
end
local song, why = other("a")
if not song then return why:upper() end]] },
{ "98 a call in a return with its lines the other way", "refused", [[
--: Song = { name = String }
local function find(songs, name)
	--: is(songs, List(Song)); is(name, String)
	--: returns(Song, Nil)
	--: returns(Nil, String)
	for _, song in ipairs(songs) do
		if song.name == name then return song, nil end
	end
	return nil, "there is no " .. name
end
local function other(name)
	--: is(name, String)
	--: returns(Song, String)
	--: returns(Nil, Nil)
	return find({}, name)
end
return other("a")]] },
{ "98 lines that no value tells apart", "refused", [[
local function f(x)
	--: is(x, Number)
	--: returns(Number, String)
	--: returns(Number, Optional(String))
	return x, nil
end
return f(1)]] },
{ "98 lines with another number of values", "refused", [[
local function f(x)
	--: is(x, Number)
	--: returns(Number)
	--: returns(Nil, String)
	return x
end
return f(1)]] },
{ "98 a use of what a function returns that returns nothing", "refused", [[
local function f() --: returns()
end
return f() + 1]] },
{ "98 a wrong result", "refused", [[
local function f(x)
	--: is(x, Number)
	--: returns(String)
	return x
end
return f(1):upper()]] },
{ "98 a function that says what it returns and ends without", "refused", [[
local function f(x)
	--: is(x, Number)
	--: returns(Number)
	if x > 1 then return x end
end
return f(1) + 1]] },
{ "98 results without the parameters", "passes", [[
local function f(x)
	--: returns(Number)
	return x + 1
end
return f(1) + 1]] },
{ "98 results without the parameters, called with something else", "refused", [[
local function f(x)
	--: returns(Number)
	return x + 1
end
return f("a")]] },
{ "98 the results of any type at the top", "passes", [[
local function first(list)
	--: is(list, List(T)); returns(Optional(T))
	return list[1]
end
local a, b = first({ 1 }), first({ "b" })
return a and a + 1, b and b:upper()]] },
{ "98 the results of any type at the top, another one returned", "refused", [[
local function first(list, other)
	--: is(list, List(T)); is(other, U); returns(T)
	return other
end
return first({ 1 }, "a") + 1]] },
{ "98 the values of ... at the top", "passes", [[
local function sum(...)
	--: is(..., Number); returns(Number)
	local all = 0
	for _, one in ipairs({ ... }) do all = all + one end
	return all
end
return sum(1, 2) + 1]] },
{ "98 a wrong value for ... at the top", "refused", [[
local function sum(...)
	--: is(..., Number); returns(Number)
	local all = 0
	for _, one in ipairs({ ... }) do all = all + one end
	return all
end
return sum(1, "a")]] },
{ "98 a method at the top", "passes", [[
local Song = {}
Song.__index = Song
local function new(name)
	--: is(name, String); returns(Song)
	return setmetatable({ name = name }, Song)
end
function Song:called(name)
	--: is(name, String); returns(Boolean)
	return self.name == name
end
return new("a"):called("b") == false]] },
{ "98 a method at the top, called with something else", "refused", [[
local Song = {}
Song.__index = Song
local function new(name)
	--: is(name, String); returns(Song)
	return setmetatable({ name = name }, Song)
end
function Song:called(name)
	--: is(name, String); returns(Boolean)
	return self.name == name
end
return new("a"):called(1)]] },
{ "98 a function that is handed over and says what it returns", "refused", [[
local function run(f)
	--: is(f, Function({ Number }, { String })); returns(String)
	return f(1)
end
return run(function(x)
	--: returns(Number)
	return x
end):upper()]] },
{ "98 two parameters with one name at the top", "passes", [[
local function f(_, _, x)
	--: is(_, Number); is(_, String); is(x, Boolean); returns(Boolean)
	return not x
end
return f(1, "a", true)]] },
{ "98 two parameters with one name at the top, the other way", "refused", [[
local function f(_, _, x)
	--: is(_, Number); is(_, String); is(x, Boolean); returns(Boolean)
	return not x
end
return f("a", 1, true)]] },
{ "98 returns that isn't at the top", "refused", [[
local function f(x)
	--: is(x, Number)
	local y = x + 1
	--: returns(Number)
	return y
end
return f(1)]] },
{ "98 one of several results from another file", "passes", { main = [[
local m = require("m")
local song, why = m.find({}, "a")
if not song then return why:upper() end
return song.name:upper()]],
m = [[
local m = {}
--: Song = { name = String }
function m.find(songs, name)
	--: is(songs, List(Song)); is(name, String)
	--: returns(Song, Nil)
	--: returns(Nil, String)
	for _, song in ipairs(songs) do
		if song.name == name then return song, nil end
	end
	return nil, "there is no " .. name
end
return m]] } },
{ "98 one of several results from another file, not tested", "refused", { main = [[
local m = require("m")
local song, why = m.find({}, "a")
return why:upper()]],
m = [[
local m = {}
--: Song = { name = String }
function m.find(songs, name)
	--: is(songs, List(Song)); is(name, String)
	--: returns(Song, Nil)
	--: returns(Nil, String)
	for _, song in ipairs(songs) do
		if song.name == name then return song, nil end
	end
	return nil, "there is no " .. name
end
return m]] } },
{ "99 a String is no SongName", "refused", [[
--: SongName = String
local function play(name)
	--: is(name, SongName)
	--: returns()
end
local text = "a" .. "b"
play(text)
play("a")]] },
{ "99 a SongName is no String", "refused", [[
--: SongName = String
local function shout(text)
	--: is(text, String)
	--: returns(String)
	return text:upper()
end
local name = "a" --: is(name, SongName)
return shout(name)]] },
{ "99 a SongName that extends String", "passes", [[
--: SongName = String
--: extends(SongName, String)
local function shout(text, other)
	--: is(text, String); is(other, Optional(String))
	--: returns(String)
	return text:upper() .. (other or "")
end
local name = "a" --: is(name, SongName)
assert(name < "b" and #name == 1 and name .. "b" == "ab" and name:upper() == "A")
assert(shout(name, name) == "AA")]] },
{ "99 a String where a SongName extends it", "refused", [[
--: SongName = String
--: extends(SongName, String)
local function play(name)
	--: is(name, SongName)
	--: returns()
end
local name = "a" --: is(name, SongName)
play(name:upper())]] },
{ "99 one named String for another", "refused", [[
--: SongName = String; AlbumName = String
--: extends(SongName, String); extends(AlbumName, String)
local function play(name)
	--: is(name, SongName)
	--: returns()
end
local album = "a" --: is(album, AlbumName)
play(album)]] },
{ "99 a name of a named String", "passes", [[
--: Name = String; SongName = Name
--: extends(SongName, Name)
local function greet(name)
	--: is(name, Name)
	--: returns(Name)
	return name
end
local song = "a" --: is(song, SongName)
assert(greet(song) == "a")]] },
{ "99 a name of a named String, the other way round", "refused", [[
--: Name = String; SongName = Name
--: extends(SongName, Name)
local function play(name)
	--: is(name, SongName)
	--: returns()
end
local name = "a" --: is(name, Name)
play(name)]] },
{ "99 what is makes a SongName of", "refused", [[
--: SongName = String; Count = Number
--: extends(Count, Number)
local one = 5 --: is(one, SongName)
local two = nil --: is(two, SongName)
local three = {} --: is(three, SongName)
local count = 5 --: is(count, Count)
local four = count --: is(four, SongName)
local five = "a" --: is(five, SongName)
local six = five --: is(six, String)]] },
{ "99 what is makes an Optional(SongName) of", "passes", [[
--: SongName = String
local function first(list)
	--: is(list, List(String))
	--: returns(Optional(SongName))
	local found = list[1] --: is(found, Optional(SongName))
	return found
end
assert(first({ "a" }) and not first({}))]] },
{ "99 is on what may be a number", "refused", [[
--: SongName = String
local function name_of(value)
	--: is(value, OneOf(String, Number))
	--: returns(SongName)
	local name = value --: is(name, SongName)
	return name
end
return name_of(1)]] },
{ "99 a parameter doesn't become a SongName by accident", "refused", [[
--: SongName = String
local function play(name)
	--: is(name, SongName)
end
play("a" .. "b")]] },
{ "99 a list of SongNames", "refused", [[
--: SongName = String
--: extends(SongName, String)
local names = {} --: is(names, List(SongName))
names[1] = "a" .. "b"
local texts = names --: is(texts, List(String))]] },
{ "99 arithmetic with a Moment", "refused", [[
--: Moment = Number
local now = 5 --: is(now, Moment)
local later = now + 1
local is_late = now < now
local text = now .. ""]] },
{ "99 the length and the methods of a SongName", "refused", [[
--: SongName = String
local name = "a" --: is(name, SongName)
local length = #name
local loud = name:upper()
local same = name == "a"]] },
{ "99 comparing SongNames, and testing what they are", "passes", [[
--: SongName = String; IsLoud = Boolean
local function kind(value)
	--: is(value, OneOf(SongName, Number))
	--: returns(String)
	if type(value) == "string" then
		local name = value --: is(name, SongName)
		assert(name == value)
		return "name"
	end
	return "number " .. value + 1
end
local name = "a" --: is(name, SongName)
local loud = false --: is(loud, IsLoud)
assert(kind(name) == "name" and kind(1) == "number 2")
if loud then error("loud") end]] },
{ "99 a named Boolean can be false", "refused", [[
--: IsLoud = Boolean
local function loud(value)
	--: is(value, IsLoud)
	--: returns(IsLoud)
	return value
end
local yes = true --: is(yes, IsLoud)
local sure = loud(yes) and 5
return sure + 1]] },
{ "99 cases that are the same at runtime", "refused", [[
--: SongName = String; AlbumName = String
--: One = OneOf(SongName, AlbumName)
--: Two = OneOf(SongName, String)
--: Three = OneOf(SongName, "none")]] },
{ "99 names that go wrong", "refused", [[
--: A = B; B = A
--: C = C
--: D = E
--: F = { x = Number }
--: G = F
--: SongName = String; Count = Number
--: extends(SongName, Number)
--: extends(SongName, Count)
--: extends(String, SongName)]] },
{ "99 a SongName of another file", "refused", { main = [[
local songs = require("songs")
--: local SongName = songs.SongName
local function play(name)
	--: is(name, SongName)
	--: returns()
end
play(songs.first())
play("b" .. "c")
return songs.first() .. ""]],
songs = [[
--: SongName = String
local songs = {}
function songs.first()
	--: returns(SongName)
	local name = "a" --: is(name, SongName)
	return name
end
return songs]] } },
{ "99 a SongName of another file, as a String", "passes", { main = [[
local songs = require("songs")
--: OwnName = songs.SongName
--: extends(OwnName, songs.SongName)
local own = "b" --: is(own, OwnName)
assert(songs.shout(own) == "B")
assert(songs.first() .. "" == "a")]],
songs = [[
--: SongName = String
--: extends(SongName, String)
local songs = {}
function songs.first()
	--: returns(SongName)
	local name = "a" --: is(name, SongName)
	return name
end
function songs.shout(name)
	--: is(name, SongName)
	--: returns(String)
	return name:upper()
end
return songs]] } },
{ "99 what another file makes a SongName of", "refused", { main = [[
local songs = require("songs")
songs.make("a" .. "b")
songs.make(5)]],
songs = [[
--: SongName = String
local songs = {}
function songs.make(text)
	local name = text --: is(name, SongName)
	return name
end
return songs]] } },
{ "100 a field that returns in several ways", "passes", [[
--: Folder = { read = Function({ String }, { String, Nil }, { Nil, Number }) }
local folder = {
	read = function(name)
		if name == "a" then return "content", nil end
		return nil, 404
	end,
} --: is(folder, Folder)
local function read(folder, name)
	--: is(folder, Folder); is(name, String)
	--: returns(String)
	local content, why = folder.read(name)
	if not content then return "no " .. why + 1 end
	return content:upper()
end
assert(read(folder, "a") == "CONTENT" and read(folder, "b") == "no 405")]] },
{ "100 what isn't tested", "refused", [[
local function use(read)
	--: is(read, Function({ String }, { String, Nil }, { Nil, Number }))
	local content, why = read("a")
	return content:upper()
end
return use(function(name) return nil, 404 end)]] },
{ "100 one list where several are asked for", "passes", [[
local function use(read)
	--: is(read, Function({}, { String, Nil }, { Nil, Number }))
	--: returns(Number)
	local content, why = read()
	return content and #content or why
end
local function always()
	--: returns(String, Nil)
	return "abc", nil
end
assert(use(always) == 3)]] },
{ "100 one list that says less than several", "refused", [[
local function use(read)
	--: is(read, Function({}, { String, Nil }, { Nil, Number }))
	--: returns(Number)
	local content, why = read()
	return content and #content or why
end
local function maybe()
	--: returns(Optional(String), Optional(Number))
	return nil, nil
end
return use(maybe) + 1]] },
{ "100 several where one list is asked for", "passes", [[
local function use(read)
	--: is(read, Function({}, { Optional(String), Optional(Number) }))
	--: returns(Number)
	local content, why = read()
	return (content and #content or 0) + (why or 0)
end
local function read()
	--: returns(String, Nil)
	--: returns(Nil, Number)
	return nil, 5
end
assert(use(read) == 5)]] },
{ "100 one list isn't linked", "refused", [[
local function use(read)
	--: is(read, Function({}, { Optional(String), Optional(Number) }))
	local content, why = read()
	if not content then return why + 1 end
end
use(function() return nil, nil end)]] },
{ "100 other lines", "refused", [[
local function use(read)
	--: is(read, Function({}, { String, Nil }, { Nil, Number }))
	--: returns()
end
local function read()
	--: returns(String, Nil)
	--: returns(Nil, String)
	return nil, "why"
end
use(read)]] },
{ "100 fewer lines, in another order", "passes", [[
local function use(read)
	--: is(read, Function({}, { "a", Number }, { "b", String }, { "c", Nil }))
	--: returns(Number)
	local kind, value = read()
	if kind == "a" then return 1 end
	return 2
end
local function read()
	--: returns("c", Nil)
	--: returns("a", Number)
	return "a", 5
end
assert(use(read) == 1)]] },
{ "100 a function without returns where several are asked for", "refused", [[
local function use(read)
	--: is(read, Function({ Number }, { String, Nil }, { Nil, Number }))
	--: returns(Number)
	local content, why = read(1)
	return content and #content or why
end
local function read(way)
	if way == 1 then return nil, nil end
	return "a", 5
end
return use(read) + 1]] },
{ "100 a function that is written there", "refused", [[
local function use(read)
	--: is(read, Function({ Number }, { String, Nil }, { Nil, Number }))
	--: returns(Number)
	local content, why = read(1)
	return content and #content or why
end
use(function(way) return nil, way end)
use(function(way) return nil, nil end)
use(function(way) if way == 1 then return "a", nil end end)
use(function(way) return "a" end)]] },
{ "100 a letter for one of the results", "passes", [[
local function wait(read)
	--: is(read, Function({}, { T, Nil }, { Nil, String }))
	--: returns(T, Nil); returns(Nil, String)
	local value, why = read()
	if why then return nil, why end
	return value, nil
end
local function read()
	--: returns(Number, Nil); returns(Nil, String)
	return 5, nil
end
local value, why = wait(read)
if why then error(why) end
assert(value + 1 == 6)]] },
{ "100 a letter that is nil", "refused", [[
local function wait(read)
	--: is(read, Function({}, { T, Nil }, { Nil, String }))
	--: returns(T, Nil); returns(Nil, String)
	return read()
end
local function read()
	--: returns(Optional(Number), Nil); returns(Nil, String)
	return nil, nil
end
local value, why = wait(read)
if not why then return value + 1 end]] },
{ "100 a declared function type", "passes", [[
--: Read = Function({ String }, { String, Nil }, { Nil, Number })
--: Told = { read = Read }
local function use(read)
	--: is(read, Read)
	--: returns(Number)
	local content, why = read("a")
	if content then return #content end
	return why
end
local told = { read = function(name) return nil, #name end } --: is(told, Told)
assert(use(told.read) == 1 and use(function(name) return name, nil end) == 1)]] },
{ "100 extends between functions that return in several ways", "refused", [[
--: One = Function({}, { String, Nil })
--: Two = Function({}, { String, Nil }, { Nil, Number })
--: extends(Two, One)]] },
{ "100 a method that returns in several ways", "passes", [[
--: Finder = { find = Method({ String }, { String, Nil }, { Nil, Number }) }
local C = {}
C.__index = C
function C:find(name)
	--: is(name, String)
	--: returns(String, Nil); returns(Nil, Number)
	if name == "a" then return "content", nil end
	return nil, 404
end
--: extends(C, Finder)
local function use(finder, name)
	--: is(finder, Finder); is(name, String)
	--: returns(Number)
	local content, why = finder:find(name)
	if why then return why end
	return #content
end
local made = setmetatable({}, C)
assert(use(made, "a") == 7 and use(made, "b") == 404)]] },
{ "100 is_function with several lists", "passes", [[
local function one()
	--: returns(String, Nil)
	return "a", nil
end
local function other(way)
	--: is(way, Number)
	--: returns(Nil, Number)
	return nil, way
end
local read = tostring(1) == "2" and one or other --: is_function(read, { Number }, { String, Nil }, { Nil, Number })
local content, why = read(1)
assert(content or why + 1 == 2)]] },
{ "100 lists that can't be told apart", "refused", [[
--: One = Function({}, { String, Nil }, { Optional(String), Nil })
--: Two = Function({}, { String, Nil }, { Nil })
--: Three = Function({}, { String, Nil }, { Nil, Rest(String) })
--: Four = Function({}, {}, {})
--: Five = Function({})
--: Six = { read = Method({}) }]] },
{ "100 in a list that others can change", "refused", [[
local function always()
	--: returns(String, Nil)
	return "a", nil
end
local made = { always } --: is(made, List(Function({}, { String, Nil })))
local two = made --: is(two, List(Function({}, { String, Nil }, { Nil, Number })))
two[1] = function() return nil, 5 end
local content = made[1]()
return content:upper()]] },
{ "100 a function of another file that returns in several ways", "passes", { main = [[
local folders = require("folders")
local folder = folders.new()
local content, why = folder.read("b")
if content then error("there") end
assert(why + 1 == 405)]],
folders = [[
--: Folder = { read = Function({ String }, { String, Nil }, { Nil, Number }) }
local folders = {}
function folders.new()
	--: returns(Folder)
	return { read = function(name)
		if name == "a" then return "content", nil end
		return nil, 404
	end }
end
return folders]] } },
{ "100 a function whose type isn't known yet", "refused", [[
local function use(read)
	local content, why = read()
	if content then return 0 end
	return why + 1
end
local function read()
	--: returns(String, Nil); returns(Nil, Number)
	return nil, 5
end
return use(read)]] },
{ "101 the results of pcall, linked", "passes", [[
local worked, text = pcall(function() return 5 end)
if worked then return text + 1 end
return text:upper()]] },
{ "101 the result of pcall without a test", "refused", [[
local worked, number = pcall(function() return 5 end)
return number + 1]] },
{ "101 the message of pcall as a result", "refused", [[
local worked, number = pcall(function() if #"a" == 1 then error("a", 0) end return 5 end)
if not worked then return number + 1 end
return number]] },
{ "101 the first result of pcall in a local that is assigned again", "refused", [[
local worked, number = pcall(function() if #"a" == 1 then error("a", 0) end return 5 end)
worked = true
if worked then return number + 1 end
return 1]] },
{ "101 the results of two calls of pcall", "refused", [[
local worked, number = pcall(function() return 5 end)
local other, text = pcall(function() if #"a" == 1 then error("a", 0) end return 5 end)
if worked then return number + text end
return other]] },
{ "101 pcall of a function that can give nil", "refused", [[
local worked, text = pcall(function() if #"a" == 1 then return nil end return "a" end)
if worked then return text:upper() end
return 1]] },
{ "101 pcall handed on", "passes", [[
local function try(f) --: is(f, Function({}, { Number }))
	--: returns(True, Number); returns(False, LuaErrorMessage)
	return pcall(f)
end
local worked, number = try(function() return 5 end)
if worked then return number + 1 end
return number:upper()]] },
{ "101 a String as the message of an error", "refused", [[
local function log(message) --: is(message, LuaErrorMessage)
end
log("a")]] },
{ "101 the message of an error as a String", "passes", [[
local worked, why = pcall(function() error("a", 0) end)
if not worked then error(why, 0) end
return why]] },
{ "101 an error that isn't a text", "refused", [[
local worked, why = pcall(function() error({ why = "a" }) end)
if not worked then return why:upper() end
return 1]] },
{ "101 an error without a message", "refused", [[
local worked, why = pcall(function() error() end)
if not worked then return why:upper() end
return 1]] },
{ "101 assert with a message that can be nil", "refused", [[
local why = nil --: is(why, Optional(String))
local worked, message = pcall(function() assert(#"a" == 2, why) end)
if not worked then return message:upper() end
return 1]] },
{ "101 assert with a message from a call that can be nil", "refused", [[
local function f() return nil, nil end
local worked, message = pcall(function() assert(f()) end)
if not worked then return message:upper() end
return 1]] },
{ "101 assert with a table as its message", "refused", [[
local worked, message = pcall(function() assert(#"a" == 2, {}) end)
if not worked then return message:upper() end
return 1]] },
{ "101 assert with a Number as its message", "passes", [[
local worked, message = pcall(function() assert(#"a" == 2, 5) end)
if not worked then return message:upper() end
return 1]] },
{ "101 True and False", "refused", [[
local function f(x) --: is(x, True)
end
f(true)
f(false)]] },
{ "101 a Boolean where it has to be True", "refused", [[
local function f(x, y) --: is(x, True); is(y, Boolean)
	f(y, y)
end
f(true, true)]] },
{ "102 interface with a type parameter: specific", "passes", with_repository([==[
local songs = r.memory_repository("s") --: is(songs, r.Repository(Song))
songs.add({ name = "a" })
local s = songs.get(1)
return s and s.name:upper()]==]) },
{ "102 interface with a type parameter: inferred", "passes", with_repository([==[
local songs = r.memory_repository("s")
songs.add({ name = "a" })
local s = songs.get(1)
return s and s.name:upper()]==]) },
{ "102 interface with a type parameter: wrong add", "refused", with_repository([==[
local songs = r.memory_repository("s") --: is(songs, r.Repository(Song))
local film = { title = "x" } --: is(film, Film)
songs.add(film)]==]) },
{ "102 interface with a type parameter: wrong read", "refused", with_repository([==[
local songs = r.memory_repository("s") --: is(songs, r.Repository(Song))
songs.add({ name = "a" })
local s = songs.get(1)
return s and s.title:upper()]==]) },
{ "102 interface with a type parameter: inferred mix", "refused", with_repository([==[
local songs = r.memory_repository("s")
songs.add(1)
songs.add("a")
local s = songs.get(1)
return s and s + 1]==]) },
{ "102 interface with a type parameter: missing nil check", "refused", with_repository([==[
local songs = r.memory_repository("s") --: is(songs, r.Repository(Song))
return songs.get(1).name:upper()]==]) },
{ "102 interface with a type parameter: nominal", "refused", { repo = REPOSITORY, main = USES_REPOSITORY .. [==[
local Other = {} --: is_interface(Other(T))
function Other.add(item)
	--: is(item, T)
	--: returns(Number)
end
local function use(o)
	--: is(o, Other(Song))
	--: returns(Number)
	return o.add({ name = "a" })
end
local songs = r.memory_repository("s") --: is(songs, r.Repository(Song))
use(songs)
return Other]==] } },
{ "102 interface with a type parameter: generic function", "passes", with_repository([==[
local function copy(from, to)
	--: is(from, r.Repository(T)); is(to, r.Repository(T))
	--: returns()
	local one = from.get(1)
	if one then to.add(one) end
	to.first = from.first
end
local a = r.memory_repository("a") --: is(a, r.Repository(Song))
local b = r.memory_repository("b") --: is(b, r.Repository(Song))
copy(a, b)
return b]==]) },
{ "102 interface with a type parameter: generic function mismatch", "refused", with_repository([==[
local function copy(from, to)
	--: is(from, r.Repository(T)); is(to, r.Repository(T))
	--: returns()
	local one = from.get(1)
	if one then to.add(one) end
end
local a = r.memory_repository("a") --: is(a, r.Repository(Song))
local b = r.memory_repository("b") --: is(b, r.Repository(Film))
copy(a, b)]==]) },
{ "102 interface with a type parameter: generic function body: wrong T", "refused", with_repository([==[
local function put(to)
	--: is(to, r.Repository(T))
	--: returns()
	to.add(1)
end
return put]==]) },
{ "102 interface with a type parameter: generic function body: two Ts", "refused", with_repository([==[
local function copy(from, to)
	--: is(from, r.Repository(T)); is(to, r.Repository(T2))
	--: returns()
	local one = from.get(1)
	if one then to.add(one) end
end
return copy]==]) },
{ "102 interface with a type parameter: literal implementation", "passes", with_repository([==[
local items = {} --: is(items, List(Song))
local songs = { label = "x", first = nil, add = function(item) items[#items+1] = item return 1 end, get = function(id) return items[id] end } --: is(songs, r.Repository(Song))
songs.add({ name = "a" })
local s = songs.get(1)
return s and s.name:upper()]==]) },
{ "102 interface with a type parameter: literal implementation wrong", "refused", with_repository([==[
local songs = { label = "x", first = nil, add = function(item) return item.title:len() end, get = function(id) return nil end } --: is(songs, r.Repository(Song))
return songs]==]) },
{ "102 interface with a type parameter: invariance", "refused", { repo = REPOSITORY, main = USES_REPOSITORY .. [==[
--: Animal = { name = String }
--: Dog = { name = String, age = Number }
--: extends(Dog, Animal)
local function add_animal(to)
	--: is(to, r.Repository(Animal))
	--: returns()
	to.add({ name = "Tom" })
end
local dogs = r.memory_repository("d") --: is(dogs, r.Repository(Dog))
add_animal(dogs)
local d = dogs.get(1)
return d and d.age + 1]==] } },
{ "102 interface with a type parameter: without argument", "refused", with_repository([==[
local songs = r.memory_repository("s") --: is(songs, r.Repository)
return songs]==]) },
{ "102 interface with a type parameter: extends specific", "passes", with_repository([==[
local Songs = {} --: is_interface(Songs); extends(Songs, r.Repository(Song))
function Songs.add(item)
	--: is(item, Song)
	--: returns(Number)
end
function Songs.get(id)
	--: is(id, Number)
	--: returns(Optional(Song))
end
Songs.label = {} --: is_interface_field(Songs.label, String)
Songs.first = {} --: is_interface_field(Songs.first, Optional(Song))
local function use(repo)
	--: is(repo, r.Repository(T))
	--: returns(Optional(T))
	return repo.get(1)
end
local function go(songs)
	--: is(songs, Songs)
	--: returns(String)
	local s = use(songs)
	return s and s.name:upper() or ""
end
return { Songs = Songs, go = go }]==]) },
{ "102 interface with a type parameter: extends specific wrong member", "refused", with_repository([==[
local Songs = {} --: is_interface(Songs); extends(Songs, r.Repository(Song))
function Songs.add(item)
	--: is(item, Film)
	--: returns(Number)
end
function Songs.get(id)
	--: is(id, Number)
	--: returns(Optional(Song))
end
Songs.label = {} --: is_interface_field(Songs.label, String)
Songs.first = {} --: is_interface_field(Songs.first, Optional(Song))
return Songs]==]) },
{ "102 interface with a type parameter: class", "passes", with_repository([==[
local Songs = {}
Songs.__index = Songs
function Songs:add(item)
	--: is(item, Song)
	self.last = item
	return 1
end
local function make()
	local songs = setmetatable({ last = nil }, Songs)
	return { label = "x", first = nil, add = function(item) --: is(item, Song)
		return songs:add(item) end, get = function(id) return songs.last end }
end
local repo = make() --: is(repo, r.Repository(Song))
return repo]==]) },
with_store("a shared member with the argument of extends", "passes", [==[
local Songs = {} --: is_interface(Songs); extends(Songs, Store(Song))
Songs.put = Store.put
Songs.take = Store.take
local list = {} --: is(list, List(Song))
local songs = { put = function(item) list[#list + 1] = item end, take = function() return list[1] end } --: is(songs, Songs)
songs.put({ name = "a" })
local song = songs.take()
return song and song.name:upper()]==]),
with_store("a shared member keeps the argument", "refused", [==[
local Songs = {} --: is_interface(Songs); extends(Songs, Store(Song))
Songs.put = Store.put
Songs.take = Store.take
local function add(songs)
	--: is(songs, Songs)
	--: returns()
	songs.put({ title = "x" })
end
return add]==]),
with_store("a shared member over another interface, with other letters", "refused", [==[
local Lists = {} --: is_interface(Lists(U)); extends(Lists(T2), Store(List(T2)))
Lists.put = Store.put
Lists.take = Store.take
local SongLists = {} --: is_interface(SongLists); extends(SongLists, Lists(Song))
SongLists.put = Store.put
SongLists.take = Lists.take
local function use(lists)
	--: is(lists, SongLists)
	--: returns()
	local first = lists.take()
	if first and first[1] then lists.put({ first[1].title }) end
end
return use]==]),
with_store("a shared member over another interface", "passes", [==[
local Lists = {} --: is_interface(Lists(U)); extends(Lists(T2), Store(List(T2)))
Lists.put = Store.put
Lists.take = Store.take
local SongLists = {} --: is_interface(SongLists); extends(SongLists, Lists(Song))
SongLists.put = Store.put
SongLists.take = Lists.take
local function use(lists)
	--: is(lists, SongLists)
	--: returns()
	local first = lists.take()
	if first and first[1] then lists.put({ first[1] }) end
end
return use]==]),
with_store("a shared member without extends", "refused", [==[
local Songs = {} --: is_interface(Songs)
Songs.put = Store.put
return Songs]==]),
with_store("the extended interface has the argument that extends says", "refused", [==[
local Songs = {} --: is_interface(Songs); extends(Songs, Store(Song))
function Songs.put(item)
	--: is(item, Song)
	--: returns()
end
function Songs.take()
	--: returns(Optional(Film))
end
return Songs]==]),
with_store("a letter that isn't a parameter", "refused", [==[
local Other = {} --: is_interface(Other(T))
function Other.put(item)
	--: is(item, U)
	--: returns()
end
return Other]==]),
with_store("a parameter that is also a type", "refused", [==[
--: T = { name = String }
local Other = {} --: is_interface(Other(T))
function Other.put(item)
	--: is(item, T)
	--: returns()
end
return Other]==]),
with_store("a parameter that is also a local", "refused", [==[
local U = 1
local Other = {} --: is_interface(Other(U))
function Other.put(item)
	--: is(item, U)
	--: returns()
end
return Other]==]),
with_store("a parameter that isn't a letter", "refused", [==[
local Other = {} --: is_interface(Other(Song))
return Other]==]),
with_store("a parameter twice", "refused", [==[
local Other = {} --: is_interface(Other(T, T))
return Other]==]),
with_store("nothing in the parentheses", "refused", [==[
local Other = {} --: is_interface(Other())
return Other]==]),
with_store("growing parameters", "refused", [==[
local Tree = {} --: is_interface(Tree(T))
function Tree.deeper()
	--: returns(Optional(Tree(List(T))))
end
return Tree]==]),
with_store("one that refers to itself", "refused", [==[
local Tree = {} --: is_interface(Tree(T))
function Tree.child()
	--: returns(Optional(Tree(T)))
end
function Tree.value()
	--: returns(T)
end
local function deep(tree)
	--: is(tree, Tree(Song))
	--: returns(String)
	local child = tree.child()
	return child and child.value().title or ""
end
return deep]==]),
with_store("two that name each other", "refused", [==[
local A = {} --: is_interface(A(T))
function A.other()
	--: returns(B(T))
end
local B = {} --: is_interface(B(T))
function B.other()
	--: returns(A(T))
end
function B.value()
	--: returns(T)
end
local function use(a)
	--: is(a, A(Song))
	--: returns(String)
	return a.other().other().other().value().title
end
return use]==]),
with_store("assigning a member through a more general argument", "refused", [==[
--: Named = { name = String }
--: extends(Song, Named)
local function replace(store)
	--: is(store, Store(Named))
	--: returns()
	store.take = function() return nil end
end
local songs = { put = function(item) local _ = item.name end, take = function() return { name = "a" } end } --: is(songs, Store(Song))
replace(songs)]==]),
with_store("the type parameter of the caller is kept", "refused", [==[
local function swap(store, other)
	--: is(store, Store(T)); is(other, T)
	--: returns(Optional(T))
	store.put(other)
	return store.take()
end
local songs = { put = function(item) local _ = item.name end, take = function() return nil end } --: is(songs, Store(Song))
local film = { title = "x" } --: is(film, Film)
return swap(songs, film)]==]),
with_store("a class that implements it", "refused", [==[
local Films = {}
Films.__index = Films
function Films:put(item)
	--: is(item, Film)
	--: returns()
	local _ = item.title
end
local films = setmetatable({}, Films)
local store = { put = function(item) --: is(item, Song)
	films:put(item) end, take = function() return nil end } --: is(store, Store(Song))
return store]==]),
with_store("a value of a type parameter doesn't leave its call", "refused", [==[
local last = { value = nil }
local function keep(store)
	--: is(store, Store(T))
	--: returns()
	last.value = store.take()
end
local songs = { put = function(item) local _ = item.name end, take = function() return { name = "a" } end } --: is(songs, Store(Song))
keep(songs)
return last.value and last.value.title:upper()]==]),
{ "102 interface with a type parameter: an exported object without a stated argument takes nothing from two users", "refused", { stores = STORES_MODULE, shared = SHARED_STORE_MODULE,
	first = [==[
local shared = require("shared")
shared.shared.put(1)
return {}]==],
	main = [==[
local shared = require("shared")
require("first")
local text = shared.shared.take()
return text and text:upper()]==] } },
{ "102 interface with a type parameter: an exported object keeps the argument of its own file", "refused", { stores = STORES_MODULE, shared = [==[
local stores = require("stores")
local M = {}
M.shared = stores.memory()
M.shared.put(1)
return M
]==], main = [==[
local shared = require("shared")
shared.shared.put("a")
local text = shared.shared.take()
return text and text:upper()]==] } },
{ "102 interface with a type parameter: one object isn't used with two arguments", "refused", { stores = STORES_MODULE, main = [==[
local stores = require("stores")
local store = stores.memory()
local function texts()
	--: returns(String)
	local text = store.take()
	return text and text:upper() or ""
end
store.put(1)
return texts()]==] } },
{ "102 interface with a type parameter: two objects have their own arguments", "passes", { stores = STORES_MODULE, main = [==[
local stores = require("stores")
local numbers = stores.memory()
local texts = stores.memory()
numbers.put(1)
texts.put("a")
local number, text = numbers.take(), texts.take()
return (number and number + 1 or 0) + (text and #text:upper() or 0)]==] } },
}
