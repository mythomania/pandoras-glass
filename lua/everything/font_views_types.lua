-- From lua/everything/font_views.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local described = require("web.described")
local file_types = require("files.file_types")

local own = {
	["everything.font_views.Section"] = { is = "record",
		fields = {
			{ name = "name", kind = { is = "text", holds = "nothing private" } },
			{ name = "first", kind = { is = "number" } },
			{ name = "count", kind = { is = "number" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.font_views.ToDescribe"] = { is = "record",
		fields = {
			{ name = "file", kind = { is = "type", name = "files.file.File" } },
			{ name = "index", kind = { is = "number" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.font_views.Described"] = { is = "record",
		fields = {
			{ name = "faces", kind = { is = "number" } },
			{ name = "names", kind = { is = "list", of = { is = "text", holds = "nothing private" } } },
			{ name = "face", kind = { is = "text", holds = "content" } },
			{ name = "sections", kind = { is = "list", of = { is = "type", name = "everything.font_views.Section" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.font_views.Codes"] = { is = "record",
		fields = {
			{ name = "codes", kind = { is = "list", of = { is = "number" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.font_views.Named"] = { is = "record",
		fields = {
			{ name = "names", kind = { is = "list", of = { is = "text", holds = "nothing private" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.font_views.Letters"] = { is = "record",
		fields = {
			{ name = "text", kind = { is = "text", holds = "nothing private" } },
			{ name = "path", kind = { is = "text", holds = "nothing private" } },
			{ name = "left", kind = { is = "number" } },
			{ name = "top", kind = { is = "number" } },
			{ name = "width", kind = { is = "number" } },
			{ name = "height", kind = { is = "number" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.font_views.FontViews"] = { is = "record",
		fields = {},
		functions = {
			{ name = "describe", does = "reads", destroys = false, way = "called", takes = { is = "type", name = "everything.font_views.ToDescribe" }, gives = { is = "type", name = "everything.font_views.Described" }, is_optional = false },
			{ name = "names", does = "reads", destroys = false, way = "called", takes = { is = "type", name = "everything.font_views.Codes" }, gives = { is = "type", name = "everything.font_views.Named" }, is_optional = false },
			{ name = "letters", does = "reads", destroys = false, way = "called", takes = { is = "type", name = "files.file.File" }, gives = { is = "type", name = "everything.font_views.Letters" }, is_optional = false },
		},
		key = nil, counts_as = {  } },
} --: is(own, described.Types)

return described.with(own, { file_types })
