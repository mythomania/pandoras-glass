-- From lua/everything/picture_edits.lua. Made by tools/carried/write.lua: don't change it here.
local described = require("web.described")
local file_types = require("files.file_types")
local folder_types = require("folders.folder_types")

local own = {
	["everything.picture_edits.Point"] = { is = "record",
		fields = {
			{ name = "x", kind = { is = "number" } },
			{ name = "y", kind = { is = "number" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.picture_edits.Shape"] = { is = "record",
		fields = {
			{ name = "id", kind = { is = "number" } },
			{ name = "is", kind = { is = "text", holds = "nothing private" } },
			{ name = "points", kind = { is = "list", of = { is = "type", name = "everything.picture_edits.Point" } } },
			{ name = "stroke", kind = { is = "number" } },
			{ name = "fill", kind = { is = "number" } },
			{ name = "size", kind = { is = "number" } },
			{ name = "text", kind = { is = "text", holds = "nothing private" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.picture_edits.Area"] = { is = "record",
		fields = {
			{ name = "x", kind = { is = "number" } },
			{ name = "y", kind = { is = "number" } },
			{ name = "width", kind = { is = "number" } },
			{ name = "height", kind = { is = "number" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.picture_edits.Jpeg"] = { is = "record",
		fields = {
			{ name = "way", kind = { is = "number" } },
			{ name = "width", kind = { is = "number" } },
			{ name = "height", kind = { is = "number" } },
			{ name = "step_x", kind = { is = "number" } },
			{ name = "step_y", kind = { is = "number" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.picture_edits.Look"] = { is = "record",
		fields = {
			{ name = "is_png", kind = { is = "yes or no" } },
			{ name = "jpeg", kind = { is = "optional", of = { is = "type", name = "everything.picture_edits.Jpeg" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.picture_edits.Wanted"] = { is = "record",
		fields = {
			{ name = "file", kind = { is = "type", name = "files.file.File" } },
			{ name = "part", kind = { is = "optional", of = { is = "type", name = "everything.picture_edits.Area" } } },
			{ name = "is_bare", kind = { is = "yes or no" } },
			{ name = "is_png", kind = { is = "yes or no" } },
			{ name = "shapes", kind = { is = "optional", of = { is = "list", of = { is = "type", name = "everything.picture_edits.Shape" } } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.picture_edits.Made"] = { is = "record",
		fields = {
			{ name = "id", kind = { is = "text", holds = "nothing private" } },
			{ name = "is_png", kind = { is = "yes or no" } },
			{ name = "said", kind = { is = "optional", of = { is = "text", holds = "nothing private" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.picture_edits.ToAdd"] = { is = "record",
		fields = {
			{ name = "id", kind = { is = "text", holds = "nothing private" } },
			{ name = "folder", kind = { is = "type", name = "folders.folder.Folder" } },
			{ name = "name", kind = { is = "text", holds = "nothing private" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.picture_edits.ToReplace"] = { is = "record",
		fields = {
			{ name = "id", kind = { is = "text", holds = "nothing private" } },
			{ name = "file", kind = { is = "type", name = "files.file.File" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.picture_edits.Before"] = { is = "record",
		fields = {
			{ name = "id", kind = { is = "text", holds = "nothing private" } },
			{ name = "is_in_trash", kind = { is = "yes or no" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.picture_edits.PictureEdits"] = { is = "record",
		fields = {},
		functions = {
			{ name = "look", does = "reads", destroys = false, way = "called", takes = { is = "type", name = "files.file.File" }, gives = { is = "type", name = "everything.picture_edits.Look" }, is_optional = false },
			{ name = "make", does = "changes", destroys = false, way = "called", takes = { is = "type", name = "everything.picture_edits.Wanted" }, gives = { is = "type", name = "everything.picture_edits.Made" }, is_optional = false },
			{ name = "read", does = "reads", destroys = false, way = "called", takes = { is = "text", holds = "nothing private" }, gives = { is = "text", holds = "content" }, is_optional = false },
			{ name = "add", does = "changes", destroys = false, way = "called", takes = { is = "type", name = "everything.picture_edits.ToAdd" }, gives = { is = "nothing" }, is_optional = false },
			{ name = "replace", does = "changes", destroys = false, way = "called", takes = { is = "type", name = "everything.picture_edits.ToReplace" }, gives = { is = "type", name = "everything.picture_edits.Before" }, is_optional = false },
		},
		key = nil, counts_as = {  } },
} --: is(own, described.Types)

return described.with(own, { file_types, folder_types })
