-- From lua/picture/small.lua. Made by tools/carried/write.lua: don't change it here.
local described = require("web.described")

local own = {
	["picture.small.Wanted"] = { is = "record",
		fields = {
			{ name = "file", kind = { is = "type", name = "files.file.File" } },
			{ name = "width", kind = { is = "number" } },
			{ name = "height", kind = { is = "number" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["picture.small.Smalls"] = { is = "record",
		fields = {},
		functions = {
			{ name = "read", does = "reads", destroys = false, way = "called", takes = { is = "type", name = "picture.small.Wanted" }, gives = { is = "text", holds = "content" }, is_optional = false },
		},
		key = nil, counts_as = {  } },
} --: is(own, described.Types)

return described.with(own, { require("files.file_types") })
