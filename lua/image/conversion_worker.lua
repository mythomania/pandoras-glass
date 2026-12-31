-- Converts pictures for the program in a process of its own, at the lowest priority.
--
--   converting_companion.words(quality, how) -> what such a process is started with, after what worker_process.lua gives it. quality: of a JPEG that isn't made from one (1 to 100), or nil. how: a CompanionPlaces
--   converting_companion.run(sys, open, words): returns when the program is gone or has closed the connection. sys: worker_process.lua's Inside. open(how) -> CompanionPictures: what opens and writes pictures there (linux.worker_images)
--   CompanionPlaces: libraries_folder: where libraries that were fetched are, or nil. known_fonts_file: the file for what is known of the system's fonts, or nil. font_variables: of the program's environment, those that fontconfig reads
local conversion_process = require("image.conversion_process")
local worker_process = require("worker_process")
local create_in_process_converter = require("image.in_process_converter")
local pictures = require("image.image")
local video_source = require("video.video_source")
local image_encoder = require("image.image_encoder")

local M = {}

--: ConversionWorkerSettings = { libraries_folder = Optional(String), known_fonts_file = Optional(String), system_locale = String, font_variables = Map(String, String) }
--: ConversionWorkerImages = { open_worker_image = Function({ video_source.MediaSource, pictures.ImageOpenedCallback }, { pictures.Request }), worker_image_encoder = image_encoder.ImageEncoder }

function M.create_worker_arguments(jpeg_quality, worker_settings)
	--: is(jpeg_quality, Optional(Number)); is(worker_settings, ConversionWorkerSettings)
	--: returns(List(String))
	local arguments, names = { jpeg_quality and ("%.0f"):format(jpeg_quality) or "", worker_settings.libraries_folder or "", worker_settings.known_fonts_file or "", worker_settings.system_locale }, {} --: is(arguments, List(String)); is(names, List(String))
	for name in pairs(worker_settings.font_variables) do names[#names + 1] = name end
	table.sort(names)
	for _, name in ipairs(names) do arguments[#arguments + 1] = name .. "=" .. (worker_settings.font_variables[name] or "") end
	return arguments
end

function M.run(sys, open_images, arguments)
	--: is(sys, worker_process.WorkerContext); is(open_images, Function({ ConversionWorkerSettings }, { ConversionWorkerImages })); is(arguments, List(String))
	--: returns()
	sys.lower_priority()
	local font_variables = {} --: is(font_variables, Map(String, String))
	for i = 5, #arguments do
		local name, value = (arguments[i] or ""):match("^([^=]+)=(.*)$")
		if name and value then font_variables[name] = value end
	end
	local libraries_folder, known_fonts_file, jpeg_quality = arguments[2], arguments[3], tonumber(arguments[1] or "")
	local images = open_images({ libraries_folder = libraries_folder ~= "" and libraries_folder or nil, known_fonts_file = known_fonts_file ~= "" and known_fonts_file or nil, system_locale = arguments[4] or "C", font_variables = font_variables })
	local is_over = conversion_process.serve_conversions(sys.parent_stream, create_in_process_converter({ image_files = sys.files, memory = sys.memory, now_ms = sys.now_ms, schedule = sys.schedule, now_unix_seconds = sys.now_unix_seconds, open_image = images.open_worker_image, image_encoder = images.worker_image_encoder, get_new_jpeg_quality = function() return jpeg_quality end }))
	while not is_over() do sys.wait(-1) end
end

return M
