-- Pictures and films. Both use the FFmpeg libraries that video.ffmpeg_libraries finds.
--
--   media(shared, architecture, folder, fonts, unix_time) -> { open_picture, read_picture, write_pictures, start_converter, open_film, problem_with_films }, as in computer.platform_interface. problem_with_films() -> why there can't be any, for people, or nil; sound alone can always be played
--     shared: video.video_reader's options without `libraries`; folder: where libraries that were fetched are, or nil; fonts: of the system, as text.fonts has them, for texts in drawings; unix_time: as linux.system has it
local worker_processes = require("worker_process")
local converting_companion = require("image.conversion_worker")
local films = require("video.video_reader")
local flattened_reading = require("image.flattened_reading")
local svg_image_renderer = require("svg.svg_image_renderer")
local text_outlines = require("svg.text_outlines")
local libraries_of = require("video.ffmpeg_libraries")
local pictures = require("image.image_reader")
local picture_libraries = require("image.libraries")
local streams = require("net.streams")
local writing = require("image.image_encoder")


return function(shared, architecture, folder, fonts, unix_time)
	--: is(shared, films.VideoReaderOptions)
	--: is(architecture, String)
	--: is(folder, Optional(String))
	--: is(fonts, text_outlines.FontProvider)
	--: is(unix_time, Function({}, { Number }))
	local libraries = libraries_of.find_libraries({ files = shared.files, root = shared.root, architecture = architecture, folder = folder })
	local opts = { files = shared.files, memory = shared.memory, root = shared.root, event_loop = shared.event_loop, start_process = shared.start_process, now_ms = shared.now_ms, libraries = libraries }
	--: is(opts, films.VideoReaderOptions)
	local its = { files = shared.files, memory = shared.memory, root = shared.root, event_loop = shared.event_loop, start_process = shared.start_process, now_ms = shared.now_ms, libraries = libraries,
		vector_image_renderer = svg_image_renderer.create_svg_image_renderer({ fonts = fonts, schedule = shared.event_loop.schedule, now_ms = shared.now_ms }), embedded_image_extractor = flattened_reading.create_flattened_image_reader({ now_ms = shared.now_ms, schedule = shared.event_loop.schedule, now_unix_seconds = unix_time, memory = shared.memory }) }
	--: is(its, pictures.ImageReaderOptions)
	local picture = pictures.create_image_reader(its)
	local write_pictures = writing.create_image_encoder({ files = shared.files, memory = shared.memory, root = shared.root, start_process = shared.start_process,
		find_library = picture_libraries.create_library_finder({ files = shared.files, root = shared.root, architecture = architecture, folder = folder }) })
	-- names: of the variables that go into `how`, separated by spaces.
	local function start_converter(start, quality, how, names, getenv)
		--: is(start, worker_processes.StartWorkerProcess); is(quality, Optional(Number)); is(how, converting_companion.ConversionWorkerSettings); is(names, String); is(getenv, Function({ String }, { Optional(String) }))
		--: returns(Optional(streams.Stream), Optional(String))
		for name in names:gmatch("%S+") do how.font_variables[name] = getenv(name) end
		return start("image/conversion_process_start.lua", converting_companion.create_worker_arguments(quality, how))
	end
	return { open_picture = picture.open_image, read_picture = picture.read_image, write_pictures = write_pictures, start_converter = start_converter, open_film = films(opts), problem_with_films = function()
		local _, missing = libraries.find_full_library()
		return missing
	end }
end
