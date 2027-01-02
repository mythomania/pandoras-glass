-- Lists the image formats whose metadata can be read and removed.
local byte_functions = require("image.metadata.bytes")
local metadata_blocks = require("image.metadata.metadata_blocks")
local in_gif = require("image.metadata.in_gif")
local in_heif = require("image.metadata.in_heif")
local in_jpeg = require("image.metadata.in_jpeg")
local in_png = require("image.metadata.in_png")
local in_qoi = require("image.metadata.in_qoi")
local in_tiff = require("image.metadata.in_tiff")
local in_webp = require("image.metadata.in_webp")
local format_detection = require("media.format_detection")

local M = {}

-- format_label: The name for people.
-- has_signature(first_bytes): Returns whether a file that starts with these bytes has this format.
-- read_metadata(bytes, found_metadata): Adds the metadata of the file. If it raises an error, the metadata before the damaged part was
-- added.
-- remove_metadata(bytes, orientation): Returns the file without metadata. orientation: The EXIF orientation (1 to 8) to write into the new
-- file. Ignored by formats that store the orientation elsewhere. Raises an error if it isn't possible.
--: MetadataContainer = { format_label = String, has_signature = Function({ String }, { Boolean }), read_metadata = Function({ String, metadata_blocks.FoundMetadata }, {}), remove_metadata = Function({ String, Number }, { String }) }
--: extends(MetadataContainer, in_webp.WebpContainer)

local function create_signature_check(format_name)
	--: is(format_name, String)
	--: returns(Function({ String }, { Boolean }))
	return function(first_bytes)
		--: is(first_bytes, String)
		return format_detection.detect_image_format(first_bytes) == format_name
	end
end

-- create_containers(inflate, create_png_chunk): Returns the supported formats.
-- create_png_chunk(chunk_type, data): Returns the bytes of a PNG chunk, like a PngChunkEncoder of draw.png_chunk.
function M.create_containers(inflate, create_png_chunk)
	--: is(inflate, byte_functions.Inflate); is(create_png_chunk, Function({ String, String }, { String }))
	--: returns(List(MetadataContainer))
	local png = in_png.create_png_container(inflate)
	local webp = in_webp.create_webp_container(function(found_metadata, s, chunks) png.read_chunks(found_metadata, s, chunks) end)
	local containers = {
		{ format_label = "PNG", has_signature = create_signature_check("PNG"), read_metadata = png.read_metadata, remove_metadata = function(s, way) return png.remove_metadata(s, way, create_png_chunk) end },
		{ format_label = "JPEG", has_signature = create_signature_check("JPEG"), read_metadata = in_jpeg.read_metadata, remove_metadata = in_jpeg.remove_metadata },
		{ format_label = "WebP", has_signature = create_signature_check("WEBP"), read_metadata = webp.read_metadata, remove_metadata = webp.remove_metadata },
		{ format_label = "GIF", has_signature = create_signature_check("GIF"), read_metadata = in_gif.read_metadata, remove_metadata = in_gif.remove_metadata },
		{ format_label = "QOI", has_signature = create_signature_check("QOI"), read_metadata = in_qoi.read_metadata, remove_metadata = function(qoi_file_bytes) return qoi_file_bytes end },
		{ format_label = "TIFF", has_signature = create_signature_check("TIFF"), read_metadata = in_tiff.read_metadata, remove_metadata = in_tiff.remove_metadata },
		{ format_label = "HEIC", has_signature = create_signature_check("HEIC"), read_metadata = in_heif.read_metadata, remove_metadata = in_heif.remove_metadata },
		{ format_label = "AVIF", has_signature = create_signature_check("AVIF"), read_metadata = in_heif.read_metadata, remove_metadata = in_heif.remove_metadata },
	} --: is(containers, List(MetadataContainer))
	return containers
end

return M
