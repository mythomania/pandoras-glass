-- The SoundLines of a PipeWire server, by the plugin that it has for ALSA: PipeWire's thread runs no Lua.
--
--   server({ directory, name, plugins, settings, home, may_be_open }) -> what sounds.alsa_library needs to reach it. directory: XDG_RUNTIME_DIR. name: under which others see what plays, of letters, digits and spaces.
--     plugins: the directory with libasound_module_pcm_pipewire.so. settings: PIPEWIRE_CONFIG_DIR, or nil for the usual ones.
--     home: the person's, with settings of theirs, or nil. may_be_open: as there
--   lines({ alsa, name, node, is_recording, tools, memory }) -> a SoundLines. alsa: a sounds.alsa_library.Alsa with that server. node: the node.name of a device; nil: the usual one
--
-- PipeWire converts rates, so the first of apart/alsa.lua's is taken. The delay that was asked for is a wish, and it says how much it became.
local alsa_library = require("sounds.alsa_library")
local alsa_streams = require("sounds.alsa_streams")
local memories = require("bind.memory")
local results = require("results")
local sound_lines = require("sounds.sound_line")

--: ServerOptions = { directory = String, name = String, plugins = String, settings = Optional(String), home = Optional(String), may_be_open = Boolean }
--: Options = { alsa = alsa_library.Alsa, name = String, node = Optional(String), is_recording = Boolean, tools = results.Tools, memory = memories.Memory }

local M = {}

function M.server(options)
	--: is(options, ServerOptions)
	local environment = { XDG_RUNTIME_DIR = options.directory, PIPEWIRE_ALSA = ('{ "application.name": "%s", "node.name": "%s" }'):format(options.name, options.name) } --: is(environment, Map(String, String))
	local settings = options.settings
	local read = { "/etc/pipewire", "/usr/share/pipewire" }
	if settings then environment.PIPEWIRE_CONFIG_DIR, read = settings, { settings } end
	local home = options.home
	if home then read[#read + 1] = home .. "/.config/pipewire" end
	return { socket = options.directory .. "/pipewire-0", read = read, write = {}, plugins = options.plugins, environment = environment, semaphores = false, may_be_open = options.may_be_open }
end
--: is_function(M.server, { ServerOptions }, { alsa_library.Server })

function M.lines(options)
	--: is(options, Options)
	local node = (options.node ?? "-1"):gsub('["\\%c]', "")
	return alsa_streams({ alsa = options.alsa, name = options.name, is_server = true, is_recording = options.is_recording, tools = options.tools, memory = options.memory, recordings = nil, find_stream = function()
		return { name = "line", definition = ('pcm.line { type pipewire server "pipewire-0" playback_node "%s" capture_node "%s" }'):format(node, node), ports = "" }, nil
	end })
end
--: is_function(M.lines, { Options }, { sound_lines.SoundLines })

return M
