-- From lua/picture/tiles.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local described = require("web.described")
local file_types = require("files.file_types")

local own = {
	["picture.tiles.TiledImageInfo"] = { discriminator = "record",
		fields = {
			{ name = "width", data_type = { discriminator = "number" } },
			{ name = "height", data_type = { discriminator = "number" } },
			{ name = "count", data_type = { discriminator = "number" } },
			{ name = "has_alpha", data_type = { discriminator = "yes or no" } },
			{ name = "is_small", data_type = { discriminator = "yes or no" } },
			{ name = "media_type", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "finest", data_type = { discriminator = "number" } },
			{ name = "problem", data_type = { discriminator = "optional", value_type = { discriminator = "text", sensitivity = "nothing private" } } },
			{ name = "shows_preview", data_type = { discriminator = "yes or no" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["picture.tiles.Tile"] = { discriminator = "record",
		fields = {
			{ name = "mipmap_level", data_type = { discriminator = "number" } },
			{ name = "column", data_type = { discriminator = "number" } },
			{ name = "row", data_type = { discriminator = "number" } },
			{ name = "number", data_type = { discriminator = "number" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["picture.tiles.TileRequest"] = { discriminator = "record",
		fields = {
			{ name = "file", data_type = { discriminator = "type", name = "files.file.File" } },
			{ name = "tile", data_type = { discriminator = "type", name = "picture.tiles.Tile" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["picture.tiles.Tiles"] = { discriminator = "record",
		fields = {},
		functions = {
			{ name = "read_info", side_effects = "reads", destroys = false, response_type = "called", parameter_type = { discriminator = "type", name = "files.file.File" }, result_type = { discriminator = "type", name = "picture.tiles.TiledImageInfo" }, is_optional = false },
			{ name = "read_small", side_effects = "reads", destroys = false, response_type = "called", parameter_type = { discriminator = "type", name = "files.file.File" }, result_type = { discriminator = "text", sensitivity = "content" }, is_optional = false },
			{ name = "read_tile", side_effects = "reads", destroys = false, response_type = "called", parameter_type = { discriminator = "type", name = "picture.tiles.TileRequest" }, result_type = { discriminator = "text", sensitivity = "content" }, is_optional = false },
		},
		key = nil, counts_as = {  } },
} --: is(own, described.Types)

return described.merge(own, { file_types })
