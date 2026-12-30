-- A library (games.game) of games that are part of this app, such as games.minesweeper. Launching one doesn't start another program.
-- played_seconds only counts sessions since the library was created.
local games = require("games.game")
local results = require("results")

-- metadata.title: Also the key in the library, so it has to be unique.
-- start(on_ended): Shows the game and returns a function that closes it. Calls on_ended when the user closes or finishes the game, but not
--   when the returned function is called.
--: BuiltInGame = { metadata = games.GameMetadata, start = Function({ Function({}, {}) }, { Function({}, {}) }) }
--: BuiltInGamesOptions = { event_loop = results.EventLoop, library_name = String, built_in_games = List(BuiltInGame) }

return function(options)
	--: is(options, BuiltInGamesOptions)
	local event_loop, entries = options.event_loop, {}
	--: is(entries, List(games.LibraryEntry))
	for i, built_in_game in ipairs(options.built_in_games) do
		local running_sessions, total_played_seconds = {}, 0
		--: is(running_sessions, List(games.GameSession))
		entries[i] = { key = built_in_game.metadata.title, metadata = built_in_game.metadata, installed_game = { launch = function(callback)
			local is_running, end_callbacks, stop, started_at_ms = true, {}, nil, event_loop.now_ms()
			--: is(end_callbacks, List(results.ResultCallback(results.NoValue))); is(stop, Optional(Function({}, {})))
			local session = nil
			--: is(session, Optional(games.GameSession))
			local function finish_session()
				if not is_running then return end
				is_running = false
				total_played_seconds = total_played_seconds + (event_loop.now_ms() - started_at_ms) / 1000
				built_in_game.metadata.played_seconds = total_played_seconds
				for index, running_session in ipairs(running_sessions) do if running_session == session then
					table.remove(running_sessions, index)
					break
				end end
				for _, on_ended in ipairs(end_callbacks) do on_ended(results.success_without_value) end
			end
			local function wait_for_end(on_ended)
				--: is(on_ended, results.ResultCallback(results.NoValue))
				--: returns(results.Operation)
				if not is_running then return results.deliver_later(event_loop, on_ended, results.success_without_value) end
				end_callbacks[#end_callbacks + 1] = on_ended
				return { cancel = function() for index, end_callback in ipairs(end_callbacks) do if end_callback == on_ended then return table.remove(end_callbacks, index) end end end }
			end
			local new_session = { wait_for_end = wait_for_end, quit = function(on_ended)
				--: is(on_ended, results.ResultCallback(results.NoValue))
				local operation = wait_for_end(on_ended)
				if is_running then
					if stop then stop() end
					event_loop.schedule(finish_session, event_loop.now_ms())
				end
				return operation
			end } --: is(new_session, games.GameSession)
			session = new_session
			running_sessions[#running_sessions + 1] = new_session
			stop = built_in_game.start(finish_session)
			return results.deliver_later(event_loop, callback, results.success(new_session))
		end, list_running_sessions = function(callback)
			local session_list = {}
			--: is(session_list, List(games.GameSession))
			for index, running_session in ipairs(running_sessions) do session_list[index] = running_session end
			return results.deliver_later(event_loop, callback, results.success(session_list))
		end }, install = nil, uninstall = nil, saves_folder = nil, list_mods = nil, language = nil, launch_options = {} }
	end
	return { name = options.library_name, list_games = function(callback) return results.deliver_later(event_loop, callback, results.success_with_data_losses(entries, {})) end, find_game = function(key, callback)
		local matching_entry = nil
		--: is(matching_entry, Optional(games.LibraryEntry))
		for _, entry in ipairs(entries) do if entry.key == key then matching_entry = entry end end
		return results.deliver_later(event_loop, callback, results.success(matching_entry))
	end }
end
