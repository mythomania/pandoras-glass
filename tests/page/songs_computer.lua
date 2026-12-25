-- The program with the songs (examples/songs.lua), its saving and its line, for a test that has its own clock and network.
--
-- make, say, load_example -> obey(command). make: what page/build made of example.song_handed. say(...), and the commands of a
-- network: as in computer.lua.
--   "rename PLACE ID TITLE", "delete PLACE ID…", "undo PLACE", "redo PLACE": somebody at the computer does it
--   "stop": the program ends and is started again; "cut": the same, but the power went, so only what was saved is there
--   "finish D": that device isn't let in any more
--   "dump": says what there is, for each place too
-- It also says "did WHERE JSON" for each change that is done, with how it ended; WHERE is the connection that it came over or the place, and
-- "saved" when it's saved.
local make, say, load_example = ...
local changes = require("things.changes")
local json = require("web.json")
local lines = require("web.line")
local plain = require("things.plain")
local savings = require("example.song_saving")

local COUNT = 230
local DEVICES = { "d1", "d2" }

local time, wires, kept, during = 0, {}, nil, nil
local function now_ms() return time end
local devices, devices_changed = {}, changes.new()
for i, id in ipairs(DEVICES) do devices[i] = { id = id } end

local function list(texts)
	local all = {}
	for i, text in ipairs(texts) do all[i] = json.text(text) end
	return "[" .. table.concat(all, ",") .. "]"
end

local program, line, saving

-- What is handed out there, with all that is changed said.
local function heard(place)
	local handed = program.handing:of(place)
	local songs, own = {}, handed.kept
	for name, f in pairs(handed.songs) do songs[name] = f end
	local function did(what, call)
		return function(ended)
			local how
			call(function(is)
				how = is
				ended(is)
			end)
			say("did", during or place, "[" .. json.text(place) .. "," .. what .. "," .. json.text(how.is) .. "]")
		end
	end
	songs.rename = function(id, title, ended)
		did('"rename",' .. list({ id, title }), function(told) handed.songs.rename(id, title, told) end)(ended)
	end
	songs.delete = function(text, ids, ended)
		did('"delete",[' .. json.text(text) .. "," .. list(ids) .. "]", function(told) handed.songs.delete(text, ids, told) end)(ended)
	end
	songs.undo = function(redo, ended)
		did('"undo",[' .. tostring(redo) .. "]", function(told) handed.songs.undo(redo, told) end)(ended)
	end
	return { songs = songs, kept = own }
end

local function start()
	local saved = kept and assert(plain.read(kept))
	program = load_example("songs")({ person = { style = function() return {} end }, now_ms = now_ms, count = COUNT, saved = saved })
	line = lines.new({ things = function(device) return make(heard(device)) end, stamp = "s1", now_ms = now_ms, soon = function() end,
		saved = saved and saved.handing.pages, log = function(message) say("log", message) end })
	saving = savings.new({ program = program, now_ms = now_ms, later = function() end, handing = {
		devices = { list = function() return devices end, changes = devices_changed },
		out = function() return { pages = line:out() } end,
	}, keep = function(out)
		kept = plain.write(out)
		say("saved", "x")
	end })
	saving:save()
end
start()

local function connect(c, device)
	local came, is_there = {}, false
	for _, one in ipairs(devices) do is_there = is_there or one.id == device end
	-- As web.server does it.
	if not is_there then return say("close", c, "4001") end
	wires[c] = { came = came, device = device, connection = line:connect(device, { next = function()
		during = c
		return (table.remove(came, 1))
	end, unsent = function() return 0 end, send = function(message) say("send", c, message) end, close = function(code)
		say("close", c, tostring(code))
		wires[c] = nil
	end }) }
end

local function dump()
	local ids, songs, places = nil, program.handing:of("window").songs, {}
	songs.all("", function(all) ids = all end)
	local titles = {}
	for i, id in ipairs(ids) do titles[i] = songs.get(id).song.title end
	for i, place in ipairs(program.handing:places()) do
		local handed = program.handing:of(place)
		local says, windows = handed.songs.says(), {}
		for name in pairs(program.handing:out()[place].windows) do windows[#windows + 1] = json.text(name) .. ":" .. json.text(handed.kept.saved(name).form) end
		places[i] = ("%s:{%s%s\"windows\":{%s}}"):format(json.text(place), says.back and '"back":' .. json.text(says.back) .. "," or "",
			says.forth and '"forth":' .. json.text(says.forth) .. "," or "", table.concat(windows, ","))
	end
	say("dump", "x", '{"ids":' .. list(ids) .. ',"titles":' .. list(titles) .. ',"places":{' .. table.concat(places, ",") .. "}}")
end

return function(command)
	local what, c, rest = command:match("^(%S+) ?(%S*) ?(.*)$")
	local wire = wires[c]
	during = nil
	if what == "connect" then connect(c, rest)
	elseif what == "msg" and wire then
		wire.came[#wire.came + 1] = rest
		wire.connection:alive()
	elseif what == "gone" and wire then
		wire.connection:gone()
		wires[c] = nil
	elseif what == "time" then time = tonumber(c)
	elseif what == "rename" then
		local id, title = rest:match("^(%S+) (.*)$")
		heard(c).songs.rename(id, title, function() end)
	elseif what == "delete" then
		local ids = {}
		for id in rest:gmatch("%S+") do ids[#ids + 1] = id end
		heard(c).songs.delete("", ids, function() end)
	elseif what == "undo" or what == "redo" then heard(c).songs.undo(what == "redo", function() end)
	elseif what == "stop" or what == "cut" then
		if what == "stop" then saving:save() end
		say("ended", what)
		line:stop()
		wires = {}
		start()
	elseif what == "finish" then
		for i, one in ipairs(devices) do
			if one.id == c then
				table.remove(devices, i)
				break
			end
		end
		devices_changed:wrote(c)
		line:forget(c)
	elseif what == "dump" then dump() end
	repeat until line:turn() ~= 0
	during = nil
	saving:turn()
end
