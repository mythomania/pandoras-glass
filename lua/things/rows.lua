-- A file with tables, by SQLite: what things are kept in. Whoever holds the library can open any file, and whoever holds a database
-- can do anything in it, so neither is handed to a program.
--
--   rows.open(library, path) -> database, or nil and why. library: c.sqlite. Makes the file, not its
--     directory. Several processes can have the same file open; it has to be on a disk of this machine
--   rows.open_to_read(library, uri) -> the same for a file of another program, in which nothing can be changed. The file has to be there. uri: as in sqlite.org/uri.html. If it has a write-ahead log
--     and nobody else has it open, SQLite moves the log into the file when this is closed
--   database:run(sql): statements without values
--   database:query(sql) -> query, with ? for its values. Made once and asked often
--   database:change(f) -> true: all that f writes, or after an error, nothing. Another process waits meanwhile, and what f reads was
--     written by nobody else since. False: another process is writing, and still was after a moment, so f wasn't run
--   database:wait(ms): how long that moment is from now on. 50 at first, which nobody notices
--   database:close(), its queries as well
--   query:run(values): for what gives no rows. query:one(values) -> whether there's a row
--   query:each(values, f): runs f for each row, until it returns true. Meanwhile nothing can be changed, and the query not asked again
--     The columns of the row are query:text(i), a text or bytes, and query:number(i), from 1. nil if there's nothing, or something else.
--     query:is_bytes(i): whether it's bytes and not a text
--   rows.bytes(s), rows.NOTHING: values that are bytes, not text, or none
--   What goes wrong is an error, in SQLite's words.
local c_sqlite = require("c.sqlite")

local M = {}

-- bytes: stored as they are; a String is stored as text, which has to be UTF-8
--: Value = OneOf(String, Number, { is = "bytes", bytes = String }, { is = "nothing" })
-- What a column of a row has. digits: of a whole number that isn't a double.
--: Column = OneOf(Value, { is = "large", digits = String })

-- For a list of values, in which there is no nil.
M.NOTHING = { is = "nothing" }
--: is(M.NOTHING, Value)

function M.bytes(bytes)
	--: is(bytes, String)
	return { is = "bytes", bytes = bytes }
end
--: is_function(M.bytes, { String }, { Value })

-- How long a change waits for another process, and how long opening does, when there is nothing to show yet.
local WAIT_MS, OPENING_MS = 50, 5000
-- SQLITE_BUSY, with whatever more it says in the higher bits (sqlite.org/rescode.html).
local BUSY = 5
-- Whole numbers from here on aren't all doubles.
local LARGEST = 2 ^ 53

local Database = {}
Database.__index = Database
local Query = {}
Query.__index = Query

local function why(self)
	--: is(self, Database)
	return self.library.sqlite3_errmsg(self.db) or ""
end

local function open(library, path, flags, first, ms)
	--: is(library, c_sqlite.Library)
	--: is(path, String); is(first, String)
	--: is(flags, Number); is(ms, Number)
	local _, db = library.sqlite3_open_v2(path, flags + library.SQLITE_OPEN_EXRESCODE)
	if not db then return nil, "cannot open " .. path end
	-- No statement can damage the file on purpose, such as through writable_schema.
	library.sqlite3_db_config_SQLITE_DBCONFIG_DEFENSIVE(db, 1)
	local queries = {}
	--: is(queries, List(Query))
	local self = setmetatable({ library = library, db = db, queries = queries, changing = false, reading = 0 }, Database)
	-- Only now it reads the file.
	if not library.sqlite3_exec(db, "pragma busy_timeout = " .. ms .. "; " .. first) then
		local reason = why(self)
		library.sqlite3_close_v2(db)
		return nil, "cannot open " .. path .. ": " .. reason
	end
	self:wait(WAIT_MS)
	return self
end
--: is_function(open, { c_sqlite.Library, String, Number, String, Number }, { Optional(Database), Optional(String) })

function M.open_to_read(library, uri)
	--: is(library, c_sqlite.Library)
	--: is(uri, String)
	return open(library, uri, library.SQLITE_OPEN_READONLY + library.SQLITE_OPEN_URI, "pragma query_only = 1; select count(*) from sqlite_master", WAIT_MS)
end
--: is_function(M.open_to_read, { c_sqlite.Library, String }, { Optional(Database), Optional(String) })

function M.open(library, path)
	--: is(library, c_sqlite.Library)
	--: is(path, String)
	-- With a write-ahead log a small change costs no wait for the disk, and a power cut never leaves half of one.
	return open(library, path, library.SQLITE_OPEN_READWRITE + library.SQLITE_OPEN_CREATE, "pragma journal_mode = wal", OPENING_MS)
end
--: is_function(M.open, { c_sqlite.Library, String }, { Optional(Database), Optional(String) })

function Database:run(sql)
	--: is(sql, String)
	if not self.library.sqlite3_exec(self.db, sql) then error(why(self) .. ": " .. sql, 0) end
end

function Database:wait(ms)
	--: is(ms, Number)
	self:run(("pragma busy_timeout = %d"):format(ms))
end

-- Whether something other than spaces and comments is in it, right or wrong.
local function is_statement(self, sql)
	--: is(self, Database)
	--: is(sql, String)
	local library = self.library
	while sql ~= "" do
		local ok, statement, stop = library.sqlite3_prepare_v3(self.db, sql, -1, 0)
		if statement then library.sqlite3_finalize(statement) end
		if not ok or statement then return true end
		if not stop or stop == 0 then break end
		sql = sql:sub(stop + 1)
	end
	return false
end
--: is_function(is_statement, { Database, String }, { Boolean })

function Database:query(sql)
	--: is(sql, String)
	local library = self.library
	local ok, statement, stop = library.sqlite3_prepare_v3(self.db, sql, -1, library.SQLITE_PREPARE_PERSISTENT)
	if not ok then error(why(self) .. ": " .. sql, 0) end
	if not statement then error("no statement: " .. sql, 0) end
	if is_statement(self, sql:sub((stop or #sql) + 1)) then
		library.sqlite3_finalize(statement)
		error("more than one statement: " .. sql, 0)
	end
	local row = {}
	--: is(row, Map(Number, Column))
	-- is_live: the statement is at the present row, whose columns are asked for there. After that they are in row. bound: how many values the last ones were
	local made = setmetatable({ database = self, library = library, statement = statement, columns = library.sqlite3_column_count(statement), row = row,
		is_live = false, reading = false, bound = 0 }, Query)
	self.queries[#self.queries + 1] = made
	return made
end

function Database:change(f)
	--: is(f, Function({}, {}))
	if self.changing then error("a change inside of a change", 0) end
	if self.reading > 0 then error("a change while rows are read", 0) end
	-- Immediate: else another process could write between what f reads and what it writes, and the change would fail.
	local begun, reason = self.library.sqlite3_exec(self.db, "begin immediate")
	if not begun then
		if (reason or 0) % 256 == BUSY then return false end
		error(why(self) .. ": begin immediate", 0)
	end
	self.changing = true
	local ok, trouble = attempt(function()
		f()
		self:run("commit")
		return true
	end)
	self.changing = false
	if not ok then
		-- After some errors, such as a full disk, SQLite has already done it, and this fails.
		self.library.sqlite3_exec(self.db, "rollback")
		error(trouble or "", 0)
	end
	return true
end
--: is_function(Database.change, { Database, Function({}, {}) }, { Boolean })

-- With its queries, as the file stays open while there is one.
function Database:close()
	for _, query in ipairs(self.queries) do
		query.is_live = false
		self.library.sqlite3_finalize(query.statement)
	end
	self.library.sqlite3_close_v2(self.db)
end

-- What a column of the present row has. In C they are counted from 0.
local function column_of(self, i)
	--: is(self, Query)
	--: is(i, Number)
	if not self.is_live then return self.row[i] end
	local library, statement = self.library, self.statement
	local kind = library.sqlite3_column_type(statement, i - 1)
	if kind == library.SQLITE_INTEGER or kind == library.SQLITE_FLOAT then
		local number = library.sqlite3_column_double(statement, i - 1)
		if kind == library.SQLITE_INTEGER and (number >= LARGEST or number <= -LARGEST) then
			return { is = "large", digits = library.sqlite3_column_text(statement, i - 1) or "" }
		end
		return number
	elseif kind == library.SQLITE_TEXT then
		return library.sqlite3_column_text(statement, i - 1) or error("out of memory", 0)
	elseif kind == library.SQLITE_BLOB then
		-- NULL for one without bytes.
		return { is = "bytes", bytes = library.sqlite3_column_blob(statement, i - 1) or "" }
	end
	return nil
end
--: is_function(column_of, { Query, Number }, { Optional(Column) })

-- Ends the reading. What is still being read keeps the log from being emptied, and this process from writing after another did.
-- keeps: the present row can still be asked for its columns.
local function stop(self, keeps)
	--: is(self, Query)
	--: is(keeps, Boolean)
	if self.is_live then
		for i = 1, keeps and self.columns or 0 do self.row[i] = column_of(self, i) end
		self.is_live = false
	end
	self.library.sqlite3_reset(self.statement)
end

-- To the next row, if there is one.
local function step(self)
	--: is(self, Query)
	local library = self.library
	local result = library.sqlite3_step(self.statement)
	self.is_live = result == library.SQLITE_ROW
	if self.is_live then return true end
	stop(self, false)
	if result ~= library.SQLITE_DONE then error(why(self.database), 0) end
	return false
end
--: is_function(step, { Query }, { Boolean })

-- Starts it with these values -> whether there's a row.
local function ask(self, values)
	--: is(self, Query)
	--: is(values, List(Value))
	if self.reading then error("this query is being read", 0) end
	for i = 1, self.columns do self.row[i] = nil end
	local library, statement, count = self.library, self.statement, 0
	for i, value in ipairs(values) do
		local ok
		if type(value) == "number" then
			if value % 1 == 0 and value > -LARGEST and value < LARGEST then
				ok = library.sqlite3_bind_int64(statement, i, value)
			else
				ok = library.sqlite3_bind_double(statement, i, value)
			end
		elseif type(value) == "string" then
			ok = library.sqlite3_bind_text(statement, i, value)
		elseif value.is == "bytes" then
			ok = library.sqlite3_bind_blob(statement, i, value.bytes)
		else
			ok = library.sqlite3_bind_null(statement, i)
		end
		if not ok then error(why(self.database), 0) end
		count = i
	end
	-- A ? without a value is nothing, and not what it was before.
	for i = count + 1, self.bound do library.sqlite3_bind_null(statement, i) end
	self.bound = count
	return step(self)
end
--: is_function(ask, { Query, List(Value) }, { Boolean })

function Query:run(values)
	--: is(values, List(Value))
	if ask(self, values) then stop(self, false) end
end

function Query:one(values)
	--: is(values, List(Value))
	local found = ask(self, values)
	if found then stop(self, true) end
	return found
end
--: is_function(Query.one, { Query, List(Value) }, { Boolean })

function Query:each(values, f)
	--: is(values, List(Value))
	--: is(f, Function({}, { Optional(Boolean) }))
	if not ask(self, values) then return end
	local database = self.database
	self.reading, database.reading = true, database.reading + 1
	local ok, reason = attempt(function()
		while not f() and step(self) do end
		return true
	end)
	self.reading, database.reading = false, database.reading - 1
	if self.is_live then stop(self, ok or false) end
	if not ok then error(reason or "", 0) end
end

function Query:text(i)
	--: is(i, Number)
	local value = column_of(self, i)
	if type(value) == "string" then return value end
	if type(value) == "table" and value.is == "bytes" then return value.bytes end
	return nil
end
--: is_function(Query.text, { Query, Number }, { Optional(String) })

-- Whether it's bytes, not a text.
function Query:is_bytes(i)
	--: is(i, Number)
	local value = column_of(self, i)
	return type(value) == "table" and value.is == "bytes"
end

function Query:number(i)
	--: is(i, Number)
	local value = column_of(self, i)
	if type(value) == "number" then return value end
	if type(value) == "table" and value.is == "large" then
		-- The smallest of 64 bits is a double, and often means none.
		if value.digits == "-9223372036854775808" then return -2 ^ 63 end
		error(value.digits .. " is too large for a Number", 0)
	end
	return nil
end
--: is_function(Query.number, { Query, Number }, { Optional(Number) })

M.Database, M.Query = Database, Query

return M
