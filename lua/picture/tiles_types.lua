-- From lua/picture/tiles.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local described = require("web.described")
local file_types = require("files.file_types")

local own = {
	["picture.tiles.TiledImageInfo"] = { is = "record",
		fields = {
			{ name = "width", data_type = { is = "number" } },
			{ name = "height", data_type = { is = "number" } },
			{ name = "count", data_type = { is = "number" } },
			{ name = "has_alpha", data_type = { is = "yes or no" } },
			{ name = "is_small", data_type = { is = "yes or no" } },
			{ name = "media_type", data_type = { is = "text", sensitivity = "nothing private" } },
			{ name = "finest", data_type = { is = "number" } },
			{ name = "problem", data_type = { is = "optional", value_type = { is = "text", sensitivity = "nothing private" } } },
			{ name = "shows_preview", data_type = { is = "yes or no" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["picture.tiles.Tile"] = { is = "record",
		fields = {
			{ name = "mipmap_level", data_type = { is = "number" } },
			{ name = "column", data_type = { is = "number" } },
			{ name = "row", data_type = { is = "number" } },
			{ name = "number", data_type = { is = "number" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["picture.tiles.TileRequest"] = { is = "record",
		fields = {
			{ name = "file", data_type = { is = "type", name = "files.file.File" } },
			{ name = "tile", data_type = { is = "type", name = "picture.tiles.Tile" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["picture.tiles.Tiles"] = { is = "record",
		fields = {},
		functions = {
			{ name = "read_info", side_effects = "reads", destroys = false, response_type = "called", parameter_type = { is = "type", name = "files.file.File" }, result_type = { is = "type", name = "picture.tiles.TiledImageInfo" }, is_optional = false },
			{ name = "read_small", side_effects = "reads", destroys = false, response_type = "called", parameter_type = { is = "type", name = "files.file.File" }, result_type = { is = "text", sensitivity = "content" }, is_optional = false },
			{ name = "read_tile", side_effects = "reads", destroys = false, response_type = "called", parameter_type = { is = "type", name = "picture.tiles.TileRequest" }, result_type = { is = "text", sensitivity = "content" }, is_optional = false },
		},
		key = nil, counts_as = {  } },
} --: is(own, described.Types)

return described.merge(own, { file_types })
