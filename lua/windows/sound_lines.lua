-- Implements the PlaybackDevice of audio_io.pcm_stream on Windows, for the default output device. If the user chooses another device, open
-- streams are interrupted, and new ones use that device. A thread in data/c/win/source/sound.c feeds the device, so the sound only has a
-- gap if this program is busy for longer than max_delay_ms.
-- TODO: Support recording. Windows doesn't ask the user for permission if a program isn't from its store, so show them that it happens
-- (audio_io.app_recordings).
local memories = require("bind.memory")
local results = require("results")
local pcm_stream = require("audio_io.pcm_stream")
local buffer_strings = require("windows.buffer_strings")
local event_loops = require("windows.event_loop")
local win = require("c.win")

--: PlaybackDeviceDependencies = { c = win.Library, memory = memories.Memory, event_loop = event_loops.WindowsEventLoop, now_ms = Function({}, { Number }) }
--: is_data_type(PlaybackDeviceDependencies)

return function(dependencies)
	--: is(dependencies, PlaybackDeviceDependencies)
	--: returns(pcm_stream.PlaybackDevice)
	local c, memory, event_loop = dependencies.c, dependencies.memory, dependencies.event_loop
	local error_message_from_code = buffer_strings(c, memory).error_message_from_code
	local results_event_loop = { now_ms = dependencies.now_ms, schedule = event_loop.schedule } --: is(results_event_loop, results.EventLoop)

	local function create_playback_stream(win_sound, channel_count, samples_per_second)
		--: is(win_sound, win.win_sound); is(channel_count, Number); is(samples_per_second, Number)
		--: returns(pcm_stream.PlaybackStream)
		local stream_info, active_listeners = memory.Doubles(c.WIN_SOUND_ABOUT), {} --: is(active_listeners, Map(results.EventListener(pcm_stream.PlaybackEvent), Boolean))
		-- is_room_reported: Whether the listeners had a "writable" event since samples were last written.
		local is_closed, is_room_reported, lost_samples, interruption_message = false, false, 0, nil --: is(interruption_message, Optional(String))
		local function update_stream_info()
			local has_succeeded, error_code = c.win_sound_about(win_sound, stream_info)
			if not has_succeeded and not interruption_message then interruption_message = "Windows ended it: " .. error_message_from_code(error_code) end
			lost_samples = lost_samples + stream_info:get(4)
		end
		local stop_watching = function() end --: is(stop_watching, Function({}, {}))
		local function notify_listeners(notify)
			--: is(notify, Function({ results.EventListener(pcm_stream.PlaybackEvent) }, {}))
			--: returns()
			local listeners = {} --: is(listeners, List(results.EventListener(pcm_stream.PlaybackEvent)))
			for listener in pairs(active_listeners) do listeners[#listeners + 1] = listener end
			for _, listener in ipairs(listeners) do if active_listeners[listener] and not is_closed then notify(listener) end end
		end
		stop_watching = event_loop.watch(function() return not interruption_message and not is_room_reported and next(active_listeners) ~= nil and c.win_sound_has_room(win_sound) ~= 0 end, function()
			update_stream_info()
			local error_message = interruption_message
			if error_message then return notify_listeners(function(listener) listener.on_interrupted(error_message) end) end
			is_room_reported = true
			local writable_samples, missed_samples = stream_info:get(1), lost_samples
			lost_samples = 0
			if missed_samples > 0 then notify_listeners(function(listener) listener.on_event({ discriminator = "underrun", lost_samples = missed_samples }) end) end
			notify_listeners(function(listener) listener.on_event({ discriminator = "writable", writable_samples = writable_samples }) end)
		end)
		local playback_stream = { samples_per_second = samples_per_second, channels = channel_count, has_exclusive_access = false, subscribe = function(listener)
			--: is(listener, results.EventListener(pcm_stream.PlaybackEvent))
			local is_canceled = false
			event_loop.schedule(function()
				if is_canceled or is_closed then return end
				if interruption_message then return listener.on_interrupted(interruption_message) end
				active_listeners[listener], is_room_reported = true, false
				listener.on_started({ can_have_missed_events = false })
			end, dependencies.now_ms())
			return { cancel = function() is_canceled, active_listeners[listener] = true, nil end }
		end, write = function(samples, sample_count)
			--: is(samples, memories.Floats); is(sample_count, Number)
			if is_closed or interruption_message or sample_count <= 0 then return 0 end
			is_room_reported = false
			return (c.win_sound_write(win_sound, samples:subarray(0, sample_count * channel_count))) or 0
		end, mark_samples_complete = function() if not is_closed then c.win_sound_rest(win_sound) end end, get_delay_samples = function()
			if is_closed or interruption_message then return 0 end
			update_stream_info()
			return stream_info:get(2)
		end, is_delay_complete = function()
			if is_closed or interruption_message then return false end
			update_stream_info()
			return stream_info:get(3) == 1
		end, set_delay = nil, close = function()
			if is_closed then return end
			is_closed = true
			stop_watching()
			c.win_sound_close(win_sound)
		end } --: is(playback_stream, pcm_stream.PlaybackStream)
		return playback_stream
	end

	local function open_stream(stream_options, callback)
		--: is(stream_options, pcm_stream.PcmStreamOptions); is(callback, results.ResultCallback(pcm_stream.PlaybackStream))
		--: returns(results.Operation)
		local win_sound, error_code = c.win_sound_open(stream_options.channels, stream_options.max_delay_ms)
		if not win_sound then return results.deliver_later(results_event_loop, callback, results.failed("no sound: " .. error_message_from_code(error_code))) end
		local stream_info, stop_watching, is_reported = memory.Doubles(c.WIN_SOUND_ABOUT), function() end, false --: is(stop_watching, Function({}, {}))
		local function finish(result)
			--: is(result, results.Result(pcm_stream.PlaybackStream))
			--: returns()
			if is_reported then return end
			is_reported = true
			stop_watching()
			local has_succeeded = result.discriminator == "done"
			if not has_succeeded then c.win_sound_close(win_sound) end
			callback(result)
		end
		stop_watching = event_loop.watch(function() return c.win_sound_has_room(win_sound) ~= 0 end, function()
			local has_succeeded, open_error_code = c.win_sound_about(win_sound, stream_info)
			if has_succeeded then return finish(results.success(create_playback_stream(win_sound, stream_options.channels, stream_info:get(0)))) end
			-- The user may connect an output device later.
			if open_error_code ~= c.WIN_NOT_YET then finish({ discriminator = "not now", error_message = "no speaker can be had: " .. error_message_from_code(open_error_code), retry_after_ms = nil }) end
		end)
		local operation = { cancel = function() event_loop.schedule(function() finish({ discriminator = "stopped" }) end, dependencies.now_ms()) end } --: is(operation, results.Operation)
		return operation
	end
	local playback_device = { name = "Windows", open_stream = open_stream } --: is(playback_device, pcm_stream.PlaybackDevice)
	return playback_device
end
