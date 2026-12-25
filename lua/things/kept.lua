-- What a store has on disk: who said what about which thing, how it was before, and which change did it. It knows nothing of who may see
-- what; that's things.store, the only one that should have this. docs/store.md says what is promised.
--
--   kept.open({ library, memory, path, random, clock }) -> kept, or nil and why
--     library: c.rows; random(count) -> bytes that nobody can guess; clock() -> seconds since 1970
--   Things, fields and programs are numbers in here: kept:find(id), kept:id(thing); kept:name(text) -> number, or nil if it was never used.
--     Source 0 is the person, item 0 a single value, change 0 before everything. Values are written as packed.lua has them
--   kept:change(change, f): what f puts is stored as a whole, or after an error not at all
--   kept:put(thing, field, source, item, value): value nil ends what was said. Only inside of a change
--   kept:valid(thing, field, source, item, at) -> value, made: what was said after the change `at`; at nil: now
--   kept:notice() -> whether another process wrote something. kept.changes is told of all that is written, here or there:
--     the id of the thing, "parts/" and its id when something was put on it or taken off, "doing/" and a name
local c_rows = require("c.rows")
local changes = require("things.changes")
local memories = require("bind.memory")
local packed = require("things.packed")
local rows = require("things.rows")
local hash = require("web.hash")

local M = {}

--: local Statement = packed.Statement
--: local Address = packed.Address
--: Options = { library = c_rows.Library, memory = memories.Memory, path = String, random = Function({ Number }, { String }), clock = Function({}, { Number }) }
-- What is known of a change before it's made. says: packed. doing: whose undo it belongs to, "" for none
--: Making = { says = String, program = String, version = String, doing = String }
--: Changed = { n = Number, time = Number, says = String, program = String, version = String, wrote = String }
-- last: the thing of the address before. first: things from here on didn't exist before this change.
-- steps: how many differences led back from the texts that it has replaced, by their addresses, for when it replaces its own again
-- wrote: addresses; many of them are put together as one of `chunks`
--: Current = { n = Number, wrote = List(String), chunks = List(String), last = Number, first = Number, steps = Map(String, Number) }
-- What `sorted` and `links` have of a thing, by what the row is
--: Row = { table = String, a = Number, b = Number, value = Optional(rows.Value) }
--: Rows = Map(String, Row)
--: Queries = Map(String, rows.Query)

local VERSION = 1

-- sorted: what lists are made of. For each kind, its things by their titles, and by each other field that a list was once wanted by
-- (orders). Without things that were deleted.
-- links: what leads to a thing, also from those.
-- changes.n: in which order they came here, also those from other places; place and number: what they are everywhere.
-- undone: 1 taken back, 2 taken back and then something else was done.
local TABLES = [[
create table store (place integer not null, last integer not null, settled integer not null);
create table names (n integer primary key, text text not null unique);
create table things (n integer primary key, id text not null unique, changed integer, record blob not null default x'');
create table long (thing, field, source, value blob not null, primary key (thing, field, source)) without rowid;
create table items (thing, field, source, item, made integer not null, value blob not null, primary key (thing, field, source, item)) without rowid;
create table past (thing, field, source, item, ended, made integer not null, value blob not null, primary key (thing, field, source, item, ended)) without rowid;
create table changes (n integer primary key, place integer not null, number integer not null, time integer not null, program integer not null,
	version integer not null, says blob not null, doing integer, undone integer not null default 0, wrote blob not null);
create index doings on changes (doing, undone, n) where doing is not null;
create table sorted (kind, field, value, thing, primary key (kind, field, value, thing)) without rowid;
create table links (field, target, thing, primary key (field, target, thing)) without rowid;
create table orders (kind, field, primary key (kind, field)) without rowid;
]]

local SQL = {
	last = "select last from store",
	advance = "update store set last = ?",
	settle = "update store set settled = settled + 1",
	name = "select n from names where text = ?",
	text = "select text from names where n = ?",
	add_name = "insert into names (text) values (?) returning n",
	find = "select n from things where id = ?",
	newest = "select max(n) from things",
	thing = "select id, changed from things where n = ?",
	add_thing = "insert into things (id) values (?) returning n",
	record = "select record from things where n = ?",
	keep_record = "update things set record = ?, changed = ? where n = ?",
	long = "select value from long where thing = ? and field = ? and source = ?",
	keep_long = "insert or replace into long values (?, ?, ?, ?)",
	drop_long = "delete from long where thing = ? and field = ? and source = ?",
	item = "select made, value from items where thing = ? and field = ? and source = ? and item = ?",
	items = "select field, source, item, value from items where thing = ? and field = ?",
	all_items = "select field, source, item, value from items where thing = ?",
	keep_item = "insert or replace into items values (?, ?, ?, ?, ?, ?)",
	drop_item = "delete from items where thing = ? and field = ? and source = ? and item = ?",
	after = "select made, ended, value from past where thing = ? and field = ? and source = ? and item = ? and ended > ? order by ended",
	before = "select made, ended from past where thing = ? and field = ? and source = ? and item = ? and ended < ? order by ended desc limit ?",
	keep_past = "insert into past (thing, field, source, item, ended, made, value) values (?, ?, ?, ?, ?, ?, ?)",
	drop_past = "delete from past where thing = ? and field = ? and source = ? and item = ? and ended = ?",
	next_past = "select field, source, item from past where thing = ? and (field, source, item) > (?, ?, ?) order by field, source, item limit 1",
	change = "select time, says, program, version, wrote from changes where n = ?",
	add_change = "insert into changes (n, place, number, time, program, version, says, doing, wrote) values (?, ?, ?, ?, ?, ?, ?, ?, ?)",
	wrote_since = "select n, wrote from changes where n > ? order by n",
	until_time = "select n from changes where time <= ? order by n desc limit 1",
	back = "select n from changes where doing = ? and undone = 0 order by n desc limit 1",
	forth = "select n from changes where doing = ? and undone = 1 order by n limit 1",
	mark = "update changes set undone = ? where n = ?",
	no_forth = "update changes set undone = 2 where doing = ? and undone = 1",
	add_sorted = "insert or ignore into sorted values (?, ?, ?, ?)",
	drop_sorted = "delete from sorted where kind = ? and field = ? and value = ? and thing = ?",
	add_links = "insert or ignore into links values (?, ?, ?)",
	drop_links = "delete from links where field = ? and target = ? and thing = ?",
	linking = "select thing from links where field = ? and target = ? order by thing",
	in_order = "select thing from sorted where kind = ? and field = ? order by value, thing",
	orders = "select kind, field from orders",
	add_order = "insert or ignore into orders values (?, ?)",
}
--: is(SQL, Map(String, String))

-- Values up to this many bytes are in the record of their thing, so that a new title doesn't write a book again.
local SHORT = 1000
-- From one whole past value to the next, there are at most so many differences.
local STEPS = 1000
-- How many records are remembered, and how many changed ones wait before they are written.
local REMEMBERED = 2000
local WAITING = 1000
-- How much of a text a list is sorted by.
local SORTED_BY = 200
-- So many addresses are put together at once.
local TOGETHER = 4096

local Kept = {}
Kept.__index = Kept

local function forget(self)
	--: is(self, Kept)
	self.records, self.remembered, self.ids, self.numbers, self.names, self.texts = {}, 0, {}, {}, {}, {}
end

local function read_orders(self)
	--: is(self, Kept)
	local orders = {}
	--: is(orders, Map(Number, List(Number)))
	local query = self:query("orders")
	query:each({}, function()
		local kind = query:number(1) or 0
		local fields = orders[kind] or {}
		orders[kind] = fields
		fields[#fields + 1] = query:number(2) or 0
		return false
	end)
	self.orders = orders
end

function M.open(options)
	--: is(options, Options)
	local database, why = rows.open(options.library, options.memory, options.path)
	if not database then return nil, why end
	local db, version = database, 0
	local ok, reason = attempt(function()
		local asked = db:query("pragma user_version")
		asked:one({})
		version = asked:number(1) or 0
		if version == 0 then
			db:change(function()
				-- Another process may have done it since.
				asked:one({})
				version = asked:number(1) or 0
				if version ~= 0 then return end
				db:run(TABLES)
				db:run("pragma user_version = " .. VERSION)
				-- The name of this place is one that nobody else can have. The person is no name, so 0 stays free for that.
				local name = db:query(SQL.add_name or "")
				name:one({ hash.hex(options.random(16)) })
				db:query("insert into store values (?, 0, 0)"):run({ name:number(1) or 0 })
				version = VERSION
			end)
		end
		return true
	end)
	if ok and version ~= VERSION then ok, reason = nil, "made by a newer version" end
	if not ok then
		db:close()
		return nil, "cannot open " .. options.path .. ": " .. (reason or "")
	end
	local records, waiting, before, ids, numbers, names, texts, orders, queries = {}, {}, {}, {}, {}, {}, {}, {}, {}
	--: is(records, Map(Number, List(Statement)))
	--: is(waiting, Map(Number, List(Statement)))
	--: is(before, Map(Number, Rows))
	--: is(ids, Map(Number, String))
	--: is(numbers, Map(String, Number))
	--: is(names, Map(String, Number))
	--: is(texts, Map(Number, String))
	--: is(orders, Map(Number, List(Number)))
	--: is(queries, Queries)
	-- records: what was read lately, by thing. waiting: those that this change has written to, not stored yet; before: their rows in
	-- `sorted` and `links` until then. seen: the last change that `changes` was told of. orders: by kind
	local self = setmetatable({ database = db, random = options.random, clock = options.clock, memory = options.memory, queries = queries,
		changes = changes.new(), records = records, remembered = 0, waiting = waiting, waits = 0, before = before, ids = ids, numbers = numbers,
		names = names, texts = texts, orders = orders, current = nil, seen = 0, place = 0 }, Kept)
	--: is(self.current, Optional(Current))
	for name, sql in pairs(SQL) do queries[name] = db:query(sql) end
	local place = db:query("select place from store")
	place:one({})
	self.place = place:number(1) or 0
	self.seen = self:last()
	read_orders(self)
	return self
end
--: is_function(M.open, { Options }, { Optional(Kept), Optional(String) })

function Kept:close() self.database:close() end

function Kept:query(name)
	--: is(name, String)
	local query = self.queries[name]
	if not query then error("no query " .. name, 0) end
	return query
end

function Kept:last()
	local last = self:query("last")
	last:one({})
	return last:number(1) or 0
end

-- Everything until now survives a power cut from here on.
function Kept:settle()
	self.database:run("pragma synchronous = full")
	local ok, why = attempt(function()
		self.database:change(function() self:query("settle"):run({}) end)
		return true
	end)
	self.database:run("pragma synchronous = normal")
	if not ok then error(why or "", 0) end
end

-- Names and things --------------------------------------------------------------------------------------------------------

function Kept:name(text)
	--: is(text, String)
	local known = self.names[text]
	if known then return known end
	local query = self:query("name")
	if not query:one({ text }) then return nil end
	local n = query:number(1) or 0
	self.names[text], self.texts[n] = n, text
	return n
end
--: is_function(Kept.name, { Kept, String }, { Optional(Number) })

function Kept:add_name(text)
	--: is(text, String)
	local known = self:name(text)
	if known then return known end
	local query = self:query("add_name")
	query:one({ text })
	local n = query:number(1) or 0
	self.names[text], self.texts[n] = n, text
	return n
end

function Kept:text(n)
	--: is(n, Number)
	local known = self.texts[n]
	if known then return known end
	local query = self:query("text")
	query:one({ n })
	local text = query:text(1) or ""
	self.names[text], self.texts[n] = n, text
	return text
end

-- Nothing is a person's program.
function Kept:program(n)
	--: is(n, Number)
	return n == 0 and "" or self:text(n)
end

function Kept:find(id)
	--: is(id, String)
	local known = self.numbers[id]
	if known then return known end
	local query = self:query("find")
	if not query:one({ id }) then return nil end
	local n = query:number(1) or 0
	self.numbers[id], self.ids[n] = n, id
	return n
end
--: is_function(Kept.find, { Kept, String }, { Optional(Number) })

-- Also one that nothing is said about yet, because something links to it.
function Kept:add(id)
	--: is(id, String)
	local known = self:find(id)
	if known then return known end
	local query = self:query("add_thing")
	query:one({ id })
	local n = query:number(1) or 0
	self.numbers[id], self.ids[n] = n, id
	return n
end

function Kept:id(thing)
	--: is(thing, Number)
	local known = self.ids[thing]
	if known then return known end
	local query = self:query("thing")
	query:one({ thing })
	local id = query:text(1) or ""
	self.numbers[id], self.ids[thing] = thing, id
	return id
end

-- Whether anything was ever said about it.
function Kept:is_known(thing)
	--: is(thing, Number)
	if self.waiting[thing] then return true end
	local query = self:query("thing")
	return query:one({ thing }) and query:number(2) ~= nil
end

-- What is said now --------------------------------------------------------------------------------------------------------

-- Whether nobody has mentioned it before this change.
function Kept:is_new(thing)
	--: is(thing, Number)
	local current = self.current
	return current ~= nil and thing >= current.first and not self:is_known(thing)
end

function Kept:statements(thing)
	--: is(thing, Number)
	local known = self.waiting[thing] or self.records[thing]
	if known then return known end
	local query = self:query("record")
	local list = packed.statements(query:one({ thing }) and query:text(1) or "")
	if self.remembered >= REMEMBERED then self.records, self.remembered, self.ids, self.numbers = {}, 0, {}, {} end
	self.records[thing], self.remembered = list, self.remembered + 1
	return list
end

local function statement(self, thing, field, source)
	--: is(self, Kept)
	--: is(thing, Number); is(field, Number); is(source, Number)
	for i, one in ipairs(self:statements(thing)) do
		if one.field == field and one.source == source then return one, i end
	end
	return nil
end
--: is_function(statement, { Kept, Number, Number, Number }, { Optional(Statement), Optional(Number) })

local function whole(self, thing, one)
	--: is(self, Kept)
	--: is(thing, Number)
	--: is(one, Statement)
	if one.bytes ~= "o" then return one.bytes end
	local query = self:query("long")
	query:one({ thing, one.field, one.source })
	return query:text(1) or packed.NOTHING
end

-- -> value, made, how many differences lead back from it
local function present(self, thing, field, source, item)
	--: is(self, Kept)
	--: is(thing, Number); is(field, Number); is(source, Number); is(item, Number)
	if item == 0 then
		local one = statement(self, thing, field, source)
		if one then return whole(self, thing, one), one.made, one.steps end
	else
		local query = self:query("item")
		if query:one({ thing, field, source, item }) then return query:text(2), query:number(1), 0 end
	end
	return nil
end
--: is_function(present, { Kept, Number, Number, Number, Number }, { Optional(String), Optional(Number), Optional(Number) })

-- History -----------------------------------------------------------------------------------------------------------------

function Kept:valid(thing, field, source, item, at)
	--: is(thing, Number); is(field, Number); is(source, Number); is(item, Number)
	--: is(at, Optional(Number))
	if not at then
		local value, made = present(self, thing, field, source, item)
		return value, made
	end
	local wanted, found, differences, made_then = at, nil, {}, nil
	--: is(found, Optional(String))
	--: is(differences, List(String))
	--: is(made_then, Optional(Number))
	-- The first that ended later is the one, if it had begun. If it's a difference, those after it are needed up to a whole one.
	local query, is_whole, is_there = self:query("after"), false, true
	query:each({ thing, field, source, item, wanted }, function()
		local value = query:text(3) or ""
		if not made_then then
			made_then = query:number(1) or 0
			is_there = made_then <= wanted
			if not is_there then return true end
		end
		if packed.is_difference(value) then
			differences[#differences + 1] = value
			return false
		end
		found, is_whole = value, true
		return true
	end)
	if not is_there then return nil end
	if not is_whole then
		local value, made = present(self, thing, field, source, item)
		if not value or not made then return nil end
		if not made_then then
			if made > wanted then return nil end
			made_then = made
		end
		found = value
	end
	local value = found or ""
	for i = #differences, 1, -1 do value = packed.undiffer(differences[i] or "", value) end
	return value, made_then
end
--: is_function(Kept.valid, { Kept, Number, Number, Number, Number, Optional(Number) }, { Optional(String), Optional(Number) })

-- All that was ever said about a thing: each address once. field: only of that one.
function Kept:addresses(thing, field)
	--: is(thing, Number)
	--: is(field, Optional(Number))
	local list, known = {}, {}
	--: is(list, List(Address))
	--: is(known, Map(String, Boolean))
	local function add(f, source, item)
		--: is(f, Number); is(source, Number); is(item, Number)
		local key = f .. " " .. source .. " " .. item
		if known[key] or field and f ~= field then return end
		known[key] = true
		list[#list + 1] = { thing = thing, field = f, source = source, item = item }
	end
	for _, one in ipairs(self:statements(thing)) do add(one.field, one.source, 0) end
	local items = self:query(field and "items" or "all_items")
	items:each(field and { thing, field } or { thing }, function()
		add(items:number(1) or 0, items:number(2) or 0, items:number(3) or 0)
		return false
	end)
	-- From one address to the next, not over all that a long history has of each.
	local query, f, source, item = self:query("next_past"), field or 0, -1, 0
	while query:one({ thing, f, source, item }) do
		f, source, item = query:number(1) or 0, query:number(2) or 0, query:number(3) or 0
		if field and f ~= field then break end
		add(f, source, item)
	end
	return list
end

-- When what was said at an address began, the last first: at most `most` changes before `before`.
function Kept:began(address, before, most)
	--: is(address, Address)
	--: is(before, Number); is(most, Number)
	local list = {}
	--: is(list, List({ made = Number, ended = Optional(Number) }))
	local thing, field, source, item = address.thing, address.field, address.source, address.item
	-- The one that was so then may have begun before it.
	local after = self:query("after")
	if after:one({ thing, field, source, item, before - 1 }) then
		local made = after:number(1) or 0
		if made < before then list[1] = { made = made, ended = after:number(2) } end
	else
		local _, made = present(self, thing, field, source, item)
		if made and made < before then list[1] = { made = made, ended = nil } end
	end
	local query = self:query("before")
	query:each({ thing, field, source, item, before, most }, function()
		list[#list + 1] = { made = query:number(1) or 0, ended = query:number(2) }
		return #list >= most
	end)
	return list
end

-- Whose word counts: a person's, else that of the program that wrote last.
function Kept:heard(thing, field, item, at)
	--: is(thing, Number); is(field, Number); is(item, Number)
	--: is(at, Optional(Number))
	local value, made, by = nil, -1, 0
	--: is(value, Optional(String))
	local function hear(source)
		--: is(source, Number)
		local other, when = self:valid(thing, field, source, item, at)
		if other and when and (source == 0 or when > made) then value, made, by = other, when, source end
		return other ~= nil
	end
	if hear(0) then return value, made, by end
	if at then
		for _, one in ipairs(self:addresses(thing, field)) do
			if one.item == item and one.source ~= 0 then hear(one.source) end
		end
	elseif item == 0 then
		for _, one in ipairs(self:statements(thing)) do
			if one.field == field and one.source ~= 0 and one.made > made then value, made, by = whole(self, thing, one), one.made, one.source end
		end
	else
		local items = self:query("items")
		local sources = {}
		--: is(sources, List(Number))
		items:each({ thing, field }, function()
			if items:number(3) == item then sources[#sources + 1] = items:number(2) or 0 end
			return false
		end)
		for _, source in ipairs(sources) do hear(source) end
	end
	return value, made, by
end
--: is_function(Kept.heard, { Kept, Number, Number, Number, Optional(Number) }, { Optional(String), Number, Number })

-- The things in a set, in no order, each with its place among them.
function Kept:in_set(thing, field, at)
	--: is(thing, Number); is(field, Number)
	--: is(at, Optional(Number))
	local list, known = {}, {}
	--: is(list, List({ item = Number, place = String }))
	--: is(known, Map(Number, Boolean))
	local items = {}
	--: is(items, List(Number))
	if at then
		for _, one in ipairs(self:addresses(thing, field)) do items[#items + 1] = one.item end
	else
		local query = self:query("items")
		query:each({ thing, field }, function()
			items[#items + 1] = query:number(3) or 0
			return false
		end)
	end
	for _, item in ipairs(items) do
		if item ~= 0 and not known[item] then
			known[item] = true
			local value = self:heard(thing, field, item, at)
			local place = value and packed.plain(value)
			if type(place) == "string" then list[#list + 1] = { item = item, place = place } end
		end
	end
	return list
end

-- Lists and links -----------------------------------------------------------------------------------------------------------

function Kept:is_gone(thing, at)
	--: is(thing, Number)
	--: is(at, Optional(Number))
	local gone = self:name("gone")
	return gone ~= nil and (self:heard(thing, gone, 0, at)) == "t"
end

-- 0 for none
function Kept:kind(thing, at)
	--: is(thing, Number)
	--: is(at, Optional(Number))
	local field = self:name("kind")
	local value = field and self:heard(thing, field, 0, at)
	local kind = value and packed.plain(value)
	return type(kind) == "string" and self:name(kind) or 0
end

-- What a thing is sorted by: numbers, then texts, in which upper and lower case are the same (only of ASCII), then those without.
function Kept:sorted_by(thing, field, at)
	--: is(thing, Number); is(field, Number)
	--: is(at, Optional(Number))
	local value = self:heard(thing, field, 0, at)
	local plain = value and packed.plain(value)
	if type(plain) == "number" then return plain end
	if type(plain) == "string" then return plain:sub(1, SORTED_BY):lower() end
	return rows.bytes("")
end
--: is_function(Kept.sorted_by, { Kept, Number, Number, Optional(Number) }, { rows.Value })

local function rank(value)
	--: is(value, rows.Value)
	return type(value) == "number" and 1 or type(value) == "string" and 2 or 3
end

-- Whether a thing comes before another, by what they're sorted by; as the table `sorted` does it.
function M.comes_before(value, thing, other_value, other)
	--: is(value, rows.Value); is(other_value, rows.Value)
	--: is(thing, Number); is(other, Number)
	if type(value) == "number" and type(other_value) == "number" and value ~= other_value then return value < other_value end
	if type(value) == "string" and type(other_value) == "string" and value ~= other_value then return value < other_value end
	local a, b = rank(value), rank(other_value)
	if a ~= b then return a < b end
	return thing < other
end

-- The rows that `sorted` and `links` should have of a thing.
local function rows_of(self, thing)
	--: is(self, Kept)
	--: is(thing, Number)
	local found = {}
	--: is(found, Rows)
	local list = self:statements(thing)
	local items = {}
	--: is(items, List({ field = Number, item = Number }))
	local query = self:query("all_items")
	query:each({ thing }, function()
		items[#items + 1] = { field = query:number(1) or 0, item = query:number(3) or 0 }
		return false
	end)
	if #list == 0 and #items == 0 then return found end
	local function add_link(field, target)
		--: is(field, Number); is(target, Number)
		found["l" .. field .. " " .. target] = { table = "links", a = field, b = target, value = nil }
	end
	for _, one in ipairs(list) do
		local target = packed.linked(one.bytes) and self:heard(thing, one.field, 0, nil)
		target = target and packed.linked(target)
		if target then add_link(one.field, target) end
	end
	for _, one in ipairs(items) do
		local value = self:heard(thing, one.field, one.item, nil)
		if value and value ~= packed.NOTHING then add_link(one.field, one.item) end
	end
	if self:is_gone(thing, nil) then return found end
	local kind = self:kind(thing, nil)
	for _, field in ipairs(self.orders[kind] or {}) do
		local value = self:sorted_by(thing, field, nil)
		local key = type(value) == "number" and ("n%.17g"):format(value) or type(value) == "string" and "s" .. value or ""
		found["s" .. kind .. " " .. field .. " " .. key] = { table = "sorted", a = kind, b = field, value = value }
	end
	return found
end
--: is_function(rows_of, { Kept, Number }, { Rows })

local function add_order(self, kind, field)
	--: is(self, Kept)
	--: is(kind, Number); is(field, Number)
	self:query("add_order"):run({ kind, field })
	local fields = self.orders[kind] or {}
	self.orders[kind] = fields
	fields[#fields + 1] = field
end

-- Stores what the change has written until now.
local function flush(self, n)
	--: is(self, Kept)
	--: is(n, Number)
	for thing, list in pairs(self.waiting) do
		self:query("keep_record"):run({ rows.bytes(packed.record(list)), n, thing })
		-- By its title everything can be found, so each kind is sorted by that as soon as there's one.
		local kind = self:kind(thing, nil)
		if not self.orders[kind] then add_order(self, kind, self:add_name("title")) end
		local before, after = self.before[thing] or {}, rows_of(self, thing)
		for key, row in pairs(before) do
			if not after[key] then
				self:query("drop_" .. row.table):run(row.value and { row.a, row.b, row.value, thing } or { row.a, row.b, thing })
			end
		end
		for key, row in pairs(after) do
			if not before[key] then
				self:query("add_" .. row.table):run(row.value and { row.a, row.b, row.value, thing } or { row.a, row.b, thing })
			end
		end
	end
	self.waiting, self.before, self.waits = {}, {}, 0
end

-- The things of a kind in the order of a field.
function Kept:in_order(kind, field, f)
	--: is(kind, Number); is(field, Number)
	--: is(f, Function({ Number }, {}))
	if self.current then flush(self, self.current.n) end
	local is_sorted = false
	for _, one in ipairs(self.orders[kind] or {}) do is_sorted = is_sorted or one == field end
	if not is_sorted then
		-- Wanted for the first time. All things of the kind are found by their titles.
		local function sort()
			read_orders(self)
			for _, one in ipairs(self.orders[kind] or {}) do if one == field then return end end
			local things, title = {}, self:add_name("title")
			--: is(things, List(Number))
			-- Nothing is of this kind yet, and what comes later has to be found by its title, too.
			if not self.orders[kind] then add_order(self, kind, title) end
			if field == title then return end
			local query = self:query("in_order")
			query:each({ kind, title }, function()
				things[#things + 1] = query:number(1) or 0
				return false
			end)
			add_order(self, kind, field)
			for _, thing in ipairs(things) do self:query("add_sorted"):run({ kind, field, self:sorted_by(thing, field, nil), thing }) end
		end
		if self.current then sort() else self.database:change(sort) end
	end
	local query = self:query("in_order")
	query:each({ kind, field }, function()
		f(query:number(1) or 0)
		return false
	end)
end

-- All things that weren't deleted.
function Kept:everything()
	if self.current then flush(self, self.current.n) end
	local list, title = {}, self:name("title")
	--: is(list, List(Number))
	local query = self:query("in_order")
	for kind in pairs(self.orders) do
		query:each({ kind, title or 0 }, function()
			list[#list + 1] = query:number(1) or 0
			return false
		end)
	end
	return list
end

-- What leads to a thing through a field.
function Kept:linking(field, target)
	--: is(field, Number); is(target, Number)
	if self.current then flush(self, self.current.n) end
	local list = {}
	--: is(list, List(Number))
	local query = self:query("linking")
	query:each({ field, target }, function()
		list[#list + 1] = query:number(1) or 0
		return false
	end)
	return list
end

-- Changes -----------------------------------------------------------------------------------------------------------------

-- Tells `changes` of what one change wrote.
local function tell(self, n, wrote)
	--: is(self, Kept)
	--: is(n, Number)
	--: is(wrote, String)
	local of, last = self:name("of"), 0
	packed.each_address(wrote, function(thing, field, source)
		--: is(thing, Number); is(field, Number); is(source, Number)
		if thing ~= last then
			last = thing
			self.changes:wrote(self:id(thing))
		end
		if field ~= of then return end
		for _, at in ipairs({ n - 1, n }) do
			local value = self:valid(thing, field, source, 0, at)
			local target = value and packed.linked(value)
			if target then self.changes:wrote("parts/" .. self:id(target)) end
		end
	end)
end

function Kept:notice()
	local last = self:last()
	if last == self.seen then return false end
	local new = {}
	--: is(new, List({ n = Number, wrote = String }))
	local query = self:query("wrote_since")
	query:each({ self.seen }, function()
		new[#new + 1] = { n = query:number(1) or 0, wrote = query:text(2) or "" }
		return false
	end)
	forget(self)
	read_orders(self)
	self.seen = last
	for _, one in ipairs(new) do tell(self, one.n, one.wrote) end
	-- Their undo, too: which one isn't written down.
	self.changes:wrote("doing/*")
	return true
end

function Kept:change(making, f)
	--: is(making, Making)
	--: is(f, Function({}, {}))
	if self.current then error("a change inside of a change", 0) end
	local wrote, n = "", 0
	local ok, why = attempt(function()
		self.database:change(function()
			-- Nobody else can write any more, so what f reads is what there is.
			self:notice()
			read_orders(self)
			n = self:last() + 1
			local parts, chunks, led = {}, {}, {}
			--: is(parts, List(String))
			--: is(chunks, List(String))
			--: is(led, Map(String, Number))
			local newest = self:query("newest")
			newest:one({})
			local current = { n = n, wrote = parts, chunks = chunks, last = 0, first = (newest:number(1) or 0) + 1, steps = led }
			--: is(current, Current)
			self.current = current
			f()
			flush(self, n)
			wrote = table.concat(current.chunks) .. table.concat(current.wrote)
			if wrote == "" then return end
			local doing = making.doing ~= "" and self:add_name(making.doing) or nil
			if doing then self:query("no_forth"):run({ doing }) end
			self:query("add_change"):run({ n, self.place, n, self.clock(), making.program == "" and 0 or self:add_name(making.program),
				self:add_name(making.version), rows.bytes(making.says), doing or rows.NOTHING, rows.bytes(wrote) })
			self:query("advance"):run({ n })
		end)
		return true
	end)
	self.current = nil
	if not ok or wrote == "" then
		-- What was read or made meanwhile may be of what isn't there now.
		self.waiting, self.before, self.waits = {}, {}, 0
		forget(self)
		read_orders(self)
	end
	if not ok then error(why or "", 0) end
	if wrote == "" then return nil end
	self.seen = n
	tell(self, n, wrote)
	if making.doing ~= "" then self.changes:wrote("doing/" .. making.doing) end
	return n
end
--: is_function(Kept.change, { Kept, Making, Function({}, {}) }, { Optional(Number) })

function Kept:put(thing, field, source, item, value)
	--: is(thing, Number); is(field, Number); is(source, Number); is(item, Number)
	--: is(value, Optional(String))
	local current = self.current
	if not current then error("nothing is written outside of a change", 0) end
	local n = current.n
	local old, made, steps = present(self, thing, field, source, item)
	if old == value then return end
	-- Kinds are looked up by their numbers.
	local kind = value and field == self:name("kind") and packed.plain(value)
	if type(kind) == "string" then self:add_name(kind) end
	if self.waits >= WAITING and not self.waiting[thing] then flush(self, n) end
	if not self.waiting[thing] then
		-- Of what is new, nothing is in any table yet.
		local is_new = thing >= current.first and not self:is_known(thing)
		local none, nothing = {}, {}
		--: is(none, List(Statement))
		--: is(nothing, Rows)
		self.before[thing] = is_new and nothing or rows_of(self, thing)
		self.waiting[thing], self.waits = is_new and none or self:statements(thing), self.waits + 1
		-- From here on it's only that one.
		if self.records[thing] then self.records[thing], self.remembered = nil, self.remembered - 1 end
	end
	if made ~= n then
		if #current.wrote >= TOGETHER then current.chunks[#current.chunks + 1], current.wrote = table.concat(current.wrote), {} end
		current.wrote[#current.wrote + 1] = packed.address({ thing = thing, field = field, source = source, item = item }, current.last)
		current.last = thing
	end
	local address = packed.address({ thing = thing, field = field, source = source, item = item }, 0)
	if made == n or not made and thing < current.first then
		-- Maybe this change has written here before. What was there until then may be kept as a difference from what goes now.
		local query = self:query("after")
		old, made, steps = nil, nil, 0
		if query:one({ thing, field, source, item, n - 1 }) then
			steps = current.steps[address]
			old, made = self:valid(thing, field, source, item, n - 1)
			self:query("drop_past"):run({ thing, field, source, item, n })
		end
	end
	local led, began = 0, n
	if old and made and old == value then
		-- It's as it was before the change.
		led, began = steps or 0, made
	elseif old and made then
		if (steps or 0) > 0 then current.steps[address] = steps end
		local difference = value and item == 0 and (steps or 0) < STEPS and packed.difference(old, value) or nil
		if difference then led = (steps or 0) + 1 end
		self:query("keep_past"):run({ thing, field, source, item, n, made, rows.bytes(difference or old) })
	end
	if item ~= 0 then
		if value then
			self:query("keep_item"):run({ thing, field, source, item, began, rows.bytes(value) })
		else
			self:query("drop_item"):run({ thing, field, source, item })
		end
		return
	end
	local list = self.waiting[thing] or {}
	local one, at = statement(self, thing, field, source)
	if one and one.bytes == "o" and not (value and #value > SHORT) then self:query("drop_long"):run({ thing, field, source }) end
	if not value then
		if at then table.remove(list, at) end
		return
	end
	if #value > SHORT then self:query("keep_long"):run({ thing, field, source, rows.bytes(value) }) end
	local new = { field = field, source = source, made = began, steps = led, bytes = #value > SHORT and "o" or value }
	--: is(new, Statement)
	list[at or #list + 1] = new
end

function Kept:changed(n)
	--: is(n, Number)
	local query = self:query("change")
	if not query:one({ n }) then return nil end
	local time, says, program, version, wrote = query:number(1) or 0, query:text(2) or "", query:number(3) or 0, query:number(4) or 0, query:text(5) or ""
	return { n = n, time = time, says = says, program = self:program(program), version = self:text(version), wrote = wrote }
end
--: is_function(Kept.changed, { Kept, Number }, { Optional(Changed) })

-- The things that changes after n wrote to, each once.
function Kept:changed_since(n)
	--: is(n, Number)
	local list, known = {}, {}
	--: is(list, List(Number))
	--: is(known, Map(Number, Boolean))
	local query = self:query("wrote_since")
	query:each({ n }, function()
		packed.each_address(query:text(2) or "", function(thing)
			--: is(thing, Number)
			if not known[thing] then list[#list + 1], known[thing] = thing, true end
		end)
		return false
	end)
	return list
end

-- The last change until a time, 0 for none.
function Kept:moment(time)
	--: is(time, Number)
	local query = self:query("until_time")
	return query:one({ time }) and query:number(1) or 0
end

-- Whether anything was said about it then, or is now.
function Kept:was_there(thing, at)
	--: is(thing, Number)
	--: is(at, Optional(Number))
	for _, one in ipairs(self:addresses(thing, nil)) do if self:valid(thing, one.field, one.source, one.item, at) then return true end end
	return false
end

-- The change that undo (or, if forth, doing it again) is about next.
function Kept:step(doing, forth)
	--: is(doing, String)
	--: is(forth, Boolean)
	local name = self:name(doing)
	local query = self:query(forth and "forth" or "back")
	if not name or not query:one({ name }) then return nil end
	return query:number(1)
end
--: is_function(Kept.step, { Kept, String, Boolean }, { Optional(Number) })

-- Only inside of a change.
function Kept:mark(n, is_undone)
	--: is(n, Number)
	--: is(is_undone, Boolean)
	self:query("mark"):run({ is_undone and 1 or 0, n })
end

M.Kept = Kept

return M
