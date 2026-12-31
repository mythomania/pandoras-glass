-- From lua/pdog/resource_opener.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local type_descriptions = require("web.type_descriptions")
local folder_types = require("folders.folder_types")

local own_types = {
	["pdog.resource_opener.Where"] = { discriminator = "record",
		fields = {
			{ name = "path", data_type = { discriminator = "text", sensitivity = "nothing private" } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.resource_opener.Inside"] = { discriminator = "record",
		fields = {
			{ name = "path", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "within", data_type = { discriminator = "list", element_type = { discriminator = "text", sensitivity = "nothing private" } } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.resource_opener.Place"] = { discriminator = "record",
		fields = {
			{ name = "address", data_type = { discriminator = "text", sensitivity = "nothing private" } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.resource_opener.Opener"] = { discriminator = "record",
		fields = {},
		functions = {
			{ name = "open_folder", side_effects = "reads", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "pdog.resource_opener.Where" }, result_type = { discriminator = "type", name = "folders.folder.Folder" }, is_optional = false },
			{ name = "open_inside", side_effects = "reads", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "pdog.resource_opener.Inside" }, result_type = { discriminator = "type", name = "folders.folder.Folder" }, is_optional = false },
			{ name = "open_place", side_effects = "reads", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "pdog.resource_opener.Place" }, result_type = { discriminator = "type", name = "folders.folder.Folder" }, is_optional = false },
		},
		key_field_name = nil, extended_type_names = {  } },
} --: is(own_types, type_descriptions.TypeDescriptions)

return type_descriptions.merge(own_types, { folder_types })
