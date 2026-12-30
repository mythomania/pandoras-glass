-- The index file for the things of one source, for finding matches without checking all of them. docs/finding.md explains the design and how it scales. This runs inside the indexing process
-- (search.index_process); to search, use search.indexed_source.
--
--   filed.open({ library, path, now_ms, is_only_read }) -> a File, or nil and why. library: c.sqlite. Anyone who can read the file can read its content, so only the user may have access
--     is_only_read: for searching while another process writes. The file has to exist, in this version
--     file:begin_pass() -> the last token of the source, and whether there has been a complete pass. From here on, it records what still exists
--     file:stamps(keys) -> the stamp of each, "" if it isn't indexed
--     file:look_up(keys, names) -> a Known of each: its stamp, and its properties with these names as they were put; stamp "": it isn't indexed
--     file:put(list): Things. properties: nil: it exists, but isn't of the type that this index is for. unread: the names of its texts that haven't been read yet
--     file:keep(keys), file:keep_below(starts): marks them as still existing; keep_below: everything with these key prefixes
--     file:take_out(keys, is_tree): is_tree: also removes their descendants, whose keys continue with "/"
--     file:end_pass(token, is_all, looked_at): looked_at: when the pass began (unix seconds). is_all: removes everything that was neither put nor kept
--     file:unread() -> for each property name, how many texts are unread, and how many failed. file:list_unread(count) -> keys of things with unread texts
--     file:give_up(key): marks its unread texts as failed
--     file:search(conditions, below) -> a Search: go_on(count, ms) -> { { key, stamp } }, and whether that was all. The order is arbitrary. below: only things whose keys begin with this; "": all
--     file:count(names) -> the number of things, and for each name how many have this yes or no with yes
--     file:tidy(): also removes deleted data from the write-ahead log. file:close()
local by_value = require("search.property_index")
local c_sqlite = require("c.sqlite")
local property = require("search.property")
local rows = require("object_store.sqlite_database")

local M = {}

--: Thing = { key = String, stamp = String, properties = Optional(List(property.Property)), unread = List(String) }
--: Unread = { name = String, count = Number, count_failed = Number }
--: Found = { key = String, stamp = String }
--: IndexedItem = {
--:   stamp = String,
--:   properties = List(property.Property),
--: }
--: Search = { go_on = Function({ Number, Number }, { List(Found), Boolean }) }
--: Options = { library = c_sqlite.Library, path = String, now_ms = Function({}, { Number }), is_only_read = Boolean }

-- Files of other versions are created again, since the content can always be read from the source.
local VERSION = 2

local TABLES = [[
create table about (name text primary key, value blob) without rowid;
create table things (n integer primary key, key blob not null unique, stamp blob not null);
create table names (n integer primary key, name blob not null unique);
create table unread (name, thing, failed, primary key (name, thing)) without rowid;
create index left on unread (failed, thing);
create index of_thing on unread (thing);
]]
-- Data that is only needed during a pass is kept in memory. of_thing: for files made before it was one of TABLES; without it, each put read all of `unread`, so indexing took the square of the things.
local OPENING = [[
create index if not exists of_thing on unread (thing);
pragma synchronous = normal;
pragma secure_delete = on;
pragma temp_store = memory;
create temp table there (thing integer primary key);
]]

local SQL = {
	about = "select value from about where name = ?",
	say = "insert or replace into about values (?, ?)",
	thing = "select n, stamp from things where key = ?",
	key = "select key, stamp from things where n = ?",
	below = "select n, key from things where key >= ? and key < ? and key > ? order by key limit 200",
	add = "insert into things (key, stamp) values (?, ?) returning n",
	restamp = "update things set stamp = ? where n = ?",
	count = "select count(*) from things",
	key_below = "select 1 from things where n = ? and key >= ? and key < ?",
	remove = "delete from things where n = ?",
	name = "select n from names where name = ?",
	add_name = "insert into names (name) values (?) returning n",
	name_of = "select name from names where n = ?",
	names = "select n from names",
	tidy = "pragma wal_checkpoint(truncate)",
	put_unread = "insert or replace into unread values (?, ?, 0)",
	remove_unread = "delete from unread where thing = ? and name = ?",
	unread_of = "select name from unread where thing = ?",
	fail_unread = "update unread set failed = 1 where thing = ? and name = ?",
	count_unread = "select n.name, sum(u.failed = 0), sum(u.failed = 1) from unread u join names n on n.n = u.name group by u.name",
	list_unread = "select t.key from unread u join things t on t.n = u.thing where u.failed = 0 order by u.thing limit ?",
	there = "insert or ignore into temp.there values (?)",
	clear_there = "delete from temp.there",
	not_there = "select n, key from things where n > ? and n not in (select thing from temp.there) order by n limit 200",
}
--: is(SQL, Map(String, String))

-- The upper bound for a range of all texts with this prefix.
local function behind(start)
	--: is(start, String)
	--: returns(String)
	return start:sub(1, -2) .. string.char(math.min(255, (start:byte(-1) or 0) + 1))
end

-- Calls f() for each row.
local function through(query, values, f)
	--: is(query, rows.Query); is(values, List(rows.Value)); is(f, Function({}, {}))
	--: returns()
	query:for_each_row(values, function()
		f()
		return nil
	end)
end

local File = {}
File.__index = File

function M.open(options)
	--: is(options, Options)
	--: returns(Optional(File), Optional(String))
	local open = options.is_only_read and rows.open_to_read or rows.open
	local database, why = open(options.library, options.path)
	if not database then return nil, why end
	local queries = {}
	--: is(queries, Map(String, rows.Query))
	local by_sql = {}
	--: is(by_sql, Map(String, rows.Query))
	local opened = nil
	--: is(opened, Optional(File))
	local values = by_value.new({ query = function(sql)
		local known = by_sql[sql]
		if known then return known end
		local made = database:query(sql)
		by_sql[sql] = made
		return made
	end, name = function(name, is_new)
		if not opened then return nil end
		return opened:name(name, is_new)
	end, names = function() return opened and opened:all_names() or {} end, now_ms = options.now_ms })
	local self = setmetatable({ database = database, queries = queries, values = values }, File)
	opened = self
	local ok, trouble = pcall(function()
		local has = database:query("select count(*) from sqlite_master where name = 'about'")
		has:read_first_row({})
		local is_there = has:number(1) == 1
		if options.is_only_read then
			if not is_there or self:said("version") ~= tostring(VERSION) then error("it isn't ready", 0) end
			return
		end
		if is_there and self:said("version") ~= tostring(VERSION) then
			-- Dropping the fts5 table also drops the tables that belong to it.
			local own, names = database:query("select name from sqlite_master where type = 'table' and name not like 'sqlite_%' and name not like 'postings_%'"), {}
			--: is(names, List(String))
			through(own, {}, function() names[#names + 1] = own:text(1) end)
			for _, name in ipairs(names) do database:run('drop table "' .. name .. '"') end
			database:run("vacuum")
			is_there = false
		end
		if not is_there then
			if not database:change(function() if has:read_first_row({}) and has:number(1) == 0 then database:run(TABLES .. by_value.TABLES .. "insert into about values ('version', " .. VERSION .. ")") end end) then error("another process is creating it", 0) end
		end
		database:run(OPENING)
		-- Waiting for another writer is fine, because this process has nothing else to do.
		database:wait(2000)
	end)
	if not ok then
		database:close()
		return nil, trouble
	end
	return self
end

function File:query(name)
	--: is(name, String)
	--: returns(rows.Query)
	local known = self.queries[name]
	if known then return known end
	local made = self.database:query(SQL[name] or error("no such query: " .. name))
	self.queries[name] = made
	return made
end

function File:said(name)
	--: is(name, String)
	--: returns(String)
	local about = self:query("about")
	if not about:read_first_row({ name }) then return "" end
	return about:text(1) or ("%.0f"):format(about:number(1) or 0)
end

function File:change(f)
	--: is(f, Function({}, {}))
	--: returns()
	if not self.database:change(f) then error("another process is writing to it", 0) end
end

-- The number of a name. If there is none, creates one if is_new, or else returns nil.
function File:name(name, is_new)
	--: is(name, String); is(is_new, Boolean)
	--: returns(Optional(Number))
	local known = self:query("name")
	if known:read_first_row({ rows.bytes(name) }) then return known:number(1) end
	if not is_new then return nil end
	local added = self:query("add_name")
	added:read_first_row({ rows.bytes(name) })
	return added:number(1)
end

function File:begin_pass()
	--: returns(String, Boolean)
	self:query("clear_there"):run({})
	return self:said("token"), self:said("is whole") ~= ""
end

function File:stamps(keys)
	--: is(keys, List(String))
	--: returns(List(String))
	local all, own = {}, self:query("thing")
	--: is(all, List(String))
	for i, key in ipairs(keys) do all[i] = own:read_first_row({ rows.bytes(key) }) and own:text(2) or "" end
	return all
end

function File:look_up(keys, names)
	--: is(keys, List(String)); is(names, List(String))
	--: returns(List(IndexedItem))
	local all, own, wanted = {}, self:query("thing"), {}
	--: is(all, List(IndexedItem)); is(wanted, Set(String))
	for _, name in ipairs(names) do wanted[name] = true end
	for i, key in ipairs(keys) do
		local one = { stamp = "", properties = {} } --: is(one, IndexedItem)
		if own:read_first_row({ rows.bytes(key) }) then
			local n = own:number(1) or 0
			one.stamp = own:text(2) or ""
			one.properties = self.values:written(n, wanted)
		end
		all[i] = one
	end
	return all
end

function File:put(list)
	--: is(list, List(Thing))
	--: returns()
	self:change(function()
		local known = self:query("thing")
		for _, one in ipairs(list) do
			local n = known:read_first_row({ rows.bytes(one.key) }) and known:number(1) or nil
			if n then self:query("restamp"):run({ rows.bytes(one.stamp), n })
			else
				local added = self:query("add")
				added:read_first_row({ rows.bytes(one.key), rows.bytes(one.stamp) })
				n = added:number(1)
			end
			local number = n or 0
			self:query("there"):run({ number })
			self.values:set_properties(number, one.properties)
			self:set_unread(number, one.unread)
		end
	end)
end

function File:unread_of(n)
	--: is(n, Number)
	--: returns(List(Number))
	local own, names = self:query("unread_of"), {}
	--: is(names, List(Number))
	through(own, { n }, function() names[#names + 1] = own:number(1) end)
	return names
end

function File:set_unread(n, names)
	--: is(n, Number); is(names, List(String))
	--: returns()
	for _, name in ipairs(self:unread_of(n)) do self:query("remove_unread"):run({ n, name }) end
	for _, name in ipairs(names) do self:query("put_unread"):run({ self:name(name, true) or 0, n }) end
end

function File:keep(keys)
	--: is(keys, List(String))
	--: returns()
	local known, there = self:query("thing"), self:query("there")
	for _, key in ipairs(keys) do
		local n = known:read_first_row({ rows.bytes(key) }) and known:number(1)
		if n then there:run({ n }) end
	end
end

-- Calls f(numbers) with batches of all things whose key has this prefix.
function File:each_below(start, f)
	--: is(start, String); is(f, Function({ List(Number) }, {}))
	--: returns()
	local after, own = "", self:query("below")
	while true do
		local some = {}
		--: is(some, List(Number))
		through(own, { rows.bytes(start), rows.bytes(behind(start)), rows.bytes(after) }, function()
			some[#some + 1] = own:number(1)
			after = own:text(2) or after
		end)
		if #some == 0 then return end
		f(some)
	end
end

function File:keep_below(starts)
	--: is(starts, List(String))
	--: returns()
	local there = self:query("there")
	for _, start in ipairs(starts) do self:each_below(start, function(some) for _, n in ipairs(some) do there:run({ n }) end end) end
end

function File:remove(some)
	--: is(some, List(Number))
	--: returns()
	self:change(function()
		for _, n in ipairs(some) do
			self.values:set_properties(n, nil)
			self:set_unread(n, {})
			self:query("remove"):run({ n })
		end
	end)
end

function File:take_out(keys, is_tree)
	--: is(keys, List(String)); is(is_tree, Boolean)
	--: returns()
	local some, known = {}, self:query("thing")
	--: is(some, List(Number))
	for _, key in ipairs(keys) do
		if known:read_first_row({ rows.bytes(key) }) then some[#some + 1] = known:number(1) end
		if is_tree then self:each_below(key .. "/", function(inner) self:remove(inner) end) end
	end
	if #some > 0 then self:remove(some) end
end

function File:end_pass(token, is_all, looked_at)
	--: is(token, String); is(is_all, Boolean); is(looked_at, Number)
	--: returns()
	if is_all then
		local after, own = 0, self:query("not_there")
		while true do
			local some = {}
			--: is(some, List(Number))
			through(own, { after }, function() some[#some + 1] = own:number(1) end)
			if #some == 0 then break end
			after = some[#some] or after
			self:remove(some)
		end
	end
	self:change(function()
		self:query("say"):run({ "token", rows.bytes(token) })
		self:query("say"):run({ "is whole", rows.bytes("yes") })
		self:query("say"):run({ "looked at", rows.bytes(("%.0f"):format(looked_at)) })
	end)
	self:query("clear_there"):run({})
end

function File:unread()
	--: returns(List(Unread))
	local all, own = {}, self:query("count_unread")
	--: is(all, List(Unread))
	through(own, {}, function() all[#all + 1] = { name = own:text(1) or "", count = own:number(2) or 0, count_failed = own:number(3) or 0 } end)
	return all
end

function File:list_unread(count)
	--: is(count, Number)
	--: returns(List(String))
	local all, own = {}, self:query("list_unread")
	--: is(all, List(String))
	through(own, { count }, function() all[#all + 1] = own:text(1) end)
	return all
end

function File:give_up(key)
	--: is(key, String)
	--: returns()
	local known = self:query("thing")
	local n = known:read_first_row({ rows.bytes(key) }) and known:number(1)
	if not n then return end
	self:change(function() for _, name in ipairs(self:unread_of(n)) do self:query("fail_unread"):run({ n, name }) end end)
end

function File:all_names()
	--: returns(List(Number))
	local all, own = {}, self:query("names")
	--: is(all, List(Number))
	through(own, {}, function() all[#all + 1] = own:number(1) end)
	return all
end

function File:count(names)
	--: is(names, List(String))
	--: returns(Number, List(Number))
	local own, counts = self:query("count"), {}
	--: is(counts, List(Number))
	own:read_first_row({})
	for i, name in ipairs(names) do
		local n = self:name(name, false)
		counts[i] = n and self.values:count(n) or 0
	end
	return own:number(1) or 0, counts
end

function File:search(conditions, below)
	--: is(conditions, List(property.Condition)); is(below, String)
	--: returns(Search)
	local within = nil --: is(within, Optional(by_value.Within))
	if below ~= "" then
		local after, own, one = "", self:query("below"), self:query("key_below")
		within = { lead = { next = function()
			local some = {}
			--: is(some, List(Number))
			through(own, { rows.bytes(below), rows.bytes(behind(below)), rows.bytes(after) }, function()
				some[#some + 1] = own:number(1)
				after = own:text(2) or after
			end)
			return some, #some == 0, false
		end }, has = function(n) return one:read_first_row({ n, rows.bytes(below), rows.bytes(behind(below)) }) end }
	end
	local numbers, about = self.values:search(conditions, function(n)
		--: is(n, Number)
		local unread, names = {}, self:unread_of(n)
		--: is(unread, List(property.UnreadText))
		for _, name in ipairs(names) do unread[#unread + 1] = self:unread_text(name) end
		return unread
	end, within), self:query("key")
	return { go_on = function(count, ms)
		local some, is_end = numbers.go_on(count, ms)
		local found = {}
		--: is(found, List(Found))
		for _, n in ipairs(some) do if about:read_first_row({ n }) then found[#found + 1] = { key = about:text(1) or "", stamp = about:text(2) or "" } end end
		return found, is_end
	end }
end

function File:unread_text(name)
	--: is(name, Number)
	--: returns(property.UnreadText)
	local own = self:query("name_of")
	own:read_first_row({ name })
	return { name = own:text(1) or "", read = function() error("nothing is read here", 0) end }
end

function File:tidy()
	--: returns()
	self:query("tidy"):read_first_row({})
end

function File:close()
	--: returns()
	self.database:close()
end

return M
