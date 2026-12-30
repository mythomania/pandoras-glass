-- From lua/pdog/font_views.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local described = require("web.described")
local file_types = require("files.file_types")

local own = {
	["pdog.font_views.Section"] = { is = "record",
		fields = {
			{ name = "name", data_type = { is = "text", sensitivity = "nothing private" } },
			{ name = "first", data_type = { is = "number" } },
			{ name = "count", data_type = { is = "number" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.font_views.ToDescribe"] = { is = "record",
		fields = {
			{ name = "file", data_type = { is = "type", name = "files.file.File" } },
			{ name = "index", data_type = { is = "number" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.font_views.FontDescription"] = { is = "record",
		fields = {
			{ name = "faces", data_type = { is = "number" } },
			{ name = "names", data_type = { is = "list", element_type = { is = "text", sensitivity = "nothing private" } } },
			{ name = "face", data_type = { is = "text", sensitivity = "content" } },
			{ name = "sections", data_type = { is = "list", element_type = { is = "type", name = "pdog.font_views.Section" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.font_views.Codes"] = { is = "record",
		fields = {
			{ name = "codes", data_type = { is = "list", element_type = { is = "number" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.font_views.Named"] = { is = "record",
		fields = {
			{ name = "names", data_type = { is = "list", element_type = { is = "text", sensitivity = "nothing private" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.font_views.Letters"] = { is = "record",
		fields = {
			{ name = "text", data_type = { is = "text", sensitivity = "nothing private" } },
			{ name = "path", data_type = { is = "text", sensitivity = "nothing private" } },
			{ name = "left", data_type = { is = "number" } },
			{ name = "top", data_type = { is = "number" } },
			{ name = "width", data_type = { is = "number" } },
			{ name = "height", data_type = { is = "number" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.font_views.FontViews"] = { is = "record",
		fields = {},
		functions = {
			{ name = "describe", side_effects = "reads", destroys = false, response_type = "called", parameter_type = { is = "type", name = "pdog.font_views.ToDescribe" }, result_type = { is = "type", name = "pdog.font_views.FontDescription" }, is_optional = false },
			{ name = "names", side_effects = "reads", destroys = false, response_type = "called", parameter_type = { is = "type", name = "pdog.font_views.Codes" }, result_type = { is = "type", name = "pdog.font_views.Named" }, is_optional = false },
			{ name = "letters", side_effects = "reads", destroys = false, response_type = "called", parameter_type = { is = "type", name = "files.file.File" }, result_type = { is = "type", name = "pdog.font_views.Letters" }, is_optional = false },
		},
		key = nil, counts_as = {  } },
} --: is(own, described.Types)

return described.merge(own, { file_types })
