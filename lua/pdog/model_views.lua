-- 3D models for somebody who is far away, such as a web page, whose browser draws them itself (model.sent has what the words mean). All are asked by the file, so nothing stays open for anybody.
--
--   ModelViews:
--     small(wanted, told): a preview, as a PNG
--     limits(told): how much of a model a page loads by itself, and how much its textures may take there (bytes). These are settings, so they can change
--     describe(file, told): what is drawn, and where it lies in the two runs of bytes
--     geometry(wanted, told): at most PIECE bytes of the run of vertices or of indices, from byte `at`
--     small_textures(file, told): all pictures that the description names, at most SMALL pixels wide and high. Little-endian numbers of
--       32 bits: how many; for each the image, its full width and height (0 if it can't be read), and how many bytes its file has; then the files (PNG or JPEG)
--     texture(wanted, told): one picture, at most `size` pixels wide and high, as a PNG or JPEG. Colors aren't multiplied with alpha
local files = require("files.file")
local results = require("results")

--: local Running = results.Running
--: Camera = { name = String, field = Number, pose = List(Number), half = Number }
--: Lack = { text = String, is_minor = Boolean }
--: ToPreview = { file = files.File, side = Number }
--: Limits = { geometry_bytes = Number, texture_bytes = Number }
--: Run = { at = Number, stride = Number, kind = String, parts = Number, is_normalized = Boolean }
--: Part = { mode = String, count = Number, indices = Optional(Run), position = Run, normal = Optional(Run), color = Optional(Run), uv = Optional(Run),
--:     vertex_end = Number, index_end = Number, base_color = List(Number), alpha_mode = String, alpha_cutoff = Number,
--:     is_double_sided = Boolean, is_unlit = Boolean, image = Optional(Number), wrap_u = String, wrap_v = String, uv_transform = List(Number),
--:     magnify = Optional(String), minify = Optional(String), between_levels = Optional(String) }
--: Draw = { part = Number, matrix = List(Number), is_mirrored = Boolean }
--: Described = { least = List(Number), most = List(Number), scale = Number, center = List(Number), vertex_bytes = Number, index_bytes = Number,
--:     parts = List(Part), draws = List(Draw), images = List(Number), lacks = List(Lack), cameras = List(Camera), front = Number }
--: Piece = { file = files.File, is_indices = Boolean, at = Number }
--: ToTexture = { file = files.File, image = Number, size = Number }
-- A device that may only read can do all of this.
--: ModelViews = { limits = results.ReadOnly(Function({ results.Told(Limits) }, { Running })), small = results.Lasting(Function({ ToPreview, results.Told(results.Content(String)) }, { Running })),
--:     describe = results.Lasting(Function({ files.File, results.Told(Described) }, { Running })), geometry = results.Lasting(Function({ Piece, results.Told(results.Content(String)) }, { Running })),
--:     small_textures = results.Lasting(Function({ files.File, results.Told(results.Content(String)) }, { Running })), texture = results.Lasting(Function({ ToTexture, results.Told(results.Content(String)) }, { Running })) }

return { SMALL = 64, PIECE = 4 * 1024 * 1024 }
