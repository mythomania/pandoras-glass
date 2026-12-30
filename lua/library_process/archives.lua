-- libarchive (3.4 or newer), for what the program hands it a piece at a time: one archive, or one content that is being packed, for each process. What it reads
-- comes from strangers, and its code is C, so nothing but library_process/child_start.lua may load this file. The interface is that of gir.lua. files.libarchive is the other side.
--
--   "read"(hearer, size, formats, filters): what is to be read. hearer(from_byte, count_bytes) -> that part, fewer bytes only at the end, or none if it can't be had.
--     size: of all, or none. formats, filters: names as in archive_read_support_format_NAME
--   "next"(): the next Fields { path, is, size, seconds, mode, leads_to, same_as, is_encrypted }, or none after the last. All but path and is can be missing
--   "content"(): what comes next of that one, "" at the end
--   "write"(filter), "pack"(text) -> what is to be written for it, "finish"() -> the rest
local ffi, _ = ...
local values = require("library_process.protocol")

-- archive.h, archive_entry.h
local OK, END, WARN, FATAL = 0, 1, -20, -30
local FILE_KINDS = { [0x8000] = "file", [0x4000] = "folder", [0xA000] = "link" }
-- Asked of the program at once, and given to it.
local ROOM = 262144

return function(outside)
	local library, settings = {}, outside.settings
	local C, archive, entry, last_buffer, trouble, packed
	-- The library keeps a pointer to each callback, so they must not be collected.
	local kept = {}

	local function fail(kind, text) error({ kind = kind, text = text }, 0) end
	local function why()
		local text = C.archive_error_string(archive)
		return text ~= nil and ffi.string(text) or "libarchive doesn't say why"
	end
	-- What it only warns of still came.
	local function check(code)
		if code == OK or code == END or code == WARN then return code end
		fail("failed", trouble or why())
	end
	local function callback(kind, f)
		-- Nothing may be raised through C.
		kept[#kept + 1] = ffi.cast(kind, function(...)
			local ok, got = pcall(f, ...)
			if ok then return got end
			trouble = trouble or tostring(got)
			return FATAL
		end)
		return kept[#kept]
	end

	-- A library that was built without one would run a program for it.
	local function add_filter(code, name)
		if code ~= OK then fail("missing", "this libarchive was built without " .. name) end
	end

	local CALLS = {}

	function CALLS.read(hearer, size, formats, filters)
		local at = 0
		archive = C.archive_read_new()
		for _, name in ipairs(formats.items) do check(C["archive_read_support_format_" .. name](archive)) end
		for _, name in ipairs(filters.items) do add_filter(C["archive_read_support_filter_" .. name](archive), name) end
		check(C.archive_read_set_read_callback(archive, callback("ApartRead *", function(_, _, buffer)
			local got = outside.ask(hearer.id, { at, ROOM }, true, math.huge)
			local piece = got and got[1]
			if type(piece) ~= "string" then
				trouble = "what is around it can't be read"
				return FATAL
			end
			last_buffer, at = piece, at + #piece
			buffer[0] = ffi.cast("const char *", piece)
			return #piece
		end)))
		if type(size) == "number" then
			check(C.archive_read_set_skip_callback(archive, callback("ApartSkip *", function(_, _, count)
				count = math.min(tonumber(count), size - at)
				at = at + count
				return count
			end)))
			check(C.archive_read_set_seek_callback(archive, callback("ApartSeek *", function(_, _, offset, from)
				-- SEEK_SET, SEEK_CUR, SEEK_END
				at = math.max(0, math.min(size, tonumber(offset) + (from == 1 and at or from == 2 and size or 0)))
				return at
			end)))
		end
		-- Without this it crashes, even if nobody needs any data.
		check(C.archive_read_set_callback_data(archive, nil))
		check(C.archive_read_open1(archive))
		return {}
	end

	CALLS["next"] = function()
		local place = ffi.new("struct archive_entry *[1]")
		if check(C.archive_read_next_header(archive, place)) == END then return { values.NONE } end
		entry = place[0]
		local function text(name)
			-- As UTF-8, or as the bytes that are there where nobody knows what they mean.
			local own = C["archive_entry_" .. name .. "_utf8"](entry)
			if own == nil then own = C["archive_entry_" .. name](entry) end
			return own ~= nil and ffi.string(own) or nil
		end
		local same_as = text("hardlink")
		local fields = { path = text("pathname") or "", is = FILE_KINDS[tonumber(C.archive_entry_filetype(entry))] or same_as and "file" or "other", mode = tonumber(C.archive_entry_perm(entry)), same_as = same_as, leads_to = text("symlink"),
			is_encrypted = C.archive_entry_is_encrypted(entry) ~= 0 }
		if C.archive_entry_size_is_set(entry) ~= 0 then fields.size = tonumber(C.archive_entry_size(entry)) end
		if C.archive_entry_mtime_is_set(entry) ~= 0 then fields.seconds = tonumber(C.archive_entry_mtime(entry)) + tonumber(C.archive_entry_mtime_nsec(entry)) / 1e9 end
		return { { discriminator = "fields", fields = fields } }
	end

	local room = ffi.new("char[?]", ROOM)
	function CALLS.content()
		-- archive_read_data puts zeros where a sparse file has holes.
		local count = tonumber(C.archive_read_data(archive, room, ROOM))
		if count < 0 then check(count) end
		return { ffi.string(room, math.max(count, 0)) }
	end

	function CALLS.write(filter)
		packed, archive = {}, C.archive_write_new()
		add_filter(C["archive_write_add_filter_" .. filter](archive), filter)
		check(C.archive_write_set_format_raw(archive))
		check(C.archive_write_set_bytes_per_block(archive, 0))
		check(C.archive_write_open(archive, nil, nil, callback("ApartWrite *", function(_, _, buffer, count)
			packed[#packed + 1] = ffi.string(buffer, count)
			return count
		end), nil))
		entry = C.archive_entry_new()
		C.archive_entry_set_filetype(entry, 0x8000)
		C.archive_entry_set_pathname(entry, "content")
		check(C.archive_write_header(archive, entry))
		return {}
	end
	local function taken()
		local all = table.concat(packed)
		packed = {}
		return { all }
	end
	function CALLS.pack(text)
		if #text > 0 and tonumber(C.archive_write_data(archive, text, #text)) ~= #text then fail("failed", why()) end
		return taken()
	end
	function CALLS.finish()
		check(C.archive_write_close(archive))
		return taken()
	end

	-- LuaJIT ends the process ("bad callback") if C calls back into Lua while what called C runs compiled, and these all make libarchive read or write.
	for _, call in pairs(CALLS) do outside.uncompiled(call, true) end

	function library.call(_, name, given, done)
		local call = CALLS[name]
		if not call then fail("wrong", "there's no " .. name) end
		done(call(unpack(given)))
	end
	function library.describe() fail("impossible", "there are no descriptions for this library") end
	function library.drop() end

	ffi.cdef([[
	char *apart_locale(int, const char *) __asm__("setlocale");
	struct archive; struct archive_entry;
	typedef ssize_t ApartRead(struct archive *, void *, const void **); typedef int64_t ApartSkip(struct archive *, void *, int64_t);
	typedef int64_t ApartSeek(struct archive *, void *, int64_t, int); typedef ssize_t ApartWrite(struct archive *, void *, const void *, size_t);
	struct archive *archive_read_new(void); const char *archive_error_string(struct archive *);
	int archive_read_set_read_callback(struct archive *, ApartRead *); int archive_read_set_skip_callback(struct archive *, ApartSkip *); int archive_read_set_seek_callback(struct archive *, ApartSeek *);
	int archive_read_set_callback_data(struct archive *, void *); int archive_read_open1(struct archive *); int archive_read_next_header(struct archive *, struct archive_entry **); ssize_t archive_read_data(struct archive *, void *, size_t);
	const char *archive_entry_pathname(struct archive_entry *); const char *archive_entry_pathname_utf8(struct archive_entry *); const char *archive_entry_symlink(struct archive_entry *);
	const char *archive_entry_symlink_utf8(struct archive_entry *); const char *archive_entry_hardlink(struct archive_entry *); const char *archive_entry_hardlink_utf8(struct archive_entry *);
	unsigned archive_entry_filetype(struct archive_entry *); unsigned archive_entry_perm(struct archive_entry *); int archive_entry_is_encrypted(struct archive_entry *);
	int archive_entry_size_is_set(struct archive_entry *); int64_t archive_entry_size(struct archive_entry *); int archive_entry_mtime_is_set(struct archive_entry *);
	int64_t archive_entry_mtime(struct archive_entry *); long archive_entry_mtime_nsec(struct archive_entry *);
	struct archive *archive_write_new(void); int archive_write_set_format_raw(struct archive *); int archive_write_set_bytes_per_block(struct archive *, int);
	int archive_write_open(struct archive *, void *, void *, ApartWrite *, void *); int archive_write_header(struct archive *, struct archive_entry *); ssize_t archive_write_data(struct archive *, const void *, size_t);
	int archive_write_close(struct archive *); struct archive_entry *archive_entry_new(void); void archive_entry_set_filetype(struct archive_entry *, unsigned); void archive_entry_set_pathname(struct archive_entry *, const char *);
	]])
	for _, name in ipairs({ "7zip", "rar", "rar5", "raw" }) do ffi.cdef("int archive_read_support_format_" .. name .. "(struct archive *);") end
	for _, name in ipairs({ "bzip2", "xz", "zstd" }) do ffi.cdef("int archive_read_support_filter_" .. name .. "(struct archive *); int archive_write_add_filter_" .. name .. "(struct archive *);") end

	function library.load(_, _, path)
		local ok, loaded = pcall(ffi.load, path or settings.name)
		if not ok then fail("missing", loaded) end
		C = loaded
		-- Names in 7z are UTF-16, and libarchive only has them in the encoding of the locale. LC_CTYPE is 0 in glibc and musl.
		for _, locale in ipairs({ "C.UTF-8", "C.utf8", "en_US.UTF-8" }) do if ffi.C.apart_locale(0, locale) ~= nil then break end end
		outside.lock()
		return true
	end
	local poll = ffi.new("ApartWait[1]")
	function library.step(fd, ms)
		poll[0].fd, poll[0].events, poll[0].revents = fd, 1, 0
		return ffi.C.apart_wait(poll, 1, ms) > 0
	end
	return library
end
