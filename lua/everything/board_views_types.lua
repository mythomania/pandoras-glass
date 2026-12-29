-- From lua/everything/board_views.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local described = require("web.described")
local board_types = require("boards.board_types")
local file_types = require("files.file_types")

local own = {
	["everything.board_views.What"] = { is = "record",
		fields = {
			{ name = "file", kind = { is = "type", name = "files.file.File" } },
			{ name = "text", kind = { is = "optional", of = { is = "text", holds = "content" } } },
			{ name = "format", kind = { is = "text", holds = "nothing private" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.board_views.ToChange"] = { is = "record",
		fields = {
			{ name = "file", kind = { is = "type", name = "files.file.File" } },
			{ name = "format", kind = { is = "text", holds = "nothing private" } },
			{ name = "edits", kind = { is = "list", of = { is = "type", name = "boards.board.Edit" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.board_views.Changed"] = { is = "record",
		fields = {
			{ name = "content", kind = { is = "text", holds = "content" } },
			{ name = "unfit", kind = { is = "list", of = { is = "type", name = "boards.board.Edit" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.board_views.BoardViews"] = { is = "record",
		fields = {},
		functions = {
			{ name = "change", does = "reads", destroys = false, way = "called", takes = { is = "type", name = "everything.board_views.ToChange" }, gives = { is = "type", name = "everything.board_views.Changed" }, is_optional = false },
			{ name = "read", does = "reads", destroys = false, way = "called", takes = { is = "type", name = "everything.board_views.What" }, gives = { is = "text", holds = "content" }, is_optional = false },
		},
		key = nil, counts_as = {  } },
} --: is(own, described.Types)

return described.with(own, { board_types, file_types })
