-- What the tests of the store do in a process of their own:
--
--   bin/luajit lua/pdog_tests/store/run.lua write <directory> [off, unsettled, file or directory]
--     600 changes in a new store there, some with a picture. With recorder.so (LD_PRELOAD), <directory>/trace says what was written.
--     Mistakes: off: it never waits for the disk; unsettled: `settle` doesn't; file, directory: what is kept as a file doesn't wait for it
--     or for its name
--   bin/luajit lua/pdog_tests/store/run.lua cuts <directory> <count> <seed>
--     cuts the power at so many moments of that, looks at what is left each time, and prints how often something was wrong
--   bin/luajit lua/pdog_tests/store/run.lua other <directory> <name> <count>: so many changes to a store that others have open
local ffi = require("ffi")
local root = (arg[0]:match("^(.*)/[^/]*$") or ".") .. "/../../.."
local library = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
library.install()
local sys = dofile(root .. "/lua/linux.lua")({ root = root, libraries = { "sqlite" }, only_c = true })
local stores = library.require("object_store.store")
local contents = library.require("object_store.content_files")
local rows = library.require("object_store.sqlite_database")
local files = library.require("linux.files")(sys.c, sys.memory)
ffi.cdef([[
	typedef struct { long s; long ns; } store_test_time;
	int clock_gettime(int, store_test_time *);
	void mark(long, long);
]])
local function now()
	local t = ffi.new("store_test_time")
	ffi.C.clock_gettime(1, t)
	return tonumber(t.s) * 1e3 + tonumber(t.ns) / 1e6
end
local function random(count)
	local file = assert(io.open("/dev/urandom", "rb"))
	local bytes = file:read(count)
	file:close()
	return bytes
end
local function open(path, rows_library, files_used)
	return stores.open({ content_files = contents.open_content_files({ files = files_used or files, memory = sys.memory, directory = path .. "-contents", random_bytes = random, now_unix_seconds = os.time }),
		 library = rows_library or sys.libraries.sqlite, memory = sys.memory, path = path, random_bytes = random, now_unix_seconds = os.time, now_ms = now,
		log = function(message) io.stderr:write(message, "\n") end })
end

-- Change n renames one of 20 things and writes at some place of a long text, so how all of it has to be follows from n alone.
local CHANGES, THINGS, SETTLED = 600, 20, 25
local function text_after(text, n)
	if n == 1 then return ("What was there from the beginning. "):rep(300) end
	local at = n * 7919 % #text
	return text:sub(1, at) .. n .. text:sub(at + 3)
end

-- The picture that every 10th change brings: a small one, or one that is copied in several pieces.
local PICTURES = 10
-- Every so many changes one is to so many other things as well, and stands still again and again.
local LARGE, CROWD = 60, 500
local function picture(n) return ("picture " .. n .. "; "):rep(n % 100 == 50 and 30000 or 150) end

local function write(directory, mistake)
	local files_used = setmetatable({}, { __index = files })
	if mistake == "directory" then files_used.sync_directory = function() return true end end
	if mistake == "file" then
		files_used.open_file_for_reading = function(path)
			local file, why = files.open_file_for_reading(path)
			if not file then return nil, why end
			return { read_into = function(_, room) return file:read_into(room) end, sync = function() return true end, close = function() file:close() end }
		end
	end
	local real = sys.libraries.sqlite
	local used = setmetatable({ sqlite3_exec = function(db, sql)
		if mistake == "off" and sql:find("synchronous") or mistake == "unsettled" and sql:find("synchronous = full") then return true end
		local result, why = real.sqlite3_exec(db, sql)
		if mistake == "off" and sql:find("journal_mode") then real.sqlite3_exec(db, "pragma synchronous = off") end
		-- So little memory that a large change is written to the log long before it's done.
		if sql:find("journal_mode") then real.sqlite3_exec(db, "pragma cache_size = 20") end
		return result, why
	end }, { __index = real })
	local keeper = assert(open(directory .. "/things", used, files_used))
	keeper.sync(function() end)
	ffi.C.mark(1, 0)
	ffi.C.mark(2, 0)
	local store, text = keeper.user_store, ""
	for n = 1, CHANGES do
		text = text_after(text, n)
		local thing, book, content = store.get_named_object("thing " .. n % THINGS), store.get_named_object("book"), nil
		if n % PICTURES == 0 then
			local incoming, trouble = assert(store.create_incoming_content()), nil
			assert(incoming.write(picture(n)))
			incoming.finish(function(one, why) content, trouble = one, why end)
			while not content do
				assert(not trouble, trouble)
				keeper.process_pending_work(1)
			end
		end
		local is_large, is_ended, trouble = n % LARGE == 0, false, nil
		stores.WORK_LIMITS.max_change_run_ms = is_large and 0 or math.huge
		local is_done = store.change({ "change " .. n .. ": ", thing.describe_value_after("title") }, function()
			thing.set("title", "Title " .. n)
			thing.set("kind", "thing")
			thing.add_object_link("tags", store.get_named_object("tag " .. n), "a")
			book.set("text", text)
			if content then book.set_content("image", content) end
			for i = 1, is_large and CROWD or 0 do
				local one = store.get_named_object("crowd " .. i)
				one.set("kind", "crowd")
				one.set("count", n)
			end
		end, function(why) is_ended, trouble = true, why end)
		assert(is_done == not is_large)
		while is_large and not is_ended do
			keeper.process_pending_work(0)
			assert(is_ended or (store.get_named_object("crowd 1").number("count") or 0) == n - LARGE, "half a change can be seen")
		end
		assert(not trouble, trouble)
		ffi.C.mark(1, n)
		if n % SETTLED == 0 then
			keeper.sync(function() end)
			ffi.C.mark(2, n)
		end
	end
	-- Not closed: that would store all of it as a whole.
	os.exit(true, false)
end

local function read_trace(path)
	local file, list = assert(io.open(path, "rb")), {}
	for line in file:lines() do
		local kind, which, offset, length = line:match("^(%a) (%d) (%d+) (%d+)$")
		assert(kind, "no trace")
		local bytes, names = tonumber(length) > 0 and file:read(tonumber(length)) or "", nil
		if kind:find("%u") then
			names = {}
			for i = 1, kind == "R" and 2 or 1 do names[i], bytes = bytes:match("^(%Z*)%z(.*)$") end
		end
		list[#list + 1] = { kind = kind, file = tonumber(which), offset = tonumber(offset), bytes = bytes, names = names }
	end
	file:close()
	return list
end

-- The files of contents at entry `last`: { [name] = bytes }, or nil if not even the directory is there. What nobody waited for may be there
-- or not: names, and any part of the bytes.
local function left_of_contents(trace, last, part)
	local synced, is_sure_directory, is_made, named_until = {}, false, false, 0
	for i = 1, last do
		local one = trace[i]
		if one.kind == "S" then synced[one.names[1]] = i end
		if one.kind == "R" then synced[one.names[2]], synced[one.names[1]] = synced[one.names[1]], nil end
		if one.kind == "M" then is_made = true end
		if one.kind == "P" and is_made then is_sure_directory = true end
		if one.kind == "D" then named_until = i end
	end
	if not is_made or not is_sure_directory and math.random(2) == 1 then return nil end
	-- now: what the program saw; left: what is on the disk
	local now, left = {}, {}
	for i = 1, last do
		local one = trace[i]
		local is_kept = i < named_until or math.random() < part
		if one.kind == "W" then
			local name = one.names[1]
			local file = now[name]
			if not file then
				file = { size = 0, writes = {} }
				now[name] = file
				if is_kept then left[name] = file end
			end
			file.writes[#file.writes + 1] = { at = i, offset = one.offset, bytes = one.bytes }
			file.size = math.max(file.size, one.offset + #one.bytes)
		elseif one.kind == "S" then
			if now[one.names[1]] then now[one.names[1]].synced = i end
		elseif one.kind == "R" then
			local from, to = one.names[1], one.names[2]
			if is_kept then left[to], left[from] = now[from], nil end
			now[to], now[from] = now[from], nil
		elseif one.kind == "U" then
			now[one.names[1]] = nil
			if is_kept then left[one.names[1]] = nil end
		end
	end
	local all = {}
	for name, file in pairs(left) do
		local bytes = ffi.new("char[?]", file.size + 1)
		for _, write in ipairs(file.writes) do
			for at = 0, #write.bytes - 1, 4096 do
				local piece = write.bytes:sub(at + 1, at + 4096)
				if write.at < (file.synced or 0) or math.random() < part then ffi.copy(bytes + write.offset + at, piece, #piece) end
			end
		end
		all[name] = ffi.string(bytes, file.size)
	end
	return all
end

-- What a file is after some of what was written to it, in memory.
local function new_file() return { bytes = ffi.new("char[?]", 2 ^ 24), size = 0 } end
local function write_to(file, offset, bytes)
	ffi.copy(file.bytes + offset, bytes, #bytes)
	file.size = math.max(file.size, offset + #bytes)
end
local function cut_to(file, size)
	if size < file.size then ffi.fill(file.bytes + size, file.size - size) end
	file.size = size
end

local function cuts(directory, count, seed)
	math.randomseed(seed)
	local trace = read_trace(directory .. "/trace")
	local start
	for i, one in ipairs(trace) do if one.kind == "c" and not start then start = i end end
	local texts = { [0] = nil }
	for n = 1, CHANGES do texts[n] = text_after(texts[n - 1] or "", n) end
	os.execute("mkdir -p '" .. directory .. "/left'")
	local wrong, lost, why = 0, {}, nil
	for _ = 1, count do
		local last = math.random(start, #trace)
		local synced = { 0, 0 }
		for i = 1, last do if trace[i].kind == "s" then synced[trace[i].file] = i end end
		local files, done, settled = { new_file(), new_file() }, 0, 0
		-- Little, half, nearly all or all of what nobody waited for is there.
		local part = ({ 0.1, 0.5, 0.95, 1 })[math.random(4)]
		for i = 1, last do
			local one = trace[i]
			local file, is_sure = files[one.file], i < (synced[one.file] or 0)
			if one.kind == "c" then
				if one.file == 1 then done = one.offset else settled = one.offset end
			elseif one.kind == "t" then
				if is_sure or math.random() < 0.5 then cut_to(file, one.offset) end
			elseif one.kind == "w" then
				if is_sure then
					write_to(file, one.offset, one.bytes)
				else
					for at = 0, #one.bytes - 1, 512 do
						if math.random() < part then write_to(file, one.offset + at, one.bytes:sub(at + 1, at + 512)) end
					end
				end
			end
		end
		os.execute("rm -rf '" .. directory .. "/left' && mkdir '" .. directory .. "/left'")
		local all = left_of_contents(trace, last, part)
		if all then os.execute("mkdir '" .. directory .. "/left/things-contents'") end
		for name, bytes in pairs(all or {}) do
			local file = assert(io.open(directory .. "/left/things-contents/" .. name, "wb"))
			file:write(bytes)
			file:close()
		end
		for i, name in ipairs({ "things", "things-wal" }) do
			local file = assert(io.open(directory .. "/left/" .. name, "wb"))
			file:write(ffi.string(files[i].bytes, files[i].size))
			file:close()
		end
		local ok, trouble = pcall(function()
			local database = assert(rows.open_database(sys.libraries.sqlite, directory .. "/left/things"))
			local check = database:prepare("pragma integrity_check")
			check:read_first_row({})
			assert(check:get_text_or_blob(1) == "ok", "damaged")
			database:close()
			local keeper = assert(open(directory .. "/left/things"))
			local store = keeper.user_store
			local n = store.find_last_change_until(math.huge)
			assert(n >= settled, "a settled change is missing")
			assert(n <= done + 1, "more than was done")
			lost[#lost + 1] = math.max(done - n, 0)
			for i = 0, THINGS - 1 do
				local newest = n - (n - i) % THINGS
				local thing = store.get_named_object("thing " .. i)
				assert(thing.text("title") == (newest > 0 and "Title " .. newest or nil), "half a change: a title")
				assert(#thing.links("tags") == math.floor((newest + THINGS - 1) / THINGS) or newest <= 0, "half a change: a tag")
			end
			local book = store.get_named_object("book")
			assert(book.text("text") == texts[n], "half a change: the text")
			assert(store.find_objects({ object_type = "thing" }).count_items() == math.min(n, THINGS), "half a change: the list")
			for i = PICTURES, n, PICTURES do
				local content = assert(book.at(i).content("image"), "half a change: a picture")
				assert(content.read(0, 2 ^ 21) == picture(i), "a picture is damaged or missing")
			end
			local large = n - n % LARGE
			assert(store.find_objects({ object_type = "crowd" }).count_items() == (large > 0 and CROWD or 0), "half a large change: the list")
			for i = 1, large > 0 and CROWD or 0 do assert(store.get_named_object("crowd " .. i).number("count") == large, "half a large change") end
			local earlier = math.random(0, n)
			assert(book.at(earlier).text("text") == texts[earlier], "the past is another")
			if n > 0 then assert(store.log(nil, 1)[1].description == "change " .. n .. ": Title " .. n, "half a change: the words") end
			-- And it goes on.
			store.change({ "x" }, function() book.set("text", "after it") end)
			assert(store.find_last_change_until(math.huge) == n + 1)
			keeper.close()
		end)
		if not ok then wrong, why = wrong + 1, why or trouble end
	end
	table.sort(lost)
	print(("%d cuts, %d wrong, of %d changes lost: median %d, at most %d%s"):format(count, wrong, CHANGES, lost[math.ceil(#lost / 2)] or -1, lost[#lost] or -1,
		why and "; first: " .. tostring(why) or ""))
end

local function other(directory, name, count)
	local keeper = assert(open(directory .. "/things"))
	local store = keeper.user_store
	local counter = store.get_named_object("counter")
	for _ = 1, count do
		store.change({ "count" }, function() counter.set("count", (counter.number("count") or 0) + 1) store.get_named_object(name).set("title", name) end)
	end
	-- Those that had to wait for the others' turn, too.
	assert(keeper.close() == 0, "changes are lost")
end

local what = arg[1]
if what == "write" then
	write(arg[2], arg[3])
elseif what == "cuts" then
	cuts(arg[2], tonumber(arg[3]), tonumber(arg[4]))
elseif what == "other" then
	other(arg[2], arg[3], tonumber(arg[4]))
end
