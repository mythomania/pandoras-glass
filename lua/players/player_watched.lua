-- From lua/players/player.lua. Made by tools/watched/write.lua: don't change it here.
local player = require("players.player")
local watching = require("watching")

--: local Watcher = watching.Watcher
-- What each wrapped one was, for when it's given back.
local kinds, M = {}, {}
local Player_originals = weak_map() --: is(Player_originals, Map(player.Player, player.Player))
local Players_originals = weak_map() --: is(Players_originals, Map(player.Players, player.Players))

function kinds.Phase(watcher)
	--: is(watcher, Watcher)
	return { describe = function(value)
		--: is(value, player.Phase)
		return ('%q'):format(value)
	end, wrap = function(value)
		--: is(value, player.Phase)
		return value
	end, unwrap = function(value)
		--: is(value, player.Phase)
		return value
	end }
end
--: is_function(kinds.Phase, { Watcher }, { watching.Kind(player.Phase) })

function kinds.Playing(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, player.Playing)
		return "Playing { is_now = " .. kinds.Phase(watcher).describe(value.is_now) .. ", title = " .. watching.optional(watching.text(watcher, "Playing.title")).describe(value.title) .. ", artist_names = " .. watching.list(watching.text(watcher, "Playing.artist_names")).describe(value.artist_names) .. ", album = " .. watching.optional(watching.text(watcher, "Playing.album")).describe(value.album) .. ", address = " .. watching.optional(watching.text(watcher, "Playing.address")).describe(value.address) .. ", length_seconds = " .. watching.optional(watching.number).describe(value.length_seconds) .. ", at_seconds = " .. watching.optional(watching.number).describe(value.at_seconds) .. ", volume = " .. watching.optional(watching.number).describe(value.volume) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Playing, { Watcher }, { watching.Kind(player.Playing) })

function kinds.Player(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, player.Player)
		return "Player { name = " .. watching.text(watcher, "Player.name").describe(value.name) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, player.Player)
		return Player_originals[value] or value
	end, wrap = function(value)
		--: is(value, player.Player)
		local function on() return describe(value) end
		local wrapped = {
			name = value.name,
			find_playing = watching.called(watcher, on, "find_playing", value.find_playing, kinds.Playing(watcher)),
			play = watching.called(watcher, on, "play", value.play, watching.nothing),
			pause = watching.called(watcher, on, "pause", value.pause, watching.nothing),
			stop = watching.called(watcher, on, "stop", value.stop, watching.nothing),
			skip = value.skip and watching.called(watcher, on, "skip", value.skip, watching.nothing) or nil,
			skip_back = value.skip_back and watching.called(watcher, on, "skip_back", value.skip_back, watching.nothing) or nil,
			jump_to = value.jump_to and watching.called_with(watcher, on, "jump_to", value.jump_to, watching.number, watching.nothing) or nil,
			change_volume = value.change_volume and watching.called_with(watcher, on, "change_volume", value.change_volume, watching.number, watching.nothing) or nil,
			follow = value.follow and watching.following(watcher, on, "follow", value.follow, kinds.Playing(watcher)) or nil,
		} --: is(wrapped, player.Player)
		Player_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Player, { Watcher }, { watching.Kind(player.Player) })

function kinds.Players(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "Players"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, player.Players)
		return Players_originals[value] or value
	end, wrap = function(value)
		--: is(value, player.Players)
		local function on() return describe() end
		local wrapped = {
			list = watching.called(watcher, on, "list", value.list, watching.list(kinds.Player(watcher))),
		} --: is(wrapped, player.Players)
		Players_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Players, { Watcher }, { watching.Kind(player.Players) })

function M.Players(value, watcher)
	--: is(value, player.Players)
	--: is(watcher, Watcher)
	return kinds.Players(watcher).wrap(value)
end
--: is_function(M.Players, { player.Players, Watcher }, { player.Players })

-- For the wrappers of interfaces that have these types in them.
M.kinds = kinds

return M
