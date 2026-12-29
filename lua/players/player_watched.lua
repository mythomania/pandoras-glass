-- From lua/players/player.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local player = require("players.player")
local results = require("results")
local watching = require("watching")

--: Player_find_playing = { does = "player.Player.find_playing", on = player.Player, result = Optional(results.Result(player.Playing)) }
--: Player_play = { does = "player.Player.play", on = player.Player, result = Optional(results.Result(results.Nothing)) }
--: Player_pause = { does = "player.Player.pause", on = player.Player, result = Optional(results.Result(results.Nothing)) }
--: Player_stop = { does = "player.Player.stop", on = player.Player, result = Optional(results.Result(results.Nothing)) }
--: Player_skip = { does = "player.Player.skip", on = player.Player, result = Optional(results.Result(results.Nothing)) }
--: Player_skip_back = { does = "player.Player.skip_back", on = player.Player, result = Optional(results.Result(results.Nothing)) }
--: Player_jump_to = { does = "player.Player.jump_to", on = player.Player, given = Number, result = Optional(results.Result(results.Nothing)) }
--: Player_change_volume = { does = "player.Player.change_volume", on = player.Player, given = Number, result = Optional(results.Result(results.Nothing)) }
--: Player_follow = { does = "player.Player.follow", on = player.Player, heard = Optional(watching.Heard(player.Playing)) }
--: Players_list = { does = "player.Players.list", on = player.Players, result = Optional(results.Result(List(player.Player))) }
--: Call = OneOf(Player_find_playing, Player_play, Player_pause, Player_stop, Player_skip, Player_skip_back, Player_jump_to, Player_change_volume, Player_follow, Players_list)
--: Watcher = { began = watching.Began(Call) }
--: Visitor = { Player = Optional(Function({ player.Player }, {})), Players = Optional(Function({ player.Players }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Player_originals = weak_map() --: is(Player_originals, Map(player.Player, player.Player))
local Players_originals = weak_map() --: is(Players_originals, Map(player.Players, player.Players))

function kinds.Phase(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Phase, { Watcher }, { watching.Kind(player.Phase, player.Phase) })
function texts.Phase(value)
	--: is(value, player.Phase)
	return watching.quoted(value)
end

function kinds.Playing(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Playing, { Watcher }, { watching.Kind(player.Playing, player.Playing) })
function texts.Playing(value)
	--: is(value, player.Playing)
	return watching.fields("Playing", watching.field("is_now", texts.Phase(value.is_now)) .. watching.field("title", watching.optional_text(watching.quoted)(value.title)) .. watching.field("artist_names", watching.list_text(watching.quoted)(value.artist_names)) .. watching.field("album", watching.optional_text(watching.quoted)(value.album)) .. watching.field("address", watching.optional_text(watching.quoted)(value.address)) .. watching.field("length_seconds", watching.optional_text(watching.number_text)(value.length_seconds)) .. watching.field("at_seconds", watching.optional_text(watching.number_text)(value.at_seconds)) .. watching.field("volume", watching.optional_text(watching.number_text)(value.volume)))
end

function kinds.Player(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, player.Player)
		return Player_originals[value] or value
	end
	--: is_function(unwrap, { player.Player }, { player.Player })
	local function wrap(value)
		--: is(value, player.Player)
		local own_find_playing = value.find_playing
		local own_play = value.play
		local own_pause = value.pause
		local own_stop = value.stop
		local own_skip = value.skip
		local own_skip_back = value.skip_back
		local own_jump_to = value.jump_to
		local own_change_volume = value.change_volume
		local own_follow = value.follow
		local kept = {} --: is(kept, List(player.Player))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			find_playing = watching.called(own_find_playing, kinds.Playing(watcher), watcher.began, function(result)
				local call = { does = "player.Player.find_playing", on = on(), result = result } --: is(call, Player_find_playing)
				return call
			end),
			play = watching.called(own_play, watching.nothing, watcher.began, function(result)
				local call = { does = "player.Player.play", on = on(), result = result } --: is(call, Player_play)
				return call
			end),
			pause = watching.called(own_pause, watching.nothing, watcher.began, function(result)
				local call = { does = "player.Player.pause", on = on(), result = result } --: is(call, Player_pause)
				return call
			end),
			stop = watching.called(own_stop, watching.nothing, watcher.began, function(result)
				local call = { does = "player.Player.stop", on = on(), result = result } --: is(call, Player_stop)
				return call
			end),
			skip = own_skip and watching.called(own_skip, watching.nothing, watcher.began, function(result)
				local call = { does = "player.Player.skip", on = on(), result = result } --: is(call, Player_skip)
				return call
			end) or nil,
			skip_back = own_skip_back and watching.called(own_skip_back, watching.nothing, watcher.began, function(result)
				local call = { does = "player.Player.skip_back", on = on(), result = result } --: is(call, Player_skip_back)
				return call
			end) or nil,
			jump_to = own_jump_to and function(given, told)
			local given_noted = watching.number.note(given)
			return watching.called(function(own_told) return own_jump_to(watching.number.unwrap(given), own_told) end, watching.nothing, watcher.began, function(result)
				local call = { does = "player.Player.jump_to", on = on(), given = given_noted, result = result } --: is(call, Player_jump_to)
				return call
			end)(told)
		end or nil,
			change_volume = own_change_volume and function(given, told)
			local given_noted = watching.number.note(given)
			return watching.called(function(own_told) return own_change_volume(watching.number.unwrap(given), own_told) end, watching.nothing, watcher.began, function(result)
				local call = { does = "player.Player.change_volume", on = on(), given = given_noted, result = result } --: is(call, Player_change_volume)
				return call
			end)(told)
		end or nil,
			follow = own_follow and watching.followed(own_follow, kinds.Playing(watcher), watcher.began, function(heard)
				local call = { does = "player.Player.follow", on = on(), heard = heard } --: is(call, Player_follow)
				return call
			end) or nil,
		} --: is(wrapped, player.Player)
		kept[1] = wrapped
		Player_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { player.Player }, { player.Player })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Player, { Watcher }, { watching.Kind(player.Player, player.Player) })
function texts.Player(value)
	--: is(value, player.Player)
	return watching.fields("Player", watching.field("name", watching.quoted(value.name)))
end
function walks.Player(value, visitor)
	--: is(value, player.Player)
	--: is(visitor, Visitor)
	local take = visitor.Player
	if take then take(value) end
end

function kinds.Players(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, player.Players)
		return Players_originals[value] or value
	end
	--: is_function(unwrap, { player.Players }, { player.Players })
	local function wrap(value)
		--: is(value, player.Players)
		local own_list = value.list
		local kept = {} --: is(kept, List(player.Players))
		local function on() return kept[1] or value end
		local wrapped = {
			list = watching.called(own_list, watching.list(kinds.Player(watcher)), watcher.began, function(result)
				local call = { does = "player.Players.list", on = on(), result = result } --: is(call, Players_list)
				return call
			end),
		} --: is(wrapped, player.Players)
		kept[1] = wrapped
		Players_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { player.Players }, { player.Players })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Players, { Watcher }, { watching.Kind(player.Players, player.Players) })
function texts.Players(_)
	--: is(_, player.Players)
	return "Players"
end
function walks.Players(value, visitor)
	--: is(value, player.Players)
	--: is(visitor, Visitor)
	local take = visitor.Players
	if take then take(value) end
end

function M.Player(value, watcher)
	--: is(value, player.Player)
	--: is(watcher, Watcher)
	return kinds.Player(watcher).wrap(value)
end
--: is_function(M.Player, { player.Player, Watcher }, { player.Player })

function M.Players(value, watcher)
	--: is(value, player.Players)
	--: is(watcher, Watcher)
	return kinds.Players(watcher).wrap(value)
end
--: is_function(M.Players, { player.Players, Watcher }, { player.Players })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	if call.does == "player.Player.find_playing" then
		walks.Player(call.on, visitor)
	elseif call.does == "player.Player.play" then
		walks.Player(call.on, visitor)
	elseif call.does == "player.Player.pause" then
		walks.Player(call.on, visitor)
	elseif call.does == "player.Player.stop" then
		walks.Player(call.on, visitor)
	elseif call.does == "player.Player.skip" then
		walks.Player(call.on, visitor)
	elseif call.does == "player.Player.skip_back" then
		walks.Player(call.on, visitor)
	elseif call.does == "player.Player.jump_to" then
		walks.Player(call.on, visitor)
	elseif call.does == "player.Player.change_volume" then
		walks.Player(call.on, visitor)
	elseif call.does == "player.Player.follow" then
		walks.Player(call.on, visitor)
	else
		walks.Players(call.on, visitor)
		watching.walk_result(watching.walk_list(walks.Player))(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	if call.does == "player.Player.find_playing" then
		return texts.Player(call.on) .. ": find_playing()" .. watching.result_text(texts.Playing)(call.result)
	elseif call.does == "player.Player.play" then
		return texts.Player(call.on) .. ": play()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "player.Player.pause" then
		return texts.Player(call.on) .. ": pause()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "player.Player.stop" then
		return texts.Player(call.on) .. ": stop()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "player.Player.skip" then
		return texts.Player(call.on) .. ": skip()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "player.Player.skip_back" then
		return texts.Player(call.on) .. ": skip_back()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "player.Player.jump_to" then
		return texts.Player(call.on) .. ": jump_to(" .. watching.number_text(call.given) .. ")" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "player.Player.change_volume" then
		return texts.Player(call.on) .. ": change_volume(" .. watching.number_text(call.given) .. ")" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "player.Player.follow" then
		return texts.Player(call.on) .. ": follow()" .. watching.heard_text(texts.Playing)(call.heard)
	else
		return texts.Players(call.on) .. ": list()" .. watching.result_text(watching.list_text(texts.Player))(call.result)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
