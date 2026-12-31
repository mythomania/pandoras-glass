-- From lua/image/tiles.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local codec = require("web.codec")
local tiles = require("image.tiles")
local json = require("web.json")
local json_validation = require("web.json_validation")
local weak_maps = require("web.weak_map")
local file_codec = require("files.file_codec")

-- Changes when the types change, so that cached responses of other types aren't decoded.
local TYPES_HASH = "e6f168fa"
local M = {}
-- On the computer, the object of each registered object. In the page, the address of each object.
local Tiles_by_registered_object = weak_maps.create() --: is(Tiles_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, tiles.Tiles))
local Tiles_addresses = weak_maps.create() --: is(Tiles_addresses, weak_maps.WeakTable(tiles.Tiles, String))

function M.TiledImageInfo(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(tiles.TiledImageInfo))
	local function write(value, path)
		--: is(value, tiles.TiledImageInfo)
		--: is(path, String)
		--: returns(String)
		return "{" .. codec.join_fields({ codec.serialize_field("width", codec.number.write(value.width, path .. "/width")), codec.serialize_field("height", codec.number.write(value.height, path .. "/height")), codec.serialize_field("count", codec.number.write(value.count, path .. "/count")), codec.serialize_field("has_alpha", codec.boolean.write(value.has_alpha, path .. "/has_alpha")), codec.serialize_field("is_small", codec.boolean.write(value.is_small, path .. "/is_small")), codec.serialize_field("media_type", codec.text.write(value.media_type, path .. "/media_type")), codec.serialize_field("finest", codec.number.write(value.finest, path .. "/finest")), codec.serialize_field("problem", codec.optional(codec.text).write(value.problem, path .. "/problem")), codec.serialize_field("shows_preview", codec.boolean.write(value.shows_preview, path .. "/shows_preview")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(tiles.TiledImageInfo)
		local fields = json_validation.expect_fields(value)
		return { width = codec.number.read(fields.width), height = codec.number.read(fields.height), count = codec.number.read(fields.count), has_alpha = codec.boolean.read(fields.has_alpha), is_small = codec.boolean.read(fields.is_small), media_type = codec.text.read(fields.media_type), finest = codec.number.read(fields.finest), problem = codec.optional(codec.text).read(fields.problem), shows_preview = codec.boolean.read(fields.shows_preview) }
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
		--: returns(String)
		return "{" .. codec.join_fields({ codec.serialize_field("mipmap_level", codec.number.write(value.mipmap_level, path .. "/mipmap_level")), codec.serialize_field("column", codec.number.write(value.column, path .. "/column")), codec.serialize_field("row", codec.number.write(value.row, path .. "/row")), codec.serialize_field("number", codec.number.write(value.number, path .. "/number")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(tiles.Tile)
		local fields = json_validation.expect_fields(value)
		return { mipmap_level = codec.number.read(fields.mipmap_level), column = codec.number.read(fields.column), row = codec.number.read(fields.row), number = codec.number.read(fields.number) }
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
		--: returns(String)
		return "{" .. codec.join_fields({ codec.serialize_field("file", file_codec.File(endpoint).write(value.file, path .. "/file")), codec.serialize_field("tile", M.Tile(endpoint).write(value.tile, path .. "/tile")) }) .. "}"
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

function M.Tiles(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(tiles.Tiles))
	local function write(value, path)
		--: is(value, tiles.Tiles)
		--: is(path, String)
		--: returns(String)
		local address = Tiles_addresses.get(value)
		if address then return codec.serialize_reference(address, {  }) end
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
		local registered_object = endpoint.register_object(path, "image.tiles.Tiles", codec.join_fields({  }), remote_methods)
		Tiles_by_registered_object.set(registered_object, value)
		return registered_object.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(tiles.Tiles)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and Tiles_by_registered_object.get(registered_object) or json_validation.reject("Tiles")
		end
		local remote_object = {
			read_info = function(argument, callback) return codec.call_remote_method(endpoint, address, "read_info", "reads", file_codec.File(endpoint).write(argument, ""), M.TiledImageInfo(endpoint), callback) end,
			read_small = function(argument, callback) return codec.call_remote_method(endpoint, address, "read_small", "reads", file_codec.File(endpoint).write(argument, ""), codec.content, callback) end,
			read_tile = function(argument, callback) return codec.call_remote_method(endpoint, address, "read_tile", "reads", M.TileRequest(endpoint).write(argument, ""), codec.content, callback) end,
		} --: is(remote_object, tiles.Tiles)
		Tiles_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

return M
