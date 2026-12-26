-- From lua/everything/removing.lua. Made by tools/carried/write.lua: don't change it here.
local described = require("web.described")
local folder_types = require("folders.folder_types")

local own = {
	["everything.removing.What"] = { is = "record",
		fields = {
			{ name = "folder", kind = { is = "type", name = "folders.folder.Folder" } },
			{ name = "name", kind = { is = "text", holds = "nothing private" } },
			{ name = "told_by", kind = { is = "text", holds = "nothing private" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.removing.Put"] = { is = "record",
		fields = {
			{ name = "name", kind = { is = "text", holds = "nothing private" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.removing.Removing"] = { is = "record",
		fields = {},
		functions = {
			{ name = "put", does = "changes", destroys = false, way = "called", takes = { is = "type", name = "everything.removing.What" }, gives = { is = "type", name = "everything.removing.Put" }, is_optional = false },
		},
		key = nil, counts_as = {  } },
} --: is(own, described.Types)

return described.with(own, { folder_types })
