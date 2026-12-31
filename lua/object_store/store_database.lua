-- Reads and writes the SQLite file of a store: the current statements about each object, their history, and the changes that made them.
-- It doesn't check who may see or write what. object_store.store does that, so programs must never get this. docs/store.md has the
-- guarantees.
--
-- - Objects, names (of fields, object types and programs) and changes are numbers here. A statement has an address (object, field, source,
--   item) and a value, encoded as in record_encoding. Source 0 is the user, item 0 a single value, change 0 the time before all changes.
-- - An at_change parameter selects the state after that change. nil: The current state.
-- - Statements are only written inside the callback of make_change.
-- - `changes` is notified of everything that is written, also by other processes once detect_external_changes has found it. Its keys are
--   object ids, "parts/" and the id of an object whose parts changed, "doing/" and an undo name, and "doing/any" for all undo names.
-- - process_pending_work does what would take too long in a change: it updates the property index (see is_unindexed) and sorts the objects
--   of a type by another field (see is_sorted).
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
-- encoded_description: Can be set until the callback of make_change returns. undo_name: "" if the change can't be undone by name.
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
-- undo_name_number: 0 for none. undone_change: The change that this one undoes, or 0.
--: ChangeOrigin = { undo_name_number = Number, undone_change = Number }
-- undone_change: The change that this one undoes, or 0.
-- address_parts, address_chunks: The encoded addresses written so far. Many parts are joined into a chunk.
-- last_object_number: The object of the previous address, which the encoding of the next one refers to.
-- first_new_object_number: Objects from this number on were created during this change.
-- difference_counts: By encoded address, the length of the chain of differences that the replaced value had, for when it's replaced again.
--: ActiveChange = { change_number = Number, undo_name = String, undone_change = Number, address_parts = List(String), address_chunks = List(String), last_object_number = Number, first_new_object_number = Number, difference_counts = Map(String, Number) }
-- A row of the table `sorted` (object type, field, sort key) or `links` (field, target) for an object.
--: ListRow = { table = String, first_key = Number, second_key = Number, value = Optional(sqlite_database.SqliteValue) }
--: ListRowsByKey = Map(String, ListRow)
--: SetItemAddress = { field = Number, item = Number }
-- The position of an object in a sort order.
--: SortedPosition = { object_number = Number, sort_key = sqlite_database.SqliteValue }
--: SortOrder = { type_name_number = Number, field = Number }
--: SearchableObject = { object_number = Number, properties = List(property.Property) }
--: PreparedStatementsByName = Map(String, sqlite_database.PreparedStatement)
-- Everything that belongs to one database connection. While a change is paused, reads use another connection, which doesn't see the change.
--: ConnectionState = { database = sqlite_database.Database, prepared_statements = PreparedStatementsByName, cached_records = Map(Number, List(Statement)), last_change_by_object = Map(Number, Number), cached_record_count = Number,
--:     unflushed_records = Map(Number, List(Statement)), previous_list_rows = Map(Number, ListRowsByKey), set_items_by_object = Map(Number, List(SetItemAddress)), is_field_written = Map(Number, Boolean), unflushed_record_count = Number,
--:     id_by_object_number = Map(Number, String), object_number_by_id = Map(String, Number), name_number_by_text = Map(String, Number), name_by_number = Map(Number, String), origin_by_change = Map(Number, ChangeOrigin),
--:     sort_fields_by_type = Map(Number, List(Number)), orders_fingerprint = Optional(String), unsorted_orders = List(SortOrder), cached_searchable_object = Optional(SearchableObject), active_change = Optional(ActiveChange) }
-- A change that runs in steps.
-- suspend(): Pauses it. Called at the first opportunity after suspend_at_ms.
-- expected_value_count: nil if unknown.
-- connection_state: Its connection while it's paused.
-- finish_change(): Returns whether the change was stored, or throws its error.
--: PausableChange = { resume = Function({}, { Boolean }), suspend = Function({}, {}), suspend_at_ms = Number, written_value_count = Number, expected_value_count = Optional(Number), connection_state = Optional(ConnectionState), finish_change = Function({}, { Boolean }) }

local VERSION = 6
-- uses: The objects that have ever referred to a content. dropped: Erased contents whose files may still exist, and when they were erased.
local ERASING_TABLES_SQL = [=[
create table uses (hash blob, thing, primary key (hash, thing)) without rowid;
create index used on uses (thing);
create table dropped (hash blob primary key, time integer not null) without rowid;
]=]
-- The SQL that converts a store to the next version. Versions before 2 can't be converted.
-- 3: Which change undid which wasn't recorded, so changes that were undone before can't be redone.
local UPGRADES = {
	[2] = "create table contents (hash blob primary key, size integer not null) without rowid",
	[3] = [[alter table changes add column undoes integer not null default 0;
alter table changes add column undone_by integer not null default 0;
update changes set undone = 2 where undone = 1]],
	[4] = "drop table words; drop table pieces; insert or replace into unread select n, 0 from things;" .. property_index.TABLES_SQL,
	-- Finding the objects that refer to the existing contents would take reading everything. Object 0 stands for them, so they are kept.
	[5] = "alter table store add column has_erased integer not null default 0;" .. ERASING_TABLES_SQL .. "insert into uses select hash, 0 from contents",
}
--: is(UPGRADES, Map(Number, String))

-- sorted: The objects of each type by title, and by each other field that a list was requested by (see orders). Without deleted objects.
-- orders.is_made: 0 while the objects are still being sorted by that field. They are processed in the order of their titles, and `value`
--   and `thing` are the position of the last one.
-- links: The objects that link to each object, including deleted ones.
-- unread: Objects whose entry in the property index is outdated. `done` is no longer used.
-- changes.n: The order in which changes arrived in this store. place and number: Identify a change in every copy of the store.
-- contents: All contents that a change has ever referred to. object_store.content_files has the files.
-- store.has_erased: The write-ahead log can still contain erased data.
-- changes.undone: 1 if undone by the change undone_by, 2 if it can't be undone or redone. undoes: The change that this one undoes.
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

-- Overwrites deleted data in the file.
local SECURE_DELETE_SQL = "pragma secure_delete = on"

-- Longer values have rows of their own, so that changing a title doesn't rewrite a long text.
local MAX_INLINE_VALUE_BYTES = 1000
-- The most differences in a row before a past value is stored completely.
local MAX_DIFFERENCE_COUNT = 1000
local MAX_CACHED_RECORDS = 2000
-- The same values as in object_store.sqlite_database.
local BUSY_TIMEOUT_MS, OPENING_BUSY_TIMEOUT_MS = 50, 5000
local MAX_UNFLUSHED_RECORDS = 1000
local MAX_CACHED_ORIGINS = 1000
-- With a worker process, this process only checkpoints from this many pages of 4 KB on. The worker can't restart the log while changes are
-- written without a pause, and the log would fill the disk.
local AUTOCHECKPOINT_PAGES = 16000
-- While the worker is checkpointing, this process can't. From this size on, changes wait until the whole log has been checkpointed.
local MAX_LOG_PAGES = 64000
local MAX_SORT_KEY_BYTES = 200
local MAX_ADDRESS_PARTS = 4096
-- Above this size, all readers are notified instead of those of each changed object.
local MAX_NOTIFIED_ADDRESS_BYTES = 50000
-- Limits for one step of process_pending_work, because other processes can't write meanwhile: how many objects it sorts or indexes, and
-- after how many ms it stops indexing. Tests set a smaller number.
M.WORK_LIMITS = { objects_per_step = 200 }
local WORK_LIMITS = M.WORK_LIMITS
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
				-- Another process may have created the tables since.
				asked:read_first_row({})
				version = asked:get_number(1) or 0
				if version ~= 0 then return end
				db:execute(TABLES_SQL)
				db:execute("pragma user_version = " .. VERSION)
				-- A random name for this copy of the store, unique among all copies. Name number 0 stays free for the user.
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
	--: is(self.active_change, Optional(ActiveChange))
	--: is(self.cached_searchable_object, Optional(SearchableObject))
	own = self
	for name, sql in pairs(SQL) do self.prepared_statements[name] = db:prepare(sql) end
	local place = db:prepare("select place from store")
	place:read_first_row({})
	self.place = place:get_number(1) or 0
	self.last_notified_change = self:get_last_change_number()
	read_orders(self)
	-- An automatic checkpoint waits for the disk twice, which would delay a change. The worker does it instead.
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

-- Makes all changes so far survive a power failure. Returns false and does nothing if another process is writing.
function StoreDatabase:sync_to_disk()
	--: returns(Boolean)
	self.database:execute("pragma synchronous = full")
	local worked, is_done = pcall(function() return self.database:run_transaction(function() self:get_prepared_statement("settle"):execute({}) end) end)
	self.database:execute("pragma synchronous = normal")
	if not worked then error(is_done, 0) end
	return is_done
end

-- Moves the write-ahead log into the database file and waits for the disk, which can take long but blocks no one. For the worker.
-- Returns the number of pages in the log, and whether all of them were moved.
function StoreDatabase:checkpoint_log()
	--: returns(Number, Boolean)
	local query = self:get_prepared_statement("store_log")
	query:read_first_row({})
	local pages, stored = query:get_number(2) or 0, query:get_number(3) or 0
	return pages, query:get_number(1) == 0 and pages == stored
end

-- Names and objects -------------------------------------------------------------------------------------------------------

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

-- Returns "" for the user.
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

-- Creates a number for an unknown id too, because a link can refer to an object without statements.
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

-- Returns the ids in the order of the numbers.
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
	-- Reading a range of the table is much faster than single lookups, unless most of its rows aren't needed.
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

function StoreDatabase:was_ever_changed(object_number)
	--: is(object_number, Number)
	--: returns(Boolean)
	self:get_statements(object_number)
	return self.unflushed_records[object_number] ~= nil or self.last_change_by_object[object_number] ~= nil
end

-- Current statements ------------------------------------------------------------------------------------------------------

-- Returns whether nothing referred to the object before the current change.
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
	-- The id is usually needed as well.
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

-- Returns the value, the change that wrote it, and the number of differences in a row that lead back from it.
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
	-- The first value that ended after the change is the right one, if it had begun by then. If it's a difference, the following ones are
	-- needed too, up to a complete value.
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
		-- The current value began later, so without a past value there was none at that time.
		if not now or not made_then then return nil end
		found = now
	end
	local value = found or ""
	for i = #differences, 1, -1 do value = record_encoding.apply_difference(differences[i] or "", value) end
	return value, made_then
end

-- Returns each address that ever had a value once. field: Only addresses of this field.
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
	-- Jumps from address to address instead of reading the whole history of each.
	local query, f, source, item = self:get_prepared_statement("next_past"), field or 0, -1, 0
	while query:read_first_row({ object_number, f, source, item }) do
		f, source, item = query:get_number(1) or 0, query:get_number(2) or 0, query:get_number(3) or 0
		if field and f ~= field then break end
		add(f, source, item)
	end
	return list
end

-- Returns up to max_count periods of the address that began before the change `before`, the latest first.
function StoreDatabase:list_statement_periods(address, before, max_count)
	--: is(address, Address)
	--: is(before, Number); is(max_count, Number)
	--: returns(List(StatementPeriod))
	local list = {}
	--: is(list, List(StatementPeriod))
	local object_number, field, source, item = address.thing, address.field, address.source, address.item
	-- The period that contains the change `before` can have begun earlier.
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

-- Returns the user's value, or else the one that a program wrote last, with the change that wrote it and its source.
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

-- Returns the items of a set, unsorted.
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

-- Sort orders and links ---------------------------------------------------------------------------------------------------

function StoreDatabase:is_deleted(object_number, at_change)
	--: is(object_number, Number)
	--: is(at_change, Optional(Number))
	--: returns(Boolean)
	local gone = self:find_name_number("gone")
	return gone ~= nil and (self:get_effective_value(object_number, gone, 0, at_change)) == "t"
end

-- Returns 0 if the object has no type.
function StoreDatabase:get_object_type(object_number, at_change)
	--: is(object_number, Number)
	--: is(at_change, Optional(Number))
	--: returns(Number)
	local field = self:find_name_number("kind")
	local value = field and self:get_effective_value(object_number, field, 0, at_change)
	local kind = value and record_encoding.decode_plain_value(value)
	return type(kind) == "string" and self:find_name_number(kind) or 0
end

-- Returns at most the given number of bytes, without splitting a UTF-8 character.
local function truncate_text(text, most)
	--: is(text, String)
	--: is(most, Number)
	--: returns(String)
	while most < #text and (text:byte(most + 1) or 0) % 256 >= 128 and (text:byte(most + 1) or 0) < 192 do most = most - 1 end
	return text:sub(1, most)
end

M.truncate_text = truncate_text

-- Numbers sort first, then texts, case-folded, then objects without a value.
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

-- Compares two positions in the same way as the primary key of the table `sorted`.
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

local function discard_unflushed(self)
	--: is(self, StoreDatabase)
	--: returns()
	self.unflushed_records, self.previous_list_rows, self.set_items_by_object, self.is_field_written, self.unflushed_record_count = {}, {}, {}, {}, 0
end

-- Returns the rows that the object should have in `sorted` and `links`, by a key that identifies the row. Only inside a change.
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
	-- If the change fails, the table in the database is unchanged, but this one isn't, so it has to be read again.
	self.orders_fingerprint = "unknown"
	local order = { type_name_number = kind, field = field }
	--: is(order, SortOrder)
	if not is_made then self.unsorted_orders[#self.unsorted_orders + 1] = order end
	local fields = self.sort_fields_by_type[kind] or {}
	fields[#fields + 1] = field
	self.sort_fields_by_type[kind] = fields
end

local function flush_records(self, n)
	--: is(self, StoreDatabase)
	--: is(n, Number)
	--: returns()
	local object_numbers = {}
	--: is(object_numbers, List(Number))
	for object_number in pairs(self.unflushed_records) do object_numbers[#object_numbers + 1] = object_number end
	-- In the order of the tables, which is about three times as fast.
	table.sort(object_numbers)
	for _, object_number in ipairs(object_numbers) do
		self:pause_if_due()
		local list = self:get_statements(object_number)
		self:get_prepared_statement("keep_record"):execute({ sqlite_database.blob_from_bytes(record_encoding.encode_record(list)), n, object_number })
		-- Every type is sorted by title from its first object on, so that every object is in a list.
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
			-- While the type is being sorted by a field, the previous row may not exist yet.
			if not before[key] or row.table == "sorted" and not self:is_sorted(row.first_key, row.second_key) then
				self:get_prepared_statement("add_" .. row.table):execute(row.value and { row.first_key, row.second_key, row.value, object_number } or { row.first_key, row.second_key, object_number })
			end
		end
	end
	discard_unflushed(self)
end

-- Makes everything written so far visible to queries, during a change.
function StoreDatabase:flush()
	--: returns()
	if self.active_change then flush_records(self, self.active_change.change_number) end
end

function StoreDatabase:list_unsorted_orders()
	--: returns(List(SortOrder))
	return self.unsorted_orders
end

-- Includes fields by which the objects are still being sorted.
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

-- Returns all types that any object ever had.
function StoreDatabase:list_object_types()
	--: returns(List(Number))
	local kinds = {}
	--: is(kinds, List(Number))
	for kind in pairs(self.sort_fields_by_type) do kinds[#kinds + 1] = kind end
	table.sort(kinds)
	return kinds
end

-- Returns false without calling f if another process is writing.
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

-- Requests that process_pending_work sorts the objects of a type by a field from now on. If another process is writing,
-- retry_requested_orders has to be called later.
function StoreDatabase:request_order(kind, field)
	--: is(kind, Number); is(field, Number)
	--: returns()
	for _, one in ipairs(self.requested_orders) do if one.type_name_number == kind and one.field == field then return end end
	local function add()
		read_orders(self)
		for _, one in ipairs(self.sort_fields_by_type[kind] or {}) do if one == field then return end end
		local title = self:ensure_name_number("title")
		-- No object has this type yet. Later ones have to be sorted by title too.
		if not self.sort_fields_by_type[kind] then add_order(self, kind, title, true) end
		if field ~= title then add_order(self, kind, field, false) end
	end
	if self.active_change then return add() end
	if try_transaction(self, add) then return end
	local wish = { type_name_number = kind, field = field }
	--: is(wish, SortOrder)
	self.requested_orders[#self.requested_orders + 1] = wish
end

-- Returns whether all requested orders are complete. Until then, it has to be called repeatedly, because another process may do the
-- sorting without telling this one.
function StoreDatabase:retry_requested_orders()
	--: returns(Boolean)
	if self.active_change then return false end
	local wished = self.requested_orders
	self.requested_orders = {}
	for _, one in ipairs(wished) do self:request_order(one.type_name_number, one.field) end
	if self.unsorted_orders[1] then read_orders(self) end
	return self.requested_orders[1] == nil and self.unsorted_orders[1] == nil
end

-- Calls f(object_number, get_sort_key) for the next max_count objects of a type in the order of a field.
-- after: The last position of the previous call, or nil to start. No query stays open between calls, so changes are possible.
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

-- Returns the object that this one is a part of.
function StoreDatabase:get_parent(object_number, at_change)
	--: is(object_number, Number)
	--: is(at_change, Optional(Number))
	--: returns(Optional(Number))
	local of = self:find_name_number("of")
	local value = of and self:get_effective_value(object_number, of, 0, at_change)
	return value and record_encoding.decode_link(value) or nil
end

-- Returns up to max_count objects with numbers above `after` that link to the target through the field, by number.
function StoreDatabase:list_linking_objects(field, target, after, max_count)
	--: is(field, Number); is(target, Number); is(after, Number); is(max_count, Number)
	--: returns(List(Number))
	local list = {}
	--: is(list, List(Number))
	-- Links written by the current change aren't in the table before a flush.
	if self.is_field_written[field] then self:flush() end
	local query = self:get_prepared_statement("linking")
	query:for_each_row({ field, target, after, max_count }, function()
		list[#list + 1] = query:get_number(1) or 0
		return false
	end)
	return list
end

-- Searching ---------------------------------------------------------------------------------------------------------------

-- Returns the properties that conditions can match, see search.property.
local function list_properties(self, object_number, at_change)
	--: is(self, StoreDatabase); is(object_number, Number); is(at_change, Optional(Number))
	--: returns(List(property.Property))
	local all, seen, kind, where = {}, {}, self:find_name_number("kind"), self:find_name_number("where")
	--: is(all, List(property.Property))
	--: is(seen, Map(Number, Boolean))
	local function add(field)
		--: is(field, Number)
		--: returns()
		if seen[field] or field == kind or field == where then return end
		seen[field] = true
		local value = self:get_effective_value(object_number, field, 0, at_change)
		local plain = value and record_encoding.decode_plain_value(value)
		if plain == nil then return end
		local name = self:get_name(field)
		if type(plain) == "string" then all[#all + 1] = { discriminator = "text", name = name, text = plain }
		elseif type(plain) == "boolean" then all[#all + 1] = { discriminator = "yes or no", name = name, is_true = plain }
		else
			-- The store doesn't record whether a number is a time.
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

-- Returns case-folded properties, for property.matches_case_folded_conditions.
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

-- Returns up to max_count objects with numbers above `after` whose index entries are outdated.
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
	self:for_each_sorted_object(kind, self:find_name_number("title") or 0, last, WORK_LIMITS.objects_per_step, function(one, by)
		object_numbers[#object_numbers + 1] = one
		last = { object_number = one, sort_key = by() }
	end)
	for _, one in ipairs(object_numbers) do self:get_prepared_statement("add_sorted"):execute({ kind, field, self:get_sort_key(one, field, nil), one }) end
	local reached = last
	if reached and #object_numbers == WORK_LIMITS.objects_per_step then
		self:get_prepared_statement("order_until"):execute({ reached.sort_key, reached.object_number, kind, field })
	else
		self:get_prepared_statement("order_made"):execute({ kind, field })
		read_orders(self)
	end
end

-- Sorts or indexes some objects. Returns whether there may be more to do, and whether another process was writing. Then nothing was done,
-- because changes have priority.
function StoreDatabase:process_pending_work()
	--: returns(Boolean, Boolean)
	if self.active_change then return false, false end
	-- detect_external_changes doesn't report orders that other processes have requested.
	read_orders(self)
	local next_order = self.unsorted_orders[1]
	local query = self:get_prepared_statement("next_unread")
	if not next_order and not query:read_first_row({ 1 }) then return false, false end
	local is_done = try_transaction(self, function()
		self:detect_external_changes()
		read_orders(self)
		local order = self.unsorted_orders[1]
		if order then return sort_next_objects(self, order.type_name_number, order.field) end
		local object_numbers, until_ms = {}, self.now_ms() + INDEXING_STEP_MS
		--: is(object_numbers, List(Number))
		query:for_each_row({ WORK_LIMITS.objects_per_step }, function()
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
	-- Sorting isn't recorded as a change.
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
	-- The addresses don't tell which undo names are affected.
	self.changes:record_change("doing/*")
	self.changes:record_change("doing/any")
	return true
end

-- Keeps the log from filling the disk if changes are written faster than the disk can checkpoint them.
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
	-- If a reader blocked the checkpoint, waits until the log has grown further, so that not every change has to wait.
	self.max_log_pages = all:get_number(1) == 0 and MAX_LOG_PAGES or pages + AUTOCHECKPOINT_PAGES
end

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

-- Makes reads use another connection, which has the state before the paused change. Returns false if none can be opened.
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
		-- The caches belong to the other connection, or are outdated.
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

-- Continues the paused change for about the given time. Returns whether it's stored now. Throws its error if it failed.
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
		-- Without another connection, nothing could be read during a pause, so the change runs to its end.
		going.suspend_at_ms = math.huge
	end
	self.pausable_change = nil
	return going.finish_change()
end

-- Pauses the current change if its time is up. Meanwhile, others read the state before it.
function StoreDatabase:pause_if_due()
	--: returns()
	local going = self.pausable_change
	if going and self.active_change and self.now_ms() >= going.suspend_at_ms then going.suspend() end
end

-- Returns how many values the unfinished change has written, and of how many if that's known. Returns nil if there is none.
function StoreDatabase:get_change_progress()
	--: returns(Optional(Number), Optional(Number))
	local going = self.pausable_change
	if not going then return nil end
	return going.written_value_count, going.expected_value_count
end

function StoreDatabase:set_expected_value_count(count)
	--: is(count, Number)
	--: returns()
	if self.pausable_change then self.pausable_change.expected_value_count = count end
end

-- Stores everything that f writes as one change, or nothing if f throws an error, which is thrown again. Returns true when it's stored.
-- Returns false if another process is writing, and f wasn't called, or if the time was up. In that case pausable_change is set, and
-- continue_change has to be called until it returns true.
function StoreDatabase:make_change(making, f, timing)
	--: is(making, NewChange)
	--: is(f, Function({}, {}))
	--: is(timing, ChangeTiming)
	--: returns(Boolean)
	if self.active_change then error("a change inside of a change", 0) end
	if self.pausable_change then return false end
	local wrote, n, is_done, why = "", 0, false, nil --: is(why, Optional(String))
	local database = self.database
	local function run()
		local worked, is_done_or_why = pcall(function()
			return database:run_transaction(function()
				-- The write lock is held from here on, so f reads the latest state.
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
			-- The caches can contain what the failed change wrote.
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

-- Returns the change that a value originally comes from. A change that undoes another one can restore an older value, which still belongs
-- to the change that wrote it first.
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

-- Returns whether undoing another undo name could remove the value. Writing the same value again must then be recorded too.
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

-- value: nil removes the statement. is_new: Record the statement as written now even if the value is the same.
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
	-- get_object_type looks up the number of the type.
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
		-- A new object has no rows in any table yet.
		local is_unknown = object_number >= current.first_new_object_number and not self:was_ever_changed(object_number)
		local none, nothing = {}, {}
		--: is(none, List(Statement))
		--: is(nothing, ListRowsByKey)
		self.previous_list_rows[object_number] = is_unknown and nothing or list_rows_of_object(self, object_number)
		self.unflushed_records[object_number], self.unflushed_record_count = is_unknown and none or self:get_statements(object_number), self.unflushed_record_count + 1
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
		-- This change may have written here before. The value from before the change may then be stored as a difference from the value
		-- that is replaced now.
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
		-- The value from before the change is back.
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

-- Permanently removes all statements about an object, their history, and the contents that no other object has ever referred to. Only
-- inside a change. The object keeps its number, because links and past changes refer to it.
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
	-- Recorded like any other change, so that all readers of the object are notified.
	current.address_parts[#current.address_parts + 1] = record_encoding.encode_address({ thing = object_number, field = self:ensure_name_number("gone"), source = 0, item = 0 }, current.last_object_number)
	current.last_object_number = object_number
end

-- Does the next step after erasing: calls remove_content(hash, erased_at_unix_seconds) for an erased content, or finally empties the log.
-- Returns whether there is more to do, and whether another process prevented this step.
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
	-- If something is erased before this succeeds, has_erased is set again.
	if is_locked or not try_transaction(self, function() self:get_prepared_statement("set_erased"):execute({ 0 }) end) then return true, true end
	return false, false
end

-- Returns whether a change has ever referred to the content. The answer only stays true inside a change or run_exclusively.
function StoreDatabase:is_known_content(hash)
	--: is(hash, String)
	--: returns(Boolean)
	return self:get_prepared_statement("is_content"):read_first_row({ sqlite_database.blob_from_bytes(hash) })
end

-- Calls f while no other process can write, without recording a change. Returns false without calling f if another process is writing.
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

-- Calls f(object_number) for everything that up to max_count changes after n, until the change `last`, wrote to. An object can come several
-- times. Returns the last of these changes, or nil if there was none.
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

-- Returns 0 if there is none.
function StoreDatabase:find_last_change_until(time)
	--: is(time, Number)
	--: returns(Number)
	local query = self:get_prepared_statement("until_time")
	return query:read_first_row({ time }) and query:get_number(1) or 0
end

-- Returns whether the object has or had any statement at that time.
function StoreDatabase:had_statements(object_number, at_change)
	--: is(object_number, Number)
	--: is(at_change, Optional(Number))
	--: returns(Boolean)
	for _, one in ipairs(self:get_statements(object_number)) do if not at_change or one.made <= at_change then return true end end
	for _, one in ipairs(self:list_statement_addresses(object_number, nil)) do if self:get_statement_value(object_number, one.field, one.source, one.item, at_change) then return true end end
	return false
end

-- Returns the change that the next undo or redo is about. For "redo", that is the change that was undone.
function StoreDatabase:find_next_undo_step(doing, direction)
	--: is(doing, String)
	--: is(direction, UndoDirection)
	--: returns(Optional(Number))
	local name = self:find_name_number(doing)
	local query = self:get_prepared_statement(direction == "redo" and "forth" or "back")
	if not name or not query:read_first_row({ name }) then return nil end
	return query:get_number(1)
end

-- Returns 0 if the change wasn't undone.
function StoreDatabase:get_undoing_change(n)
	--: is(n, Number)
	--: returns(Number)
	local query = self:get_prepared_statement("undone_by")
	return query:read_first_row({ n }) and query:get_number(1) or 0
end

-- Records that the current change undoes the change n. To be called before anything is written.
function StoreDatabase:set_undone_change(n)
	--: is(n, Number)
	--: returns()
	if self.active_change then self.active_change.undone_change = n end
end

function StoreDatabase:is_current_change(n)
	--: is(n, Number)
	--: returns(Boolean)
	return self.active_change ~= nil and self.active_change.change_number == n
end

function StoreDatabase:has_written()
	--: returns(Boolean)
	local current = self.active_change
	return current ~= nil and (current.address_parts[1] ~= nil or current.address_chunks[1] ~= nil)
end

-- Returns the undo name that the next undo or redo is about, among those that fits(undo_name) accepts, and the change that made it, or for
-- "redo" the change that undid it.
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

-- Sets what can be done about the change n. Only inside a change: "undone" records the current one as the change that undid it.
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
