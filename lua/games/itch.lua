-- A library (games.game) of the games that are installed with the itch.io app, through butlerd, the daemon of its command-line tool butler
-- (net.butlerd).
-- Each launched game has its own connection, because butlerd's requests and notifications don't tell which call they are for. Closing the
-- connection ends the game, so games also end with this app.
-- Games that run in a browser aren't supported: butlerd's request HTMLLaunch gets no result.
local butlerd = require("services.butlerd")
local games = require("games.game")
local json = require("web.json")
local results_from_responses = require("services.results_from_responses")
local results = require("results")
local schema = require("net.json_schema")
local services = require("net.service")
local rfc3339 = require("services.rfc3339")

-- Opens a new connection. The parameters are the `answer` and `hear` options of net.butlerd: they receive butlerd's requests and its
-- notifications.
--: ConnectToButlerd = Function({ Function({ String, schema.Fields }, { Optional(json.Json) }), Function({ String, schema.Fields }, {}) }, { services.Connection })
-- is_license_accepted(license_text): Returns whether the user accepts the license that a game shows before its first launch.
--: ItchOptions = { event_loop = results.EventLoop, connect = ConnectToButlerd, is_license_accepted = Function({ String }, { Boolean }) }
--: local EndCallback = results.ResultCallback(results.NoValue)
--: local Operation = results.Operation

return function(options)
	--: is(options, ItchOptions)
	local event_loop, sessions_by_cave_id = options.event_loop, {}
	--: is(sessions_by_cave_id, Map(String, List(games.GameSession)))
	local connection = options.connect(function() return nil end, function() end)

	local function launch(cave_id, callback)
		--: is(cave_id, String)
		--: is(callback, results.ResultCallback(games.GameSession))
		--: returns(Operation)
		local end_callbacks, end_result, is_launch_reported, is_quit_requested = {}, nil, false, false
		--: is(end_callbacks, List(EndCallback)); is(end_result, Optional(results.Result(results.NoValue)))
		local cave_sessions = sessions_by_cave_id[cave_id] or {}
		sessions_by_cave_id[cave_id] = cave_sessions
		local session = nil
		--: is(session, Optional(games.GameSession))
		local game_connection = options.connect(function(method_name, arguments)
			if method_name == "AcceptLicense" then return { discriminator = "object", fields = { accept = options.is_license_accepted(schema.text_from_json(arguments.text) or "") } } end
			-- The first action in the game's manifest.
			if method_name == "PickManifestAction" then return { discriminator = "object", fields = { index = 0 } } end
			return nil
		end, function(notification_name)
			local launched_session = session
			if notification_name ~= "LaunchRunning" or is_launch_reported or not launched_session then return end
			is_launch_reported = true
			cave_sessions[#cave_sessions + 1] = launched_session
			callback(results.success(launched_session))
		end)
		local function close_connection() if game_connection.close then game_connection.close() end end
		local function wait_for_end(on_ended)
			--: is(on_ended, EndCallback)
			--: returns(Operation)
			local result = end_result
			if result then return results.deliver_later(event_loop, on_ended, result) end
			end_callbacks[#end_callbacks + 1] = on_ended
			return { cancel = function() for index, end_callback in ipairs(end_callbacks) do if end_callback == on_ended then return table.remove(end_callbacks, index) end end end }
		end
		local new_session = { wait_for_end = wait_for_end, quit = function(on_ended)
			is_quit_requested = true
			close_connection()
			return wait_for_end(on_ended)
		end } --: is(new_session, games.GameSession)
		session = new_session
		local launch_call = butlerd.Launch(game_connection, { caveId = cave_id }, function(_, outcome)
			local result = (outcome.discriminator == "answer" or is_quit_requested) and results.success_without_value or results_from_responses.error_result_from_outcome(outcome, true)
			end_result = result
			for index, cave_session in ipairs(cave_sessions) do if cave_session == new_session then
				table.remove(cave_sessions, index)
				break
			end end
			for _, on_ended in ipairs(end_callbacks) do on_ended(result) end
			event_loop.schedule(close_connection, event_loop.now_ms())
			if is_launch_reported then return end
			is_launch_reported = true
			if result.discriminator == "done" then callback(results.success(new_session)) else callback(result) end
		end)
		return { cancel = function()
			is_launch_reported = true
			launch_call.cancel()
			close_connection()
		end }
	end

	local function entry_from_cave(cave)
		--: is(cave, butlerd.Cave)
		--: returns(Optional(games.LibraryEntry))
		local cave_id, game, stats, install_info = cave.id, cave.game, cave.stats, cave.installInfo
		local title = game and game.title
		if not cave_id or not title then return nil end
		local metadata, last_touched_at = games.create_metadata(title), stats and stats.lastTouchedAt
		metadata.description = game and game.shortText or ""
		metadata.played_seconds = stats and stats.secondsRun
		metadata.last_played_unix_seconds = last_touched_at and rfc3339.unix_seconds_from_timestamp(last_touched_at) or nil
		metadata.size_bytes = install_info and install_info.installedSize
		return { key = cave_id, metadata = metadata, installed_game = { launch = function(callback) return launch(cave_id, callback) end, list_running_sessions = function(callback)
			local session_list = {}
			--: is(session_list, List(games.GameSession))
			for index, cave_session in ipairs(sessions_by_cave_id[cave_id] or {}) do session_list[index] = cave_session end
			return results.deliver_later(event_loop, callback, results.success(session_list))
		end }, install = nil, uninstall = function(callback)
			return butlerd.Uninstall_Perform(connection, { caveId = cave_id }, function(_, outcome) if outcome.discriminator == "answer" then callback(results.success_without_value) else callback(results_from_responses.error_result_from_outcome(outcome, true)) end end)
		end, saves_folder = nil, list_mods = nil, language = nil, launch_options = {} }
	end

	return { name = "itch.io", list_games = function(callback)
		local operation_sequence, entries = results.create_operation_sequence(), {}
		--: is(entries, List(games.LibraryEntry))
		local function fetch_page(cursor)
			--: is(cursor, Optional(String))
			--: returns()
			operation_sequence.set_current_operation(butlerd.Fetch_Caves(connection, { limit = 100, cursor = cursor }, function(response, outcome)
				if outcome.discriminator ~= "answer" or not response then return callback(results_from_responses.error_result_from_outcome(outcome, false)) end
				for _, cave in ipairs(response.items or {}) do
					local entry = entry_from_cave(cave)
					if entry then entries[#entries + 1] = entry end
				end
				local next_cursor = response.nextCursor
				if next_cursor and next_cursor ~= "" then return fetch_page(next_cursor) end
				callback(results.success_with_data_losses(entries, {}))
			end))
		end
		fetch_page(nil)
		return operation_sequence.operation
	end, find_game = function(key, callback)
		return butlerd.Fetch_Cave(connection, { caveId = key, profileId = nil }, results_from_responses.create_response_callback(false, callback, function(response)
			--: is(response, butlerd.Fetch_Cave_result)
			callback(results.success(response.cave and entry_from_cave(response.cave)))
		end))
	end }
end
