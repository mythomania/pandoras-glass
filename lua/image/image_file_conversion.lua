-- Converts image files, several at a time, for files.converted_file.
--: local batch_conversion = require("image.batch_conversion")
--: local converted_file = require("files.converted_file")
--: local files = require("files.file")
local image_dimensions = require("image.image_dimensions")
local image_formats = require("pdog.image_formats")
local results = require("results")
--: local worker_pool = require("worker_pool")

local M = {}

-- Returns convert_image_file(image_file, format_options), whose result converts the content of this file each time it's called.
-- image_content_worker_pool: Its resource units are pixels. An image whose dimensions aren't known is converted alone.
-- find_displayed_dimensions: From image.image_dimensions.
function M.create_image_file_conversion(image_content_worker_pool, find_displayed_dimensions)
	--: is(image_content_worker_pool, worker_pool.WorkerPool(batch_conversion.ImageConverter, results.WithDataLosses(String))); is(find_displayed_dimensions, Function({ String }, { Optional(Number), Optional(Number) }))
	--: returns(Function({ files.File, image_formats.ImageFormatOptions }, { converted_file.ContentConversion }))
	return function(image_file, format_options)
		return function(callback)
			local operation_sequence = results.create_operation_sequence()
			operation_sequence.set_current_operation(image_file.read(function(read_result)
				if read_result.discriminator ~= "done" then return callback(read_result) end
				local image_bytes = read_result.value
				local width, height = find_displayed_dimensions(image_bytes:sub(1, image_dimensions.DIMENSION_READ_BYTES))
				operation_sequence.set_current_operation(image_content_worker_pool.run_on_pooled_worker({ resource_units = width and height and width * height, start_on_worker = function(converter, on_result)
					converter.convert_image_content(image_bytes, format_options, on_result)
					return { cancel = function() converter.cancel_conversion(function() on_result({ discriminator = "stopped" }) end) end }
				end }, callback))
			end))
			return operation_sequence.operation
		end
	end
end

return M
