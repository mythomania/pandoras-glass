-- From lua/pdog/model_views.lua. Made by lua/web/carried_from_annotations/write_codecs.lua: don't change it here.
local carried = require("web.codec")
local model_views = require("pdog.model_views")
local json = require("web.json")
local values = require("web.argument_validation")
local weak = require("web.weak_map")
local file_codec = require("files.file_codec")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "1a89b287"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local ModelViews_of = weak.create() --: is(ModelViews_of, weak.WeakTable(carried.RegisteredObject, model_views.ModelViews))
local ModelViews_at = weak.create() --: is(ModelViews_at, weak.WeakTable(model_views.ModelViews, String))

function M.Camera(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(model_views.Camera))
	local function write(value, way)
		--: is(value, model_views.Camera)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("name", carried.text.write(value.name, way .. "/name")), carried.serialize_field("field", carried.number.write(value.field, way .. "/field")), carried.serialize_field("pose", carried.list(carried.number, side).write(value.pose, way .. "/pose")), carried.serialize_field("orthographic_half_height", carried.number.write(value.orthographic_half_height, way .. "/orthographic_half_height")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(model_views.Camera)
		local f = values.expect_fields(value)
		return { name = carried.text.read(f.name), field = carried.number.read(f.field), pose = carried.list(carried.number, side).read(f.pose), orthographic_half_height = carried.number.read(f.orthographic_half_height) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Lack(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(model_views.Lack))
	local function write(value, way)
		--: is(value, model_views.Lack)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("text", carried.text.write(value.text, way .. "/text")), carried.serialize_field("is_minor", carried.boolean.write(value.is_minor, way .. "/is_minor")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(model_views.Lack)
		local f = values.expect_fields(value)
		return { text = carried.text.read(f.text), is_minor = carried.boolean.read(f.is_minor) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.ToPreview(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(model_views.ToPreview))
	local function write(value, way)
		--: is(value, model_views.ToPreview)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("file", file_codec.File(side).write(value.file, way .. "/file")), carried.serialize_field("max_size_px", carried.number.write(value.max_size_px, way .. "/max_size_px")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(model_views.ToPreview)
		local f = values.expect_fields(value)
		return { file = file_codec.File(side).read(f.file), max_size_px = carried.number.read(f.max_size_px) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Limits(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(model_views.Limits))
	local function write(value, way)
		--: is(value, model_views.Limits)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("geometry_bytes", carried.number.write(value.geometry_bytes, way .. "/geometry_bytes")), carried.serialize_field("texture_bytes", carried.number.write(value.texture_bytes, way .. "/texture_bytes")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(model_views.Limits)
		local f = values.expect_fields(value)
		return { geometry_bytes = carried.number.read(f.geometry_bytes), texture_bytes = carried.number.read(f.texture_bytes) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.BufferAccessor(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(model_views.BufferAccessor))
	local function write(value, way)
		--: is(value, model_views.BufferAccessor)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("byte_offset", carried.number.write(value.byte_offset, way .. "/byte_offset")), carried.serialize_field("stride", carried.number.write(value.stride, way .. "/stride")), carried.serialize_field("component_type", carried.text.write(value.component_type, way .. "/component_type")), carried.serialize_field("component_count", carried.number.write(value.component_count, way .. "/component_count")), carried.serialize_field("is_normalized", carried.boolean.write(value.is_normalized, way .. "/is_normalized")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(model_views.BufferAccessor)
		local f = values.expect_fields(value)
		return { byte_offset = carried.number.read(f.byte_offset), stride = carried.number.read(f.stride), component_type = carried.text.read(f.component_type), component_count = carried.number.read(f.component_count), is_normalized = carried.boolean.read(f.is_normalized) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.MeshPrimitive(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(model_views.MeshPrimitive))
	local function write(value, way)
		--: is(value, model_views.MeshPrimitive)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("mode", carried.text.write(value.mode, way .. "/mode")), carried.serialize_field("count", carried.number.write(value.count, way .. "/count")), carried.serialize_field("indices", carried.optional(M.BufferAccessor(side)).write(value.indices, way .. "/indices")), carried.serialize_field("position", M.BufferAccessor(side).write(value.position, way .. "/position")), carried.serialize_field("normal", carried.optional(M.BufferAccessor(side)).write(value.normal, way .. "/normal")), carried.serialize_field("color", carried.optional(M.BufferAccessor(side)).write(value.color, way .. "/color")), carried.serialize_field("uv", carried.optional(M.BufferAccessor(side)).write(value.uv, way .. "/uv")), carried.serialize_field("vertex_end", carried.number.write(value.vertex_end, way .. "/vertex_end")), carried.serialize_field("index_end", carried.number.write(value.index_end, way .. "/index_end")), carried.serialize_field("base_color", carried.list(carried.number, side).write(value.base_color, way .. "/base_color")), carried.serialize_field("alpha_mode", carried.text.write(value.alpha_mode, way .. "/alpha_mode")), carried.serialize_field("alpha_cutoff", carried.number.write(value.alpha_cutoff, way .. "/alpha_cutoff")), carried.serialize_field("is_double_sided", carried.boolean.write(value.is_double_sided, way .. "/is_double_sided")), carried.serialize_field("is_unlit", carried.boolean.write(value.is_unlit, way .. "/is_unlit")), carried.serialize_field("image", carried.optional(carried.number).write(value.image, way .. "/image")), carried.serialize_field("wrap_u", carried.text.write(value.wrap_u, way .. "/wrap_u")), carried.serialize_field("wrap_v", carried.text.write(value.wrap_v, way .. "/wrap_v")), carried.serialize_field("uv_transform", carried.list(carried.number, side).write(value.uv_transform, way .. "/uv_transform")), carried.serialize_field("magnify", carried.optional(carried.text).write(value.magnify, way .. "/magnify")), carried.serialize_field("minify", carried.optional(carried.text).write(value.minify, way .. "/minify")), carried.serialize_field("between_levels", carried.optional(carried.text).write(value.between_levels, way .. "/between_levels")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(model_views.MeshPrimitive)
		local f = values.expect_fields(value)
		return { mode = carried.text.read(f.mode), count = carried.number.read(f.count), indices = carried.optional(M.BufferAccessor(side)).read(f.indices), position = M.BufferAccessor(side).read(f.position), normal = carried.optional(M.BufferAccessor(side)).read(f.normal), color = carried.optional(M.BufferAccessor(side)).read(f.color), uv = carried.optional(M.BufferAccessor(side)).read(f.uv), vertex_end = carried.number.read(f.vertex_end), index_end = carried.number.read(f.index_end), base_color = carried.list(carried.number, side).read(f.base_color), alpha_mode = carried.text.read(f.alpha_mode), alpha_cutoff = carried.number.read(f.alpha_cutoff), is_double_sided = carried.boolean.read(f.is_double_sided), is_unlit = carried.boolean.read(f.is_unlit), image = carried.optional(carried.number).read(f.image), wrap_u = carried.text.read(f.wrap_u), wrap_v = carried.text.read(f.wrap_v), uv_transform = carried.list(carried.number, side).read(f.uv_transform), magnify = carried.optional(carried.text).read(f.magnify), minify = carried.optional(carried.text).read(f.minify), between_levels = carried.optional(carried.text).read(f.between_levels) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Draw(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(model_views.Draw))
	local function write(value, way)
		--: is(value, model_views.Draw)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("primitive_index", carried.number.write(value.primitive_index, way .. "/primitive_index")), carried.serialize_field("matrix", carried.list(carried.number, side).write(value.matrix, way .. "/matrix")), carried.serialize_field("is_mirrored", carried.boolean.write(value.is_mirrored, way .. "/is_mirrored")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(model_views.Draw)
		local f = values.expect_fields(value)
		return { primitive_index = carried.number.read(f.primitive_index), matrix = carried.list(carried.number, side).read(f.matrix), is_mirrored = carried.boolean.read(f.is_mirrored) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Described(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(model_views.Described))
	local function write(value, way)
		--: is(value, model_views.Described)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("bounds_min", carried.list(carried.number, side).write(value.bounds_min, way .. "/bounds_min")), carried.serialize_field("bounds_max", carried.list(carried.number, side).write(value.bounds_max, way .. "/bounds_max")), carried.serialize_field("scale", carried.number.write(value.scale, way .. "/scale")), carried.serialize_field("center", carried.list(carried.number, side).write(value.center, way .. "/center")), carried.serialize_field("vertex_bytes", carried.number.write(value.vertex_bytes, way .. "/vertex_bytes")), carried.serialize_field("index_bytes", carried.number.write(value.index_bytes, way .. "/index_bytes")), carried.serialize_field("mesh_primitives", carried.list(M.MeshPrimitive(side), side).write(value.mesh_primitives, way .. "/mesh_primitives")), carried.serialize_field("draw_calls", carried.list(M.Draw(side), side).write(value.draw_calls, way .. "/draw_calls")), carried.serialize_field("images", carried.list(carried.number, side).write(value.images, way .. "/images")), carried.serialize_field("warnings", carried.list(M.Lack(side), side).write(value.warnings, way .. "/warnings")), carried.serialize_field("cameras", carried.list(M.Camera(side), side).write(value.cameras, way .. "/cameras")), carried.serialize_field("front", carried.number.write(value.front, way .. "/front")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(model_views.Described)
		local f = values.expect_fields(value)
		return { bounds_min = carried.list(carried.number, side).read(f.bounds_min), bounds_max = carried.list(carried.number, side).read(f.bounds_max), scale = carried.number.read(f.scale), center = carried.list(carried.number, side).read(f.center), vertex_bytes = carried.number.read(f.vertex_bytes), index_bytes = carried.number.read(f.index_bytes), mesh_primitives = carried.list(M.MeshPrimitive(side), side).read(f.mesh_primitives), draw_calls = carried.list(M.Draw(side), side).read(f.draw_calls), images = carried.list(carried.number, side).read(f.images), warnings = carried.list(M.Lack(side), side).read(f.warnings), cameras = carried.list(M.Camera(side), side).read(f.cameras), front = carried.number.read(f.front) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Piece(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(model_views.Piece))
	local function write(value, way)
		--: is(value, model_views.Piece)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("file", file_codec.File(side).write(value.file, way .. "/file")), carried.serialize_field("is_indices", carried.boolean.write(value.is_indices, way .. "/is_indices")), carried.serialize_field("start_byte", carried.number.write(value.start_byte, way .. "/start_byte")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(model_views.Piece)
		local f = values.expect_fields(value)
		return { file = file_codec.File(side).read(f.file), is_indices = carried.boolean.read(f.is_indices), start_byte = carried.number.read(f.start_byte) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.ToTexture(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(model_views.ToTexture))
	local function write(value, way)
		--: is(value, model_views.ToTexture)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("file", file_codec.File(side).write(value.file, way .. "/file")), carried.serialize_field("image", carried.number.write(value.image, way .. "/image")), carried.serialize_field("size", carried.number.write(value.size, way .. "/size")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(model_views.ToTexture)
		local f = values.expect_fields(value)
		return { file = file_codec.File(side).read(f.file), image = carried.number.read(f.image), size = carried.number.read(f.size) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.ModelViews(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(model_views.ModelViews))
	local function write(value, way)
		--: is(value, model_views.ModelViews)
		--: is(way, String)
		--: returns(String)
		local at = ModelViews_at.get(value)
		if at then return carried.serialize_reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_limits = value.limits
		calls["limits"] = { side_effects = "reads", call = function(_, own_way, hear)
			return carried.serve_call(own_limits, M.Limits(side), own_way, hear)
		end }
		local own_render_thumbnail = value.render_thumbnail
		calls["render_thumbnail"] = { side_effects = "reads", is_immutable = true, call = function(given, own_way, hear)
			local own_given = M.ToPreview(side).read(given)
			return carried.serve_call(function(told) return own_render_thumbnail(own_given, told) end, carried.content, own_way, hear)
		end }
		local own_describe = value.describe
		calls["describe"] = { side_effects = "reads", is_immutable = true, call = function(given, own_way, hear)
			local own_given = file_codec.File(side).read(given)
			return carried.serve_call(function(told) return own_describe(own_given, told) end, M.Described(side), own_way, hear)
		end }
		local own_geometry = value.geometry
		calls["geometry"] = { side_effects = "reads", is_immutable = true, call = function(given, own_way, hear)
			local own_given = M.Piece(side).read(given)
			return carried.serve_call(function(told) return own_geometry(own_given, told) end, carried.content, own_way, hear)
		end }
		local own_small_textures = value.small_textures
		calls["small_textures"] = { side_effects = "reads", is_immutable = true, call = function(given, own_way, hear)
			local own_given = file_codec.File(side).read(given)
			return carried.serve_call(function(told) return own_small_textures(own_given, told) end, carried.content, own_way, hear)
		end }
		local own_texture = value.texture
		calls["texture"] = { side_effects = "reads", is_immutable = true, call = function(given, own_way, hear)
			local own_given = M.ToTexture(side).read(given)
			return carried.serve_call(function(told) return own_texture(own_given, told) end, carried.content, own_way, hear)
		end }
		local entry = side.register_object(way, "pdog.model_views.ModelViews", carried.join_fields({  }), calls)
		ModelViews_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(model_views.ModelViews)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and ModelViews_of.get(entry) or values.reject("ModelViews")
		end
		local own = {
			limits = function(told) return carried.call_remote_method(side, at, "limits", "reads", nil, M.Limits(side), told) end,
			render_thumbnail = function(given, told) return carried.call_remote_method(side, at, "render_thumbnail", "reads", M.ToPreview(side).write(given, ""), carried.content, told) end,
			describe = function(given, told) return carried.call_remote_method(side, at, "describe", "reads", file_codec.File(side).write(given, ""), M.Described(side), told) end,
			geometry = function(given, told) return carried.call_remote_method(side, at, "geometry", "reads", M.Piece(side).write(given, ""), carried.content, told) end,
			small_textures = function(given, told) return carried.call_remote_method(side, at, "small_textures", "reads", file_codec.File(side).write(given, ""), carried.content, told) end,
			texture = function(given, told) return carried.call_remote_method(side, at, "texture", "reads", M.ToTexture(side).write(given, ""), carried.content, told) end,
		} --: is(own, model_views.ModelViews)
		ModelViews_at.set(own, at)
		return own
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

return M
