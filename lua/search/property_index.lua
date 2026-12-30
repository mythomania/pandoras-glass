-- The index of properties, for finding matching things without checking all of them. Things are identified by numbers: those of a source (search.index_file) and those of our own store (object_store.store_database), each with
-- tables in its own database. docs/finding.md explains the design and how it scales.
--
--   by_value.TABLES: the SQL statements that create its tables
--   by_value.new({ query, name, names, now_ms }) -> values
--     query(sql) -> a rows.Query of the current connection. name(name, is_new) -> the number of a property name; if it has none, one is created if is_new, or else nil is returned. names() -> the numbers of all names
--     values:put(n, properties): replaces the properties of this thing. nil: removes it. Only within a transaction
--     values:count(name) -> how many things have this yes or no with yes
--     values:record(n) -> its indexed properties, with folded texts, or nil
--     values:written(n, wanted) -> its properties whose names are in `wanted`, texts as they were put; {} if there is none. A text over WRITTEN bytes and a content (property.names.text) come folded
--     values:leads(condition) -> Leads: each returns all things that match this condition, and possibly others. The condition's texts have to be folded. Empty if the index can't be used for it
--     values:search(conditions, unread_of, within) -> a Search: go_on(count, ms) -> numbers, and whether that was all. The order is arbitrary. unread_of(n): its texts that haven't been read yet
--       within: only things that are among these. nil: all
--
-- Texts are split into units: words, which end at spaces and punctuation; single punctuation marks; and pairs of characters for scripts without spaces, and for words that are too long to be
-- natural language. The postings store where units occur: an SQLite index (fts5) of texts such as "12 12n3": unit 12, which occurs in the property with name 3.
local fold = require("unicode.folding")
local property = require("search.property")
local sqlite_database = require("object_store.sqlite_database")
local index_protocol = require("search.index_protocol")

local M = {}

--: PropertyIndexOptions = { query_from_sql = Function({ String }, { sqlite_database.Query }), get_name_id = Function({ String, Boolean }, { Optional(Number) }), list_name_ids = Function({}, { List(Number) }), now_ms = Function({}, { Number }) }
--: PropertySearch = { find_next_item_ids = Function({ Number, Number }, { List(Number), Boolean }) }
-- next(count) -> at most this many numbers of things, possibly with repetitions; whether that was all; and whether all of these are certain to match
-- lead: returns all of them, in any order. has(n): whether it's one
--: SearchScope = { scope_cursor = CandidateCursor, contains_item = Function({ Number }, { Boolean }) }
--: CandidateCursor = { read_next_candidates = Function({ Number }, { List(Number), Boolean, Boolean }) }
-- A row of `has`, `texts` or `amounts`, without the thing
--: IndexRow = { index_table_name = String, name_id = Number, text_prefix = String, amount_type = Number, amount = Number }
--: IndexedUnits = { unit_texts = List(String), name_ids_by_unit = Map(String, List(Number)) }

-- Longer words (in bytes) are indexed as pairs.
local MAX_WORD_BYTES = 24
-- The length of the prefix that is indexed for "text is" (bytes). The rest is compared with the record.
local TEXT_PREFIX_BYTES = 60
-- A text up to this length (bytes) is also kept as it was put, if folding changed it: a name or a title. A thing's content (property.names.text) never is.
local MAX_ORIGINAL_TEXT_BYTES = 200
-- How many words are combined in one query, and how many things are requested at first.
local WORDS_PER_QUERY, INITIAL_BATCH_SIZE = 48, 64
-- After this many things from a list, it's worth checking whether there are fewer in total.
local MIN_COUNT_BEFORE_COMPARISON = 2000
local PAIR_PREFIX = "\1"
local NUMBER_TYPE, TIME_TYPE, BOOLEAN_TYPE = 1, 2, 3

M.TABLES_SQL = [[
create table records (n integer primary key, record blob not null);
create table has (name, thing, primary key (name, thing)) without rowid;
create table texts (value blob, name, thing, primary key (value, name, thing)) without rowid;
create table amounts (name, kind, amount, thing, primary key (name, kind, amount, thing)) without rowid;
create table words (n integer primary key, word blob not null unique, count integer not null);
create table endings (ending blob, word, primary key (ending, word)) without rowid;
create virtual table postings using fts5(text, content='', columnsize=0, detail=none, tokenize='ascii');
insert into postings (postings, rank) values ('secure-delete', 1);
]]

local SQL = {
	read_record = "select record from records where n = ?",
	insert_record = "insert or replace into records values (?, ?)",
	delete_record = "delete from records where n = ?",
	insert_into_has = "insert or ignore into has values (?, ?)",
	delete_from_has = "delete from has where name = ? and thing = ?",
	insert_into_texts = "insert or ignore into texts values (?, ?, ?)",
	delete_from_texts = "delete from texts where value = ? and name = ? and thing = ?",
	insert_into_amounts = "insert or ignore into amounts values (?, ?, ?, ?)",
	delete_from_amounts = "delete from amounts where name = ? and kind = ? and amount = ? and thing = ?",
	find_word_id = "select n from words where word = ?",
	insert_word = "insert into words (word, count) values (?, 0) returning n",
	change_word_count = "update words set count = count + ? where n = ?",
	delete_unused_word = "delete from words where n = ? and count <= 0 returning n",
	insert_suffix = "insert or ignore into endings values (?, ?)",
	delete_suffix = "delete from endings where ending = ? and word = ?",
	insert_postings = "insert into postings (rowid, text) values (?, ?)",
	delete_postings = "insert into postings (postings, rowid, text) values ('delete', ?, ?)",
	list_items = "select n from records where n > ? order by n limit ?",
	count_items = "select count(*) from records",
	find_by_name = "select thing from has where name = ? and thing > ? order by thing limit ?",
	find_by_text_and_name = "select thing from texts where value = ? and name = ? and thing > ? order by thing limit ?",
	find_by_text = "select name, thing from texts where value = ? and (name, thing) > (?, ?) order by name, thing limit ?",
	find_by_amount = "select amount, thing from amounts where name = ? and kind = ? and amount <= ? and (amount, thing) > (?, ?) order by amount, thing limit ?",
	count_true_values = "select count(*) from amounts where name = ? and kind = 3 and amount = 1",
	find_postings = "select rowid from postings where postings match ? and rowid > ? order by rowid limit ?",
	find_words_containing = "select ending, word from endings where ending >= ? and ending < ? and (ending, word) > (?, ?) order by ending, word limit ?",
	find_words_ending_with = "select ending, word from endings where ending = ? and word > ? order by word limit ?",
	find_words_starting_with = "select word, n from words where word >= ? and word < ? and word > ? order by word limit ?",
}
--: is(SQL, Map(String, String))

-- The upper bound for a range of all texts with this prefix.
local function prefix_upper_bound(prefix)
	--: is(prefix, String)
	--: returns(String)
	return prefix:sub(1, -2) .. string.char(math.min(255, (prefix:byte(-1) or 0) + 1))
end

-- Whether the character belongs to a script without spaces between words: Thai, Lao, Burmese, Khmer, Chinese and Japanese.
local function is_in_script_without_spaces(character)
	--: is(character, String)
	--: returns(Boolean)
	local first_byte, second_byte = character:byte(1, 2)
	if not first_byte or not second_byte or first_byte < 0xE0 then return false end
	if first_byte == 0xE0 then return second_byte >= 0xB8 and second_byte <= 0xBB end
	if first_byte == 0xE1 then return second_byte == 0x80 or second_byte == 0x81 or second_byte == 0x9E or second_byte == 0x9F end
	if first_byte == 0xE2 then return second_byte >= 0xBA end
	if first_byte >= 0xE3 and first_byte <= 0xE9 then return true end
	return first_byte == 0xEF and second_byte >= 0xA4 and second_byte <= 0xAB or first_byte == 0xF0 and second_byte >= 0xA0
end

local CHARACTER = "[%z\1-\127\194-\244][\128-\191]*"

-- Calls f() for each row.
local function for_each_row(query, values, callback)
	--: is(query, sqlite_database.Query); is(values, List(sqlite_database.Value)); is(callback, Function({}, {}))
	--: returns()
	query:for_each_row(values, function()
		callback()
		return nil
	end)
end

-- Calls cut(kind, text, from, to) for each part of a folded text: "word", "punctuation", or "character pairs": characters that are indexed as pairs.
local function split_into_pieces(text, callback)
	--: is(text, String); is(callback, Function({ String, String, Number, Number }, {}))
	--: returns()
	for captured_position, token in text:gmatch("()([^ ]+)") do
		local token_start = tonumber(captured_position) or 0
		if not token:find("[^%w]") then callback("word", token, token_start, token_start + #token - 1)
		else
			local position = 1
			while position <= #token do
				local run = token:match("^[%w\128-\255]+", position)
				if not run then
					callback("punctuation", token:sub(position, position), token_start + position - 1, token_start + position - 1)
					position = position + 1
				else
					local run_start = token_start + position - 1
					position = position + #run
					if not run:find("[\224-\244]") then callback("word", run, run_start, run_start + #run - 1)
					else
						local part_start, was_paired, character_position = 1, nil, 1
						--: is(was_paired, Optional(Boolean))
						local function finish_part()
							if was_paired ~= nil and character_position > part_start then callback(was_paired and "character pairs" or "word", run:sub(part_start, character_position - 1), run_start + part_start - 1, run_start + character_position - 2) end
							part_start = character_position
						end
						for captured_character in run:gmatch(CHARACTER) do
							local character = tostring(captured_character)
							local is_unspaced = is_in_script_without_spaces(character)
							if is_unspaced ~= was_paired then
								finish_part()
								was_paired = is_unspaced
							end
							character_position = character_position + #character
						end
						finish_part()
					end
				end
			end
		end
	end
end

-- The last character is also added alone, so that a prefix search for a character finds every occurrence. is_open: the text may continue, so the last one isn't added.
local function for_each_pair(text, may_continue, callback)
	--: is(text, String); is(may_continue, Boolean); is(callback, Function({ String }, {}))
	--: returns()
	local previous_character = nil
	--: is(previous_character, Optional(String))
	for captured_character in text:gmatch(CHARACTER) do
		local character = tostring(captured_character)
		if previous_character then callback(PAIR_PREFIX .. previous_character .. character) end
		previous_character = character
	end
	if previous_character and not may_continue then callback(PAIR_PREFIX .. previous_character) end
end

-- All suffixes of a word that start at a character boundary.
local function for_each_suffix(word, callback)
	--: is(word, String); is(callback, Function({ String }, {}))
	--: returns()
	if word:sub(1, 1) == PAIR_PREFIX then return end
	for i = 1, #word do
		local first_byte = word:byte(i) or 0
		if first_byte < 128 or first_byte >= 192 then callback(word:sub(i)) end
	end
end

local PropertyIndex = {}
PropertyIndex.__index = PropertyIndex

function M.new(options)
	--: is(options, PropertyIndexOptions)
	--: returns(PropertyIndex)
	return setmetatable({ query_from_sql = options.query_from_sql, get_name_id = options.get_name_id, list_name_ids = options.list_name_ids, now_ms = options.now_ms }, PropertyIndex)
end

function PropertyIndex:get_query(name)
	--: is(name, String)
	--: returns(sqlite_database.Query)
	return self.query_from_sql(SQL[name] or error("no such query: " .. name))
end

function PropertyIndex:read_record(item_id)
	--: is(item_id, Number)
	--: returns(Optional(List(property.Property)))
	local query = self:get_query("read_record")
	if not query:read_first_row({ item_id }) then return nil end
	return index_protocol.create_reader(index_protocol.decode_texts(query:text(1) or ""), 1).read_next_properties()
end

-- A record is its folded properties, then those short texts that folding changed, as they were put: a second list that `record` doesn't read. Records from before this have none.
function PropertyIndex:read_original_properties(item_id, requested_names)
	--: is(item_id, Number); is(requested_names, Set(String))
	--: returns(List(property.Property))
	local properties, query = {}, self:get_query("read_record") --: is(properties, List(property.Property))
	if not query:read_first_row({ item_id }) then return properties end
	local record_texts = index_protocol.decode_texts(query:text(1) or "")
	local folded_properties, originals_start = index_protocol.create_reader(record_texts, 1).read_next_properties(), 2 + 3 * (tonumber(record_texts[1]) or 0)
	local original_properties = #record_texts >= originals_start and index_protocol.create_reader(record_texts, originals_start).read_next_properties() or {}
	-- Each is used once, so that two texts with the same folded form both come back.
	local used_indexes = {} --: is(used_indexes, Set(Number))
	for _, folded_property in ipairs(folded_properties) do
		if not requested_names[folded_property.name] then continue end
		local restored_property, text = folded_property, property.list_texts({ folded_property }, folded_property.name)[1]
		for i, original_property in ipairs(text and original_properties or {}) do
			if not used_indexes[i] and original_property.name == folded_property.name and fold(property.list_texts({ original_property }, original_property.name)[1] or "") == text then
				used_indexes[i], restored_property = true, original_property
				break
			end
		end
		properties[#properties + 1] = restored_property
	end
	return properties
end

-- The index rows for these properties, without duplicates, and their units.
function PropertyIndex:create_rows_and_units(properties)
	--: is(properties, List(property.Property))
	--: returns(Map(String, IndexRow), IndexedUnits)
	local rows_by_id, units, seen_units = {}, { unit_texts = {}, name_ids_by_unit = {} }, {}
	--: is(rows_by_id, Map(String, IndexRow)); is(units, IndexedUnits); is(seen_units, Set(String))
	local function add_row(table_name, name_id, value, amount_type, amount)
		--: is(table_name, String); is(name_id, Number); is(value, String); is(amount_type, Number); is(amount, Number)
		--: returns()
		rows_by_id[("%s %d %d %.17g "):format(table_name, name_id, amount_type, amount) .. value] = { index_table_name = table_name, name_id = name_id, text_prefix = value, amount_type = amount_type, amount = amount }
	end
	for _, indexed_property in ipairs(properties) do
		local name_id = self.get_name_id(indexed_property.name, true) or 0
		add_row("has", name_id, "", 0, 0)
		if indexed_property.discriminator == "text" then
			add_row("texts", name_id, indexed_property.text:sub(1, TEXT_PREFIX_BYTES), 0, 0)
			local function add_unit(unit_text)
				--: is(unit_text, String)
				--: returns()
				local unit_key = unit_text .. "\0" .. name_id
				if seen_units[unit_key] then return end
				seen_units[unit_key] = true
				local name_ids = units.name_ids_by_unit[unit_text]
				if name_ids then name_ids[#name_ids + 1] = name_id
				else units.unit_texts[#units.unit_texts + 1], units.name_ids_by_unit[unit_text] = unit_text, { name_id } end
			end
			split_into_pieces(indexed_property.text, function(piece_type, piece) if piece_type == "character pairs" or piece_type == "word" and #piece > MAX_WORD_BYTES then for_each_pair(piece, false, add_unit) else add_unit(piece) end end)
		elseif indexed_property.discriminator == "number" then if indexed_property.number == indexed_property.number then add_row("amounts", name_id, "", NUMBER_TYPE, indexed_property.number) end
		elseif indexed_property.discriminator == "time" then if indexed_property.unix_seconds == indexed_property.unix_seconds then add_row("amounts", name_id, "", TIME_TYPE, indexed_property.unix_seconds) end
		else add_row("amounts", name_id, "", BOOLEAN_TYPE, indexed_property.is_true and 1 or 0) end
	end
	return rows_by_id, units
end

function PropertyIndex:find_word_id(word)
	--: is(word, String)
	--: returns(Optional(Number))
	local query = self:get_query("find_word_id")
	return query:read_first_row({ sqlite_database.bytes(word) }) and query:number(1) or nil
end

-- The text for a thing in the postings. numbers: is filled with the number of each unit.
function PropertyIndex:create_postings_text(units, word_ids)
	--: is(units, IndexedUnits); is(word_ids, Map(String, Number))
	--: returns(String)
	local parts = {}
	--: is(parts, List(String))
	for _, unit in ipairs(units.unit_texts) do
		local word_id = word_ids[unit] or self:find_word_id(unit)
		if word_id then
			word_ids[unit] = word_id
			parts[#parts + 1] = ("%d"):format(word_id)
			for _, name_id in ipairs(units.name_ids_by_unit[unit] or {}) do parts[#parts + 1] = ("%dn%d"):format(word_id, name_id) end
		end
	end
	return table.concat(parts, " ")
end

local NO_PROPERTIES = {} --: is(NO_PROPERTIES, List(property.Property))

function PropertyIndex:set_properties(item_id, properties)
	--: is(item_id, Number); is(properties, Optional(List(property.Property)))
	--: returns()
	local old_properties, new_properties = self:read_record(item_id) or NO_PROPERTIES, property.case_fold_properties(properties or NO_PROPERTIES)
	if properties then
		local record_texts = {}
		--: is(record_texts, List(String))
		index_protocol.append_properties(record_texts, new_properties)
		local original_properties = {} --: is(original_properties, List(property.Property))
		for i, new_property in ipairs(properties) do
			local text = property.list_texts({ new_property }, new_property.name)[1]
			if text and new_property.name ~= property.names.text and #text <= MAX_ORIGINAL_TEXT_BYTES and text ~= property.list_texts({ new_properties[i] }, new_property.name)[1] then original_properties[#original_properties + 1] = new_property end
		end
		if #original_properties > 0 then index_protocol.append_properties(record_texts, original_properties) end
		self:get_query("insert_record"):run({ item_id, sqlite_database.bytes(index_protocol.encode_texts(record_texts)) })
	else self:get_query("delete_record"):run({ item_id }) end
	local old_rows, old_units = self:create_rows_and_units(old_properties)
	local new_rows, new_units = self:create_rows_and_units(new_properties)
	local function change_row(index_row, query_prefix)
		--: is(index_row, IndexRow); is(query_prefix, String)
		--: returns()
		local query = self:get_query(query_prefix .. index_row.index_table_name)
		if index_row.index_table_name == "has" then query:run({ index_row.name_id, item_id })
		elseif index_row.index_table_name == "texts" then query:run({ sqlite_database.bytes(index_row.text_prefix), index_row.name_id, item_id })
		else query:run({ index_row.name_id, index_row.amount_type, index_row.amount, item_id }) end
	end
	for row_id, old_row in pairs(old_rows) do if not new_rows[row_id] then change_row(old_row, "delete_from_") end end
	for row_id, new_row in pairs(new_rows) do if not old_rows[row_id] then change_row(new_row, "insert_into_") end end
	local word_ids = {}
	--: is(word_ids, Map(String, Number))
	if #old_units.unit_texts > 0 then self:get_query("delete_postings"):run({ item_id, self:create_postings_text(old_units, word_ids) }) end
	local count_query = self:get_query("change_word_count")
	for _, unit in ipairs(new_units.unit_texts) do
		if old_units.name_ids_by_unit[unit] then continue end
		local word_id = self:find_word_id(unit)
		if not word_id then
			local insert_query = self:get_query("insert_word")
			insert_query:read_first_row({ sqlite_database.bytes(unit) })
			local new_word_id = insert_query:number(1) or 0
			word_id = new_word_id
			for_each_suffix(unit, function(suffix) self:get_query("insert_suffix"):run({ sqlite_database.bytes(suffix), new_word_id }) end)
		end
		word_ids[unit] = word_id
		count_query:run({ 1, word_id })
	end
	for _, unit in ipairs(old_units.unit_texts) do
		local word_id = word_ids[unit]
		if new_units.name_ids_by_unit[unit] or not word_id then continue end
		count_query:run({ -1, word_id })
		if self:get_query("delete_unused_word"):read_first_row({ word_id }) then
			for_each_suffix(unit, function(suffix) self:get_query("delete_suffix"):run({ sqlite_database.bytes(suffix), word_id }) end)
		end
	end
	if #new_units.unit_texts > 0 then self:get_query("insert_postings"):run({ item_id, self:create_postings_text(new_units, word_ids) }) end
end

-- A Lead from a query that continues after the last thing it returned. ask() gets the query on each call, because the connection may have changed.
local function create_cursor(is_certain, query_next)
	--: is(is_certain, Boolean); is(query_next, Function({ Number, Function({ Number }, {}) }, {}))
	--: returns(CandidateCursor)
	return { read_next_candidates = function(max_count)
		local item_ids = {}
		--: is(item_ids, List(Number))
		query_next(max_count, function(item_id) item_ids[#item_ids + 1] = item_id end)
		return item_ids, #item_ids < max_count, is_certain
	end }
end

-- Concatenates leads. another() -> the next lead, or nil after the last.
local function concatenate_cursors(get_next_cursor)
	--: is(get_next_cursor, Function({}, { Optional(CandidateCursor) }))
	--: returns(CandidateCursor)
	local current_cursor = get_next_cursor()
	--: is(current_cursor, Optional(CandidateCursor))
	return { read_next_candidates = function(max_count)
		if not current_cursor then return {}, true, true end
		local item_ids, is_end, is_certain = current_cursor.read_next_candidates(max_count)
		if is_end then current_cursor = get_next_cursor() end
		return item_ids, current_cursor == nil, is_certain
	end }
end

local function join_cursors(cursors)
	--: is(cursors, List(CandidateCursor))
	--: returns(CandidateCursor)
	local index = 0
	return concatenate_cursors(function()
		index = index + 1
		return cursors[index]
	end)
end

local function mark_uncertain(cursor)
	--: is(cursor, CandidateCursor)
	--: returns(CandidateCursor)
	return { read_next_candidates = function(max_count)
		local item_ids, is_end = cursor.read_next_candidates(max_count)
		return item_ids, is_end, false
	end }
end

function PropertyIndex:create_postings_cursor(is_certain, match_expression)
	--: is(is_certain, Boolean); is(match_expression, String)
	--: returns(CandidateCursor)
	local last_item_id = 0
	return create_cursor(is_certain, function(max_count, callback)
		local query = self:get_query("find_postings")
		for_each_row(query, { match_expression, last_item_id, max_count }, function()
			last_item_id = query:number(1) or last_item_id
			callback(last_item_id)
		end)
	end)
end

-- The fts5 term for a unit in the property with this name, or in any.
local function fts_term(word_id, name_id)
	--: is(word_id, Number); is(name_id, Optional(Number))
	--: returns(String)
	return name_id and ('"%dn%d"'):format(word_id, name_id) or ('"%d"'):format(word_id)
end

-- A lead of all things that contain any of the units. some(count) -> the next numbers of units, at most this many; empty after the last.
function PropertyIndex:create_words_cursor(name_id, read_word_ids)
	--: is(name_id, Optional(Number)); is(read_word_ids, Function({ Number }, { List(Number) }))
	--: returns(CandidateCursor)
	return concatenate_cursors(function()
		local word_ids, terms, seen = read_word_ids(WORDS_PER_QUERY), {}, {}
		--: is(terms, List(String)); is(seen, Set(Number))
		if #word_ids == 0 then return nil end
		for _, word_id in ipairs(word_ids) do
			if not seen[word_id] then
				seen[word_id] = true
				terms[#terms + 1] = fts_term(word_id, name_id)
			end
		end
		return self:create_postings_cursor(true, table.concat(terms, " OR "))
	end)
end

function PropertyIndex:create_prefix_word_reader(prefix)
	--: is(prefix, String)
	--: returns(Function({ Number }, { List(Number) }))
	local last_word = ""
	return function(max_count)
		local word_ids, query = {}, self:get_query("find_words_starting_with")
		--: is(word_ids, List(Number))
		for_each_row(query, { sqlite_database.bytes(prefix), sqlite_database.bytes(prefix_upper_bound(prefix)), sqlite_database.bytes(last_word), max_count }, function()
			last_word = query:text(1) or last_word
			word_ids[#word_ids + 1] = query:number(2)
		end)
		return word_ids
	end
end

-- For text that is indexed as character pairs: things that contain all of its pairs.
function PropertyIndex:create_pairs_cursor(name_id, text)
	--: is(name_id, Optional(Number)); is(text, String)
	--: returns(CandidateCursor)
	local terms, is_missing, pair_count = {}, false, 0
	--: is(terms, List(String)); is(is_missing, Boolean)
	for_each_pair(text, true, function(pair)
		local word_id = self:find_word_id(pair)
		pair_count = pair_count + 1
		if word_id then terms[#terms + 1] = fts_term(word_id, name_id) else is_missing = true end
	end)
	if pair_count == 0 then return self:create_words_cursor(name_id, self:create_prefix_word_reader(PAIR_PREFIX .. text)) end
	if is_missing then return join_cursors({}) end
	return self:create_postings_cursor(pair_count == 1, table.concat(terms, " AND "))
end

-- For one part of the search text. goes_left, goes_right: whether the word may continue on that side, which is the case at the start and the end of the search text.
function PropertyIndex:create_piece_cursor(name_id, piece_type, text, may_continue_left, may_continue_right)
	--: is(name_id, Optional(Number)); is(piece_type, String); is(text, String); is(may_continue_left, Boolean); is(may_continue_right, Boolean)
	--: returns(CandidateCursor)
	if piece_type == "character pairs" then return self:create_pairs_cursor(name_id, text) end
	local function create_exact_word_reader()
		local is_read = false
		return function()
			local word_id = not is_read and self:find_word_id(text) or nil
			is_read = true
			return { word_id }
		end
	end
	if piece_type == "punctuation" then return self:create_words_cursor(name_id, create_exact_word_reader()) end
	local read_word_ids
	if may_continue_left then
		local last_suffix, last_word_id = "", 0
		read_word_ids = function(max_count)
			local word_ids, query = {}, self:get_query(may_continue_right and "find_words_containing" or "find_words_ending_with")
			--: is(word_ids, List(Number))
			for_each_row(query, may_continue_right and { sqlite_database.bytes(text), sqlite_database.bytes(prefix_upper_bound(text)), sqlite_database.bytes(last_suffix), last_word_id, max_count } or { sqlite_database.bytes(text), last_word_id, max_count }, function()
				last_suffix, last_word_id = query:text(1) or "", query:number(2) or 0
				word_ids[#word_ids + 1] = last_word_id
			end)
			return word_ids
		end
	elseif may_continue_right then read_word_ids = self:create_prefix_word_reader(text)
	else read_word_ids = create_exact_word_reader() end
	return join_cursors({ self:create_words_cursor(name_id, read_word_ids), self:create_pairs_cursor(name_id, text) })
end

-- The leads for a condition with folded texts. Each contains all things that match. Empty if the index can't be used for it.
function PropertyIndex:create_condition_cursors(condition)
	--: is(condition, property.Condition)
	--: returns(List(CandidateCursor))
	if condition.discriminator == "not" then return {} end
	if condition.discriminator == "any of" then
		local cursors = {}
		--: is(cursors, List(CandidateCursor))
		for _, inner_condition in ipairs(condition.conditions) do
			local inner_cursors = self:create_condition_cursors(inner_condition)
			local cursor = inner_cursors[1]
			if not cursor then return {} end
			cursors[#cursors + 1] = #inner_cursors == 1 and cursor or mark_uncertain(cursor)
		end
		return { join_cursors(cursors) }
	end
	local name_id = nil
	--: is(name_id, Optional(Number))
	if condition.name then
		name_id = self.get_name_id(condition.name, false)
		if not name_id then return { join_cursors({}) } end
	end
	if condition.discriminator == "text has" then
		local text, piece_cursors = condition.text, {}
		--: is(piece_cursors, List({ piece_cursor = CandidateCursor, sort_length = Number }))
		split_into_pieces(text, function(piece_type, piece, start_position, end_position)
			local cursor = self:create_piece_cursor(name_id, piece_type, piece, start_position == 1, end_position == #text)
			-- The index doesn't tell whether the parts are adjacent, so matches are unsure if there are several.
			piece_cursors[#piece_cursors + 1] = { piece_cursor = #piece == #text and cursor or mark_uncertain(cursor), sort_length = piece_type == "punctuation" and 0 or #piece }
		end)
		-- The longest first, because it's usually the rarest, and "any of" only uses the first.
		table.sort(piece_cursors, function(first, second) return first.sort_length > second.sort_length end)
		local cursors = {}
		--: is(cursors, List(CandidateCursor))
		for i, piece_cursor in ipairs(piece_cursors) do cursors[i] = piece_cursor.piece_cursor end
		return cursors
	end
	if condition.discriminator == "text is" then
		local text_prefix = sqlite_database.bytes(condition.text:sub(1, TEXT_PREFIX_BYTES))
		local last_name_id, last_item_id = -1, 0
		return { create_cursor(#condition.text < TEXT_PREFIX_BYTES, function(max_count, callback)
			local named_query, any_name_query = self:get_query("find_by_text_and_name"), self:get_query("find_by_text")
			if name_id then
				for_each_row(named_query, { text_prefix, name_id, last_item_id, max_count }, function()
					last_item_id = named_query:number(1) or last_item_id
					callback(last_item_id)
				end)
			else
				for_each_row(any_name_query, { text_prefix, last_name_id, last_item_id, max_count }, function()
					last_name_id, last_item_id = any_name_query:number(1) or last_name_id, any_name_query:number(2) or last_item_id
					callback(last_item_id)
				end)
			end
		end) }
	end
	if condition.discriminator == "has" then
		local last_item_id = 0
		return { create_cursor(true, function(max_count, callback)
			local query = self:get_query("find_by_name")
			for_each_row(query, { name_id or 0, last_item_id, max_count }, function()
				last_item_id = query:number(1) or last_item_id
				callback(last_item_id)
			end)
		end) }
	end
	local amount_type, min_amount, max_amount = BOOLEAN_TYPE, 0, 0
	if condition.discriminator == "number from to" then amount_type, min_amount, max_amount = NUMBER_TYPE, condition.min_number or -math.huge, condition.max_number or math.huge
	elseif condition.discriminator == "time from before" then amount_type, min_amount, max_amount = TIME_TYPE, condition.from_unix_seconds or -math.huge, condition.before_unix_seconds or math.huge
	else
		min_amount = condition.is_true and 1 or 0
		max_amount = min_amount
	end
	local cursors = {}
	--: is(cursors, List(CandidateCursor))
	for _, searched_name_id in ipairs(name_id and { name_id } or self.list_name_ids()) do
		local last_amount, last_item_id = min_amount, -1
		-- The query includes the end of the period, which the condition excludes, so matches are unsure.
		cursors[#cursors + 1] = create_cursor(condition.discriminator ~= "time from before", function(max_count, callback)
			local query = self:get_query("find_by_amount")
			for_each_row(query, { searched_name_id, amount_type, max_amount, last_amount, last_item_id, max_count }, function()
				last_amount, last_item_id = query:number(1) or last_amount, query:number(2) or last_item_id
				callback(last_item_id)
			end)
		end)
	end
	return { join_cursors(cursors) }
end

function PropertyIndex:search(conditions, list_unread_texts, scope)
	--: is(conditions, List(property.Condition)); is(list_unread_texts, Function({ Number }, { List(property.UnreadText) })); is(scope, Optional(SearchScope))
	--: returns(PropertySearch)
	local cursors, folded_conditions = {}, property.case_fold_conditions(conditions)
	--: is(cursors, List(CandidateCursor))
	for _, condition in ipairs(folded_conditions) do for _, cursor in ipairs(self:create_condition_cursors(condition)) do cursors[#cursors + 1] = cursor end end
	if scope then cursors[#cursors + 1] = scope.scope_cursor end
	local function create_all_items_cursor()
		--: returns(CandidateCursor)
		local last_item_id = 0
		return create_cursor(true, function(max_count, callback)
			local query = self:get_query("list_items")
			for_each_row(query, { last_item_id, max_count }, function()
				last_item_id = query:number(1) or last_item_id
				callback(last_item_id)
			end)
		end)
	end
	if #cursors == 0 then cursors[1] = create_all_items_cursor() end
	-- Reads all leads in turn until one of them ends: that is the shortest, and it contains all matches. If there's only one, its results are checked as they arrive.
	local item_ids_by_cursor, cursor_index, batch_size, chosen_cursor = {}, 0, INITIAL_BATCH_SIZE, #cursors == 1 and cursors[1] or nil
	--: is(item_ids_by_cursor, List(List(Number))); is(chosen_cursor, Optional(CandidateCursor))
	for i = 1, #cursors do item_ids_by_cursor[i] = {} end
	local candidates, candidate_index, is_end, checked_item_ids, read_count, covers_all_items = {}, 0, false, {}, 0, false
	--: is(candidates, List(Number)); is(is_end, Boolean); is(checked_item_ids, Set(Number)); is(covers_all_items, Boolean)
	return { find_next_item_ids = function(max_count, max_ms)
		local matched_item_ids, until_ms = {}, self.now_ms() + max_ms
		--: is(matched_item_ids, List(Number))
		repeat
			candidate_index = candidate_index + 1
			local item_id = candidates[candidate_index]
			if item_id then
				if not checked_item_ids[item_id] then
					checked_item_ids[item_id] = true
					if scope and not scope.contains_item(item_id) then continue end
					-- Conditions that depend on an unread text don't match, not even "not". The caller reports how many texts are unread.
					local folded_properties = self:read_record(item_id)
					if folded_properties and property.matches_case_folded_conditions(folded_properties, folded_conditions, list_unread_texts(item_id)) then matched_item_ids[#matched_item_ids + 1] = item_id end
				end
			elseif is_end then return matched_item_ids, true
			else
				candidates, candidate_index = {}, 0
				if chosen_cursor then
					candidates, is_end = chosen_cursor.read_next_candidates(INITIAL_BATCH_SIZE)
					read_count = read_count + #candidates
					-- The lists for a single letter can be longer in total than the list of all things. `taken` prevents duplicates after switching.
					if not covers_all_items and read_count > MIN_COUNT_BEFORE_COMPARISON and not is_end then
						local count_query = self:get_query("count_items")
						if count_query:read_first_row({}) and read_count > (count_query:number(1) or 0) then chosen_cursor, covers_all_items = create_all_items_cursor(), true end
						read_count = 0
					end
				else
					cursor_index = cursor_index + 1
					if cursor_index > #cursors then cursor_index, batch_size = 1, batch_size * 2 end
					local cursor, cursor_item_ids = cursors[cursor_index], item_ids_by_cursor[cursor_index]
					if cursor and cursor_item_ids then
						local item_ids, is_cursor_end = cursor.read_next_candidates(batch_size)
						for _, candidate_id in ipairs(item_ids) do cursor_item_ids[#cursor_item_ids + 1] = candidate_id end
						if is_cursor_end then candidates, is_end, item_ids_by_cursor = cursor_item_ids, true, {} end
					end
				end
			end
		until #matched_item_ids >= max_count or self.now_ms() > until_ms
		return matched_item_ids, false
	end }
end

function PropertyIndex:count_true_values(name_id)
	--: is(name_id, Number)
	--: returns(Number)
	local query = self:get_query("count_true_values")
	return query:read_first_row({ name_id }) and query:number(1) or 0
end


return M
