-- Images and videos, with the FFmpeg libraries that video.ffmpeg_libraries finds.
local conversion_worker = require("image.conversion_worker")
--: local file_system = require("files.file_system")
local ffmpeg_libraries = require("video.ffmpeg_libraries")
local flattened_reading = require("image.flattened_reading")
local image_encoder = require("image.image_encoder")
--: local memories = require("bind.memory")
--: local sandboxed_process = require("sandboxed_process.process")
local image_reader = require("image.image_reader")
local open_media_source = require("video.media_source")
local streams = require("net.streams")
local svg_image_renderer = require("svg.svg_image_renderer")
local text_outlines = require("svg.text_outlines")
local video_reader = require("video.video_reader")
local worker_process = require("worker_process")

-- The functions of the same names in computer.platform_interface, except for these:
-- start_image_converter(start_worker_process, jpeg_quality, settings, variable_names, getenv): Adds the environment variables to
--   settings.font_variables. variable_names: Separated by spaces.
-- find_video_error(): Returns an error message for display if videos can't be played because the libraries are missing, or nil. Sound can
--   always be played.
--: Media = {
--:   image_reader = image_reader.ImageReader,
--:   image_encoder = image_encoder.ImageEncoder,
--:   open_video = Function({ open_media_source.MediaSource, video_reader.VideoOpenedCallback }, {}),
--:   start_image_converter = Function({ worker_process.StartWorkerProcess, Optional(Number), conversion_worker.ConversionWorkerSettings, String, Function({ String }, { Optional(String) }) }, { Optional(streams.Stream), Optional(String) }),
--:   find_video_error = Function({}, { Optional(String) }),
--: }

local M = {}

-- create_image_encoder: Of the platform's composition root. video_reader_options: Without `libraries`. library_folder: Of downloaded libraries, or nil. fonts: For text in SVG images.
function M.create_media(video_reader_options, architecture, library_folder, fonts, now_unix_seconds, create_image_encoder)
	--: is(video_reader_options, video_reader.VideoReaderOptions)
	--: is(architecture, String)
	--: is(library_folder, Optional(String))
	--: is(fonts, text_outlines.FontProvider)
	--: is(now_unix_seconds, Function({}, { Number }))
	--: is(create_image_encoder, Function({ file_system.FileSystem, memories.Memory, String, Function({ sandboxed_process.SandboxedProcessOptions }, { Optional(sandboxed_process.SandboxedProcess), Optional(String) }), String, Optional(String) }, { image_encoder.ImageEncoder }))
	--: returns(Media)
	local files, memory, root, event_loop, start_process, now_ms = video_reader_options.files, video_reader_options.memory, video_reader_options.root, video_reader_options.event_loop, video_reader_options.start_process, video_reader_options.now_ms
	local libraries = ffmpeg_libraries.find_libraries({ files = files, root = root, architecture = architecture, folder = library_folder })
	local options_with_libraries = { files = files, memory = memory, root = root, event_loop = event_loop, start_process = start_process, now_ms = now_ms, libraries = libraries }
	--: is(options_with_libraries, video_reader.VideoReaderOptions)
	local image_reader_options = { files = files, memory = memory, root = root, event_loop = event_loop, start_process = start_process, now_ms = now_ms, libraries = libraries,
		vector_image_renderer = svg_image_renderer.create_svg_image_renderer({ fonts = fonts, schedule = event_loop.schedule, now_ms = now_ms }), embedded_image_extractor = flattened_reading.create_flattened_image_reader({ now_ms = now_ms, schedule = event_loop.schedule, now_unix_seconds = now_unix_seconds, memory = memory }) }
	--: is(image_reader_options, image_reader.ImageReaderOptions)
	return { image_reader = image_reader.create_image_reader(image_reader_options), image_encoder = create_image_encoder(files, memory, root, start_process, architecture, library_folder),
		open_video = video_reader(options_with_libraries), start_image_converter = function(start_worker_process, jpeg_quality, settings, variable_names, getenv)
			--: is(start_worker_process, worker_process.StartWorkerProcess); is(jpeg_quality, Optional(Number)); is(settings, conversion_worker.ConversionWorkerSettings); is(variable_names, String); is(getenv, Function({ String }, { Optional(String) }))
			for variable_name in variable_names:gmatch("%S+") do settings.font_variables[variable_name] = getenv(variable_name) end
			return start_worker_process("image/conversion_process_start.lua", conversion_worker.create_worker_arguments(jpeg_quality, settings))
		end, find_video_error = function()
			local _, error_message = libraries.find_full_library()
			return error_message
		end }
end

return M
