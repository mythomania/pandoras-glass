-- From lua/pdog/model_views.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local codec = require("web.codec")
local model_views = require("pdog.model_views")
local json = require("web.json")
local json_validation = require("web.json_validation")
local weak_maps = require("web.weak_map")
local file_codec = require("files.file_codec")

-- Changes when the types change, so that cached responses of other types aren't decoded.
local TYPES_HASH = "5d4e668f"
local M = {}
-- On the computer, the object of each registered object. In the page, the address of each object.
local ModelViews_by_registered_object = weak_maps.create() --: is(ModelViews_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, model_views.ModelViews))
local ModelViews_addresses = weak_maps.create() --: is(ModelViews_addresses, weak_maps.WeakTable(model_views.ModelViews, String))

function M.Camera(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(model_views.Camera))
	local function write(value, path)
		--: is(value, model_views.Camera)
		--: is(path, String)
		--: returns(String)
		return "{" .. codec.join_fields({ codec.serialize_field("name", codec.text.write(value.name, path .. "/name")), codec.serialize_field("field", codec.number.write(value.field, path .. "/field")), codec.serialize_field("pose", codec.list(codec.number, endpoint).write(value.pose, path .. "/pose")), codec.serialize_field("orthographic_half_height", codec.number.write(value.orthographic_half_height, path .. "/orthographic_half_height")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(model_views.Camera)
		local fields = json_validation.expect_fields(value)
		return { name = codec.text.read(fields.name), field = codec.number.read(fields.field), pose = codec.list(codec.number, endpoint).read(fields.pose), orthographic_half_height = codec.number.read(fields.orthographic_half_height) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Lack(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(model_views.Lack))
	local function write(value, path)
		--: is(value, model_views.Lack)
		--: is(path, String)
		--: returns(String)
		return "{" .. codec.join_fields({ codec.serialize_field("text", codec.text.write(value.text, path .. "/text")), codec.serialize_field("is_minor", codec.boolean.write(value.is_minor, path .. "/is_minor")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(model_views.Lack)
		local fields = json_validation.expect_fields(value)
		return { text = codec.text.read(fields.text), is_minor = codec.boolean.read(fields.is_minor) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.ToPreview(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(model_views.ToPreview))
	local function write(value, path)
		--: is(value, model_views.ToPreview)
		--: is(path, String)
		--: returns(String)
		return "{" .. codec.join_fields({ codec.serialize_field("file", file_codec.File(endpoint).write(value.file, path .. "/file")), codec.serialize_field("max_size_px", codec.number.write(value.max_size_px, path .. "/max_size_px")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(model_views.ToPreview)
		local fields = json_validation.expect_fields(value)
		return { file = file_codec.File(endpoint).read(fields.file), max_size_px = codec.number.read(fields.max_size_px) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Limits(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(model_views.Limits))
	local function write(value, path)
		--: is(value, model_views.Limits)
		--: is(path, String)
		--: returns(String)
		return "{" .. codec.join_fields({ codec.serialize_field("geometry_bytes", codec.number.write(value.geometry_bytes, path .. "/geometry_bytes")), codec.serialize_field("texture_bytes", codec.number.write(value.texture_bytes, path .. "/texture_bytes")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(model_views.Limits)
		local fields = json_validation.expect_fields(value)
		return { geometry_bytes = codec.number.read(fields.geometry_bytes), texture_bytes = codec.number.read(fields.texture_bytes) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.BufferAccessor(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(model_views.BufferAccessor))
	local function write(value, path)
		--: is(value, model_views.BufferAccessor)
		--: is(path, String)
		--: returns(String)
		return "{" .. codec.join_fields({ codec.serialize_field("byte_offset", codec.number.write(value.byte_offset, path .. "/byte_offset")), codec.serialize_field("stride", codec.number.write(value.stride, path .. "/stride")), codec.serialize_field("component_type", codec.text.write(value.component_type, path .. "/component_type")), codec.serialize_field("component_count", codec.number.write(value.component_count, path .. "/component_count")), codec.serialize_field("is_normalized", codec.boolean.write(value.is_normalized, path .. "/is_normalized")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(model_views.BufferAccessor)
		local fields = json_validation.expect_fields(value)
		return { byte_offset = codec.number.read(fields.byte_offset), stride = codec.number.read(fields.stride), component_type = codec.text.read(fields.component_type), component_count = codec.number.read(fields.component_count), is_normalized = codec.boolean.read(fields.is_normalized) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.MeshPrimitive(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(model_views.MeshPrimitive))
	local function write(value, path)
		--: is(value, model_views.MeshPrimitive)
		--: is(path, String)
		--: returns(String)
		return "{" .. codec.join_fields({ codec.serialize_field("mode", codec.text.write(value.mode, path .. "/mode")), codec.serialize_field("count", codec.number.write(value.count, path .. "/count")), codec.serialize_field("indices", codec.optional(M.BufferAccessor(endpoint)).write(value.indices, path .. "/indices")), codec.serialize_field("position", M.BufferAccessor(endpoint).write(value.position, path .. "/position")), codec.serialize_field("normal", codec.optional(M.BufferAccessor(endpoint)).write(value.normal, path .. "/normal")), codec.serialize_field("color", codec.optional(M.BufferAccessor(endpoint)).write(value.color, path .. "/color")), codec.serialize_field("uv", codec.optional(M.BufferAccessor(endpoint)).write(value.uv, path .. "/uv")), codec.serialize_field("vertex_end", codec.number.write(value.vertex_end, path .. "/vertex_end")), codec.serialize_field("index_end", codec.number.write(value.index_end, path .. "/index_end")), codec.serialize_field("base_color", codec.list(codec.number, endpoint).write(value.base_color, path .. "/base_color")), codec.serialize_field("alpha_mode", codec.text.write(value.alpha_mode, path .. "/alpha_mode")), codec.serialize_field("alpha_cutoff", codec.number.write(value.alpha_cutoff, path .. "/alpha_cutoff")), codec.serialize_field("is_double_sided", codec.boolean.write(value.is_double_sided, path .. "/is_double_sided")), codec.serialize_field("is_unlit", codec.boolean.write(value.is_unlit, path .. "/is_unlit")), codec.serialize_field("image", codec.optional(codec.number).write(value.image, path .. "/image")), codec.serialize_field("wrap_u", codec.text.write(value.wrap_u, path .. "/wrap_u")), codec.serialize_field("wrap_v", codec.text.write(value.wrap_v, path .. "/wrap_v")), codec.serialize_field("uv_transform", codec.list(codec.number, endpoint).write(value.uv_transform, path .. "/uv_transform")), codec.serialize_field("magnify", codec.optional(codec.text).write(value.magnify, path .. "/magnify")), codec.serialize_field("minify", codec.optional(codec.text).write(value.minify, path .. "/minify")), codec.serialize_field("between_levels", codec.optional(codec.text).write(value.between_levels, path .. "/between_levels")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(model_views.MeshPrimitive)
		local fields = json_validation.expect_fields(value)
		return { mode = codec.text.read(fields.mode), count = codec.number.read(fields.count), indices = codec.optional(M.BufferAccessor(endpoint)).read(fields.indices), position = M.BufferAccessor(endpoint).read(fields.position), normal = codec.optional(M.BufferAccessor(endpoint)).read(fields.normal), color = codec.optional(M.BufferAccessor(endpoint)).read(fields.color), uv = codec.optional(M.BufferAccessor(endpoint)).read(fields.uv), vertex_end = codec.number.read(fields.vertex_end), index_end = codec.number.read(fields.index_end), base_color = codec.list(codec.number, endpoint).read(fields.base_color), alpha_mode = codec.text.read(fields.alpha_mode), alpha_cutoff = codec.number.read(fields.alpha_cutoff), is_double_sided = codec.boolean.read(fields.is_double_sided), is_unlit = codec.boolean.read(fields.is_unlit), image = codec.optional(codec.number).read(fields.image), wrap_u = codec.text.read(fields.wrap_u), wrap_v = codec.text.read(fields.wrap_v), uv_transform = codec.list(codec.number, endpoint).read(fields.uv_transform), magnify = codec.optional(codec.text).read(fields.magnify), minify = codec.optional(codec.text).read(fields.minify), between_levels = codec.optional(codec.text).read(fields.between_levels) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Draw(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(model_views.Draw))
	local function write(value, path)
		--: is(value, model_views.Draw)
		--: is(path, String)
		--: returns(String)
		return "{" .. codec.join_fields({ codec.serialize_field("primitive_index", codec.number.write(value.primitive_index, path .. "/primitive_index")), codec.serialize_field("matrix", codec.list(codec.number, endpoint).write(value.matrix, path .. "/matrix")), codec.serialize_field("is_mirrored", codec.boolean.write(value.is_mirrored, path .. "/is_mirrored")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(model_views.Draw)
		local fields = json_validation.expect_fields(value)
		return { primitive_index = codec.number.read(fields.primitive_index), matrix = codec.list(codec.number, endpoint).read(fields.matrix), is_mirrored = codec.boolean.read(fields.is_mirrored) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Described(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(model_views.Described))
	local function write(value, path)
		--: is(value, model_views.Described)
		--: is(path, String)
		--: returns(String)
		return "{" .. codec.join_fields({ codec.serialize_field("bounds_min", codec.list(codec.number, endpoint).write(value.bounds_min, path .. "/bounds_min")), codec.serialize_field("bounds_max", codec.list(codec.number, endpoint).write(value.bounds_max, path .. "/bounds_max")), codec.serialize_field("scale", codec.number.write(value.scale, path .. "/scale")), codec.serialize_field("center", codec.list(codec.number, endpoint).write(value.center, path .. "/center")), codec.serialize_field("vertex_bytes", codec.number.write(value.vertex_bytes, path .. "/vertex_bytes")), codec.serialize_field("index_bytes", codec.number.write(value.index_bytes, path .. "/index_bytes")), codec.serialize_field("mesh_primitives", codec.list(M.MeshPrimitive(endpoint), endpoint).write(value.mesh_primitives, path .. "/mesh_primitives")), codec.serialize_field("draw_calls", codec.list(M.Draw(endpoint), endpoint).write(value.draw_calls, path .. "/draw_calls")), codec.serialize_field("images", codec.list(codec.number, endpoint).write(value.images, path .. "/images")), codec.serialize_field("warnings", codec.list(M.Lack(endpoint), endpoint).write(value.warnings, path .. "/warnings")), codec.serialize_field("cameras", codec.list(M.Camera(endpoint), endpoint).write(value.cameras, path .. "/cameras")), codec.serialize_field("front", codec.number.write(value.front, path .. "/front")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(model_views.Described)
		local fields = json_validation.expect_fields(value)
		return { bounds_min = codec.list(codec.number, endpoint).read(fields.bounds_min), bounds_max = codec.list(codec.number, endpoint).read(fields.bounds_max), scale = codec.number.read(fields.scale), center = codec.list(codec.number, endpoint).read(fields.center), vertex_bytes = codec.number.read(fields.vertex_bytes), index_bytes = codec.number.read(fields.index_bytes), mesh_primitives = codec.list(M.MeshPrimitive(endpoint), endpoint).read(fields.mesh_primitives), draw_calls = codec.list(M.Draw(endpoint), endpoint).read(fields.draw_calls), images = codec.list(codec.number, endpoint).read(fields.images), warnings = codec.list(M.Lack(endpoint), endpoint).read(fields.warnings), cameras = codec.list(M.Camera(endpoint), endpoint).read(fields.cameras), front = codec.number.read(fields.front) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Piece(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(model_views.Piece))
	local function write(value, path)
		--: is(value, model_views.Piece)
		--: is(path, String)
		--: returns(String)
		return "{" .. codec.join_fields({ codec.serialize_field("file", file_codec.File(endpoint).write(value.file, path .. "/file")), codec.serialize_field("is_indices", codec.boolean.write(value.is_indices, path .. "/is_indices")), codec.serialize_field("start_byte", codec.number.write(value.start_byte, path .. "/start_byte")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(model_views.Piece)
		local fields = json_validation.expect_fields(value)
		return { file = file_codec.File(endpoint).read(fields.file), is_indices = codec.boolean.read(fields.is_indices), start_byte = codec.number.read(fields.start_byte) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.ToTexture(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(model_views.ToTexture))
	local function write(value, path)
		--: is(value, model_views.ToTexture)
		--: is(path, String)
		--: returns(String)
		return "{" .. codec.join_fields({ codec.serialize_field("file", file_codec.File(endpoint).write(value.file, path .. "/file")), codec.serialize_field("image", codec.number.write(value.image, path .. "/image")), codec.serialize_field("size", codec.number.write(value.size, path .. "/size")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(model_views.ToTexture)
		local fields = json_validation.expect_fields(value)
		return { file = file_codec.File(endpoint).read(fields.file), image = codec.number.read(fields.image), size = codec.number.read(fields.size) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.ModelViews(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(model_views.ModelViews))
	local function write(value, path)
		--: is(value, model_views.ModelViews)
		--: is(path, String)
		--: returns(String)
		local address = ModelViews_addresses.get(value)
		if address then return codec.serialize_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local limits_function = value.limits
		remote_methods["limits"] = { side_effects = "reads", call = function(_, result_path, callback)
			return codec.serve_call(limits_function, M.Limits(endpoint), result_path, callback)
		end }
		local render_thumbnail_function = value.render_thumbnail
		remote_methods["render_thumbnail"] = { side_effects = "reads", is_immutable = true, call = function(json_value, result_path, callback)
			local argument = M.ToPreview(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return render_thumbnail_function(argument, on_result) end, codec.content, result_path, callback)
		end }
		local describe_function = value.describe
		remote_methods["describe"] = { side_effects = "reads", is_immutable = true, call = function(json_value, result_path, callback)
			local argument = file_codec.File(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return describe_function(argument, on_result) end, M.Described(endpoint), result_path, callback)
		end }
		local geometry_function = value.geometry
		remote_methods["geometry"] = { side_effects = "reads", is_immutable = true, call = function(json_value, result_path, callback)
			local argument = M.Piece(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return geometry_function(argument, on_result) end, codec.content, result_path, callback)
		end }
		local small_textures_function = value.small_textures
		remote_methods["small_textures"] = { side_effects = "reads", is_immutable = true, call = function(json_value, result_path, callback)
			local argument = file_codec.File(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return small_textures_function(argument, on_result) end, codec.content, result_path, callback)
		end }
		local texture_function = value.texture
		remote_methods["texture"] = { side_effects = "reads", is_immutable = true, call = function(json_value, result_path, callback)
			local argument = M.ToTexture(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return texture_function(argument, on_result) end, codec.content, result_path, callback)
		end }
		local registered_object = endpoint.register_object(path, "pdog.model_views.ModelViews", codec.join_fields({  }), remote_methods)
		ModelViews_by_registered_object.set(registered_object, value)
		return registered_object.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(model_views.ModelViews)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and ModelViews_by_registered_object.get(registered_object) or json_validation.reject("ModelViews")
		end
		local remote_object = {
			limits = function(callback) return codec.call_remote_method(endpoint, address, "limits", "reads", nil, M.Limits(endpoint), callback) end,
			render_thumbnail = function(argument, callback) return codec.call_remote_method(endpoint, address, "render_thumbnail", "reads", M.ToPreview(endpoint).write(argument, ""), codec.content, callback) end,
			describe = function(argument, callback) return codec.call_remote_method(endpoint, address, "describe", "reads", file_codec.File(endpoint).write(argument, ""), M.Described(endpoint), callback) end,
			geometry = function(argument, callback) return codec.call_remote_method(endpoint, address, "geometry", "reads", M.Piece(endpoint).write(argument, ""), codec.content, callback) end,
			small_textures = function(argument, callback) return codec.call_remote_method(endpoint, address, "small_textures", "reads", file_codec.File(endpoint).write(argument, ""), codec.content, callback) end,
			texture = function(argument, callback) return codec.call_remote_method(endpoint, address, "texture", "reads", M.ToTexture(endpoint).write(argument, ""), codec.content, callback) end,
		} --: is(remote_object, model_views.ModelViews)
		ModelViews_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

return M
