-- What the tests of the store do in a process of their own:
--
--   bin/luajit tests/store/run.lua write <directory> [off, unsettled, file or directory]
--     600 changes in a new store there, some with a picture. With recorder.so (LD_PRELOAD), <directory>/trace says what was written.
--     Mistakes: off: it never waits for the disk; unsettled: `settle` doesn't; file, directory: what is kept as a file doesn't wait for it
--     or for its name
--   bin/luajit tests/store/run.lua cuts <directory> <count> <seed>
--     cuts the power at so many moments of that, looks at what is left each time, and prints how often something was wrong
--   bin/luajit tests/store/run.lua other <directory> <name> <count>: so many changes to a store that others have open
--   bin/luajit tests/store/run.lua large <directory> <count>: a store with so many things, how long it takes, and how long a window would stand still
--   bin/luajit tests/store/run.lua pages <directory> <count> <MB>: the same for pages with parts, and for a file of that size
--   bin/luajit tests/store/run.lua many <directory> <count>: that many songs deleted in one change, taken back and deleted again
local ffi = require("ffi")
local root = (arg[0]:match("^(.*)/[^/]*$") or ".") .. "/../.."
local library = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
library.install()
local sys = dofile(root .. "/lua/linux.lua")({ root = root, libraries = { "rows" }, only_c = true })
local stores = library.require("things.store")
local contents = library.require("things.contents")
local rows = library.require("things.rows")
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
	return stores.open({ contents = contents.open({ files = files_used or files, memory = sys.memory, directory = path .. "-contents", random = random, clock = os.time }),
		 library = rows_library or sys.libraries.rows, memory = sys.memory, path = path, random = random, clock = os.time, now_ms = now,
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
	if mistake == "directory" then files_used.sync_dir = function() return true end end
	if mistake == "file" then
		files_used.open = function(path)
			local file, why = files.open(path)
			if not file then return nil, why end
			return { fill = function(_, room) return file:fill(room) end, sync = function() return true end, close = function() file:close() end }
		end
	end
	local real = sys.libraries.rows
	local used = setmetatable({ rows_do = function(db, sql)
		if mistake == "off" and sql:find("synchronous") or mistake == "unsettled" and sql:find("synchronous = full") then return 0 end
		local result, why = real.rows_do(db, sql)
		if mistake == "off" and sql:find("journal_mode") then real.rows_do(db, "pragma synchronous = off") end
		-- So little memory that a large change is written to the log long before it's done.
		if sql:find("journal_mode") then real.rows_do(db, "pragma cache_size = 20") end
		return result, why
	end }, { __index = real })
	local keeper = assert(open(directory .. "/things", used, files_used))
	keeper.settle(function() end)
	ffi.C.mark(1, 0)
	ffi.C.mark(2, 0)
	local store, text = keeper.person, ""
	for n = 1, CHANGES do
		text = text_after(text, n)
		local thing, book, content = store.named("thing " .. n % THINGS), store.named("book"), nil
		if n % PICTURES == 0 then
			local incoming, trouble = assert(store.receive()), nil
			assert(incoming.write(picture(n)))
			incoming.finish(function(one, why) content, trouble = one, why end)
			while not content do
				assert(not trouble, trouble)
				keeper.work(1)
			end
		end
		local is_large, is_ended, trouble = n % LARGE == 0, false, nil
		stores.AMOUNTS.change_ms = is_large and 0 or math.huge
		local is_done = store.change({ "change " .. n .. ": ", thing.after("title") }, function()
			thing.set("title", "Title " .. n)
			thing.set("kind", "thing")
			thing.add("tags", store.named("tag " .. n), "a")
			book.set("text", text)
			if content then book.set_content("image", content) end
			for i = 1, is_large and CROWD or 0 do
				local one = store.named("crowd " .. i)
				one.set("kind", "crowd")
				one.set("count", n)
			end
		end, function(why) is_ended, trouble = true, why end)
		assert(is_done == not is_large)
		while is_large and not is_ended do
			keeper.work(0)
			assert(is_ended or (store.named("crowd 1").number("count") or 0) == n - LARGE, "half a change can be seen")
		end
		assert(not trouble, trouble)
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
			for i = PICTURES, n, PICTURES do
				local content = assert(book.at(i).content("image"), "half a change: a picture")
				assert(content.read(0, 2 ^ 21) == picture(i), "a picture is damaged or missing")
			end
			local large = n - n % LARGE
			assert(store.find({ kind = "crowd" }).count() == (large > 0 and CROWD or 0), "half a large change: the list")
			for i = 1, large > 0 and CROWD or 0 do assert(store.named("crowd " .. i).number("count") == large, "half a large change") end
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

-- A store as a program has it, and how long things take in it: { keeper, open() -> keeper, wait(), median, finish, show, memory(id) }. wait():
-- until all that was changed is stored. finish(until_done), show(query): below. memory: what a process holds, in MB
local function measuring(directory)
	io.stdout:setvbuf("line")
	math.randomseed(1)
	-- picture(): what the window does for each picture, if anything
	local M = { picture = nil }
	-- As a program has it: with a process that helps.
	local socket = library.require("linux.sockets")(sys.c, sys.memory, function(message) io.stderr:write(message, "\n") end)
	local open_helped = library.require("things.keepers")({ start = library.require("linux.companions").new({ c = sys.c, memory = sys.memory, architecture = sys.architecture, root = root, socket = socket, now_ms = now }).start,
		memory = sys.memory, library = sys.libraries.rows, wake = socket.wake, files = files, random = random, unix_time = os.time, now_ms = now, log = function(message) io.stderr:write(message, "\n") end })
	function M.open()
		M.keeper = assert(open_helped(directory .. "/things"))
		return M.keeper
	end
	function M.wait() while M.keeper.waiting() > 0 do socket.wait(-1) end end
	function M.median(times, f)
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
	function M.finish(until_done)
		local from, longest = now(), 0
		local looking = not until_done and assert(library.require("things.kept").open({ library = sys.libraries.rows, memory = sys.memory, path = directory .. "/things",
			random = random, clock = os.time, now_ms = now }))
		local asked = 0
		local function is_done()
			-- The other process may have been writing.
			if M.keeper.waiting() > 0 then return false end
			if until_done then return until_done() end
			if now() - asked < 100 then return false end
			asked = now()
			return #looking:unread(0, 1) == 0 and #looking:unsorted() == 0
		end
		local shown = 0
		while not is_done() do
			local before = now()
			if M.picture and before - shown > 16 then
				shown = before
				M.picture()
			end
			socket.wait(0)
			longest = math.max(longest, now() - before)
		end
		if looking then looking:close() end
		return ("%.0f ms, in pieces of at most %.1f"):format(now() - from, longest)
	end
	-- How long it takes until a list is there, and until it's all of it.
	function M.show(query)
		local before = now()
		local list = M.keeper.person.find(query)
		local first = list.count()
		local at_once = now() - before
		local was_done = list.is_done()
		local rest = was_done and "all of it" or first .. " of them, all after " .. M.finish(list.is_done)
		return ("%d: %.1f ms for %s"):format(list.count(), at_once, rest), list
	end
	function M.memory(id)
		for line in io.lines("/proc/" .. (id or "self") .. "/status") do
			local resident = line:match("^VmRSS:%s+(%d+)")
			if resident then return resident / 1024 end
		end
	end
	return M
end

local function large(directory, count)
	local M = measuring(directory)
	local median, finish, show, title = M.median, M.finish, M.show, titles()
	local keeper = M.open()
	local store = keeper.person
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
	M.wait()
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
		M.wait()
		slowest = math.max(slowest, now() - start)
		log = math.max(log, size("things-wal"))
		-- It would fill the disk.
		assert(log < 700, "the log grows without an end")
	end
	print(("%d things brought in, a thousand in each change: %.0f s, the slowest change %.0f ms, the log at most %.0f MB"):format(count, (now() - before) / 1e3, slowest, log))
	assert(keeper.close() == 0, "changes are lost")
	local without = size("things")
	keeper = M.open()
	store = keeper.person
	print("words, before any is in the index: " .. show({ kind = "song", words = "garden" }))
	print("all words into the index: " .. finish())
	assert(keeper.close() == 0, "changes are lost")
	print(("on disk: %.0f MB, %.0f of them for words"):format(size("things"), size("things") - without))
	collectgarbage() collectgarbage()
	before = now()
	keeper = M.open()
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
	print(("memory: %.0f MB, of which Lua's: %.0f"):format(M.memory(), collectgarbage("count") / 1024))
	assert(keeper.close() == 0, "changes are lost")
end

-- Pages with marks for who is on them and lines of dialogue, of which a person corrected some, and a file of so many MB.
local MARKS, LINES, CHARACTERS = 3, 5, 500
local function pages(directory, count, megabytes)
	local M = measuring(directory)
	local median, finish, show, title = M.median, M.finish, M.show, titles()
	local places = library.require("things.places")
	local keeper = M.open()
	local store, characters, before = keeper.person, {}, now()
	for i = 1, CHARACTERS do characters[i] = store.named("character " .. i) end
	store.change({ "entries" }, function() for i, one in ipairs(characters) do one.set("kind", "entry") one.set("title", "Character " .. i) end end)
	M.wait()
	local function page(i) return store.named("page " .. i) end
	local EACH = 100
	for from = 1, count, EACH do
		store.change({ "bring in" }, function()
			for i = from, math.min(from + EACH - 1, count) do
				local own = page(i)
				own.set("kind", "page") own.set("title", "Page " .. i)
				for k = 1, MARKS + LINES do
					local part = store.named("page " .. i .. " " .. k)
					part.set_link("of", own) part.set("where", places.area("image", { x = 100 * k, y = 10, width = 80, height = 200 }))
					if k <= MARKS then
						part.set("kind", "mark") part.add("shows", characters[(i * 7 + k * k * 31) % CHARACTERS + 1], "a")
					else
						part.set("kind", "line") part.set("text", title(i * 8 + k) .. (i % 1000 == 1 and k == 5 and " zanzibar" or ""))
					end
				end
			end
		end)
		M.wait()
	end
	print(("%d pages with %d parts each: %.0f s"):format(count, MARKS + LINES, (now() - before) / 1e3))
	print("all words into the index: " .. finish())
	assert(keeper.close() == 0, "changes are lost")
	collectgarbage() collectgarbage()
	before = now()
	keeper = M.open()
	store = keeper.person
	print(("opening: %.1f ms"):format(now() - before))
	print("all pages, " .. (show({ kind = "page" })))
	local function with(query) query.kind, query.with_parts = "page", true return query end
	print("by who is on it, " .. (show(with({ links = { shows = characters[8].id } }))))
	print("by two who are on it, " .. (show(with({ links = { shows = { characters[(7 + 31) % CHARACTERS + 1].id, characters[(7 + 124) % CHARACTERS + 1].id } } }))))
	for _, words in ipairs({ "zanzibar", "store", "時間", "剣", "e" }) do print("by “" .. words .. "” in the dialogue, " .. (show(with({ words = words })))) end
	print("by both, " .. (show(with({ words = "store", links = { shows = characters[8].id } }))))
	local _, shown = show(with({ words = "corrected" }))
	print("a line corrected, with the list of pages that have the word: " .. median(200, function(i)
		local own = page(math.random(count))
		store.change({ "correct" }, function() own.parts()[MARKS + 1].set("text", "corrected " .. i) end)
		assert(shown.count() > 0)
	end))
	print("all parts of a page, with what they say: " .. median(300, function()
		for _, part in ipairs(page(math.random(count)).parts()) do local _ = part.text("where"), part.text("text"), part.links("shows") end
	end))
	print("a page deleted: " .. median(100, function(i) store.change({ "x" }, function() page(i).delete() end) end))
	print("and taken back: " .. median(100, function(i) store.change({ "x" }, function() page(i).restore() end) end))
	collectgarbage() collectgarbage()
	print(("memory: %.0f MB, of which Lua's: %.0f"):format(M.memory(), collectgarbage("count") / 1024))
	-- A file that nobody could hold in memory, but for the size of it.
	local file, piece = assert(io.open(directory .. "/film", "wb")), random(2 ^ 20)
	for i = 1, megabytes do file:write(("%08d"):format(i), piece:sub(9)) end
	file:close()
	local held, content = M.memory(), nil
	keeper.take_in(directory .. "/film", function(one, why) content = assert(one, why) end)
	local most, helper = 0, io.open(("/proc/self/task/%d/children"):format(sys.c.getpid())):read("*a"):match("%d+")
	print(("a file of %d MB is in: "):format(megabytes) .. finish(function()
		most = math.max(most, M.memory(helper))
		return content ~= nil
	end) .. (", with %.0f MB more here, and %.0f in the other process"):format(M.memory() - held, most))
	os.remove(directory .. "/film")
	store.change({ "x" }, function() page(1).set_content("film", content) end)
	print("64 KB from any place of it: " .. median(300, function() assert(#page(1).content("film").read(math.random(0, megabytes - 1) * 2 ^ 20, 65536) == 65536) end))
	print("100 pictures of 1 MB, one after the other: " .. (function()
		local slowest, from = 0, now()
		for i = 1, 100 do
			local got
			local incoming = assert(store.receive())
			local start = now()
			incoming.write(piece:sub(1, -9) .. ("%08d"):format(i))
			slowest = math.max(slowest, now() - start)
			incoming.finish(function(one, why) got = assert(one, why) end)
			finish(function() return got end)
		end
		return ("%.0f ms, the slowest writing %.1f"):format(now() - from, slowest)
	end)())
	assert(keeper.close() == 0, "changes are lost")
end

local what = arg[1]
-- One change to all of many things, while a window goes on showing them.
local function many(directory, count)
	local M = measuring(directory)
	local title = titles()
	local keeper = M.open()
	local person, program = keeper.person, keeper.for_program({ program = "songs", version = "1" })
	for from = 1, count, 100 do
		program.change({ "bring in" }, function()
			local artist = program.named("artist " .. math.random(300))
			artist.set("kind", "artist") artist.set("title", "Artist")
			for i = from, math.min(from + 99, count) do
				local song = program.named("song " .. i)
				song.set("kind", "song") song.set("title", title(i)) song.set_link("artist", artist) song.set("seconds", i % 600)
			end
		end)
		M.wait()
	end
	print("the words into the index: " .. M.finish())
	local before = now()
	local list = person.find({ kind = "song" })
	while not list.is_done() do M.finish(list.is_done) end
	local ids = list.ids()
	print(("the ids of %d: %.0f ms"):format(#ids, now() - before))
	assert(#ids == count)
	local place = person.doing("a window")
	-- expected: how many the list has until it's done. begin(ended) -> whether it's done already
	local function measure(what, expected, after, begin)
		local from, is_ended, trouble, shown = now(), false, nil, {}
		local is_done = begin(function(why) is_ended, trouble = true, why end)
		local at_once = now() - from
		local renamed, was_renamed = person.named("artist 1"), nil
		if not is_done then person.change({ "rename" }, function() renamed.set("title", what) end, function() was_renamed = now() end) end
		M.picture = function()
			local start = now()
			if not is_ended then assert(list.count() == expected, "half a change can be seen") end
			for i = 1, math.min(50, list.count()) do person.thing(list.key_at(i)).text("title") end
			shown[#shown + 1] = now() - start
		end
		local took = is_done and "" or M.finish(function() return is_ended and was_renamed end)
		assert(not trouble, trouble)
		local stored = now()
		while list.count() ~= after or not list.is_done() do M.finish(list.is_done) end
		local slowest = 0
		M.picture = nil
		for _, one in ipairs(shown) do slowest = math.max(slowest, one) end
		print(("%s: %.0f ms at once, then %s; the list after it %.0f ms; %d pictures, the slowest %.1f ms"):format(what, at_once, took, now() - stored, #shown, slowest))
	end
	measure("deleting them", count, 0, function(ended)
		return place.change({ "delete" }, function()
			for _, id in ipairs(ids) do
				local song = person.thing(id)
				if song and song.text("kind") == "song" and not song.is_gone() then song.delete() end
			end
		end, ended)
	end)
	for _ = 1, 2 do
		measure("taking it back", 0, count, function(ended) return place.step(false, ended) ~= nil end)
		measure("doing it again", count, 0, function(ended) return place.step(true, ended) ~= nil end)
	end
	assert(#person.log(nil, 20) >= 6 and keeper.close() == 0, "changes are lost")
	print(("memory: %.0f MB"):format(M.memory()))
end

if what == "write" then

	write(arg[2], arg[3])
elseif what == "cuts" then
	cuts(arg[2], tonumber(arg[3]), tonumber(arg[4]))
elseif what == "other" then
	other(arg[2], arg[3], tonumber(arg[4]))
elseif what == "many" then
	many(arg[2], tonumber(arg[3]))
elseif what == "large" then
	large(arg[2], tonumber(arg[3]))
elseif what == "pages" then
	pages(arg[2], tonumber(arg[3]), tonumber(arg[4]))
end
