-- The SoundLines of a JACK server, by the plugin that ALSA has for it: its thread, which JACK calls and which may never wait, runs no Lua.
--
--   server(name, user_id, plugins, may_be_open) -> what sounds.alsa_library needs to reach it. name: the server's, mostly "default". plugins: the directory with libasound_module_pcm_jack.so. may_be_open: as there
--   lines({ alsa, name, ports, is_recording, tools, memory }) -> a SoundLines. alsa: a sounds.alsa_library.Alsa with that server. name: under which others see it, of letters and digits.
--     ports: "system:playback_1" and so on, to which its channels are connected, in their order; those that nobody has aren't "not now" for ever, but nothing tells them from a server that isn't there
--
-- The rate and the least delay are the server's. The plugin's delay is that until JACK takes the samples. What JACK and the card add is asked of the ports, by a client of ours that has none. A missed deadline is
-- told without a number.
-- JACK keeps its things in /dev/shm for all programs of a user, so its library may write everywhere there. What says which are there is guarded by a semaphore of System V.
local alsa_library = require("sounds.alsa_library")
local alsa_streams = require("sounds.alsa_streams")
local memories = require("bind.memory")
local results = require("results")
local sound_lines = require("sounds.sound_line")

--: Options = { alsa = alsa_library.Alsa, name = String, ports = List(String), is_recording = Boolean, tools = results.Tools, memory = memories.Memory }

local M = {}

function M.server(name, user_id, plugins, may_be_open)
	--: is(name, String); is(user_id, Number); is(plugins, String); is(may_be_open, Boolean)
	return { socket = ("/dev/shm/jack_%s_%d_0"):format(name, user_id), read = {}, write = { "/dev/shm" }, plugins = plugins, environment = { JACK_DEFAULT_SERVER = name, JACK_NO_START_SERVER = "1" }, semaphores = true, may_be_open = may_be_open }
end
--: is_function(M.server, { String, Number, String, Boolean }, { alsa_library.Server })

local function quoted(text)
	--: is(text, String)
	return '"' .. text:gsub('["\\%c]', "") .. '"'
end

function M.lines(options)
	--: is(options, Options)
	return alsa_streams({ alsa = options.alsa, name = options.name, is_server = true, is_recording = options.is_recording, tools = options.tools, memory = options.memory, recordings = nil, find_stream = function(channels)
		--: is(channels, Number)
		if channels > #options.ports then return nil, ("%d channels, but only %d ports"):format(channels, #options.ports) end
		local ports = {}
		--: is(ports, List(String))
		for i = 1, channels do ports[i] = (i - 1) .. " " .. quoted(options.ports[i] ?? "") end
		local list = "{ " .. table.concat(ports, " ") .. " }"
		-- The plugin wants both, whichever it uses.
		return { name = "line", definition = "pcm.line { type jack name " .. quoted(options.name) .. " playback_ports " .. list .. " capture_ports " .. list .. " }", ports = table.concat(options.ports, "\n", 1, channels) }
	end })
end
--: is_function(M.lines, { Options }, { sound_lines.SoundLines })

return M
