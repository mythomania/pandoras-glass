-- Shows 3D models to somebody who is far away, such as a web page: that has the camera (model.camera), and gets the pictures.
--
--   ModelViews:
--     open(file, told): reads it. id: what the others call it. Fails if it isn't a model that can be read
--     show(id, told): has it ready to be drawn. least, most: the corners of the box around it
--     draw(wanted, told): a picture of it for this projection. is_exact: a PNG; otherwise it's a JPEG that is twice as high, with the colors, multiplied with alpha, above the alpha as gray.

--     await_textures(id, told): told when none is still on its way, with all that is lacking then. Until then drawing shows it without them
--     close(id, told): nobody wants it anymore
--     small(wanted, told): a preview, as a PNG
-- For a browser that draws the model itself (model.sent has what the words mean), all by the file, so nothing stays open for it:
--     describe(file, told): what is drawn, and where it lies in the two runs of bytes
--     geometry(wanted, told): at most PIECE bytes of the run of vertices or of indices, from byte `at`
--     small_textures(file, told): all pictures that the description names, at most SMALL pixels wide and high. Little-endian numbers of
--       32 bits: how many; for each the image, its full width and height (0 if it can't be read), and how many bytes its file has; then the files (PNG or JPEG)
--     texture(wanted, told): one picture, at most `size` pixels wide and high, as a PNG or JPEG. Colors aren't multiplied with alpha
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
--: Run = { at = Number, stride = Number, kind = String, parts = Number, is_normalized = Boolean }
--: Part = { mode = String, count = Number, indices = Optional(Run), position = Run, normal = Optional(Run), color = Optional(Run), uv = Optional(Run),
--:     vertex_end = Number, index_end = Number, base_color = List(Number), alpha_mode = String, alpha_cutoff = Number,
--:     is_double_sided = Boolean, is_unlit = Boolean, image = Optional(Number), wrap_u = String, wrap_v = String, uv_transform = List(Number),
--:     magnify = Optional(String), minify = Optional(String), between_levels = Optional(String) }
--: Draw = { part = Number, matrix = List(Number), is_mirrored = Boolean }
--: Described = { least = List(Number), most = List(Number), scale = Number, center = List(Number), vertex_bytes = Number, index_bytes = Number,
--:     parts = List(Part), draws = List(Draw), images = List(Number), lacks = List(Lack), cameras = List(Camera) }
--: Piece = { file = files.File, is_indices = Boolean, at = Number }
--: ToTexture = { file = files.File, image = Number, size = Number }
-- That they are kept open doesn't change anything for anybody, so a device that may only read can do all of this.
--: ModelViews = { open = results.ReadOnly(Function({ files.File, results.Told(Read) }, { Running })), show = results.ReadOnly(Function({ String, results.Told(Shown) }, { Running })), await_textures = results.ReadOnly(Function({ String, results.Told(Whole) }, { Running })),
--:     draw = results.ReadOnly(Function({ ToDraw, results.Told(results.Content(String)) }, { Running })), close = results.ReadOnly(Function({ String, results.Told(results.Nothing) }, { Running })), small = results.Lasting(Function({ ToPreview, results.Told(results.Content(String)) }, { Running })),
--:     describe = results.Lasting(Function({ files.File, results.Told(Described) }, { Running })), geometry = results.Lasting(Function({ Piece, results.Told(results.Content(String)) }, { Running })),
--:     small_textures = results.Lasting(Function({ files.File, results.Told(results.Content(String)) }, { Running })), texture = results.Lasting(Function({ ToTexture, results.Told(results.Content(String)) }, { Running })) }

return { GONE = "This model was closed.", SMALL = 64, PIECE = 4 * 1024 * 1024 }
