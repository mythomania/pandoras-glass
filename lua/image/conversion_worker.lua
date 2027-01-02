-- Converts images for the app in a process of its own, at the lowest priority.
local conversion_process = require("image.conversion_process")
local worker_process = require("worker_process")
local in_process_converter = require("image.in_process_converter")
local image_reader = require("image.image_reader")
local video_source = require("video.media_source")
local image_encoder = require("image.image_encoder")

local M = {}

-- libraries_folder: The folder with downloaded libraries, or nil.
-- known_fonts_file: The file that caches what is known about the system's fonts, or nil.
-- font_variables: The environment variables of the app that fontconfig reads.
--: ConversionWorkerSettings = { libraries_folder = Optional(String), known_fonts_file = Optional(String), system_locale = String, font_variables = Map(String, String) }
--: ConversionWorkerImages = { open_worker_image = Function({ video_source.MediaSource, image_reader.ImageOpenedCallback }, { image_reader.Request }), worker_image_encoder = image_encoder.ImageEncoder }
--: is_data_type(ConversionWorkerImages)

-- create_worker_arguments(jpeg_quality, worker_settings): Returns the arguments that follow those of worker_process.lua.
-- jpeg_quality: The quality (1 to 100) of a JPEG that isn't made from a JPEG, or nil.
function M.create_worker_arguments(jpeg_quality, worker_settings)
	--: is(jpeg_quality, Optional(Number)); is(worker_settings, ConversionWorkerSettings)
	--: returns(List(String))
	local arguments, names = { jpeg_quality and ("%.0f"):format(jpeg_quality) or "", worker_settings.libraries_folder or "", worker_settings.known_fonts_file or "", worker_settings.system_locale }, {} --: is(arguments, List(String)); is(names, List(String))
	for name in pairs(worker_settings.font_variables) do names[#names + 1] = name end
	table.sort(names)
	for _, name in ipairs(names) do arguments[#arguments + 1] = name .. "=" .. (worker_settings.font_variables[name] or "") end
	return arguments
end

-- run(sys, open_images, arguments): Converts images until the app has exited or closed the connection.
-- open_images(worker_settings): Returns what opens and writes images in this process (linux.worker_images).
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
	local is_over = conversion_process.serve_conversions(sys.parent_stream, in_process_converter.create_in_process_converter({ image_files = sys.files, memory = sys.memory, now_ms = sys.now_ms, schedule = sys.schedule, now_unix_seconds = sys.now_unix_seconds, open_image = images.open_worker_image, image_encoder = images.worker_image_encoder, get_new_jpeg_quality = function() return jpeg_quality end }))
	while not is_over() do sys.wait(-1) end
end

return M
