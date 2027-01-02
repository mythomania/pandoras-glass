-- Playback and capture devices for everything that ALSA's library can open. audio_io.alsa_card_streams, audio_io.jack_alsa_plugin_streams and audio_io.pipewire_alsa_plugin_streams are built on it. For a sound server, ALSA's plugin
-- does the realtime work, in C.
--
-- After an underrun, playback continues at the device's current position.
local alsa_process = require("audio_io.alsa_process")
local app_recordings = require("audio_io.app_recordings")
local memories = require("bind.memory")
local pcm_stream = require("audio_io.pcm_stream")
local protocol = require("library_process.protocol")
local results = require("results")

local max, min = math.max, math.min
local get_number_field = alsa_process.get_number_field

--: local Floats = memories.Floats
--: local Value = protocol.Value

-- pcm_name, definition, jack_ports: the arguments `name`, `definition` and `ports` of "open" in library_process/alsa.lua.
--: AlsaPcm = { pcm_name = String, definition = String, jack_ports = String }
-- process: not used for anything else.
-- name: for display.
-- find_pcm(channels): returns nil and an error message if there is none with this number of channels.
-- is_sound_server: other programs can use the device at the same time, the server chooses the delay, and a stream that can't be opened now may be available later. The process then ends with its last stream, because what it knows about a
--   server is useless once that has ended.
--: PlaybackDeviceOptions = { process = alsa_process.AlsaProcess, name = String, find_pcm = Function({ Number }, { Optional(AlsaPcm), Optional(String) }), is_sound_server = Boolean, event_loop = results.EventLoop, memory = memories.Memory }
--: is_data_type(PlaybackDeviceOptions)
-- recordings: lists the streams while they capture. nil if the sound server lists them.
--: CaptureDeviceOptions = { process = alsa_process.AlsaProcess, name = String, find_pcm = Function({ Number }, { Optional(AlsaPcm), Optional(String) }), is_sound_server = Boolean, event_loop = results.EventLoop, memory = memories.Memory, recordings = Optional(app_recordings.AppRecordings) }
--: is_data_type(CaptureDeviceOptions)
--: extends(CaptureDeviceOptions, PlaybackDeviceOptions)

-- id, samples_per_second, subdevice_count, process_id: 0 until the stream is open.
-- end_reason: nil if the stream is open or was closed by its owner.
-- delay_samples: as measured at measured_at_ms.
--: AlsaStream = { id = Number, samples_per_second = Number, subdevice_count = Number, process_id = Number, is_ended = Boolean, end_reason = Optional(String), delay_samples = Number, measured_at_ms = Number, is_delay_complete = Boolean, callback_reference = protocol.CallbackReference, on_interrupted = Function({ String }, {}) }
-- open(stream, options, callback): fills in the fields that are 0 before.
--: StreamOpener = { create_stream = Function({ Function({ List(Value) }, {}), Function({ String }, {}) }, { AlsaStream }), open = Function({ AlsaStream, pcm_stream.PcmStreamOptions, results.ResultCallback(results.NoValue) }, { results.Operation }), interrupt = Function({ AlsaStream, String }, {}), close = Function({ AlsaStream }, {}) }
--: function StreamSubscription(T) return { listener = results.EventListener(T), is_canceled = Boolean } end

local M = {}

-- A sound server that hangs would otherwise block forever.
local SERVER_OPEN_TIMEOUT_MS = 5000
local BYTES_PER_SAMPLE = 4

local function number_from_value(value)
	--: is(value, Optional(Value))
	--: returns(Number)
	return type(value) == "number" and value or 0
end

local function ignore_result() end --: is(ignore_result, results.ResultCallback(List(Value)))

local function publish(subscriptions, event)
	--: is(subscriptions, List(StreamSubscription(T))); is(event, T)
	--: returns()
	for _, subscription in ipairs({ unpack(subscriptions) }) do if not subscription.is_canceled then subscription.listener.on_event(event) end end
end
local function interrupt_all(subscriptions, reason)
	--: is(subscriptions, List(StreamSubscription(T))); is(reason, String)
	--: returns()
	for _, subscription in ipairs({ unpack(subscriptions) }) do if not subscription.is_canceled then subscription.listener.on_interrupted(reason) end end
end
local function cancel_subscription(subscriptions, subscription)
	--: is(subscriptions, List(StreamSubscription(T))); is(subscription, StreamSubscription(T))
	--: returns()
	subscription.is_canceled = true
	for index, other in ipairs(subscriptions) do if other == subscription then table.remove(subscriptions, index) break end end
end

-- Handles what playback and capture have in common: opening streams, and ending them together with their process.
local function create_stream_opener(options, is_capture)
	--: is(options, PlaybackDeviceOptions); is(is_capture, Boolean)
	--: returns(StreamOpener)
	local process, event_loop = options.process, options.event_loop
	local open_streams, pending_open_count = {}, 0 --: is(open_streams, Map(AlsaStream, Boolean))
	local function close_unused_process() if pending_open_count == 0 and not next(open_streams) then process.close() end end
	local function schedule_closing_unused_process() if options.is_sound_server then event_loop.schedule(close_unused_process, event_loop.now_ms()) end end

	local function end_stream(stream, end_reason)
		--: is(stream, AlsaStream); is(end_reason, Optional(String))
		--: returns()
		stream.is_ended, stream.end_reason = true, end_reason
		open_streams[stream] = nil
		process.release_callback_reference(stream.callback_reference)
		if not next(open_streams) then schedule_closing_unused_process() end
	end
	local function interrupt(stream, reason)
		--: is(stream, AlsaStream); is(reason, String)
		--: returns()
		if stream.is_ended then return end
		end_stream(stream, reason)
		stream.on_interrupted(reason)
	end
	local function close(stream)
		--: is(stream, AlsaStream)
		--: returns()
		if stream.is_ended then return end
		end_stream(stream, nil)
		process.change("close", { stream.id }, ignore_result)
	end
	process.subscribe_to_exit(function(reason)
		local streams = {} --: is(streams, List(AlsaStream))
		for stream in pairs(open_streams) do streams[#streams + 1] = stream end
		for _, stream in ipairs(streams) do interrupt(stream, reason) end
	end)

	local function create_stream(on_message, on_interrupted)
		--: is(on_message, Function({ List(Value) }, {})); is(on_interrupted, Function({ String }, {}))
		--: returns(AlsaStream)
		local stream = nil --: is(stream, Optional(AlsaStream))
		local callback_reference = process.create_callback_reference(function(message)
			if not stream or stream.is_ended then return end
			if message[1] == "over" then interrupt(stream, tostring(message[2])) else on_message(message) end
		end)
		local created_stream = { id = 0, samples_per_second = 0, subdevice_count = 0, process_id = 0, is_ended = false, end_reason = nil, delay_samples = 0, measured_at_ms = event_loop.now_ms(), is_delay_complete = false, callback_reference = callback_reference, on_interrupted = on_interrupted } --: is(created_stream, AlsaStream)
		stream = created_stream
		return created_stream
	end

	local function open(stream, stream_options, callback)
		--: is(stream, AlsaStream); is(stream_options, pcm_stream.PcmStreamOptions); is(callback, results.ResultCallback(results.NoValue))
		--: returns(results.Operation)
		local function fail(error_message)
			--: is(error_message, String)
			--: returns(results.Operation)
			process.release_callback_reference(stream.callback_reference)
			return results.deliver_later(event_loop, callback, results.failed(error_message))
		end
		local channels = stream_options.channels
		if channels ~= 1 and channels ~= 2 and channels ~= 6 and channels ~= 8 then return fail("a stream has 1, 2, 6 or 8 channels, not " .. channels) end
		if not (stream_options.max_delay_ms > 0) then return fail("a delay is more than 0 ms") end
		local pcm, error_message = options.find_pcm(channels)
		if not pcm then return fail(error_message or "there is no such device") end

		pending_open_count = pending_open_count + 1
		local is_answered, is_timed_out, is_canceled = false, false, false
		local function on_timeout()
			if is_answered then return end
			-- The process itself is blocked, with all its streams.
			is_timed_out = true
			process.close()
		end
		if options.is_sound_server then event_loop.schedule(on_timeout, event_loop.now_ms() + SERVER_OPEN_TIMEOUT_MS) end
		process.change("open", { pcm.pcm_name, pcm.definition, is_capture, channels, stream_options.max_delay_ms, stream.callback_reference, pcm.jack_ports }, function(result)
			pending_open_count, is_answered = pending_open_count - 1, true
			event_loop.schedule(on_timeout, nil)
			if result.discriminator ~= "done" then
				schedule_closing_unused_process()
				process.release_callback_reference(stream.callback_reference)
				if is_canceled then return callback({ discriminator = "stopped" }) end
				if is_timed_out then return callback({ discriminator = "not now", error_message = "the sound server doesn't answer" }) end
				if options.is_sound_server and result.discriminator == "failed" then return callback({ discriminator = "not now", error_message = result.error_message }) end
				return callback(result)
			end
			local properties = alsa_process.fields_from_value(result.value[1])
			stream.id, stream.samples_per_second = get_number_field(properties, "number"), get_number_field(properties, "rate")
			stream.subdevice_count, stream.process_id = get_number_field(properties, "subdevices"), get_number_field(properties, "process")
			if stream.is_ended then schedule_closing_unused_process() else open_streams[stream] = true end
			if is_canceled then
				close(stream)
				return callback({ discriminator = "stopped" })
			end
			callback(results.success_without_value)
		end)
		return { cancel = function() is_canceled = true end }
	end
	return { create_stream = create_stream, open = open, interrupt = interrupt, close = close }
end

-- Returns nil for sound servers, which choose the delay themselves.
local function create_set_delay(options, stream)
	--: is(options, PlaybackDeviceOptions); is(stream, AlsaStream)
	--: returns(Optional(Function({ Number, results.ResultCallback(results.NoValue) }, { results.Operation })))
	if options.is_sound_server then return nil end
	return function(delay_ms, callback)
		--: is(delay_ms, Number); is(callback, results.ResultCallback(results.NoValue))
		--: returns(results.Operation)
		if not (delay_ms > 0) then return results.deliver_later(options.event_loop, callback, results.failed("a delay is more than 0 ms")) end
		return options.process.change("set_delay", { stream.id, delay_ms }, function(result)
			if result.discriminator == "done" then callback(results.success_without_value) else callback(result) end
		end)
	end
end

function M.create_playback_device(options)
	--: is(options, PlaybackDeviceOptions)
	--: returns(pcm_stream.PlaybackDevice)
	local process, event_loop = options.process, options.event_loop
	local opener = create_stream_opener(options, false)

	local function open_stream(stream_options, callback)
		--: is(stream_options, pcm_stream.PcmStreamOptions); is(callback, results.ResultCallback(pcm_stream.PlaybackStream))
		--: returns(results.Operation)
		local channels = stream_options.channels
		local subscriptions = {} --: is(subscriptions, List(StreamSubscription(pcm_stream.PlaybackEvent)))
		-- sent_samples: since the stream was opened. writable_samples: what the process still accepts.
		local sent_samples, writable_samples = 0, 0
		local stream = nil --: is(stream, Optional(AlsaStream))
		local opened_stream = opener.create_stream(function(message)
			local stream = stream
			if not stream then return end
			local message_type = message[1]
			if message_type == "room" then
				-- What was sent since the process measured is still on its way to it.
				local in_transit_samples = sent_samples - number_from_value(message[5])
				writable_samples = number_from_value(message[2]) - in_transit_samples
				stream.delay_samples, stream.measured_at_ms, stream.is_delay_complete = number_from_value(message[3]) + in_transit_samples, number_from_value(message[4]), message[6] == true
				if writable_samples > 0 then publish(subscriptions, { discriminator = "writable", writable_samples = writable_samples }) end
			elseif message_type == "missed" then
				local lost_samples = message[2]
				publish(subscriptions, { discriminator = "underrun", lost_samples = type(lost_samples) == "number" and lost_samples or nil })
			end
		end, function(reason) interrupt_all(subscriptions, reason) end)
		stream = opened_stream

		local function get_delay_samples()
			--: returns(Number)
			local played_samples = (event_loop.now_ms() - opened_stream.measured_at_ms) * opened_stream.samples_per_second / 1000
			return max(opened_stream.delay_samples - max(played_samples, 0), 0)
		end
		local function write(samples, sample_count)
			--: is(samples, Floats); is(sample_count, Number)
			--: returns(Number)
			local accepted_samples = opened_stream.is_ended and 0 or max(min(sample_count, writable_samples), 0)
			if accepted_samples == 0 then return 0 end
			opened_stream.delay_samples, opened_stream.measured_at_ms = get_delay_samples() + accepted_samples, event_loop.now_ms()
			sent_samples, writable_samples = sent_samples + accepted_samples, writable_samples - accepted_samples
			process.change("write", { opened_stream.id, samples:subarray(0, accepted_samples * channels):bytes():text(0, accepted_samples * channels * BYTES_PER_SAMPLE) }, ignore_result)
			return accepted_samples
		end
		local function mark_samples_complete() if not opened_stream.is_ended then process.change("be_silent", { opened_stream.id }, ignore_result) end end
		local function subscribe(listener)
			--: is(listener, results.EventListener(pcm_stream.PlaybackEvent))
			--: returns(results.Operation)
			local subscription = { listener = listener, is_canceled = false } --: is(subscription, StreamSubscription(pcm_stream.PlaybackEvent))
			event_loop.schedule(function()
				if subscription.is_canceled then return end
				local end_reason = opened_stream.end_reason
				if end_reason then return listener.on_interrupted(end_reason) end
				if opened_stream.is_ended then return end
				subscriptions[#subscriptions + 1] = subscription
				listener.on_started({ can_have_missed_events = false })
				if writable_samples > 0 and not subscription.is_canceled then listener.on_event({ discriminator = "writable", writable_samples = writable_samples }) end
			end, event_loop.now_ms())
			return { cancel = function() cancel_subscription(subscriptions, subscription) end }
		end
		return opener.open(opened_stream, stream_options, function(result)
			if result.discriminator ~= "done" then return callback(result) end
			local playback_stream = { samples_per_second = opened_stream.samples_per_second, channels = channels, has_exclusive_access = not options.is_sound_server and opened_stream.subdevice_count <= 1, subscribe = subscribe, write = write, mark_samples_complete = mark_samples_complete, get_delay_samples = get_delay_samples,
				is_delay_complete = function() return opened_stream.is_delay_complete end, set_delay = create_set_delay(options, opened_stream), close = function()
					subscriptions = {}
					opener.close(opened_stream)
				end } --: is(playback_stream, pcm_stream.PlaybackStream)
			callback(results.success(playback_stream))
		end)
	end
	return { name = options.name, open_stream = open_stream }
end

function M.create_capture_device(options)
	--: is(options, CaptureDeviceOptions)
	--: returns(pcm_stream.CaptureDevice)
	local process, event_loop = options.process, options.event_loop
	local opener = create_stream_opener(options, true)

	local function open_stream(stream_options, callback)
		--: is(stream_options, pcm_stream.PcmStreamOptions); is(callback, results.ResultCallback(pcm_stream.CaptureStream))
		--: returns(results.Operation)
		local channels = stream_options.channels
		local subscriptions = {} --: is(subscriptions, List(StreamSubscription(pcm_stream.CaptureEvent)))
		local buffer, is_capturing = nil, false --: is(buffer, Optional(Floats))
		local remove_recording = nil --: is(remove_recording, Optional(Function({}, {})))
		local stream = nil --: is(stream, Optional(AlsaStream))
		local function on_capture_stopped()
			is_capturing = false
			local remove = remove_recording
			remove_recording = nil
			if remove then remove() end
		end
		local opened_stream = opener.create_stream(function(message)
			local stream = stream
			if not stream then return end
			local message_type = message[1]
			if message_type == "samples" then
				local bytes, sample_count = message[2], number_from_value(message[3])
				if type(bytes) ~= "string" or #bytes ~= sample_count * channels * BYTES_PER_SAMPLE then return end
				local samples = buffer
				if not samples or samples:size() < sample_count * channels then
					samples = options.memory.Floats(sample_count * channels)
					buffer = samples
				end
				samples:bytes():write_string(0, bytes)
				stream.delay_samples, stream.measured_at_ms, stream.is_delay_complete = number_from_value(message[4]), number_from_value(message[5]), message[6] == true
				publish(subscriptions, { discriminator = "samples", samples = samples, sample_count = sample_count })
			elseif message_type == "missed" then
				local lost_samples = message[2]
				publish(subscriptions, { discriminator = "overrun", lost_samples = type(lost_samples) == "number" and lost_samples or nil })
			end
		end, function(reason)
			on_capture_stopped()
			interrupt_all(subscriptions, reason)
		end)
		stream = opened_stream

		local function get_delay_samples()
			--: returns(Number)
			if not is_capturing then return 0 end
			return opened_stream.delay_samples + max((event_loop.now_ms() - opened_stream.measured_at_ms) * opened_stream.samples_per_second / 1000, 0)
		end
		local function on_capture_started()
			if is_capturing then return end
			is_capturing, opened_stream.delay_samples, opened_stream.measured_at_ms = true, 0, event_loop.now_ms()
			local recordings = options.recordings
			if not recordings then return end
			remove_recording = recordings.add({ process_id = opened_stream.process_id, device_name = options.name, stop = function()
				if opened_stream.is_ended then return end
				opener.interrupt(opened_stream, "the recording was ended")
				process.change("close", { opened_stream.id }, ignore_result)
			end })
		end
		local function subscribe(listener)
			--: is(listener, results.EventListener(pcm_stream.CaptureEvent))
			--: returns(results.Operation)
			local subscription = { listener = listener, is_canceled = false } --: is(subscription, StreamSubscription(pcm_stream.CaptureEvent))
			local function start()
				if subscription.is_canceled then return end
				local end_reason = opened_stream.end_reason
				if end_reason then return listener.on_interrupted(end_reason) end
				if opened_stream.is_ended then return end
				subscriptions[#subscriptions + 1] = subscription
				on_capture_started()
				listener.on_started({ can_have_missed_events = false })
			end
			if opened_stream.is_ended then event_loop.schedule(start, event_loop.now_ms())
			else
				process.change("begin", { opened_stream.id }, function(result)
					if result.discriminator == "done" then return start() end
					if not subscription.is_canceled then listener.on_interrupted(results.error_message_from_result(result)) end
				end)
			end
			return { cancel = function()
				if subscription.is_canceled then return end
				cancel_subscription(subscriptions, subscription)
				if #subscriptions > 0 or opened_stream.is_ended then return end
				on_capture_stopped()
				process.change("rest", { opened_stream.id }, ignore_result)
			end }
		end
		return opener.open(opened_stream, stream_options, function(result)
			if result.discriminator ~= "done" then return callback(result) end
			local capture_stream = { samples_per_second = opened_stream.samples_per_second, channels = channels, has_exclusive_access = not options.is_sound_server and opened_stream.subdevice_count <= 1, subscribe = subscribe, get_delay_samples = get_delay_samples,
				is_delay_complete = function() return opened_stream.is_delay_complete end, set_delay = create_set_delay(options, opened_stream), close = function()
					subscriptions = {}
					on_capture_stopped()
					opener.close(opened_stream)
				end } --: is(capture_stream, pcm_stream.CaptureStream)
			callback(results.success(capture_stream))
		end)
	end
	return { name = options.name, open_stream = open_stream }
end

return M
