-- From lua/sound/spectrograms.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local described = require("web.described")
local file_types = require("files.file_types")

local own = {
	["sound.spectrograms.Look"] = { is = "record",
		fields = {
			{ name = "width", kind = { is = "number" } },
			{ name = "height", kind = { is = "number" } },
			{ name = "seconds", kind = { is = "number" } },
			{ name = "rate", kind = { is = "number" } },
			{ name = "scale", kind = { is = "text", holds = "nothing private" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["sound.spectrograms.Spectrograms"] = { is = "record",
		fields = {},
		functions = {
			{ name = "look", does = "reads", destroys = false, way = "called", takes = { is = "type", name = "files.file.File" }, gives = { is = "type", name = "sound.spectrograms.Look" }, is_optional = false },
			{ name = "read", does = "reads", destroys = false, way = "called", takes = { is = "type", name = "files.file.File" }, gives = { is = "text", holds = "content" }, is_optional = false },
		},
		key = nil, counts_as = {  } },
} --: is(own, described.Types)

return described.with(own, { file_types })
