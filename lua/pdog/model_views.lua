-- 3D models for somebody who is far away, such as a web page, whose browser draws them itself (model_3d.sent has what the words mean). All are asked by the file, so nothing stays open for anybody.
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

--: local Running = results.Operation
--: Camera = { name = String, field = Number, pose = List(Number), orthographic_half_height = Number }
--: Lack = { text = String, is_minor = Boolean }
--: ToPreview = { file = files.File, max_size_px = Number }
--: Limits = { geometry_bytes = Number, texture_bytes = Number }
--: BufferAccessor = { byte_offset = Number, stride = Number, component_type = String, component_count = Number, is_normalized = Boolean }
--: MeshPrimitive = { mode = String, count = Number, indices = Optional(BufferAccessor), position = BufferAccessor, normal = Optional(BufferAccessor), color = Optional(BufferAccessor), uv = Optional(BufferAccessor),
--:     vertex_end = Number, index_end = Number, base_color = List(Number), alpha_mode = String, alpha_cutoff = Number,
--:     is_double_sided = Boolean, is_unlit = Boolean, image = Optional(Number), wrap_u = String, wrap_v = String, uv_transform = List(Number),
--:     magnify = Optional(String), minify = Optional(String), between_levels = Optional(String) }
--: Draw = { primitive_index = Number, matrix = List(Number), is_mirrored = Boolean }
--: Described = { bounds_min = List(Number), bounds_max = List(Number), scale = Number, center = List(Number), vertex_bytes = Number, index_bytes = Number,
--:     mesh_primitives = List(MeshPrimitive), draw_calls = List(Draw), images = List(Number), warnings = List(Lack), cameras = List(Camera), front = Number }
--: Piece = { file = files.File, is_indices = Boolean, start_byte = Number }
--: ToTexture = { file = files.File, image = Number, size = Number }
-- A device that may only read can do all of this.
local ModelViews = {} --: is_interface(ModelViews)
function ModelViews.limits(on_model_views_limits_result)
	--: is(on_model_views_limits_result, results.ResultCallback(Limits))
	--: returns(Running)
end
function ModelViews.render_thumbnail(model_thumbnail_request, on_model_views_render_thumbnail_result)
	--: is(model_thumbnail_request, ToPreview)
	--: is(on_model_views_render_thumbnail_result, results.ResultCallback(results.Content(String)))
	--: returns(Running)
end
function ModelViews.describe(model_file, on_model_views_describe_result)
	--: is(model_file, files.File)
	--: is(on_model_views_describe_result, results.ResultCallback(Described))
	--: returns(Running)
end
function ModelViews.geometry(model_geometry_piece, on_model_views_geometry_result)
	--: is(model_geometry_piece, Piece)
	--: is(on_model_views_geometry_result, results.ResultCallback(results.Content(String)))
	--: returns(Running)
end
function ModelViews.small_textures(model_file, on_model_views_small_textures_result)
	--: is(model_file, files.File)
	--: is(on_model_views_small_textures_result, results.ResultCallback(results.Content(String)))
	--: returns(Running)
end
function ModelViews.texture(model_texture_request, on_model_views_texture_result)
	--: is(model_texture_request, ToTexture)
	--: is(on_model_views_texture_result, results.ResultCallback(results.Content(String)))
	--: returns(Running)
end

local model_views_interface_function_effects = {
	[ModelViews.limits] = { changes_nothing_observable = true },
	[ModelViews.render_thumbnail] = { changes_nothing_observable = true, always_returns_same_result = true },
	[ModelViews.describe] = { changes_nothing_observable = true, always_returns_same_result = true },
	[ModelViews.geometry] = { changes_nothing_observable = true, always_returns_same_result = true },
	[ModelViews.small_textures] = { changes_nothing_observable = true, always_returns_same_result = true },
	[ModelViews.texture] = { changes_nothing_observable = true, always_returns_same_result = true },
}
--: is(model_views_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return { SMALL = 64, PIECE = 4 * 1024 * 1024, ModelViews = ModelViews, model_views_interface_function_effects = model_views_interface_function_effects }
