-- Playback and capture devices of a PipeWire server, through PipeWire's plugin for ALSA: no Lua runs in PipeWire's thread.
--
-- PipeWire converts sample rates, so streams have the first one in library_process/alsa.lua. The server may choose another delay than the requested one, and reports it.
local alsa_pcm_streams = require("audio_io.alsa_pcm_streams")
local alsa_process = require("audio_io.alsa_process")
local memories = require("bind.memory")
local pcm_stream = require("audio_io.pcm_stream")
local results = require("results")

-- runtime_directory: XDG_RUNTIME_DIR, which contains the server's socket.
-- client_name: what other programs see. Letters, digits and spaces only.
-- plugin_directory: contains libasound_module_pcm_pipewire.so.
-- configuration_directory: PIPEWIRE_CONFIG_DIR, nil for PipeWire's default.
-- home_directory: whose PipeWire configuration is used, nil for none.
--: PipeWireServerOptions = { runtime_directory = String, client_name = String, plugin_directory = String, configuration_directory = Optional(String), home_directory = Optional(String), allows_unrestricted_sockets = Boolean }
-- process: started for a SoundServer from create_sound_server(), and not used for anything else.
-- name: for display. node_name: the "node.name" property of a device, nil for the default one.
--: PipewireDeviceOptions = { process = alsa_process.AlsaProcess, name = String, node_name = Optional(String), event_loop = results.EventLoop, memory = memories.Memory }

local M = {}

-- With this value, the plugin sets no target (pcm_pipewire.c), so the session manager chooses the device.
local ANY_NODE = "-1"

function M.create_sound_server(options)
	--: is(options, PipeWireServerOptions)
	--: returns(alsa_process.SoundServer)
	local environment = { XDG_RUNTIME_DIR = options.runtime_directory, PIPEWIRE_ALSA = ('{ "application.name": "%s", "node.name": "%s" }'):format(options.client_name, options.client_name) } --: is(environment, Map(String, String))
	local configuration_directory = options.configuration_directory
	local read_paths = { "/etc/pipewire", "/usr/share/pipewire" }
	if configuration_directory then environment.PIPEWIRE_CONFIG_DIR, read_paths = configuration_directory, { configuration_directory } end
	local home_directory = options.home_directory
	if home_directory then read_paths[#read_paths + 1] = home_directory .. "/.config/pipewire" end
	return { socket_path = options.runtime_directory .. "/pipewire-0", read_paths = read_paths, write_paths = {}, plugin_directory = options.plugin_directory, environment = environment, needs_semaphores = false, allows_unrestricted_sockets = options.allows_unrestricted_sockets }
end

local function create_find_pcm(options)
	--: is(options, PipewireDeviceOptions)
	--: returns(Function({ Number }, { Optional(alsa_pcm_streams.AlsaPcm), Optional(String) }))
	local node_name = (options.node_name ?? ANY_NODE):gsub('["\\%c]', "")
	local pcm = { pcm_name = "line", definition = ('pcm.line { type pipewire server "pipewire-0" playback_node "%s" capture_node "%s" }'):format(node_name, node_name), jack_ports = "" } --: is(pcm, alsa_pcm_streams.AlsaPcm)
	return function() return pcm, nil end
end

function M.create_playback_device(options)
	--: is(options, PipewireDeviceOptions)
	--: returns(pcm_stream.PlaybackDevice)
	return alsa_pcm_streams.create_playback_device({ process = options.process, name = options.name, find_pcm = create_find_pcm(options), is_sound_server = true, event_loop = options.event_loop, memory = options.memory })
end

function M.create_capture_device(options)
	--: is(options, PipewireDeviceOptions)
	--: returns(pcm_stream.CaptureDevice)
	return alsa_pcm_streams.create_capture_device({ process = options.process, name = options.name, find_pcm = create_find_pcm(options), is_sound_server = true, event_loop = options.event_loop, memory = options.memory, recordings = nil })
end

return M
