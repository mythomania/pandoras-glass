-- All games that somebody has on Steam, also those that aren't installed, for games.steam. As the Steam Web API tells them, with a key of the user's own
-- (https://steamcommunity.com/dev/apikey).
--
--   steam_owned(connection, key, steam_id) -> owned(told). connection: services.steam_web's
local games = require("games.game")
local outcomes = require("services.results_from_responses")
local results = require("results")
local services = require("net.service")
local steam = require("games.steam")
local steam_web = require("services.steam_web")

return function(connection, key, steam_id)
	--: is(connection, services.Connection)
	--: is(key, results.Password(String))
	--: is(steam_id, String)
	return function(told)
		--: is(told, results.ResultCallback(List(steam.Owned)))
		return steam_web.getOwnedGames(connection, { key = key, steamid = steam_id, include_appinfo = true, include_played_free_games = true }, function(answer, outcome)
			if not answer then return told(outcomes.error_result_from_outcome(outcome, false)) end
			local list = answer.response.games
			-- Without a word it leaves them out if the account keeps them private.
			if not list then return told(results.failed("Steam doesn't say which games these are, as that is private there")) end
			local all = {}
			--: is(all, List(steam.Owned))
			for i, one in ipairs(list) do
				local about, minutes, last = games.create_metadata(one.name or ""), one.playtime_forever, one.rtime_last_played
				about.played_seconds = minutes and minutes * 60
				about.last_played_unix_seconds = last and last > 0 and last or nil
				all[i] = { app_id = ("%d"):format(one.appid), about = about }
			end
			told(results.success(all))
		end)
	end
end
