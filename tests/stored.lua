-- The songs of example.stored_songs in a store of their own for one test, in files that it takes away itself.
--
-- stored(support, count, log) -> { start() -> now, now(), cut(), remove(), id(i), path, files() }
--   start: as if the program was started: own, source, opened, keeper, saved, records, keep(out), work(): until all is done, also a large change, unless something else is writing;
--     tick(ms): time goes on; close(): the program ends. cut(files): the next start finds the files as they are now, as after "kill",
--     or as files() gave them some time, as after a power cut
local c_rows = require("c.rows")
local handings = require("example.song_handing")
local line_records = require("example.line_records")
local lines = require("web.line")
local memories = require("bind.memory")
local owns = require("example.own")
local song_opened = require("example.song_opened")
local songs_of = require("example.stored_songs")
local stores = require("things.store")

-- By the end of the name of each file, what is in it
--: Files = Map(String, String)
--: Directory = { path = String, read = Function({ String }, { String }), write = Function({ String, String }, {}), remove = Function({}, {}) }
--: Log = Function({ String }, {})
--: Support = { rows = c_rows.Library, memory = memories.Memory, now_ms = Function({}, { Number }), directory = Function({}, { Directory }), ui_texts = owns.Texts, run = Function({ Number, String, String, String, String, String }, { Boolean, String }) }
--: Running = { own = owns.Own, keeper = stores.Keeper, source = handings.Source, records = lines.Records, opened = handings.Opened, saved = Optional(song_opened.Windows),
--:     bring = Function({}, { Boolean }), keep = Function({ song_opened.Windows }, {}), work = Function({}, {}), tick = Function({ Number }, {}), close = Function({}, { Number }) }
--: Stored = { path = String, start = Function({}, { Running }), now = Function({}, { Running }), files = Function({}, { Files }), cut = Function({ Optional(Files) }, {}), remove = Function({}, {}), id = Function({ Number }, { String }) }

local NAMES = { "", "-wal" }
local filled = {}
--: is(filled, Map(Number, String))

-- closed(): called when it's closed
local function starts(support, path, count, log, closed)
	--: is(support, Support)
	--: is(path, String)
	--: is(count, Number)
	--: is(log, Log)
	--: is(closed, Function({}, {}))
	local time, passed, made, wakes, date = 0, 0, 0, {}, 0
	--: is(wakes, Map(Function({}, {}), Number))
	local options = { library = support.rows, memory = support.memory, path = path, random = function(bytes)
			--: is(bytes, Number)
			made = made + 1
			return (("%08d"):format(made) .. ("%016.0f"):format(support.now_ms() * 1000)):rep(4):sub(1, bytes)
		end, clock = function()
			date = date + 1
			return date
		end, now_ms = function()
			-- Not by the clock of this machine, so that nothing depends on how fast it is.
			passed = passed + 0.05
			return passed
		end, log = log }
	--: is(options, stores.Options)
	local keeper, why = stores.open(options)
	if not keeper then error(why or "", 0) end
	local own = owns.new({ keeper = keeper, name = "songs", now_ms = function() return time end, wake = function(f, at) wakes[f] = at end, log = log, ui = support.ui_texts })
	local records = line_records.new(own)
	local songs = songs_of.new(own, count)
	local all = { own = own, keeper = keeper, source = songs:source(), records = records, opened = song_opened.new(own), saved = song_opened.windows(own),
		bring = function() return songs:work(1e9) end, keep = function(out) song_opened.keep_windows(own, out) end, work = function()
			local times = 0
			while true do
				local more = keeper.work(5)
				local count, wrote = keeper.waiting()
				-- Another process is writing.
				if not more or count > 0 and not wrote then break end
				times = times + 1
				assert(times < 1e5, "it never ends")
			end
		end, tick = function(ms)
			time = time + ms
			local due = {}
			--: is(due, List(Function({}, {})))
			for f, at in pairs(wakes) do if at <= time then due[#due + 1] = f end end
			for _, f in ipairs(due) do
				wakes[f] = nil
				f()
			end
		end, close = function()
			closed()
			own:close()
			return keeper.close()
		end }
	--: is(all, Running)
	return all
end
--: is_function(starts, { Support, String, Number, Log, Function({}, {}) }, { Running })

local function new(support, count, log)
	--: is(support, Support)
	--: is(count, Number)
	--: is(log, Optional(Log))
	local told = log or function(message) error(message, 0) end
	--: is(told, Log)
	local directory = support.directory()
	local path, first, running = directory.path .. "/songs", filled[count], nil
	--: is(running, Optional(Running))
	if first then
		directory.write("songs", first)
	else
		-- Each file with so many is made once.
		local one = starts(support, path, count, told, function() end)
		while one.bring() do one.work() end
		one.work()
		one.close()
		filled[count] = directory.read("songs")
	end
	local function files()
		local found = {}
		--: is(found, Files)
		for _, name in ipairs(NAMES) do found[name] = attempt(function() return directory.read("songs" .. name) end) end
		return found
	end
	--: is_function(files, {}, { Files })
	local function now()
		if not running then error("it doesn't run", 0) end
		return running
	end
	--: is_function(now, {}, { Running })
	local all = {
		path = path,
		start = function()
			local one = starts(support, path, count, told, function() running = nil end)
			running = one
			return one
		end,
		files = files,
		cut = function(some)
			local found = some or files()
			if running then running.close() end
			support.run(5, "rm", "-f", path, path .. "-wal", path .. "-shm")
			for name, bytes in pairs(found) do directory.write("songs" .. name, bytes) end
		end,
		remove = function()
			attempt(function()
				if running then running.close() end
				return true
			end)
			directory.remove()
		end,
		now = now,
		id = function(i) return songs_of.id(now().own, i) end,
	}
	--: is(all, Stored)
	return all
end
--: is_function(new, { Support, Number, Optional(Log) }, { Stored })

return { new = new }
