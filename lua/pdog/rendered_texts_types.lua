-- From lua/pdog/rendered_texts.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local type_descriptions = require("web.type_descriptions")
local file_types = require("files.file_types")

local own_types = {
	["pdog.rendered_texts.What"] = { discriminator = "record",
		fields = {
			{ name = "format", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "text", data_type = { discriminator = "text", sensitivity = "content" } },
			{ name = "file", data_type = { discriminator = "optional", value_type = { discriminator = "type", name = "files.file.File" } } },
			{ name = "is_once", data_type = { discriminator = "yes or no" } },
			{ name = "from", data_type = { discriminator = "optional", value_type = { discriminator = "text", sensitivity = "nothing private" } } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.rendered_texts.Beginning"] = { discriminator = "record",
		fields = {
			{ name = "format", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "file", data_type = { discriminator = "type", name = "files.file.File" } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.rendered_texts.Rendered"] = { discriminator = "record",
		fields = {
			{ name = "html", data_type = { discriminator = "text", sensitivity = "content" } },
			{ name = "css", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "next", data_type = { discriminator = "optional", value_type = { discriminator = "text", sensitivity = "nothing private" } } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.rendered_texts.Block"] = { discriminator = "record",
		fields = {
			{ name = "format", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "text", data_type = { discriminator = "text", sensitivity = "content" } },
			{ name = "number", data_type = { discriminator = "number" } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.rendered_texts.Picture"] = { discriminator = "record",
		fields = {
			{ name = "format", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "file", data_type = { discriminator = "optional", value_type = { discriminator = "type", name = "files.file.File" } } },
			{ name = "address", data_type = { discriminator = "text", sensitivity = "content" } },
			{ name = "is_once", data_type = { discriminator = "yes or no" } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.rendered_texts.RenderedTexts"] = { discriminator = "record",
		fields = {},
		functions = {
			{ name = "read", side_effects = "reads", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "pdog.rendered_texts.What" }, result_type = { discriminator = "type", name = "pdog.rendered_texts.Rendered" }, is_optional = false },
			{ name = "read_beginning", side_effects = "reads", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "pdog.rendered_texts.Beginning" }, result_type = { discriminator = "type", name = "pdog.rendered_texts.Rendered" }, is_optional = false },
			{ name = "find_block", side_effects = "reads", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "pdog.rendered_texts.Block" }, result_type = { discriminator = "optional", value_type = { discriminator = "number" } }, is_optional = false },
			{ name = "load_picture", side_effects = "reads", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "pdog.rendered_texts.Picture" }, result_type = { discriminator = "type", name = "files.file.File" }, is_optional = false },
			{ name = "allow_pictures", side_effects = "can repeat", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "files.file.File" }, result_type = { discriminator = "nothing" }, is_optional = true },
		},
		key_field_name = nil, extended_type_names = {  } },
} --: is(own_types, type_descriptions.TypeDescriptions)

return type_descriptions.merge(own_types, { file_types })
