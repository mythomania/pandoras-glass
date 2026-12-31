-- The kinds of image files whose metadata can be found and removed. Another one is another entry in the list.
--
--   containers(inflate, chunk) -> List(Container). inflate: metadata.bytes' inflater. chunk(chunk_type, data): encodes a chunk of a PNG, as a PngChunkEncoder of draw.png_chunk does
--   Container: label: what people call it. is(begins): whether a file is of that kind, by its first bytes
--     read(bytes, found): adds what is there to it (metadata.found). An error is about what comes after that
--     without(bytes, way) -> the same image without metadata. way: how it's turned (EXIF, 1 to 8), to be said in it again. A format that says this in another way ignores it. Raises an error if it isn't possible
local bytes = require("image.metadata.bytes")
local founds = require("image.metadata.metadata_blocks")
local in_gif = require("image.metadata.in_gif")
local in_heif = require("image.metadata.in_heif")
local in_jpeg = require("image.metadata.in_jpeg")
local in_png = require("image.metadata.in_png")
local in_tiff = require("image.metadata.in_tiff")
local in_webp = require("image.metadata.in_webp")
local recognizing = require("media.format_detection")

--: Container = { label = String, is = Function({ String }, { Boolean }), read = Function({ String, founds.Found }, {}), without = Function({ String, Number }, { String }) }

local function by_name(name)
	--: is(name, String)
	--: returns(Function({ String }, { Boolean }))
	return function(begins)
		--: is(begins, String)
		return recognizing.picture(begins) == name
	end
end

return function(inflate, chunk)
	--: is(inflate, bytes.Inflate); is(chunk, Function({ String, String }, { String }))
	local png = in_png.png(inflate)
	local webp = in_webp(function(found, s, all) png.read_chunks(found, s, all) end)
	local all = {
		{ label = "PNG", is = by_name("PNG"), read = png.read, without = function(s, way) return png.without(s, way, chunk) end },
		{ label = "JPEG", is = by_name("JPEG"), read = in_jpeg.read, without = in_jpeg.remove_metadata },
		{ label = "WebP", is = by_name("WEBP"), read = webp.read, without = webp.without },
		{ label = "GIF", is = by_name("GIF"), read = in_gif.read, without = in_gif.remove_metadata },
		{ label = "TIFF", is = by_name("TIFF"), read = in_tiff.read, without = in_tiff.remove_metadata },
		{ label = "HEIC", is = by_name("HEIC"), read = in_heif.read, without = in_heif.remove_metadata },
		{ label = "AVIF", is = by_name("AVIF"), read = in_heif.read, without = in_heif.remove_metadata },
	} --: is(all, List(Container))
	return all
end
