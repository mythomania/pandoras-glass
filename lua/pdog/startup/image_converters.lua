-- What converts pictures for the program (image.batch_conversion): in processes of their own where the system has them, and otherwise in this one, one after the other.
--
--   converting(app_settings, log_message, file_system, memory_allocator, event_loop, get_current_unix_seconds, generate_random_bytes, open_image_source, image_encoder, start_image_converter, get_available_work_capacity) -> ManyConverting. app_settings: pdog.settings'
local file_systems = require("files.file_system")
local memories = require("bind.memory")
local results = require("results")
local media_sources = require("video.media_source")
local image_readers = require("image.image_reader")
local image_encoders = require("image.image_encoder")
local streams = require("net.streams")
local abilities = require("computer.platform_interface")
local apart = require("image.conversion_process")
local converting = require("image.batch_conversion")
local converting_here = require("image.in_process_converter")
local settings_of = require("pdog.settings")

-- Measured with PNG files of 0.5 and 12 megapixels that became JPEG: the memory of a process with the one that decodes for it, without a picture, and for each pixel of its picture (bytes).
local FOR_HAND, FOR_PIXEL = 60 * 2 ^ 20, 32
-- Of the memory that is free, all of them together take no more than this share. So many pixels are always possible.
local SHARE, LEAST_PIXELS = 1 / 4, 2 ^ 24

return function(app_settings, log_message, file_system, memory_allocator, event_loop, get_current_unix_seconds, generate_random_bytes, open_image_source, image_encoder, start_image_converter, get_available_work_capacity)
	--: is(app_settings, settings_of.Settings); is(log_message, Function({ String }, {}))
	--: is(file_system, file_systems.FileSystem); is(memory_allocator, memories.Memory); is(event_loop, results.EventLoop); is(get_current_unix_seconds, Function({}, { Number })); is(generate_random_bytes, Function({ Number }, { String })); is(open_image_source, Function({ media_sources.MediaSource, image_readers.ImageOpenedCallback, Optional(image_readers.ImageInfo) }, { image_readers.Request })); is(image_encoder, Optional(image_encoders.ImageEncoder)); is(start_image_converter, Optional(Function({ Optional(Number) }, { Optional(streams.Stream), Optional(String) }))); is(get_available_work_capacity, Optional(Function({}, { abilities.AvailableCapacity })))
	--: returns(converting.BatchConverter)
	local start, room_for_work = start_image_converter, get_available_work_capacity
	local function quality() return app_settings.now().edited_jpeg_quality.value end
	return converting.create_batch_converter({ file_system = file_system, random_bytes = generate_random_bytes, log = log_message, create_converter = function()
		if start then return apart.create_conversion_client(function() return start(quality()) end) end
		return converting_here.create_in_process_converter({ image_files = file_system, memory = memory_allocator, now_ms = event_loop.now_ms, schedule = event_loop.schedule, now_unix_seconds = get_current_unix_seconds, open_image = function(from, told) return open_image_source(from, told, nil) end, image_encoder = image_encoder, get_new_jpeg_quality = quality }), nil
	end, get_capacity = function()
		local room = room_for_work and room_for_work()
		if not start or not room then return 1, LEAST_PIXELS end
		local bytes = (room.free_memory_bytes or 0) * SHARE
		-- Half of it for the pictures.
		local wanted = app_settings.now().most_conversions_at_once.value or math.min(room.usable_processor_count, math.floor(bytes / 2 / FOR_HAND))
		return math.max(1, wanted), math.max(LEAST_PIXELS, bytes / 2 / FOR_PIXEL)
	end })
end
