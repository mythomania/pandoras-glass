-- From lua/players/player.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local player = require("players.player")
local results = require("results")
local call_observer = require("call_observer")

--: MediaPlayer_read_playback_state = { does = "player.MediaPlayer.read_playback_state", on = player.MediaPlayer, result = Optional(results.Result(player.PlaybackState)) }
--: MediaPlayer_play = { does = "player.MediaPlayer.play", on = player.MediaPlayer, result = Optional(results.Result(results.NoValue)) }
--: MediaPlayer_pause = { does = "player.MediaPlayer.pause", on = player.MediaPlayer, result = Optional(results.Result(results.NoValue)) }
--: MediaPlayer_stop = { does = "player.MediaPlayer.stop", on = player.MediaPlayer, result = Optional(results.Result(results.NoValue)) }
--: MediaPlayer_skip_to_next = { does = "player.MediaPlayer.skip_to_next", on = player.MediaPlayer, result = Optional(results.Result(results.NoValue)) }
--: MediaPlayer_skip_to_previous = { does = "player.MediaPlayer.skip_to_previous", on = player.MediaPlayer, result = Optional(results.Result(results.NoValue)) }
--: MediaPlayer_seek_to = { does = "player.MediaPlayer.seek_to", on = player.MediaPlayer, given = Number, result = Optional(results.Result(results.NoValue)) }
--: MediaPlayer_set_volume = { does = "player.MediaPlayer.set_volume", on = player.MediaPlayer, given = Number, result = Optional(results.Result(results.NoValue)) }
--: MediaPlayer_subscribe_to_playback_state = { does = "player.MediaPlayer.subscribe_to_playback_state", on = player.MediaPlayer, heard = Optional(call_observer.SubscriptionEvent(player.PlaybackState)) }
--: MediaPlayers_list_players = { does = "player.MediaPlayers.list_players", on = player.MediaPlayers, result = Optional(results.Result(List(player.MediaPlayer))) }
--: Call = OneOf(MediaPlayer_read_playback_state, MediaPlayer_play, MediaPlayer_pause, MediaPlayer_stop, MediaPlayer_skip_to_next, MediaPlayer_skip_to_previous, MediaPlayer_seek_to, MediaPlayer_set_volume, MediaPlayer_subscribe_to_playback_state, MediaPlayers_list_players)
--: Watcher = { began = call_observer.CallStartedCallback(Call) }
--: Visitor = { MediaPlayer = Optional(Function({ player.MediaPlayer }, {})), MediaPlayers = Optional(Function({ player.MediaPlayers }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local MediaPlayer_originals = weak_map() --: is(MediaPlayer_originals, Map(player.MediaPlayer, player.MediaPlayer))
local MediaPlayers_originals = weak_map() --: is(MediaPlayers_originals, Map(player.MediaPlayers, player.MediaPlayers))

function kinds.PlaybackStatus(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(player.PlaybackStatus, player.PlaybackStatus))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.PlaybackStatus(value)
	--: is(value, player.PlaybackStatus)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.PlaybackState(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(player.PlaybackState, player.PlaybackState))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.PlaybackState(value)
	--: is(value, player.PlaybackState)
	--: returns(String)
	return call_observer.format_record("PlaybackState", call_observer.format_field("playback_status", texts.PlaybackStatus(value.playback_status)) .. call_observer.format_field("title", call_observer.create_optional_formatter(call_observer.quote_text)(value.title)) .. call_observer.format_field("artist_names", call_observer.create_list_formatter(call_observer.quote_text)(value.artist_names)) .. call_observer.format_field("album", call_observer.create_optional_formatter(call_observer.quote_text)(value.album)) .. call_observer.format_field("address", call_observer.create_optional_formatter(call_observer.quote_text)(value.address)) .. call_observer.format_field("duration_seconds", call_observer.create_optional_formatter(call_observer.text_from_number)(value.duration_seconds)) .. call_observer.format_field("position_seconds", call_observer.create_optional_formatter(call_observer.text_from_number)(value.position_seconds)) .. call_observer.format_field("volume", call_observer.create_optional_formatter(call_observer.text_from_number)(value.volume)))
end

function kinds.MediaPlayer(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(player.MediaPlayer, player.MediaPlayer))
	local function unwrap(value)
		--: is(value, player.MediaPlayer)
		--: returns(player.MediaPlayer)
		return MediaPlayer_originals[value] or value
	end
	local function wrap(value)
		--: is(value, player.MediaPlayer)
		--: returns(player.MediaPlayer)
		local own_read_playback_state = value.read_playback_state
		local own_play = value.play
		local own_pause = value.pause
		local own_stop = value.stop
		local own_skip_to_next = value.skip_to_next
		local own_skip_to_previous = value.skip_to_previous
		local own_seek_to = value.seek_to
		local own_set_volume = value.set_volume
		local own_subscribe_to_playback_state = value.subscribe_to_playback_state
		local kept = {} --: is(kept, List(player.MediaPlayer))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			read_playback_state = call_observer.wrap_async_function(own_read_playback_state, kinds.PlaybackState(watcher), watcher.began, function(result)
				local call = { does = "player.MediaPlayer.read_playback_state", on = on(), result = result } --: is(call, MediaPlayer_read_playback_state)
				return call
			end),
			play = call_observer.wrap_async_function(own_play, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "player.MediaPlayer.play", on = on(), result = result } --: is(call, MediaPlayer_play)
				return call
			end),
			pause = call_observer.wrap_async_function(own_pause, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "player.MediaPlayer.pause", on = on(), result = result } --: is(call, MediaPlayer_pause)
				return call
			end),
			stop = call_observer.wrap_async_function(own_stop, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "player.MediaPlayer.stop", on = on(), result = result } --: is(call, MediaPlayer_stop)
				return call
			end),
			skip_to_next = own_skip_to_next and call_observer.wrap_async_function(own_skip_to_next, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "player.MediaPlayer.skip_to_next", on = on(), result = result } --: is(call, MediaPlayer_skip_to_next)
				return call
			end) or nil,
			skip_to_previous = own_skip_to_previous and call_observer.wrap_async_function(own_skip_to_previous, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "player.MediaPlayer.skip_to_previous", on = on(), result = result } --: is(call, MediaPlayer_skip_to_previous)
				return call
			end) or nil,
			seek_to = own_seek_to and function(given, told)
			local given_noted = call_observer.number_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_seek_to(call_observer.number_wrapper.unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "player.MediaPlayer.seek_to", on = on(), given = given_noted, result = result } --: is(call, MediaPlayer_seek_to)
				return call
			end)(told)
		end or nil,
			set_volume = own_set_volume and function(given, told)
			local given_noted = call_observer.number_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_set_volume(call_observer.number_wrapper.unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "player.MediaPlayer.set_volume", on = on(), given = given_noted, result = result } --: is(call, MediaPlayer_set_volume)
				return call
			end)(told)
		end or nil,
			subscribe_to_playback_state = own_subscribe_to_playback_state and call_observer.wrap_subscription(own_subscribe_to_playback_state, kinds.PlaybackState(watcher), watcher.began, function(heard)
				local call = { does = "player.MediaPlayer.subscribe_to_playback_state", on = on(), heard = heard } --: is(call, MediaPlayer_subscribe_to_playback_state)
				return call
			end) or nil,
		} --: is(wrapped, player.MediaPlayer)
		kept[1] = wrapped
		MediaPlayer_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.MediaPlayer(value)
	--: is(value, player.MediaPlayer)
	--: returns(String)
	return call_observer.format_record("MediaPlayer", call_observer.format_field("name", call_observer.quote_text(value.name)))
end
function walks.MediaPlayer(value, visitor)
	--: is(value, player.MediaPlayer)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.MediaPlayer
	if take then take(value) end
end

function kinds.MediaPlayers(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(player.MediaPlayers, player.MediaPlayers))
	local function unwrap(value)
		--: is(value, player.MediaPlayers)
		--: returns(player.MediaPlayers)
		return MediaPlayers_originals[value] or value
	end
	local function wrap(value)
		--: is(value, player.MediaPlayers)
		--: returns(player.MediaPlayers)
		local own_list_players = value.list_players
		local kept = {} --: is(kept, List(player.MediaPlayers))
		local function on() return kept[1] or value end
		local wrapped = {
			list_players = call_observer.wrap_async_function(own_list_players, call_observer.create_list_wrapper(kinds.MediaPlayer(watcher)), watcher.began, function(result)
				local call = { does = "player.MediaPlayers.list_players", on = on(), result = result } --: is(call, MediaPlayers_list_players)
				return call
			end),
		} --: is(wrapped, player.MediaPlayers)
		kept[1] = wrapped
		MediaPlayers_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.MediaPlayers(_)
	--: is(_, player.MediaPlayers)
	--: returns(String)
	return "MediaPlayers"
end
function walks.MediaPlayers(value, visitor)
	--: is(value, player.MediaPlayers)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.MediaPlayers
	if take then take(value) end
end

function M.MediaPlayer(value, watcher)
	--: is(value, player.MediaPlayer)
	--: is(watcher, Watcher)
	--: returns(player.MediaPlayer)
	return kinds.MediaPlayer(watcher).wrap(value)
end

function M.MediaPlayers(value, watcher)
	--: is(value, player.MediaPlayers)
	--: is(watcher, Watcher)
	--: returns(player.MediaPlayers)
	return kinds.MediaPlayers(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "player.MediaPlayer.read_playback_state" then
		walks.MediaPlayer(call.on, visitor)
	elseif call.does == "player.MediaPlayer.play" then
		walks.MediaPlayer(call.on, visitor)
	elseif call.does == "player.MediaPlayer.pause" then
		walks.MediaPlayer(call.on, visitor)
	elseif call.does == "player.MediaPlayer.stop" then
		walks.MediaPlayer(call.on, visitor)
	elseif call.does == "player.MediaPlayer.skip_to_next" then
		walks.MediaPlayer(call.on, visitor)
	elseif call.does == "player.MediaPlayer.skip_to_previous" then
		walks.MediaPlayer(call.on, visitor)
	elseif call.does == "player.MediaPlayer.seek_to" then
		walks.MediaPlayer(call.on, visitor)
	elseif call.does == "player.MediaPlayer.set_volume" then
		walks.MediaPlayer(call.on, visitor)
	elseif call.does == "player.MediaPlayer.subscribe_to_playback_state" then
		walks.MediaPlayer(call.on, visitor)
	else
		walks.MediaPlayers(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list(walks.MediaPlayer))(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "player.MediaPlayer.read_playback_state" then
		return texts.MediaPlayer(call.on) .. ": read_playback_state()" .. call_observer.create_result_formatter(texts.PlaybackState)(call.result)
	elseif call.does == "player.MediaPlayer.play" then
		return texts.MediaPlayer(call.on) .. ": play()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "player.MediaPlayer.pause" then
		return texts.MediaPlayer(call.on) .. ": pause()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "player.MediaPlayer.stop" then
		return texts.MediaPlayer(call.on) .. ": stop()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "player.MediaPlayer.skip_to_next" then
		return texts.MediaPlayer(call.on) .. ": skip_to_next()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "player.MediaPlayer.skip_to_previous" then
		return texts.MediaPlayer(call.on) .. ": skip_to_previous()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "player.MediaPlayer.seek_to" then
		return texts.MediaPlayer(call.on) .. ": seek_to(" .. call_observer.text_from_number(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "player.MediaPlayer.set_volume" then
		return texts.MediaPlayer(call.on) .. ": set_volume(" .. call_observer.text_from_number(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "player.MediaPlayer.subscribe_to_playback_state" then
		return texts.MediaPlayer(call.on) .. ": subscribe_to_playback_state()" .. call_observer.create_subscription_event_formatter(texts.PlaybackState)(call.heard)
	else
		return texts.MediaPlayers(call.on) .. ": list_players()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.MediaPlayer))(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
