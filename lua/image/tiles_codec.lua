-- From lua/image/tiles.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local codec = require("web.codec")
local tiles = require("image.tiles")
local json = require("web.json")
local json_validation = require("web.json_validation")
local weak_maps = require("web.weak_map")
local file_codec = require("files.file_codec")

-- Changes when the types change, so that cached responses of other types aren't decoded.
local TYPES_HASH = "0da7d391"
local M = {}
-- On the computer, the object of each registered object. In the page, the address of each object.
local ImageTileReader_by_registered_object = weak_maps.create() --: is(ImageTileReader_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, tiles.ImageTileReader))
local ImageTileReader_addresses = weak_maps.create() --: is(ImageTileReader_addresses, weak_maps.WeakTable(tiles.ImageTileReader, String))

function M.TiledImageInfo(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(tiles.TiledImageInfo))
	local function write(value, path)
		--: is(value, tiles.TiledImageInfo)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "width", json_field_value = codec.number.write(value.width, path .. "/width") }, { json_field_name = "height", json_field_value = codec.number.write(value.height, path .. "/height") }, { json_field_name = "frame_count", json_field_value = codec.number.write(value.frame_count, path .. "/frame_count") }, { json_field_name = "has_alpha", json_field_value = codec.boolean.write(value.has_alpha, path .. "/has_alpha") }, { json_field_name = "should_display_file", json_field_value = codec.boolean.write(value.should_display_file, path .. "/should_display_file") }, { json_field_name = "media_type", json_field_value = codec.text.write(value.media_type, path .. "/media_type") }, { json_field_name = "finest_mipmap_level", json_field_value = codec.number.write(value.finest_mipmap_level, path .. "/finest_mipmap_level") }, { json_field_name = "display_warning", json_field_value = codec.optional(codec.text).write(value.display_warning, path .. "/display_warning") }, { json_field_name = "shows_preview", json_field_value = codec.boolean.write(value.shows_preview, path .. "/shows_preview") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(tiles.TiledImageInfo)
		local fields = json_validation.expect_fields(value)
		return { width = codec.number.read(fields.width), height = codec.number.read(fields.height), frame_count = codec.number.read(fields.frame_count), has_alpha = codec.boolean.read(fields.has_alpha), should_display_file = codec.boolean.read(fields.should_display_file), media_type = codec.text.read(fields.media_type), finest_mipmap_level = codec.number.read(fields.finest_mipmap_level), display_warning = codec.optional(codec.text).read(fields.display_warning), shows_preview = codec.boolean.read(fields.shows_preview) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Tile(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(tiles.Tile))
	local function write(value, path)
		--: is(value, tiles.Tile)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "mipmap_level", json_field_value = codec.number.write(value.mipmap_level, path .. "/mipmap_level") }, { json_field_name = "column", json_field_value = codec.number.write(value.column, path .. "/column") }, { json_field_name = "row", json_field_value = codec.number.write(value.row, path .. "/row") }, { json_field_name = "frame_number", json_field_value = codec.number.write(value.frame_number, path .. "/frame_number") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(tiles.Tile)
		local fields = json_validation.expect_fields(value)
		return { mipmap_level = codec.number.read(fields.mipmap_level), column = codec.number.read(fields.column), row = codec.number.read(fields.row), frame_number = codec.number.read(fields.frame_number) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.TileRequest(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(tiles.TileRequest))
	local function write(value, path)
		--: is(value, tiles.TileRequest)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "file", json_field_value = file_codec.File(endpoint).write(value.file, path .. "/file") }, { json_field_name = "tile", json_field_value = M.Tile(endpoint).write(value.tile, path .. "/tile") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(tiles.TileRequest)
		local fields = json_validation.expect_fields(value)
		return { file = file_codec.File(endpoint).read(fields.file), tile = M.Tile(endpoint).read(fields.tile) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.ImageTileReader(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(tiles.ImageTileReader))
	local function write(value, path)
		--: is(value, tiles.ImageTileReader)
		--: is(path, String)
		--: returns(json.Json)
		local address = ImageTileReader_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local read_info_function = value.read_info
		remote_methods["read_info"] = { side_effects = "reads", is_immutable = true, call = function(json_value, result_path, callback)
			local argument = file_codec.File(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return read_info_function(argument, on_result) end, M.TiledImageInfo(endpoint), result_path, callback)
		end }
		local read_small_function = value.read_small
		remote_methods["read_small"] = { side_effects = "reads", is_immutable = true, call = function(json_value, result_path, callback)
			local argument = file_codec.File(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return read_small_function(argument, on_result) end, codec.content, result_path, callback)
		end }
		local read_tile_function = value.read_tile
		remote_methods["read_tile"] = { side_effects = "reads", is_immutable = true, call = function(json_value, result_path, callback)
			local argument = M.TileRequest(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return read_tile_function(argument, on_result) end, codec.content, result_path, callback)
		end }
		local registered_object = endpoint.register_object(path, "image.tiles.ImageTileReader", codec.create_json_object_without_null_fields({  }), remote_methods)
		ImageTileReader_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(tiles.ImageTileReader)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and ImageTileReader_by_registered_object.get(registered_object) or json_validation.reject("ImageTileReader")
		end
		local remote_object = {
			read_info = function(argument, callback) return codec.call_remote_method(endpoint, address, "read_info", "reads", file_codec.File(endpoint).write(argument, ""), M.TiledImageInfo(endpoint), callback) end,
			read_small = function(argument, callback) return codec.call_remote_method(endpoint, address, "read_small", "reads", file_codec.File(endpoint).write(argument, ""), codec.content, callback) end,
			read_tile = function(argument, callback) return codec.call_remote_method(endpoint, address, "read_tile", "reads", M.TileRequest(endpoint).write(argument, ""), codec.content, callback) end,
		} --: is(remote_object, tiles.ImageTileReader)
		ImageTileReader_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

return M
