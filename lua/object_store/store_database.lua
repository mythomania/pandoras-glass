-- What a store has on disk: who said what about which thing, how it was before, and which change did it. It knows nothing of who may see
-- what; that's object_store.store, the only one that should have this. docs/store.md says what is promised.
--
--   kept.open({ library, memory, path, random, clock, now_ms, is_helped }) -> kept, or nil and why
--     library: c.sqlite; random(count) -> bytes that nobody can guess; clock() -> seconds since 1970; now_ms(): a clock of which only
--     differences count; is_helped: another process does what
--     `tidy` does, and waits for the disk, so this one doesn't
--   Things, fields and programs are numbers in here: kept:find(id), kept:id(thing); kept:name(text) -> number, or nil if it was never used.
--     Source 0 is the person, item 0 a single value, change 0 before everything. Values are written as record_encoding.lua has them
--   kept:change(change, f) -> true: what f puts is stored as a whole, or after an error not at all. False: another process is writing, and
--     f wasn't run; or it was to run only for some ms and isn't done yet. Then kept.going has it, and kept:go_on(ms) goes on with it. f stands
--     still in the middle meanwhile, at a kept:pause(), and all that is read is as it was before the change
--   kept:put(thing, field, source, item, value): value nil ends what was said. Only inside of a change
--   kept:valid(thing, field, source, item, at) -> value, made: what was said after the change `at`; at nil: now
--   kept:notice() -> whether another process wrote something. kept.changes is told of all that is written, here or there:
--     the id of the thing, "parts/" and its id when something was put on it or taken off, "doing/" and a name, "doing/any" for all of those
--   kept:erase(thing): removes all that was ever said about it. Only inside of a change. kept:finish_erasing(remove) has to be called afterwards, until there is no more to do; until then the files can still have it
--   What isn't done at once, as somebody would notice: kept:tidy() does a small piece of it -> whether there is more, and whether another process
--     is writing, so that nothing was done
--     what was changed is filed anew in kept.values (search.property_index), which finds things by what they say. Until then, kept:is_unread(thing)
--     the things of a kind are sorted by another field for the first time. Until then, not kept:is_sorted(kind, field)
local property_index = require("search.property_index")
local c_sqlite = require("c.sqlite")
local changes = require("object_store.change_tracking")
local memories = require("bind.memory")
local record_encoding = require("object_store.record_encoding")
local property = require("search.property")
local sqlite_database = require("object_store.sqlite_database")
local case_fold = require("unicode.folding")
local hash = require("web.hash")

local M = {}

--: local Statement = record_encoding.EncodedStatement
--: local Address = record_encoding.StatementAddress
--: StoreDatabaseOptions = { library = c_sqlite.Library, memory = memories.Memory, path = String, random_bytes = Function({ Number }, { String }), now_unix_seconds = Function({}, { Number }),
--:     now_ms = Function({}, { Number }), is_helped = Optional(Boolean) }
-- What is known of a change before it's stored, some of it only once f has run. says: packed. doing: whose undo it belongs to, "" for none
--: NewChange = { encoded_description = String, program_name = String, program_version = String, undo_name = String }
-- has_waited: Whether the change has already waited in a queue. If another process is writing, make_change then returns at once.
-- max_run_ms: After this time, the change is paused at the next pause_if_due(), and continue_change has to be called.
--: ChangeTiming = { has_waited = Boolean, max_run_ms = Number }
-- applied: It can be undone. undone: It can be redone. settled: Neither.
--: UndoState = OneOf("applied", "undone", "settled")
--: UndoDirection = OneOf("undo", "redo")
-- When a value was current. ended_by_change: nil if it still is.
--: StatementPeriod = { began_by_change = Number, ended_by_change = Optional(Number) }
-- position_key: Sorts the item among the others of its set.
--: SetItem = { item_number = Number, position_key = String }
--: StoredChange = { change_number = Number, made_at_unix_seconds = Number, encoded_description = String, program_name = String, program_version = String, encoded_addresses = String }
-- Who made a change, as far as undo has to know. doing: 0 for none
--: ChangeOrigin = { undo_name_number = Number, undone_change = Number }
-- doing: as in Making. undoes: the change that this one takes back, 0 for none. last: the thing of the address before. first: things from here on didn't exist before this change.
-- steps: how many differences led back from the texts that it has replaced, by their addresses, for when it replaces its own again
-- wrote: addresses; many of them are put together as one of `chunks`
--: ActiveChange = { change_number = Number, undo_name = String, undone_change = Number, address_parts = List(String), address_chunks = List(String), last_object_number = Number, first_new_object_number = Number, difference_counts = Map(String, Number) }
-- What `sorted` and `links` have of a thing, by what the row is
--: ListRow = { table = String, first_key = Number, second_key = Number, value = Optional(sqlite_database.SqliteValue) }
--: ListRowsByKey = Map(String, ListRow)
-- An address of a set, without who says it
--: SetItemAddress = { field = Number, item = Number }
-- A place in an order: what a thing is sorted by there
--: SortedPosition = { object_number = Number, sort_key = sqlite_database.SqliteValue }
--: SortOrder = { type_name_number = Number, field = Number }
--: SearchableObject = { object_number = Number, properties = List(property.Property) }
--: PreparedStatementsByName = Map(String, sqlite_database.PreparedStatement)
-- What belongs to one connection. While a change that takes long stands still, what is read comes over another one: it sees nothing of it
--: ConnectionState = { database = sqlite_database.Database, prepared_statements = PreparedStatementsByName, cached_records = Map(Number, List(Statement)), last_change_by_object = Map(Number, Number), cached_record_count = Number,
--:     unflushed_records = Map(Number, List(Statement)), previous_list_rows = Map(Number, ListRowsByKey), set_items_by_object = Map(Number, List(SetItemAddress)), is_field_written = Map(Number, Boolean), unflushed_record_count = Number,
--:     id_by_object_number = Map(Number, String), object_number_by_id = Map(String, Number), name_number_by_text = Map(String, Number), name_by_number = Map(Number, String), origin_by_change = Map(Number, ChangeOrigin),
--:     sort_fields_by_type = Map(Number, List(Number)), orders_fingerprint = Optional(String), unsorted_orders = List(SortOrder), cached_searchable_object = Optional(SearchableObject), active_change = Optional(ActiveChange) }
-- A change that runs in pieces. pause: stands still, at any time after until_ms. wrote: how many values so far; of: how many it will be, if
-- that's known. side: its own while it stands still. finish(): what is done at the end -> whether it was stored, or an error
--: PausableChange = { resume = Function({}, { Boolean }), suspend = Function({}, {}), suspend_at_ms = Number, written_value_count = Number, expected_value_count = Optional(Number), connection_state = Optional(ConnectionState), finish_change = Function({}, { Boolean }) }

local VERSION = 6
-- uses: which things ever named a content. dropped: contents that were erased and whose files may still be there, and since when.
local ERASING_TABLES_SQL = [=[
create table uses (hash blob, thing, primary key (hash, thing)) without rowid;
create index used on uses (thing);
create table dropped (hash blob primary key, time integer not null) without rowid;
]=]
-- What a store of a version lacks to be one of the next. What an even older one is, nobody has.
-- 3: which change took what back wasn't noted, so what was taken back until then stays so.
local UPGRADES = {
	[2] = "create table contents (hash blob primary key, size integer not null) without rowid",
	[3] = [[alter table changes add column undoes integer not null default 0;
alter table changes add column undone_by integer not null default 0;
update changes set undone = 2 where undone = 1]],
	[4] = "drop table words; drop table pieces; insert or replace into unread select n, 0 from things;" .. property_index.TABLES_SQL,
	-- Which things name the contents of before isn't known without reading all of them. Thing 0 stands for that, and keeps them.
	[5] = "alter table store add column has_erased integer not null default 0;" .. ERASING_TABLES_SQL .. "insert into uses select hash, 0 from contents",
}
--: is(UPGRADES, Map(Number, String))

-- sorted: what lists are made of. For each kind, its things by their titles, and by each other field that a list was once wanted by
-- (orders). Without things that were deleted.
-- orders.is_made: 0 while the things of the kind are still being sorted by that field, in the order of their titles; value and thing: the
-- last one that was.
-- links: what leads to a thing, also from those.
-- unread: things that aren't filed in the tables of search.property_index as they are now. done: of no use any more.
-- changes.n: in which order they came here, also those from other places; place and number: what they are everywhere.
-- contents: those that a change has ever named (object_store.content_files has the files).
-- store.has_erased: the log may still have what was erased.
-- undone: 1 taken back, by the change undone_by; 2: neither can be done about it any more. undoes: the change that this one takes back.
local TABLES_SQL = [[
create table store (place integer not null, last integer not null, settled integer not null, has_erased integer not null default 0);
create table names (n integer primary key, text text not null unique);
create table things (n integer primary key, id text not null unique, changed integer, record blob not null default x'');
create table long (thing, field, source, value blob not null, primary key (thing, field, source)) without rowid;
create table items (thing, field, source, item, made integer not null, value blob not null, primary key (thing, field, source, item)) without rowid;
create table past (thing, field, source, item, ended, made integer not null, value blob not null, primary key (thing, field, source, item, ended)) without rowid;
create table changes (n integer primary key, place integer not null, number integer not null, time integer not null, program integer not null,
	version integer not null, says blob not null, doing integer, undone integer not null default 0, wrote blob not null,
	undoes integer not null default 0, undone_by integer not null default 0);
create index doings on changes (doing, undone, n) where doing is not null;
create table sorted (kind, field, value, thing, primary key (kind, field, value, thing)) without rowid;
create table links (field, target, thing, primary key (field, target, thing)) without rowid;
create table orders (kind, field, is_made integer not null, value, thing, primary key (kind, field)) without rowid;
create table unread (thing integer primary key, done integer not null);
create table contents (hash blob primary key, size integer not null) without rowid;
]] .. ERASING_TABLES_SQL .. property_index.TABLES_SQL

local SQL = {
	last = "select last from store",
	advance = "update store set last = ?",
	store_log = "pragma wal_checkpoint(passive)",
	log_length = "pragma wal_checkpoint(noop)",
	store_all_log = "pragma wal_checkpoint(restart)",
	settle = "update store set settled = settled + 1",
	name = "select n from names where text = ?",
	names = "select n from names",
	text = "select text from names where n = ?",
	add_name = "insert into names (text) values (?) returning n",
	find = "select n from things where id = ?",
	newest = "select max(n) from things",
	thing = "select id, changed, record from things where n = ?",
	ids = "select n, id from things where n between ? and ?",
	add_thing = "insert into things (id) values (?) returning n",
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
	add_change = "insert into changes (n, place, number, time, program, version, says, doing, wrote, undoes) values (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
	maker = "select doing, undoes from changes where n = ?",
	undone_by = "select undone_by from changes where n = ?",
	wrote_since = "select n, wrote from changes where n > ? and n <= ? order by n limit ?",
	until_time = "select n from changes where time <= ? order by n desc limit 1",
	back = "select n from changes where doing = ? and undone = 0 order by n desc limit 1",
	forth = "select n from changes where doing = ? and undone = 1 order by n limit 1",
	all_back = "select doing, n from changes where doing is not null and undone = 0 order by n desc",
	all_forth = "select doing, undone_by from changes where doing is not null and undone = 1 order by undone_by desc",
	mark = "update changes set undone = ?, undone_by = ? where n = ?",
	no_forth = "update changes set undone = 2 where doing = ? and undone = 1",
	add_sorted = "insert or ignore into sorted values (?, ?, ?, ?)",
	drop_sorted = "delete from sorted where kind = ? and field = ? and value = ? and thing = ?",
	add_links = "insert or ignore into links values (?, ?, ?)",
	drop_links = "delete from links where field = ? and target = ? and thing = ?",
	linking = "select thing from links where field = ? and target = ? and thing > ? order by thing limit ?",
	first_sorted = "select thing, value from sorted where kind = ? and field = ? order by value, thing limit ?",
	next_sorted = "select thing, value from sorted where kind = ? and field = ? and (value, thing) > (?, ?) order by value, thing limit ?",
	orders = "select kind, field, is_made from orders",
	add_order = "insert or ignore into orders values (?, ?, ?, null, null)",
	order = "select value, thing from orders where kind = ? and field = ?",
	order_until = "update orders set value = ?, thing = ? where kind = ? and field = ?",
	order_made = "update orders set is_made = 1, value = null, thing = null where kind = ? and field = ?",
	add_unread = "insert or replace into unread values (?, 0)",
	next_unread = "select thing from unread order by thing limit ?",
	unread_after = "select thing from unread where thing > ? order by thing limit ?",
	drop_unread = "delete from unread where thing = ?",
	is_content = "select 1 from contents where hash = ?",
	add_content = "insert or ignore into contents values (?, ?)",
	is_unread = "select 1 from unread where thing = ?",
	add_use = "insert or ignore into uses values (?, ?)",
	uses_of = "select hash from uses where thing = ?",
	is_used = "select 1 from uses where hash = ? limit 1",
	drop_uses = "delete from uses where thing = ?",
	drop_content = "delete from contents where hash = ?",
	add_dropped = "insert or replace into dropped values (?, ?)",
	next_dropped = "select hash, time from dropped limit 1",
	drop_dropped = "delete from dropped where hash = ?",
	erase_record = "update things set record = x'', changed = null where n = ?",
	erase_long = "delete from long where thing = ?",
	erase_items = "delete from items where thing = ?",
	erase_past = "delete from past where thing = ?",
	restart_orders = "update orders set value = null, thing = null where thing = ? and is_made = 0",
	has_erased = "select has_erased from store",
	set_erased = "update store set has_erased = ?",
	empty_log = "pragma wal_checkpoint(truncate)",
}
--: is(SQL, Map(String, String))

-- What is deleted is overwritten in the file.
local SECURE_DELETE_SQL = "pragma secure_delete = on"

-- Values up to this many bytes are in the record of their thing, so that a new title doesn't write a book again.
local MAX_INLINE_VALUE_BYTES = 1000
-- From one whole past value to the next, there are at most so many differences.
local MAX_DIFFERENCE_COUNT = 1000
-- How many records are remembered, and how many changed ones wait before they are written.
local MAX_CACHED_RECORDS = 2000
-- As in object_store.sqlite_database.
local BUSY_TIMEOUT_MS, OPENING_BUSY_TIMEOUT_MS = 50, 5000
local MAX_UNFLUSHED_RECORDS = 1000
-- How many makers of changes are remembered.
local MAX_CACHED_ORIGINS = 1000
-- With another process that brings the log into the file, this one only does it from so many pages of 4 KB on. The other one can't begin
-- the log anew while somebody writes without a pause, and then it would grow until the disk is full.
local AUTOCHECKPOINT_PAGES = 16000
-- While the other one is at it, this one can't. If the log gets as long as this, who writes has to wait for it.
local MAX_LOG_PAGES = 64000
-- How much of a text a list is sorted by.
local MAX_SORT_KEY_BYTES = 200
-- So many addresses are put together at once.
local MAX_ADDRESS_PARTS = 4096
-- With more bytes of addresses than this, not each thing is told of one by one.
local MAX_NOTIFIED_ADDRESS_BYTES = 50000
-- How many things one piece of `tidy` sorts, or files at most, for which it takes no longer than about so many milliseconds. Whoever wants to write waits for it.
-- A test makes it small.
M.AMOUNTS = { things = 200 }
local AMOUNTS = M.AMOUNTS
local INDEXING_STEP_MS = 10
local StoreDatabase = {}
StoreDatabase.__index = StoreDatabase

local function clear_caches(self)
	--: is(self, StoreDatabase)
	--: returns()
	self.cached_records, self.last_change_by_object, self.cached_record_count, self.id_by_object_number, self.object_number_by_id, self.name_number_by_text, self.name_by_number, self.origin_by_change, self.cached_origin_count = {}, {}, 0, {}, {}, {}, {}, {}, 0
end

local function read_orders(self)
	--: is(self, StoreDatabase)
	--: returns()
	local orders, unmade = {}, {}
	--: is(orders, Map(Number, List(Number)))
	--: is(unmade, List(SortOrder))
	local query, all = self:get_prepared_statement("orders"), {}
	--: is(all, List(Number))
	query:for_each_row({}, function()
		for i = 1, 3 do all[#all + 1] = query:get_number(i) or 0 end
		local kind = query:get_number(1) or 0
		local fields = orders[kind] or {}
		fields[#fields + 1] = query:get_number(2) or 0
		orders[kind] = fields
		if query:get_number(3) == 0 then unmade[#unmade + 1] = { type_name_number = kind, field = query:get_number(2) or 0 } end
		return false
	end)
	-- Lists look anew when `orders` is another table.
	local now = table.concat(all, " ")
	if now ~= self.orders_fingerprint then self.sort_fields_by_type, self.unsorted_orders, self.orders_fingerprint = orders, unmade, now end
end

function M.open_store_database(options)
	--: is(options, StoreDatabaseOptions)
	--: returns(Optional(StoreDatabase), Optional(String))
	local database, why = sqlite_database.open_database(options.library, options.path)
	if not database then return nil, why end
	local db, version = database, 0
	local ok, reason = pcall(function()
		db:set_busy_timeout_ms(OPENING_BUSY_TIMEOUT_MS)
		db:execute(SECURE_DELETE_SQL)
		local asked = db:prepare("pragma user_version")
		asked:read_first_row({})
		version = asked:get_number(1) or 0
		if version == 0 then
			local is_done = db:run_transaction(function()
				-- Another process may have done it since.
				asked:read_first_row({})
				version = asked:get_number(1) or 0
				if version ~= 0 then return end
				db:execute(TABLES_SQL)
				db:execute("pragma user_version = " .. VERSION)
				-- The name of this place is one that nobody else can have. The person is no name, so 0 stays free for that.
				local name = db:prepare(SQL.add_name or "")
				name:read_first_row({ hash.hex_from_bytes(options.random_bytes(16)) })
				db:prepare("insert into store (place, last, settled) values (?, 0, 0)"):execute({ name:get_number(1) or 0 })
				version = VERSION
			end)
			if not is_done then error("another process is writing", 0) end
		end
		while version < VERSION do
			local is_done = db:run_transaction(function()
				asked:read_first_row({})
				version = asked:get_number(1) or 0
				local upgrade = UPGRADES[version]
				if version >= VERSION then return end
				if not upgrade then error("made by an older version", 0) end
				db:execute(upgrade)
				version = version + 1
				db:execute("pragma user_version = " .. version)
			end)
			if not is_done then error("another process is writing", 0) end
		end
		db:set_busy_timeout_ms(BUSY_TIMEOUT_MS)
	end)
	if not ok then
		db:close()
		return nil, "cannot open " .. options.path .. ": " .. reason
	elseif version ~= VERSION then
		db:close()
		return nil, "cannot open " .. options.path .. ": made by a newer version"
	end
	local records, waiting, before, ids, numbers, names, texts, orders, queries, unmade, wished = {}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {}
	local changed_at, items, written, makers = {}, {}, {}, {}
	--: is(makers, Map(Number, ChangeOrigin))
	--: is(changed_at, Map(Number, Number))
	--: is(items, Map(Number, List(SetItemAddress)))
	--: is(written, Map(Number, Boolean))
	--: is(wished, List(SortOrder))
	--: is(records, Map(Number, List(Statement)))
	--: is(waiting, Map(Number, List(Statement)))
	--: is(before, Map(Number, ListRowsByKey))
	--: is(ids, Map(Number, String))
	--: is(numbers, Map(String, Number))
	--: is(names, Map(String, Number))
	--: is(texts, Map(Number, String))
	--: is(orders, Map(Number, List(Number)))
	--: is(queries, PreparedStatementsByName)
	--: is(unmade, List(SortOrder))
	-- unmade: the orders that aren't made yet. folded: what the last thing that isn't filed says. values: what all others do, by search.property_index
	-- records: what was read lately, by thing; changed_at: the last change to each of those. waiting: those that this change has written to, not stored yet; before: their rows in
	-- `sorted` and `links` until then, and items: which addresses in sets they have; written: the fields that were written to. seen: the last change that `changes` was told of. orders: by kind
	local own = nil
	--: is(own, Optional(StoreDatabase))
	local values = property_index.create_property_index({ query_from_sql = function(sql)
		local kept = own or error("not open yet", 0)
		local known = kept.prepared_statements[sql]
		if known then return known end
		local made = kept.database:prepare(sql)
		kept.prepared_statements[sql] = made
		return made
	end, get_name_id = function(name, is_new)
		local kept = own
		if not kept then return nil end
		if is_new then return kept:ensure_name_number(name) end
		return kept:find_name_number(name)
	end, list_name_ids = function() return own and own:list_name_numbers() or {} end, now_ms = options.now_ms })
	local self = setmetatable({ property_index = values, database = db, random_bytes = options.random_bytes, now_unix_seconds = options.now_unix_seconds, memory = options.memory, prepared_statements = queries,
		changes = changes.create_change_log(), cached_records = records, last_change_by_object = changed_at, set_items_by_object = items, is_field_written = written, cached_record_count = 0, unflushed_records = waiting, unflushed_record_count = 0, previous_list_rows = before, id_by_object_number = ids, object_number_by_id = numbers,
		name_number_by_text = names, name_by_number = texts, sort_fields_by_type = orders, active_change = nil, last_notified_change = 0, place = 0, unsorted_orders = unmade, requested_orders = wished, cached_searchable_object = nil,
		is_helped = options.is_helped == true, max_log_pages = MAX_LOG_PAGES, origin_by_change = makers, cached_origin_count = 0, orders_fingerprint = nil, library = options.library, path = options.path,
		now_ms = options.now_ms, pausable_change = nil, spare_connection = nil }, StoreDatabase)
	--: is(self.orders_fingerprint, Optional(String))
	--: is(self.pausable_change, Optional(PausableChange))
	--: is(self.spare_connection, Optional(ConnectionState))
	-- going: the change that isn't done yet. spare: the other connection, once there was one that took long
	--: is(self.active_change, Optional(ActiveChange))
	--: is(self.cached_searchable_object, Optional(SearchableObject))
	own = self
	for name, sql in pairs(SQL) do self.prepared_statements[name] = db:prepare(sql) end
	local place = db:prepare("select place from store")
	place:read_first_row({})
	self.place = place:get_number(1) or 0
	self.last_notified_change = self:get_last_change_number()
	read_orders(self)
	-- Else, now and then, a change would wait for the disk, twice.
	if options.is_helped then db:execute(("pragma wal_autocheckpoint = %d"):format(AUTOCHECKPOINT_PAGES)) end
	return self
end

function StoreDatabase:close()
	--: returns()
	self.database:close()
	if self.spare_connection then self.spare_connection.database:close() end
end

function StoreDatabase:get_prepared_statement(name)
	--: is(name, String)
	--: returns(sqlite_database.PreparedStatement)
	local query = self.prepared_statements[name]
	if not query then error("no query " .. name, 0) end
	return query
end

function StoreDatabase:get_last_change_number()
	--: returns(Number)
	local last = self:get_prepared_statement("last")
	last:read_first_row({})
	return last:get_number(1) or 0
end

-- Everything until now survives a power cut from here on. False: another process is writing, and nothing was done.
function StoreDatabase:sync_to_disk()
	--: returns(Boolean)
	self.database:execute("pragma synchronous = full")
	local worked, is_done = pcall(function() return self.database:run_transaction(function() self:get_prepared_statement("settle"):execute({}) end) end)
	self.database:execute("pragma synchronous = normal")
	if not worked then error(is_done, 0) end
	return is_done
end

-- Brings the log into the file and waits for the disk -> how many pages the log has, and whether all of it was. For who helps others:
-- nobody has to wait for this, but it can take long.
function StoreDatabase:checkpoint_log()
	--: returns(Number, Boolean)
	local query = self:get_prepared_statement("store_log")
	query:read_first_row({})
	local pages, stored = query:get_number(2) or 0, query:get_number(3) or 0
	return pages, query:get_number(1) == 0 and pages == stored
end

-- Names and things --------------------------------------------------------------------------------------------------------

function StoreDatabase:find_name_number(text)
	--: is(text, String)
	--: returns(Optional(Number))
	local known = self.name_number_by_text[text]
	if known then return known end
	local query = self:get_prepared_statement("name")
	if not query:read_first_row({ text }) then return nil end
	local n = query:get_number(1) or 0
	self.name_number_by_text[text], self.name_by_number[n] = n, text
	return n
end

function StoreDatabase:ensure_name_number(text)
	--: is(text, String)
	--: returns(Number)
	if not record_encoding.is_utf8(text) then error("not a name: it isn't UTF-8", 0) end
	local known = self:find_name_number(text)
	if known then return known end
	local query = self:get_prepared_statement("add_name")
	query:read_first_row({ text })
	local n = query:get_number(1) or 0
	self.name_number_by_text[text], self.name_by_number[n] = n, text
	return n
end

function StoreDatabase:list_name_numbers()
	--: returns(List(Number))
	local all, query = {}, self:get_prepared_statement("names")
	--: is(all, List(Number))
	query:for_each_row({}, function()
		all[#all + 1] = query:get_number(1) or 0
		return false
	end)
	return all
end

function StoreDatabase:get_name(n)
	--: is(n, Number)
	--: returns(String)
	local known = self.name_by_number[n]
	if known then return known end
	local query = self:get_prepared_statement("text")
	query:read_first_row({ n })
	local text = query:get_text_or_blob(1) or ""
	self.name_number_by_text[text], self.name_by_number[n] = n, text
	return text
end

-- Nothing is a person's program.
function StoreDatabase:get_program_name(n)
	--: is(n, Number)
	--: returns(String)
	return n == 0 and "" or self:get_name(n)
end

function StoreDatabase:find_object_number(id)
	--: is(id, String)
	--: returns(Optional(Number))
	local known = self.object_number_by_id[id]
	if known then return known end
	local query = self:get_prepared_statement("find")
	if not query:read_first_row({ id }) then return nil end
	local n = query:get_number(1) or 0
	self.object_number_by_id[id], self.id_by_object_number[n] = n, id
	return n
end

-- Also one that nothing is said about yet, because something links to it.
function StoreDatabase:ensure_object_number(id)
	--: is(id, String)
	--: returns(Number)
	local known = self:find_object_number(id)
	if known then return known end
	local query = self:get_prepared_statement("add_thing")
	query:read_first_row({ id })
	local n = query:get_number(1) or 0
	self.object_number_by_id[id], self.id_by_object_number[n] = n, id
	return n
end

function StoreDatabase:get_object_id(object_number)
	--: is(object_number, Number)
	--: returns(String)
	local known = self.id_by_object_number[object_number]
	if known then return known end
	local query = self:get_prepared_statement("thing")
	query:read_first_row({ object_number })
	local id = query:get_text_or_blob(1) or ""
	self.object_number_by_id[id], self.id_by_object_number[object_number] = object_number, id
	return id
end

-- The ids of many things, in their order.
function StoreDatabase:list_object_ids(object_numbers, count)
	--: is(object_numbers, memories.UInt32s)
	--: is(count, Number)
	--: returns(List(String))
	local ids, places, query, first, last = {}, {}, self:get_prepared_statement("ids"), math.huge, 0
	--: is(ids, List(String))
	--: is(places, Map(Number, Number))
	for i = 0, count - 1 do
		local object_number = object_numbers:get(i)
		first, last = math.min(first, object_number), math.max(last, object_number)
		ids[i + 1], places[object_number] = "", i + 1
	end
	-- One after the other as they lie in the table is much faster than each by itself, unless most there are others.
	if last - first > count * 8 then
		for i = 1, count do ids[i] = self:get_object_id(object_numbers:get(i - 1)) end
		return ids
	end
	query:for_each_row({ first, last }, function()
		local place = places[query:get_number(1) or 0]
		if place then ids[place] = query:get_text_or_blob(2) or "" end
		return false
	end)
	return ids
end

-- Whether anything was ever said about it.
function StoreDatabase:was_ever_changed(object_number)
	--: is(object_number, Number)
	--: returns(Boolean)
	self:get_statements(object_number)
	return self.unflushed_records[object_number] ~= nil or self.last_change_by_object[object_number] ~= nil
end

-- What is said now --------------------------------------------------------------------------------------------------------

-- Whether nobody has mentioned it before this change.
function StoreDatabase:is_new_in_change(object_number)
	--: is(object_number, Number)
	--: returns(Boolean)
	local current = self.active_change
	return current ~= nil and object_number >= current.first_new_object_number and not self:was_ever_changed(object_number)
end

function StoreDatabase:get_statements(object_number)
	--: is(object_number, Number)
	--: returns(List(Statement))
	local known = self.unflushed_records[object_number] or self.cached_records[object_number]
	if known then return known end
	local query = self:get_prepared_statement("thing")
	local is_there = query:read_first_row({ object_number })
	local list, id = record_encoding.decode_record(is_there and query:get_text_or_blob(3) or ""), is_there and query:get_text_or_blob(1)
	if self.cached_record_count >= MAX_CACHED_RECORDS then self.cached_records, self.last_change_by_object, self.cached_record_count, self.id_by_object_number, self.object_number_by_id = {}, {}, 0, {}, {} end
	self.cached_records[object_number], self.cached_record_count, self.last_change_by_object[object_number] = list, self.cached_record_count + 1, query:get_number(2)
	-- Whoever reads a thing mostly wants its id as well.
	if id then self.id_by_object_number[object_number], self.object_number_by_id[id] = id, object_number end
	return list
end

local function find_statement(self, object_number, field, source)
	--: is(self, StoreDatabase)
	--: is(object_number, Number); is(field, Number); is(source, Number)
	--: returns(Optional(Statement), Optional(Number))
	for i, one in ipairs(self:get_statements(object_number)) do
		if one.field == field and one.source == source then return one, i end
	end
	return nil
end

local function read_complete_value(self, object_number, one)
	--: is(self, StoreDatabase)
	--: is(object_number, Number)
	--: is(one, Statement)
	--: returns(String)
	if one.bytes ~= "o" then return one.bytes end
	local query = self:get_prepared_statement("long")
	query:read_first_row({ object_number, one.field, one.source })
	return query:get_text_or_blob(1) or record_encoding.ENCODED_NULL
end

-- -> value, made, how many differences lead back from it
local function get_current_value(self, object_number, field, source, item)
	--: is(self, StoreDatabase)
	--: is(object_number, Number); is(field, Number); is(source, Number); is(item, Number)
	--: returns(Optional(String), Optional(Number), Optional(Number))
	if item == 0 then
		local one = find_statement(self, object_number, field, source)
		if one then return read_complete_value(self, object_number, one), one.made, one.steps end
	else
		local query = self:get_prepared_statement("item")
		if query:read_first_row({ object_number, field, source, item }) then return query:get_text_or_blob(2), query:get_number(1), 0 end
	end
	return nil
end

-- History -----------------------------------------------------------------------------------------------------------------

function StoreDatabase:get_statement_value(object_number, field, source, item, at_change)
	--: is(object_number, Number); is(field, Number); is(source, Number); is(item, Number)
	--: is(at_change, Optional(Number))
	--: returns(Optional(String), Optional(Number))
	if not at_change then
		local value, written_by_change = get_current_value(self, object_number, field, source, item)
		return value, written_by_change
	end
	local now, began = get_current_value(self, object_number, field, source, item)
	if now and began and began <= at_change then return now, began end
	local wanted, found, differences, made_then = at_change, nil, {}, nil
	--: is(found, Optional(String))
	--: is(differences, List(String))
	--: is(made_then, Optional(Number))
	-- The first that ended later is the one, if it had begun. If it's a difference, those after it are needed up to a whole one.
	local query, is_whole, is_there = self:get_prepared_statement("after"), false, true
	query:for_each_row({ object_number, field, source, item, wanted }, function()
		local value = query:get_text_or_blob(3) or ""
		if not made_then then
			made_then = query:get_number(1) or 0
			is_there = made_then <= wanted
			if not is_there then return true end
		end
		if record_encoding.is_difference(value) then
			differences[#differences + 1] = value
			return false
		end
		found, is_whole = value, true
		return true
	end)
	if not is_there then return nil end
	if not is_whole then
		-- What is so now began later, so without one that ended after it nothing was said then.
		if not now or not made_then then return nil end
		found = now
	end
	local value = found or ""
	for i = #differences, 1, -1 do value = record_encoding.apply_difference(differences[i] or "", value) end
	return value, made_then
end

-- All that was ever said about a thing: each address once. field: only of that one.
function StoreDatabase:list_statement_addresses(object_number, field)
	--: is(object_number, Number)
	--: is(field, Optional(Number))
	--: returns(List(Address))
	local list, known = {}, {}
	--: is(list, List(Address))
	--: is(known, Map(String, Boolean))
	local function add(f, source, item)
		--: is(f, Number); is(source, Number); is(item, Number)
		--: returns()
		local key = f .. " " .. source .. " " .. item
		if known[key] or field and f ~= field then return end
		known[key] = true
		list[#list + 1] = { thing = object_number, field = f, source = source, item = item }
	end
	for _, one in ipairs(self:get_statements(object_number)) do add(one.field, one.source, 0) end
	local items = self:get_prepared_statement(field and "items" or "all_items")
	items:for_each_row(field and { object_number, field } or { object_number }, function()
		add(items:get_number(1) or 0, items:get_number(2) or 0, items:get_number(3) or 0)
		return false
	end)
	-- From one address to the next, not over all that a long history has of each.
	local query, f, source, item = self:get_prepared_statement("next_past"), field or 0, -1, 0
	while query:read_first_row({ object_number, f, source, item }) do
		f, source, item = query:get_number(1) or 0, query:get_number(2) or 0, query:get_number(3) or 0
		if field and f ~= field then break end
		add(f, source, item)
	end
	return list
end

-- When what was said at an address began, the last first: at most `most` changes before `before`.
function StoreDatabase:list_statement_periods(address, before, max_count)
	--: is(address, Address)
	--: is(before, Number); is(max_count, Number)
	--: returns(List(StatementPeriod))
	local list = {}
	--: is(list, List(StatementPeriod))
	local object_number, field, source, item = address.thing, address.field, address.source, address.item
	-- The one that was so then may have begun before it.
	local after = self:get_prepared_statement("after")
	if after:read_first_row({ object_number, field, source, item, before - 1 }) then
		local written_by_change = after:get_number(1) or 0
		if written_by_change < before then list[1] = { began_by_change = written_by_change, ended_by_change = after:get_number(2) } end
	else
		local _, written_by_change = get_current_value(self, object_number, field, source, item)
		if written_by_change and written_by_change < before then list[1] = { began_by_change = written_by_change, ended_by_change = nil } end
	end
	local query = self:get_prepared_statement("before")
	query:for_each_row({ object_number, field, source, item, before, max_count }, function()
		list[#list + 1] = { began_by_change = query:get_number(1) or 0, ended_by_change = query:get_number(2) }
		return #list >= max_count
	end)
	return list
end

-- Whose word counts: a person's, else that of the program that wrote last.
function StoreDatabase:get_effective_value(object_number, field, item, at_change)
	--: is(object_number, Number); is(field, Number); is(item, Number)
	--: is(at_change, Optional(Number))
	--: returns(Optional(String), Number, Number)
	local value, written_by_change, by = nil, -1, 0
	--: is(value, Optional(String))
	local own, own_made = self:get_statement_value(object_number, field, 0, item, at_change)
	if own and own_made then return own, own_made, 0 end
	if not at_change and item == 0 then
		for _, one in ipairs(self:get_statements(object_number)) do
			if one.field == field and one.source ~= 0 and one.made > written_by_change then value, written_by_change, by = read_complete_value(self, object_number, one), one.made, one.source end
		end
		return value, written_by_change, by
	end
	local function hear(source)
		--: is(source, Number)
		--: returns()
		local other, when = self:get_statement_value(object_number, field, source, item, at_change)
		if other and when and when > written_by_change then value, written_by_change, by = other, when, source end
	end
	if at_change then
		for _, one in ipairs(self:list_statement_addresses(object_number, field)) do
			if one.item == item and one.source ~= 0 then hear(one.source) end
		end
	else
		local items = self:get_prepared_statement("items")
		local sources = {}
		--: is(sources, List(Number))
		items:for_each_row({ object_number, field }, function()
			if items:get_number(3) == item then sources[#sources + 1] = items:get_number(2) or 0 end
			return false
		end)
		for _, source in ipairs(sources) do hear(source) end
	end
	return value, written_by_change, by
end

-- The things in a set, in no order, each with its place among them.
function StoreDatabase:list_set_items(object_number, field, at_change)
	--: is(object_number, Number); is(field, Number)
	--: is(at_change, Optional(Number))
	--: returns(List(SetItem))
	local list, known = {}, {}
	--: is(list, List(SetItem))
	--: is(known, Map(Number, Boolean))
	local items = {}
	--: is(items, List(Number))
	if at_change then
		for _, one in ipairs(self:list_statement_addresses(object_number, field)) do items[#items + 1] = one.item end
	else
		local query = self:get_prepared_statement("items")
		query:for_each_row({ object_number, field }, function()
			items[#items + 1] = query:get_number(3) or 0
			return false
		end)
	end
	for _, item in ipairs(items) do
		if item ~= 0 and not known[item] then
			known[item] = true
			local value = self:get_effective_value(object_number, field, item, at_change)
			local place = value and record_encoding.decode_plain_value(value)
			if type(place) == "string" then list[#list + 1] = { item_number = item, position_key = place } end
		end
	end
	return list
end

-- Lists and links -----------------------------------------------------------------------------------------------------------

function StoreDatabase:is_deleted(object_number, at_change)
	--: is(object_number, Number)
	--: is(at_change, Optional(Number))
	--: returns(Boolean)
	local gone = self:find_name_number("gone")
	return gone ~= nil and (self:get_effective_value(object_number, gone, 0, at_change)) == "t"
end

-- 0 for none
function StoreDatabase:get_object_type(object_number, at_change)
	--: is(object_number, Number)
	--: is(at_change, Optional(Number))
	--: returns(Number)
	local field = self:find_name_number("kind")
	local value = field and self:get_effective_value(object_number, field, 0, at_change)
	local kind = value and record_encoding.decode_plain_value(value)
	return type(kind) == "string" and self:find_name_number(kind) or 0
end

-- At most so many bytes of a text, and whole characters.
local function truncate_text(text, most)
	--: is(text, String)
	--: is(most, Number)
	--: returns(String)
	while most < #text and (text:byte(most + 1) or 0) % 256 >= 128 and (text:byte(most + 1) or 0) < 192 do most = most - 1 end
	return text:sub(1, most)
end

M.truncate_text = truncate_text

-- What a thing is sorted by: numbers, then texts, for which small letters, accents and so on don't count, then those without.
function StoreDatabase:get_sort_key(object_number, field, at_change)
	--: is(object_number, Number); is(field, Number)
	--: is(at_change, Optional(Number))
	--: returns(sqlite_database.SqliteValue)
	local value = self:get_effective_value(object_number, field, 0, at_change)
	local plain = value and record_encoding.decode_plain_value(value)
	if type(plain) == "number" then return plain end
	if type(plain) == "string" then return case_fold(truncate_text(plain, MAX_SORT_KEY_BYTES)) end
	return sqlite_database.blob_from_bytes("")
end

local function get_type_rank(value)
	--: is(value, sqlite_database.SqliteValue)
	--: returns(Number)
	return type(value) == "number" and 1 or type(value) == "string" and 2 or 3
end

-- Whether a thing comes before another, by what they're sorted by; as the table `sorted` does it.
function M.comes_before(value, object_number, other_value, other)
	--: is(value, sqlite_database.SqliteValue); is(other_value, sqlite_database.SqliteValue)
	--: is(object_number, Number); is(other, Number)
	--: returns(Boolean)
	if type(value) == "number" and type(other_value) == "number" and value ~= other_value then return value < other_value end
	if type(value) == "string" and type(other_value) == "string" and value ~= other_value then return value < other_value end
	local a, b = get_type_rank(value), get_type_rank(other_value)
	if a ~= b then return a < b end
	return object_number < other
end

-- Forgets what the change has written until now and isn't stored.
local function discard_unflushed(self)
	--: is(self, StoreDatabase)
	--: returns()
	self.unflushed_records, self.previous_list_rows, self.set_items_by_object, self.is_field_written, self.unflushed_record_count = {}, {}, {}, {}, 0
end

-- The rows that `sorted` and `links` should have of a thing. Only inside of a change.
local function list_rows_of_object(self, object_number)
	--: is(self, StoreDatabase)
	--: is(object_number, Number)
	--: returns(ListRowsByKey)
	local found = {}
	--: is(found, ListRowsByKey)
	local list = self:get_statements(object_number)
	local items = self.set_items_by_object[object_number]
	if not items then
		local all = {}
		--: is(all, List(SetItemAddress))
		local query = self:get_prepared_statement("all_items")
		query:for_each_row({ object_number }, function()
			all[#all + 1] = { field = query:get_number(1) or 0, item = query:get_number(3) or 0 }
			return false
		end)
		items = all
		self.set_items_by_object[object_number] = all
	end
	if #list == 0 and #items == 0 then return found end
	local function add_link(field, target)
		--: is(field, Number); is(target, Number)
		--: returns()
		found["l" .. field .. " " .. target] = { table = "links", first_key = field, second_key = target, value = nil }
	end
	for _, one in ipairs(list) do
		local target = record_encoding.decode_link(one.bytes) and self:get_effective_value(object_number, one.field, 0, nil)
		target = target and record_encoding.decode_link(target)
		if target then add_link(one.field, target) end
	end
	for _, one in ipairs(items) do
		local value = self:get_effective_value(object_number, one.field, one.item, nil)
		if value and value ~= record_encoding.ENCODED_NULL then add_link(one.field, one.item) end
	end
	if self:is_deleted(object_number, nil) then return found end
	local kind = self:get_object_type(object_number, nil)
	for _, field in ipairs(self.sort_fields_by_type[kind] or {}) do
		local value = self:get_sort_key(object_number, field, nil)
		local key = type(value) == "number" and ("n%.17g"):format(value) or type(value) == "string" and "s" .. value or ""
		found["s" .. kind .. " " .. field .. " " .. key] = { table = "sorted", first_key = kind, second_key = field, value = value }
	end
	return found
end

local function add_order(self, kind, field, is_made)
	--: is(self, StoreDatabase)
	--: is(kind, Number); is(field, Number)
	--: is(is_made, Boolean)
	--: returns()
	self:get_prepared_statement("add_order"):execute({ kind, field, is_made and 1 or 0 })
	-- If the change comes to nothing, the table is as it was read, but this isn't.
	self.orders_fingerprint = "unknown"
	local order = { type_name_number = kind, field = field }
	--: is(order, SortOrder)
	if not is_made then self.unsorted_orders[#self.unsorted_orders + 1] = order end
	local fields = self.sort_fields_by_type[kind] or {}
	fields[#fields + 1] = field
	self.sort_fields_by_type[kind] = fields
end

-- Stores what the change has written until now.
local function flush_records(self, n)
	--: is(self, StoreDatabase)
	--: is(n, Number)
	--: returns()
	local object_numbers = {}
	--: is(object_numbers, List(Number))
	for object_number in pairs(self.unflushed_records) do object_numbers[#object_numbers + 1] = object_number end
	-- As they lie in the tables: that's three times as fast.
	table.sort(object_numbers)
	for _, object_number in ipairs(object_numbers) do
		self:pause_if_due()
		local list = self:get_statements(object_number)
		self:get_prepared_statement("keep_record"):execute({ sqlite_database.blob_from_bytes(record_encoding.encode_record(list)), n, object_number })
		-- By its title everything can be found, so each kind is sorted by that as soon as there's one.
		local kind = self:get_object_type(object_number, nil)
		if not self.sort_fields_by_type[kind] then add_order(self, kind, self:ensure_name_number("title"), true) end
		self:get_prepared_statement("add_unread"):execute({ object_number })
		if self.cached_searchable_object and self.cached_searchable_object.object_number == object_number then self.cached_searchable_object = nil end
		local before, after = self.previous_list_rows[object_number] or {}, list_rows_of_object(self, object_number)
		for key, row in pairs(before) do
			if not after[key] then
				self:get_prepared_statement("drop_" .. row.table):execute(row.value and { row.first_key, row.second_key, row.value, object_number } or { row.first_key, row.second_key, object_number })
			end
		end
		for key, row in pairs(after) do
			-- What is still being sorted may not have the row that it should have.
			if not before[key] or row.table == "sorted" and not self:is_sorted(row.first_key, row.second_key) then
				self:get_prepared_statement("add_" .. row.table):execute(row.value and { row.first_key, row.second_key, row.value, object_number } or { row.first_key, row.second_key, object_number })
			end
		end
	end
	discard_unflushed(self)
end

-- What was put until now is found from here on, also in the middle of a change.
function StoreDatabase:flush()
	--: returns()
	if self.active_change then flush_records(self, self.active_change.change_number) end
end

-- What is still being sorted.
function StoreDatabase:list_unsorted_orders()
	--: returns(List(SortOrder))
	return self.unsorted_orders
end

-- What the things of a kind are sorted by, or being sorted by.
function StoreDatabase:list_sort_fields(kind)
	--: is(kind, Number)
	--: returns(List(Number))
	local none = {}
	--: is(none, List(Number))
	return self.sort_fields_by_type[kind] or none
end

function StoreDatabase:is_being_sorted(kind, field)
	--: is(kind, Number); is(field, Number)
	--: returns(Boolean)
	for _, one in ipairs(self.unsorted_orders) do if one.type_name_number == kind and one.field == field then return true end end
	return false
end

-- The largest number that a thing has.
function StoreDatabase:get_max_object_number()
	--: returns(Number)
	local query = self:get_prepared_statement("newest")
	query:read_first_row({})
	return query:get_number(1) or 0
end

function StoreDatabase:is_sorted(kind, field)
	--: is(kind, Number); is(field, Number)
	--: returns(Boolean)
	local is_there = false
	for _, one in ipairs(self.sort_fields_by_type[kind] or {}) do is_there = is_there or one == field end
	for _, one in ipairs(self.unsorted_orders) do if one.type_name_number == kind and one.field == field then return false end end
	return is_there
end

-- All kinds that there ever were.
function StoreDatabase:list_object_types()
	--: returns(List(Number))
	local kinds = {}
	--: is(kinds, List(Number))
	for kind in pairs(self.sort_fields_by_type) do kinds[#kinds + 1] = kind end
	table.sort(kinds)
	return kinds
end

-- A change that doesn't wait for another process. -> whether it was done
local function try_transaction(self, f)
	--: is(self, StoreDatabase)
	--: is(f, Function({}, {}))
	--: returns(Boolean)
	self.database:set_busy_timeout_ms(0)
	local worked, is_done = pcall(function() return self.database:run_transaction(f) end)
	self.database:set_busy_timeout_ms(BUSY_TIMEOUT_MS)
	if not worked then error(is_done, 0) end
	return is_done
end

-- Has the things of a kind sorted by a field from now on, which `tidy` does. If another process is writing, `has_orders` does it later.
function StoreDatabase:request_order(kind, field)
	--: is(kind, Number); is(field, Number)
	--: returns()
	-- `has_orders` is at it.
	for _, one in ipairs(self.requested_orders) do if one.type_name_number == kind and one.field == field then return end end
	local function add()
		read_orders(self)
		for _, one in ipairs(self.sort_fields_by_type[kind] or {}) do if one == field then return end end
		local title = self:ensure_name_number("title")
		-- Nothing is of this kind yet, and what comes later has to be found by its title, too.
		if not self.sort_fields_by_type[kind] then add_order(self, kind, title, true) end
		if field ~= title then add_order(self, kind, field, false) end
	end
	if self.active_change then return add() end
	if try_transaction(self, add) then return end
	local wish = { type_name_number = kind, field = field }
	--: is(wish, SortOrder)
	self.requested_orders[#self.requested_orders + 1] = wish
end

-- Whether all that should be sorted is. As long as it isn't, whoever waits for that has to ask again: another process may be the one that
-- sorts, and none has to say when it's done.
function StoreDatabase:retry_requested_orders()
	--: returns(Boolean)
	if self.active_change then return false end
	local wished = self.requested_orders
	self.requested_orders = {}
	for _, one in ipairs(wished) do self:request_order(one.type_name_number, one.field) end
	if self.unsorted_orders[1] then read_orders(self) end
	return self.requested_orders[1] == nil and self.unsorted_orders[1] == nil
end

-- The next things of a kind in the order of a field, at most `most`: f(thing, by). after: nil for the first ones, else the last one before.
-- Asked again and again, nothing stays open, so changes can be made in between.
function StoreDatabase:for_each_sorted_object(kind, field, after, max_count, f)
	--: is(kind, Number); is(field, Number); is(max_count, Number)
	--: is(after, Optional(SortedPosition))
	--: is(f, Function({ Number, Function({}, { sqlite_database.SqliteValue }) }, {}))
	--: returns()
	local query = self:get_prepared_statement(after and "next_sorted" or "first_sorted")
	local function by()
		--: returns(sqlite_database.SqliteValue)
		return query:get_number(2) or query:is_blob(2) and sqlite_database.blob_from_bytes("") or query:get_text_or_blob(2) or ""
	end
	query:for_each_row(after and { kind, field, after.sort_key, after.object_number, max_count } or { kind, field, max_count }, function()
		f(query:get_number(1) or 0, by)
		return false
	end)
end

-- The thing that this one is a part of.
function StoreDatabase:get_parent(object_number, at_change)
	--: is(object_number, Number)
	--: is(at_change, Optional(Number))
	--: returns(Optional(Number))
	local of = self:find_name_number("of")
	local value = of and self:get_effective_value(object_number, of, 0, at_change)
	return value and record_encoding.decode_link(value) or nil
end

-- What leads to a thing through a field: at most `most` things with larger numbers than `after`, by their numbers.
function StoreDatabase:list_linking_objects(field, target, after, max_count)
	--: is(field, Number); is(target, Number); is(after, Number); is(max_count, Number)
	--: returns(List(Number))
	local list = {}
	--: is(list, List(Number))
	-- What this change has written so far isn't in the tables yet.
	if self.is_field_written[field] then self:flush() end
	local query = self:get_prepared_statement("linking")
	query:for_each_row({ field, target, after, max_count }, function()
		list[#list + 1] = query:get_number(1) or 0
		return false
	end)
	return list
end

-- Finding -----------------------------------------------------------------------------------------------------------------

-- What a thing says and somebody could look for.
local function list_properties(self, object_number, at_change)
	--: is(self, StoreDatabase); is(object_number, Number); is(at_change, Optional(Number))
	--: returns(List(property.Property))
	local all, seen, kind, where = {}, {}, self:find_name_number("kind"), self:find_name_number("where")
	--: is(all, List(property.Property))
	--: is(seen, Map(Number, Boolean))
	local function add(field)
		--: is(field, Number)
		--: returns()
		-- Nobody looks for a kind or a place by typing.
		if seen[field] or field == kind or field == where then return end
		seen[field] = true
		local value = self:get_effective_value(object_number, field, 0, at_change)
		local plain = value and record_encoding.decode_plain_value(value)
		if plain == nil then return end
		local name = self:get_name(field)
		if type(plain) == "string" then all[#all + 1] = { discriminator = "text", name = name, text = plain }
		elseif type(plain) == "boolean" then all[#all + 1] = { discriminator = "yes or no", name = name, is_true = plain }
		else
			-- Nothing here says which of the two it is.
			all[#all + 1] = { discriminator = "number", name = name, number = plain }
			all[#all + 1] = { discriminator = "time", name = name, unix_seconds = plain }
		end
	end
	if at_change then
		for _, one in ipairs(self:list_statement_addresses(object_number, nil)) do if one.item == 0 then add(one.field) end end
	else
		for _, one in ipairs(self:get_statements(object_number)) do add(one.field) end
	end
	return all
end

-- What somebody could find a thing by, after a change or now, for property.fits_folded.
function StoreDatabase:get_searchable_properties(object_number, at_change)
	--: is(object_number, Number); is(at_change, Optional(Number))
	--: returns(List(property.Property))
	if at_change or self.active_change then return property.case_fold_properties(list_properties(self, object_number, at_change)) end
	local known = self.cached_searchable_object
	if known and known.object_number == object_number then return known.properties end
	local properties = not self:is_unindexed(object_number) and self.property_index:read_record(object_number) or property.case_fold_properties(list_properties(self, object_number, nil))
	local folded = { object_number = object_number, properties = properties }
	--: is(folded, SearchableObject)
	self.cached_searchable_object = folded
	return properties
end

function StoreDatabase:is_unindexed(object_number)
	--: is(object_number, Number)
	--: returns(Boolean)
	return self:get_prepared_statement("is_unread"):read_first_row({ object_number })
end

-- At most `most` things with larger numbers than `after` that aren't filed as they are now.
function StoreDatabase:list_unindexed_objects(after, max_count)
	--: is(after, Number); is(max_count, Number)
	--: returns(List(Number))
	local list = {}
	--: is(list, List(Number))
	local query = self:get_prepared_statement("unread_after")
	query:for_each_row({ after, max_count }, function()
		list[#list + 1] = query:get_number(1) or 0
		return false
	end)
	return list
end

-- Sorts some more things of a kind by a field.
local function sort_next_objects(self, kind, field)
	--: is(self, StoreDatabase)
	--: is(kind, Number); is(field, Number)
	--: returns()
	local order, object_numbers, last = self:get_prepared_statement("order"), {}, nil
	--: is(object_numbers, List(Number))
	--: is(last, Optional(SortedPosition))
	if not order:read_first_row({ kind, field }) then return end
	local object_number = order:get_number(2)
	if object_number then last = { object_number = object_number, sort_key = order:get_number(1) or order:is_blob(1) and sqlite_database.blob_from_bytes("") or order:get_text_or_blob(1) or "" } end
	self:for_each_sorted_object(kind, self:find_name_number("title") or 0, last, AMOUNTS.things, function(one, by)
		object_numbers[#object_numbers + 1] = one
		last = { object_number = one, sort_key = by() }
	end)
	for _, one in ipairs(object_numbers) do self:get_prepared_statement("add_sorted"):execute({ kind, field, self:get_sort_key(one, field, nil), one }) end
	local reached = last
	if reached and #object_numbers == AMOUNTS.things then
		self:get_prepared_statement("order_until"):execute({ reached.sort_key, reached.object_number, kind, field })
	else
		self:get_prepared_statement("order_made"):execute({ kind, field })
		read_orders(self)
	end
end

-- -> whether there may be more, and whether nothing was done. If another process is writing, nothing is done: who writes for a person comes first.
function StoreDatabase:process_pending_work()
	--: returns(Boolean, Boolean)
	if self.active_change then return false, false end
	-- Another process may have asked for a list by another field, which is no change that `notice` sees.
	read_orders(self)
	local next_order = self.unsorted_orders[1]
	local query = self:get_prepared_statement("next_unread")
	if not next_order and not query:read_first_row({ 1 }) then return false, false end
	local is_done = try_transaction(self, function()
		-- It may be of what another process has written since.
		self:detect_external_changes()
		-- What was sorted there is no change that `notice` sees.
		read_orders(self)
		local order = self.unsorted_orders[1]
		if order then return sort_next_objects(self, order.type_name_number, order.field) end
		local object_numbers, until_ms = {}, self.now_ms() + INDEXING_STEP_MS
		--: is(object_numbers, List(Number))
		query:for_each_row({ AMOUNTS.things }, function()
			object_numbers[#object_numbers + 1] = query:get_number(1) or 0
			return false
		end)
		for i, object_number in ipairs(object_numbers) do
			if i > 1 and self.now_ms() >= until_ms then break end
			self.property_index:set_properties(object_number, not self:is_deleted(object_number, nil) and list_properties(self, object_number, nil) or nil)
			self:get_prepared_statement("drop_unread"):execute({ object_number })
		end
	end)
	return true, not is_done
end

-- Changes -----------------------------------------------------------------------------------------------------------------

-- Tells `changes` of what one change wrote.
local function notify_changed_objects(self, n, wrote)
	--: is(self, StoreDatabase)
	--: is(n, Number)
	--: is(wrote, String)
	--: returns()
	local of, last = self:find_name_number("of"), 0
	record_encoding.for_each_address(wrote, function(object_number, field, source)
		--: is(object_number, Number); is(field, Number); is(source, Number)
		if object_number ~= last then
			last = object_number
			self.changes:record_change(self:get_object_id(object_number))
		end
		if field ~= of then return end
		for _, at in ipairs({ n - 1, n }) do
			local value = self:get_statement_value(object_number, field, source, 0, at)
			local target = value and record_encoding.decode_link(value)
			if target then self.changes:record_change("parts/" .. self:get_object_id(target)) end
		end
	end)
end

function StoreDatabase:detect_external_changes()
	--: returns(Boolean)
	-- What was sorted there is no change.
	if self.unsorted_orders[1] then read_orders(self) end
	local last = self:get_last_change_number()
	if last == self.last_notified_change then return false end
	local new = {}
	--: is(new, List({ n = Number, wrote = String }))
	local query = self:get_prepared_statement("wrote_since")
	query:for_each_row({ self.last_notified_change, last, 2 ^ 31 }, function()
		new[#new + 1] = { n = query:get_number(1) or 0, wrote = query:get_text_or_blob(2) or "" }
		return false
	end)
	clear_caches(self)
	read_orders(self)
	self.last_notified_change, self.cached_searchable_object = last, nil
	local size = 0
	for _, one in ipairs(new) do size = size + #one.wrote end
	if size > MAX_NOTIFIED_ADDRESS_BYTES then
		self.changes:record_change_to_all_keys()
		return true
	end
	for _, one in ipairs(new) do notify_changed_objects(self, one.n, one.wrote) end
	-- Their undo, too: which one isn't written down.
	self.changes:record_change("doing/*")
	self.changes:record_change("doing/any")
	return true
end

-- Keeps the log from filling the disk, however fast somebody writes and however slow the disk is.
local function checkpoint_long_log(self)
	--: is(self, StoreDatabase)
	--: returns()
	local length = self:get_prepared_statement("log_length")
	length:read_first_row({})
	local pages = length:get_number(2) or 0
	if pages < self.max_log_pages then return end
	self.database:set_busy_timeout_ms(OPENING_BUSY_TIMEOUT_MS)
	local all = self:get_prepared_statement("store_all_log")
	all:read_first_row({})
	self.database:set_busy_timeout_ms(BUSY_TIMEOUT_MS)
	-- If somebody reads it all the time, or the disk is that slow, not every change from now on has to wait for that.
	self.max_log_pages = all:get_number(1) == 0 and MAX_LOG_PAGES or pages + AUTOCHECKPOINT_PAGES
end

-- The connection that is used, with all that belongs to it.
local function get_connection_state(self)
	--: is(self, StoreDatabase)
	--: returns(ConnectionState)
	return { database = self.database, prepared_statements = self.prepared_statements, cached_records = self.cached_records, last_change_by_object = self.last_change_by_object, cached_record_count = self.cached_record_count,
		unflushed_records = self.unflushed_records, previous_list_rows = self.previous_list_rows, set_items_by_object = self.set_items_by_object, is_field_written = self.is_field_written, unflushed_record_count = self.unflushed_record_count, id_by_object_number = self.id_by_object_number, object_number_by_id = self.object_number_by_id,
		name_number_by_text = self.name_number_by_text, name_by_number = self.name_by_number, origin_by_change = self.origin_by_change, sort_fields_by_type = self.sort_fields_by_type, orders_fingerprint = self.orders_fingerprint, unsorted_orders = self.unsorted_orders,
		cached_searchable_object = self.cached_searchable_object, active_change = self.active_change }
end

local function set_connection_state(self, side)
	--: is(self, StoreDatabase)
	--: is(side, ConnectionState)
	--: returns()
	self.database, self.prepared_statements, self.cached_records, self.last_change_by_object, self.cached_record_count = side.database, side.prepared_statements, side.cached_records, side.last_change_by_object, side.cached_record_count
	self.unflushed_records, self.previous_list_rows, self.set_items_by_object, self.is_field_written, self.unflushed_record_count = side.unflushed_records, side.previous_list_rows, side.set_items_by_object, side.is_field_written, side.unflushed_record_count
	self.id_by_object_number, self.object_number_by_id, self.name_number_by_text, self.name_by_number, self.origin_by_change = side.id_by_object_number, side.object_number_by_id, side.name_number_by_text, side.name_by_number, side.origin_by_change
	self.sort_fields_by_type, self.orders_fingerprint, self.unsorted_orders, self.cached_searchable_object, self.active_change = side.sort_fields_by_type, side.orders_fingerprint, side.unsorted_orders, side.cached_searchable_object, side.active_change
end

-- From here on, what is read is as it was before the change that stands still. -> false: there's no other connection for that
local function switch_connection(self, going)
	--: is(self, StoreDatabase)
	--: is(going, PausableChange)
	--: returns(Boolean)
	local own, spare = get_connection_state(self), self.spare_connection
	local worked, ready = pcall(function()
		if spare then
			set_connection_state(self, spare)
		else
			local database = sqlite_database.open_database(self.library, self.path)
			if not database then return false end
			database:execute(SECURE_DELETE_SQL)
			local queries = {}
			--: is(queries, PreparedStatementsByName)
			for name, sql in pairs(SQL) do queries[name] = database:prepare(sql) end
			if self.is_helped then database:execute(("pragma wal_autocheckpoint = %d"):format(AUTOCHECKPOINT_PAGES)) end
			self.database, self.prepared_statements = database, queries
		end
		-- What was remembered is of the other one, or old.
		discard_unflushed(self)
		clear_caches(self)
		self.orders_fingerprint, self.cached_searchable_object, self.active_change = nil, nil, nil
		read_orders(self)
		return true
	end)
	if not worked then ready = nil end
	if ready then
		self.spare_connection, going.connection_state = nil, own
	else
		set_connection_state(self, own)
	end
	return ready == true
end

-- Goes on with the change that isn't done, for about so long. -> whether it's stored now; an error if it failed
function StoreDatabase:continue_change(ms)
	--: is(ms, Number)
	--: returns(Boolean)
	local going = self.pausable_change
	if not going then error("no change is under way", 0) end
	going.suspend_at_ms = self.now_ms() + ms
	local side = going.connection_state
	if side then
		self.spare_connection, going.connection_state = get_connection_state(self), nil
		set_connection_state(self, side)
	end
	while not going.resume() do
		if switch_connection(self, going) then return false end
		-- Then it stands still for nothing.
		going.suspend_at_ms = math.huge
	end
	self.pausable_change = nil
	return going.finish_change()
end

-- A change that takes long can stand still here for a while. Everybody else goes on, and sees nothing of it.
function StoreDatabase:pause_if_due()
	--: returns()
	local going = self.pausable_change
	if going and self.active_change and self.now_ms() >= going.suspend_at_ms then going.suspend() end
end

-- How many values the change that is under way has written, and of how many, if that's known; nil if there is none.
function StoreDatabase:get_change_progress()
	--: returns(Optional(Number), Optional(Number))
	local going = self.pausable_change
	if not going then return nil end
	return going.written_value_count, going.expected_value_count
end

-- Whoever writes knows how many values it will be.
function StoreDatabase:set_expected_value_count(count)
	--: is(count, Number)
	--: returns()
	if self.pausable_change then self.pausable_change.expected_value_count = count end
end

-- is_again: it waited its turn already, so if another process still writes, that's said at once. ms: for how long f may run before it stands
-- still, nil: until it's done
function StoreDatabase:make_change(making, f, timing)
	--: is(making, NewChange)
	--: is(f, Function({}, {}))
	--: is(timing, ChangeTiming)
	--: returns(Boolean)
	if self.active_change then error("a change inside of a change", 0) end
	-- This process is the one that writes.
	if self.pausable_change then return false end
	local wrote, n, is_done, why = "", 0, false, nil --: is(why, Optional(String))
	local database = self.database
	local function run()
		local worked, is_done_or_why = pcall(function()
			return database:run_transaction(function()
				-- Nobody else can write any more, so what f reads is what there is.
				self:detect_external_changes()
				read_orders(self)
				n = self:get_last_change_number() + 1
				local parts, chunks, led = {}, {}, {}
				--: is(parts, List(String))
				--: is(chunks, List(String))
				--: is(led, Map(String, Number))
				local newest = self:get_prepared_statement("newest")
				newest:read_first_row({})
				local current = { change_number = n, undo_name = making.undo_name, undone_change = 0, address_parts = parts, address_chunks = chunks, last_object_number = 0, first_new_object_number = (newest:get_number(1) or 0) + 1, difference_counts = led }
				--: is(current, ActiveChange)
				self.active_change = current
				f()
				flush_records(self, n)
				wrote = table.concat(current.address_chunks) .. table.concat(current.address_parts)
				if wrote == "" then return end
				local doing = making.undo_name ~= "" and self:ensure_name_number(making.undo_name) or nil
				if doing then self:get_prepared_statement("no_forth"):execute({ doing }) end
				self:get_prepared_statement("add_change"):execute({ n, self.place, n, self.now_unix_seconds(), making.program_name == "" and 0 or self:ensure_name_number(making.program_name),
					self:ensure_name_number(making.program_version), sqlite_database.blob_from_bytes(making.encoded_description), doing or sqlite_database.NULL, sqlite_database.blob_from_bytes(wrote), current.undone_change })
				self:get_prepared_statement("advance"):execute({ n })
			end)
		end)
		if worked then is_done = is_done_or_why else why = is_done_or_why end
	end
	local function finish()
		--: returns(Boolean)
		self.active_change = nil
		if timing.has_waited then database:set_busy_timeout_ms(BUSY_TIMEOUT_MS) end
		if not is_done and not why then return false end
		if why or wrote == "" then
			-- What was read or made meanwhile may be of what isn't there now.
			discard_unflushed(self)
			clear_caches(self)
			read_orders(self)
			self.cached_searchable_object = nil
		end
		if why then error(why, 0) end
		if wrote == "" then return true end
		if self.is_helped then checkpoint_long_log(self) end
		self.last_notified_change = n
		if #wrote > MAX_NOTIFIED_ADDRESS_BYTES then self.changes:record_change_to_all_keys() else notify_changed_objects(self, n, wrote) end
		if making.undo_name ~= "" then
			self.changes:record_change("doing/" .. making.undo_name)
			self.changes:record_change("doing/any")
		end
		return true
	end
	if timing.has_waited then database:set_busy_timeout_ms(0) end
	local function pause() end
	local going = { resume = function() return true end, suspend = pause, suspend_at_ms = 0, written_value_count = 0, expected_value_count = nil, connection_state = nil, finish_change = finish }
	--: is(going, PausableChange)
	going.resume = create_step_function(function(stand_still)
		going.suspend = stand_still
		run()
	end)
	self.pausable_change = going
	return self:continue_change(timing.max_run_ms)
end

-- Who made a change. What takes back another has no undo of its own.
local function get_change_origin(self, n)
	--: is(self, StoreDatabase)
	--: is(n, Number)
	--: returns(ChangeOrigin)
	local known = self.origin_by_change[n]
	if known then return known end
	local query = self:get_prepared_statement("maker")
	query:read_first_row({ n })
	local maker = { undo_name_number = query:get_number(1) or 0, undone_change = query:get_number(2) or 0 }
	--: is(maker, ChangeOrigin)
	self.origin_by_change[n], self.cached_origin_count = maker, self.cached_origin_count + 1
	if self.cached_origin_count > MAX_CACHED_ORIGINS then self.origin_by_change, self.cached_origin_count = { [n] = maker }, 1 end
	return maker
end

-- Whose word a value is that was written by the change `made`: whoever takes something back says again what somebody said before, and doesn't
-- mean it themselves. -> the number of that change
function StoreDatabase:find_original_change(address, value, written_by_change)
	--: is(address, Address)
	--: is(value, String); is(written_by_change, Number)
	--: returns(Number)
	local by = written_by_change
	while true do
		local current = self.active_change
		local undoes = current and by == current.change_number and current.undone_change or get_change_origin(self, by).undone_change
		if undoes == 0 then return by end
		local before, when = self:get_statement_value(address.thing, address.field, address.source, address.item, undoes - 1)
		if before ~= value or not when then return by end
		by = when
	end
end

-- Whether somebody else can take back what is said here already, so that whoever says the same has to be noted, too.
local function can_be_undone_by_others(self, address, value, written_by_change)
	--: is(self, StoreDatabase)
	--: is(address, Address)
	--: is(value, String); is(written_by_change, Number)
	--: returns(Boolean)
	local current = self.active_change
	if not current or current.undo_name == "" or written_by_change == current.change_number then return false end
	local doing = get_change_origin(self, self:find_original_change(address, value, written_by_change)).undo_name_number
	return doing ~= 0 and doing ~= self:find_name_number(current.undo_name)
end

-- is_new: it's noted as said now also if the same was said before.
function StoreDatabase:write_statement(object_number, field, source, item, value, is_new)
	--: is(object_number, Number); is(field, Number); is(source, Number); is(item, Number)
	--: is(value, Optional(String))
	--: is(is_new, Optional(Boolean))
	--: returns()
	local current = self.active_change
	if not current then error("nothing is written outside of a change", 0) end
	self:pause_if_due()
	if self.pausable_change then self.pausable_change.written_value_count = self.pausable_change.written_value_count + 1 end
	local n = current.change_number
	local old, written_by_change, steps = get_current_value(self, object_number, field, source, item)
	if old == value and (not old or not written_by_change or written_by_change == n
		or not is_new and not can_be_undone_by_others(self, { thing = object_number, field = field, source = source, item = item }, old, written_by_change)) then return end
	-- Kinds are looked up by their numbers.
	local kind = value and field == self:find_name_number("kind") and record_encoding.decode_plain_value(value)
	if type(kind) == "string" then self:ensure_name_number(kind) end
	if value then
		local content, size = record_encoding.decode_content_reference(value)
		if content then
			self:get_prepared_statement("add_content"):execute({ sqlite_database.blob_from_bytes(content), size })
			self:get_prepared_statement("add_use"):execute({ sqlite_database.blob_from_bytes(content), object_number })
		end
	end
	if self.unflushed_record_count >= MAX_UNFLUSHED_RECORDS and not self.unflushed_records[object_number] then flush_records(self, n) end
	local is_first = false
	--: is(is_first, Boolean)
	if not self.unflushed_records[object_number] then
		self:get_statements(object_number)
		is_first = self.last_change_by_object[object_number] ~= n
		-- Of what is new, nothing is in any table yet.
		local is_unknown = object_number >= current.first_new_object_number and not self:was_ever_changed(object_number)
		local none, nothing = {}, {}
		--: is(none, List(Statement))
		--: is(nothing, ListRowsByKey)
		self.previous_list_rows[object_number] = is_unknown and nothing or list_rows_of_object(self, object_number)
		self.unflushed_records[object_number], self.unflushed_record_count = is_unknown and none or self:get_statements(object_number), self.unflushed_record_count + 1
		-- From here on it's only that one.
		if self.cached_records[object_number] then self.cached_records[object_number], self.cached_record_count = nil, self.cached_record_count - 1 end
	end
	if written_by_change ~= n then
		if #current.address_parts >= MAX_ADDRESS_PARTS then current.address_chunks[#current.address_chunks + 1], current.address_parts = table.concat(current.address_parts), {} end
		current.address_parts[#current.address_parts + 1] = record_encoding.encode_address({ thing = object_number, field = field, source = source, item = item }, current.last_object_number)
		current.last_object_number = object_number
	end
	local address, was_here = record_encoding.encode_address({ thing = object_number, field = field, source = source, item = item }, 0), false
	--: is(was_here, Boolean)
	if written_by_change == n or not written_by_change and not is_first then
		-- Maybe this change has written here before. What was there until then may be kept as a difference from what goes now.
		local query = self:get_prepared_statement("after")
		old, written_by_change, steps, was_here = nil, nil, 0, true
		if query:read_first_row({ object_number, field, source, item, n - 1 }) then
			steps = current.difference_counts[address]
			old, written_by_change = self:get_statement_value(object_number, field, source, item, n - 1)
			self:get_prepared_statement("drop_past"):execute({ object_number, field, source, item, n })
		end
	end
	local led, began = 0, n
	if old and written_by_change and old == value and was_here then
		-- It's as it was before the change.
		led, began = steps or 0, written_by_change
	elseif old and written_by_change then
		if (steps or 0) > 0 then current.difference_counts[address] = steps end
		local difference = value and item == 0 and (steps or 0) < MAX_DIFFERENCE_COUNT and record_encoding.encode_difference(old, value) or nil
		if difference then led = (steps or 0) + 1 end
		self:get_prepared_statement("keep_past"):execute({ object_number, field, source, item, n, written_by_change, sqlite_database.blob_from_bytes(difference or old) })
	end
	self.is_field_written[field] = true
	if item ~= 0 then
		self.set_items_by_object[object_number] = nil
		if value then
			self:get_prepared_statement("keep_item"):execute({ object_number, field, source, item, began, sqlite_database.blob_from_bytes(value) })
		else
			self:get_prepared_statement("drop_item"):execute({ object_number, field, source, item })
		end
		return
	end
	local list = self.unflushed_records[object_number] or {}
	local one, at = find_statement(self, object_number, field, source)
	if one and one.bytes == "o" and not (value and #value > MAX_INLINE_VALUE_BYTES) then self:get_prepared_statement("drop_long"):execute({ object_number, field, source }) end
	if not value then
		if at then table.remove(list, at) end
		return
	end
	if #value > MAX_INLINE_VALUE_BYTES then self:get_prepared_statement("keep_long"):execute({ object_number, field, source, sqlite_database.blob_from_bytes(value) }) end
	local new = { field = field, source = source, made = began, steps = led, bytes = #value > MAX_INLINE_VALUE_BYTES and "o" or value }
	--: is(new, Statement)
	list[at or #list + 1] = new
end

-- Erasing -----------------------------------------------------------------------------------------------------------------

-- Removes all that was ever said about a thing, by anybody, with its history and the contents that nothing else ever named. It can't be taken back. Only inside of a change.
-- The thing keeps its number: other things may link to it, and past changes name it.
function StoreDatabase:erase_object(object_number)
	--: is(object_number, Number)
	--: returns()
	local current = self.active_change
	if not current then error("nothing is erased outside of a change", 0) end
	self:flush()
	self:pause_if_due()
	for _, row in pairs(list_rows_of_object(self, object_number)) do
		self:get_prepared_statement("drop_" .. row.table):execute(row.value and { row.first_key, row.second_key, row.value, object_number } or { row.first_key, row.second_key, object_number })
	end
	self.set_items_by_object[object_number] = nil
	local hashes, uses = {}, self:get_prepared_statement("uses_of")
	--: is(hashes, List(String))
	uses:for_each_row({ object_number }, function()
		hashes[#hashes + 1] = uses:get_text_or_blob(1) or ""
		return false
	end)
	self.property_index:set_properties(object_number, nil)
	for _, name in ipairs({ "drop_uses", "drop_unread", "erase_record", "erase_long", "erase_items", "erase_past", "restart_orders" }) do self:get_prepared_statement(name):execute({ object_number }) end
	for _, hashed in ipairs(hashes) do
		if not self:get_prepared_statement("is_used"):read_first_row({ sqlite_database.blob_from_bytes(hashed) }) then
			self:get_prepared_statement("drop_content"):execute({ sqlite_database.blob_from_bytes(hashed) })
			self:get_prepared_statement("add_dropped"):execute({ sqlite_database.blob_from_bytes(hashed), self.now_unix_seconds() })
		end
	end
	self:get_prepared_statement("set_erased"):execute({ 1 })
	if self.cached_records[object_number] then self.cached_records[object_number], self.cached_record_count = nil, self.cached_record_count - 1 end
	self.last_change_by_object[object_number] = nil
	if self.cached_searchable_object and self.cached_searchable_object.object_number == object_number then self.cached_searchable_object = nil end
	-- That something happened to it is a change like any other, so everybody who shows it hears of it.
	current.address_parts[#current.address_parts + 1] = record_encoding.encode_address({ thing = object_number, field = self:ensure_name_number("gone"), source = 0, item = 0 }, current.last_object_number)
	current.last_object_number = object_number
end

-- What is left to do after erasing, a piece at a time: remove(hash, time) for each content that nobody names any more, erased at that time; then the log is emptied. -> whether there is more to do, and
-- whether nothing was done as another process is in the way
function StoreDatabase:finish_erasing(remove)
	--: is(remove, Function({ String, Number }, {}))
	--: returns(Boolean, Boolean)
	if self.active_change or self.pausable_change then return false, false end
	local query = self:get_prepared_statement("next_dropped")
	if query:read_first_row({}) then
		local hashed, time = query:get_text_or_blob(1) or "", query:get_number(2) or 0
		return true, not try_transaction(self, function()
			if not self:is_known_content(hashed) then remove(hashed, time) end
			self:get_prepared_statement("drop_dropped"):execute({ sqlite_database.blob_from_bytes(hashed) })
		end)
	end
	local erased = self:get_prepared_statement("has_erased")
	if not erased:read_first_row({}) or erased:get_number(1) == 0 then return false, false end
	local emptied = self:get_prepared_statement("empty_log")
	self.database:set_busy_timeout_ms(0)
	emptied:read_first_row({})
	local is_locked = emptied:get_number(1) ~= 0
	self.database:set_busy_timeout_ms(BUSY_TIMEOUT_MS)
	-- What is erased while this waits its turn sets it again.
	if is_locked or not try_transaction(self, function() self:get_prepared_statement("set_erased"):execute({ 0 }) end) then return true, true end
	return false, false
end

-- Whether a change ever named it. Whoever wants to be sure for longer has to ask inside of a change.
function StoreDatabase:is_known_content(hash)
	--: is(hash, String)
	--: returns(Boolean)
	return self:get_prepared_statement("is_content"):read_first_row({ sqlite_database.blob_from_bytes(hash) })
end

-- f runs while nobody else can write, but it isn't a change: for what is kept outside of the tables. -> false: another process is writing
function StoreDatabase:run_exclusively(f)
	--: is(f, Function({}, {}))
	--: returns(Boolean)
	return try_transaction(self, f)
end

function StoreDatabase:get_change(n)
	--: is(n, Number)
	--: returns(Optional(StoredChange))
	local query = self:get_prepared_statement("change")
	if not query:read_first_row({ n }) then return nil end
	local time, says, program, version, wrote = query:get_number(1) or 0, query:get_text_or_blob(2) or "", query:get_number(3) or 0, query:get_number(4) or 0, query:get_text_or_blob(5) or ""
	return { change_number = n, made_at_unix_seconds = time, encoded_description = says, program_name = self:get_program_name(program), program_version = self:get_name(version), encoded_addresses = wrote }
end

-- What each of at most `most` changes after n wrote to, until the change `last`: f(thing), a thing maybe several times. -> the last of them,
-- nil if there was none
function StoreDatabase:for_each_changed_object(n, last, max_count, f)
	--: is(n, Number); is(last, Number); is(max_count, Number)
	--: is(f, Function({ Number }, {}))
	--: returns(Optional(Number))
	local query, found = self:get_prepared_statement("wrote_since"), nil
	--: is(found, Optional(Number))
	query:for_each_row({ n, last, max_count }, function()
		found = query:get_number(1)
		record_encoding.for_each_address(query:get_text_or_blob(2) or "", function(object_number)
			--: is(object_number, Number)
			f(object_number)
		end)
		return false
	end)
	return found
end

-- The last change until a time, 0 for none.
function StoreDatabase:find_last_change_until(time)
	--: is(time, Number)
	--: returns(Number)
	local query = self:get_prepared_statement("until_time")
	return query:read_first_row({ time }) and query:get_number(1) or 0
end

-- Whether anything was said about it then, or is now.
function StoreDatabase:had_statements(object_number, at_change)
	--: is(object_number, Number)
	--: is(at_change, Optional(Number))
	--: returns(Boolean)
	for _, one in ipairs(self:get_statements(object_number)) do if not at_change or one.made <= at_change then return true end end
	for _, one in ipairs(self:list_statement_addresses(object_number, nil)) do if self:get_statement_value(object_number, one.field, one.source, one.item, at_change) then return true end end
	return false
end

-- The change that undo (or, if forth, doing it again) is about next.
function StoreDatabase:find_next_undo_step(doing, direction)
	--: is(doing, String)
	--: is(direction, UndoDirection)
	--: returns(Optional(Number))
	local name = self:find_name_number(doing)
	local query = self:get_prepared_statement(direction == "redo" and "forth" or "back")
	if not name or not query:read_first_row({ name }) then return nil end
	return query:get_number(1)
end

-- The change that took back the change n, 0 for none.
function StoreDatabase:get_undoing_change(n)
	--: is(n, Number)
	--: returns(Number)
	local query = self:get_prepared_statement("undone_by")
	return query:read_first_row({ n }) and query:get_number(1) or 0
end

-- Says that this change takes back the change n. Before anything is put.
function StoreDatabase:set_undone_change(n)
	--: is(n, Number)
	--: returns()
	if self.active_change then self.active_change.undone_change = n end
end

-- Whether this change is the one with that number.
function StoreDatabase:is_current_change(n)
	--: is(n, Number)
	--: returns(Boolean)
	return self.active_change ~= nil and self.active_change.change_number == n
end

-- Whether this change has written anything.
function StoreDatabase:has_written()
	--: returns(Boolean)
	local current = self.active_change
	return current ~= nil and (current.address_parts[1] ~= nil or current.address_chunks[1] ~= nil)
end

-- Whose change undo (or, if forth, doing it again) would be about next, of all names for which fits(doing) says so; and the change that
-- did it, or that took it back.
function StoreDatabase:find_last_undo_name(fits, direction)
	--: is(fits, Function({ String }, { Boolean }))
	--: is(direction, UndoDirection)
	--: returns(Optional(String), Optional(Number))
	local query, known, found, change = self:get_prepared_statement(direction == "redo" and "all_forth" or "all_back"), {}, nil, nil
	--: is(known, Map(Number, Boolean))
	--: is(found, Optional(String))
	--: is(change, Optional(Number))
	query:for_each_row({}, function()
		local name = query:get_number(1) or 0
		if known[name] then return false end
		known[name] = true
		local text = self:get_name(name)
		if fits(text) then found, change = text, query:get_number(2) end
		return found ~= nil
	end)
	return found, change
end

-- What can be done about the change n from here on: "again", as this change takes it back; "back", as it was done again; "nothing". Only
-- inside of a change.
function StoreDatabase:set_undo_state(n, undo_state)
	--: is(n, Number)
	--: is(undo_state, UndoState)
	--: returns()
	local current = self.active_change
	local stored_state = undo_state == "applied" and 0 or undo_state == "undone" and 1 or 2
	self:get_prepared_statement("mark"):execute({ stored_state, undo_state == "undone" and current and current.change_number or 0, n })
end

M.StoreDatabase = StoreDatabase

return M
