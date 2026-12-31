-- Playback and capture devices of a JACK server, through ALSA's plugin for JACK: no Lua runs in the thread that JACK calls, which must never block.
--
-- The server chooses the sample rate and the minimum delay. An underrun is reported without a number of samples. The plugin only knows the delay until JACK takes the samples. What JACK and the card add is read from the ports, by a JACK client
-- without ports of its own.
local alsa_pcm_streams = require("audio_io.alsa_pcm_streams")
local alsa_process = require("audio_io.alsa_process")
local memories = require("bind.memory")
local pcm_stream = require("audio_io.pcm_stream")
local results = require("results")

-- server_name: usually "default". plugin_directory: contains libasound_module_pcm_jack.so.
--: JackServerOptions = { server_name = String, user_id = Number, plugin_directory = String, allows_unrestricted_sockets = Boolean }
-- process: started for a SoundServer from create_sound_server(), and not used for anything else.
-- client_name: what other programs see. Letters and digits only.
-- ports: which ports the channels are connected to, in this order, such as "system:playback_1". If one doesn't exist, opening a stream returns "not now", as if the server weren't running.
--: JackDeviceOptions = { process = alsa_process.AlsaProcess, client_name = String, ports = List(String), event_loop = results.EventLoop, memory = memories.Memory }

local M = {}

function M.create_sound_server(options)
	--: is(options, JackServerOptions)
	--: returns(alsa_process.SoundServer)
	-- JACK shares memory among all programs of a user in /dev/shm, so its library needs to write everywhere in there. A System V semaphore protects the list of that memory.
	return { socket_path = ("/dev/shm/jack_%s_%d_0"):format(options.server_name, options.user_id), read_paths = {}, write_paths = { "/dev/shm" }, plugin_directory = options.plugin_directory,
		environment = { JACK_DEFAULT_SERVER = options.server_name, JACK_NO_START_SERVER = "1" }, needs_semaphores = true, allows_unrestricted_sockets = options.allows_unrestricted_sockets }
end

local function quote_alsa_string(text)
	--: is(text, String)
	--: returns(String)
	return '"' .. text:gsub('["\\%c]', "") .. '"'
end

local function create_find_pcm(options)
	--: is(options, JackDeviceOptions)
	--: returns(Function({ Number }, { Optional(alsa_pcm_streams.AlsaPcm), Optional(String) }))
	return function(channels)
		--: is(channels, Number)
		if channels > #options.ports then return nil, ("%d channels, but only %d ports"):format(channels, #options.ports) end
		local port_entries = {} --: is(port_entries, List(String))
		for channel = 1, channels do port_entries[channel] = (channel - 1) .. " " .. quote_alsa_string(options.ports[channel] ?? "") end
		local port_list = "{ " .. table.concat(port_entries, " ") .. " }"
		-- The plugin requires both port lists for either direction.
		return { pcm_name = "line", definition = "pcm.line { type jack name " .. quote_alsa_string(options.client_name) .. " playback_ports " .. port_list .. " capture_ports " .. port_list .. " }", jack_ports = table.concat(options.ports, "\n", 1, channels) }, nil
	end
end

function M.create_playback_device(options)
	--: is(options, JackDeviceOptions)
	--: returns(pcm_stream.PlaybackDevice)
	return alsa_pcm_streams.create_playback_device({ process = options.process, name = options.client_name, find_pcm = create_find_pcm(options), is_sound_server = true, event_loop = options.event_loop, memory = options.memory })
end

function M.create_capture_device(options)
	--: is(options, JackDeviceOptions)
	--: returns(pcm_stream.CaptureDevice)
	return alsa_pcm_streams.create_capture_device({ process = options.process, name = options.client_name, find_pcm = create_find_pcm(options), is_sound_server = true, event_loop = options.event_loop, memory = options.memory, recordings = nil })
end

return M
