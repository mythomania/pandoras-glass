-- What converts images for the app: in processes of their own where the system has them, and otherwise in this one, one at a time.
local byte_functions = require("image.metadata.bytes")
local containers = require("image.metadata.containers")
local converted_file = require("files.converted_file")
local fifo_worker_pool = require("fifo_worker_pool")
local file_systems = require("files.file_system")
local memories = require("bind.memory")
local results = require("results")
local media_sources = require("video.media_source")
local image_readers = require("image.image_reader")
local image_encoders = require("image.image_encoder")
local streams = require("net.streams")
local abilities = require("computer.platform_interface")
local apart = require("image.conversion_process")
local batch_conversion = require("image.batch_conversion")
local image_dimensions = require("image.image_dimensions")
local image_file_conversion = require("image.image_file_conversion")
local in_process_converter = require("image.in_process_converter")
local png_chunks = require("draw.png_chunk")
--: local files = require("files.file")
local image_formats = require("pdog.image_formats")
local settings_of = require("pdog.settings")
local worker_pool = require("worker_pool")

local M = {}

-- Measured with PNG files of 0.5 and 12 megapixels that became JPEG: the memory of a process with the one that decodes for it, without a picture, and for each pixel of its picture (bytes).
local FOR_HAND, FOR_PIXEL = 60 * 2 ^ 20, 32
-- Of the memory that is free, all of them together take no more than this share. So many pixels are always possible.
local SHARE, LEAST_PIXELS = 1 / 4, 2 ^ 24

-- Returns a function that creates a BatchConverter, and one that creates convert_image_file (image.image_file_conversion) together with the function that
-- cancels its conversions and ends its processes.
-- start_image_converter, get_available_work_capacity: The functions of computer.platform_interface, or nil.
function M.create_image_converter_constructors(app_settings, log_message, file_system, memory_allocator, event_loop, get_current_unix_seconds, generate_random_bytes, open_image_source, image_encoder, start_image_converter, get_available_work_capacity)
	--: is(app_settings, settings_of.Settings); is(log_message, Function({ String }, {}))
	--: is(file_system, file_systems.FileSystem); is(memory_allocator, memories.Memory); is(event_loop, results.EventLoop); is(get_current_unix_seconds, Function({}, { Number })); is(generate_random_bytes, Function({ Number }, { String })); is(open_image_source, Function({ media_sources.MediaSource, image_readers.ImageOpenedCallback, Optional(image_readers.ImageInfo) }, { image_readers.Request })); is(image_encoder, Optional(image_encoders.ImageEncoder)); is(start_image_converter, Optional(Function({ Optional(Number) }, { Optional(streams.Stream), Optional(String) }))); is(get_available_work_capacity, Optional(Function({}, { abilities.AvailableCapacity })))
	--: returns(Function({}, { batch_conversion.BatchConverter }), Function({}, { Function({ files.File, image_formats.ImageFormatOptions }, { converted_file.ContentConversion }), Function({}, {}) }))
	local function get_jpeg_quality()
		--: returns(Optional(Number))
		return app_settings.now().edited_jpeg_quality.value
	end
	local function create_converter()
		--: returns(Optional(batch_conversion.ImageConverter), Optional(String))
		local start = start_image_converter
		if start then return apart.create_conversion_client(function() return start(get_jpeg_quality()) end) end
		return in_process_converter.create_in_process_converter({ image_files = file_system, memory = memory_allocator, now_ms = event_loop.now_ms, schedule = event_loop.schedule, now_unix_seconds = get_current_unix_seconds, open_image = function(from, told) return open_image_source(from, told, nil) end, image_encoder = image_encoder, get_new_jpeg_quality = get_jpeg_quality }), nil
	end
	local function create_converter_pool()
		--: returns(worker_pool.WorkerPool(batch_conversion.ImageConverter, R))
		return fifo_worker_pool.create_fifo_worker_pool({ pool_event_loop = event_loop, log_worker_start_failure = log_message, create_worker = function(on_worker_exit)
			local converter, error_message = create_converter()
			if converter then converter.on_converter_exit = on_worker_exit end
			return converter, error_message
		end, close_worker = function(converter) converter.close() end, get_worker_capacity = function()
			local room = get_available_work_capacity and get_available_work_capacity()
			if not start_image_converter or not room then return 1, LEAST_PIXELS end
			local bytes = (room.free_memory_bytes or 0) * SHARE
			-- Half of it for the pictures.
			local wanted = app_settings.now().most_conversions_at_once.value or math.min(room.usable_processor_count, math.floor(bytes / 2 / FOR_HAND))
			return math.max(1, wanted), math.max(LEAST_PIXELS, bytes / 2 / FOR_PIXEL)
		end })
	end
	return function()
		return batch_conversion.create_batch_converter({ file_system = file_system, random_bytes = generate_random_bytes, conversion_event_loop = event_loop, create_converter = create_converter, create_image_copy_worker_pool = create_converter_pool })
	end, function()
		local converter_pool = create_converter_pool() --: is(converter_pool, worker_pool.WorkerPool(batch_conversion.ImageConverter, results.WithDataLosses(String)))
		local metadata_containers = containers.create_containers(byte_functions.create_inflate_function(memory_allocator), png_chunks.create_encoder(memory_allocator).encode_chunk)
		return image_file_conversion.create_image_file_conversion(converter_pool, image_dimensions.create_displayed_dimensions_finder(metadata_containers)), converter_pool.close_worker_pool
	end
end

return M
