-- A ImageConverter of picture.converting that works in the process that asks for it.
--
--   converting_here(system) -> a Converter. system: image_files: files.on_disk's. open_to_convert, image_writing: linux.system's open_picture and write_pictures. new_jpeg_quality() -> of a JPEG that isn't made from one (1 to 100), or nil. The rest: as in computer.abilities
local converting = require("picture.converting")
local converting_files = require("picture.converting_files")
local crop_files = require("picture.crop_file")
local flattened_reading = require("picture.flattened_reading")
local memories = require("bind.memory")
local on_disk = require("files.on_disk")
local pictures = require("picture.picture")
local png_chunk = require("draw.png_chunk")
local readings = require("picture.metadata.reading")
local sources = require("film.source")
local writing = require("picture.writing")

--: ConvertingTools = { image_files = on_disk.Files, memory = memories.Memory, now_ms = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), unix_time = Function({}, { Number }), open_to_convert = Function({ sources.MediaSource, pictures.ImageOpenedCallback }, { pictures.Request }), image_writing = Optional(writing.Writing), new_jpeg_quality = Function({}, { Optional(Number) }) }
--: extends(ConvertingTools, converting_files.FileConvertingTools)

return function(system)
	--: is(system, ConvertingTools)
	--: returns(converting.ImageConverter)
	local memory, now_ms, wake = system.memory, system.now_ms, system.schedule
	local chunk = png_chunk(memory)
	local reading = readings.new({ memory = memory, open = system.open_to_convert, chunk = chunk, flattened = flattened_reading.new({ now_ms = now_ms, schedule = wake, unix_time = system.unix_time, memory = memory }) })
	local cropping = crop_files.new({ memory = memory, metadata_reader = reading, now_ms = now_ms, schedule = wake, quality = system.new_jpeg_quality, write = system.image_writing })
	return converting_files.new(system, cropping, chunk)
end
