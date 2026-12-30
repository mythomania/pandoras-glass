-- From lua/pdog/board_views.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local described = require("web.described")
local board_types = require("boards.board_types")
local file_types = require("files.file_types")

local own = {
	["pdog.board_views.What"] = { is = "record",
		fields = {
			{ name = "file", data_type = { is = "type", name = "files.file.File" } },
			{ name = "text", data_type = { is = "optional", value_type = { is = "text", sensitivity = "content" } } },
			{ name = "format", data_type = { is = "text", sensitivity = "nothing private" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.board_views.ToChange"] = { is = "record",
		fields = {
			{ name = "file", data_type = { is = "type", name = "files.file.File" } },
			{ name = "format", data_type = { is = "text", sensitivity = "nothing private" } },
			{ name = "edits", data_type = { is = "list", element_type = { is = "type", name = "boards.board.Edit" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.board_views.Changed"] = { is = "record",
		fields = {
			{ name = "content", data_type = { is = "text", sensitivity = "content" } },
			{ name = "unfit", data_type = { is = "list", element_type = { is = "type", name = "boards.board.Edit" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.board_views.BoardViews"] = { is = "record",
		fields = {},
		functions = {
			{ name = "change", side_effects = "reads", destroys = false, response_type = "called", parameter_type = { is = "type", name = "pdog.board_views.ToChange" }, result_type = { is = "type", name = "pdog.board_views.Changed" }, is_optional = false },
			{ name = "read", side_effects = "reads", destroys = false, response_type = "called", parameter_type = { is = "type", name = "pdog.board_views.What" }, result_type = { is = "text", sensitivity = "content" }, is_optional = false },
		},
		key = nil, counts_as = {  } },
} --: is(own, described.Types)

return described.merge(own, { board_types, file_types })
