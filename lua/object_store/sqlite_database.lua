-- Reads and writes SQLite databases. Code with the library can open any file, and code with a Database can execute any SQL in it, so
-- neither may be passed to a program.
--
-- Unless described otherwise, the functions throw SQLite's error message when they fail. Parameters and columns are counted from 1.
local c_sqlite = require("c.sqlite")

local M = {}

-- A String is stored as TEXT and has to be UTF-8.
--: SqliteValue = OneOf(String, Number, { discriminator = "blob", bytes = String }, { discriminator = "null" })
-- digits: an integer that is too large to be exact as a Number
--: ColumnValue = OneOf(SqliteValue, { discriminator = "large_integer", digits = String })

-- Stands for NULL in a list of values, which can't contain nil.
M.NULL = { discriminator = "null" }
--: is(M.NULL, SqliteValue)

function M.blob_from_bytes(bytes)
	--: is(bytes, String)
	--: returns(SqliteValue)
	return { discriminator = "blob", bytes = bytes }
end

-- How long a transaction waits for another process that is writing: short enough not to be noticed. Opening may take longer, because there
-- is nothing to show yet.
local BUSY_TIMEOUT_MS, OPENING_BUSY_TIMEOUT_MS = 50, 5000
-- The lowest 8 bits of the result code. The higher bits of an extended result code have details (sqlite.org/rescode.html).
local SQLITE_BUSY = 5
-- From here on, a Number can't represent every integer.
local MIN_INEXACT_INTEGER = 2 ^ 53

local Database = {}
Database.__index = Database
local PreparedStatement = {}
PreparedStatement.__index = PreparedStatement

local function get_error_message(self)
	--: is(self, Database)
	--: returns(String)
	return self.library.sqlite3_errmsg(self.db) or ""
end

-- open_flags: SQLITE_OPEN_READONLY, or SQLITE_OPEN_READWRITE with or without SQLITE_OPEN_CREATE.
local function open(library, path, open_flags, initial_sql, busy_timeout_ms)
	--: is(library, c_sqlite.Library)
	--: is(path, String); is(open_flags, Number); is(initial_sql, String)
	--: is(busy_timeout_ms, Number)
	--: returns(Optional(Database), Optional(String))
	local _, db = library.sqlite3_open_v2(path, open_flags + library.SQLITE_OPEN_EXRESCODE)
	if not db then return nil, "cannot open " .. path end
	-- Prevents SQL from corrupting the file deliberately, such as with writable_schema.
	library.sqlite3_db_config_SQLITE_DBCONFIG_DEFENSIVE(db, 1)
	local statements = {}
	--: is(statements, List(PreparedStatement))
	local self = setmetatable({ library = library, db = db, statements = statements, is_in_transaction = false, active_read_count = 0 }, Database)
	-- SQLite reads the file only now, so this is where opening fails if it isn't a database.
	if not library.sqlite3_exec(db, "pragma busy_timeout = " .. busy_timeout_ms .. "; " .. initial_sql) then
		local error_message = get_error_message(self)
		library.sqlite3_close_v2(db)
		return nil, "cannot open " .. path .. ": " .. error_message
	end
	self:set_busy_timeout_ms(BUSY_TIMEOUT_MS)
	return self
end

-- Opens an existing database of another program, without being able to change its content. Returns nil and an error message if that fails.
-- If the database has a write-ahead log and no other connection, SQLite moves the log into the database file on close.
function M.open_database_read_only(library, path)
	--: is(library, c_sqlite.Library)
	--: is(path, String)
	--: returns(Optional(Database), Optional(String))
	return open(library, path, library.SQLITE_OPEN_READWRITE, "pragma query_only = 1; select count(*) from sqlite_master", BUSY_TIMEOUT_MS)
end

-- Opens a database, and creates the file, but not its directory, if it doesn't exist. Returns nil and an error message if that fails.
-- Several processes can open the same file. It has to be on a local disk, because it uses a write-ahead log.
function M.open_database(library, path)
	--: is(library, c_sqlite.Library)
	--: is(path, String)
	--: returns(Optional(Database), Optional(String))
	-- With a write-ahead log, a small transaction doesn't wait for the disk, and a power failure never leaves part of one.
	return open(library, path, library.SQLITE_OPEN_READWRITE + library.SQLITE_OPEN_CREATE, "pragma journal_mode = wal", OPENING_BUSY_TIMEOUT_MS)
end

-- As open_database, for what can be made again: it never waits for the disk, so a power failure can damage it, and what is stored is written once and not to
-- a log first. busy_timeout_ms: how long a transaction waits for another process
-- The size of a page is that of btrfs's own, which writes some of these for each piece of a file that changes: with SQLite's usual 4 KB, over twice as much
-- reaches the disk. SQLite's usual 2 MB in memory would be too few of these.
function M.open_cache_database(library, path, schema_sql, busy_timeout_ms)
	--: is(library, c_sqlite.Library)
	--: is(path, String); is(schema_sql, String); is(busy_timeout_ms, Number)
	--: returns(Optional(Database), Optional(String))
	local database, error_message = open(library, path, library.SQLITE_OPEN_READWRITE + library.SQLITE_OPEN_CREATE, "pragma page_size = 16384; pragma journal_mode = truncate; pragma synchronous = off; pragma cache_size = -32768; " .. schema_sql, busy_timeout_ms)
	if database then database:set_busy_timeout_ms(busy_timeout_ms) end
	return database, error_message
end

-- Returns the user_version of a database, or nil if the file can't be opened, such as when it doesn't exist. Returns nil and an error
-- message if it can't be read. Changes neither the file nor its write-ahead log: SQLite moves the log into the file when the last
-- connection is closed, but not from a connection that can only read.
function M.read_user_version(library, path)
	--: is(library, c_sqlite.Library)
	--: is(path, String)
	--: returns(Optional(Number), Optional(String))
	local database = open(library, path, library.SQLITE_OPEN_READONLY, "", OPENING_BUSY_TIMEOUT_MS)
	if not database then return nil, nil end
	local opened_database, version = database, 0
	local is_read, read_error = pcall(function()
		opened_database:set_busy_timeout_ms(OPENING_BUSY_TIMEOUT_MS)
		local version_statement = opened_database:prepare("pragma user_version")
		version_statement:read_first_row({})
		version = version_statement:get_number(1) or 0
	end)
	opened_database:close()
	if not is_read then return nil, "cannot open " .. path .. ": " .. read_error end
	return version, nil
end

-- Executes one or more statements without parameters and ignores their rows.
function Database:execute(sql)
	--: is(sql, String)
	--: returns()
	if not self.library.sqlite3_exec(self.db, sql) then error(get_error_message(self) .. ": " .. sql, 0) end
end

-- Sets how long later transactions wait for another process that is writing.
function Database:set_busy_timeout_ms(ms)
	--: is(ms, Number)
	--: returns()
	self:execute(("pragma busy_timeout = %d"):format(ms))
end

-- Returns whether there is anything other than whitespace and comments, valid or not.
local function contains_statement(self, sql)
	--: is(self, Database)
	--: is(sql, String)
	--: returns(Boolean)
	local library = self.library
	while sql ~= "" do
		local ok, statement, next_offset = library.sqlite3_prepare_v3(self.db, sql, -1, 0)
		if statement then library.sqlite3_finalize(statement) end
		if not ok or statement then return true end
		if not next_offset or next_offset == 0 then break end
		sql = sql:sub(next_offset + 1)
	end
	return false
end

-- Prepares a single statement, with ? for its parameters. It can be executed any number of times until the database is closed.
function Database:prepare(sql)
	--: is(sql, String)
	--: returns(PreparedStatement)
	local library = self.library
	local ok, statement, next_offset = library.sqlite3_prepare_v3(self.db, sql, -1, library.SQLITE_PREPARE_PERSISTENT)
	if not ok then error(get_error_message(self) .. ": " .. sql, 0) end
	if not statement then error("no statement: " .. sql, 0) end
	if contains_statement(self, sql:sub((next_offset or #sql) + 1)) then
		library.sqlite3_finalize(statement)
		error("more than one statement: " .. sql, 0)
	end
	local saved_row = {}
	--: is(saved_row, Map(Number, ColumnValue))
	-- is_at_row: the columns of the current row are read from SQLite. Otherwise saved_row has them, if they were kept.
	local prepared_statement = setmetatable({ database = self, library = library, statement = statement, column_count = library.sqlite3_column_count(statement), saved_row = saved_row,
		is_at_row = false, is_iterating = false, bound_value_count = 0 }, PreparedStatement)
	self.statements[#self.statements + 1] = prepared_statement
	return prepared_statement
end

-- Calls callback() in a transaction, which is committed when it returns and rolled back if it or any of its SQL fails. The error is thrown
-- again. No other process writes in the meantime. Returns false without calling it if another process is still writing after the busy
-- timeout. Fails inside of another transaction and of for_each_row.
function Database:run_transaction(callback)
	--: is(callback, Function({}, {}))
	--: returns(Boolean)
	if self.is_in_transaction then error("a change inside of a change", 0) end
	if self.active_read_count > 0 then error("a change while rows are read", 0) end
	-- Without "immediate", another process could write between the first read and the first write of the callback, and the transaction
	-- would fail.
	local is_begun, result_code = self.library.sqlite3_exec(self.db, "begin immediate")
	if not is_begun then
		if (result_code or 0) % 256 == SQLITE_BUSY then return false end
		error(get_error_message(self) .. ": begin immediate", 0)
	end
	self.is_in_transaction = true
	local ok, error_message = pcall(function()
		callback()
		self:execute("commit")
	end)
	self.is_in_transaction = false
	if not ok then
		-- After some errors, such as a full disk, SQLite has already rolled back, and this fails.
		self.library.sqlite3_exec(self.db, "rollback")
		error(error_message, 0)
	end
	return true
end

-- Finalizes the prepared statements, too, because the file stays open while there are any.
function Database:close()
	--: returns()
	for _, prepared_statement in ipairs(self.statements) do
		prepared_statement.is_at_row = false
		self.library.sqlite3_finalize(prepared_statement.statement)
	end
	self.library.sqlite3_close_v2(self.db)
end

local function read_column(self, column_index)
	--: is(self, PreparedStatement)
	--: is(column_index, Number)
	--: returns(Optional(ColumnValue))
	if not self.is_at_row then return self.saved_row[column_index] end
	local library, statement = self.library, self.statement
	local column_type = library.sqlite3_column_type(statement, column_index - 1)
	if column_type == library.SQLITE_INTEGER or column_type == library.SQLITE_FLOAT then
		local number = library.sqlite3_column_double(statement, column_index - 1)
		if column_type == library.SQLITE_INTEGER and (number >= MIN_INEXACT_INTEGER or number <= -MIN_INEXACT_INTEGER) then
			return { discriminator = "large_integer", digits = library.sqlite3_column_text(statement, column_index - 1) or "" }
		end
		return number
	elseif column_type == library.SQLITE_TEXT then
		return library.sqlite3_column_text(statement, column_index - 1) or error("out of memory", 0)
	elseif column_type == library.SQLITE_BLOB then
		-- SQLite returns a null pointer for an empty blob.
		return { discriminator = "blob", bytes = library.sqlite3_column_blob(statement, column_index - 1) or "" }
	end
	return nil
end

-- Resets the statement. A statement that isn't reset prevents the write-ahead log from being emptied, and this process from writing after
-- another process has written. keeps_row: The columns of the current row stay readable.
local function reset(self, keeps_row)
	--: is(self, PreparedStatement)
	--: is(keeps_row, Boolean)
	--: returns()
	if self.is_at_row then
		for i = 1, keeps_row and self.column_count or 0 do self.saved_row[i] = read_column(self, i) end
		self.is_at_row = false
	end
	self.library.sqlite3_reset(self.statement)
end

-- Goes to the next row and returns whether there is one.
local function step(self)
	--: is(self, PreparedStatement)
	--: returns(Boolean)
	local library = self.library
	local result_code = library.sqlite3_step(self.statement)
	self.is_at_row = result_code == library.SQLITE_ROW
	if self.is_at_row then return true end
	reset(self, false)
	if result_code ~= library.SQLITE_DONE then error(get_error_message(self.database), 0) end
	return false
end

-- Binds the values and goes to the first row. Returns whether there is one.
local function start_execution(self, values)
	--: is(self, PreparedStatement)
	--: is(values, List(SqliteValue))
	--: returns(Boolean)
	if self.is_iterating then error("this query is being read", 0) end
	for i = 1, self.column_count do self.saved_row[i] = nil end
	local library, statement, count = self.library, self.statement, 0
	for i, value in ipairs(values) do
		local ok
		if type(value) == "number" then
			if value % 1 == 0 and value > -MIN_INEXACT_INTEGER and value < MIN_INEXACT_INTEGER then
				ok = library.sqlite3_bind_int64(statement, i, value)
			else
				ok = library.sqlite3_bind_double(statement, i, value)
			end
		elseif type(value) == "string" then
			ok = library.sqlite3_bind_text(statement, i, value)
		elseif value.discriminator == "blob" then
			ok = library.sqlite3_bind_blob(statement, i, value.bytes)
		else
			ok = library.sqlite3_bind_null(statement, i)
		end
		if not ok then error(get_error_message(self.database), 0) end
		count = i
	end
	-- SQLite keeps bound values. Parameters without a value have to be NULL instead of the value of the previous execution.
	for i = count + 1, self.bound_value_count do library.sqlite3_bind_null(statement, i) end
	self.bound_value_count = count
	return step(self)
end

-- Executes the statement and ignores its rows. Parameters without a value are NULL, here and in the following functions.
function PreparedStatement:execute(values)
	--: is(values, List(SqliteValue))
	--: returns()
	if start_execution(self, values) then reset(self, false) end
end

-- Executes the statement and returns whether it has a row. The columns of the first row can be read until the next execution.
function PreparedStatement:read_first_row(values)
	--: is(values, List(SqliteValue))
	--: returns(Boolean)
	local has_row = start_execution(self, values)
	if has_row then reset(self, true) end
	return has_row
end

-- Calls on_row() for each row, until it returns true. on_row reads the columns of this statement. It can neither start a transaction nor
-- execute the same statement again.
function PreparedStatement:for_each_row(values, on_row)
	--: is(values, List(SqliteValue))
	--: is(on_row, Function({}, { Optional(Boolean) }))
	--: returns()
	if not start_execution(self, values) then return end
	local database = self.database
	self.is_iterating, database.active_read_count = true, database.active_read_count + 1
	local ok, error_message = pcall(function()
		while not on_row() and step(self) do end
	end)
	self.is_iterating, database.active_read_count = false, database.active_read_count - 1
	if self.is_at_row then reset(self, true) end
	if not ok then error(error_message, 0) end
end

-- Returns nil for NULL and numbers.
function PreparedStatement:get_text_or_blob(column_index)
	--: is(column_index, Number)
	--: returns(Optional(String))
	local value = read_column(self, column_index)
	if type(value) == "string" then return value end
	if type(value) == "table" and value.discriminator == "blob" then return value.bytes end
	return nil
end

function PreparedStatement:is_blob(column_index)
	--: is(column_index, Number)
	--: returns(Boolean)
	local value = read_column(self, column_index)
	return type(value) == "table" and value.discriminator == "blob"
end

-- Returns nil for NULL, text and blobs. Throws if the column has an integer that a Number can't represent, except for the smallest one.
function PreparedStatement:get_number(column_index)
	--: is(column_index, Number)
	--: returns(Optional(Number))
	local value = read_column(self, column_index)
	if type(value) == "number" then return value end
	if type(value) == "table" and value.discriminator == "large_integer" then
		-- The smallest 64-bit integer is exact as a Number. Some programs store it for "no value".
		if value.digits == "-9223372036854775808" then return -2 ^ 63 end
		error(value.digits .. " is too large for a Number", 0)
	end
	return nil
end

M.Database, M.PreparedStatement = Database, PreparedStatement

return M
