-- From lua/picture/tiles.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local carried = require("web.carried")
local tiles = require("picture.tiles")
local json = require("web.json")
local values = require("web.values")
local weak = require("web.weak")
local file_carried = require("files.file_carried")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "0784f1c6"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local Tiles_of = weak.create() --: is(Tiles_of, weak.Weak(carried.Entry, tiles.Tiles))
local Tiles_at = weak.create() --: is(Tiles_at, weak.Weak(tiles.Tiles, String))

function M.Look(_)
	local function write(value, way)
		--: is(value, tiles.Look)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("width", carried.number.write(value.width, way .. "/width")), carried.field("height", carried.number.write(value.height, way .. "/height")), carried.field("count", carried.number.write(value.count, way .. "/count")), carried.field("has_alpha", carried.boolean.write(value.has_alpha, way .. "/has_alpha")), carried.field("is_small", carried.boolean.write(value.is_small, way .. "/is_small")), carried.field("media_type", carried.text.write(value.media_type, way .. "/media_type")), carried.field("finest", carried.number.write(value.finest, way .. "/finest")), carried.field("problem", carried.optional(carried.text).write(value.problem, way .. "/problem")), carried.field("shows_preview", carried.boolean.write(value.shows_preview, way .. "/shows_preview")) }) .. "}"
	end
	--: is_function(write, { tiles.Look, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { width = carried.number.read(f.width), height = carried.number.read(f.height), count = carried.number.read(f.count), has_alpha = carried.boolean.read(f.has_alpha), is_small = carried.boolean.read(f.is_small), media_type = carried.text.read(f.media_type), finest = carried.number.read(f.finest), problem = carried.optional(carried.text).read(f.problem), shows_preview = carried.boolean.read(f.shows_preview) }
	end
	--: is_function(read, { Optional(json.Json) }, { tiles.Look })
	local function key() return nil end
	--: is_function(key, { tiles.Look }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Look, { carried.Side }, { carried.Carried(tiles.Look) })

function M.Tile(_)
	local function write(value, way)
		--: is(value, tiles.Tile)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("step", carried.number.write(value.step, way .. "/step")), carried.field("column", carried.number.write(value.column, way .. "/column")), carried.field("row", carried.number.write(value.row, way .. "/row")), carried.field("number", carried.number.write(value.number, way .. "/number")) }) .. "}"
	end
	--: is_function(write, { tiles.Tile, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { step = carried.number.read(f.step), column = carried.number.read(f.column), row = carried.number.read(f.row), number = carried.number.read(f.number) }
	end
	--: is_function(read, { Optional(json.Json) }, { tiles.Tile })
	local function key() return nil end
	--: is_function(key, { tiles.Tile }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Tile, { carried.Side }, { carried.Carried(tiles.Tile) })

function M.Wanted(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, tiles.Wanted)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("file", file_carried.File(side).write(value.file, way .. "/file")), carried.field("tile", M.Tile(side).write(value.tile, way .. "/tile")) }) .. "}"
	end
	--: is_function(write, { tiles.Wanted, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { file = file_carried.File(side).read(f.file), tile = M.Tile(side).read(f.tile) }
	end
	--: is_function(read, { Optional(json.Json) }, { tiles.Wanted })
	local function key() return nil end
	--: is_function(key, { tiles.Wanted }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Wanted, { carried.Side }, { carried.Carried(tiles.Wanted) })

function M.Tiles(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, tiles.Tiles)
		--: is(way, String)
		local at = Tiles_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_look = value.look
		calls["look"] = { does = "reads", lasts = true, call = function(given, own_way, hear)
			local own_given = file_carried.File(side).read(given)
			return carried.give(function(told) return own_look(own_given, told) end, M.Look(side), own_way, hear)
		end }
		local own_read_small = value.read_small
		calls["read_small"] = { does = "reads", lasts = true, call = function(given, own_way, hear)
			local own_given = file_carried.File(side).read(given)
			return carried.give(function(told) return own_read_small(own_given, told) end, carried.content, own_way, hear)
		end }
		local own_read_tile = value.read_tile
		calls["read_tile"] = { does = "reads", lasts = true, call = function(given, own_way, hear)
			local own_given = M.Wanted(side).read(given)
			return carried.give(function(told) return own_read_tile(own_given, told) end, carried.content, own_way, hear)
		end }
		local entry = side.add(way, "picture.tiles.Tiles", carried.join({  }), calls)
		Tiles_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { tiles.Tiles, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and Tiles_of.get(entry) or values.wrong("Tiles")
		end
		local own = {
			look = function(given, told) return carried.ask(side, at, "look", "reads", file_carried.File(side).write(given, ""), M.Look(side), told) end,
			read_small = function(given, told) return carried.ask(side, at, "read_small", "reads", file_carried.File(side).write(given, ""), carried.content, told) end,
			read_tile = function(given, told) return carried.ask(side, at, "read_tile", "reads", M.Wanted(side).write(given, ""), carried.content, told) end,
		} --: is(own, tiles.Tiles)
		Tiles_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { tiles.Tiles })
	local function key() return nil end
	--: is_function(key, { tiles.Tiles }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Tiles, { carried.Side }, { carried.Carried(tiles.Tiles) })

return M
