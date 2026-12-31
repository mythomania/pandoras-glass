-- A ImageConverter of image.batch_conversion that works in the process that asks for it.
--
--   converting_here(system) -> a Converter. system: image_files: files.file_system's. open_to_convert, image_writing: linux.system's open_picture and write_pictures. new_jpeg_quality() -> of a JPEG that isn't made from one (1 to 100), or nil. The rest: as in computer.platform_interface
local converting = require("image.batch_conversion")
local converting_files = require("image.convertible_files")
local crop_files = require("image.crop_file")
local flattened_reading = require("image.flattened_reading")
local memories = require("bind.memory")
local on_disk = require("files.file_system")
local pictures = require("image.image")
local png_chunk = require("draw.png_chunk")
local readings = require("image.metadata.image_metadata")
local sources = require("video.video_source")
local writing = require("image.image_encoder")

--: ConvertingTools = { image_files = on_disk.Files, memory = memories.Memory, now_ms = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), now_unix_seconds = Function({}, { Number }), open_to_convert = Function({ sources.MediaSource, pictures.ImageOpenedCallback }, { pictures.Request }), image_writing = Optional(writing.Writing), new_jpeg_quality = Function({}, { Optional(Number) }) }
--: extends(ConvertingTools, converting_files.FileConvertingTools)

return function(system)
	--: is(system, ConvertingTools)
	--: returns(converting.ImageConverter)
	local memory, now_ms, wake = system.memory, system.now_ms, system.schedule
	local chunk = png_chunk(memory)
	local reading = readings.create_metadata_reader({ memory = memory, open = system.open_to_convert, create_png_chunk = chunk, flattened_image_reader = flattened_reading.new({ now_ms = now_ms, schedule = wake, now_unix_seconds = system.now_unix_seconds, memory = memory }) })
	local cropping = crop_files.new({ memory = memory, metadata_reader = reading, now_ms = now_ms, schedule = wake, quality = system.new_jpeg_quality, write = system.image_writing })
	return converting_files.new(system, cropping, chunk)
end
