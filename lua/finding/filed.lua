-- The index file for the things of one source, for finding matches without checking all of them. docs/finding.md explains the design and how it scales. This runs inside the indexing process
-- (finding.filing); to search, use finding.indexed.
--
--   filed.open({ library, memory, path, now_ms, is_only_read }) -> a File, or nil and why. library: c.rows. Anyone who can read the file can read its content, so only the user may have access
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
local by_value = require("finding.by_value")
local c_rows = require("c.rows")
local memories = require("bind.memory")
local property = require("finding.property")
local rows = require("things.rows")

local M = {}

--: Thing = { key = String, stamp = String, properties = Optional(List(property.Property)), unread = List(String) }
--: Unread = { name = String, count = Number, count_failed = Number }
--: Found = { key = String, stamp = String }
--: Known = {
--:   stamp = String,
--:   properties = List(property.Property),
--: }
--: Search = { go_on = Function({ Number, Number }, { List(Found), Boolean }) }
--: Options = { library = c_rows.Library, memory = memories.Memory, path = String, now_ms = Function({}, { Number }), is_only_read = Boolean }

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
	return start:sub(1, -2) .. string.char(math.min(255, (start:byte(-1) or 0) + 1))
end
--: is_function(behind, { String }, { String })

-- Calls f() for each row.
local function through(query, values, f)
	--: is(query, rows.Query); is(values, List(rows.Value)); is(f, Function({}, {}))
	query:each(values, function()
		f()
		return nil
	end)
end
--: is_function(through, { rows.Query, List(rows.Value), Function({}, {}) }, {})

local File = {}
File.__index = File

function M.open(options)
	--: is(options, Options)
	local open = options.is_only_read and rows.open_to_read or rows.open
	local database, why = open(options.library, options.memory, options.path)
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
	local ok, trouble = attempt(function()
		local has = database:query("select count(*) from sqlite_master where name = 'about'")
		has:one({})
		local is_there = has:number(1) == 1
		if options.is_only_read then
			if not is_there or self:said("version") ~= tostring(VERSION) then error("it isn't ready", 0) end
			return true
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
			if not database:change(function() if has:one({}) and has:number(1) == 0 then database:run(TABLES .. by_value.TABLES .. "insert into about values ('version', " .. VERSION .. ")") end end) then error("another process is creating it", 0) end
		end
		database:run(OPENING)
		-- Waiting for another writer is fine, because this process has nothing else to do.
		database:wait(2000)
		return true
	end)
	if not ok then
		database:close()
		return nil, trouble
	end
	return self
end
--: is_function(M.open, { Options }, { Optional(File), Optional(String) })

function File:query(name)
	--: is(name, String)
	local known = self.queries[name]
	if known then return known end
	local made = self.database:query(SQL[name] or error("no such query: " .. name))
	self.queries[name] = made
	return made
end
--: is_function(File.query, { File, String }, { rows.Query })

function File:said(name)
	--: is(name, String)
	local about = self:query("about")
	if not about:one({ name }) then return "" end
	return about:text(1) or ("%.0f"):format(about:number(1) or 0)
end
--: is_function(File.said, { File, String }, { String })

function File:change(f)
	--: is(f, Function({}, {}))
	if not self.database:change(f) then error("another process is writing to it", 0) end
end
--: is_function(File.change, { File, Function({}, {}) }, {})

-- The number of a name. If there is none, creates one if is_new, or else returns nil.
function File:name(name, is_new)
	--: is(name, String); is(is_new, Boolean)
	local known = self:query("name")
	if known:one({ rows.bytes(name) }) then return known:number(1) end
	if not is_new then return nil end
	local added = self:query("add_name")
	added:one({ rows.bytes(name) })
	return added:number(1)
end
--: is_function(File.name, { File, String, Boolean }, { Optional(Number) })

function File:begin_pass()
	self:query("clear_there"):run({})
	return self:said("token"), self:said("is whole") ~= ""
end
--: is_function(File.begin_pass, { File }, { String, Boolean })

function File:stamps(keys)
	--: is(keys, List(String))
	local all, own = {}, self:query("thing")
	--: is(all, List(String))
	for i, key in ipairs(keys) do all[i] = own:one({ rows.bytes(key) }) and own:text(2) or "" end
	return all
end
--: is_function(File.stamps, { File, List(String) }, { List(String) })

function File:look_up(keys, names)
	--: is(keys, List(String)); is(names, List(String))
	local all, own, wanted = {}, self:query("thing"), {}
	--: is(all, List(Known)); is(wanted, Set(String))
	for _, name in ipairs(names) do wanted[name] = true end
	for i, key in ipairs(keys) do
		local one = { stamp = "", properties = {} } --: is(one, Known)
		if own:one({ rows.bytes(key) }) then
			local n = own:number(1) or 0
			one.stamp = own:text(2) or ""
			one.properties = self.values:written(n, wanted)
		end
		all[i] = one
	end
	return all
end
--: is_function(File.look_up, { File, List(String), List(String) }, { List(Known) })

function File:put(list)
	--: is(list, List(Thing))
	self:change(function()
		local known = self:query("thing")
		for _, one in ipairs(list) do
			local n = known:one({ rows.bytes(one.key) }) and known:number(1) or nil
			if n then self:query("restamp"):run({ rows.bytes(one.stamp), n })
			else
				local added = self:query("add")
				added:one({ rows.bytes(one.key), rows.bytes(one.stamp) })
				n = added:number(1)
			end
			local number = n or 0
			self:query("there"):run({ number })
			self.values:put(number, one.properties)
			self:set_unread(number, one.unread)
		end
	end)
end
--: is_function(File.put, { File, List(Thing) }, {})

function File:unread_of(n)
	--: is(n, Number)
	local own, names = self:query("unread_of"), {}
	--: is(names, List(Number))
	through(own, { n }, function() names[#names + 1] = own:number(1) end)
	return names
end
--: is_function(File.unread_of, { File, Number }, { List(Number) })

function File:set_unread(n, names)
	--: is(n, Number); is(names, List(String))
	for _, name in ipairs(self:unread_of(n)) do self:query("remove_unread"):run({ n, name }) end
	for _, name in ipairs(names) do self:query("put_unread"):run({ self:name(name, true) or 0, n }) end
end
--: is_function(File.set_unread, { File, Number, List(String) }, {})

function File:keep(keys)
	--: is(keys, List(String))
	local known, there = self:query("thing"), self:query("there")
	for _, key in ipairs(keys) do
		local n = known:one({ rows.bytes(key) }) and known:number(1)
		if n then there:run({ n }) end
	end
end
--: is_function(File.keep, { File, List(String) }, {})

-- Calls f(numbers) with batches of all things whose key has this prefix.
function File:each_below(start, f)
	--: is(start, String); is(f, Function({ List(Number) }, {}))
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
--: is_function(File.each_below, { File, String, Function({ List(Number) }, {}) }, {})

function File:keep_below(starts)
	--: is(starts, List(String))
	local there = self:query("there")
	for _, start in ipairs(starts) do self:each_below(start, function(some) for _, n in ipairs(some) do there:run({ n }) end end) end
end
--: is_function(File.keep_below, { File, List(String) }, {})

function File:remove(some)
	--: is(some, List(Number))
	self:change(function()
		for _, n in ipairs(some) do
			self.values:put(n, nil)
			self:set_unread(n, {})
			self:query("remove"):run({ n })
		end
	end)
end
--: is_function(File.remove, { File, List(Number) }, {})

function File:take_out(keys, is_tree)
	--: is(keys, List(String)); is(is_tree, Boolean)
	local some, known = {}, self:query("thing")
	--: is(some, List(Number))
	for _, key in ipairs(keys) do
		if known:one({ rows.bytes(key) }) then some[#some + 1] = known:number(1) end
		if is_tree then self:each_below(key .. "/", function(inner) self:remove(inner) end) end
	end
	if #some > 0 then self:remove(some) end
end
--: is_function(File.take_out, { File, List(String), Boolean }, {})

function File:end_pass(token, is_all, looked_at)
	--: is(token, String); is(is_all, Boolean); is(looked_at, Number)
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
--: is_function(File.end_pass, { File, String, Boolean, Number }, {})

function File:unread()
	local all, own = {}, self:query("count_unread")
	--: is(all, List(Unread))
	through(own, {}, function() all[#all + 1] = { name = own:text(1) or "", count = own:number(2) or 0, count_failed = own:number(3) or 0 } end)
	return all
end
--: is_function(File.unread, { File }, { List(Unread) })

function File:list_unread(count)
	--: is(count, Number)
	local all, own = {}, self:query("list_unread")
	--: is(all, List(String))
	through(own, { count }, function() all[#all + 1] = own:text(1) end)
	return all
end
--: is_function(File.list_unread, { File, Number }, { List(String) })

function File:give_up(key)
	--: is(key, String)
	local known = self:query("thing")
	local n = known:one({ rows.bytes(key) }) and known:number(1)
	if not n then return end
	self:change(function() for _, name in ipairs(self:unread_of(n)) do self:query("fail_unread"):run({ n, name }) end end)
end
--: is_function(File.give_up, { File, String }, {})

function File:all_names()
	local all, own = {}, self:query("names")
	--: is(all, List(Number))
	through(own, {}, function() all[#all + 1] = own:number(1) end)
	return all
end
--: is_function(File.all_names, { File }, { List(Number) })

function File:count(names)
	--: is(names, List(String))
	local own, counts = self:query("count"), {}
	--: is(counts, List(Number))
	own:one({})
	for i, name in ipairs(names) do
		local n = self:name(name, false)
		counts[i] = n and self.values:count(n) or 0
	end
	return own:number(1) or 0, counts
end
--: is_function(File.count, { File, List(String) }, { Number, List(Number) })

function File:search(conditions, below)
	--: is(conditions, List(property.Condition)); is(below, String)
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
		end }, has = function(n) return one:one({ n, rows.bytes(below), rows.bytes(behind(below)) }) end }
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
		for _, n in ipairs(some) do if about:one({ n }) then found[#found + 1] = { key = about:text(1) or "", stamp = about:text(2) or "" } end end
		return found, is_end
	end }
end
--: is_function(File.search, { File, List(property.Condition), String }, { Search })

function File:unread_text(name)
	--: is(name, Number)
	local own = self:query("name_of")
	own:one({ name })
	return { name = own:text(1) or "", read = function() error("nothing is read here", 0) end }
end
--: is_function(File.unread_text, { File, Number }, { property.UnreadText })

function File:tidy() self:query("tidy"):one({}) end
--: is_function(File.tidy, { File }, {})

function File:close() self.database:close() end
--: is_function(File.close, { File }, {})

return M
