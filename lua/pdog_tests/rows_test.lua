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

local function open(path) return assert(rows.open(library, path)) end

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
			eq(get:read_first_row({ n }), true)
			if type(value) == "number" then eq(get:number(1), value) eq(get:text(1), nil) else eq(get:text(1), value) eq(get:number(1), nil) end
			eq(get:text(2), type(value) == "string" and "text" or value % 1 == 0 and math.abs(value) < 2 ^ 53 and "integer" or "real")
		end
		put:run({ 100, rows.bytes("\0\255") }) put:run({ 101, rows.NOTHING }) put:run({ 102 })
		eq(get:read_first_row({ 100 }), true) eq(get:text(1), "\0\255") eq(get:text(2), "blob")
		for n = 101, 102 do eq(get:read_first_row({ n }), true) eq(get:text(1), nil) eq(get:number(1), nil) eq(get:text(2), "null") end
		eq(get:read_first_row({ 103 }), false) eq(get:text(1), nil)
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
		all:for_each_row({}, function()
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
		local function counted() count:read_first_row({}) return count:number(1) end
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
		local function counted() count:read_first_row({}) return count:number(1) end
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
			emptied:read_first_row({})
			return emptied:number(1) == 0
		end
		local seen = 0
		all:for_each_row({}, function()
			seen = seen + 1
			return seen == 50
		end)
		eq(seen, 50)
		other:change(function() other:run("delete from kept where n = 3000") end)
		one:change(function() put:run({ 4000, "" }) end)
		eq(log_is_empty(), true)
		fails("enough", all.for_each_row, all, {}, function() error("enough", 0) end)
		other:change(function() other:run("delete from kept where n = 2999") end)
		one:change(function() put:run({ 4001, "" }) end)
		eq(all:read_first_row({}), true)
		eq(log_is_empty(), true)
		fails("a change while rows are read", all.for_each_row, all, {}, function() one:change(function() end) end)
		fails("this query is being read", all.for_each_row, all, {}, function() all:read_first_row({}) end)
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
		count:read_first_row({}) eq(count:number(1), 1)
		db:change(function() put:run({ "second" }) end)
		db:close()
	end)
end

function T.opening_to_read_makes_no_file()
	with_file(function(path, directory)
		eq(select(2, rows.open_to_read(library, path)), "cannot open " .. path)
		eq(#support.files.list(directory.path), 0)
		local db = open(path)
		db:run("create table kept (n); insert into kept values (7)")
		db:close()
		local reading = assert(rows.open_to_read(library, path))
		local get = reading:query("select n from kept")
		eq(get:read_first_row({}), true) eq(get:number(1), 7)
		fails("readonly", reading.run, reading, "insert into kept values (8)")
		reading:close()
	end)
end

function T.what_is_wrong_is_said()
	with_file(function(path, directory)
		eq(select(2, rows.open(library, directory.path .. "/none/kept")), "cannot open " .. directory.path .. "/none/kept")
		directory.write("other", ("This is no database. "):rep(100))
		eq(select(2, rows.open(library, directory.path .. "/other")), "cannot open " .. directory.path .. "/other: file is not a database")
		local db = open(path)
		fails('near "selec": syntax error: selec', db.run, db, "selec")
		fails("no such table: none", db.query, db, "select * from none")
		fails("no statement", db.query, db, " -- nothing")
		db:run("create table kept (n)")
		for _, more in ipairs({ "insert into kept values (2)", "selec", "-- so\n ; ; select 1" }) do
			fails("more than one statement", db.query, db, "insert into kept values (1); " .. more)
		end
		db:query("select 1; -- and nothing else\n ; ")
		local query = db:query("select ?")
		fails("column index out of range", query.run, query, { 1, 2 })
		db:close()
		fails("closed", query.run, query, { 1 })
		fails("closed", db.run, db, "select 1")
		for _, one in ipairs(support.files.list(directory.path)) do eq(one.name:find("-wal", 1, true), nil, "closed as a whole") end
	end)
end

return T
