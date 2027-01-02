-- Ends a stream with which another program records, on a server that speaks PulseAudio's protocol. pactl has no command for this.
local libc = require("c.libc")
local memories = require("bind.memory")
local pulse_protocol = require("audio_io.pulse_protocol")
local results = require("results")
local socket_event_loops = require("linux.socket_event_loop")

-- connect, read_cookie, watch, app_name, app_id: as in audio_io.pulse_sound_output.
--: Options = { connect = Function({}, { Optional(socket_event_loops.Socket), Optional(String) }), read_cookie = Function({}, { Optional(String) }), memory = memories.Memory, watch = Function({ libc.Descriptor, Optional(Function({}, {})), Optional(String) }, {}), event_loop = results.EventLoop, app_name = String, app_id = String }

local TIMEOUT_MS = 5000

-- Returns kill_source_output(index, callback). index: as in `pactl list source-outputs`. Servers don't reuse it.
-- The program is notified, and can start to record again. The result is "unclear" if the connection ends before the server answers.
return function(options)
	--: is(options, Options)
	--: returns(Function({ Number, results.ResultCallback(results.NoValue) }, { results.Operation }))
	local event_loop = options.event_loop
	return function(index, callback)
		--: is(index, Number)
		--: is(callback, results.ResultCallback(results.NoValue))
		--: returns(results.Operation)
		local socket, connect_error_message = options.connect()
		if not socket then return results.deliver_later(event_loop, callback, { discriminator = "not now", error_message = connect_error_message or "there's no sound server" }) end
		local close_connection, is_finished, is_request_sent = function() end, false, false
		local send_request = function() end
		local on_timeout = function() end
		local function finish(result)
			--: is(result, results.Result(results.NoValue))
			--: returns()
			if is_finished then return end
			is_finished = true
			event_loop.schedule(on_timeout, nil)
			-- Never calls back before this function has returned.
			event_loop.schedule(function()
				close_connection()
				callback(result)
			end, event_loop.now_ms())
		end
		local function on_disconnected(reason)
			--: is(reason, String)
			--: returns()
			if is_request_sent then finish({ discriminator = "unclear", error_message = reason }) else finish({ discriminator = "not now", error_message = reason }) end
		end
		on_timeout = function() on_disconnected("the sound server doesn't answer") end
		event_loop.schedule(on_timeout, event_loop.now_ms() + TIMEOUT_MS)
		local connection = pulse_protocol.connect({ socket = socket, watch = options.watch, memory = options.memory, cookie = options.read_cookie(), app_name = options.app_name, app_id = options.app_id, on_server_message = function() end,
			on_authenticated = function() end, on_client_name_set = function() send_request() end, on_disconnected = on_disconnected, on_captured_bytes = nil })
		close_connection = function() connection:close() end
		send_request = function()
			if is_finished then return end
			is_request_sent = true
			connection:send_command(pulse_protocol.COMMANDS.kill_source_output, pulse_protocol.encode_number(index), function(reply, error_message)
				if reply then finish(results.success_without_value) else finish(results.failed(error_message or "the sound server refuses it")) end
			end)
		end
		return { cancel = function() if not is_request_sent then finish({ discriminator = "stopped" }) end end }
	end
end
