-- From lua/picture/tiles.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local described = require("web.described")
local file_types = require("files.file_types")

local own = {
	["picture.tiles.Look"] = { is = "record",
		fields = {
			{ name = "width", kind = { is = "number" } },
			{ name = "height", kind = { is = "number" } },
			{ name = "count", kind = { is = "number" } },
			{ name = "has_alpha", kind = { is = "yes or no" } },
			{ name = "is_small", kind = { is = "yes or no" } },
			{ name = "media_type", kind = { is = "text", holds = "nothing private" } },
			{ name = "finest", kind = { is = "number" } },
			{ name = "problem", kind = { is = "optional", of = { is = "text", holds = "nothing private" } } },
			{ name = "shows_preview", kind = { is = "yes or no" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["picture.tiles.Tile"] = { is = "record",
		fields = {
			{ name = "step", kind = { is = "number" } },
			{ name = "column", kind = { is = "number" } },
			{ name = "row", kind = { is = "number" } },
			{ name = "number", kind = { is = "number" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["picture.tiles.Wanted"] = { is = "record",
		fields = {
			{ name = "file", kind = { is = "type", name = "files.file.File" } },
			{ name = "tile", kind = { is = "type", name = "picture.tiles.Tile" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["picture.tiles.Tiles"] = { is = "record",
		fields = {},
		functions = {
			{ name = "look", does = "reads", destroys = false, way = "called", takes = { is = "type", name = "files.file.File" }, gives = { is = "type", name = "picture.tiles.Look" }, is_optional = false },
			{ name = "read_small", does = "reads", destroys = false, way = "called", takes = { is = "type", name = "files.file.File" }, gives = { is = "text", holds = "content" }, is_optional = false },
			{ name = "read_tile", does = "reads", destroys = false, way = "called", takes = { is = "type", name = "picture.tiles.Wanted" }, gives = { is = "text", holds = "content" }, is_optional = false },
		},
		key = nil, counts_as = {  } },
} --: is(own, described.Types)

return described.with(own, { file_types })
