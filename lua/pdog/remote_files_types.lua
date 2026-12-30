-- From lua/pdog/remote_files.lua. Made by lua/web/carried_from_annotations/write_codecs.lua: don't change it here.
local described = require("web.type_descriptions")
local folder_types = require("folders.folder_types")

local own = {
	["pdog.remote_files.What"] = { discriminator = "record",
		fields = {
			{ name = "folder", data_type = { discriminator = "type", name = "folders.folder.Folder" } },
			{ name = "name", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "entity_tag", data_type = { discriminator = "text", sensitivity = "nothing private" } },
		},
		functions = {},
		key = nil, extended_type_names = {  } },
	["pdog.remote_files.Put"] = { discriminator = "record",
		fields = {
			{ name = "name", data_type = { discriminator = "text", sensitivity = "nothing private" } },
		},
		functions = {},
		key = nil, extended_type_names = {  } },
	["pdog.remote_files.ToCopy"] = { discriminator = "record",
		fields = {
			{ name = "folder", data_type = { discriminator = "type", name = "folders.folder.Folder" } },
			{ name = "name", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "entity_tag", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "to", data_type = { discriminator = "type", name = "folders.folder.Folder" } },
			{ name = "to_name", data_type = { discriminator = "text", sensitivity = "nothing private" } },
		},
		functions = {},
		key = nil, extended_type_names = {  } },
	["pdog.remote_files.Copied"] = { discriminator = "record",
		fields = {
			{ name = "losses", data_type = { discriminator = "list", element_type = { discriminator = "loss" } } },
		},
		functions = {},
		key = nil, extended_type_names = {  } },
	["pdog.remote_files.RemoteFiles"] = { discriminator = "record",
		fields = {},
		functions = {
			{ name = "put_in_trash", side_effects = "changes", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "pdog.remote_files.What" }, result_type = { discriminator = "type", name = "pdog.remote_files.Put" }, is_optional = false },
			{ name = "copy", side_effects = "changes", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "pdog.remote_files.ToCopy" }, result_type = { discriminator = "type", name = "pdog.remote_files.Copied" }, is_optional = false },
		},
		key = nil, extended_type_names = {  } },
} --: is(own, described.TypeDescriptions)

return described.merge(own, { folder_types })
