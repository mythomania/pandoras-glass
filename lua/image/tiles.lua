-- A picture in tiles of steps (image.mipmap_tiles), for who is far from the file: a phone gets of a photograph what it shows of it. image.making_tiles has them.
--
--   Tiles:
--     look(file, told): what there is of it. is_small: the file itself is to be shown, in every size: a browser can do that, and it's no more than the tiles would be;
--       media_type: as which it has to be asked for then. finest: its first step (image.mipmap_tiles).
--       problem: what of the file isn't shown as it's meant, a sentence, or nil. shows_preview: it's only a small preview of the image, as the file holds no other
--     read_small(file, told): the last step, which is one tile, for lists: a JPEG, or a PNG if it's transparent somewhere. Or the file itself, if that is hardly more.
--       Nothing else has to be known for it
--     read_tile({ file, tile }, told): one tile, as a JPEG or a PNG
local files = require("files.file")
local results = require("results")
local mipmap_tiles = require("image.mipmap_tiles")

--: local File = files.File
--: local Running = results.Operation
--: TiledImageInfo = { width = Number, height = Number, frame_count = Number, has_alpha = Boolean, should_display_file = Boolean, media_type = String, finest_mipmap_level = Number, display_warning = Optional(String), shows_preview = Boolean }
--: Tile = { mipmap_level = Number, column = Number, row = Number, frame_number = Number }
--: extends(Tile, mipmap_tiles.MipmapTile)
--: TileRequest = { file = File, tile = Tile }
--: ImageTileReader = { read_info = results.ImmutableResult(Function({ File, results.ResultCallback(TiledImageInfo) }, { Running })), read_small = results.ImmutableResult(Function({ File, results.ResultCallback(results.Content(String)) }, { Running })), read_tile = results.ImmutableResult(Function({ TileRequest, results.ResultCallback(results.Content(String)) }, { Running })) }

return {}
