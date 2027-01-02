-- The encoders of the image formats that the app writes itself: which implementation writes each format.
local file_system = require("files.file_system")
local image_encoder = require("image.image_encoder")
local image_libraries = require("image.libraries")
local memories = require("bind.memory")
local process_image_encoder = require("image.process_image_encoder")
local sandboxed_process = require("sandboxed_process.process")

local M = {}

function M.create_image_encoder(files, memory, root, start_process, architecture, library_folder)
	--: is(files, file_system.FileSystem); is(memory, memories.Memory); is(root, String)
	--: is(start_process, Function({ sandboxed_process.SandboxedProcessOptions }, { Optional(sandboxed_process.SandboxedProcess), Optional(String) }))
	--: is(architecture, String); is(library_folder, Optional(String))
	--: returns(image_encoder.ImageEncoder)
	local function find_encoder_libraries_of(library_name)
		--: is(library_name, String)
		--: returns(Function({}, { Optional(List(String)), Optional(String) }))
		return image_libraries.create_encoder_library_finder({ files = files, root = root, architecture = architecture, folder = library_folder, encoder_library_name = library_name })
	end
	local function create_format_process_encoder(encoded_format)
		--: is(encoded_format, process_image_encoder.ProcessEncodedFormat)
		--: returns(image_encoder.ImageEncoder)
		return process_image_encoder.create_process_image_encoder(files, memory, root, start_process, encoded_format)
	end
	return image_encoder.create_combined_image_encoder({
		webp = create_format_process_encoder({ written_format_name = "webp", encoder_module_name = "image/sandboxed_webp_encoder", find_encoder_libraries = find_encoder_libraries_of("webp"),
			module_allows_jit = false, sends_blue_first = true, max_encodable_side_px = 16383, max_encodable_pixel_count = 16383 * 16383, max_encodable_quality = 101 }),
		-- max_encodable_pixel_count: As many as programs that read AVIF take by default (AVIF_DEFAULT_IMAGE_SIZE_LIMIT).
		avif = create_format_process_encoder({ written_format_name = "avif", encoder_module_name = "image/sandboxed_avif_encoder", find_encoder_libraries = find_encoder_libraries_of("avif"),
			module_allows_jit = false, sends_blue_first = false, max_encodable_side_px = 32768, max_encodable_pixel_count = 2 ^ 28, max_encodable_quality = 101 }),
		-- GIF can't be lossless in the sense of quality 101, and needs no library.
		gif = create_format_process_encoder({ written_format_name = "gif", encoder_module_name = "image/sandboxed_gif_encoder", find_encoder_libraries = function() return {}, nil end,
			module_allows_jit = true, sends_blue_first = false, max_encodable_side_px = 65535, max_encodable_pixel_count = 65535 * 65535, max_encodable_quality = 100 }),
	})
end

return M
