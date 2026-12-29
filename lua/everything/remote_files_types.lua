-- From lua/everything/remote_files.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local described = require("web.described")
local folder_types = require("folders.folder_types")

local own = {
	["everything.remote_files.What"] = { is = "record",
		fields = {
			{ name = "folder", kind = { is = "type", name = "folders.folder.Folder" } },
			{ name = "name", kind = { is = "text", holds = "nothing private" } },
			{ name = "told_by", kind = { is = "text", holds = "nothing private" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.remote_files.Put"] = { is = "record",
		fields = {
			{ name = "name", kind = { is = "text", holds = "nothing private" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.remote_files.ToCopy"] = { is = "record",
		fields = {
			{ name = "folder", kind = { is = "type", name = "folders.folder.Folder" } },
			{ name = "name", kind = { is = "text", holds = "nothing private" } },
			{ name = "told_by", kind = { is = "text", holds = "nothing private" } },
			{ name = "to", kind = { is = "type", name = "folders.folder.Folder" } },
			{ name = "to_name", kind = { is = "text", holds = "nothing private" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.remote_files.Copied"] = { is = "record",
		fields = {
			{ name = "losses", kind = { is = "list", of = { is = "loss" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.remote_files.RemoteFiles"] = { is = "record",
		fields = {},
		functions = {
			{ name = "put_in_trash", does = "changes", destroys = false, way = "called", takes = { is = "type", name = "everything.remote_files.What" }, gives = { is = "type", name = "everything.remote_files.Put" }, is_optional = false },
			{ name = "copy", does = "changes", destroys = false, way = "called", takes = { is = "type", name = "everything.remote_files.ToCopy" }, gives = { is = "type", name = "everything.remote_files.Copied" }, is_optional = false },
		},
		key = nil, counts_as = {  } },
} --: is(own, described.Types)

return described.with(own, { folder_types })
