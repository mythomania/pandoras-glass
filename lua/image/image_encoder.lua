-- The interface for writing images in the formats that the app encodes with its own code or with libraries built on this computer.
-- pdog.startup.image_encoders chooses what writes each format.
local memories = require("bind.memory")
local results = require("results")
--: local file_system = require("files.file_system")
local sandboxed_process = require("sandboxed_process.process")

local M = {}

-- format: "webp", "avif" or "gif".
-- quality: 0 (smallest file) to 100 (closest to the original), or 101 for lossless.
-- effort: 0 (fast) to 10 (smallest file).
-- loop_count: How often an animation plays. 0: Forever.
-- icc_profile, exif_bytes, xmp_packet: Metadata to embed, or nil. The EXIF starts with the TIFF header.
--: ImageEncodingRequest = { format = String, width = Number, height = Number, quality = Number, effort = Number, loop_count = Number, icc_profile = Optional(String), exif_bytes = Optional(String), xmp_packet = Optional(String) }
-- Called with the bytes of the file, or with nil and the error message.
--: ImageEncodedCallback = Function({ Optional(String), Optional(String) }, {})
-- add_frame(pixels, duration_ms): Adds an image, or the next frame of an animation. The pixels are RGBA with one byte per channel, not
-- premultiplied. Returns nil and the error message if it fails.
-- finish(callback): Encodes the file.
-- discard(): Cancels the encoding and frees its resources.
--: ImageEncoding = { add_frame = Function({ memories.Bytes, Number }, { Optional(Boolean), Optional(String) }), finish = Function({ ImageEncodedCallback }, { results.Operation }), discard = Function({}, {}) }
-- Implemented for each format, and by what combines them.
-- can_write_format(format): Returns whether files of this format can be written now.
-- find_unavailability_reason(format): Returns a message for the user if the format can't be written now, or nil.
-- begin_encoding(encoding_request): Returns an ImageEncoding, or nil and the error message.
--: ImageEncoder = { can_write_format = Function({ String }, { Boolean }), find_unavailability_reason = Function({ String }, { Optional(String) }), begin_encoding = Function({ ImageEncodingRequest }, { Optional(ImageEncoding), Optional(String) }) }
--: is_data_type(ImageEncoding); is_data_type(ImageEncoder)
-- The arguments of create_image_encoder: files, memory, the repository's folder, what starts sandboxed processes, the processor, and the
-- folder of libraries built on this computer, or nil if nothing can be installed. pdog.startup.image_encoders implements it.
--: ImageEncoderConstructorDependency = { create_image_encoder = Function({ file_system.FileSystem, memories.Memory, String, Function({ sandboxed_process.SandboxedProcessOptions }, { Optional(sandboxed_process.SandboxedProcess), Optional(String) }), String, Optional(String) }, { ImageEncoder }) }
--: is_data_type(ImageEncoderConstructorDependency)

local UNKNOWN_FORMAT_MESSAGE = "this format can't be written"

-- The ImageEncoder that hands each format to its own.
-- encoders_by_format: By format name.
function M.create_combined_image_encoder(encoders_by_format)
	--: is(encoders_by_format, Map(String, ImageEncoder))
	--: returns(ImageEncoder)
	local image_encoder = { can_write_format = function(format)
		local format_encoder = encoders_by_format[format]
		return format_encoder ~= nil and format_encoder.can_write_format(format)
	end, find_unavailability_reason = function(format)
		local format_encoder = encoders_by_format[format]
		if not format_encoder then return UNKNOWN_FORMAT_MESSAGE end
		return format_encoder.find_unavailability_reason(format)
	end, begin_encoding = function(encoding_request)
		local format_encoder = encoders_by_format[encoding_request.format]
		if not format_encoder then return nil, UNKNOWN_FORMAT_MESSAGE end
		return format_encoder.begin_encoding(encoding_request)
	end } --: is(image_encoder, ImageEncoder)
	return image_encoder
end

return M
