-- What converts pictures for the program (image.batch_conversion): in processes of their own where the system has them, and otherwise in this one, one after the other.
--
--   converting(sys, settings, log) -> ManyConverting. sys: a Computer (computer.platform_interface). settings: pdog.settings'
local abilities = require("computer.platform_interface")
local apart = require("image.conversion_process")
local converting = require("image.batch_conversion")
local converting_here = require("image.in_process_converter")
local settings_of = require("pdog.settings")

-- Measured with PNG files of 0.5 and 12 megapixels that became JPEG: the memory of a process with the one that decodes for it, without a picture, and for each pixel of its picture (bytes).
local FOR_HAND, FOR_PIXEL = 60 * 2 ^ 20, 32
-- Of the memory that is free, all of them together take no more than this share. So many pixels are always possible.
local SHARE, LEAST_PIXELS = 1 / 4, 2 ^ 24

return function(sys, settings, log)
	--: is(sys, abilities.Computer); is(settings, settings_of.Settings); is(log, Function({ String }, {}))
	--: returns(converting.BatchConverter)
	local start, room_for_work = sys.start_image_converter, sys.get_available_capacity
	local function quality() return settings.now().edited_jpeg_quality.value end
	return converting.create_batch_converter({ file_system = sys.files, random_bytes = sys.random_bytes, log = log, create_converter = function()
		if start then return apart.create_conversion_client(function() return start(quality()) end) end
		return converting_here.create_in_process_converter({ image_files = sys.files, memory = sys.memory, now_ms = sys.now_ms, schedule = sys.schedule, now_unix_seconds = sys.now_unix_seconds, open_image = function(from, told) return sys.open_image_source(from, told, nil) end, image_encoder = sys.image_encoder, get_new_jpeg_quality = quality }), nil
	end, get_capacity = function()
		local room = room_for_work and room_for_work()
		if not start or not room then return 1, LEAST_PIXELS end
		local bytes = (room.free_memory_bytes or 0) * SHARE
		-- Half of it for the pictures.
		local wanted = settings.now().most_conversions_at_once.value or math.min(room.usable_processor_count, math.floor(bytes / 2 / FOR_HAND))
		return math.max(1, wanted), math.max(LEAST_PIXELS, bytes / 2 / FOR_PIXEL)
	end })
end
