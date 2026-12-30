-- From lua/picture/tiles.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local carried = require("web.carried")
local tiles = require("picture.tiles")
local json = require("web.json")
local values = require("web.values")
local weak = require("web.weak")
local file_carried = require("files.file_carried")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "6ebd0932"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local Tiles_of = weak.create() --: is(Tiles_of, weak.WeakTable(carried.Entry, tiles.Tiles))
local Tiles_at = weak.create() --: is(Tiles_at, weak.WeakTable(tiles.Tiles, String))

function M.TiledImageInfo(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(tiles.TiledImageInfo))
	local function write(value, way)
		--: is(value, tiles.TiledImageInfo)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("width", carried.number.write(value.width, way .. "/width")), carried.field("height", carried.number.write(value.height, way .. "/height")), carried.field("count", carried.number.write(value.count, way .. "/count")), carried.field("has_alpha", carried.boolean.write(value.has_alpha, way .. "/has_alpha")), carried.field("is_small", carried.boolean.write(value.is_small, way .. "/is_small")), carried.field("media_type", carried.text.write(value.media_type, way .. "/media_type")), carried.field("finest", carried.number.write(value.finest, way .. "/finest")), carried.field("problem", carried.optional(carried.text).write(value.problem, way .. "/problem")), carried.field("shows_preview", carried.boolean.write(value.shows_preview, way .. "/shows_preview")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(tiles.TiledImageInfo)
		local f = values.fields(value)
		return { width = carried.number.read(f.width), height = carried.number.read(f.height), count = carried.number.read(f.count), has_alpha = carried.boolean.read(f.has_alpha), is_small = carried.boolean.read(f.is_small), media_type = carried.text.read(f.media_type), finest = carried.number.read(f.finest), problem = carried.optional(carried.text).read(f.problem), shows_preview = carried.boolean.read(f.shows_preview) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Tile(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(tiles.Tile))
	local function write(value, way)
		--: is(value, tiles.Tile)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("mipmap_level", carried.number.write(value.mipmap_level, way .. "/mipmap_level")), carried.field("column", carried.number.write(value.column, way .. "/column")), carried.field("row", carried.number.write(value.row, way .. "/row")), carried.field("number", carried.number.write(value.number, way .. "/number")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(tiles.Tile)
		local f = values.fields(value)
		return { mipmap_level = carried.number.read(f.mipmap_level), column = carried.number.read(f.column), row = carried.number.read(f.row), number = carried.number.read(f.number) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.TileRequest(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(tiles.TileRequest))
	local function write(value, way)
		--: is(value, tiles.TileRequest)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("file", file_carried.File(side).write(value.file, way .. "/file")), carried.field("tile", M.Tile(side).write(value.tile, way .. "/tile")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(tiles.TileRequest)
		local f = values.fields(value)
		return { file = file_carried.File(side).read(f.file), tile = M.Tile(side).read(f.tile) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Tiles(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(tiles.Tiles))
	local function write(value, way)
		--: is(value, tiles.Tiles)
		--: is(way, String)
		--: returns(String)
		local at = Tiles_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_read_info = value.read_info
		calls["read_info"] = { side_effects = "reads", is_immutable = true, call = function(given, own_way, hear)
			local own_given = file_carried.File(side).read(given)
			return carried.give(function(told) return own_read_info(own_given, told) end, M.TiledImageInfo(side), own_way, hear)
		end }
		local own_read_small = value.read_small
		calls["read_small"] = { side_effects = "reads", is_immutable = true, call = function(given, own_way, hear)
			local own_given = file_carried.File(side).read(given)
			return carried.give(function(told) return own_read_small(own_given, told) end, carried.content, own_way, hear)
		end }
		local own_read_tile = value.read_tile
		calls["read_tile"] = { side_effects = "reads", is_immutable = true, call = function(given, own_way, hear)
			local own_given = M.TileRequest(side).read(given)
			return carried.give(function(told) return own_read_tile(own_given, told) end, carried.content, own_way, hear)
		end }
		local entry = side.register_object(way, "picture.tiles.Tiles", carried.join({  }), calls)
		Tiles_of.set(entry, value)
		return entry.text
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(tiles.Tiles)
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find_object(at)
			return entry and Tiles_of.get(entry) or values.wrong("Tiles")
		end
		local own = {
			read_info = function(given, told) return carried.ask(side, at, "read_info", "reads", file_carried.File(side).write(given, ""), M.TiledImageInfo(side), told) end,
			read_small = function(given, told) return carried.ask(side, at, "read_small", "reads", file_carried.File(side).write(given, ""), carried.content, told) end,
			read_tile = function(given, told) return carried.ask(side, at, "read_tile", "reads", M.TileRequest(side).write(given, ""), carried.content, told) end,
		} --: is(own, tiles.Tiles)
		Tiles_at.set(own, at)
		return own
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

return M
