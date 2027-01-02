-- The MediaPlayers of one MPD server, which is a single player.
--
-- Each command uses its own connection, because a connection that waits for changes ("idle" in MPD's protocol) accepts no other commands.
local media_player = require("players.player")
local results = require("results")
local streams = require("net.streams")

--: local PlaybackState = media_player.PlaybackState
--: local OperationSequence = results.OperationSequence
--: ResponseField = { key = String, value = String }
-- changes_state: whether to report a lost connection as "unclear". on_sent: called when the commands are sent. If it is set, the reply can take any time.
--: CommandOptions = { changes_state = Boolean, on_sent = Optional(Function({}, {})) }

local PLAYBACK_STATUS_BY_STATE = { play = "playing", pause = "paused", stop = "stopped" }
--: is(PLAYBACK_STATUS_BY_STATE, Map(String, media_player.PlaybackStatus))
local TIMEOUT_MS, RETRY_MS = 10000, 1000
local READ_ONLY = { changes_state = false, on_sent = nil } --: is(READ_ONLY, CommandOptions)
local CHANGES_STATE = { changes_state = true, on_sent = nil } --: is(CHANGES_STATE, CommandOptions)

-- connector: connects to the server. name: the player's name for display.
return function(event_loop, connector, name)
	--: is(event_loop, results.EventLoop); is(connector, streams.Connector); is(name, String)
	--: returns(media_player.MediaPlayers)

	-- Runs the commands in order and passes the fields of all their replies.
	local function run_commands(operation_sequence, commands, options, on_error, on_success)
		--: is(operation_sequence, OperationSequence); is(commands, List(String)); is(options, CommandOptions); is(on_error, Function({ results.ErrorResult }, {})); is(on_success, Function({ List(ResponseField) }, {}))
		--: returns()
		local is_finished, were_commands_sent, close = false, false, function() end
		local on_timeout = function() end
		local function finish()
			--: returns()
			is_finished = true
			event_loop.schedule(on_timeout, nil)
			close()
		end
		local function on_connection_lost(reason)
			--: is(reason, String)
			--: returns()
			if is_finished then return end
			finish()
			if options.changes_state and were_commands_sent then on_error({ discriminator = "unclear", error_message = reason }) else on_error({ discriminator = "not now", error_message = reason, retry_after_ms = nil }) end
		end
		on_timeout = function() on_connection_lost("MPD doesn't answer") end
		if not options.on_sent then event_loop.schedule(on_timeout, event_loop.now_ms() + TIMEOUT_MS) end
		local cancel_connecting = connector.open(function(stream, error_message)
			if not stream then return on_connection_lost(error_message or "it can't be reached") end
			local unparsed_text, response_fields, has_greeting = "", {}, false
			--: is(response_fields, List(ResponseField))
			local link = streams.create_link(stream, { on_data = function(data)
				unparsed_text = unparsed_text .. data
				while not is_finished do
					local line, remaining_text = unparsed_text:match("^([^\n]*)\n(.*)$")
					if not line or not remaining_text then return end
					unparsed_text = remaining_text
					if not has_greeting then
						if not line:find("^OK MPD ") then return on_connection_lost("this isn't MPD") end
						has_greeting = true
					elseif line == "OK" then
						finish()
						return on_success(response_fields)
					elseif line:find("^ACK ") then
						finish()
						return on_error(results.failed(line:match("^ACK %[.-%] {.-} (.*)$") or line))
					else
						local key, value = line:match("^([^:]+): (.*)$")
						if key and value then response_fields[#response_fields + 1] = { key = key, value = value } end
					end
				end
			end, on_ended = on_connection_lost, on_bytes_sent = nil })
			close = function() link:close() end
			were_commands_sent = true
			-- A command list ends at the first command that fails.
			link:send("command_list_begin\n" .. table.concat(commands, "\n") .. "\ncommand_list_end\n")
			if options.on_sent then options.on_sent() end
		end)
		operation_sequence.set_current_operation({ cancel = function()
			if is_finished then return end
			finish()
			cancel_connecting()
			if options.changes_state and were_commands_sent then on_error({ discriminator = "unclear", error_message = "it was stopped on the way" }) else on_error({ discriminator = "stopped" }) end
		end })
	end

	-- on_success(playback_state, has_queue): has_queue is false if the queue is empty, so that nothing can be played.
	local function read_state(operation_sequence, on_error, on_success)
		--: is(operation_sequence, OperationSequence); is(on_error, Function({ results.ErrorResult }, {})); is(on_success, Function({ PlaybackState, Boolean }, {}))
		--: returns()
		run_commands(operation_sequence, { "status", "currentsong" }, READ_ONLY, on_error, function(response_fields)
			local value_by_key, artist_names = {}, {}
			--: is(value_by_key, Map(String, String)); is(artist_names, List(String))
			for _, field in ipairs(response_fields) do
				if field.key == "Artist" then artist_names[#artist_names + 1] = field.value end
				value_by_key[field.key] = value_by_key[field.key] or field.value
			end
			local volume_percent = tonumber(value_by_key.volume or "")
			on_success({ playback_status = PLAYBACK_STATUS_BY_STATE[value_by_key.state or ""] or "stopped", title = value_by_key.Title or value_by_key.Name, artist_names = artist_names, album = value_by_key.Album, address = value_by_key.file,
				duration_seconds = tonumber(value_by_key.duration or ""), position_seconds = tonumber(value_by_key.elapsed or ""), volume = volume_percent and volume_percent >= 0 and volume_percent / 100 or nil }, (tonumber(value_by_key.playlistlength or "") or 0) > 0)
		end)
	end

	local function create_command_function(command)
		--: is(command, String)
		--: returns(Function({ results.ResultCallback(results.NoValue) }, { results.Operation }))
		return function(callback)
			--: is(callback, results.ResultCallback(results.NoValue))
			local operation_sequence = results.create_operation_sequence()
			run_commands(operation_sequence, { command }, CHANGES_STATE, callback, function() callback(results.success_without_value) end)
			return operation_sequence.operation
		end
	end

	local function read_playback_state(callback)
		--: is(callback, results.ResultCallback(PlaybackState))
		--: returns(results.Operation)
		local operation_sequence = results.create_operation_sequence()
		read_state(operation_sequence, callback, function(playback_state) callback(results.success(playback_state)) end)
		return operation_sequence.operation
	end
	local function play(callback)
		--: is(callback, results.ResultCallback(results.NoValue))
		--: returns(results.Operation)
		local operation_sequence = results.create_operation_sequence()
		read_state(operation_sequence, callback, function(_, has_queue)
			if not has_queue then return callback(results.failed("there is nothing to play")) end
			run_commands(operation_sequence, { "play" }, CHANGES_STATE, callback, function() callback(results.success_without_value) end)
		end)
		return operation_sequence.operation
	end
	local function seek_to(position_seconds, callback)
		--: is(position_seconds, Number); is(callback, results.ResultCallback(results.NoValue))
		--: returns(results.Operation)
		local operation_sequence = results.create_operation_sequence()
		read_state(operation_sequence, callback, function(playback_state)
			local duration_seconds = playback_state.duration_seconds
			if playback_state.playback_status == "stopped" then return callback(results.failed("nothing is playing")) end
			if position_seconds < 0 or duration_seconds and position_seconds > duration_seconds then return callback(results.failed("it isn't that long")) end
			run_commands(operation_sequence, { ("seekcur %.3f"):format(position_seconds) }, CHANGES_STATE, callback, function() callback(results.success_without_value) end)
		end)
		return operation_sequence.operation
	end
	local function set_volume(volume, callback)
		--: is(volume, Number); is(callback, results.ResultCallback(results.NoValue))
		--: returns(results.Operation)
		if volume < 0 or volume > 1 then return results.deliver_later(event_loop, callback, results.failed("a volume is from 0 to 1")) end
		return create_command_function(("setvol %d"):format(math.floor(volume * 100 + 0.5)))(callback)
	end

	local function subscribe_to_playback_state(unordered_listener)
		--: is(unordered_listener, results.EventListener(PlaybackState))
		--: returns(results.Operation)
		local listener, is_canceled, has_started_before = results.create_order_enforcing_listener(unordered_listener), false, false
		local idle_sequence, read_sequence = results.create_operation_sequence(), results.create_operation_sequence()
		local wait_for_change = function() end
		local function on_error(error_result)
			--: is(error_result, results.ErrorResult)
			--: returns()
			if is_canceled then return end
			listener.on_interrupted(results.error_message_from_result(error_result))
			event_loop.schedule(wait_for_change, event_loop.now_ms() + RETRY_MS)
		end
		wait_for_change = function()
			if is_canceled then return end
			-- "idle" reports changes since its connection was opened. The state is read after that, so that no change is missed.
			local idle_options = { changes_state = false, on_sent = function()
				read_state(read_sequence, on_error, function(playback_state)
					if is_canceled then return end
					listener.on_started({ can_have_missed_events = has_started_before })
					has_started_before = true
					listener.on_event(playback_state)
				end)
			end } --: is(idle_options, CommandOptions)
			run_commands(idle_sequence, { "idle player mixer playlist" }, idle_options, on_error, function() wait_for_change() end)
		end
		wait_for_change()
		return { cancel = function()
			is_canceled = true
			event_loop.schedule(wait_for_change, nil)
			idle_sequence.operation.cancel()
			read_sequence.operation.cancel()
		end }
	end

	return { list_players = function(callback)
		--: is(callback, results.ResultCallback(List(media_player.MediaPlayer)))
		local operation_sequence = results.create_operation_sequence()
		read_state(operation_sequence, callback, function(playback_state)
			-- MPD reports a volume only if its output has one.
			local player = { name = name, read_playback_state = read_playback_state, play = play, pause = create_command_function("pause 1"), stop = create_command_function("stop"), skip_to_next = create_command_function("next"),
				skip_to_previous = create_command_function("previous"), seek_to = seek_to, set_volume = playback_state.volume and set_volume or nil, subscribe_to_playback_state = subscribe_to_playback_state }
			--: is(player, media_player.MediaPlayer)
			callback(results.success({ player }))
		end)
		return operation_sequence.operation
	end }
end
