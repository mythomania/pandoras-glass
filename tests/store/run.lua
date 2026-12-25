-- What the tests of the store do in a process of their own:
--
--   bin/luajit tests/store/run.lua write <directory> [off or unsettled]
--     600 changes in a new store there. With recorder.so (LD_PRELOAD), <directory>/trace says what was written. off: a mistake, it never
--     waits for the disk; unsettled: another, `settle` doesn't
--   bin/luajit tests/store/run.lua cuts <directory> <count> <seed>
--     cuts the power at so many moments of that, looks at what is left each time, and prints how often something was wrong
--   bin/luajit tests/store/run.lua other <directory> <name> <count>: so many changes to a store that others have open
--   bin/luajit tests/store/run.lua large <directory> <count>: a store with so many things, how long it takes, and how long a window would stand still
local ffi = require("ffi")
local root = (arg[0]:match("^(.*)/[^/]*$") or ".") .. "/../.."
local library = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
library.install()
local sys = dofile(root .. "/lua/linux.lua")({ root = root, libraries = { "rows" }, only_c = true })
local stores = library.require("things.store")
local rows = library.require("things.rows")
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
local function open(path, rows_library)
	return stores.open({ library = rows_library or sys.libraries.rows, memory = sys.memory, path = path, random = random, clock = os.time, now_ms = now,
		log = function(message) io.stderr:write(message, "\n") end })
end

-- Change n renames one of 20 things and writes at some place of a long text, so how all of it has to be follows from n alone.
local CHANGES, THINGS, SETTLED = 600, 20, 25
local function text_after(text, n)
	if n == 1 then return ("What was there from the beginning. "):rep(300) end
	local at = n * 7919 % #text
	return text:sub(1, at) .. n .. text:sub(at + 3)
end

local function write(directory, mistake)
	local real = sys.libraries.rows
	local used = setmetatable({ rows_do = function(db, sql)
		if mistake == "off" and sql:find("synchronous") or mistake == "unsettled" and sql:find("synchronous = full") then return 0 end
		local result, why = real.rows_do(db, sql)
		if mistake == "off" and sql:find("journal_mode") then real.rows_do(db, "pragma synchronous = off") end
		return result, why
	end }, { __index = real })
	local keeper = assert(open(directory .. "/things", used))
	keeper.settle(function() end)
	ffi.C.mark(1, 0)
	ffi.C.mark(2, 0)
	local store, text = keeper.person, ""
	for n = 1, CHANGES do
		text = text_after(text, n)
		local thing, book = store.named("thing " .. n % THINGS), store.named("book")
		store.change({ "change " .. n .. ": ", thing.after("title") }, function()
			thing.set("title", "Title " .. n)
			thing.set("kind", "thing")
			thing.add("tags", store.named("tag " .. n), "a")
			book.set("text", text)
		end)
		ffi.C.mark(1, n)
		if n % SETTLED == 0 then
			keeper.settle(function() end)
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
		list[#list + 1] = { kind = kind, file = tonumber(which), offset = tonumber(offset), bytes = tonumber(length) > 0 and file:read(tonumber(length)) or "" }
	end
	file:close()
	return list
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
		-- Little, half or nearly all of what nobody waited for is there.
		local part = ({ 0.1, 0.5, 0.95 })[math.random(3)]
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
		for _, name in ipairs({ "things", "things-wal", "things-shm" }) do os.remove(directory .. "/left/" .. name) end
		for i, name in ipairs({ "things", "things-wal" }) do
			local file = assert(io.open(directory .. "/left/" .. name, "wb"))
			file:write(ffi.string(files[i].bytes, files[i].size))
			file:close()
		end
		local ok, trouble = pcall(function()
			local database = assert(rows.open(sys.libraries.rows, sys.memory, directory .. "/left/things"))
			local check = database:query("pragma integrity_check")
			check:one({})
			assert(check:text(1) == "ok", "damaged")
			database:close()
			local keeper = assert(open(directory .. "/left/things"))
			local store = keeper.person
			local n = store.moment(math.huge)
			assert(n >= settled, "a settled change is missing")
			assert(n <= done + 1, "more than was done")
			lost[#lost + 1] = math.max(done - n, 0)
			for i = 0, THINGS - 1 do
				local newest = n - (n - i) % THINGS
				local thing = store.named("thing " .. i)
				assert(thing.text("title") == (newest > 0 and "Title " .. newest or nil), "half a change: a title")
				assert(#thing.links("tags") == math.floor((newest + THINGS - 1) / THINGS) or newest <= 0, "half a change: a tag")
			end
			local book = store.named("book")
			assert(book.text("text") == texts[n], "half a change: the text")
			assert(store.find({ kind = "thing" }).count() == math.min(n, THINGS), "half a change: the list")
			local earlier = math.random(0, n)
			assert(book.at(earlier).text("text") == texts[earlier], "the past is another")
			if n > 0 then assert(store.log(nil, 1)[1].says == "change " .. n .. ": Title " .. n, "half a change: the words") end
			-- And it goes on.
			store.change({ "x" }, function() book.set("text", "after it") end)
			assert(store.moment(math.huge) == n + 1)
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
	local store = keeper.person
	local counter = store.named("counter")
	for _ = 1, count do
		store.change({ "count" }, function() counter.set("count", (counter.number("count") or 0) + 1) store.named(name).set("title", name) end)
	end
	-- Those that had to wait for the others' turn, too.
	assert(keeper.close() == 0, "changes are lost")
end

-- Titles by the words of our own documents, as often as they are in there, and every fourth of Japanese characters.
local function titles()
	local words, signs = {}, {}
	for _, name in ipairs({ "store", "ui", "media", "web" }) do
		local file = assert(io.open(root .. "/docs/" .. name .. ".md"))
		for word in file:read("*a"):gmatch("%a%a+") do words[#words + 1] = word end
		file:close()
	end
	for sign in ("時間日一国人年大十二本中長出三行見月分後前生五上東今金入学高円子外八下来気小七山話女北午百書先名川千水半男西電校語土木聞食車何南万毎白天母火右読友左休父雨剣道の花風海空星夢心愛夜光影神あいうえおかきくけこさしすせそたちつてとなにぬねのはひふへほまみむめもやゆよらりるれろわをんアイウエオカキクケコサシスセソタチツテトナニヌネノラリルレロンー"):gmatch("[\224-\239]..") do
		signs[#signs + 1] = sign
	end
	return function(i)
		local parts, is_other = {}, i % 4 == 0
		for k = 1, is_other and math.random(4, 14) or math.random(2, 7) do parts[k] = is_other and signs[math.floor(#signs * math.random() ^ 2) + 1] or words[math.random(#words)] end
		return table.concat(parts, is_other and "" or " ")
	end
end

local function large(directory, count)
	io.stdout:setvbuf("line")
	math.randomseed(1)
	-- As a program has it: with a process that helps.
	local socket = library.require("linux.sockets")(sys.c, sys.memory, function(message) io.stderr:write(message, "\n") end)
	local open_helped = library.require("linux.stores")({ c = sys.c, memory = sys.memory, library = sys.libraries.rows, architecture = sys.architecture, root = root,
		socket = socket, random = random, unix_time = os.time, now_ms = now, log = function(message) io.stderr:write(message, "\n") end })
	local keeper = assert(open_helped(directory .. "/things"))
	local store, title = keeper.person, titles()
	local function median(times, f)
		local all = {}
		for i = 1, times do
			local before = now()
			f(i)
			all[i] = now() - before
		end
		table.sort(all)
		return ("%.3f ms, slowest %.1f"):format(all[math.ceil(times / 2)], all[times])
	end
	-- What a window does when nothing else is to be done -> how long all took, and the longest that it couldn't have answered.
	local function finish(until_done)
		local from, longest = now(), 0
		local looking = not until_done and assert(library.require("things.kept").open({ library = sys.libraries.rows, memory = sys.memory, path = directory .. "/things",
			random = random, clock = os.time }))
		local asked = 0
		local function is_done()
			-- The other process may have been writing.
			if keeper.waiting() > 0 then return false end
			if until_done then return until_done() end
			if now() - asked < 100 then return false end
			asked = now()
			return #looking:unread(0, 1) == 0 and #looking:unsorted() == 0
		end
		while not is_done() do
			local before = now()
			socket.wait(0)
			longest = math.max(longest, now() - before)
		end
		if looking then looking:close() end
		return ("%.0f ms, in pieces of at most %.1f"):format(now() - from, longest)
	end
	-- How long it takes until a list is there, and until it's all of it.
	local function show(query)
		local before = now()
		local list = store.find(query)
		local first = list.count()
		local at_once = now() - before
		local was_done = list.is_done()
		local rest = was_done and "all of it" or first .. " of them, all after " .. finish(list.is_done)
		return ("%d: %.1f ms for %s"):format(list.count(), at_once, rest), list
	end
	local function name(i) return "thing " .. i end
	local function any() return store.named(name(math.random(count))) end
	local function size(name)
		local file = io.open(directory .. "/" .. name, "rb")
		local bytes = file and file:seek("end") or 0
		if file then file:close() end
		return bytes / 1e6
	end
	local tags, log = {}, 0
	for i = 1, 300 do tags[i] = store.named("tag " .. i) end
	local before, slowest = now(), 0
	store.change({ "tags" }, function() for i, tag in ipairs(tags) do tag.set("kind", "tag") tag.set("title", "Tag " .. i) end end)
	while keeper.waiting() > 0 do socket.wait(-1) end
	for from = 1, count, 1000 do
		local start = now()
		store.change({ "bring in" }, function()
			for i = from, math.min(from + 999, count) do
				local thing = store.named(name(i))
				thing.set("kind", "song")
				thing.set("title", title(i))
				thing.set("seconds", i % 600)
				thing.set_link("artist", tags[i % 100 + 1])
				thing.add("tags", tags[i % 300 + 1], "a")
				thing.add("tags", tags[i % 7 + 1], "b")
			end
		end)
		-- Who brings in much waits until it's stored, or all of it would have to wait in memory.
		while keeper.waiting() > 0 do socket.wait(-1) end
		slowest = math.max(slowest, now() - start)
		log = math.max(log, size("things-wal"))
		-- It would fill the disk.
		assert(log < 700, "the log grows without an end")
	end
	print(("%d things brought in, a thousand in each change: %.0f s, the slowest change %.0f ms, the log at most %.0f MB"):format(count, (now() - before) / 1e3, slowest, log))
	assert(keeper.close() == 0, "changes are lost")
	local without = size("things")
	keeper = assert(open_helped(directory .. "/things"))
	store = keeper.person
	print("words, before any is in the index: " .. show({ kind = "song", words = "garden" }))
	print("all words into the index: " .. finish())
	assert(keeper.close() == 0, "changes are lost")
	print(("on disk: %.0f MB, %.0f of them for words"):format(size("things"), size("things") - without))
	collectgarbage() collectgarbage()
	before = now()
	keeper = assert(open_helped(directory .. "/things"))
	store = keeper.person
	print(("opening: %.1f ms"):format(now() - before))
	print("one thing with six fields: " .. median(3000, function()
		local thing = any()
		return thing.text("title"), thing.number("seconds"), thing.text("kind"), thing.link("artist"), thing.links("tags"), thing.is_gone()
	end))
	local shown, songs = show({ kind = "song" })
	print("all by title, the first time, " .. shown)
	print("50 from any place of it, with title and length: " .. median(300, function()
		local at = math.random(count - 50)
		for i = at, at + 49 do
			local thing = store.thing(songs.key_at(i))
			local _ = thing.text("title"), thing.number("seconds")
		end
	end))
	print("those with a tag, " .. (show({ kind = "song", links = { tags = tags[50].id } })))
	for _, words in ipairs({ "s", "st", "sto", "store", "the store", "剣", "時間", "かき", "e", "zq", "arde" }) do print("words “" .. words .. "”, " .. (show({ kind = "song", words = words }))) end
	print("one change of a title: " .. median(300, function(i)
		local thing = any()
		store.change({ "rename “", thing.before("title"), "”" }, function() thing.set("title", "Another title " .. i) end)
	end))
	print("the same, with the list after it: " .. median(300, function(i)
		local thing = any()
		store.change({ "rename" }, function() thing.set("title", "Yet another title " .. i) end)
		assert(songs.key_at(songs.index_of(thing.id)) == thing.id)
	end))
	print("the words of these 600 changes: " .. finish())
	print("by a field that it was never sorted by, " .. (show({ kind = "song", order = "seconds" })))
	local moment = store.moment(math.huge)
	store.change({ "x" }, function() any().set("title", "Now") end)
	before = now()
	local past = store.at(moment - 100).find({ kind = "song" })
	local first = now()
	past.count()
	first = now() - first
	print(("as it was 100 changes ago: %.1f ms, all after %s"):format(first, finish(past.is_done)))
	collectgarbage() collectgarbage()
	for line in io.lines("/proc/self/status") do
		local resident = line:match("^VmRSS:%s+(%d+)")
		if resident then print(("memory: %.0f MB, of which Lua's: %.0f"):format(resident / 1024, collectgarbage("count") / 1024)) end
	end
	assert(keeper.close() == 0, "changes are lost")
end

local what = arg[1]
if what == "write" then
	write(arg[2], arg[3])
elseif what == "cuts" then
	cuts(arg[2], tonumber(arg[3]), tonumber(arg[4]))
elseif what == "other" then
	other(arg[2], arg[3], tonumber(arg[4]))
elseif what == "large" then
	large(arg[2], tonumber(arg[3]))
end
