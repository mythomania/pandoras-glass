-- Lists all games of a Steam account through the Steam Web API, including those that aren't installed.
local games = require("games.game")
local results_from_responses = require("services.results_from_responses")
local results = require("results")
local services = require("net.service")
local steam = require("games.steam")
local steam_web = require("services.steam_web")

-- Returns a function for SteamOptions.list_owned_games of games.steam.
-- connection: To the service in services.steam_web. api_key: The user's key from https://steamcommunity.com/dev/apikey.
return function(connection, api_key, steam_id)
	--: is(connection, services.Connection)
	--: is(api_key, results.Password(String))
	--: is(steam_id, String)
	return function(callback)
		--: is(callback, results.ResultCallback(List(steam.OwnedGame)))
		return steam_web.getOwnedGames(connection, { key = api_key, steamid = steam_id, include_appinfo = true, include_played_free_games = true }, function(response, outcome)
			if not response then return callback(results_from_responses.error_result_from_outcome(outcome, false)) end
			local response_games = response.response.games
			-- If the account keeps its games private, the response is a success without a list.
			if not response_games then return callback(results.failed("Steam doesn't say which games these are, as that is private there")) end
			local owned_games = {}
			--: is(owned_games, List(steam.OwnedGame))
			for i, response_game in ipairs(response_games) do
				local metadata, played_minutes, last_played_unix_seconds = games.create_metadata(response_game.name or ""), response_game.playtime_forever, response_game.rtime_last_played
				metadata.played_seconds = played_minutes and played_minutes * 60
				metadata.last_played_unix_seconds = last_played_unix_seconds and last_played_unix_seconds > 0 and last_played_unix_seconds or nil
				owned_games[i] = { app_id = ("%d"):format(response_game.appid), metadata = metadata }
			end
			callback(results.success(owned_games))
		end)
	end
end
