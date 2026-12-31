-- A ImageConverter of image.batch_conversion that works in the process that asks for it.
--
--   converting_here(system) -> a Converter. system: image_files: files.file_system's. open_to_convert, image_writing: linux.system's open_picture and write_pictures. new_jpeg_quality() -> of a JPEG that isn't made from one (1 to 100), or nil. The rest: as in computer.platform_interface
local batch_conversion = require("image.batch_conversion")
local convertible_files = require("image.convertible_files")
local crop_file = require("image.crop_file")
local flattened_reading = require("image.flattened_reading")
local memories = require("bind.memory")
local file_system = require("files.file_system")
local pictures = require("image.image")
local create_png_chunk_writer = require("draw.png_chunk")
local image_metadata = require("image.metadata.image_metadata")
local video_source = require("video.video_source")
local image_encoder = require("image.image_encoder")

--: InProcessConverterDependencies = { image_files = file_system.Files, memory = memories.Memory, now_ms = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), now_unix_seconds = Function({}, { Number }), open_image = Function({ video_source.MediaSource, pictures.ImageOpenedCallback }, { pictures.Request }), image_encoder = Optional(image_encoder.ImageEncoder), get_new_jpeg_quality = Function({}, { Optional(Number) }) }
--: extends(InProcessConverterDependencies, convertible_files.FileConverterDependencies)

return function(dependencies)
	--: is(dependencies, InProcessConverterDependencies)
	--: returns(batch_conversion.ImageConverter)
	local memory, now_ms, schedule = dependencies.memory, dependencies.now_ms, dependencies.schedule
	local create_png_chunk = create_png_chunk_writer(memory)
	local metadata_reader = image_metadata.create_metadata_reader({ memory = memory, open = dependencies.open_image, create_png_chunk = create_png_chunk, flattened_image_reader = flattened_reading.create_flattened_image_reader({ now_ms = now_ms, schedule = schedule, now_unix_seconds = dependencies.now_unix_seconds, memory = memory }) })
	local image_cropper = crop_file.create_image_cropper({ memory = memory, metadata_reader = metadata_reader, now_ms = now_ms, schedule = schedule, get_jpeg_quality = dependencies.get_new_jpeg_quality, image_encoder = dependencies.image_encoder })
	return convertible_files.create_file_converter(dependencies, image_cropper, create_png_chunk)
end
