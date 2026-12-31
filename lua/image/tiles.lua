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
--: ImageTileReader = { read_info = results.ImmutableResult(Function({ File, results.ResultCallback(TiledImageInfo) }, { Running })), read_small = results.ImmutableResult(Function({ File, results.ResultCallback(results.Content(String)) }, { Running })), read_tile = results.ImmutableResult(Function({ TileRequest, results.ResultCallback(results.Content(String)) }, { Running })) }

return {}
