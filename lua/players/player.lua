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
--: MediaPlayer = { name = String, read_playback_state = results.ReadOnly(Function({ results.ResultCallback(PlaybackState) }, { results.Operation })), play = results.Idempotent(Function({ results.ResultCallback(results.NoValue) }, { results.Operation })), pause = results.Idempotent(Function({ results.ResultCallback(results.NoValue) }, { results.Operation })), stop = results.Idempotent(Function({ results.ResultCallback(results.NoValue) }, { results.Operation })), skip_to_next = Optional(Function({ results.ResultCallback(results.NoValue) }, { results.Operation })), skip_to_previous = Optional(Function({ results.ResultCallback(results.NoValue) }, { results.Operation })), seek_to = Optional(results.Idempotent(Function({ Number, results.ResultCallback(results.NoValue) }, { results.Operation }))), set_volume = Optional(results.Idempotent(Function({ Number, results.ResultCallback(results.NoValue) }, { results.Operation }))), subscribe_to_playback_state = Optional(results.ReadOnly(Function({ results.EventListener(PlaybackState) }, { results.Operation }))) }
--: MediaPlayers = { list_players = results.ReadOnly(Function({ results.ResultCallback(List(MediaPlayer)) }, { results.Operation })) }

return {}
