-- From lua/pdog/remote_files.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local described = require("web.described")
local folder_types = require("folders.folder_types")

local own = {
	["pdog.remote_files.What"] = { is = "record",
		fields = {
			{ name = "folder", data_type = { is = "type", name = "folders.folder.Folder" } },
			{ name = "name", data_type = { is = "text", sensitivity = "nothing private" } },
			{ name = "told_by", data_type = { is = "text", sensitivity = "nothing private" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.remote_files.Put"] = { is = "record",
		fields = {
			{ name = "name", data_type = { is = "text", sensitivity = "nothing private" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.remote_files.ToCopy"] = { is = "record",
		fields = {
			{ name = "folder", data_type = { is = "type", name = "folders.folder.Folder" } },
			{ name = "name", data_type = { is = "text", sensitivity = "nothing private" } },
			{ name = "told_by", data_type = { is = "text", sensitivity = "nothing private" } },
			{ name = "to", data_type = { is = "type", name = "folders.folder.Folder" } },
			{ name = "to_name", data_type = { is = "text", sensitivity = "nothing private" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.remote_files.Copied"] = { is = "record",
		fields = {
			{ name = "losses", data_type = { is = "list", element_type = { is = "loss" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.remote_files.RemoteFiles"] = { is = "record",
		fields = {},
		functions = {
			{ name = "put_in_trash", side_effects = "changes", destroys = false, response_type = "called", parameter_type = { is = "type", name = "pdog.remote_files.What" }, result_type = { is = "type", name = "pdog.remote_files.Put" }, is_optional = false },
			{ name = "copy", side_effects = "changes", destroys = false, response_type = "called", parameter_type = { is = "type", name = "pdog.remote_files.ToCopy" }, result_type = { is = "type", name = "pdog.remote_files.Copied" }, is_optional = false },
		},
		key = nil, counts_as = {  } },
} --: is(own, described.Types)

return described.merge(own, { folder_types })
