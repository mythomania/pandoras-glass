-- From lua/pdog/opener.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local described = require("web.described")
local folder_types = require("folders.folder_types")

local own = {
	["pdog.opener.Where"] = { discriminator = "record",
		fields = {
			{ name = "path", data_type = { discriminator = "text", sensitivity = "nothing private" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.opener.Inside"] = { discriminator = "record",
		fields = {
			{ name = "path", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "within", data_type = { discriminator = "list", element_type = { discriminator = "text", sensitivity = "nothing private" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.opener.Place"] = { discriminator = "record",
		fields = {
			{ name = "address", data_type = { discriminator = "text", sensitivity = "nothing private" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.opener.Opener"] = { discriminator = "record",
		fields = {},
		functions = {
			{ name = "open_folder", side_effects = "reads", destroys = false, response_type = "called", parameter_type = { discriminator = "type", name = "pdog.opener.Where" }, result_type = { discriminator = "type", name = "folders.folder.Folder" }, is_optional = false },
			{ name = "open_inside", side_effects = "reads", destroys = false, response_type = "called", parameter_type = { discriminator = "type", name = "pdog.opener.Inside" }, result_type = { discriminator = "type", name = "folders.folder.Folder" }, is_optional = false },
			{ name = "open_place", side_effects = "reads", destroys = false, response_type = "called", parameter_type = { discriminator = "type", name = "pdog.opener.Place" }, result_type = { discriminator = "type", name = "folders.folder.Folder" }, is_optional = false },
		},
		key = nil, counts_as = {  } },
} --: is(own, described.Types)

return described.merge(own, { folder_types })
