-- Programs with what the type checker says about them: { name, outcome, source, files? }.
--   outcome: "passes"; "fails: " and a part of the error it ends with; "refused: " and a part of a message; or
--     "one error: " and a part of its message, if there may be no other
--   files: the sources of other files, by the name to require them by
-- The names are those of docs/types.md: "12" its section with examples, "1/" and "2/" the programs of the two reviews.
-- Most of them have their types written, as they are about the translation. Those about section 5 are at the end.
return {
-- Section 12 ---------------------------------------------------------------------------------------------------------
{ "12 longest", "passes", [[
--: Song = { name = String, seconds = Number }
local function longest(songs)
	--: is(songs, List(Song))
	local best
	for _, song in ipairs(songs) do
		if not best or song.seconds > best.seconds then best = song end
	end
	return best
end
return longest({ { name = "a", seconds = 1 }, { name = "b", seconds = 3 }, { name = "c", seconds = 2 } }), longest({})]] },
{ "12 longest, unwritten", "passes", [[
--: Song = { name = String, seconds = Number }
local function longest(songs)
	local best
	for _, song in ipairs(songs) do
		if not best or song.seconds > best.seconds then best = song end
	end
	return best
end
return longest]] },
{ "12 describe", "passes", [[
--: KeyEvent = { type = "key", key = String }
--: ScrollEvent = { type = "scroll", dy = Number }
--: Event = OneOf(KeyEvent, ScrollEvent)
local function describe(event)
	--: is(event, Event)
	if event.type == "key" then return event.key else return "scrolled " .. event.dy end
end
return describe({ type = "key", key = "a" }), describe({ type = "scroll", dy = 2 })]] },
{ "12 Queue", "passes", [[
--: Song = { name = String, seconds = Number }
--: Songs = { items = List(Song) }
local Queue = {}
Queue.__index = Queue
--: extends(Queue, Songs)
function Queue:push(item)
	--: is(item, Song)
	self.items[#self.items + 1] = item
end
local function new() return setmetatable({ items = {} }, Queue) end
local queue = new()
queue:push({ name = "Intro", seconds = 61 })
return queue]] },
{ "12 Queue, unwritten", "passes", [[
--: Song = { name = String, seconds = Number }
local Queue = {}
Queue.__index = Queue
function Queue:push(item)
	--: is(item, Song)
	self.items[#self.items + 1] = item
end
local function new() return setmetatable({ items = {} }, Queue) end
local queue = new()
queue:push({ name = "Intro", seconds = 61 })
return queue]] },
{ "12 patch", "refused: 'close' of M can't be assigned", [[
local M = {}
function M.close(fd) --: is(fd, Number)
end
local function patch(api)
	--: is(api, M)
	api.close = function(fd) end
end
return patch]] },
{ "12 pair", "refused: 'string.match' gives as many results as there are captures", [[
local function pair(line) --: is(line, String)
	return line:match("(%a+)=(%a+)")
end
return pair("a=b")]] },
{ "12 pool", "refused: 'draw' takes a Buffer, but 'pool.front' may be nil, though it was tested", [[
--: Buffer = { size = Number }
--: Pool = { front = Optional(Buffer) }
local function draw(buffer) --: is(buffer, Buffer)
end
local pool = { front = { size = 1 } } --: is(pool, Pool)
if pool.front then draw(pool.front) end]] },
{ "12 later", "refused: 'name' may be nil when this function runs", [[
local names = { "a", "b" } --: is(names, List(String))
local name = names[1]
local kept
if name then
	kept = function() return name:upper() end
	name = names[2]
end
return kept]] },
{ "12 play", "refused: 'play' takes a Song, but 'song' isn't one", [[
--: Song = { name = String }
local function play(song) --: is(song, Song)
end
local song = {}
song.name = "Intro"
play(song)]] },
{ "12 why", "refused: 'why' may be nil", [[
local function load(path) --: is(path, String)
	if path == "" then return nil, "no path" end
	return path
end
local value, why = load("a")
if not value then return "cannot load: " .. why end
return value]] },
{ "12 title", "refused: 'x' could be a Gun, a Named or a Song", [[
local M = {}
--: Song = { name = String }
--: Gun = { name = String, range = Number }
--: Named = { name = String }
--: extends(Song, Named)
--: extends(Gun, Named)
function M.title(x) return x.name end
return M]] },
{ "12 press", "refused: not every case is handled", [[
--: KeyEvent = { type = "key", key = String }
--: ScrollEvent = { type = "scroll", dy = Number }
local function press(event) --: is(event, KeyEvent)
end
local function handle(event) --: is(event, OneOf(KeyEvent, ScrollEvent))
	if event.type == "key" then press(event) end
end
return handle]] },
-- The first review ---------------------------------------------------------------------------------------------------
{ "1/01", "refused: 's' may be nil when this function runs", [[
local names = { "a" } --: is(names, List(String))
local s = names[1]
if s then
	local f = function() return s:upper() end
	s = names[2]
	return f()
end]] },
{ "1/02", "refused: this Song has no 'name'", [[
--: Song = { name = String }
--: Box = { song = Song }
local function show(box) --: is(box, Box)
	return box.song.name:upper()
end
local song = {} --: is(song, Song)
local box = { song = song } --: is(box, Box)
return show(box)]] },
{ "1/02b", "refused: this Song has no 'name'", [[
--: Song = { name = String }
local songs, song = {}, {} --: is(songs, List(Song)) is(song, Song)
songs[#songs + 1] = song
for _, s in ipairs(songs) do s.name = s.name:upper() end]] },
{ "1/02c", "refused: this Song has no 'name'", [[
--: Song = { name = String }
--: Box = { song = Song }
local box = { song = {} } --: is(box, Box)
box.song.name = "x"]] },
{ "1/03", "refused: this Song has no 'name'", [[
--: Song = { name = String }
--: Box = { song = Optional(Song) }
local a = {} --: is(a, Box)
local c = a
local s = {} --: is(s, Song)
c.song = s]] },
{ "1/04", "refused: 'xs[1] and \"yes\"' would be an Optional(Boolean) or a String here", [[
local function has(xs) --: is(xs, List(Boolean))
	return xs[1] and "yes"
end
return has({ false })]] },
{ "1/04 a String", "passes", [[
local function has(xs) --: is(xs, List(String))
	return xs[1] and "yes"
end
return has({ "a" }), has({})]] },
{ "1/04 generic", "refused: nothing says whether 'anys' is a list", [[
local function has(anys) return anys[1] and "yes" end
return has]] },
{ "1/04b", "refused: 'Anything' is not declared", [[
--: Slot = { value = Optional(Anything) }
local slot = { value = false } --: is(slot, Slot)]] },
{ "1/04c", "refused: 'why' may be nil", [[
local function pick(ok, x) --: is(ok, Boolean) is(x, Boolean)
	if ok then return x end
	return nil, "refused"
end
local v, why = pick(true, false)
if not v then return why:upper() end]] },
{ "1/05", "refused: names that start with '__'", [[
local Node = {}
Node.__index = Node
--: Nodes = { next = Optional(Node), id = Number }
--: extends(Node, Nodes)
function Node.__eq(a, b) a.next = nil; return a.id == b.id end
return setmetatable({ id = 1 }, Node)]] },
{ "1/05b", "refused: names that start with '__'", [[
local Node = {}
Node.__index = Node
function Node.__newindex(t, k, v) end
return setmetatable({ id = 1 }, Node)]] },
{ "1/06", "refused: names that start with '__'", [[
local Cell = {}
Cell.__index = Cell
Cell.__mode = "v"
return setmetatable({ song = 1 }, Cell)]] },
{ "1/07", "refused: is only made by 'setmetatable'", [[
--: Items = { items = List(String) }
local Queue = {}
Queue.__index = Queue
--: extends(Queue, Items)
function Queue:push(item) --: is(item, String)
	self.items[#self.items + 1] = item
end
local function add(q, song) --: is(q, Queue) is(song, String)
	q:push(song)
end
add(setmetatable({ items = {} }, Queue), "a")
add({ items = {} }, "b")]] },
{ "1/07b", "refused: 'Queue' is no class: a class is 'local C = {}', directly followed by 'C.__index = C'", [[
local Queue = {}
function Queue:size() return 1 end
return setmetatable({ items = 1 }, Queue)]] },
{ "1/07c", "refused: takes a new table literal and a class", [[
local A = {}
A.__index = A
local B = {}
B.__index = B
function A:one() return self.n end
function B:two() return self.n end
local a = setmetatable({ n = 1 }, A)
local b = setmetatable(a, B)
return b]] },
{ "1/07c, set together", "refused: 'A' is no class: a class is 'local C = {}', directly followed by 'C.__index = C'", [[
local A, B = {}, {}
A.__index, B.__index = A, B
return setmetatable({ n = 1 }, A)]] },
{ "1/08", "fails: invalid order function", [[
--: N = { n = Number }
local xs = {} --: is(xs, List(N))
for i = 1, 20 do xs[i] = { n = 1 } end
table.sort(xs, function(a, b) return a.n <= b.n end)]] },
{ "1/08b", "passes", [[
local xs = { 3, 1 } --: is(xs, List(Number))
xs[4] = 2
local done, why = attempt(function() table.sort(xs, function(a, b) return a < b end) return true end)
return done, why]] },
{ "1/08d", "passes", [[
local xs = { 1, 1, 1 } --: is(xs, List(Number))
table.sort(xs, function(a, b) return a <= b end)
return xs]] },
{ "1/09", "refused: nothing is known about '...'", [[
local function up(s) --: is(s, String)
	return s:upper()
end
local function pass(...) return up(...) end
return pass()]] },
{ "1/09b", "refused: nothing is known about '...'", [[
local function first(...) local s = ...; return s:upper() end
return first]] },
{ "1/10", "refused: 'a.b.c' may be nil, though it was tested", [[
--: C = { d = Number }
--: B = { c = Optional(C) }
--: A = { b = B }
local a = { b = { c = { d = 1 } } } --: is(a, A)
if a.b.c then a.b = {}; return a.b.c.d end]] },
{ "1/11", "refused: 'm.a' may be nil, though it was tested", [[
local m = { a = "x" } --: is(m, Map(String, String))
local k = "a"
if m.a then m[k] = nil; return m.a:upper() end]] },
{ "1/12", "refused: 'a.x' may be nil, though it was tested", [[
--: Y = { y = Number }
--: X = { x = Optional(Y) }
local a = { x = { y = 1 } } --: is(a, X)
local n = 0
local function step() n = n + 1; if n == 2 then a.x = nil end; if n < 3 then return n end end
local sum = 0
if a.x then for _ in step do sum = sum + a.x.y end end]] },
{ "1/13", "refused: 'id' takes a Number, but \"a\" is a String", [[
local id = function(x) --: is(x, Number)
	return x
end
local function set() id = function(x) return x + 1 end end
set()
return id("a")]] },
{ "1/14", "refused: names that start with '__'", [[
local C = {}
C.__index = C
C.__tostring = function() return nil end
return tostring(setmetatable({}, C))]] },
{ "1/15", "refused: this Song has no 'name'", [[
--: Song = { name = String }
local t = { name = "a" } --: is(t, Song)
local f = function() return t.name:upper() end
t = {}
return f()]] },
{ "1/16", "refused: 'pcall' is refused", [[return pcall(function() return 1 end)]] },
{ "1/17 removed while looping", "passes", [[
local xs = { 1, 2, 3, 4, 5, 6 } --: is(xs, List(Number))
local seen = 0
for i, x in ipairs(xs) do seen = seen + x; table.remove(xs, 1) end
return seen, xs]] },
{ "1/18", "refused: 'select' is refused", [[return select(-1, 1, 2)]] },
{ "1/19", "refused: 'Queue' is a class, which isn't a value: only its instances are", [[
local Queue = {}
Queue.__index = Queue
function Queue:size() return 1 end
return Queue:size()]] },
{ "1/19 callback", "refused: 'b' may be nil", [[
return (("a"):gsub("a", function(a, b) return b:upper() end))]] },
{ "1/20", "passes", [[
--: Named = { name = String }
--: Song = { name = String, seconds = Number }
--: Gun = { name = String, range = Number }
--: extends(Song, Named) extends(Gun, Named)
local shown = "" 
local function show(x) --: is(x, Named)
	shown = shown .. x.name
end
local function pick(u, song, use) --: is(u, Gun) is(song, Song) is(use, Boolean)
	local v = song --: is(v, Named)
	if use then v = u end
	show(v)
	return u.range
end
return pick({ name = "g", range = 3 }, { name = "s", seconds = 1 }, true), shown]] },
{ "1/W(W)", "refused: has to be the name of a type or of a shorthand", [[
--: local function W(x) x(x)(x) end
--: W(W)]] },
{ "1/a parameter that is called", "refused: 'x' is no type and no shorthand", [[
--: local function W(x) x(x) end
--: W(W)]] },
{ "1/a list in itself", "refused: a value in this table is a Number, but 'x' is a List(Number)", [[
local x = { [1] = 1 } --: is(x, List(Number))
for i = 1, 3 do
	local y = { [i] = x }
	x = y
end
return x]] },
-- The second review --------------------------------------------------------------------------------------------------
{ "2/01", "refused: 'patch' takes an Api, but 'M' isn't one", [[
--: Api = { id = Function({ Number }, { Number }) }
local M = {}
function M.id(x) --: is(x, Number)
	return x
end
local function patch(api) --: is(api, Api)
	api.id = function(x) return x + 1 end
end
patch(M)
return M.id(1)]] },
{ "2/01b", "refused: 'off' takes an Api, but 'M' isn't one", [[
--: Api = { close = Optional(Function({}, {})) }
local M = {}
function M.close() end
local function off(api) --: is(api, Api)
	api.close = nil
end
off(M)
M.close()]] },
{ "2/01c", "refused: 'C' is a class, which isn't a value: only its instances are", [[
--: Api = { twice = Function({ Number }, { Number }) }
local C = {}
C.__index = C
function C.twice(x) --: is(x, Number)
	return x
end
local function patch(api) --: is(api, Api)
	api.twice = function(x) return x * 2 end
end
patch(C)]] },
{ "2/01d", "refused: 'N' is written as an Api, but 'M' isn't one", [[
--: Api = { id = Function({ Number }, { Number }) }
local M = {}
function M.id(x) --: is(x, Number)
	return x
end
local N = M --: is(N, Api)
N.id = function(x) return x + 1 end]] },
{ "2/01d without a type", "refused: 'N.id' can only be defined once, in the block of its table and by its first name", [[
local M = {}
function M.id(x) --: is(x, Number)
	return x
end
local N = M
N.id = function(x) return x end]] },
{ "2/mod", "refused: 'p.patch' takes an Api, but 'ids' isn't one", [[
local ids, p = require("ids"), require("patch")
p.patch(ids)
return ids.id(1)]], {
	ids = "local M = {}\nfunction M.id(x) --: is(x, Number)\nreturn x end\nreturn M",
	patch = "--: Api = { id = Function({ Number }, { Number }) }\nlocal P = {}\nfunction P.patch(api) --: is(api, Api)\n"
		.. "api.id = function(x) return x + 1 end end\nreturn P" } },
{ "2/02", "refused: 'limit' is a function of the class Stream and a field", [[
local Stream = {}
Stream.__index = Stream
function Stream.limit(n) --: is(n, Number)
	return n * 2
end
function Stream:cap(n) --: is(n, Number)
	self.limit = n
end
return setmetatable({}, Stream)]] },
{ "2/14", "refused: 'title' is a function of the class W and a field", [[
--: Window = { title = Optional(String) }
local W = {}
W.__index = W
--: extends(W, Window)
function W.title(s) --: is(s, String)
	return s
end
return setmetatable({}, W)]] },
{ "2/03", "refused: has to be set directly after", [[
local C = {}
function C:name() return "c" end
local c = setmetatable({}, C)
C.__index = C]] },
{ "2/04", "refused: 'pad' takes a Number second, but 'assert((\"a\"):match(\"a\"), \"no match\")' is a String", [[
local function pad(s, width) --: is(s, String) is(width, Optional(Number))
	if width then return s .. width * 2 end
	return s
end
return pad(assert(("a"):match("a"), "no match"))]] },
{ "2/05", "refused: is captured and assigned, so it is a Song everywhere", [[
--: Named = { name = String }
--: Song = { name = String, seconds = Number }
--: Gun = { name = String, range = Number }
--: extends(Song, Named) extends(Gun, Named)
local s = { name = "a", seconds = 1 } --: is(s, Song)
local function later() return s.seconds + 1 end
local n = 1
--: is(s, Named)
s = { name = "g", seconds = 3 }
return later()]] },
{ "2/06", "passes", [[
local function box(any)
	local Box = {}
	Box.__index = Box
	function Box:get() return any end
	return setmetatable({}, Box)
end
return box(1):get()]] },
{ "2/07", "passes", [[
local Cell = {}
Cell.__index = Cell
function Cell.new(any) return setmetatable({ v = any }, Cell) end
function Cell:get() return self.v end
return Cell.new("a"):get()]] },
{ "2/08", "refused: Shape has methods, so only a class or a definition table can be one", [[
--: Shape = { side = Number, area = Method({}, { Number }) }
local shape = { side = 2, area = function() return 4 end } --: is(shape, Shape)
return shape:area()]] },
{ "2/09", "refused: OneOf(A, B) has no tag", [[
--: A = { kind = "k", n = Number }
--: B = { kind = String }
--: E = OneOf(A, B)
local function f(e) --: is(e, E)
	if e.kind == "k" then return e.n + 1 else return 0 end
end
return f]] },
{ "2/09 with a tag", "refused: 'e' is an A or a B, and a B has no 'n'", [[
--: A = { type = "a", kind = "k", n = Number }
--: B = { type = "b", kind = String }
--: E = OneOf(A, B)
local function f(e) --: is(e, E)
	if e.kind == "k" then return e.n + 1 else return 0 end
end
return f({ type = "b", kind = "k" })]] },
{ "2/10", "refused: '+' takes Numbers, but 'v' is a String", [[
local M = {}
local cache = {} --: is(cache, Map(String, String))
M.cache = cache
function M.put(k, v) --: is(k, String) is(v, String)
	M.cache[k] = v
end
function M.get(k) --: is(k, String)
	return M.cache[k]
end
M.put("a", "x")
local v = M.get("a")
if v then return v + 1 end]] },
{ "2/11", "refused: 'string.match' gives as many results", [[
local function key(line) --: is(line, String)
	return line:match("(%a+)=(%a+)")
end
return key("a=b")]] },
{ "2/12", "refused: this function would have to give more results than it gives itself", [[
local function count(n) --: is(n, Number)
	if n == 0 then return end
	return n, count(n - 1)
end
return count(3)]] },
{ "2/13", "refused: nothing says whether 'xs' is a list", [[
local xs = { "a", "b" }
return xs[1]:upper()]] },
{ "2/13 as a list", "refused: 'xs[1]' may be nil", [[
local xs = { "a", "b" } --: is(xs, List(String))
return xs[1]:upper()]] },
{ "2/13 as a record", "passes", [[
--: Pair = { String, String }
local xs = { "a", "b" } --: is(xs, Pair)
return xs[1]:upper()]] },
{ "2/W(W) with id", "refused: has to be the name of a type or of a shorthand", [[
--: local function id(x) return x end
--: local function W(x) id(x)(x) end
--: W(W)]] },
{ "2/P6", "refused: unfolds to more than 10000 calls", [[
--: local function P1(x) return Function({ x }, { x }) end
--: local function P2(x) return P1(P1(x)) end
--: local function P3(x) return P2(P2(x)) end
--: local function P4(x) return P3(P3(x)) end
--: local function P5(x) return P4(P4(x)) end
--: local function P6(x) return P5(P5(x)) end
local f --: is(f, Optional(P6(Number)))]] },
{ "2/?. on a ref", "refused: can change between the test and the use", [[
--: X = { f = Number }
local x = { f = 1 } --: is(x, Optional(X))
local function g() x = nil return 1 end
x?.f = g()]] },
-- Where the design was wrong or silent: refused until it says what is right -------------------------------------------
{ "gap: results of ?.", "refused: 'pad' takes a Number second, but 'b' is a String", [[
--: X = { f = Function({}, { Number, String }) }
local x = { f = function() return 1, "two" end } --: is(x, Optional(X))
local function pad(s, width) --: is(s, Number) is(width, Optional(Number))
	if width then return s + width * 2 end
	return s
end
local a, b = x?.f()
return pad(a or 1, b)]] },
{ "results of ?. in a list", "passes", [[
--: X = { f = Function({}, { Number, String }), none = Optional(Function({}, { Number, Number })) }
local x = { f = function() return 1, "two" end } --: is(x, Optional(X))
local a, b = x?.f()
local c, d, e = 0, x?.none?.()
local function first() return x?.f() end
b, c = b, (x?.f())
return a, b, c, d, e, first()]] },
{ "as many values as targets, the last from ?.", "refused: LuaJIT also stores a result of this call in a target before", [[
--: X = { f = Function({}, { Number, String }) }
local x = { f = function() return 1, "two" end } --: is(x, Optional(X))
local a, b = nil, nil --: is(a, Optional(Number)) is(b, Optional(Number))
a, b = 7, x?.f()
return a, b]] },
{ "no results where a value is expected", "refused: a value is needed here, but 'f()' gives none", [[
local function f() end
local a = 1, f()]] },
{ "no results in arguments", "refused: a value is needed here, but 'f()' gives none", [[
local function f() end
local function g(x) --: is(x, Optional(Number))
end
g(f())]] },
{ "no results after another value", "refused: a value is needed here, but 'f()' gives none", [[
local function f() end
local function g() return 1, f() end
return g()]] },
{ "no results handed on", "passes", [[
local function f() end
local function g(x) --: is(x, Boolean)
	if x then return f() end
	return 1
end
return g(true), (g(false))]] },
{ "a name after a computed key", "refused: LuaJIT may store this before what is ahead of it", [[
local k = "x"
local m = { [k] = "a", x = "b" } --: is(m, Map(String, String))
return m]] },
{ "a name before a computed key", "passes", [[
local k = "x"
local m = { x = "b", [k] = "a" } --: is(m, Map(String, String))
return m]] },
{ "gap: constants in a literal", "refused: a table with a computed key can't have values without a key", [[
local k = 1
local xs = { [k] = "a", "b" } --: is(xs, List(String))
return xs]] },
{ "math.log with two arguments", "passes", "return math.log(8, 2), math.log(8), bit.tohex(255), bit.tohex(255, 2)" },
{ "gap: math.log", "refused: 'math.log' takes a Number second, but 'bases[1]' may be nil", [[
local bases = {} --: is(bases, List(Number))
return math.log(8, bases[1])]] },
{ "gap: tostring of no value", "refused: refuses an argument that isn't there", [[
local function f(x) --: is(x, Boolean)
	if x then return 1 end
end
return tostring(f(false))]] },
{ "not all cases", "refused: not every case is handled", [[
--: A = { type = "a", n = Number }
--: B = { type = "b", s = String }
--: C = { type = "c", s = String }
local function f(e) --: is(e, OneOf(A, B, C))
	local seen = ""
	if e.type == "a" then seen = "a" elseif e.type == "b" then seen = e.s end
	return seen
end
return f]] },
{ "all cases, but one only sometimes", "refused: not every case is handled", [[
--: A = { type = "a", n = Number }
--: B = { type = "b", s = String }
local function f(e, x) --: is(e, OneOf(A, B)) is(x, Boolean)
	local seen = ""
	if e.type == "a" then seen = "a" elseif e.type == "b" and x then seen = e.s end
	return seen
end
return f]] },
{ "gap: the last case by elseif", "passes", [[
--: A = { type = "a", n = Number }
--: B = { type = "b", s = String }
local function f(e) --: is(e, OneOf(A, B))
	local seen = ""
	if e.type == "a" then seen = "a" elseif e.type == "b" then seen = e.s end
	return seen
end
return f]] },
-- Types that aren't written -------------------------------------------------------------------------------------------
{ "two names beside a literal", "refused: 't' could be an A or a B", [[
--: A = { a = Optional(Number) }
--: B = { b = Optional(Number) }
local function f(c, a, b) --: is(c, Boolean) is(a, A) is(b, B)
	local t = {}
	local p = c ? a : t
	local q = c ? b : t
	return p, q
end
return f]] },
{ "a field of an unwritten parameter", "passes", [[
--: Song = { name = String, seconds = Number }
local function seconds(x) return x.seconds end
return seconds({ name = "a", seconds = 2 }) + 1]] },
{ "a generic function for two types", "passes", [[
local function same(x) return x end
local a = same(1) + 1
return same("b") .. a]] },
{ "a tag test tells two types apart", "passes", [[
--: A = { type = "a", n = Number }
--: B = { type = "b", s = String }
--: C = { type = "a", m = Number }
--: D = { type = "b", s = String }
--: E = OneOf(A, B)
--: F = OneOf(C, D)
local function f(e)
	if e.type == "a" then return e.n end
	return #e.s
end
return f]] },
{ "a function that gives nil in place of a record", "passes", [[
--: Img = { w = Number }
--: Box = { w = Number, h = Number }
local function fail(msg) return nil, "PNG: " .. msg end
local function f(x) --: is(x, Boolean)
	if x then return fail("a") end
	return { w = 1 }
end
return f(true)]] },
{ "`assert` gives as many as it gets", "passes", [[
local function pair(x) --: is(x, Boolean)
	if x then return 1 end
	return nil, "none"
end
local function both() return assert(pair(true)) end
local a, why = both()
local b, message = assert(pair(true), "m")
return math.sqrt(assert(a)), why, message]] },
{ "`assert` with a message gives two", "refused: 'math.sqrt' takes 1 argument, but gets 2", [[
return math.sqrt(assert(1, "m"))]] },
{ "nothing is said about a table", "refused: nothing says what", [[
--: S = { a = Optional(Number) }
local v = {}
return v]] },
-- One mistake gives one error (section 11) ---------------------------------------------------------------------------
{ "once: a missing argument, used in several functions", "one error: 'width' may be nil", [[
local function half(width) return width / 2 end
local function line(width)
	local all = width + 1
	return all + width * 2 + half(width)
end
return line(1), line()]] },
{ "once: a field that isn't there at first", "one error: 'self.size' may be nil", [[
local Box = {}
Box.__index = Box
function Box:set(size) --: is(size, Number)
	self.size = size
end
function Box:double() return self.size * 2 end
function Box:half()
	local size = self.size
	return size / 2
end
return setmetatable({}, Box):half()]] },
{ "once: reads of one list", "one error: 'xs[1]' may be nil", [[
local function area(xs) --: is(xs, List(Number))
	return xs[1] * xs[2]
end
return area({ 1, 2 })]] },
{ "once: two swapped arguments", "one error: 'pad' takes a String first, but 3 is a Number", [[
local function pad(text, width) --: is(text, String)
	return ("%d"):format(width + 1) .. text:upper()
end
return pad(3, "a")]] },
{ "once: functions with different numbers of parameters", "one error: this function takes 0 parameters, but another one", [[
local actions = {
	first = function() return 0 end,
	second = function() return 1 end,
	third = function(x) return x + 1 end,
}
local function run(name) --: is(name, String)
	local action = actions[name]
	return action and action(1)
end
return run("first")]] },
{ "once: tables without a declared type", "one error: this table has 'x' and 'y', but no type with these is declared", [[
local function here() return { x = 1, y = 2 } end
local function there() return { x = 3, y = 4 } end
return here().x + there().y]] },
{ "once: a local of the wrong type", "one error: 'n' is a Number, which has no 'x'", [[
local function sum(n) --: is(n, Number)
	return n.x + n.x
end
return sum(1)]] },
}
