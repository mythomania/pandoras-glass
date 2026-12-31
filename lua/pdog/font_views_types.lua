-- From lua/pdog/font_views.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local type_descriptions = require("web.type_descriptions")
local file_types = require("files.file_types")

local own_types = {
	["pdog.font_views.Section"] = { discriminator = "record",
		fields = {
			{ name = "name", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "first", data_type = { discriminator = "number" } },
			{ name = "count", data_type = { discriminator = "number" } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.font_views.ToDescribe"] = { discriminator = "record",
		fields = {
			{ name = "file", data_type = { discriminator = "type", name = "files.file.File" } },
			{ name = "index", data_type = { discriminator = "number" } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.font_views.FontDescription"] = { discriminator = "record",
		fields = {
			{ name = "faces", data_type = { discriminator = "number" } },
			{ name = "names", data_type = { discriminator = "list", element_type = { discriminator = "text", sensitivity = "nothing private" } } },
			{ name = "face", data_type = { discriminator = "text", sensitivity = "content" } },
			{ name = "sections", data_type = { discriminator = "list", element_type = { discriminator = "type", name = "pdog.font_views.Section" } } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.font_views.Codes"] = { discriminator = "record",
		fields = {
			{ name = "codes", data_type = { discriminator = "list", element_type = { discriminator = "number" } } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.font_views.Named"] = { discriminator = "record",
		fields = {
			{ name = "names", data_type = { discriminator = "list", element_type = { discriminator = "text", sensitivity = "nothing private" } } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.font_views.Letters"] = { discriminator = "record",
		fields = {
			{ name = "text", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "path", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "left", data_type = { discriminator = "number" } },
			{ name = "top", data_type = { discriminator = "number" } },
			{ name = "width", data_type = { discriminator = "number" } },
			{ name = "height", data_type = { discriminator = "number" } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.font_views.FontViews"] = { discriminator = "record",
		fields = {},
		functions = {
			{ name = "describe", side_effects = "reads", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "pdog.font_views.ToDescribe" }, result_type = { discriminator = "type", name = "pdog.font_views.FontDescription" }, is_optional = false },
			{ name = "names", side_effects = "reads", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "pdog.font_views.Codes" }, result_type = { discriminator = "type", name = "pdog.font_views.Named" }, is_optional = false },
			{ name = "letters", side_effects = "reads", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "files.file.File" }, result_type = { discriminator = "type", name = "pdog.font_views.Letters" }, is_optional = false },
		},
		key_field_name = nil, extended_type_names = {  } },
} --: is(own_types, type_descriptions.TypeDescriptions)

return type_descriptions.merge(own_types, { file_types })
