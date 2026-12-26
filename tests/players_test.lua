-- The players: the same tests for each impl of lua/players/player.lua, with MPD and mpv, both real, which play nothing that anybody could hear.
local neighbors = require("neighbors")
local results = require("results")
local surroundings = require("surroundings")
local support = ...

-- A sound of silence that long: RIFF WAVE, 8 bit, 1 channel, 8000 per second.
local function silence(seconds)
	local size = seconds * 8000
	local function little(n) return string.char(n % 256, math.floor(n / 256) % 256, math.floor(n / 65536) % 256, 0) end
	return "RIFF" .. little(36 + size) .. "WAVEfmt " .. little(16) .. "\1\0\1\0" .. little(8000) .. little(8000) .. "\1\0\8\0data" .. little(size) .. ("\128"):rep(size)
end

-- make(world) -> { players, end_it(): the program ends }
local IMPLS, CHECKS = {}, {}
function IMPLS.mpd(world)
	local own, port = world.directory(), world.port()
	own.write("one.wav", silence(100))
	own.write("two.wav", silence(50))
	own.write("all.m3u", own.path .. "/one.wav\n" .. own.path .. "/two.wav\n")
	own.write("config", ('playlist_directory "%s"\nbind_to_address "127.0.0.1"\nport "%d"\nmusic_directory "%s"\ndb_file "%s/db"\naudio_output {\ntype "null"\nname "none"\nmixer_type "software"\n}\n'):format(own.path, port, own.path, own.path))
	local server = world.serve(world.need("mpd", "MPD"), { "--no-daemon", own.path .. "/config" }, {}, port)
	-- What fills its queue isn't part of the interface.
	local stream
	world.to(port).open(function(own_stream) stream = assert(own_stream) end)
	world.run(function() return stream end)
	stream:write("update\n")
	local said = ""
	world.run(function()
		said = said .. (stream:read(1000) or "")
		if said:find("updating_db") and not said:find("two.wav") then stream:write("listall\n") end
		return said:find("one.wav") and said:find("two.wav")
	end, function() return said end)
	stream:write('add "one.wav"\nadd "two.wav"\n')
	world.run(function() return true end)
	return { players = require("players.mpd")(world.tools, world.to(port), "MPD"), end_it = server.stop, name = "MPD" }
end
function IMPLS.mpris(world)
	local bus = surroundings.bus(world, support)
	local own = world.directory()
	own.write("one.wav", silence(100))
	own.write("two.wav", silence(50))
	local program = surroundings.start(world, world.need("mpv", "MPV_WITH_MPRIS"), { "--no-config", "--ao=null", "--vo=null", "--idle=yes", "--pause", "--keep-open=yes", "--no-terminal", "--script=" .. world.need("mpris.so", "MPV_MPRIS"), own.path .. "/one.wav", own.path .. "/two.wav" },
		{ "DBUS_SESSION_BUS_ADDRESS=" .. bus.address })
	local players = require("players.mpris")(world.tools, bus.bus)
	surroundings.wait(world, function() return #world.value(players.list) > 0 end)
	return { players = players, end_it = program.stop, name = "mpv" }
end
for _, name in ipairs({ "mpd", "mpris" }) do
	IMPLS[name .. "_watched"] = function(world)
		local own = IMPLS[name](world)
		own.players = require("players.player_watched").Players(own.players, world.watcher)
		return own
	end
end

local function the_player(world, own)
	local player
	-- mpv says a little later that there is something to play.
	surroundings.wait(world, function()
		local all = world.value(own.players.list)
		player = all[1]
		assert(#all == 1)
		return world.value(player.find_playing).address or own.name == "MPD"
	end)
	return player
end
local function until_playing(world, player, is_so)
	return surroundings.wait(world, function()
		local playing = world.value(player.find_playing)
		return is_so(playing) and playing
	end)
end

function CHECKS.playing_and_pausing(world, own, eq)
	local player = the_player(world, own)
	eq(player.name, own.name)
	world.value(player.play)
	local playing = until_playing(world, player, function(it) return it.is_now == "playing" and (it.at_seconds or 0) > 0 end)
	eq(math.floor(playing.length_seconds + 0.5), 100)
	world.value(player.play)
	eq(world.value(player.find_playing).is_now, "playing")
	world.value(player.pause)
	until_playing(world, player, function(it) return it.is_now == "paused" end)
	world.value(player.pause)
	eq(world.value(player.find_playing).is_now, "paused")
	world.value(player.play)
	until_playing(world, player, function(it) return it.is_now == "playing" end)
end

function CHECKS.skipping_and_jumping(world, own, eq)
	local player = the_player(world, own)
	world.value(player.play)
	until_playing(world, player, function(it) return it.is_now == "playing" end)
	world.value(function(told) return player.jump_to(60, told) end)
	until_playing(world, player, function(it) return (it.at_seconds or 0) >= 59 end)
	eq(world.ask(function(told) return player.jump_to(500, told) end).is, "failed")
	world.value(player.skip)
	until_playing(world, player, function(it) return it.length_seconds and math.floor(it.length_seconds + 0.5) == 50 end)
end

function CHECKS.volume(world, own, eq)
	local player = the_player(world, own)
	world.value(player.play)
	until_playing(world, player, function(it) return it.is_now == "playing" and it.volume end)
	player = world.value(own.players.list)[1]
	world.value(function(told) return player.change_volume(0.4, told) end)
	until_playing(world, player, function(it) return math.abs(it.volume - 0.4) < 0.001 end)
	eq(world.ask(function(told) return player.change_volume(1.5, told) end).is, "failed")
end

function CHECKS.following(world, own, eq)
	local player, heard = the_player(world, own), {}
	local running = player.follow({ started = function(gap) heard[#heard + 1] = "started " .. tostring(gap.can_have_missed_some) end, heard = function(playing) heard[#heard + 1] = playing.is_now end,
		interrupted = function() heard[#heard + 1] = "interrupted" end })
	local function last(what) return surroundings.wait(world, function() return heard[#heard] == what end) end
	world.run(function() return heard[2] end)
	eq(heard[1], "started false")
	world.value(player.play)
	last("playing")
	world.value(player.pause)
	last("paused")
	own.end_it()
	last("interrupted")
	running.stop()
	eq(world.ask(player.find_playing).is, "not now")
end

return neighbors.each(support, IMPLS, CHECKS)
