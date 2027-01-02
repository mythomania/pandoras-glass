-- Creates an ImageConverter of image.batch_conversion that works in the current process.
--: local batch_conversion = require("image.batch_conversion")
local convertible_files = require("image.convertible_files")
local image_cropping = require("image.image_cropper")
local flattened_reading = require("image.flattened_reading")
local memories = require("bind.memory")
local file_system = require("files.file_system")
local image_reader = require("image.image_reader")
local png_chunks = require("draw.png_chunk")
local image_metadata = require("image.metadata.image_metadata")
local video_source = require("video.media_source")
local image_encoder = require("image.image_encoder")

local M = {}

-- get_new_jpeg_quality(): Returns the quality (1 to 100) of a JPEG that isn't made from a JPEG, or nil.
--: InProcessConverterDependencies = { image_files = file_system.FileSystem, memory = memories.Memory, now_ms = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), now_unix_seconds = Function({}, { Number }), open_image = Function({ video_source.MediaSource, image_reader.ImageOpenedCallback }, { image_reader.Request }), image_encoder = Optional(image_encoder.ImageEncoder), get_new_jpeg_quality = Function({}, { Optional(Number) }) }
--: is_data_type(InProcessConverterDependencies)
--: extends(InProcessConverterDependencies, convertible_files.FileConverterDependencies)

function M.create_in_process_converter(dependencies)
	--: is(dependencies, InProcessConverterDependencies)
	--: returns(batch_conversion.ImageConverter)
	local memory, now_ms, schedule = dependencies.memory, dependencies.now_ms, dependencies.schedule
	local create_png_chunk = png_chunks.create_encoder(memory).encode_chunk
	local metadata_reader = image_metadata.create_metadata_reader({ memory = memory, open = dependencies.open_image, create_png_chunk = create_png_chunk, flattened_image_reader = flattened_reading.create_flattened_image_reader({ now_ms = now_ms, schedule = schedule, now_unix_seconds = dependencies.now_unix_seconds, memory = memory }) })
	local image_cropper = image_cropping.create_image_cropper({ memory = memory, metadata_reader = metadata_reader, now_ms = now_ms, schedule = schedule, get_jpeg_quality = dependencies.get_new_jpeg_quality, image_encoder = dependencies.image_encoder })
	return convertible_files.create_file_converter(dependencies, image_cropper, create_png_chunk)
end

return M
