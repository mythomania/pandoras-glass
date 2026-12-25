-- A store with the process that helps it (linux.stores, things.helping).
local support = ...
local eq, memory, c = support.eq, support.memory, support.libc
local log = {}
local function logs(text) log[#log + 1] = text end
local sockets = support.connections(logs)
local process = require("linux.processes")(c)

local count = 0
local function random(n)
	count = count + 1
	return (("%016d"):format(count):rep(math.ceil(n / 16))):sub(1, n)
end

local open = require("linux.stores")({ c = c, memory = memory, library = support.rows, architecture = support.architecture, root = support.root, socket = sockets, files = support.files,
	random = random, unix_time = process.unix_time, now_ms = support.now_ms, log = logs })

local function wait_for(is_done, why)
	local give_up = support.now_ms() + 30000
	while not is_done() do
		assert(support.now_ms() < give_up, why or "nothing happens")
		sockets.wait(20)
	end
end

-- The processes that this one started and that are there.
local function helpers()
	local list = {}
	for id in (support.files.read_file(("/proc/%d/task/%d/children"):format(c.getpid(), c.getpid())) or ""):gmatch("%d+") do list[#list + 1] = tonumber(id) end
	return list
end

local function with_store(f)
	local directory, before = support.directory(), {}
	for _, id in ipairs(helpers()) do before[id] = true end
	log = {}
	local keeper = assert(open(directory.path .. "/things"))
	local ok, why = pcall(f, keeper.person, keeper, directory.path .. "/things")
	local own = {}
	for _, id in ipairs(helpers()) do if not before[id] then own[#own + 1] = id end end
	keeper.close()
	-- It still has files there.
	for _, id in ipairs(own) do wait_for(function() return not c.kill(id, 0) end, "the other process doesn't end") end
	directory.remove()
	if not ok then error(why, 0) end
end

-- The other process can be writing at any time, and then a change waits its turn.
local function change(store, keeper, f)
	local why = nil
	store.change({ "x" }, f, function(trouble) why = trouble end)
	wait_for(function() return keeper.waiting() == 0 end, "its turn never comes")
	if why then error(why, 0) end
end

local T = {}

function T.words_are_read_and_things_sorted_by_another_process()
	with_store(function(store, keeper, path)
		local things = {}
		change(store, keeper, function()
			for i = 1, 3000 do
				things[i] = store.new()
				things[i].set("kind", "song") things[i].set("title", "Song " .. i) things[i].set("size", 3000 - i)
			end
		end)
		local list = store.find({ kind = "song", order = "size" })
		eq(list.is_done(), false)
		wait_for(list.is_done)
		eq(list.count(), 3000) eq(list.key_at(1), things[3000].id)
		-- Seen with another connection, as this one does nothing for it.
		local kept = assert(require("things.kept").open({ library = support.rows, memory = memory, path = path, random = random, clock = process.unix_time }))
		wait_for(function() return #kept:unread(0, 1) == 0 end)
		kept:close()
		local found = store.find({ words = "song 2999" })
		wait_for(found.is_done)
		eq(found.count(), 1)
		eq(#log, 0, log[1])
	end)
end

-- Those that come while it's at the ones before, too.
function T.every_change_is_heard_of_by_the_other_process()
	with_store(function(store, keeper, path)
		local kept = assert(require("things.kept").open({ library = support.rows, memory = memory, path = path, random = random, clock = process.unix_time }))
		for round = 1, 20 do
			for i = 1, 5 do
				change(store, keeper, function() store.new().set("title", round .. " " .. i) end)
				sockets.wait(i)
			end
			wait_for(function() return #kept:unread(0, 1) == 0 end, "it wasn't told")
		end
		kept:close()
	end)
end

function T.things_are_sorted_though_nothing_else_is_to_be_done()
	with_store(function(store, keeper, path)
		local kept = assert(require("things.kept").open({ library = support.rows, memory = memory, path = path, random = random, clock = process.unix_time }))
		change(store, keeper, function() for i = 1, 3000 do local thing = store.new() thing.set("kind", "song") thing.set("size", 3000 - i) end end)
		wait_for(function() return #kept:unread(0, 1) == 0 end)
		kept:close()
		local list = store.find({ kind = "song", order = "size" })
		wait_for(list.is_done, "it's never sorted")
		eq(store.thing(list.key_at(1)).number("size"), 0)
	end)
end

-- So few that they are sorted before anybody could say that they aren't.
function T.a_few_things_are_sorted_as_well()
	for count = 1, 60, 6 do
		with_store(function(store, keeper)
			change(store, keeper, function() for i = 1, count do local thing = store.new() thing.set("kind", "song") thing.set("size", -i) end end)
			local list = store.find({ kind = "song", order = "size" })
			wait_for(list.is_done, "it's never sorted")
			eq(list.count(), count) eq(store.thing(list.key_at(1)).number("size"), -count)
		end)
	end
end

function T.settling_is_told_later()
	with_store(function(store, keeper)
		local settled = 0
		for i = 1, 3 do
			change(store, keeper, function() store.new().set("a", i) end)
			eq(keeper.settle(function() settled = settled + 1 end), false)
		end
		eq(settled, 0)
		wait_for(function() return settled == 3 end)
	end)
end

-- As when somebody brings in very much at once elsewhere.
function T.nothing_stands_still_while_another_process_writes()
	with_store(function(store, keeper, path)
		local thing = store.new()
		change(store, keeper, function() thing.set("title", "One") end)
		local other = assert(require("things.rows").open(support.rows, memory, path))
		local ended = false
		local writes = other:change(function()
			local before = support.now_ms()
			eq(store.change({ "x" }, function() thing.set("title", "Two") end, function() ended = true end), false)
			assert(support.now_ms() - before < 1000)
			local until_, turns = support.now_ms() + 300, 0
			while support.now_ms() < until_ do
				sockets.wait(5)
				turns = turns + 1
				eq(thing.text("title"), "One")
			end
			-- It waits between the times it tries.
			assert(turns < 150, turns) assert(turns > 20, turns)
		end)
		eq(writes, true) eq(ended, false)
		wait_for(function() return ended end)
		eq(thing.text("title"), "Two") eq(keeper.waiting(), 0)
		other:close()
	end)
end

-- Not even a moment is left to the other process.
function T.the_log_stays_small_however_much_is_written()
	with_store(function(store, _, path)
		local thing, largest = store.new(), 0
		for i = 1, 400 do
			local parts = {}
			for k = 1, 20000 do parts[k] = (i * 7919 + k * 104729) % 1000003 .. "" end
			store.change({ "x" }, function() thing.set("text", table.concat(parts, " ")) end)
			largest = math.max(largest, assert(support.files.stat(path .. "-wal")).size)
		end
		assert(largest < 100e6, largest)
	end)
end

-- A file with bytes that aren't the same anywhere, of some MB.
local function large_file(path)
	local parts = {}
	for i = 1, 60000 do parts[i] = ("%d a line of a large file, \0\255 and more of it\n"):format(i * 7919) end
	local text = table.concat(parts)
	assert(support.files.replace_file(path, text))
	return text
end

function T.a_large_file_is_taken_in_by_another_process()
	with_store(function(store, keeper, path)
		local from = path .. " a film: with\nan odd name"
		local text = large_file(from)
		local thing, content, why = store.new(), nil, nil
		keeper.take_in(from, function(one) content = one end)
		keeper.take_in(from .. " that isn't there", function(one, reason) assert(not one) why = reason end)
		-- Something else goes on meanwhile.
		change(store, keeper, function() thing.set("title", "Film") end)
		wait_for(function() return why ~= nil end)
		eq(keeper.taking(), 0)
		change(store, keeper, function() thing.set_content("film", content) end)
		eq(support.files.read_file(keeper.path_of(thing.content("film"))) == text, true)
		eq(thing.content("film").read(#text - 4, 10), text:sub(-4))
		-- And from bytes that come in pieces.
		local incoming, other = assert(store.receive()), nil
		for at = 1, #text, 500000 do assert(incoming.write(text:sub(at, at + 499999))) end
		incoming.finish(function(one) other = one end)
		wait_for(function() return other ~= nil end)
		eq(other.hash, content.hash)
		eq(#support.files.list(path .. "-contents"), 1)
		eq(#log, 0, log[1])
	end)
end

function T.a_file_comes_in_though_the_other_process_ends()
	with_store(function(store, keeper, path)
		local text, own, got = large_file(path .. ".film"), helpers(), {}
		for i = 1, 3 do keeper.take_in(path .. ".film", function(one, why) got[i] = one or why end) end
		wait_for(function() return got[1] ~= nil end)
		for _, id in ipairs(own) do c.kill(id, c.SIGKILL) end
		wait_for(function() return got[3] ~= nil end)
		for i = 1, 3 do eq(support.files.read_file(keeper.path_of(got[i])) == text, true) end
		eq(keeper.taking(), 0) eq(store.moment(math.huge), 0)
	end)
end

function T.messages_are_whole_however_they_are_cut()
	local messages = require("things.messages")
	local list, sent = { "t", "", "c\0/a:7:b", ("x"):rep(1000), "3:abc" }, ""
	for _, one in ipairs(list) do sent = sent .. messages.framed(one) end
	for size = 1, 40 do
		local read, got = messages.reader(), {}
		for at = 1, #sent, size do for _, one in ipairs(read(sent:sub(at, at + size - 1))) do got[#got + 1] = one end end
		eq(#got, #list)
		for i, one in ipairs(list) do eq(got[i], one) end
	end
end

-- Whatever ends the other process, this one does its work, and what waited for it is told.
function T.without_the_other_process_all_goes_on()
	with_store(function(store, keeper)
		local before = helpers()
		assert(#before >= 1)
		local settled = false
		change(store, keeper, function() for i = 1, 500 do local thing = store.new() thing.set("title", "Thing " .. i) thing.set("size", i) end end)
		for _, id in ipairs(before) do c.kill(id, c.SIGKILL) end
		keeper.settle(function() settled = true end)
		local list = store.find({ order = "size", words = "thing 49" })
		wait_for(function() return settled and list.is_done() end)
		eq(list.count(), 11)
		wait_for(function() return log[1] end) assert(log[1]:find("has ended", 1, true))
	end)
end

function T.the_other_process_ends_with_the_store()
	local before, own = {}, nil
	for _, id in ipairs(helpers()) do before[id] = true end
	with_store(function()
		for _, id in ipairs(helpers()) do if not before[id] then own = id end end
	end)
	assert(own, "there is none")
	wait_for(function() return not c.kill(own, 0) end, "it's still there")
end

return T
