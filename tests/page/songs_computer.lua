-- The program with the songs (examples/songs.lua), its store and its line, for a test that has its own clock and network.
--
-- make, say, load_example, with_files -> obey(command), finish(). make: what page/build made of example.song_handed. with_files():
-- what tests/stored.lua needs. say(...), and the commands of a network: as in computer.lua.
--   "rename PLACE ID TITLE", "delete PLACE ID…", "undo PLACE", "redo PLACE": somebody at the computer does it
--   "stop": the program ends and is started again; "cut K": the same, but the power went, so the K-th last of the changes of the last second is
--     the last one that is stored; "kill K": the program ends as soon as K more changes are stored, whatever it is doing
--   "hold": another process writes from now on; "slow": there is little time for what is changed, so that it stands still in the middle while
--     other things happen; "release": neither
--   "finish D": that device isn't let in any more
--   "dump": says what there is, for each place too
-- It also says "did WHERE JSON" for each change that is done: the place, what, how it ended, and the number of the last change that is stored then.
-- An undo that finds nothing to take back is stored without a number of its own: that counts as a thousandth.
-- "named NAME WHAT": a set got that name: "list TEXT", what is in that list now, or "step", what the undo changed that was said last.
-- WHERE is the connection that it came over or the place. "ended HOW N": N: the last change that is there after that.
local make, say_it, load_example, with_files = ...
local json = require("web.json")
local handed_out = require("example.song_handed")
local kept_things = require("things.kept")
local lines = require("web.line")
local line_records = require("example.line_records")
local stored = require("stored")
local stores = require("things.store")

-- So that few songs are many, and most changes stand still somewhere.
handed_out.AMOUNTS.many = 2
stores.AMOUNTS.change_ms = 0.2

local COUNT = 230
local DEVICES = { "d1", "d2" }
local LAST_SECOND = 1000

local time, wires, is_dead, is_held, is_slow = 0, {}, false, false, false
local function now_ms() return time end
local devices = {}
for i, id in ipairs(DEVICES) do devices[i] = { id = id, since = i, says = "", hash = id } end

-- Once the program has ended somewhere in the middle, nobody hears more of it.
local function say(...) if not is_dead then say_it(...) end end

local store = stored.new(with_files(), COUNT, function(message) say("log", message) end)
local program, line, now
-- number: of the last change, see above. What the disk had after each change of the last second. kill: after how many more the program ends.
local number, versions, kill = 0, {}, nil

-- Without those that are surely on the disk by now: only the last of them can still be what there is.
local function lately()
	while versions[2] and versions[2].time < time - LAST_SECOND do table.remove(versions, 1) end
	return versions
end

local change, go_on = kept_things.Kept.change, kept_things.Kept.go_on
kept_things.Kept.change = function(self, making, f, is_again, ms)
	if is_held then return false end
	return change(self, making, f, is_again, ms)
end
-- Each change ends in here, also one that is done at once.
kept_things.Kept.go_on = function(self, ms)
	if is_held then return false end
	local before = self:last()
	local is_done = go_on(self, ms)
	local is_new = self:last() ~= before
	if is_done then number = is_new and self:last() or number + 0.001 end
	if is_done and not is_dead then
		lately()
		versions[#versions + 1] = { time = time, n = number, files = store.files() }
		-- An undo of nothing isn't cut off from the note that it was done: see docs/store.md, "A program's own store".
		if kill and is_new then
			kill = kill - 1
			if kill <= 0 then is_dead = true end
		end
	end
	return is_done
end

local function list(texts)
	local all = {}
	for i, text in ipairs(texts) do all[i] = json.text(text) end
	return "[" .. table.concat(all, ",") .. "]"
end

-- As JSON.stringify writes it.
local function some_of(some)
	local many = some.many
	return '{"keys":' .. list(some.keys) .. (many and ',"many":{"name":' .. json.text(many.name) .. ',"count":' .. json.number(many.count) .. '},"but":' .. list(some.but or {}) or "") .. "}"
end

-- The connection whose page has just begun a change there, or nil if somebody at the computer does it. begun: up to where that is known.
local begun = {}
local function connection_of(place)
	for name, wire in pairs(wires) do
		local page = wire.connection.page
		if wire.device == place and page and page.is_open and begun[page] ~= page.last then
			begun[page] = page.last
			return name
		end
	end
	return nil
end

-- What is handed out there, with all that is changed said.
local function heard(place)
	local handed = program.handing:of(place)
	local songs, own = {}, handed.kept
	for name, f in pairs(handed.songs) do songs[name] = f end
	local function did(what, call)
		return function(ended)
			local from = connection_of(place) or place
			call(function(is)
				local n = number
				-- What was stored before the program ended is there, though nobody heard of it. What was refused left nothing, so it's refused again.
				if not is_dead or is.is == "done" and n <= versions[#versions].n then
					say_it("did", from, "[" .. json.text(place) .. "," .. what .. "," .. json.text(is.is) .. "," .. n .. "]")
				end
				ended(is)
			end)
		end
	end
	songs.rename = function(id, title, ended)
		did('"rename",' .. list({ id, title }), function(told) handed.songs.rename(id, title, told) end)(ended)
	end
	songs.delete = function(text, some, ended)
		did('"delete",[' .. json.text(text) .. "," .. some_of(some) .. "]", function(told) handed.songs.delete(text, some, told) end)(ended)
	end
	local function named(some, what)
		if some.many then say("named", what, some.many.name) end
	end
	songs.all = function(text, f)
		handed.songs.all(text, function(some)
			named(some, "list" .. text)
			f(some)
		end)
	end
	songs.undo = function(redo, ended)
		did('"undo",[' .. tostring(redo) .. "]", function(told)
			handed.songs.undo(redo, function(how)
				told(how)
				if how.is == "done" then handed.songs.took("", function(took) if took then named(took.some, "step") end end) end
			end)
		end)(ended)
	end
	return { songs = songs, kept = own }
end

local function start()
	now = store.start()
	is_dead, kill = false, nil
	program = load_example("songs")({ person = { style = function() return {} end }, now_ms = now_ms, songs = now.source, opened = now.opened, storing = function() return now.own:says() end })
	line = lines.new({ things = function(device) return make(heard(device)) end, stamp = "s1", now_ms = now_ms, soon = function() end, is_going = function() return now.own:is_waiting() end,
		records = now.records, log = function(message) say("log", message) end })
	-- As examples/run.lua does it.
	for _, place in ipairs(program.handing:places()) do
		local is_let_in = place == program.place
		for _, one in ipairs(devices) do is_let_in = is_let_in or one.id == place end
		if not is_let_in then program.handing:let_out(place) end
	end
	now.work()
end
start()

local function connect(c, device)
	local came, is_there = {}, false
	for _, one in ipairs(devices) do is_there = is_there or one.id == device end
	-- As web.server does it.
	if not is_there then return say("close", c, "4001") end
	wires[c] = { came = came, device = device, connection = line:connect(device, { next = function() return (table.remove(came, 1)) end, unsent = function() return 0 end, send = function(message) say("send", c, message) end, close = function(code)
		say("close", c, tostring(code))
		wires[c] = nil
	end }) }
end

local function dump()
	local ids, songs, places, all = {}, program.handing:of("window").songs, {}, now.source.list("")
	for i = 1, all.count() do ids[i] = all.key_at(i) end
	local titles, numbered = {}, {}
	for i, id in ipairs(ids) do titles[i] = songs.get(id).song.title end
	for i = 1, COUNT do numbered[i] = store.id(i) end
	for i, place in ipairs(program.handing:places()) do
		local handed = program.handing:of(place)
		local says, windows = handed.songs.says(), {}
		for k, name in ipairs(program.handing:windows(place)) do windows[k] = json.text(name) .. ":" .. json.text(handed.kept.saved(name).form) end
		places[i] = ("%s:{%s%s\"windows\":{%s}}"):format(json.text(place), says.back and '"back":' .. json.text(says.back) .. "," or "",
			says.forth and '"forth":' .. json.text(says.forth) .. "," or "", table.concat(windows, ","))
	end
	say("dump", "x", '{"numbered":' .. list(numbered) .. ',"ids":' .. list(ids) .. ',"titles":' .. list(titles) .. ',"places":{' .. table.concat(places, ",") .. "}}")
end

local function start_again(how, version)
	is_held, is_slow = false, false
	-- Nothing that still waited is done by the program that is gone.
	is_dead = true
	line:stop()
	wires = {}
	if version then store.cut(version.files) else store.cut() end
	versions, number = {}, version and version.n or number
	start()
	-- It may have noted something of its own since.
	say("ended", how, tostring(version and version.n or number))
	versions[1] = { time = time, n = number, files = store.files() }
end

return function(command)
	local what, c, rest = command:match("^(%S+) ?(%S*) ?(.*)$")
	local wire = wires[c]
	if what == "connect" then connect(c, rest)
	elseif what == "msg" and wire then
		wire.came[#wire.came + 1] = rest
		wire.connection:alive()
	elseif what == "gone" and wire then
		wire.connection:gone()
		wires[c] = nil
	elseif what == "time" then now.tick(tonumber(c) - time) time = tonumber(c)
	elseif what == "rename" then
		local id, title = rest:match("^(%S+) (.*)$")
		heard(c).songs.rename(id, title, function() end)
	elseif what == "delete" then
		local ids = {}
		for id in rest:gmatch("%S+") do ids[#ids + 1] = id end
		heard(c).songs.delete("", { keys = ids }, function() end)
	elseif what == "undo" or what == "redo" then heard(c).songs.undo(what == "redo", function() end)
	elseif what == "stop" then
		is_held = false
		now.work()
		-- What still waits is stored in here.
		now.close()
		if is_dead then start_again("kill", versions[#versions]) else start_again("stop", { n = number, files = store.files() }) end
	elseif what == "cut" then
		start_again("cut", lately()[math.max(1, #versions - tonumber(c))])
	elseif what == "kill" then kill = tonumber(c)
	elseif what == "hold" then is_held = true
	elseif what == "slow" then is_slow = true
	elseif what == "release" then is_held, is_slow = false, false
	elseif what == "finish" then
		for i, one in ipairs(devices) do
			if one.id == c then
				table.remove(devices, i)
				break
			end
		end
		line_records.keep(now.own, devices)
		program.handing:let_out(c)
		line:forget(c)
	elseif what == "dump" then dump() end
	repeat
		if is_slow then now.keeper.work(0.2) elseif not is_held then now.work() end
	until line:turn() ~= 0
	if is_dead then start_again("kill", versions[#versions]) end
end, function() store.remove() end
