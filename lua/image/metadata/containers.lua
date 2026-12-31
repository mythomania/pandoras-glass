-- The kinds of image files whose metadata can be found and removed. Another one is another entry in the list.
--
--   containers(inflate, chunk) -> List(Container). inflate: metadata.bytes' inflater. chunk(kind, data): a chunk of a PNG, as draw.png_chunk makes it
--   Container: label: what people call it. is(begins): whether a file is of that kind, by its first bytes
--     read(bytes, found): adds what is there to it (metadata.found). An error is about what comes after that
--     without(bytes, way) -> the same image without metadata. way: how it's turned (EXIF, 1 to 8), to be said in it again. A format that says this in another way ignores it. Raises an error if it isn't possible
local byte_functions = require("image.metadata.bytes")
local metadata_blocks = require("image.metadata.metadata_blocks")
local in_gif = require("image.metadata.in_gif")
local in_heif = require("image.metadata.in_heif")
local in_jpeg = require("image.metadata.in_jpeg")
local in_png = require("image.metadata.in_png")
local in_tiff = require("image.metadata.in_tiff")
local in_webp = require("image.metadata.in_webp")
local format_detection = require("media.format_detection")

--: MetadataContainer = { format_label = String, has_signature = Function({ String }, { Boolean }), read_metadata = Function({ String, metadata_blocks.FoundMetadata }, {}), remove_metadata = Function({ String, Number }, { String }) }

local function create_signature_check(format_name)
	--: is(format_name, String)
	--: returns(Function({ String }, { Boolean }))
	return function(first_bytes)
		--: is(first_bytes, String)
		return format_detection.picture(first_bytes) == format_name
	end
end

return function(inflate, create_png_chunk)
	--: is(inflate, byte_functions.Inflate); is(create_png_chunk, Function({ String, String }, { String }))
	local png = in_png.create_png_container(inflate)
	local webp = in_webp(function(found_metadata, s, chunks) png.read_chunks(found_metadata, s, chunks) end)
	local containers = {
		{ format_label = "PNG", has_signature = create_signature_check("PNG"), read_metadata = png.read_metadata, remove_metadata = function(s, way) return png.remove_metadata(s, way, create_png_chunk) end },
		{ format_label = "JPEG", has_signature = create_signature_check("JPEG"), read_metadata = in_jpeg.read_metadata, remove_metadata = in_jpeg.remove_metadata },
		{ format_label = "WebP", has_signature = create_signature_check("WEBP"), read_metadata = webp.read_metadata, remove_metadata = webp.remove_metadata },
		{ format_label = "GIF", has_signature = create_signature_check("GIF"), read_metadata = in_gif.read_metadata, remove_metadata = in_gif.remove_metadata },
		{ format_label = "TIFF", has_signature = create_signature_check("TIFF"), read_metadata = in_tiff.read_metadata, remove_metadata = in_tiff.remove_metadata },
		{ format_label = "HEIC", has_signature = create_signature_check("HEIC"), read_metadata = in_heif.read_metadata, remove_metadata = in_heif.remove_metadata },
		{ format_label = "AVIF", has_signature = create_signature_check("AVIF"), read_metadata = in_heif.read_metadata, remove_metadata = in_heif.remove_metadata },
	} --: is(containers, List(MetadataContainer))
	return containers
end
