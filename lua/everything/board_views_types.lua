-- From lua/everything/board_views.lua. Made by tools/carried/write.lua: don't change it here.
local described = require("web.described")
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
	["everything.board_views.BoardViews"] = { is = "record",
		fields = {},
		functions = {
			{ name = "read", does = "reads", destroys = false, way = "called", takes = { is = "type", name = "everything.board_views.What" }, gives = { is = "text", holds = "content" }, is_optional = false },
		},
		key = nil, counts_as = {  } },
} --: is(own, described.Types)

return described.with(own, { file_types })
