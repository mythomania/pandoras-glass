-- The MediaPlayers of a D-Bus bus: the programs with a name below org.mpris.MediaPlayer2 (MPRIS).
--
-- If a program doesn't say whether it can do something, this assumes that it can.
local results_from_bus_calls = require("services.results_from_bus_calls")
local call_errors = require("dbus.call_errors")
local calls = require("dbus.calls")
local marshaling = require("dbus.marshaling")
local media_player = require("players.player")
local org_mpris_MediaPlayer2 = require("dbus.made.org_mpris_MediaPlayer2")
local org_mpris_MediaPlayer2_Player = require("dbus.made.org_mpris_MediaPlayer2_Player")
local results = require("results")
local service = require("dbus.service")
local variant_values = require("dbus.variant_values")

--: local PlaybackState = media_player.PlaybackState

local BUS_NAME_PREFIX, OBJECT_PATH = "org.mpris.MediaPlayer2.", "/org/mpris/MediaPlayer2"
local CALL_OPTIONS = { timeout_ms = results_from_bus_calls.CALL_TIMEOUT_MS, no_start = true }
--: is(CALL_OPTIONS, service.CallOptions)
local PLAYBACK_STATUS_BY_MPRIS_NAME = { Playing = "playing", Paused = "paused", Stopped = "stopped" }
--: is(PLAYBACK_STATUS_BY_MPRIS_NAME, Map(String, media_player.PlaybackStatus))
local MICROSECONDS_PER_SECOND = 1e6

local function seconds_from_microseconds(microseconds)
	--: is(microseconds, Optional(marshaling.Integer64))
	--: returns(Optional(Number))
	local number = microseconds and tonumber(microseconds)
	return number and number / MICROSECONDS_PER_SECOND or nil
end

local function playback_state_from_properties(properties)
	--: is(properties, org_mpris_MediaPlayer2_Player.Properties)
	--: returns(PlaybackState)
	local metadata, artist_names = properties.Metadata or {}, {}
	--: is(artist_names, List(String))
	local function find_text(key)
		--: is(key, String)
		--: returns(Optional(String))
		local value = variant_values.find_value(metadata, key)
		local text = value and variant_values.as_text(value)
		return text ~= "" and text or nil
	end
	local artists = variant_values.find_value(metadata, "xesam:artist")
	for _, artist in ipairs(artists and variant_values.as_items(artists) or {}) do
		local artist_name = variant_values.as_text(artist)
		if artist_name and artist_name ~= "" then artist_names[#artist_names + 1] = artist_name end
	end
	local length = variant_values.find_value(metadata, "mpris:length")
	return { playback_status = PLAYBACK_STATUS_BY_MPRIS_NAME[properties.PlaybackStatus or ""] or "stopped", title = find_text("xesam:title"), artist_names = artist_names, album = find_text("xesam:album"), address = find_text("xesam:url"),
		duration_seconds = seconds_from_microseconds(length and variant_values.as_whole(length)), position_seconds = seconds_from_microseconds(properties.Position), volume = properties.Volume }
end

return function(event_loop, bus)
	--: is(event_loop, results.EventLoop); is(bus, service.Bus)
	--: returns(media_player.MediaPlayers)
	local function create_player(object, name, properties)
		--: is(object, service.ObjectProxy); is(name, String); is(properties, org_mpris_MediaPlayer2_Player.Properties)
		--: returns(media_player.MediaPlayer)
		local function read_playback_state(callback)
			--: is(callback, results.ResultCallback(PlaybackState))
			--: returns(results.Operation)
			local operation_sequence = results.create_operation_sequence()
			local subscription = { stop = function() end }
			-- The first event of a subscription has all properties.
			results_from_bus_calls.run_call(operation_sequence, false, function(on_reply)
				local new_subscription = org_mpris_MediaPlayer2_Player.follow(object, CALL_OPTIONS, function(current_properties, problem)
					subscription.stop()
					on_reply(current_properties, problem)
				end)
				subscription.stop = new_subscription.stop
				return new_subscription.stop
			end, callback, function(current_properties) callback(results.success(playback_state_from_properties(current_properties))) end)
			return operation_sequence.operation
		end
		local function create_call_function(call)
			--: is(call, Function({ service.ObjectProxy, service.CallOptions, Function({ Optional(calls.EmptyReply), Optional(call_errors.Problem) }, {}) }, { Function({}, {}) }))
			--: returns(Function({ results.ResultCallback(results.NoValue) }, { results.Operation }))
			return function(callback) return results_from_bus_calls.start_operation_without_value(function(on_reply) return call(object, CALL_OPTIONS, on_reply) end, callback) end
		end
		local function seek_to(position_seconds, callback)
			--: is(position_seconds, Number); is(callback, results.ResultCallback(results.NoValue))
			--: returns(results.Operation)
			local operation_sequence = results.create_operation_sequence()
			results_from_bus_calls.run_call(operation_sequence, false, function(on_reply) return org_mpris_MediaPlayer2_Player.read.Metadata(object, CALL_OPTIONS, on_reply) end, callback, function(metadata)
				local track_id_value, length_value = variant_values.find_value(metadata, "mpris:trackid"), variant_values.find_value(metadata, "mpris:length")
				local track_id, duration_seconds = track_id_value and variant_values.as_text(track_id_value), seconds_from_microseconds(length_value and variant_values.as_whole(length_value))
				if not track_id then return callback(results.failed("nothing is playing")) end
				-- Players ignore a position after the end without an error.
				if position_seconds < 0 or duration_seconds and position_seconds > duration_seconds then return callback(results.failed("it isn't that long")) end
				results_from_bus_calls.run_call(operation_sequence, true, function(on_reply) return org_mpris_MediaPlayer2_Player.call.SetPosition(object, track_id, math.floor(position_seconds * MICROSECONDS_PER_SECOND), CALL_OPTIONS, on_reply) end, callback, function() callback(results.success_without_value) end)
			end)
			return operation_sequence.operation
		end
		local function set_volume(volume, callback)
			--: is(volume, Number); is(callback, results.ResultCallback(results.NoValue))
			--: returns(results.Operation)
			if volume < 0 or volume > 1 then return results.deliver_later(event_loop, callback, results.failed("a volume is from 0 to 1")) end
			return results_from_bus_calls.start_operation_without_value(function(on_reply) return org_mpris_MediaPlayer2_Player.write.Volume(object, volume, CALL_OPTIONS, on_reply) end, callback)
		end
		local function play(callback)
			--: is(callback, results.ResultCallback(results.NoValue))
			--: returns(results.Operation)
			local operation_sequence = results.create_operation_sequence()
			-- If there is nothing to play, Play does nothing and returns no error.
			results_from_bus_calls.run_call(operation_sequence, false, function(on_reply) return org_mpris_MediaPlayer2_Player.read.CanPlay(object, CALL_OPTIONS, on_reply) end, callback, function(can_play)
				if not can_play then return callback(results.failed("there is nothing to play")) end
				results_from_bus_calls.run_call(operation_sequence, true, function(on_reply) return org_mpris_MediaPlayer2_Player.call.Play(object, CALL_OPTIONS, on_reply) end, callback, function() callback(results.success_without_value) end)
			end)
			return operation_sequence.operation
		end
		local function subscribe_to_playback_state(unordered_listener)
			--: is(unordered_listener, results.EventListener(PlaybackState))
			--: returns(results.Operation)
			local listener, has_started_before = results.create_order_enforcing_listener(unordered_listener), false
			local property_subscription = org_mpris_MediaPlayer2_Player.follow(object, CALL_OPTIONS, function(current_properties, problem)
				if not current_properties then return listener.on_interrupted(problem and problem.text or "it no longer exists") end
				listener.on_started({ can_have_missed_events = has_started_before })
				has_started_before = true
				listener.on_event(playback_state_from_properties(current_properties))
			end)
			-- Changes of Position aren't reported, only seeking is.
			local unsubscribe_from_seeked = org_mpris_MediaPlayer2_Player.hear.Seeked(object, function(signal) if signal then property_subscription.refresh() end end)
			return { cancel = function()
				property_subscription.stop()
				unsubscribe_from_seeked()
			end }
		end
		return { name = name, read_playback_state = read_playback_state, play = play, pause = create_call_function(org_mpris_MediaPlayer2_Player.call.Pause), stop = create_call_function(org_mpris_MediaPlayer2_Player.call.Stop),
			skip_to_next = properties.CanGoNext ~= false and create_call_function(org_mpris_MediaPlayer2_Player.call.Next) or nil, skip_to_previous = properties.CanGoPrevious ~= false and create_call_function(org_mpris_MediaPlayer2_Player.call.Previous) or nil,
			seek_to = properties.CanSeek ~= false and seek_to or nil, set_volume = properties.Volume and set_volume or nil, subscribe_to_playback_state = subscribe_to_playback_state }
	end

	return { list_players = function(callback)
		--: is(callback, results.ResultCallback(List(media_player.MediaPlayer)))
		local operation_sequence, is_finished = results.create_operation_sequence(), false
		operation_sequence.set_current_operation({ cancel = function()
			if is_finished then return end
			is_finished = true
			callback({ discriminator = "stopped" })
		end })
		bus.names(function(bus_names, problem)
			if is_finished then return end
			if not bus_names then
				is_finished = true
				return callback(results_from_bus_calls.error_result_from_problem(problem, false))
			end
			local remaining_objects, players = {}, {}
			--: is(remaining_objects, List(service.ObjectProxy)); is(players, List(media_player.MediaPlayer))
			for _, bus_name in ipairs(bus_names) do if bus_name.has_owner and bus_name.name:sub(1, #BUS_NAME_PREFIX) == BUS_NAME_PREFIX then remaining_objects[#remaining_objects + 1] = bus.service(bus_name.name).object(OBJECT_PATH) end end
			local function read_next_player()
				--: returns()
				local object = table.remove(remaining_objects, 1)
				if not object then
					is_finished = true
					return callback(results.success(players))
				end
				org_mpris_MediaPlayer2.read.Identity(object, CALL_OPTIONS, function(name)
					if is_finished then return end
					local subscription, has_reply = { stop = function() end }, false
					local new_subscription = org_mpris_MediaPlayer2_Player.follow(object, CALL_OPTIONS, function(properties)
						if has_reply or is_finished then return end
						has_reply = true
						subscription.stop()
						-- Programs that have ended meanwhile or don't reply are left out.
						if properties then players[#players + 1] = create_player(object, name or object.service:sub(#BUS_NAME_PREFIX + 1), properties) end
						read_next_player()
					end)
					subscription.stop = new_subscription.stop
				end)
			end
			read_next_player()
		end)
		return operation_sequence.operation
	end }
end
