-- Reads and writes images in a worker process, as linux.system does in the main process. The sandboxed processes that this starts end with
-- the worker process.
local c_harfbuzz = require("c.harfbuzz")
--: local file_system = require("files.file_system")
local conversion_worker = require("image.conversion_worker")
local image_encoder = require("image.image_encoder")
local fonts = require("text.fonts")
local libc = require("c.libc")
local linux_files = require("linux.files")
local linux_fonts = require("linux.fonts")
local linux_sandboxed_process = require("linux.sandboxed_process")
local luajit_processes = require("linux.luajit_processes")
local ffmpeg_media = require("linux.ffmpeg_media")
local memories = require("bind.memory")
local sandboxed_process = require("sandboxed_process.process")
local socket_event_loops = require("linux.socket_event_loop")

--: WorkerImageDependencies = { c = libc.Library, harfbuzz_library = c_harfbuzz.Library, memory = memories.Memory, architecture = String, root = String, socket_event_loop = socket_event_loops.SocketEventLoop, now_ms = Function({}, { Number }), now_unix_seconds = Function({}, { Number }), create_image_encoder = Function({ file_system.FileSystem, memories.Memory, String, Function({ sandboxed_process.SandboxedProcessOptions }, { Optional(sandboxed_process.SandboxedProcess), Optional(String) }), String, Optional(String) }, { image_encoder.ImageEncoder }) }
--: extends(WorkerImageDependencies, image_encoder.ImageEncoderConstructorDependency)
--: extends(WorkerImageDependencies, luajit_processes.LuajitProcessDependencies)

local M = {}

function M.create_worker_images(dependencies, settings)
	--: is(dependencies, WorkerImageDependencies); is(settings, conversion_worker.ConversionWorkerSettings)
	--: returns(conversion_worker.ConversionWorkerImages)
	local files, socket_event_loop = linux_files(dependencies.c, dependencies.memory), dependencies.socket_event_loop
	-- Errors with an image are reported to whoever opens it.
	local function log(_) end
	-- Loads the fonts only when an SVG image contains text.
	local loaded_fonts = nil --: is(loaded_fonts, Optional(fonts.Fonts))
	local function load_fonts()
		--: returns(fonts.Fonts)
		if loaded_fonts then return loaded_fonts end
		local system_fonts = linux_fonts.open_system_fonts({ c = dependencies.c, harfbuzz_library = dependencies.harfbuzz_library, memory = dependencies.memory, locale = settings.system_locale, cache_file_path = settings.known_fonts_file, log = log, getenv = function(name) return settings.font_variables[name] end })
		loaded_fonts = system_fonts
		return system_fonts
	end
	local start_sandboxed_process = sandboxed_process({ start_process = linux_sandboxed_process.create_sandboxed_process_starter({ c = dependencies.c, memory = dependencies.memory, architecture = dependencies.architecture, root = dependencies.root, socket_event_loop = socket_event_loop, read_file = function(path) return (files.read_file(path)) end, now_ms = dependencies.now_ms }),
		schedule = socket_event_loop.schedule, now_ms = dependencies.now_ms, log = log })
	local worker_media = ffmpeg_media.create_media({ files = files.get_file_system(), memory = dependencies.memory, root = dependencies.root, event_loop = { schedule = socket_event_loop.schedule, wait = socket_event_loop.wait_for_events }, start_process = start_sandboxed_process, now_ms = dependencies.now_ms }, dependencies.architecture, settings.libraries_folder, {
		family_face = function(name, weight, choice) return load_fonts().load_family_face(name, weight, choice) end, preferred_face = function(names, weight, choice) return load_fonts().load_preferred_face(names, weight, choice) end, list = function(faces, list_options) return load_fonts().create_font_list(faces, list_options) end }, dependencies.now_unix_seconds, dependencies.create_image_encoder)
	return { open_worker_image = function(media_source, callback) return worker_media.image_reader.open_image(media_source, callback, nil) end, worker_image_encoder = worker_media.image_encoder }
end

return M
