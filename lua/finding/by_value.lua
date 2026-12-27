-- The index of properties, for finding matching things without checking all of them. Things are identified by numbers: those of a source (finding.filed) and those of our own store (things.kept), each with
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
local property = require("finding.property")
local rows = require("things.rows")
local telling = require("finding.telling")

local M = {}

--: Options = { query = Function({ String }, { rows.Query }), name = Function({ String, Boolean }, { Optional(Number) }), names = Function({}, { List(Number) }), now_ms = Function({}, { Number }) }
--: Search = { go_on = Function({ Number, Number }, { List(Number), Boolean }) }
-- next(count) -> at most this many numbers of things, possibly with repetitions; whether that was all; and whether all of these are certain to match
-- lead: returns all of them, in any order. has(n): whether it's one
--: Within = { lead = Lead, has = Function({ Number }, { Boolean }) }
--: Lead = { next = Function({ Number }, { List(Number), Boolean, Boolean }) }
-- A row of `has`, `texts` or `amounts`, without the thing
--: Row = { table = String, name = Number, value = String, kind = Number, amount = Number }
--: Units = { list = List(String), names = Map(String, List(Number)) }

-- Longer words (in bytes) are indexed as pairs.
local MOST = 24
-- The length of the prefix that is indexed for "text is" (bytes). The rest is compared with the record.
local VALUE = 60
-- A text up to this length (bytes) is also kept as it was put, if folding changed it: a name or a title. A thing's content (property.names.text) never is.
local WRITTEN = 200
-- How many words are combined in one query, and how many things are requested at first.
local WORDS, FIRST = 48, 64
-- After this many things from a list, it's worth checking whether there are fewer in total.
local MANY = 2000
local PAIR = "\1"
local NUMBER, TIME, YES = 1, 2, 3

M.TABLES = [[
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
	record = "select record from records where n = ?",
	put_record = "insert or replace into records values (?, ?)",
	remove_record = "delete from records where n = ?",
	put_has = "insert or ignore into has values (?, ?)",
	remove_has = "delete from has where name = ? and thing = ?",
	put_texts = "insert or ignore into texts values (?, ?, ?)",
	remove_texts = "delete from texts where value = ? and name = ? and thing = ?",
	put_amounts = "insert or ignore into amounts values (?, ?, ?, ?)",
	remove_amounts = "delete from amounts where name = ? and kind = ? and amount = ? and thing = ?",
	word = "select n from words where word = ?",
	add_word = "insert into words (word, count) values (?, 0) returning n",
	count_word = "update words set count = count + ? where n = ?",
	remove_word = "delete from words where n = ? and count <= 0 returning n",
	put_ending = "insert or ignore into endings values (?, ?)",
	remove_ending = "delete from endings where ending = ? and word = ?",
	put_postings = "insert into postings (rowid, text) values (?, ?)",
	remove_postings = "insert into postings (postings, rowid, text) values ('delete', ?, ?)",
	find_all = "select n from records where n > ? order by n limit ?",
	count_all = "select count(*) from records",
	find_has = "select thing from has where name = ? and thing > ? order by thing limit ?",
	find_text = "select thing from texts where value = ? and name = ? and thing > ? order by thing limit ?",
	find_any_text = "select name, thing from texts where value = ? and (name, thing) > (?, ?) order by name, thing limit ?",
	find_amounts = "select amount, thing from amounts where name = ? and kind = ? and amount <= ? and (amount, thing) > (?, ?) order by amount, thing limit ?",
	count_so = "select count(*) from amounts where name = ? and kind = 3 and amount = 1",
	find_postings = "select rowid from postings where postings match ? and rowid > ? order by rowid limit ?",
	words_containing = "select ending, word from endings where ending >= ? and ending < ? and (ending, word) > (?, ?) order by ending, word limit ?",
	words_ending = "select ending, word from endings where ending = ? and word > ? order by word limit ?",
	words_beginning = "select word, n from words where word >= ? and word < ? and word > ? order by word limit ?",
}
--: is(SQL, Map(String, String))

-- The upper bound for a range of all texts with this prefix.
local function behind(start)
	--: is(start, String)
	return start:sub(1, -2) .. string.char(math.min(255, (start:byte(-1) or 0) + 1))
end
--: is_function(behind, { String }, { String })

-- Whether the character belongs to a script without spaces between words: Thai, Lao, Burmese, Khmer, Chinese and Japanese.
local function is_paired(character)
	--: is(character, String)
	local a, b = character:byte(1, 2)
	if not a or not b or a < 0xE0 then return false end
	if a == 0xE0 then return b >= 0xB8 and b <= 0xBB end
	if a == 0xE1 then return b == 0x80 or b == 0x81 or b == 0x9E or b == 0x9F end
	if a == 0xE2 then return b >= 0xBA end
	if a >= 0xE3 and a <= 0xE9 then return true end
	return a == 0xEF and b >= 0xA4 and b <= 0xAB or a == 0xF0 and b >= 0xA0
end
--: is_function(is_paired, { String }, { Boolean })

local CHARACTER = "[%z\1-\127\194-\244][\128-\191]*"

-- Calls f() for each row.
local function through(query, values, f)
	--: is(query, rows.Query); is(values, List(rows.Value)); is(f, Function({}, {}))
	query:each(values, function()
		f()
		return nil
	end)
end
--: is_function(through, { rows.Query, List(rows.Value), Function({}, {}) }, {})

-- Calls cut(kind, text, from, to) for each part of a folded text: "word", "mark", or "pairs": characters that are indexed as pairs.
local function pieces(text, cut)
	--: is(text, String); is(cut, Function({ String, String, Number, Number }, {}))
	for from, token in text:gmatch("()([^ ]+)") do
		local start = tonumber(from) or 0
		if not token:find("[^%w]") then cut("word", token, start, start + #token - 1)
		else
			local at = 1
			while at <= #token do
				local run = token:match("^[%w\128-\255]+", at)
				if not run then
					cut("mark", token:sub(at, at), start + at - 1, start + at - 1)
					at = at + 1
				else
					local begun = start + at - 1
					at = at + #run
					if not run:find("[\224-\244]") then cut("word", run, begun, begun + #run - 1)
					else
						local first, was, place = 1, nil, 1
						--: is(was, Optional(Boolean))
						local function end_here()
							if was ~= nil and place > first then cut(was and "pairs" or "word", run:sub(first, place - 1), begun + first - 1, begun + place - 2) end
							first = place
						end
						for one in run:gmatch(CHARACTER) do
							local character = tostring(one)
							local is = is_paired(character)
							if is ~= was then
								end_here()
								was = is
							end
							place = place + #character
						end
						end_here()
					end
				end
			end
		end
	end
end
--: is_function(pieces, { String, Function({ String, String, Number, Number }, {}) }, {})

-- The last character is also added alone, so that a prefix search for a character finds every occurrence. is_open: the text may continue, so the last one isn't added.
local function pairs_of(text, is_open, put)
	--: is(text, String); is(is_open, Boolean); is(put, Function({ String }, {}))
	local last = nil
	--: is(last, Optional(String))
	for one in text:gmatch(CHARACTER) do
		local character = tostring(one)
		if last then put(PAIR .. last .. character) end
		last = character
	end
	if last and not is_open then put(PAIR .. last) end
end
--: is_function(pairs_of, { String, Boolean, Function({ String }, {}) }, {})

-- All suffixes of a word that start at a character boundary.
local function endings_of(word, f)
	--: is(word, String); is(f, Function({ String }, {}))
	if word:sub(1, 1) == PAIR then return end
	for i = 1, #word do
		local first = word:byte(i) or 0
		if first < 128 or first >= 192 then f(word:sub(i)) end
	end
end
--: is_function(endings_of, { String, Function({ String }, {}) }, {})

local Values = {}
Values.__index = Values

function M.new(options)
	--: is(options, Options)
	return setmetatable({ query_of = options.query, name = options.name, names = options.names, now_ms = options.now_ms }, Values)
end
--: is_function(M.new, { Options }, { Values })

function Values:query(name)
	--: is(name, String)
	return self.query_of(SQL[name] or error("no such query: " .. name))
end
--: is_function(Values.query, { Values, String }, { rows.Query })

function Values:record(n)
	--: is(n, Number)
	local own = self:query("record")
	if not own:one({ n }) then return nil end
	return telling.taker(telling.unpacked(own:text(1) or ""), 1).properties()
end
--: is_function(Values.record, { Values, Number }, { Optional(List(property.Property)) })

-- A record is its folded properties, then those short texts that folding changed, as they were put: a second list that `record` doesn't read. Records from before this have none.
function Values:written(n, wanted)
	--: is(n, Number); is(wanted, Set(String))
	local out, own = {}, self:query("record") --: is(out, List(property.Property))
	if not own:one({ n }) then return out end
	local list = telling.unpacked(own:text(1) or "")
	local folded, after = telling.taker(list, 1).properties(), 2 + 3 * (tonumber(list[1]) or 0)
	local as_put = #list >= after and telling.taker(list, after).properties() or {}
	-- Each is used once, so that two texts with the same folded form both come back.
	local used = {} --: is(used, Set(Number))
	for _, one in ipairs(folded) do
		if not wanted[one.name] then continue end
		local now, text = one, property.texts({ one }, one.name)[1]
		for i, other in ipairs(text and as_put or {}) do
			if not used[i] and other.name == one.name and fold(property.texts({ other }, other.name)[1] or "") == text then
				used[i], now = true, other
				break
			end
		end
		out[#out + 1] = now
	end
	return out
end
--: is_function(Values.written, { Values, Number, Set(String) }, { List(property.Property) })

-- The index rows for these properties, without duplicates, and their units.
function Values:rows_of(properties)
	--: is(properties, List(property.Property))
	local all, units, taken = {}, { list = {}, names = {} }, {}
	--: is(all, Map(String, Row)); is(units, Units); is(taken, Set(String))
	local function put(kind_of_table, name, value, kind, amount)
		--: is(kind_of_table, String); is(name, Number); is(value, String); is(kind, Number); is(amount, Number)
		all[("%s %d %d %.17g "):format(kind_of_table, name, kind, amount) .. value] = { table = kind_of_table, name = name, value = value, kind = kind, amount = amount }
	end
	for _, one in ipairs(properties) do
		local name = self.name(one.name, true) or 0
		put("has", name, "", 0, 0)
		if one.is == "text" then
			put("texts", name, one.text:sub(1, VALUE), 0, 0)
			local function unit(own)
				--: is(own, String)
				local mark = own .. "\0" .. name
				if taken[mark] then return end
				taken[mark] = true
				local names = units.names[own]
				if names then names[#names + 1] = name
				else units.list[#units.list + 1], units.names[own] = own, { name } end
			end
			pieces(one.text, function(kind, text) if kind == "pairs" or kind == "word" and #text > MOST then pairs_of(text, false, unit) else unit(text) end end)
		elseif one.is == "number" then if one.number == one.number then put("amounts", name, "", NUMBER, one.number) end
		elseif one.is == "time" then if one.unix_seconds == one.unix_seconds then put("amounts", name, "", TIME, one.unix_seconds) end
		else put("amounts", name, "", YES, one.is_so and 1 or 0) end
	end
	return all, units
end
--: is_function(Values.rows_of, { Values, List(property.Property) }, { Map(String, Row), Units })

function Values:word(word)
	--: is(word, String)
	local known = self:query("word")
	return known:one({ rows.bytes(word) }) and known:number(1) or nil
end
--: is_function(Values.word, { Values, String }, { Optional(Number) })

-- The text for a thing in the postings. numbers: is filled with the number of each unit.
function Values:postings(units, numbers)
	--: is(units, Units); is(numbers, Map(String, Number))
	local out = {}
	--: is(out, List(String))
	for _, unit in ipairs(units.list) do
		local n = numbers[unit] or self:word(unit)
		if n then
			numbers[unit] = n
			out[#out + 1] = ("%d"):format(n)
			for _, name in ipairs(units.names[unit] or {}) do out[#out + 1] = ("%dn%d"):format(n, name) end
		end
	end
	return table.concat(out, " ")
end
--: is_function(Values.postings, { Values, Units, Map(String, Number) }, { String })

local NONE = {} --: is(NONE, List(property.Property))

function Values:put(n, properties)
	--: is(n, Number); is(properties, Optional(List(property.Property)))
	local before, after = self:record(n) or NONE, property.folded(properties or NONE)
	if properties then
		local out = {}
		--: is(out, List(String))
		telling.put_properties(out, after)
		local as_put = {} --: is(as_put, List(property.Property))
		for i, one in ipairs(properties) do
			local text = property.texts({ one }, one.name)[1]
			if text and one.name ~= property.names.text and #text <= WRITTEN and text ~= property.texts({ after[i] }, one.name)[1] then as_put[#as_put + 1] = one end
		end
		if #as_put > 0 then telling.put_properties(out, as_put) end
		self:query("put_record"):run({ n, rows.bytes(telling.packed(out)) })
	else self:query("remove_record"):run({ n }) end
	local old_rows, old_units = self:rows_of(before)
	local new_rows, new_units = self:rows_of(after)
	local function row(one, how)
		--: is(one, Row); is(how, String)
		local query = self:query(how .. one.table)
		if one.table == "has" then query:run({ one.name, n })
		elseif one.table == "texts" then query:run({ rows.bytes(one.value), one.name, n })
		else query:run({ one.name, one.kind, one.amount, n }) end
	end
	for id, one in pairs(old_rows) do if not new_rows[id] then row(one, "remove_") end end
	for id, one in pairs(new_rows) do if not old_rows[id] then row(one, "put_") end end
	local numbers = {}
	--: is(numbers, Map(String, Number))
	if #old_units.list > 0 then self:query("remove_postings"):run({ n, self:postings(old_units, numbers) }) end
	local count = self:query("count_word")
	for _, unit in ipairs(new_units.list) do
		if old_units.names[unit] then continue end
		local own = self:word(unit)
		if not own then
			local added = self:query("add_word")
			added:one({ rows.bytes(unit) })
			local number = added:number(1) or 0
			own = number
			endings_of(unit, function(ending) self:query("put_ending"):run({ rows.bytes(ending), number }) end)
		end
		numbers[unit] = own
		count:run({ 1, own })
	end
	for _, unit in ipairs(old_units.list) do
		local own = numbers[unit]
		if new_units.names[unit] or not own then continue end
		count:run({ -1, own })
		if self:query("remove_word"):one({ own }) then
			endings_of(unit, function(ending) self:query("remove_ending"):run({ rows.bytes(ending), own }) end)
		end
	end
	if #new_units.list > 0 then self:query("put_postings"):run({ n, self:postings(new_units, numbers) }) end
end
--: is_function(Values.put, { Values, Number, Optional(List(property.Property)) }, {})

-- A Lead from a query that continues after the last thing it returned. ask() gets the query on each call, because the connection may have changed.
local function lead_of(is_sure, ask)
	--: is(is_sure, Boolean); is(ask, Function({ Number, Function({ Number }, {}) }, {}))
	return { next = function(count)
		local some = {}
		--: is(some, List(Number))
		ask(count, function(n) some[#some + 1] = n end)
		return some, #some < count, is_sure
	end }
end
--: is_function(lead_of, { Boolean, Function({ Number, Function({ Number }, {}) }, {}) }, { Lead })

-- Concatenates leads. another() -> the next lead, or nil after the last.
local function one_by_one(another)
	--: is(another, Function({}, { Optional(Lead) }))
	local current = another()
	--: is(current, Optional(Lead))
	return { next = function(count)
		if not current then return {}, true, true end
		local some, is_end, is_sure = current.next(count)
		if is_end then current = another() end
		return some, current == nil, is_sure
	end }
end
--: is_function(one_by_one, { Function({}, { Optional(Lead) }) }, { Lead })

local function all_of(leads)
	--: is(leads, List(Lead))
	local at = 0
	return one_by_one(function()
		at = at + 1
		return leads[at]
	end)
end
--: is_function(all_of, { List(Lead) }, { Lead })

local function unsure(lead)
	--: is(lead, Lead)
	return { next = function(count)
		local some, is_end = lead.next(count)
		return some, is_end, false
	end }
end
--: is_function(unsure, { Lead }, { Lead })

function Values:postings_lead(is_sure, wanted)
	--: is(is_sure, Boolean); is(wanted, String)
	local after = 0
	return lead_of(is_sure, function(count, put)
		local own = self:query("find_postings")
		through(own, { wanted, after, count }, function()
			after = own:number(1) or after
			put(after)
		end)
	end)
end
--: is_function(Values.postings_lead, { Values, Boolean, String }, { Lead })

-- The fts5 term for a unit in the property with this name, or in any.
local function posting(n, name)
	--: is(n, Number); is(name, Optional(Number))
	return name and ('"%dn%d"'):format(n, name) or ('"%d"'):format(n)
end
--: is_function(posting, { Number, Optional(Number) }, { String })

-- A lead of all things that contain any of the units. some(count) -> the next numbers of units, at most this many; empty after the last.
function Values:words_lead(name, some)
	--: is(name, Optional(Number)); is(some, Function({ Number }, { List(Number) }))
	return one_by_one(function()
		local words, wanted, taken = some(WORDS), {}, {}
		--: is(wanted, List(String)); is(taken, Set(Number))
		if #words == 0 then return nil end
		for _, n in ipairs(words) do
			if not taken[n] then
				taken[n] = true
				wanted[#wanted + 1] = posting(n, name)
			end
		end
		return self:postings_lead(true, table.concat(wanted, " OR "))
	end)
end
--: is_function(Values.words_lead, { Values, Optional(Number), Function({ Number }, { List(Number) }) }, { Lead })

function Values:beginning(start)
	--: is(start, String)
	local after = ""
	return function(count)
		local some, own = {}, self:query("words_beginning")
		--: is(some, List(Number))
		through(own, { rows.bytes(start), rows.bytes(behind(start)), rows.bytes(after), count }, function()
			after = own:text(1) or after
			some[#some + 1] = own:number(2)
		end)
		return some
	end
end
--: is_function(Values.beginning, { Values, String }, { Function({ Number }, { List(Number) }) })

-- For text that is indexed as character pairs: things that contain all of its pairs.
function Values:pairs_lead(name, text)
	--: is(name, Optional(Number)); is(text, String)
	local wanted, is_missing, count = {}, false, 0
	--: is(wanted, List(String)); is(is_missing, Boolean)
	pairs_of(text, true, function(pair)
		local n = self:word(pair)
		count = count + 1
		if n then wanted[#wanted + 1] = posting(n, name) else is_missing = true end
	end)
	if count == 0 then return self:words_lead(name, self:beginning(PAIR .. text)) end
	if is_missing then return all_of({}) end
	return self:postings_lead(count == 1, table.concat(wanted, " AND "))
end
--: is_function(Values.pairs_lead, { Values, Optional(Number), String }, { Lead })

-- For one part of the search text. goes_left, goes_right: whether the word may continue on that side, which is the case at the start and the end of the search text.
function Values:piece_lead(name, kind, text, goes_left, goes_right)
	--: is(name, Optional(Number)); is(kind, String); is(text, String); is(goes_left, Boolean); is(goes_right, Boolean)
	if kind == "pairs" then return self:pairs_lead(name, text) end
	local function exact()
		local is_told = false
		return function()
			local n = not is_told and self:word(text) or nil
			is_told = true
			return { n }
		end
	end
	if kind == "mark" then return self:words_lead(name, exact()) end
	local some
	if goes_left then
		local ending, word = "", 0
		some = function(count)
			local all, own = {}, self:query(goes_right and "words_containing" or "words_ending")
			--: is(all, List(Number))
			through(own, goes_right and { rows.bytes(text), rows.bytes(behind(text)), rows.bytes(ending), word, count } or { rows.bytes(text), word, count }, function()
				ending, word = own:text(1) or "", own:number(2) or 0
				all[#all + 1] = word
			end)
			return all
		end
	elseif goes_right then some = self:beginning(text)
	else some = exact() end
	return all_of({ self:words_lead(name, some), self:pairs_lead(name, text) })
end
--: is_function(Values.piece_lead, { Values, Optional(Number), String, String, Boolean, Boolean }, { Lead })

-- The leads for a condition with folded texts. Each contains all things that match. Empty if the index can't be used for it.
function Values:leads(one)
	--: is(one, property.Condition)
	if one.is == "not" then return {} end
	if one.is == "any of" then
		local parts = {}
		--: is(parts, List(Lead))
		for _, inner in ipairs(one.conditions) do
			local own = self:leads(inner)
			local lead = own[1]
			if not lead then return {} end
			parts[#parts + 1] = #own == 1 and lead or unsure(lead)
		end
		return { all_of(parts) }
	end
	local name = nil
	--: is(name, Optional(Number))
	if one.name then
		name = self.name(one.name, false)
		if not name then return { all_of({}) } end
	end
	if one.is == "text has" then
		local text, found = one.text, {}
		--: is(found, List({ lead = Lead, size = Number }))
		pieces(text, function(kind, piece, from, to)
			local lead = self:piece_lead(name, kind, piece, from == 1, to == #text)
			-- The index doesn't tell whether the parts are adjacent, so matches are unsure if there are several.
			found[#found + 1] = { lead = #piece == #text and lead or unsure(lead), size = kind == "mark" and 0 or #piece }
		end)
		-- The longest first, because it's usually the rarest, and "any of" only uses the first.
		table.sort(found, function(a, b) return a.size > b.size end)
		local all = {}
		--: is(all, List(Lead))
		for i, own in ipairs(found) do all[i] = own.lead end
		return all
	end
	if one.is == "text is" then
		local value = rows.bytes(one.text:sub(1, VALUE))
		local after_name, after = -1, 0
		return { lead_of(#one.text < VALUE, function(count, put)
			local named, any = self:query("find_text"), self:query("find_any_text")
			if name then
				through(named, { value, name, after, count }, function()
					after = named:number(1) or after
					put(after)
				end)
			else
				through(any, { value, after_name, after, count }, function()
					after_name, after = any:number(1) or after_name, any:number(2) or after
					put(after)
				end)
			end
		end) }
	end
	if one.is == "has" then
		local after = 0
		return { lead_of(true, function(count, put)
			local own = self:query("find_has")
			through(own, { name or 0, after, count }, function()
				after = own:number(1) or after
				put(after)
			end)
		end) }
	end
	local kind, low, high = YES, 0, 0
	if one.is == "number from to" then kind, low, high = NUMBER, one.from or -math.huge, one.to or math.huge
	elseif one.is == "time from before" then kind, low, high = TIME, one.from_unix_seconds or -math.huge, one.before_unix_seconds or math.huge
	else
		low = one.is_so and 1 or 0
		high = low
	end
	local parts = {}
	--: is(parts, List(Lead))
	for _, own_name in ipairs(name and { name } or self.names()) do
		local amount, after = low, -1
		-- The query includes the end of the period, which the condition excludes, so matches are unsure.
		parts[#parts + 1] = lead_of(one.is ~= "time from before", function(count, put)
			local own = self:query("find_amounts")
			through(own, { own_name, kind, high, amount, after, count }, function()
				amount, after = own:number(1) or amount, own:number(2) or after
				put(after)
			end)
		end)
	end
	return { all_of(parts) }
end
--: is_function(Values.leads, { Values, property.Condition }, { List(Lead) })

function Values:search(conditions, unread_of, within)
	--: is(conditions, List(property.Condition)); is(unread_of, Function({ Number }, { List(property.UnreadText) })); is(within, Optional(Within))
	local leads, wanted = {}, property.folded_conditions(conditions)
	--: is(leads, List(Lead))
	for _, one in ipairs(wanted) do for _, lead in ipairs(self:leads(one)) do leads[#leads + 1] = lead end end
	if within then leads[#leads + 1] = within.lead end
	local function everything()
		local after = 0
		return lead_of(true, function(count, put)
			local own = self:query("find_all")
			through(own, { after, count }, function()
				after = own:number(1) or after
				put(after)
			end)
		end)
	end
	--: is_function(everything, {}, { Lead })
	if #leads == 0 then leads[1] = everything() end
	-- Reads all leads in turn until one of them ends: that is the shortest, and it contains all matches. If there's only one, its results are checked as they arrive.
	local given, turn, size, leader = {}, 0, FIRST, #leads == 1 and leads[1] or nil
	--: is(given, List(List(Number))); is(leader, Optional(Lead))
	for i = 1, #leads do given[i] = {} end
	local waiting, at, is_end, taken, count_led, is_all = {}, 0, false, {}, 0, false
	--: is(waiting, List(Number)); is(is_end, Boolean); is(taken, Set(Number)); is(is_all, Boolean)
	return { go_on = function(count, ms)
		local found, until_ms = {}, self.now_ms() + ms
		--: is(found, List(Number))
		repeat
			at = at + 1
			local n = waiting[at]
			if n then
				if not taken[n] then
					taken[n] = true
					if within and not within.has(n) then continue end
					-- Conditions that depend on an unread text don't match, not even "not". The caller reports how many texts are unread.
					local known = self:record(n)
					if known and property.fits_folded(known, wanted, unread_of(n)) then found[#found + 1] = n end
				end
			elseif is_end then return found, true
			else
				waiting, at = {}, 0
				if leader then
					waiting, is_end = leader.next(FIRST)
					count_led = count_led + #waiting
					-- The lists for a single letter can be longer in total than the list of all things. `taken` prevents duplicates after switching.
					if not is_all and count_led > MANY and not is_end then
						local all = self:query("count_all")
						if all:one({}) and count_led > (all:number(1) or 0) then leader, is_all = everything(), true end
						count_led = 0
					end
				else
					turn = turn + 1
					if turn > #leads then turn, size = 1, size * 2 end
					local lead, own = leads[turn], given[turn]
					if lead and own then
						local some, was_last = lead.next(size)
						for _, one in ipairs(some) do own[#own + 1] = one end
						if was_last then waiting, is_end, given = own, true, {} end
					end
				end
			end
		until #found >= count or self.now_ms() > until_ms
		return found, false
	end }
end
--: is_function(Values.search, { Values, List(property.Condition), Function({ Number }, { List(property.UnreadText) }), Optional(Within) }, { Search })

function Values:count(name)
	--: is(name, Number)
	local own = self:query("count_so")
	return own:one({ name }) and own:number(1) or 0
end
--: is_function(Values.count, { Values, Number }, { Number })


return M
