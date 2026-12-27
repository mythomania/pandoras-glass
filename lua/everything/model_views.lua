-- Shows 3D models to somebody who is far away, such as a web page: that has the camera (model.camera), and gets the pictures.
--
--   ModelViews:
--     open(file, told): reads it. id: what the others call it. Fails if it isn't a model that can be read
--     show(id, told): has it ready to be drawn. least, most: the corners of the box around it
--     draw(wanted, told): a picture of it for this projection. is_exact: a PNG; otherwise it's a JPEG that is twice as high, with the colors, multiplied with alpha, above the alpha as gray.

--     await_textures(id, told): told when none is still on its way, with all that is lacking then. Until then drawing shows it without them
--     close(id, told): nobody wants it anymore
--     small(wanted, told): a preview, as a PNG
-- A device can have few at once. Fails with GONE for one that had to go, which can be opened again.
local files = require("files.file")
local results = require("results")

--: local Running = results.Running
--: Camera = { name = String, field = Number, pose = List(Number), half = Number }
--: Lack = { text = String, is_minor = Boolean }
--: Read = { id = String, cameras = List(Camera), lacks = List(Lack) }
--: Shown = { least = List(Number), most = List(Number), lacks = List(Lack) }
--: Whole = { lacks = List(Lack) }
-- light: as model.camera's Projection has it, or empty for the usual one.
--: ToDraw = { id = String, to_screen = List(Number), eye = List(Number), light = List(Number), width = Number, height = Number, is_exact = Boolean }
--: ToPreview = { file = files.File, side = Number }
-- That they are kept open doesn't change anything for anybody, so a device that may only read can do all of this.
--: ModelViews = { open = results.ReadOnly(Function({ files.File, results.Told(Read) }, { Running })), show = results.ReadOnly(Function({ String, results.Told(Shown) }, { Running })), await_textures = results.ReadOnly(Function({ String, results.Told(Whole) }, { Running })),
--:     draw = results.ReadOnly(Function({ ToDraw, results.Told(results.Content(String)) }, { Running })), close = results.ReadOnly(Function({ String, results.Told(results.Nothing) }, { Running })), small = results.Lasting(Function({ ToPreview, results.Told(results.Content(String)) }, { Running })) }

return { GONE = "This model was closed." }
