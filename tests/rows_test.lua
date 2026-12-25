-- Files with tables (things.rows), and librows.so, which is tools/rows.c and SQLite.
local support = ...
local rows = require("things.rows")

local eq, memory = support.eq, support.memory
local library = support.rows

local T = {}

-- f gets the path of a file that isn't there yet, in a directory of its own.
local function with_file(f)
	local directory = support.directory()
	local ok, why = pcall(f, directory.path .. "/kept", directory)
	directory.remove()
	if not ok then error(why, 0) end
end

local function open(path) return assert(rows.open(library, memory, path)) end

local function fails(what, f, ...)
	local ok, why = pcall(f, ...)
	if ok or not tostring(why):find(what, 1, true) then error("expected an error with “" .. what .. "”, got " .. tostring(why), 2) end
end

function T.values_come_back_as_they_were()
	with_file(function(path)
		local db = open(path)
		db:run("create table kept (n integer primary key, value)")
		local put, get = db:query("insert into kept values (?, ?)"), db:query("select value, typeof(value) from kept where n = ?")
		local long = ("long \0 "):rep(50000)
		local values = { 0, -1, 2 ^ 53 - 1, -(2 ^ 53 - 1), 2 ^ 53, 0.1, -1e300, math.huge, "", "Ünï 時間", long }
		for n, value in ipairs(values) do put:run({ n, value }) end
		for n, value in ipairs(values) do
			eq(get:one({ n }), true)
			if type(value) == "number" then eq(get:number(1), value) eq(get:text(1), nil) else eq(get:text(1), value) eq(get:number(1), nil) end
			eq(get:text(2), type(value) == "string" and "text" or value % 1 == 0 and math.abs(value) < 2 ^ 53 and "integer" or "real")
		end
		put:run({ 100, rows.bytes("\0\255") }) put:run({ 101, rows.NOTHING }) put:run({ 102 })
		eq(get:one({ 100 }), true) eq(get:text(1), "\0\255") eq(get:text(2), "blob")
		for n = 101, 102 do eq(get:one({ n }), true) eq(get:text(1), nil) eq(get:number(1), nil) eq(get:text(2), "null") end
		eq(get:one({ 103 }), false) eq(get:text(1), nil)
		db:close()
	end)
end

-- Rows are handed over as many at once as there is room for, and one that is larger than it makes the room larger.
function T.all_rows_come_in_order()
	with_file(function(path)
		local db = open(path)
		db:run("create table kept (n integer primary key, value)")
		local put = db:query("insert into kept values (?, ?)")
		db:change(function() for n = 1, 3000 do put:run({ n, ("x"):rep(n % 700 == 0 and 40000 or n % 50) }) end end)
		local all, n = db:query("select n, value from kept order by n"), 0
		all:each({}, function()
			n = n + 1
			eq(all:number(1), n) eq(#(all:text(2) or ""), n % 700 == 0 and 40000 or n % 50)
		end)
		eq(n, 3000)
		db:close()
	end)
end

function T.a_change_is_there_as_a_whole_or_not_at_all()
	with_file(function(path)
		local db = open(path)
		db:run("create table kept (n integer primary key)")
		local put, count = db:query("insert into kept values (?)"), db:query("select count(*) from kept")
		local function counted() count:one({}) return count:number(1) end
		fails("no more", db.change, db, function() put:run({ 1 }) error("no more", 0) end)
		eq(counted(), 0)
		-- An error in SQL that f doesn't see is one for all of it, too.
		fails("UNIQUE constraint failed", db.change, db, function() put:run({ 1 }) put:run({ 1 }) end)
		eq(counted(), 0)
		fails("a change inside of a change", db.change, db, function() db:change(function() end) end)
		db:change(function() put:run({ 1 }) put:run({ 2 }) end)
		eq(counted(), 2)
		db:close()
		db = open(path)
		count = db:query("select count(*) from kept")
		eq(counted(), 2)
		db:close()
	end)
end

function T.two_can_have_the_same_file_open()
	with_file(function(path)
		local one, other = open(path), open(path)
		one:run("create table kept (n integer primary key)")
		local put, count = one:query("insert into kept values (?)"), other:query("select count(*) from kept")
		local function counted() count:one({}) return count:number(1) end
		one:change(function()
			put:run({ 1 })
			eq(counted(), 0, "not before it's done")
			other:wait(1)
			eq(other:change(function() error("it must not run", 0) end), false)
		end)
		eq(counted(), 1)
		other:change(function() end)
		one:close() other:close()
	end)
end

-- Whatever the characters, each pair of neighbors is found, and nothing across the end of a line.
function T.words_are_found_by_pairs_of_characters()
	with_file(function(path)
		local db = open(path)
		db:query("select 1")
		db:run("create virtual table words using fts5(text, content='', contentless_delete=1, tokenize='pairs', prefix='1')")
		local texts = { "the garden\nof words\n", "剣の道\n", "x\n", "😀剣\n", "\255\254\n", "", "\n", "no end" }
		db:change(function() for i, text in ipairs(texts) do db:query("insert into words (rowid, text) values (?, ?)"):run({ i, text }) end end)
		local query = db:query("select rowid from words where words match ? order by rowid")
		local function found(words)
			local list = {}
			query:each({ words }, function() list[#list + 1] = query:number(1) return false end)
			return table.concat(list, " ")
		end
		for words, ids in pairs({ ['"arden"'] = "1", ['"en of"'] = "", ['"words"'] = "1", ['"剣の"'] = "2", ['"剣"*'] = "2 4", ['"道"*'] = "2", ['"x"*'] = "3", ['"😀剣"'] = "4", ['"d"*'] = "1",
			['"zz"'] = "", ['"no end"'] = "8", ['"s"*'] = "1", ['""'] = "" }) do eq(found(words), ids, words) end
		db:close()
	end)
end

-- As a view that shows the first of many would.
-- As a view that shows the first of many would. A reading that is left there would keep this one from writing, and the log from
-- being emptied.
function T.a_reading_ends_wherever_it_stops()
	with_file(function(path)
		local one, other = open(path), open(path)
		one:run("create table kept (n integer primary key, value)")
		local put, all = one:query("insert into kept values (?, ?)"), one:query("select n, value from kept order by n")
		one:change(function() for n = 1, 3000 do put:run({ n, ("x"):rep(500) }) end end)
		local function log_is_empty()
			local emptied = other:query("pragma wal_checkpoint(truncate)")
			emptied:one({})
			return emptied:number(1) == 0
		end
		local seen = 0
		all:each({}, function()
			seen = seen + 1
			return seen == 50
		end)
		eq(seen, 50)
		other:change(function() other:run("delete from kept where n = 3000") end)
		one:change(function() put:run({ 4000, "" }) end)
		eq(log_is_empty(), true)
		fails("enough", all.each, all, {}, function() error("enough", 0) end)
		other:change(function() other:run("delete from kept where n = 2999") end)
		one:change(function() put:run({ 4001, "" }) end)
		eq(all:one({}), true)
		eq(log_is_empty(), true)
		fails("a change while rows are read", all.each, all, {}, function() one:change(function() end) end)
		fails("this query is being read", all.each, all, {}, function() all:one({}) end)
		one:close() other:close()
	end)
end

function T.a_full_disk_leaves_what_was_there()
	with_file(function(path)
		local db = open(path)
		db:run("create table kept (value)")
		local put, count = db:query("insert into kept values (?)"), db:query("select count(*) from kept")
		put:run({ "first" })
		db:run("pragma max_page_count = 20")
		fails("database or disk is full", db.change, db, function() for _ = 1, 100 do put:run({ ("x"):rep(4000) }) end end)
		count:one({}) eq(count:number(1), 1)
		db:change(function() put:run({ "second" }) end)
		db:close()
	end)
end

function T.what_is_wrong_is_said()
	with_file(function(path, directory)
		eq(select(2, rows.open(library, memory, directory.path .. "/none/kept")), "cannot open " .. directory.path .. "/none/kept")
		directory.write("other", ("This is no database. "):rep(100))
		eq(select(2, rows.open(library, memory, directory.path .. "/other")), "cannot open " .. directory.path .. "/other: file is not a database")
		local db = open(path)
		fails('near "selec": syntax error: selec', db.run, db, "selec")
		fails("no such table: none", db.query, db, "select * from none")
		fails("no statement", db.query, db, " -- nothing")
		db:run("create table kept (n)")
		for _, more in ipairs({ "insert into kept values (2)", "selec", "-- so\n ; ; select 1" }) do
			fails("more than one statement", db.query, db, "insert into kept values (1); " .. more)
		end
		db:query("select 1; -- and nothing else\n ; ")
		-- Two halves of what SQLite allows for one value.
		local large = db:query("select zeroblob(600000000), zeroblob(600000000)")
		fails("a row of more than 2^30 bytes", large.one, large, {})
		local query = db:query("select ?")
		fails("column index out of range", query.run, query, { 1, 2 })
		db:close()
		fails("closed", query.run, query, { 1 })
		fails("closed", db.run, db, "select 1")
		for _, one in ipairs(support.files.list(directory.path)) do eq(one.name:find("-wal", 1, true), nil, "closed as a whole") end
	end)
end

-- What lua/bind lets through is still only bytes, which can say anything.
function T.bytes_that_mean_nothing_are_refused()
	with_file(function(path)
		local db = assert(library.rows_open(path))
		local query = assert(library.rows_prepare(db, "select ?, ?, ?"))
		eq(library.rows_columns(query), 3) eq(library.rows_version(), "rows-3")
		local function asked(bytes) return (library.rows_ask(query, memory.view(bytes))) end
		eq(asked("\0\0\0"), 1)
		for _, bytes in ipairs({ "\1", "\2\0\0", "\3\0\0", "\3\5\0\0\0abc", "\4\255\255\255\255", "\5", "\255\0" }) do eq(asked(bytes), nil) end
		local seed = 1
		-- The same each time.
		local function random(from, to)
			seed = seed * 16807 % 2147483647
			return from + seed % (to - from + 1)
		end
		for _ = 1, 20000 do
			local bytes = {}
			for i = 1, random(0, 40) do bytes[i] = string.char(random(0, 1) == 0 and random(0, 5) or random(0, 255)) end
			local given = table.concat(bytes)
			local waiting = asked(given)
			local room = memory.Bytes(random(1, 60))
			while waiting do
				local size, reason = library.rows_next(query, room)
				if size == 0 then break end
				if not size then
					assert(reason < library.ROWS_LARGER)
					room = memory.Bytes(library.ROWS_LARGER - reason)
				end
			end
		end
		library.rows_end(query) library.rows_close(db)
	end)
end

-- Our own files change, so what claims quote from them can go wrong as well.
function T.claims_quote_what_is_there()
	local text = support.read(support.root .. "/data/c/claims/rows/looked-up.claims")
	local files, compared = {}, 0
	for path, line, quote in text:gmatch('%("rows %d+", "([^"]+):(%d+)"%)\n%-%- +([^\n]+)') do
		if not files[path] then
			files[path] = {}
			for each in support.read(support.root .. "/" .. path):gmatch("([^\n]*)\n") do table.insert(files[path], each) end
		end
		local there = files[path][tonumber(line)] or ""
		if not there:find(quote, 1, true) then error(path .. ":" .. line .. " says “" .. there .. "”, not “" .. quote .. "”", 0) end
		compared = compared + 1
	end
	eq(compared, select(2, text:gsub('%("rows %d+"', "")))
end

return T
