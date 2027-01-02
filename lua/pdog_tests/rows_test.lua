-- Files with tables (object_store.sqlite_database), in SQLite.
local support = ...
local rows = require("object_store.sqlite_database")

local eq = support.eq
local library = support.sqlite

local T = {}

-- f gets the path of a file that isn't there yet, in a directory of its own.
local function with_file(f)
	local directory = support.directory()
	local ok, why = pcall(f, directory.path .. "/kept", directory)
	directory.remove()
	if not ok then error(why, 0) end
end

local function open(path) return assert(rows.open_database(library, path)) end

local function fails(what, f, ...)
	local ok, why = pcall(f, ...)
	if ok or not tostring(why):find(what, 1, true) then error("expected an error with “" .. what .. "”, got " .. tostring(why), 2) end
end

function T.values_come_back_as_they_were()
	with_file(function(path)
		local db = open(path)
		db:execute("create table kept (n integer primary key, value)")
		local put, get = db:prepare("insert into kept values (?, ?)"), db:prepare("select value, typeof(value) from kept where n = ?")
		local long = ("long \0 "):rep(50000)
		local values = { 0, -1, 2 ^ 53 - 1, -(2 ^ 53 - 1), 2 ^ 53, 0.1, -1e300, math.huge, "", "Ünï 時間", long }
		for n, value in ipairs(values) do put:execute({ n, value }) end
		for n, value in ipairs(values) do
			eq(get:read_first_row({ n }), true)
			if type(value) == "number" then eq(get:get_number(1), value) eq(get:get_text_or_blob(1), nil) else eq(get:get_text_or_blob(1), value) eq(get:get_number(1), nil) end
			eq(get:get_text_or_blob(2), type(value) == "string" and "text" or value % 1 == 0 and math.abs(value) < 2 ^ 53 and "integer" or "real")
		end
		put:execute({ 100, rows.blob_from_bytes("\0\255") }) put:execute({ 101, rows.NULL }) put:execute({ 102 })
		eq(get:read_first_row({ 100 }), true) eq(get:get_text_or_blob(1), "\0\255") eq(get:get_text_or_blob(2), "blob")
		for n = 101, 102 do eq(get:read_first_row({ n }), true) eq(get:get_text_or_blob(1), nil) eq(get:get_number(1), nil) eq(get:get_text_or_blob(2), "null") end
		eq(get:read_first_row({ 103 }), false) eq(get:get_text_or_blob(1), nil)
		db:close()
	end)
end

-- Rows are handed over as many at once as there is room for, and one that is larger than it makes the room larger.
function T.all_rows_come_in_order()
	with_file(function(path)
		local db = open(path)
		db:execute("create table kept (n integer primary key, value)")
		local put = db:prepare("insert into kept values (?, ?)")
		db:run_transaction(function() for n = 1, 3000 do put:execute({ n, ("x"):rep(n % 700 == 0 and 40000 or n % 50) }) end end)
		local all, n = db:prepare("select n, value from kept order by n"), 0
		all:for_each_row({}, function()
			n = n + 1
			eq(all:get_number(1), n) eq(#(all:get_text_or_blob(2) or ""), n % 700 == 0 and 40000 or n % 50)
		end)
		eq(n, 3000)
		db:close()
	end)
end

function T.a_change_is_there_as_a_whole_or_not_at_all()
	with_file(function(path)
		local db = open(path)
		db:execute("create table kept (n integer primary key)")
		local put, count = db:prepare("insert into kept values (?)"), db:prepare("select count(*) from kept")
		local function counted() count:read_first_row({}) return count:get_number(1) end
		fails("no more", db.run_transaction, db, function() put:execute({ 1 }) error("no more", 0) end)
		eq(counted(), 0)
		-- An error in SQL that f doesn't see is one for all of it, too.
		fails("UNIQUE constraint failed", db.run_transaction, db, function() put:execute({ 1 }) put:execute({ 1 }) end)
		eq(counted(), 0)
		fails("a change inside of a change", db.run_transaction, db, function() db:run_transaction(function() end) end)
		db:run_transaction(function() put:execute({ 1 }) put:execute({ 2 }) end)
		eq(counted(), 2)
		db:close()
		db = open(path)
		count = db:prepare("select count(*) from kept")
		eq(counted(), 2)
		db:close()
	end)
end

function T.two_can_have_the_same_file_open()
	with_file(function(path)
		local one, other = open(path), open(path)
		one:execute("create table kept (n integer primary key)")
		local put, count = one:prepare("insert into kept values (?)"), other:prepare("select count(*) from kept")
		local function counted() count:read_first_row({}) return count:get_number(1) end
		one:run_transaction(function()
			put:execute({ 1 })
			eq(counted(), 0, "not before it's done")
			other:set_busy_timeout_ms(1)
			eq(other:run_transaction(function() error("it must not run", 0) end), false)
		end)
		eq(counted(), 1)
		other:run_transaction(function() end)
		one:close() other:close()
	end)
end


-- As a view that shows the first of many would.
-- As a view that shows the first of many would. A reading that is left there would keep this one from writing, and the log from
-- being emptied.
function T.a_reading_ends_wherever_it_stops()
	with_file(function(path)
		local one, other = open(path), open(path)
		one:execute("create table kept (n integer primary key, value)")
		local put, all = one:prepare("insert into kept values (?, ?)"), one:prepare("select n, value from kept order by n")
		one:run_transaction(function() for n = 1, 3000 do put:execute({ n, ("x"):rep(500) }) end end)
		local function log_is_empty()
			local emptied = other:prepare("pragma wal_checkpoint(truncate)")
			emptied:read_first_row({})
			return emptied:get_number(1) == 0
		end
		local seen = 0
		all:for_each_row({}, function()
			seen = seen + 1
			return seen == 50
		end)
		eq(seen, 50)
		other:run_transaction(function() other:execute("delete from kept where n = 3000") end)
		one:run_transaction(function() put:execute({ 4000, "" }) end)
		eq(log_is_empty(), true)
		fails("enough", all.for_each_row, all, {}, function() error("enough", 0) end)
		other:run_transaction(function() other:execute("delete from kept where n = 2999") end)
		one:run_transaction(function() put:execute({ 4001, "" }) end)
		eq(all:read_first_row({}), true)
		eq(log_is_empty(), true)
		fails("a change while rows are read", all.for_each_row, all, {}, function() one:run_transaction(function() end) end)
		fails("this query is being read", all.for_each_row, all, {}, function() all:read_first_row({}) end)
		one:close() other:close()
	end)
end

function T.a_full_disk_leaves_what_was_there()
	with_file(function(path)
		local db = open(path)
		db:execute("create table kept (value)")
		local put, count = db:prepare("insert into kept values (?)"), db:prepare("select count(*) from kept")
		put:execute({ "first" })
		db:execute("pragma max_page_count = 20")
		fails("database or disk is full", db.run_transaction, db, function() for _ = 1, 100 do put:execute({ ("x"):rep(4000) }) end end)
		count:read_first_row({}) eq(count:get_number(1), 1)
		db:run_transaction(function() put:execute({ "second" }) end)
		db:close()
	end)
end

function T.opening_to_read_makes_no_file()
	with_file(function(path, directory)
		eq(select(2, rows.open_database_read_only(library, path)), "cannot open " .. path)
		eq(#support.files.list_directory(directory.path), 0)
		local db = open(path)
		db:execute("create table kept (n); insert into kept values (7)")
		db:close()
		local reading = assert(rows.open_database_read_only(library, path))
		local get = reading:prepare("select n from kept")
		eq(get:read_first_row({}), true) eq(get:get_number(1), 7)
		fails("readonly", reading.execute, reading, "insert into kept values (8)")
		reading:close()
	end)
end

function T.what_is_wrong_is_said()
	with_file(function(path, directory)
		eq(select(2, rows.open_database(library, directory.path .. "/none/kept")), "cannot open " .. directory.path .. "/none/kept")
		directory.write("other", ("This is no database. "):rep(100))
		eq(select(2, rows.open_database(library, directory.path .. "/other")), "cannot open " .. directory.path .. "/other: file is not a database")
		local db = open(path)
		fails('near "selec": syntax error: selec', db.execute, db, "selec")
		fails("no such table: none", db.prepare, db, "select * from none")
		fails("no statement", db.prepare, db, " -- nothing")
		db:execute("create table kept (n)")
		for _, more in ipairs({ "insert into kept values (2)", "selec", "-- so\n ; ; select 1" }) do
			fails("more than one statement", db.prepare, db, "insert into kept values (1); " .. more)
		end
		db:prepare("select 1; -- and nothing else\n ; ")
		local query = db:prepare("select ?")
		fails("column index out of range", query.execute, query, { 1, 2 })
		db:close()
		fails("closed", query.execute, query, { 1 })
		fails("closed", db.execute, db, "select 1")
		for _, one in ipairs(support.files.list_directory(directory.path)) do eq(one.name:find("-wal", 1, true), nil, "closed as a whole") end
	end)
end

return T
