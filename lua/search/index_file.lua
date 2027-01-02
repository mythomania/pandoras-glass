-- The index file for the items of one source, for finding matches without checking all of them. See docs/finding.md for the design and how
-- it scales. This runs inside the indexing process (search.index_process); to search, use search.indexed_source.
-- Anyone who can read the file can read the indexed content, so only the user may have access to it.
local property_index = require("search.property_index")
local c_sqlite = require("c.sqlite")
local property = require("search.property")
local sqlite_database = require("object_store.sqlite_database")

local M = {}

-- properties: nil if the item exists, but doesn't have the type that this index is for. unread_text_names: The names of its texts that
-- haven't been read yet.
--: ItemToIndex = { key = String, stamp = String, properties = Optional(List(property.Property)), unread_text_names = List(String) }
--: UnreadTextCount = { name = String, unread_count = Number, failed_count = Number }
--: FoundItem = { key = String, stamp = String }
-- What was indexed for an item. stamp: "" if the item isn't indexed.
--: IndexedItem = {
--:   stamp = String,
--:   properties = List(property.Property),
--: }
-- find_next_items(max_count, max_ms): Returns the next matches in no particular order, and whether these were the last. Returns fewer than
--   max_count after max_ms.
--: IndexFileSearch = { find_next_items = Function({ Number, Number }, { List(FoundItem), Boolean }) }
-- is_read_only: For searching while another process writes. The file has to exist and have the current version.
--: IndexFileOptions = { library = c_sqlite.Library, path = String, now_ms = Function({}, { Number }), is_read_only = Boolean }
--: is_data_type(IndexFileOptions)

-- A file with another version is created again, because the content can always be read from the source.
local VERSION = 2

local TABLES_SQL = [[
create table about (name text primary key, value blob) without rowid;
create table things (n integer primary key, key blob not null unique, stamp blob not null);
create table names (n integer primary key, name blob not null unique);
create table unread (name, thing, failed, primary key (name, thing)) without rowid;
create index left on unread (failed, thing);
create index of_thing on unread (thing);
]]
-- Data that is only needed during a pass is kept in memory. The index of_thing is created here as well for files that were made before it
-- was part of TABLES_SQL. Without it, each put_items reads the whole table `unread`, so the time for indexing grows with the square of the
-- number of items.
local OPENING_SQL = [[
create index if not exists of_thing on unread (thing);
pragma synchronous = normal;
pragma secure_delete = on;
pragma temp_store = memory;
create temp table there (thing integer primary key);
]]

local SQL = {
	read_metadata_value = "select value from about where name = ?",
	write_metadata_value = "insert or replace into about values (?, ?)",
	find_item = "select n, stamp from things where key = ?",
	read_key_and_stamp = "select key, stamp from things where n = ?",
	list_items_with_prefix = "select n, key from things where key >= ? and key < ? and key > ? order by key limit 200",
	insert_item = "insert into things (key, stamp) values (?, ?) returning n",
	update_stamp = "update things set stamp = ? where n = ?",
	count_items = "select count(*) from things",
	has_key_in_range = "select 1 from things where n = ? and key >= ? and key < ?",
	delete_item = "delete from things where n = ?",
	find_name_id = "select n from names where name = ?",
	insert_name = "insert into names (name) values (?) returning n",
	read_name = "select name from names where n = ?",
	list_name_ids = "select n from names",
	checkpoint_log = "pragma wal_checkpoint(truncate)",
	insert_unread_text = "insert or replace into unread values (?, ?, 0)",
	delete_unread_text = "delete from unread where thing = ? and name = ?",
	list_unread_name_ids = "select name from unread where thing = ?",
	mark_text_as_failed = "update unread set failed = 1 where thing = ? and name = ?",
	count_unread_texts = "select n.name, sum(u.failed = 0), sum(u.failed = 1) from unread u join names n on n.n = u.name group by u.name",
	list_unread_keys = "select t.key from unread u join things t on t.n = u.thing where u.failed = 0 order by u.thing limit ?",
	mark_as_existing = "insert or ignore into temp.there values (?)",
	clear_existing_marks = "delete from temp.there",
	list_unmarked_items = "select n, key from things where n > ? and n not in (select thing from temp.there) order by n limit 200",
}
--: is(SQL, Map(String, String))

-- Returns the exclusive upper bound for the range of all texts with this prefix.
local function prefix_upper_bound(prefix)
	--: is(prefix, String)
	--: returns(String)
	return prefix:sub(1, -2) .. string.char(math.min(255, (prefix:byte(-1) or 0) + 1))
end

local function for_each_row(query, values, callback)
	--: is(query, sqlite_database.PreparedStatement); is(values, List(sqlite_database.SqliteValue)); is(callback, Function({}, {}))
	--: returns()
	query:for_each_row(values, function()
		callback()
		return nil
	end)
end

local File = {}
File.__index = File

local function get_query(self, name)
	--: is(self, File)
	--: is(name, String)
	--: returns(sqlite_database.PreparedStatement)
	local cached_query = self.queries_by_name[name]
	if cached_query then return cached_query end
	local new_query = self.database:prepare(SQL[name] or error("no such query: " .. name))
	self.queries_by_name[name] = new_query
	return new_query
end

-- Returns the ID of a property name. If there is none, creates one if is_new is true, otherwise returns nil.
local function get_name_id(self, name, is_new)
	--: is(self, File)
	--: is(name, String); is(is_new, Boolean)
	--: returns(Optional(Number))
	local query = get_query(self, "find_name_id")
	if query:read_first_row({ sqlite_database.blob_from_bytes(name) }) then return query:get_number(1) end
	if not is_new then return nil end
	local insert_query = get_query(self, "insert_name")
	insert_query:read_first_row({ sqlite_database.blob_from_bytes(name) })
	return insert_query:get_number(1)
end

-- Opens the file, and creates it if it doesn't exist. Returns nil and an error message if that fails.
function M.open(options)
	--: is(options, IndexFileOptions)
	--: returns(Optional(File), Optional(String))
	local open = options.is_read_only and sqlite_database.open_database_read_only or sqlite_database.open_database
	local database, error_message = open(options.library, options.path)
	if not database then return nil, error_message end
	local queries_by_name = {}
	--: is(queries_by_name, Map(String, sqlite_database.PreparedStatement))
	local queries_by_sql = {}
	--: is(queries_by_sql, Map(String, sqlite_database.PreparedStatement))
	local opened_file = nil
	--: is(opened_file, Optional(File))
	local index = property_index.create_property_index({ query_from_sql = function(sql)
		local cached_query = queries_by_sql[sql]
		if cached_query then return cached_query end
		local new_query = database:prepare(sql)
		queries_by_sql[sql] = new_query
		return new_query
	end, get_name_id = function(name, is_new)
		if not opened_file then return nil end
		return get_name_id(opened_file, name, is_new)
	end, list_name_ids = function() return opened_file and opened_file:list_name_ids() or {} end, now_ms = options.now_ms })
	local self = setmetatable({ database = database, queries_by_name = queries_by_name, property_index = index }, File)
	opened_file = self
	local is_opened, open_error_message = pcall(function()
		local table_query = database:prepare("select count(*) from sqlite_master where name = 'about'")
		table_query:read_first_row({})
		local has_tables = table_query:get_number(1) == 1
		if options.is_read_only then
			if not has_tables or self:read_metadata_value("version") ~= tostring(VERSION) then error("it isn't ready", 0) end
			return
		end
		if has_tables and self:read_metadata_value("version") ~= tostring(VERSION) then
			-- Dropping the fts5 table also drops the tables that belong to it.
			local names_query, table_names = database:prepare("select name from sqlite_master where type = 'table' and name not like 'sqlite_%' and name not like 'postings_%'"), {}
			--: is(table_names, List(String))
			for_each_row(names_query, {}, function() table_names[#table_names + 1] = names_query:get_text_or_blob(1) end)
			for _, table_name in ipairs(table_names) do database:execute('drop table "' .. table_name .. '"') end
			database:execute("vacuum")
			has_tables = false
		end
		if not has_tables then
			if not database:run_transaction(function() if table_query:read_first_row({}) and table_query:get_number(1) == 0 then database:execute(TABLES_SQL .. property_index.TABLES_SQL .. "insert into about values ('version', " .. VERSION .. ")") end end) then error("another process is creating it", 0) end
		end
		database:execute(OPENING_SQL)
		-- Waiting for another writer is fine, because this process has nothing else to do.
		database:set_busy_timeout_ms(2000)
	end)
	if not is_opened then
		database:close()
		return nil, open_error_message
	end
	return self
end

function File:read_metadata_value(name)
	--: is(name, String)
	--: returns(String)
	local query = get_query(self, "read_metadata_value")
	if not query:read_first_row({ name }) then return "" end
	return query:get_text_or_blob(1) or ("%.0f"):format(query:get_number(1) or 0)
end

local function run_transaction(self, apply_changes)
	--: is(self, File)
	--: is(apply_changes, Function({}, {}))
	--: returns()
	if not self.database:run_transaction(apply_changes) then error("another process is writing to it", 0) end
end

-- Starts recording which items still exist. Returns the token from the last completed pass, and whether there was one.
function File:begin_pass()
	--: returns(String, Boolean)
	get_query(self, "clear_existing_marks"):execute({})
	return self:read_metadata_value("token"), self:read_metadata_value("is whole") ~= ""
end

-- Returns the stamp of each item, "" if it isn't indexed.
function File:read_stamps(keys)
	--: is(keys, List(String))
	--: returns(List(String))
	local stamps, query = {}, get_query(self, "find_item")
	--: is(stamps, List(String))
	for i, key in ipairs(keys) do stamps[i] = query:read_first_row({ sqlite_database.blob_from_bytes(key) }) and query:get_text_or_blob(2) or "" end
	return stamps
end

-- Returns the stamp of each item and its properties with these names, see PropertyIndex:read_original_properties.
function File:read_indexed_items(keys, names)
	--: is(keys, List(String)); is(names, List(String))
	--: returns(List(IndexedItem))
	local indexed_items, query, requested_names = {}, get_query(self, "find_item"), {}
	--: is(indexed_items, List(IndexedItem)); is(requested_names, Set(String))
	for _, name in ipairs(names) do requested_names[name] = true end
	for i, key in ipairs(keys) do
		local indexed_item = { stamp = "", properties = {} } --: is(indexed_item, IndexedItem)
		if query:read_first_row({ sqlite_database.blob_from_bytes(key) }) then
			local item_id = query:get_number(1) or 0
			indexed_item.stamp = query:get_text_or_blob(2) or ""
			indexed_item.properties = self.property_index:read_original_properties(item_id, requested_names)
		end
		indexed_items[i] = indexed_item
	end
	return indexed_items
end

-- Adds or replaces the items, and marks them as existing.
function File:put_items(items)
	--: is(items, List(ItemToIndex))
	--: returns()
	run_transaction(self, function()
		local query = get_query(self, "find_item")
		for _, item in ipairs(items) do
			local item_id = query:read_first_row({ sqlite_database.blob_from_bytes(item.key) }) and query:get_number(1) or nil
			if item_id then get_query(self, "update_stamp"):execute({ sqlite_database.blob_from_bytes(item.stamp), item_id })
			else
				local insert_query = get_query(self, "insert_item")
				insert_query:read_first_row({ sqlite_database.blob_from_bytes(item.key), sqlite_database.blob_from_bytes(item.stamp) })
				item_id = insert_query:get_number(1)
			end
			local stored_item_id = item_id or 0
			get_query(self, "mark_as_existing"):execute({ stored_item_id })
			self.property_index:set_properties(stored_item_id, item.properties)
			self:set_unread_names(stored_item_id, item.unread_text_names)
		end
	end)
end

function File:list_unread_name_ids(item_id)
	--: is(item_id, Number)
	--: returns(List(Number))
	local query, name_ids = get_query(self, "list_unread_name_ids"), {}
	--: is(name_ids, List(Number))
	for_each_row(query, { item_id }, function() name_ids[#name_ids + 1] = query:get_number(1) end)
	return name_ids
end

function File:set_unread_names(item_id, names)
	--: is(item_id, Number); is(names, List(String))
	--: returns()
	for _, name_id in ipairs(self:list_unread_name_ids(item_id)) do get_query(self, "delete_unread_text"):execute({ item_id, name_id }) end
	for _, name in ipairs(names) do get_query(self, "insert_unread_text"):execute({ get_name_id(self, name, true) or 0, item_id }) end
end

function File:mark_as_existing(keys)
	--: is(keys, List(String))
	--: returns()
	local query, mark_query = get_query(self, "find_item"), get_query(self, "mark_as_existing")
	for _, key in ipairs(keys) do
		local item_id = query:read_first_row({ sqlite_database.blob_from_bytes(key) }) and query:get_number(1)
		if item_id then mark_query:execute({ item_id }) end
	end
end

-- Calls callback(item_ids) with batches of all items whose key has this prefix.
function File:for_each_batch_with_prefix(prefix, callback)
	--: is(prefix, String); is(callback, Function({ List(Number) }, {}))
	--: returns()
	local last_key, query = "", get_query(self, "list_items_with_prefix")
	while true do
		local item_ids = {}
		--: is(item_ids, List(Number))
		for_each_row(query, { sqlite_database.blob_from_bytes(prefix), sqlite_database.blob_from_bytes(prefix_upper_bound(prefix)), sqlite_database.blob_from_bytes(last_key) }, function()
			item_ids[#item_ids + 1] = query:get_number(1)
			last_key = query:get_text_or_blob(2) or last_key
		end)
		if #item_ids == 0 then return end
		callback(item_ids)
	end
end

function File:mark_prefixes_as_existing(prefixes)
	--: is(prefixes, List(String))
	--: returns()
	local query = get_query(self, "mark_as_existing")
	for _, prefix in ipairs(prefixes) do self:for_each_batch_with_prefix(prefix, function(item_ids) for _, item_id in ipairs(item_ids) do query:execute({ item_id }) end end) end
end

local function remove_item_ids(self, item_ids)
	--: is(self, File)
	--: is(item_ids, List(Number))
	--: returns()
	run_transaction(self, function()
		for _, item_id in ipairs(item_ids) do
			self.property_index:set_properties(item_id, nil)
			self:set_unread_names(item_id, {})
			get_query(self, "delete_item"):execute({ item_id })
		end
	end)
end

-- includes_descendants: Also removes the items whose keys continue with "/".
function File:remove_items(keys, includes_descendants)
	--: is(keys, List(String)); is(includes_descendants, Boolean)
	--: returns()
	local item_ids, query = {}, get_query(self, "find_item")
	--: is(item_ids, List(Number))
	for _, key in ipairs(keys) do
		if query:read_first_row({ sqlite_database.blob_from_bytes(key) }) then item_ids[#item_ids + 1] = query:get_number(1) end
		if includes_descendants then self:for_each_batch_with_prefix(key .. "/", function(descendant_ids) remove_item_ids(self, descendant_ids) end) end
	end
	if #item_ids > 0 then remove_item_ids(self, item_ids) end
end

-- end_pass(token, is_complete, started_unix_seconds): If is_complete is true, removes all items that weren't put or marked as existing
--   since begin_pass. token: Returned by the next begin_pass.
function File:end_pass(token, is_complete, started_unix_seconds)
	--: is(token, String); is(is_complete, Boolean); is(started_unix_seconds, Number)
	--: returns()
	if is_complete then
		local last_item_id, query = 0, get_query(self, "list_unmarked_items")
		while true do
			local item_ids = {}
			--: is(item_ids, List(Number))
			for_each_row(query, { last_item_id }, function() item_ids[#item_ids + 1] = query:get_number(1) end)
			if #item_ids == 0 then break end
			last_item_id = item_ids[#item_ids] or last_item_id
			remove_item_ids(self, item_ids)
		end
	end
	run_transaction(self, function()
		get_query(self, "write_metadata_value"):execute({ "token", sqlite_database.blob_from_bytes(token) })
		get_query(self, "write_metadata_value"):execute({ "is whole", sqlite_database.blob_from_bytes("yes") })
		get_query(self, "write_metadata_value"):execute({ "looked at", sqlite_database.blob_from_bytes(("%.0f"):format(started_unix_seconds)) })
	end)
	get_query(self, "clear_existing_marks"):execute({})
end

-- Returns the counts for each property name that has unread or failed texts.
function File:count_unread_texts()
	--: returns(List(UnreadTextCount))
	local unread_text_counts, query = {}, get_query(self, "count_unread_texts")
	--: is(unread_text_counts, List(UnreadTextCount))
	for_each_row(query, {}, function() unread_text_counts[#unread_text_counts + 1] = { name = query:get_text_or_blob(1) or "", unread_count = query:get_number(2) or 0, failed_count = query:get_number(3) or 0 } end)
	return unread_text_counts
end

-- Returns the keys of items with unread texts, without those whose texts are marked as failed.
function File:list_unread_keys(max_count)
	--: is(max_count, Number)
	--: returns(List(String))
	local keys, query = {}, get_query(self, "list_unread_keys")
	--: is(keys, List(String))
	for_each_row(query, { max_count }, function() keys[#keys + 1] = query:get_text_or_blob(1) end)
	return keys
end

function File:mark_texts_as_failed(key)
	--: is(key, String)
	--: returns()
	local query = get_query(self, "find_item")
	local item_id = query:read_first_row({ sqlite_database.blob_from_bytes(key) }) and query:get_number(1)
	if not item_id then return end
	run_transaction(self, function() for _, name_id in ipairs(self:list_unread_name_ids(item_id)) do get_query(self, "mark_text_as_failed"):execute({ item_id, name_id }) end end)
end

function File:list_name_ids()
	--: returns(List(Number))
	local name_ids, query = {}, get_query(self, "list_name_ids")
	--: is(name_ids, List(Number))
	for_each_row(query, {}, function() name_ids[#name_ids + 1] = query:get_number(1) end)
	return name_ids
end

-- Returns the number of items, and for each name the number of items that have a true boolean property with this name.
function File:count_items(names)
	--: is(names, List(String))
	--: returns(Number, List(Number))
	local query, counts = get_query(self, "count_items"), {}
	--: is(counts, List(Number))
	query:read_first_row({})
	for i, name in ipairs(names) do
		local name_id = get_name_id(self, name, false)
		counts[i] = name_id and self.property_index:count_true_values(name_id) or 0
	end
	return query:get_number(1) or 0, counts
end

local function create_unread_text(self, name_id)
	--: is(self, File)
	--: is(name_id, Number)
	--: returns(property.UnreadText)
	local query = get_query(self, "read_name")
	query:read_first_row({ name_id })
	return { name = query:get_text_or_blob(1) or "", read = function() error("nothing is read here", 0) end }
end

-- key_prefix: Only finds items whose keys start with this. Conditions that depend on unread texts don't match.
function File:search(conditions, key_prefix)
	--: is(conditions, List(property.Condition)); is(key_prefix, String)
	--: returns(IndexFileSearch)
	local scope = nil --: is(scope, Optional(property_index.SearchScope))
	if key_prefix ~= "" then
		local last_key, query, key_query = "", get_query(self, "list_items_with_prefix"), get_query(self, "has_key_in_range")
		scope = { scope_cursor = { read_next_candidates = function()
			local item_ids = {}
			--: is(item_ids, List(Number))
			for_each_row(query, { sqlite_database.blob_from_bytes(key_prefix), sqlite_database.blob_from_bytes(prefix_upper_bound(key_prefix)), sqlite_database.blob_from_bytes(last_key) }, function()
				item_ids[#item_ids + 1] = query:get_number(1)
				last_key = query:get_text_or_blob(2) or last_key
			end)
			return item_ids, #item_ids == 0, false
		end }, contains_item = function(item_id) return key_query:read_first_row({ item_id, sqlite_database.blob_from_bytes(key_prefix), sqlite_database.blob_from_bytes(prefix_upper_bound(key_prefix)) }) end }
	end
	local item_search, item_query = self.property_index:search(conditions, function(item_id)
		--: is(item_id, Number)
		local unread_texts, name_ids = {}, self:list_unread_name_ids(item_id)
		--: is(unread_texts, List(property.UnreadText))
		for _, name_id in ipairs(name_ids) do unread_texts[#unread_texts + 1] = create_unread_text(self, name_id) end
		return unread_texts
	end, scope), get_query(self, "read_key_and_stamp")
	return { find_next_items = function(max_count, max_ms)
		local item_ids, is_end = item_search.find_next_item_ids(max_count, max_ms)
		local found_items = {}
		--: is(found_items, List(FoundItem))
		for _, item_id in ipairs(item_ids) do if item_query:read_first_row({ item_id }) then found_items[#found_items + 1] = { key = item_query:get_text_or_blob(1) or "", stamp = item_query:get_text_or_blob(2) or "" } end end
		return found_items, is_end
	end }
end

-- Also removes deleted data from the write-ahead log.
function File:checkpoint_log()
	--: returns()
	get_query(self, "checkpoint_log"):read_first_row({})
end

function File:close()
	--: returns()
	self.database:close()
end

return M
