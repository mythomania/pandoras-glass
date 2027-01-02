-- The media players that are running, such as music and video programs.
local results = require("results")

--: PlaybackStatus = OneOf("playing", "paused", "stopped")
-- Fields are nil if the player doesn't report them.
-- artist_names: empty if unknown.
-- address: of the file or stream, as the player reports it: a URI, or with MPD also a path relative to its music directory.
-- position_seconds: when the state was read. It changes without an event while the player plays.
-- volume: from 0 to 1.
--: PlaybackState = { playback_status = PlaybackStatus, title = Optional(String), artist_names = List(String), album = Optional(String), address = Optional(String), duration_seconds = Optional(Number), position_seconds = Optional(Number), volume = Optional(Number) }
-- name: for display.
-- play(callback), pause(callback), stop(callback): succeed if the player is already in that state. play() fails if there is nothing to play. After stop(), play() starts at the beginning.
-- skip_to_next(callback), skip_to_previous(callback): nil if the player can't do it at the moment or never can. Some players return to the beginning of the current item instead of the previous one.
-- seek_to(position_seconds, callback): nil if the player can't. Fails if the position is after the end.
-- set_volume(volume, callback): only affects this player. nil if it has no volume of its own.
-- subscribe_to_playback_state(listener): reports the state at the start, and when it changes or the user seeks. nil if the state has to be read again to find out.
local MediaPlayer = {} --: is_interface(MediaPlayer)
MediaPlayer.name = {} --: is_interface_field(MediaPlayer.name, String)
function MediaPlayer.read_playback_state(on_media_player_read_playback_state_result)
	--: is(on_media_player_read_playback_state_result, results.ResultCallback(PlaybackState))
	--: returns(results.Operation)
end
function MediaPlayer.play(on_media_player_play_result)
	--: is(on_media_player_play_result, results.ResultCallback(results.NoValue))
	--: returns(results.Operation)
end
function MediaPlayer.pause(on_media_player_pause_result)
	--: is(on_media_player_pause_result, results.ResultCallback(results.NoValue))
	--: returns(results.Operation)
end
function MediaPlayer.stop(on_media_player_stop_result)
	--: is(on_media_player_stop_result, results.ResultCallback(results.NoValue))
	--: returns(results.Operation)
end
MediaPlayer.skip_to_next = {} --: is_interface_field(MediaPlayer.skip_to_next, Optional(Function({ results.ResultCallback(results.NoValue) }, { results.Operation })))
MediaPlayer.skip_to_previous = {} --: is_interface_field(MediaPlayer.skip_to_previous, Optional(Function({ results.ResultCallback(results.NoValue) }, { results.Operation })))
MediaPlayer.seek_to = {} --: is_interface_field(MediaPlayer.seek_to, Optional(Function({ Number, results.ResultCallback(results.NoValue) }, { results.Operation })))
MediaPlayer.set_volume = {} --: is_interface_field(MediaPlayer.set_volume, Optional(Function({ Number, results.ResultCallback(results.NoValue) }, { results.Operation })))
MediaPlayer.subscribe_to_playback_state = {} --: is_interface_field(MediaPlayer.subscribe_to_playback_state, Optional(Function({ results.EventListener(PlaybackState) }, { results.Operation })))
local MediaPlayers = {} --: is_interface(MediaPlayers)
function MediaPlayers.list_players(on_media_players_list_players_result)
	--: is(on_media_players_list_players_result, results.ResultCallback(List(MediaPlayer)))
	--: returns(results.Operation)
end

local player_interface_function_effects = {
	[MediaPlayer.read_playback_state] = { changes_nothing_observable = true },
	[MediaPlayer.play] = { is_safe_to_repeat = true },
	[MediaPlayer.pause] = { is_safe_to_repeat = true },
	[MediaPlayer.stop] = { is_safe_to_repeat = true },
	[MediaPlayer.seek_to] = { is_safe_to_repeat = true },
	[MediaPlayer.set_volume] = { is_safe_to_repeat = true },
	[MediaPlayer.subscribe_to_playback_state] = { changes_nothing_observable = true },
	[MediaPlayers.list_players] = { changes_nothing_observable = true },
}
--: is(player_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return { MediaPlayer = MediaPlayer, MediaPlayers = MediaPlayers, player_interface_function_effects = player_interface_function_effects }
