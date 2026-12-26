-- What is known about the things of one source, filed so that those that fit are found without going through the others. docs/finding.md has how, and how it grows. It's the inside of the process that
-- files (finding.filing): for whoever looks for something, there is finding.indexed.
--
--   filed.open({ library, memory, path, now_ms }) -> a File, or nil and why. library: c.rows. Whoever has the file can read what is in it, so only its user may
--     file:begin_pass() -> what the source said last (token), and whether it was ever gone through as a whole. From here on it's noted what is still there
--     file:stamps(keys) -> for each its stamp, "" if there is none
--     file:put(list): each a Thing. properties: nil: it's there, but nothing that anybody could find here. unread: the names of its texts that aren't read yet
--     file:keep(keys), file:keep_below(starts): they are still there; keep_below: all whose key begins so
--     file:take_out(keys, is_tree): is_tree: and what is in them: whose key goes on with "/"
--     file:end_pass(token, is_all, looked_at): looked_at: when it began (unix seconds). is_all: what was neither put nor kept is taken out
--     file:unread() -> for each name how many texts aren't read yet, and how many couldn't be. file:list_unread(count) -> keys of things with unread texts
--     file:give_up(key): its unread texts can't be read
--     file:search(conditions) -> a Search: go_on(count, ms) -> { { key, stamp } }, and whether that was all. In no order that means something
--     file:tidy(): what was deleted goes from the log, too. file:close()
--
-- A text is cut into units: words, which end where a space or a mark is; marks, each for itself; and pairs of characters where words aren't told apart by spaces, or where one is too long to have been
-- written by somebody. Where a unit is, the postings say: an index of SQLite (fts5) of texts such as "12n3": unit 12 in the property with the name 3.
local c_rows = require("c.rows")
local memories = require("bind.memory")
local property = require("finding.property")
local rows = require("things.rows")
local telling = require("finding.telling")
local fold = require("unicode.folding")

local M = {}

--: Thing = { key = String, stamp = String, properties = Optional(List(property.Property)), unread = List(String) }
--: Unread = { name = String, count = Number, count_failed = Number }
--: Found = { key = String, stamp = String }
--: Search = { go_on = Function({ Number, Number }, { List(Found), Boolean }) }
--: Options = { library = c_rows.Library, memory = memories.Memory, path = String, now_ms = Function({}, { Number }) }
-- next(count) -> numbers of things, at most so many, and whether that was all
--: Lead = { next = Function({ Number }, { List(Number), Boolean }) }
-- One row of `has`, `texts` or `amounts`, without the thing
--: Row = { table = String, name = Number, value = String, kind = Number, amount = Number }
--: Units = { list = List(String), names = Map(String, List(Number)) }

-- A file of another version is made anew: whatever is in it can be read from its source again.
local VERSION = 1
-- Longer words (bytes) are filed as pairs.
local MOST = 24
-- So much of a text is its value for "text is" (bytes). The rest is looked at in the record.
local VALUE = 60
-- So many words are asked for at once, and so many things at first.
local WORDS, FIRST = 48, 64
-- After so many things of a list it's worth counting whether there are fewer in all.
local MANY = 2000
local PAIR = "\1"
local NUMBER, TIME, YES = 1, 2, 3

local TABLES = [[
create table about (name text primary key, value blob) without rowid;
create table things (n integer primary key, key blob not null unique, stamp blob not null);
create table records (n integer primary key, record blob not null);
create table names (n integer primary key, name blob not null unique);
create table has (name, thing, primary key (name, thing)) without rowid;
create table texts (value blob, name, thing, primary key (value, name, thing)) without rowid;
create table amounts (name, kind, amount, thing, primary key (name, kind, amount, thing)) without rowid;
create table words (n integer primary key, word blob not null unique, count integer not null);
create table endings (ending blob, word, primary key (ending, word)) without rowid;
create table unread (name, thing, failed, primary key (name, thing)) without rowid;
create index left on unread (failed, thing);
create virtual table postings using fts5(text, content='', columnsize=0, detail=none, tokenize='ascii');
insert into postings (postings, rank) values ('secure-delete', 1);
]]
-- What is only for this pass isn't written to the disk.
local OPENING = [[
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
	remove = "delete from things where n = ?",
	record = "select record from records where n = ?",
	put_record = "insert or replace into records values (?, ?)",
	remove_record = "delete from records where n = ?",
	name = "select n from names where name = ?",
	add_name = "insert into names (name) values (?) returning n",
	name_of = "select name from names where n = ?",
	names = "select n from names",
	tidy = "pragma wal_checkpoint(truncate)",
	put_has = "insert or ignore into has values (?, ?)",
	remove_has = "delete from has where name = ? and thing = ?",
	put_texts = "insert or ignore into texts values (?, ?, ?)",
	remove_texts = "delete from texts where value = ? and name = ? and thing = ?",
	put_amounts = "insert or ignore into amounts values (?, ?, ?, ?)",
	remove_amounts = "delete from amounts where name = ? and kind = ? and amount = ? and thing = ?",
	word = "select n from words where word = ?",
	add_word = "insert into words (word, count) values (?, 0) returning n",
	count_word = "update words set count = count + ? where n = ? returning count",
	remove_word = "delete from words where n = ?",
	put_ending = "insert or ignore into endings values (?, ?)",
	remove_ending = "delete from endings where ending = ? and word = ?",
	put_postings = "insert into postings (rowid, text) values (?, ?)",
	remove_postings = "insert into postings (postings, rowid, text) values ('delete', ?, ?)",
	put_unread = "insert or replace into unread values (?, ?, 0)",
	remove_unread = "delete from unread where thing = ? and name = ?",
	unread_of = "select name from unread where thing = ?",
	fail_unread = "update unread set failed = 1 where thing = ? and name = ?",
	count_unread = "select n.name, sum(u.failed = 0), sum(u.failed = 1) from unread u join names n on n.n = u.name group by u.name",
	list_unread = "select t.key from unread u join things t on t.n = u.thing where u.failed = 0 order by u.thing limit ?",
	there = "insert or ignore into temp.there values (?)",
	clear_there = "delete from temp.there",
	not_there = "select n, key from things where n > ? and n not in (select thing from temp.there) order by n limit 200",
	find_all = "select n from records where n > ? order by n limit ?",
	count_all = "select count(*) from things",
	find_has = "select thing from has where name = ? and thing > ? order by thing limit ?",
	find_text = "select thing from texts where value = ? and name = ? and thing > ? order by thing limit ?",
	find_any_text = "select name, thing from texts where value = ? and (name, thing) > (?, ?) order by name, thing limit ?",
	find_amounts = "select amount, thing from amounts where name = ? and kind = ? and amount <= ? and (amount, thing) > (?, ?) order by amount, thing limit ?",
	find_postings = "select rowid from postings where postings match ? and rowid > ? order by rowid limit ?",
	words_containing = "select ending, word from endings where ending >= ? and ending < ? and (ending, word) > (?, ?) order by ending, word limit ?",
	words_ending = "select ending, word from endings where ending = ? and word > ? order by word limit ?",
	words_beginning = "select word, n from words where word >= ? and word < ? and word > ? order by word limit ?",
}
--: is(SQL, Map(String, String))

-- The first text behind all that begin so.
local function behind(start)
	--: is(start, String)
	return start:sub(1, -2) .. string.char(math.min(255, (start:byte(-1) or 0) + 1))
end
--: is_function(behind, { String }, { String })

-- Whether words of the script of this character aren't told apart by spaces: Thai, Lao, Burmese, Khmer, Chinese and Japanese.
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

-- f() for each row.
local function through(query, values, f)
	--: is(query, rows.Query); is(values, List(rows.Value)); is(f, Function({}, {}))
	query:each(values, function()
		f()
		return nil
	end)
end
--: is_function(through, { rows.Query, List(rows.Value), Function({}, {}) }, {})

-- cut(kind, text, from, to) for each piece of a folded text: "word", "mark", or "pairs": characters that are filed as pairs.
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

-- The last character stands alone as well, so that all that begin with a character are all that have it. is_open: more may follow, so nothing is said about the last one.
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

-- Of a word of which only a part of a character would be left, that part is no ending.
local function endings_of(word, f)
	--: is(word, String); is(f, Function({ String }, {}))
	if word:sub(1, 1) == PAIR then return end
	for i = 1, #word do
		local first = word:byte(i) or 0
		if first < 128 or first >= 192 then f(word:sub(i)) end
	end
end
--: is_function(endings_of, { String, Function({ String }, {}) }, {})

local File = {}
File.__index = File

function M.open(options)
	--: is(options, Options)
	local database, why = rows.open(options.library, options.memory, options.path)
	if not database then return nil, why end
	local queries = {}
	--: is(queries, Map(String, rows.Query))
	local self = setmetatable({ database = database, queries = queries, now_ms = options.now_ms }, File)
	local ok, trouble = attempt(function()
		local has = database:query("select count(*) from sqlite_master where name = 'about'")
		has:one({})
		local is_there = has:number(1) == 1
		if is_there and self:said("version") ~= tostring(VERSION) then
			-- The index of words takes its own tables with it.
			local own, names = database:query("select name from sqlite_master where type = 'table' and name not like 'sqlite_%' and name not like 'postings_%'"), {}
			--: is(names, List(String))
			through(own, {}, function() names[#names + 1] = own:text(1) end)
			for _, name in ipairs(names) do database:run('drop table "' .. name .. '"') end
			database:run("vacuum")
			is_there = false
		end
		if not is_there then
			if not database:change(function() if has:one({}) and has:number(1) == 0 then database:run(TABLES .. "insert into about values ('version', " .. VERSION .. ")") end end) then error("somebody else is making it", 0) end
		end
		database:run(OPENING)
		-- While somebody else writes there, nothing else is to be done here.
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
	if not self.database:change(f) then error("somebody else is writing there", 0) end
end
--: is_function(File.change, { File, Function({}, {}) }, {})

-- Its number, or nil if there is none and it isn't to be made.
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

function File:record(n)
	--: is(n, Number)
	local own = self:query("record")
	if not own:one({ n }) then return nil end
	return telling.taker(telling.unpacked(own:text(1) or ""), 1).properties()
end
--: is_function(File.record, { File, Number }, { Optional(List(property.Property)) })

-- The rows for these properties, each once, and their units.
function File:rows_of(properties)
	--: is(properties, List(property.Property))
	local all, units, taken = {}, { list = {}, names = {} }, {}
	--: is(all, Map(String, Row)); is(units, Units); is(taken, Set(String))
	local function put(kind_of_table, name, value, kind, amount)
		--: is(kind_of_table, String); is(name, Number); is(value, String); is(kind, Number); is(amount, Number)
		all[("%s %d %d %.17g "):format(kind_of_table, name, kind, amount) .. value] = { table = kind_of_table, name = name, value = value, kind = kind, amount = amount }
	end
	for _, one in ipairs(properties) do
		local name = self:name(one.name, true) or 0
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
--: is_function(File.rows_of, { File, List(property.Property) }, { Map(String, Row), Units })

function File:word(word)
	--: is(word, String)
	local known = self:query("word")
	return known:one({ rows.bytes(word) }) and known:number(1) or nil
end
--: is_function(File.word, { File, String }, { Optional(Number) })

-- What the postings have of a thing. numbers: gets the number of each unit.
function File:postings(units, numbers)
	--: is(units, Units); is(numbers, Map(String, Number))
	local out = {}
	--: is(out, List(String))
	for _, unit in ipairs(units.list) do
		local n = numbers[unit] or self:word(unit)
		if n then
			numbers[unit] = n
			for _, name in ipairs(units.names[unit] or {}) do out[#out + 1] = ("%dn%d"):format(n, name) end
		end
	end
	return table.concat(out, " ")
end
--: is_function(File.postings, { File, Units, Map(String, Number) }, { String })

function File:replace(n, before, after)
	--: is(n, Number); is(before, List(property.Property)); is(after, List(property.Property))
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
		count:one({ 1, own })
	end
	for _, unit in ipairs(old_units.list) do
		local own = numbers[unit]
		if new_units.names[unit] or not own then continue end
		count:one({ -1, own })
		if (count:number(1) or 0) <= 0 then
			self:query("remove_word"):run({ own })
			endings_of(unit, function(ending) self:query("remove_ending"):run({ rows.bytes(ending), own }) end)
		end
	end
	if #new_units.list > 0 then self:query("put_postings"):run({ n, self:postings(new_units, numbers) }) end
end
--: is_function(File.replace, { File, Number, List(property.Property), List(property.Property) }, {})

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

local NONE = {} --: is(NONE, List(property.Property))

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
			local new = {}
			--: is(new, List(property.Property))
			for i, own in ipairs(one.properties or {}) do
				if own.is == "text" then new[i] = { is = "text", name = own.name, text = fold(own.text) } else new[i] = own end
			end
			self:replace(number, self:record(number) or NONE, new)
			if one.properties then
				local out = {}
				--: is(out, List(String))
				telling.put_properties(out, new)
				self:query("put_record"):run({ number, rows.bytes(telling.packed(out)) })
			else self:query("remove_record"):run({ number }) end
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

-- f(some of the numbers) for all whose key begins so.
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
			self:replace(n, self:record(n) or NONE, NONE)
			self:set_unread(n, {})
			self:query("remove_record"):run({ n })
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

-- A lead of a query whose rows are the things, or something before the thing that the next question goes on from.
local function lead_of(ask)
	--: is(ask, Function({ Number, Function({ Number }, {}) }, {}))
	return { next = function(count)
		local some = {}
		--: is(some, List(Number))
		ask(count, function(n) some[#some + 1] = n end)
		return some, #some < count
	end }
end
--: is_function(lead_of, { Function({ Number, Function({ Number }, {}) }, {}) }, { Lead })

-- One after the other. another() -> the next lead, or nil after the last.
local function one_by_one(another)
	--: is(another, Function({}, { Optional(Lead) }))
	local current = another()
	--: is(current, Optional(Lead))
	return { next = function(count)
		if not current then return {}, true end
		local some, is_end = current.next(count)
		if is_end then current = another() end
		return some, current == nil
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

function File:postings_lead(wanted)
	--: is(wanted, String)
	local after, own = 0, self:query("find_postings")
	return lead_of(function(count, put)
		through(own, { wanted, after, count }, function()
			after = own:number(1) or after
			put(after)
		end)
	end)
end
--: is_function(File.postings_lead, { File, String }, { Lead })

-- For a unit in the property with this name, or in any.
local function posting(n, name)
	--: is(n, Number); is(name, Optional(Number))
	return name and ('"%dn%d"'):format(n, name) or ('"%dn" *'):format(n)
end
--: is_function(posting, { Number, Optional(Number) }, { String })

-- some(count) -> numbers of units, at most so many, none after the last: a lead of all things that have any of them.
function File:words_lead(name, some)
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
		return self:postings_lead(table.concat(wanted, " OR "))
	end)
end
--: is_function(File.words_lead, { File, Optional(Number), Function({ Number }, { List(Number) }) }, { Lead })

function File:beginning(start)
	--: is(start, String)
	local after, own = "", self:query("words_beginning")
	return function(count)
		local some = {}
		--: is(some, List(Number))
		through(own, { rows.bytes(start), rows.bytes(behind(start)), rows.bytes(after), count }, function()
			after = own:text(1) or after
			some[#some + 1] = own:number(2)
		end)
		return some
	end
end
--: is_function(File.beginning, { File, String }, { Function({ Number }, { List(Number) }) })

-- For what is filed as pairs of characters: things that have all of them.
function File:pairs_lead(name, text)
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
	return self:postings_lead(table.concat(wanted, " AND "))
end
--: is_function(File.pairs_lead, { File, Optional(Number), String }, { Lead })

-- A piece of what is looked for. goes_left, goes_right: whether the word can go on there, as nothing is said about what is before or behind it.
function File:piece_lead(name, kind, text, goes_left, goes_right)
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
		local ending, word, own = "", 0, self:query(goes_right and "words_containing" or "words_ending")
		some = function(count)
			local all = {}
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
--: is_function(File.piece_lead, { File, Optional(Number), String, String, Boolean, Boolean }, { Lead })

function File:all_names()
	local all, own = {}, self:query("names")
	--: is(all, List(Number))
	through(own, {}, function() all[#all + 1] = own:number(1) end)
	return all
end
--: is_function(File.all_names, { File }, { List(Number) })

-- The leads of a condition: each is a list of things that has all that fit. None if it can't lead.
function File:leads(one)
	--: is(one, property.Condition)
	if one.is == "not" then return {} end
	if one.is == "any of" then
		local parts = {}
		--: is(parts, List(Lead))
		for _, inner in ipairs(one.conditions) do
			local lead = self:leads(inner)[1]
			if not lead then return {} end
			parts[#parts + 1] = lead
		end
		return { all_of(parts) }
	end
	local name = nil
	--: is(name, Optional(Number))
	if one.name then
		name = self:name(one.name, false)
		if not name then return { all_of({}) } end
	end
	if one.is == "text has" then
		local text, found = fold(one.text), {}
		--: is(found, List({ lead = Lead, size = Number }))
		pieces(text, function(kind, piece, from, to) found[#found + 1] = { lead = self:piece_lead(name, kind, piece, from == 1, to == #text), size = kind == "mark" and 0 or #piece } end)
		-- The longest first: within "any of" only that one is taken, and it's the rarest most of the time.
		table.sort(found, function(a, b) return a.size > b.size end)
		local all = {}
		--: is(all, List(Lead))
		for i, own in ipairs(found) do all[i] = own.lead end
		return all
	end
	if one.is == "text is" then
		local value = rows.bytes(fold(one.text):sub(1, VALUE))
		local after_name, after, named, any = -1, 0, self:query("find_text"), self:query("find_any_text")
		return { lead_of(function(count, put)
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
		local after, own = 0, self:query("find_has")
		return { lead_of(function(count, put)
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
	for _, own_name in ipairs(name and { name } or self:all_names()) do
		local amount, after, own = low, -1, self:query("find_amounts")
		parts[#parts + 1] = lead_of(function(count, put)
			through(own, { own_name, kind, high, amount, after, count }, function()
				amount, after = own:number(1) or amount, own:number(2) or after
				put(after)
			end)
		end)
	end
	return { all_of(parts) }
end
--: is_function(File.leads, { File, property.Condition }, { List(Lead) })

function File:search(conditions)
	--: is(conditions, List(property.Condition))
	local leads = {}
	--: is(leads, List(Lead))
	for _, one in ipairs(conditions) do for _, lead in ipairs(self:leads(one)) do leads[#leads + 1] = lead end end
	local function everything()
		local after, own = 0, self:query("find_all")
		return lead_of(function(count, put)
			through(own, { after, count }, function()
				after = own:number(1) or after
				put(after)
			end)
		end)
	end
	--: is_function(everything, {}, { Lead })
	if #leads == 0 then leads[1] = everything() end
	-- What each has given, until one of them ends: that one is the shortest, and all that fits is in it. A single one is gone through as it comes.
	local given, turn, size, leader = {}, 0, FIRST, #leads == 1 and leads[1] or nil
	--: is(given, List(List(Number))); is(leader, Optional(Lead))
	for i = 1, #leads do given[i] = {} end
	local waiting, at, is_end, taken, count_led, is_all = {}, 0, false, {}, 0, false
	--: is(waiting, List(Number)); is(is_end, Boolean); is(taken, Set(Number)); is(is_all, Boolean)
	local about = self:query("key")
	return { go_on = function(count, ms)
		local found, until_ms = {}, self.now_ms() + ms
		--: is(found, List(Found))
		repeat
			at = at + 1
			local n = waiting[at]
			if n then
				if not taken[n] then
					taken[n] = true
					-- A text that isn't read yet isn't known, also to "not": whoever asks says how many these are.
					local unread, names = {}, self:unread_of(n)
					--: is(unread, List(property.UnreadText))
					for _, name in ipairs(names) do unread[#unread + 1] = self:unread_text(name) end
					local known = self:record(n)
					if known and property.fits(known, conditions, unread) and about:one({ n }) then found[#found + 1] = { key = about:text(1) or "", stamp = about:text(2) or "" } end
				end
			elseif is_end then return found, true
			else
				waiting, at = {}, 0
				if leader then
					waiting, is_end = leader.next(FIRST)
					count_led = count_led + #waiting
					-- One letter is in so many words that their lists together are longer than that of all things. None is told twice.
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
--: is_function(File.search, { File, List(property.Condition) }, { Search })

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
