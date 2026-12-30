-- SQLite, for one database file: opens it and answers what it's asked, one question after the other. The file can come from anybody, and SQLite is C, so nothing but
-- library_process/child_start.lua may load this file. The interface is that of gir.lua. tables.sqlite_apart is the other side.
--
--   "run"(how, statements): each statement is one text. Tells for each: the number of its columns, and its rows, one after the other. A value: 0 nothing | 1 and an int64_t | 2 and a double | 3 (text) or 4 (bytes), a uint32_t length and as many bytes. Numbers are as the processor has them.
--     how: "read": nothing is changed. Trouble "again": the file can't be read right from here any more, as other files are beside it than when this process was locked in
--     "change": opens it, does all in one transaction, and closes it, so that nothing is left beside it
local ffi, _ = ...

local ROOM, MOST = 262144, 2 ^ 27
local TOO_MUCH = "there is more in these rows than can be read at once"
-- sqlite3.h: results of a step, and what a column can have
local ROW, DONE = 100, 101
local INTEGER, FLOAT, TEXT, BLOB = 1, 2, 3, 4
-- ways to open: READONLY and URI, or READWRITE and CREATE; both with EXRESCODE
local TO_READ, TO_CHANGE = 0x02000041, 0x02000006
local DEFENSIVE = 1010
-- For how long another program's change is waited for.
local BUSY_MS = 2000

return function(outside)
	local library, path = {}, outside.settings.more.fields.path.items[1]
	local C, db, open_way, had_shared

	local function fail(kind, text) error({ kind = kind, text = text }, 0) end
	local function why() return ffi.string(C.sqlite3_errmsg(db)) end
	local function run(sql) if C.sqlite3_exec(db, sql, nil, nil, nil) ~= 0 then fail("failed", why()) end end
	local function is_there(ending) return ffi.C.apart_access(path .. ending, 0) == 0 end
	-- With a log beside it (byte 19 is 2: sqlite.org/fileformat2.html, 1.3.3) SQLite wants to make the files -wal and -shm to read it, which it can't here. Without -shm no program has it open, so nobody has to be kept in mind; -wal without it is what one that was stopped left.
	local function way_now()
		local fd = ffi.C.apart_open(path, 0)
		if fd < 0 then return "gone" end
		local head = ffi.new("unsigned char[20]")
		ffi.C.apart_read(fd, head, 20)
		ffi.C.apart_close(fd)
		if head[19] ~= 2 or is_there("-shm") then return "shared" end
		return is_there("-wal") and "alone, with a log" or "alone"
	end

	local FLAGS = { shared = "", alone = "?immutable=1", ["alone, with a log"] = "?vfs=unix-none" }
	local function open(way)
		if way == "gone" then fail("failed", "the file doesn't exist") end
		local opened = ffi.new("void *[1]")
		local name = way and "file:" .. path:gsub("[^%w/._-]", function(one) return ("%%%02X"):format(one:byte()) end) .. FLAGS[way] or path
		-- There can be a handle after a failure, too.
		local result = C.sqlite3_open_v2(name, opened, way and TO_READ or TO_CHANGE, nil)
		if result ~= 0 then
			C.sqlite3_close_v2(opened[0])
			fail("failed", "it can't be opened")
		end
		db = opened[0]
		-- No statement can damage the file on purpose, such as through writable_schema.
		C.sqlite3_db_config(db, DEFENSIVE, ffi.new("int", 1), ffi.new("int *"))
		-- Nothing is written elsewhere either, as that isn't allowed here.
		run(("pragma busy_timeout = %d; pragma temp_store = memory; pragma cell_size_check = 1; pragma foreign_keys = 1"):format(BUSY_MS))
		if way == "alone, with a log" then run("pragma locking_mode = exclusive") end
	end
	local function close()
		if db then C.sqlite3_close_v2(db) end
		db = nil
	end

	local room, size = ffi.new("unsigned char[?]", ROOM), ROOM
	local statement, tail, head, whole, number = ffi.new("void *[1]"), ffi.new("const char *[1]"), ffi.new("uint32_t[1]"), ffi.new("int64_t[1]"), ffi.new("double[1]")
	-- One statement, to be finalized by whoever asked.
	local function prepare(sql)
		local at, only = ffi.cast("const char *", sql), nil
		repeat
			local result = C.sqlite3_prepare_v2(db, at, -1, statement, tail)
			local is_another = only and (result ~= 0 or statement[0] ~= nil)
			if result == 0 and not only and statement[0] ~= nil then only = statement[0] elseif statement[0] ~= nil then C.sqlite3_finalize(statement[0]) end
			if is_another then
				C.sqlite3_finalize(only)
				fail("failed", "more than one statement")
			end
			if result ~= 0 then fail("failed", why()) end
			at = tail[0]
		until at[0] == 0
		return only or fail("failed", "no statement")
	end
	local function answer(sql, before)
		local query, at = prepare(sql), 0
		local columns = C.sqlite3_column_count(query)
		-- So much more can be written then.
		local function make_room(more)
			if before + at + more > MOST then fail("failed", TOO_MUCH) end
			if at + more <= size then return end
			local larger = math.min(math.max(size * 2, at + more), MOST)
			local new = ffi.new("unsigned char[?]", larger)
			ffi.copy(new, room, at)
			room, size = new, larger
		end
		local function step()
			local result = C.sqlite3_step(query)
			if result == DONE then return false end
			return result == ROW or fail("failed", why())
		end
		local ok, trouble = pcall(function()
			while step() do
				-- There is always room for the rest of the row but its texts and bytes.
				make_room(9 * columns)
				for i = 0, columns - 1 do
					local kind = C.sqlite3_column_type(query, i)
					if kind == INTEGER or kind == FLOAT then
						room[at] = kind
						if kind == INTEGER then whole[0] = C.sqlite3_column_int64(query, i) else number[0] = C.sqlite3_column_double(query, i) end
						ffi.copy(room + at + 1, kind == INTEGER and whole or number, 8)
						at = at + 9
					elseif kind == TEXT or kind == BLOB then
						-- Text first, as this may convert it, and then its length.
						local bytes = kind == TEXT and ffi.cast("const void *", C.sqlite3_column_text(query, i)) or C.sqlite3_column_blob(query, i)
						if bytes == nil and kind == TEXT then fail("failed", "out of memory") end
						local length = bytes ~= nil and C.sqlite3_column_bytes(query, i) or 0
						make_room(length + 9 * (columns - i))
						room[at], head[0] = kind, length
						ffi.copy(room + at + 1, head, 4)
						if length > 0 then ffi.copy(room + at + 5, bytes, length) end
						at = at + 5 + length
					else
						room[at] = 0
						at = at + 1
					end
				end
			end
		end)
		C.sqlite3_finalize(query)
		if not ok then error(trouble, 0) end
		return { discriminator = "items", items = { columns, ffi.string(room, at) } }, before + at
	end

	local function run_all(statements)
		local answers, count = {}, 0
		for i, sql in ipairs(statements) do answers[i], count = answer(sql, count) end
		return answers
	end

	function library.call(_, name, given, done)
		if name ~= "run" then fail("wrong", "there's no " .. name) end
		local how, statements = given[1], given[2].items
		if how ~= "change" then
			local way = way_now()
			if way ~= open_way then close() end
			local answers
			local ok, trouble = pcall(function()
				if not db then open(way) end
				answers = run_all(statements)
			end)
			open_way = way
			if way ~= "shared" or not ok then close() end
			if way_now() ~= way or not ok and is_there("-shm") ~= had_shared then fail("again", "another program has begun to change it") end
			if not ok and is_there("-journal") then trouble.text = trouble.text .. ". A program that changed it was stopped, and what it began can only be taken back by one that may write" end
			if not ok then error(trouble, 0) end
			return done(answers)
		end
		local answers
		local ok, trouble = pcall(function()
			open()
			run("begin immediate")
			answers = run_all(statements)
			run("commit")
		end)
		-- After an error the closing takes back what was done.
		close()
		if not ok then error(trouble, 0) end
		done(answers)
	end
	function library.describe() fail("impossible", "there are no descriptions for this library") end
	function library.drop() end
	local poll = ffi.new("ApartWait[1]")
	function library.step(fd, ms)
		poll[0].fd, poll[0].events, poll[0].revents = fd, 1, 0
		return ffi.C.apart_wait(poll, 1, ms) > 0
	end

	ffi.cdef([[
	int apart_access(const char *, int) __asm__("access"); int apart_open(const char *, int) __asm__("open"); int apart_close(int) __asm__("close");
	int sqlite3_open_v2(const char *, void **, int, const char *); int sqlite3_close_v2(void *); int sqlite3_db_config(void *, int, ...); const char *sqlite3_errmsg(void *);
	int sqlite3_exec(void *, const char *, void *, void *, void *); int sqlite3_prepare_v2(void *, const char *, int, void **, const char **); int sqlite3_step(void *); int sqlite3_finalize(void *);
	int sqlite3_column_count(void *); int sqlite3_column_type(void *, int); int64_t sqlite3_column_int64(void *, int); double sqlite3_column_double(void *, int);
	const unsigned char *sqlite3_column_text(void *, int); const void *sqlite3_column_blob(void *, int); int sqlite3_column_bytes(void *, int);
	]])
	function library.load(_, _, file)
		C = ffi.load(file)
		had_shared = is_there("-shm")
		outside.lock()
	end
	return library
end
