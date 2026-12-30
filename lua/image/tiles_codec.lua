-- From lua/image/tiles.lua. Made by lua/web/carried_from_annotations/write_codecs.lua: don't change it here.
local carried = require("web.codec")
local tiles = require("image.tiles")
local json = require("web.json")
local values = require("web.argument_validation")
local weak = require("web.weak_map")
local file_codec = require("files.file_codec")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "d7230cbd"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local Tiles_of = weak.create() --: is(Tiles_of, weak.WeakTable(carried.RegisteredObject, tiles.Tiles))
local Tiles_at = weak.create() --: is(Tiles_at, weak.WeakTable(tiles.Tiles, String))

function M.TiledImageInfo(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(tiles.TiledImageInfo))
	local function write(value, way)
		--: is(value, tiles.TiledImageInfo)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("width", carried.number.write(value.width, way .. "/width")), carried.serialize_field("height", carried.number.write(value.height, way .. "/height")), carried.serialize_field("count", carried.number.write(value.count, way .. "/count")), carried.serialize_field("has_alpha", carried.boolean.write(value.has_alpha, way .. "/has_alpha")), carried.serialize_field("is_small", carried.boolean.write(value.is_small, way .. "/is_small")), carried.serialize_field("media_type", carried.text.write(value.media_type, way .. "/media_type")), carried.serialize_field("finest", carried.number.write(value.finest, way .. "/finest")), carried.serialize_field("problem", carried.optional(carried.text).write(value.problem, way .. "/problem")), carried.serialize_field("shows_preview", carried.boolean.write(value.shows_preview, way .. "/shows_preview")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(tiles.TiledImageInfo)
		local f = values.expect_fields(value)
		return { width = carried.number.read(f.width), height = carried.number.read(f.height), count = carried.number.read(f.count), has_alpha = carried.boolean.read(f.has_alpha), is_small = carried.boolean.read(f.is_small), media_type = carried.text.read(f.media_type), finest = carried.number.read(f.finest), problem = carried.optional(carried.text).read(f.problem), shows_preview = carried.boolean.read(f.shows_preview) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Tile(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(tiles.Tile))
	local function write(value, way)
		--: is(value, tiles.Tile)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("mipmap_level", carried.number.write(value.mipmap_level, way .. "/mipmap_level")), carried.serialize_field("column", carried.number.write(value.column, way .. "/column")), carried.serialize_field("row", carried.number.write(value.row, way .. "/row")), carried.serialize_field("number", carried.number.write(value.number, way .. "/number")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(tiles.Tile)
		local f = values.expect_fields(value)
		return { mipmap_level = carried.number.read(f.mipmap_level), column = carried.number.read(f.column), row = carried.number.read(f.row), number = carried.number.read(f.number) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.TileRequest(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(tiles.TileRequest))
	local function write(value, way)
		--: is(value, tiles.TileRequest)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("file", file_codec.File(side).write(value.file, way .. "/file")), carried.serialize_field("tile", M.Tile(side).write(value.tile, way .. "/tile")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(tiles.TileRequest)
		local f = values.expect_fields(value)
		return { file = file_codec.File(side).read(f.file), tile = M.Tile(side).read(f.tile) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Tiles(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(tiles.Tiles))
	local function write(value, way)
		--: is(value, tiles.Tiles)
		--: is(way, String)
		--: returns(String)
		local at = Tiles_at.get(value)
		if at then return carried.serialize_reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_read_info = value.read_info
		calls["read_info"] = { side_effects = "reads", is_immutable = true, call = function(given, own_way, hear)
			local own_given = file_codec.File(side).read(given)
			return carried.serve_call(function(told) return own_read_info(own_given, told) end, M.TiledImageInfo(side), own_way, hear)
		end }
		local own_read_small = value.read_small
		calls["read_small"] = { side_effects = "reads", is_immutable = true, call = function(given, own_way, hear)
			local own_given = file_codec.File(side).read(given)
			return carried.serve_call(function(told) return own_read_small(own_given, told) end, carried.content, own_way, hear)
		end }
		local own_read_tile = value.read_tile
		calls["read_tile"] = { side_effects = "reads", is_immutable = true, call = function(given, own_way, hear)
			local own_given = M.TileRequest(side).read(given)
			return carried.serve_call(function(told) return own_read_tile(own_given, told) end, carried.content, own_way, hear)
		end }
		local entry = side.register_object(way, "image.tiles.Tiles", carried.join_fields({  }), calls)
		Tiles_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(tiles.Tiles)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and Tiles_of.get(entry) or values.reject("Tiles")
		end
		local own = {
			read_info = function(given, told) return carried.call_remote_method(side, at, "read_info", "reads", file_codec.File(side).write(given, ""), M.TiledImageInfo(side), told) end,
			read_small = function(given, told) return carried.call_remote_method(side, at, "read_small", "reads", file_codec.File(side).write(given, ""), carried.content, told) end,
			read_tile = function(given, told) return carried.call_remote_method(side, at, "read_tile", "reads", M.TileRequest(side).write(given, ""), carried.content, told) end,
		} --: is(own, tiles.Tiles)
		Tiles_at.set(own, at)
		return own
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

return M
