-- What plays music or films, whichever program it is.
--
--   Players: list(told): those that are there now
--   Player:
--     name: for people
--     find_playing(told), follow(follower): what is playing. follow: whenever something else plays or it's paused, or when somebody jumps, but not as time goes on; nil if
--       it can only be looked at again
--     play(told), pause(told): done if it's so already. play fails if there is nothing to play. stop(told): play begins at the start then
--     skip(told), skip_back(told): to the next, and to the one before or, in some, to the beginning of this one. nil if that can't be, now or ever
--     jump_to(seconds, told): in what plays. nil if it can't be. Fails beyond its end
--     change_volume(volume, told): from 0 to 1, of this program alone. nil if it has none
--   Playing: title, album, length_seconds, volume: nil if nobody knows. artist_names: none if nobody knows. at_seconds: when it was told. address: of the file or stream,
--     nil if nobody says so
local results = require("results")

--: local Running = results.Operation
--: local Nothing = results.NoValue
--: Phase = OneOf("playing", "paused", "stopped")
--: Playing = { is_now = Phase, title = Optional(String), artist_names = List(String), album = Optional(String), address = Optional(String), length_seconds = Optional(Number), at_seconds = Optional(Number), volume = Optional(Number) }
--: Player = { name = String, find_playing = results.ReadOnly(Function({ results.ResultCallback(Playing) }, { Running })), play = results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running })), pause = results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running })), stop = results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running })), skip = Optional(Function({ results.ResultCallback(Nothing) }, { Running })), skip_back = Optional(Function({ results.ResultCallback(Nothing) }, { Running })), jump_to = Optional(results.Idempotent(Function({ Number, results.ResultCallback(Nothing) }, { Running }))), change_volume = Optional(results.Idempotent(Function({ Number, results.ResultCallback(Nothing) }, { Running }))), follow = Optional(results.ReadOnly(Function({ results.EventListener(Playing) }, { Running }))) }
--: Players = { list = results.ReadOnly(Function({ results.ResultCallback(List(Player)) }, { Running })) }

return {}
