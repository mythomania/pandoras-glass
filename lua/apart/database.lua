-- SQLite, for one database file: opens it and answers what it's asked, one question after the other. The file can come from anybody, and SQLite is C, so nothing but
-- apart/start.lua may load this file. The interface is that of gir.lua. tables.sqlite_apart is the other side.
--
--   "run"(how, statements): each statement is one text. Tells for each: the number of its columns, and its rows as data/c/rows/rows.h writes them.
--     how: "read": nothing is changed. Trouble "again": the file can't be read right from here any more, as other files are beside it than when this process was locked in
--     "change": opens it, does all in one transaction, and closes it, so that nothing is left beside it
local ffi, _ = ...

local ROOM, MOST = 262144, 2 ^ 27
local TOO_MUCH = "there is more in these rows than can be read at once"
-- ROWS_LARGER
local LARGER = -2 ^ 30
-- For how long another program's change is waited for.
local BUSY_MS = 2000

return function(outside)
	local library, path = {}, outside.settings.more.fields.path.items[1]
	local C, db, open_way, had_shared

	local function fail(kind, text) error({ kind = kind, text = text }, 0) end
	local words = ffi.new("unsigned char[1000]")
	local function why() return ffi.string(words, C.rows_why(db, words, 1000)) end
	local function run(sql) if C.rows_do(db, sql) < 0 then fail("failed", why()) end end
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
		if not way then db = C.rows_open(path) else
			db = C.rows_open_to_read("file:" .. path:gsub("[^%w/._-]", function(one) return ("%%%02X"):format(one:byte()) end) .. FLAGS[way])
		end
		if db == nil then
			db = nil
			fail("failed", "it can't be opened")
		end
		-- Nothing is written elsewhere either, as that isn't allowed here.
		run(("pragma busy_timeout = %d; pragma temp_store = memory; pragma cell_size_check = 1; pragma foreign_keys = 1"):format(BUSY_MS))
		if way == "alone, with a log" then run("pragma locking_mode = exclusive") end
	end
	local function close()
		if db then C.rows_close(db) end
		db = nil
	end

	local room, size = ffi.new("unsigned char[?]", ROOM), ROOM
	local function answer(sql, before)
		local query = C.rows_prepare(db, sql)
		if query == nil then fail("failed", why()) end
		local pieces, count = {}, before
		local ok, trouble = pcall(function()
			local waiting = C.rows_ask(query, room, 0)
			if waiting < 0 then fail("failed", why()) end
			while true do
				local got = C.rows_next(query, room, size)
				if got == 0 then break end
				if got > 0 then
					pieces[#pieces + 1] = ffi.string(room, got)
					count = count + got
				elseif got <= LARGER then
					-- So much the next row alone needs.
					size = LARGER - got
					if size == 0 or size > MOST then fail("failed", TOO_MUCH) end
					room = ffi.new("unsigned char[?]", size)
				else fail("failed", why()) end
				if count > MOST then fail("failed", TOO_MUCH) end
			end
		end)
		local columns = C.rows_columns(query)
		C.rows_end(query)
		if not ok then error(trouble, 0) end
		return { kind = "items", items = { columns, table.concat(pieces) } }, count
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
	typedef struct rows_db rows_db; typedef struct rows_query rows_query;
	rows_db *rows_open(const char *path); rows_db *rows_open_to_read(const char *uri); void rows_close(rows_db *db); int rows_do(rows_db *db, const char *sql); int rows_why(rows_db *db, unsigned char *room, size_t size);
	rows_query *rows_prepare(rows_db *db, const char *sql); void rows_end(rows_query *query); int rows_columns(rows_query *query); int rows_ask(rows_query *query, const unsigned char *values, size_t length);
	int rows_next(rows_query *query, unsigned char *room, size_t size);
	]])
	function library.load(_, _, file)
		C = ffi.load(file)
		had_shared = is_there("-shm")
		outside.lock()
	end
	return library
end
