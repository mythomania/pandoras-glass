-- From lua/players/player.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local player = require("players.player")
local results = require("results")
local call_observer = require("call_observer")

--: Player_find_playing = { does = "player.Player.find_playing", on = player.Player, result = Optional(results.Result(player.Playing)) }
--: Player_play = { does = "player.Player.play", on = player.Player, result = Optional(results.Result(results.NoValue)) }
--: Player_pause = { does = "player.Player.pause", on = player.Player, result = Optional(results.Result(results.NoValue)) }
--: Player_stop = { does = "player.Player.stop", on = player.Player, result = Optional(results.Result(results.NoValue)) }
--: Player_skip = { does = "player.Player.skip", on = player.Player, result = Optional(results.Result(results.NoValue)) }
--: Player_skip_back = { does = "player.Player.skip_back", on = player.Player, result = Optional(results.Result(results.NoValue)) }
--: Player_jump_to = { does = "player.Player.jump_to", on = player.Player, given = Number, result = Optional(results.Result(results.NoValue)) }
--: Player_change_volume = { does = "player.Player.change_volume", on = player.Player, given = Number, result = Optional(results.Result(results.NoValue)) }
--: Player_follow = { does = "player.Player.follow", on = player.Player, heard = Optional(call_observer.SubscriptionEvent(player.Playing)) }
--: Players_list = { does = "player.Players.list", on = player.Players, result = Optional(results.Result(List(player.Player))) }
--: Call = OneOf(Player_find_playing, Player_play, Player_pause, Player_stop, Player_skip, Player_skip_back, Player_jump_to, Player_change_volume, Player_follow, Players_list)
--: Watcher = { began = call_observer.CallStartedCallback(Call) }
--: Visitor = { Player = Optional(Function({ player.Player }, {})), Players = Optional(Function({ player.Players }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local Player_originals = weak_map() --: is(Player_originals, Map(player.Player, player.Player))
local Players_originals = weak_map() --: is(Players_originals, Map(player.Players, player.Players))

function kinds.Phase(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(player.Phase, player.Phase))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Phase(value)
	--: is(value, player.Phase)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.Playing(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(player.Playing, player.Playing))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Playing(value)
	--: is(value, player.Playing)
	--: returns(String)
	return call_observer.format_record("Playing", call_observer.format_field("is_now", texts.Phase(value.is_now)) .. call_observer.format_field("title", call_observer.create_optional_formatter(call_observer.quote_text)(value.title)) .. call_observer.format_field("artist_names", call_observer.create_list_formatter(call_observer.quote_text)(value.artist_names)) .. call_observer.format_field("album", call_observer.create_optional_formatter(call_observer.quote_text)(value.album)) .. call_observer.format_field("address", call_observer.create_optional_formatter(call_observer.quote_text)(value.address)) .. call_observer.format_field("length_seconds", call_observer.create_optional_formatter(call_observer.text_from_number)(value.length_seconds)) .. call_observer.format_field("at_seconds", call_observer.create_optional_formatter(call_observer.text_from_number)(value.at_seconds)) .. call_observer.format_field("volume", call_observer.create_optional_formatter(call_observer.text_from_number)(value.volume)))
end

function kinds.Player(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(player.Player, player.Player))
	local function unwrap(value)
		--: is(value, player.Player)
		--: returns(player.Player)
		return Player_originals[value] or value
	end
	local function wrap(value)
		--: is(value, player.Player)
		--: returns(player.Player)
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
			find_playing = call_observer.wrap_async_function(own_find_playing, kinds.Playing(watcher), watcher.began, function(result)
				local call = { does = "player.Player.find_playing", on = on(), result = result } --: is(call, Player_find_playing)
				return call
			end),
			play = call_observer.wrap_async_function(own_play, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "player.Player.play", on = on(), result = result } --: is(call, Player_play)
				return call
			end),
			pause = call_observer.wrap_async_function(own_pause, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "player.Player.pause", on = on(), result = result } --: is(call, Player_pause)
				return call
			end),
			stop = call_observer.wrap_async_function(own_stop, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "player.Player.stop", on = on(), result = result } --: is(call, Player_stop)
				return call
			end),
			skip = own_skip and call_observer.wrap_async_function(own_skip, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "player.Player.skip", on = on(), result = result } --: is(call, Player_skip)
				return call
			end) or nil,
			skip_back = own_skip_back and call_observer.wrap_async_function(own_skip_back, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "player.Player.skip_back", on = on(), result = result } --: is(call, Player_skip_back)
				return call
			end) or nil,
			jump_to = own_jump_to and function(given, told)
			local given_noted = call_observer.number_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_jump_to(call_observer.number_wrapper.unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "player.Player.jump_to", on = on(), given = given_noted, result = result } --: is(call, Player_jump_to)
				return call
			end)(told)
		end or nil,
			change_volume = own_change_volume and function(given, told)
			local given_noted = call_observer.number_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_change_volume(call_observer.number_wrapper.unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "player.Player.change_volume", on = on(), given = given_noted, result = result } --: is(call, Player_change_volume)
				return call
			end)(told)
		end or nil,
			follow = own_follow and call_observer.observe_subscription(own_follow, kinds.Playing(watcher), watcher.began, function(heard)
				local call = { does = "player.Player.follow", on = on(), heard = heard } --: is(call, Player_follow)
				return call
			end) or nil,
		} --: is(wrapped, player.Player)
		kept[1] = wrapped
		Player_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Player(value)
	--: is(value, player.Player)
	--: returns(String)
	return call_observer.format_record("Player", call_observer.format_field("name", call_observer.quote_text(value.name)))
end
function walks.Player(value, visitor)
	--: is(value, player.Player)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Player
	if take then take(value) end
end

function kinds.Players(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(player.Players, player.Players))
	local function unwrap(value)
		--: is(value, player.Players)
		--: returns(player.Players)
		return Players_originals[value] or value
	end
	local function wrap(value)
		--: is(value, player.Players)
		--: returns(player.Players)
		local own_list = value.list
		local kept = {} --: is(kept, List(player.Players))
		local function on() return kept[1] or value end
		local wrapped = {
			list = call_observer.wrap_async_function(own_list, call_observer.create_list_wrapper(kinds.Player(watcher)), watcher.began, function(result)
				local call = { does = "player.Players.list", on = on(), result = result } --: is(call, Players_list)
				return call
			end),
		} --: is(wrapped, player.Players)
		kept[1] = wrapped
		Players_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Players(_)
	--: is(_, player.Players)
	--: returns(String)
	return "Players"
end
function walks.Players(value, visitor)
	--: is(value, player.Players)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Players
	if take then take(value) end
end

function M.Player(value, watcher)
	--: is(value, player.Player)
	--: is(watcher, Watcher)
	--: returns(player.Player)
	return kinds.Player(watcher).wrap(value)
end

function M.Players(value, watcher)
	--: is(value, player.Players)
	--: is(watcher, Watcher)
	--: returns(player.Players)
	return kinds.Players(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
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
		call_observer.walk_result(call_observer.walk_list(walks.Player))(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "player.Player.find_playing" then
		return texts.Player(call.on) .. ": find_playing()" .. call_observer.create_result_formatter(texts.Playing)(call.result)
	elseif call.does == "player.Player.play" then
		return texts.Player(call.on) .. ": play()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "player.Player.pause" then
		return texts.Player(call.on) .. ": pause()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "player.Player.stop" then
		return texts.Player(call.on) .. ": stop()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "player.Player.skip" then
		return texts.Player(call.on) .. ": skip()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "player.Player.skip_back" then
		return texts.Player(call.on) .. ": skip_back()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "player.Player.jump_to" then
		return texts.Player(call.on) .. ": jump_to(" .. call_observer.text_from_number(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "player.Player.change_volume" then
		return texts.Player(call.on) .. ": change_volume(" .. call_observer.text_from_number(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "player.Player.follow" then
		return texts.Player(call.on) .. ": follow()" .. call_observer.create_subscription_event_formatter(texts.Playing)(call.heard)
	else
		return texts.Players(call.on) .. ": list()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.Player))(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
