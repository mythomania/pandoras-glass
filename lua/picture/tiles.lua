-- A picture in tiles of steps (picture.steps), for who is far from the file: a phone gets of a photograph what it shows of it. picture.making_tiles has them.
--
--   Tiles:
--     look(file, told): what there is of it. is_small: the file itself is to be shown, in every size: a browser can do that, and it's no more than the tiles would be;
--       media_type: as which it has to be asked for then. finest: its first step (picture.steps).
--       problem: what of the file isn't shown as it's meant, a sentence, or nil. shows_preview: it's only a small preview of the image, as the file holds no other
--     read_small(file, told): the last step, which is one tile, for lists: a JPEG, or a PNG if it's transparent somewhere. Or the file itself, if that is hardly more.
--       Nothing else has to be known for it
--     read_tile({ file, tile }, told): one tile, as a JPEG or a PNG
local files = require("files.file")
local results = require("results")
local steps = require("picture.steps")

--: local File = files.File
--: local Running = results.Running
--: Look = { width = Number, height = Number, count = Number, has_alpha = Boolean, is_small = Boolean, media_type = String, finest = Number, problem = Optional(String), shows_preview = Boolean }
--: Tile = { step = Number, column = Number, row = Number, number = Number }
--: extends(Tile, steps.Tile)
--: Wanted = { file = File, tile = Tile }
--: Tiles = { look = results.Lasting(Function({ File, results.Told(Look) }, { Running })), read_small = results.Lasting(Function({ File, results.Told(results.Content(String)) }, { Running })), read_tile = results.Lasting(Function({ Wanted, results.Told(results.Content(String)) }, { Running })) }

return {}
