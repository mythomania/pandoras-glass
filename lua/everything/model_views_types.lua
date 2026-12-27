-- From lua/everything/model_views.lua. Made by tools/carried/write.lua: don't change it here.
local described = require("web.described")
local file_types = require("files.file_types")

local own = {
	["everything.model_views.Camera"] = { is = "record",
		fields = {
			{ name = "name", kind = { is = "text", holds = "nothing private" } },
			{ name = "field", kind = { is = "number" } },
			{ name = "pose", kind = { is = "list", of = { is = "number" } } },
			{ name = "half", kind = { is = "number" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.model_views.Lack"] = { is = "record",
		fields = {
			{ name = "text", kind = { is = "text", holds = "nothing private" } },
			{ name = "is_minor", kind = { is = "yes or no" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.model_views.Read"] = { is = "record",
		fields = {
			{ name = "id", kind = { is = "text", holds = "nothing private" } },
			{ name = "cameras", kind = { is = "list", of = { is = "type", name = "everything.model_views.Camera" } } },
			{ name = "lacks", kind = { is = "list", of = { is = "type", name = "everything.model_views.Lack" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.model_views.Shown"] = { is = "record",
		fields = {
			{ name = "least", kind = { is = "list", of = { is = "number" } } },
			{ name = "most", kind = { is = "list", of = { is = "number" } } },
			{ name = "lacks", kind = { is = "list", of = { is = "type", name = "everything.model_views.Lack" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.model_views.Whole"] = { is = "record",
		fields = {
			{ name = "lacks", kind = { is = "list", of = { is = "type", name = "everything.model_views.Lack" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.model_views.ToDraw"] = { is = "record",
		fields = {
			{ name = "id", kind = { is = "text", holds = "nothing private" } },
			{ name = "to_screen", kind = { is = "list", of = { is = "number" } } },
			{ name = "eye", kind = { is = "list", of = { is = "number" } } },
			{ name = "light", kind = { is = "list", of = { is = "number" } } },
			{ name = "width", kind = { is = "number" } },
			{ name = "height", kind = { is = "number" } },
			{ name = "is_exact", kind = { is = "yes or no" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.model_views.ToPreview"] = { is = "record",
		fields = {
			{ name = "file", kind = { is = "type", name = "files.file.File" } },
			{ name = "side", kind = { is = "number" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.model_views.ModelViews"] = { is = "record",
		fields = {},
		functions = {
			{ name = "open", does = "reads", destroys = false, way = "called", takes = { is = "type", name = "files.file.File" }, gives = { is = "type", name = "everything.model_views.Read" }, is_optional = false },
			{ name = "show", does = "reads", destroys = false, way = "called", takes = { is = "text", holds = "nothing private" }, gives = { is = "type", name = "everything.model_views.Shown" }, is_optional = false },
			{ name = "await_textures", does = "reads", destroys = false, way = "called", takes = { is = "text", holds = "nothing private" }, gives = { is = "type", name = "everything.model_views.Whole" }, is_optional = false },
			{ name = "draw", does = "reads", destroys = false, way = "called", takes = { is = "type", name = "everything.model_views.ToDraw" }, gives = { is = "text", holds = "content" }, is_optional = false },
			{ name = "close", does = "reads", destroys = false, way = "called", takes = { is = "text", holds = "nothing private" }, gives = { is = "nothing" }, is_optional = false },
			{ name = "small", does = "reads", destroys = false, way = "called", takes = { is = "type", name = "everything.model_views.ToPreview" }, gives = { is = "text", holds = "content" }, is_optional = false },
		},
		key = nil, counts_as = {  } },
} --: is(own, described.Types)

return described.with(own, { file_types })
