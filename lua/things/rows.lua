-- A file with tables, by SQLite: what things are kept in. Whoever holds the library can open any file, and whoever holds a database
-- can do anything in it, so neither is handed to a program.
--
--   rows.open(library, memory, path) -> database, or nil and why. library: c.rows; memory: bind.memory. Makes the file, not its
--     directory. Several processes can have the same file open; it has to be on a disk of this machine
--   database:run(sql): statements without values
--   database:query(sql) -> query, with ? for its values. Made once and asked often
--   database:change(f): all that f writes, or after an error, nothing. Another process waits meanwhile, and what f reads was
--     written by nobody else since
--   database:close(), its queries as well
--   query:ask(values): starts it. query:next() -> whether there's a (further) row, whose columns are then
--     query:text(i): a text, or bytes. query:number(i). nil if there is nothing, or something else. From 1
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

-- How long a change waits for another process.
local WAIT_MS = 5000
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

function M.open(library, memory, path)
	--: is(library, c_rows.Library)
	--: is(memory, memories.Memory)
	--: is(path, String)
	local db = library.rows_open(path)
	if not db then return nil, "cannot open " .. path end
	local queries = {}
	--: is(queries, List(Query))
	local whole, double = memory.Int64s(1), memory.Doubles(1)
	local numbers = { whole = whole, whole_bytes = whole:bytes(), double = double, double_bytes = double:bytes() }
	--: is(numbers, Numbers)
	local self = setmetatable({ library = library, memory = memory, db = db, numbers = numbers, queries = queries, changing = false }, Database)
	-- Only now it reads the file. A small change then costs no wait for the disk, and a power cut never leaves half of one.
	if not library.rows_do(db, "pragma busy_timeout = " .. WAIT_MS .. "; pragma journal_mode = wal") then
		local reason = why(self)
		library.rows_close(db)
		return nil, "cannot open " .. path .. ": " .. reason
	end
	return self
end
--: is_function(M.open, { c_rows.Library, memories.Memory, String }, { Optional(Database), Optional(String) })

function Database:run(sql)
	--: is(sql, String)
	if not self.library.rows_do(self.db, sql) then error(why(self) .. ": " .. sql, 0) end
end

function Database:query(sql)
	--: is(sql, String)
	local query = self.library.rows_prepare(self.db, sql)
	if not query then error(why(self) .. ": " .. sql, 0) end
	local starts = {}
	--: is(starts, List(Number))
	-- starts: where the columns of the present row begin in room. at: where the next row does. filled: how much of room is rows
	local made = setmetatable({ database = self, query = query, given = self.memory.Bytes(FIRST_ROOM), room = self.memory.Bytes(FIRST_ROOM),
		starts = starts, at = 0, filled = 0 }, Query)
	self.queries[#self.queries + 1] = made
	return made
end

function Database:change(f)
	--: is(f, Function({}, {}))
	if self.changing then error("a change inside of a change", 0) end
	-- Immediate: else another process could write between what f reads and what it writes, and the change would fail.
	self:run("begin immediate")
	self.changing = true
	local ok, reason = attempt(function()
		f()
		self:run("commit")
		return true
	end)
	self.changing = false
	if not ok then
		-- After some errors, such as a full disk, SQLite has already done it, and this fails.
		self.library.rows_do(self.db, "rollback")
		error(reason or "", 0)
	end
end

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

function Query:ask(values)
	--: is(values, List(Value))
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
	self.at, self.filled, self.starts = 0, 0, {}
	if not self.database.library.rows_ask(self.query, given:view(0, at)) then error(why(self.database), 0) end
end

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
		if not reason or reason > library.ROWS_LARGER then error(why(self.database), 0) end
		self.room = self.database.memory.Bytes(library.ROWS_LARGER - reason)
	end
end
--: is_function(fill, { Query }, { Boolean })

function Query:next()
	if self.at == self.filled and not fill(self) then
		self.starts = {}
		return false
	end
	local room, at, starts = self.room, self.at, {}
	--: is(starts, List(Number))
	for i = 1, self.database.library.rows_columns(self.query) do
		starts[i] = at
		local kind = room:get(at)
		at = at + (kind == 0 and 1 or kind < 3 and 9 or 5 + get_size(room, at + 1))
	end
	self.starts, self.at = starts, at
	return true
end
--: is_function(Query.next, { Query }, { Boolean })

function Query:text(i)
	--: is(i, Number)
	local start = self.starts[i]
	if not start or self.room:get(start) < 3 then return nil end
	return self.room:text(start + 5, get_size(self.room, start + 1))
end
--: is_function(Query.text, { Query, Number }, { Optional(String) })

function Query:number(i)
	--: is(i, Number)
	local start, numbers = self.starts[i], self.database.numbers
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
