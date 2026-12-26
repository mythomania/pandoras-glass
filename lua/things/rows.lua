-- A file with tables, by SQLite: what things are kept in. Whoever holds the library can open any file, and whoever holds a database
-- can do anything in it, so neither is handed to a program.
--
--   rows.open(library, memory, path) -> database, or nil and why. library: c.rows; memory: bind.memory. Makes the file, not its
--     directory. Several processes can have the same file open; it has to be on a disk of this machine
--   rows.open_to_read(library, memory, path) -> the same for a file of another program, in which nothing can be changed. The file has to be there. If it has a write-ahead log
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
local c_rows = require("c.rows")
local memories = require("bind.memory")

local M = {}

-- bytes: stored as they are; a String is stored as text, which has to be UTF-8
--: Value = OneOf(String, Number, { is = "bytes", bytes = String }, { is = "nothing" })
--: Numbers = { whole = memories.Int64s, whole_bytes = memories.Bytes, double = memories.Doubles, double_bytes = memories.Bytes }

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
local FIRST_ROOM = 4096

local Database = {}
Database.__index = Database
local Query = {}
Query.__index = Query

-- The bytes of a value that has some.
local function bytes_of(value)
	--: is(value, Value)
	if type(value) == "string" then return value end
	if type(value) == "table" and value.is == "bytes" then return value.bytes end
	return nil
end
--: is_function(bytes_of, { Value }, { Optional(String) })

local function why(self)
	--: is(self, Database)
	local room = self.memory.Bytes(500)
	return room:text(0, self.library.rows_why(self.db, room))
end

local function open(library, memory, path, first, ms)
	--: is(library, c_rows.Library)
	--: is(memory, memories.Memory)
	--: is(path, String); is(first, String)
	--: is(ms, Number)
	local db = library.rows_open(path)
	if not db then return nil, "cannot open " .. path end
	local queries = {}
	--: is(queries, List(Query))
	local whole, double = memory.Int64s(1), memory.Doubles(1)
	local numbers = { whole = whole, whole_bytes = whole:bytes(), double = double, double_bytes = double:bytes() }
	--: is(numbers, Numbers)
	local self = setmetatable({ library = library, memory = memory, db = db, numbers = numbers, queries = queries, changing = false, reading = 0 }, Database)
	-- Only now it reads the file.
	if not library.rows_do(db, "pragma busy_timeout = " .. ms .. "; " .. first) then
		local reason = why(self)
		library.rows_close(db)
		return nil, "cannot open " .. path .. ": " .. reason
	end
	self:wait(WAIT_MS)
	return self
end
--: is_function(open, { c_rows.Library, memories.Memory, String, String, Number }, { Optional(Database), Optional(String) })

function M.open_to_read(library, memory, path)
	--: is(library, c_rows.Library)
	--: is(memory, memories.Memory)
	--: is(path, String)
	return open(library, memory, path, "pragma query_only = 1; select count(*) from sqlite_master", WAIT_MS)
end
--: is_function(M.open_to_read, { c_rows.Library, memories.Memory, String }, { Optional(Database), Optional(String) })

function M.open(library, memory, path)
	--: is(library, c_rows.Library)
	--: is(memory, memories.Memory)
	--: is(path, String)
	-- With a write-ahead log a small change costs no wait for the disk, and a power cut never leaves half of one.
	return open(library, memory, path, "pragma journal_mode = wal", OPENING_MS)
end
--: is_function(M.open, { c_rows.Library, memories.Memory, String }, { Optional(Database), Optional(String) })

function Database:run(sql)
	--: is(sql, String)
	if not self.library.rows_do(self.db, sql) then error(why(self) .. ": " .. sql, 0) end
end

function Database:wait(ms)
	--: is(ms, Number)
	self:run(("pragma busy_timeout = %d"):format(ms))
end

function Database:query(sql)
	--: is(sql, String)
	local query = self.library.rows_prepare(self.db, sql)
	if not query then error(why(self) .. ": " .. sql, 0) end
	local starts = {}
	--: is(starts, List(Number))
	-- starts: where the columns of the present row begin in room, if it has_row. at: where the next row does. filled: how much of room is rows
	local made = setmetatable({ database = self, query = query, given = self.memory.Bytes(FIRST_ROOM), room = self.memory.Bytes(FIRST_ROOM),
		starts = starts, has_row = false, columns = self.library.rows_columns(query), at = 0, filled = 0, reading = false }, Query)
	self.queries[#self.queries + 1] = made
	return made
end

function Database:change(f)
	--: is(f, Function({}, {}))
	if self.changing then error("a change inside of a change", 0) end
	if self.reading > 0 then error("a change while rows are read", 0) end
	-- Immediate: else another process could write between what f reads and what it writes, and the change would fail.
	local begun, reason = self.library.rows_do(self.db, "begin immediate")
	if not begun then
		if -(reason or 0) % 256 == BUSY then return false end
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
		self.library.rows_do(self.db, "rollback")
		error(trouble or "", 0)
	end
	return true
end
--: is_function(Database.change, { Database, Function({}, {}) }, { Boolean })

-- With its queries, as the file stays open while there is one.
function Database:close()
	for _, query in ipairs(self.queries) do self.library.rows_end(query.query) end
	self.library.rows_close(self.db)
end

local function put_size(room, at, size)
	--: is(room, memories.Bytes)
	--: is(at, Number); is(size, Number)
	for i = 0, 3 do
		room:set(at + i, size % 256)
		size = math.floor(size / 256)
	end
end

local function get_size(room, at)
	--: is(room, memories.Bytes)
	--: is(at, Number)
	return room:get(at) + room:get(at + 1) * 256 + room:get(at + 2) * 65536 + room:get(at + 3) * 16777216
end

-- Starts it with these values -> whether there are rows, which is for rows_stop to end if they aren't all read.
local function ask(self, values)
	--: is(self, Query)
	--: is(values, List(Value))
	if self.reading then error("this query is being read", 0) end
	local needed = 0
	for _, value in ipairs(values) do
		local bytes = bytes_of(value)
		needed = needed + (bytes and 5 + #bytes or 9)
	end
	if needed > self.given:size() then self.given = self.database.memory.Bytes(needed * 2) end
	local given, at, numbers = self.given, 0, self.database.numbers
	for _, value in ipairs(values) do
		if type(value) == "number" then
			local is_whole = value % 1 == 0 and value > -LARGEST and value < LARGEST
			given:set(at, is_whole and 1 or 2)
			if is_whole then numbers.whole:set(0, value) else numbers.double:set(0, value) end
			given:copy(at + 1, is_whole and numbers.whole_bytes or numbers.double_bytes, 0, 8)
			at = at + 9
		else
			local bytes = bytes_of(value)
			if bytes then
				given:set(at, type(value) == "string" and 3 or 4)
				put_size(given, at + 1, #bytes)
				given:put(at + 5, bytes)
				at = at + 5 + #bytes
			else
				given:set(at, 0)
				at = at + 1
			end
		end
	end
	self.at, self.filled, self.has_row = 0, 0, false
	local waiting = self.database.library.rows_ask(self.query, given:view(0, at))
	if not waiting then error(why(self.database), 0) end
	return waiting ~= 0
end
--: is_function(ask, { Query, List(Value) }, { Boolean })

-- Whether room has another row.
local function fill(self)
	--: is(self, Query)
	local library = self.database.library
	while true do
		local size, reason = library.rows_next(self.query, self.room)
		if size then
			self.at, self.filled = 0, size
			return size > 0
		end
		if not reason or reason >= library.ROWS_LARGER then
			local trouble = reason == library.ROWS_LARGER and "a row of more than 2^30 bytes" or why(self.database)
			library.rows_stop(self.query)
			error(trouble, 0)
		end
		self.room = self.database.memory.Bytes(library.ROWS_LARGER - reason)
	end
end
--: is_function(fill, { Query }, { Boolean })

-- To the next row, if there is one.
local function step(self)
	--: is(self, Query)
	local starts = self.starts
	self.has_row = self.at < self.filled or fill(self)
	if not self.has_row then return false end
	local room, at = self.room, self.at
	for i = 1, self.columns do
		starts[i] = at
		local kind = room:get(at)
		at = at + (kind == 0 and 1 or kind < 3 and 9 or 5 + get_size(room, at + 1))
	end
	self.at = at
	return true
end
--: is_function(step, { Query }, { Boolean })

function Query:run(values)
	--: is(values, List(Value))
	if ask(self, values) then self.database.library.rows_stop(self.query) end
end

function Query:one(values)
	--: is(values, List(Value))
	if not ask(self, values) then return false end
	local found = step(self)
	self.database.library.rows_stop(self.query)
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
		while step(self) and not f() do end
		return true
	end)
	-- However it ended: what is still being read keeps the log from being emptied, and this process from writing after another did.
	self.reading, database.reading = false, database.reading - 1
	database.library.rows_stop(self.query)
	if not ok then error(reason or "", 0) end
end

function Query:text(i)
	--: is(i, Number)
	local start = self.has_row and self.starts[i]
	if not start or self.room:get(start) < 3 then return nil end
	return self.room:text(start + 5, get_size(self.room, start + 1))
end
--: is_function(Query.text, { Query, Number }, { Optional(String) })

-- Whether it's bytes, not a text.
function Query:is_bytes(i)
	--: is(i, Number)
	local start = self.has_row and self.starts[i]
	return start and self.room:get(start) == 4 or false
end

function Query:number(i)
	--: is(i, Number)
	local start, numbers = self.has_row and self.starts[i], self.database.numbers
	local kind = start and self.room:get(start)
	if not start or kind ~= 1 and kind ~= 2 then return nil end
	if kind == 1 then
		numbers.whole_bytes:copy(0, self.room, start + 1, 8)
		return numbers.whole:get(0)
	end
	numbers.double_bytes:copy(0, self.room, start + 1, 8)
	return numbers.double:get(0)
end
--: is_function(Query.number, { Query, Number }, { Optional(Number) })

M.Database, M.Query = Database, Query

return M
