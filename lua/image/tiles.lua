-- Declares the interface through which a remote client, such as a phone, reads an image in tiles (image.mipmap_tiles), so that it only
-- transfers what is visible. image.tile_reader implements it.
local files = require("files.file")
local results = require("results")
local mipmap_tiles = require("image.mipmap_tiles")

--: local File = files.File
--: local Running = results.Operation
-- should_display_file: Show the file itself at every size. A browser supports the format, and the file isn't larger than the tiles would
-- be.
-- media_type: The media type of the file, or "" if browsers don't support it.
-- display_warning: What of the file isn't shown correctly, as a sentence, or nil.
-- shows_preview: This is only a small preview, because the file contains no other image.
--: TiledImageInfo = { width = Number, height = Number, frame_count = Number, has_alpha = Boolean, should_display_file = Boolean, media_type = String, finest_mipmap_level = Number, display_warning = Optional(String), shows_preview = Boolean }
--: Tile = { mipmap_level = Number, column = Number, row = Number, frame_number = Number }
--: extends(Tile, mipmap_tiles.MipmapTile)
--: TileRequest = { file = File, tile = Tile }
-- read_small(file, callback): Reads the coarsest level, which is a single tile, for lists. The result is a JPEG, a PNG if the image has
-- transparent pixels, or the file itself if that is hardly larger. Doesn't require read_info.
-- read_tile(tile_request, callback): Reads one tile as a JPEG or a PNG.
local ImageTileReader = {} --: is_interface(ImageTileReader)
function ImageTileReader.read_info(tiled_image_file, on_image_tile_reader_read_info_result)
	--: is(tiled_image_file, File)
	--: is(on_image_tile_reader_read_info_result, results.ResultCallback(TiledImageInfo))
	--: returns(Running)
end
function ImageTileReader.read_small(tiled_image_file, on_image_tile_reader_read_small_result)
	--: is(tiled_image_file, File)
	--: is(on_image_tile_reader_read_small_result, results.ResultCallback(results.Content(String)))
	--: returns(Running)
end
function ImageTileReader.read_tile(image_tile_request, on_image_tile_reader_read_tile_result)
	--: is(image_tile_request, TileRequest)
	--: is(on_image_tile_reader_read_tile_result, results.ResultCallback(results.Content(String)))
	--: returns(Running)
end

local tiles_interface_function_effects = {
	[ImageTileReader.read_info] = { changes_nothing_observable = true, always_returns_same_result = true },
	[ImageTileReader.read_small] = { changes_nothing_observable = true, always_returns_same_result = true },
	[ImageTileReader.read_tile] = { changes_nothing_observable = true, always_returns_same_result = true },
}
--: is(tiles_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return { ImageTileReader = ImageTileReader, tiles_interface_function_effects = tiles_interface_function_effects }
