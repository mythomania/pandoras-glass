-- From lua/pdog/rendered_texts.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local described = require("web.described")
local file_types = require("files.file_types")

local own = {
	["pdog.rendered_texts.What"] = { is = "record",
		fields = {
			{ name = "format", data_type = { is = "text", sensitivity = "nothing private" } },
			{ name = "text", data_type = { is = "text", sensitivity = "content" } },
			{ name = "file", data_type = { is = "optional", value_type = { is = "type", name = "files.file.File" } } },
			{ name = "is_once", data_type = { is = "yes or no" } },
			{ name = "from", data_type = { is = "optional", value_type = { is = "text", sensitivity = "nothing private" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.rendered_texts.Beginning"] = { is = "record",
		fields = {
			{ name = "format", data_type = { is = "text", sensitivity = "nothing private" } },
			{ name = "file", data_type = { is = "type", name = "files.file.File" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.rendered_texts.Rendered"] = { is = "record",
		fields = {
			{ name = "html", data_type = { is = "text", sensitivity = "content" } },
			{ name = "css", data_type = { is = "text", sensitivity = "nothing private" } },
			{ name = "next", data_type = { is = "optional", value_type = { is = "text", sensitivity = "nothing private" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.rendered_texts.Block"] = { is = "record",
		fields = {
			{ name = "format", data_type = { is = "text", sensitivity = "nothing private" } },
			{ name = "text", data_type = { is = "text", sensitivity = "content" } },
			{ name = "number", data_type = { is = "number" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.rendered_texts.Picture"] = { is = "record",
		fields = {
			{ name = "format", data_type = { is = "text", sensitivity = "nothing private" } },
			{ name = "file", data_type = { is = "optional", value_type = { is = "type", name = "files.file.File" } } },
			{ name = "address", data_type = { is = "text", sensitivity = "content" } },
			{ name = "is_once", data_type = { is = "yes or no" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.rendered_texts.RenderedTexts"] = { is = "record",
		fields = {},
		functions = {
			{ name = "read", side_effects = "reads", destroys = false, response_type = "called", parameter_type = { is = "type", name = "pdog.rendered_texts.What" }, result_type = { is = "type", name = "pdog.rendered_texts.Rendered" }, is_optional = false },
			{ name = "read_beginning", side_effects = "reads", destroys = false, response_type = "called", parameter_type = { is = "type", name = "pdog.rendered_texts.Beginning" }, result_type = { is = "type", name = "pdog.rendered_texts.Rendered" }, is_optional = false },
			{ name = "find_block", side_effects = "reads", destroys = false, response_type = "called", parameter_type = { is = "type", name = "pdog.rendered_texts.Block" }, result_type = { is = "optional", value_type = { is = "number" } }, is_optional = false },
			{ name = "load_picture", side_effects = "reads", destroys = false, response_type = "called", parameter_type = { is = "type", name = "pdog.rendered_texts.Picture" }, result_type = { is = "type", name = "files.file.File" }, is_optional = false },
			{ name = "allow_pictures", side_effects = "can repeat", destroys = false, response_type = "called", parameter_type = { is = "type", name = "files.file.File" }, result_type = { is = "nothing" }, is_optional = true },
		},
		key = nil, counts_as = {  } },
} --: is(own, described.Types)

return described.merge(own, { file_types })
