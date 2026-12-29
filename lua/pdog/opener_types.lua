-- From lua/pdog/opener.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local described = require("web.described")
local folder_types = require("folders.folder_types")

local own = {
	["pdog.opener.Where"] = { is = "record",
		fields = {
			{ name = "path", kind = { is = "text", holds = "nothing private" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.opener.Inside"] = { is = "record",
		fields = {
			{ name = "path", kind = { is = "text", holds = "nothing private" } },
			{ name = "within", kind = { is = "list", of = { is = "text", holds = "nothing private" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.opener.Place"] = { is = "record",
		fields = {
			{ name = "address", kind = { is = "text", holds = "nothing private" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.opener.Opener"] = { is = "record",
		fields = {},
		functions = {
			{ name = "open_folder", does = "reads", destroys = false, way = "called", takes = { is = "type", name = "pdog.opener.Where" }, gives = { is = "type", name = "folders.folder.Folder" }, is_optional = false },
			{ name = "open_inside", does = "reads", destroys = false, way = "called", takes = { is = "type", name = "pdog.opener.Inside" }, gives = { is = "type", name = "folders.folder.Folder" }, is_optional = false },
			{ name = "open_place", does = "reads", destroys = false, way = "called", takes = { is = "type", name = "pdog.opener.Place" }, gives = { is = "type", name = "folders.folder.Folder" }, is_optional = false },
		},
		key = nil, counts_as = {  } },
} --: is(own, described.Types)

return described.with(own, { folder_types })
