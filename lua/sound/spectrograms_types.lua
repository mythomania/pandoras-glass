-- From lua/sound/spectrograms.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local described = require("web.described")
local file_types = require("files.file_types")

local own = {
	["sound.spectrograms.SpectrogramInfo"] = { is = "record",
		fields = {
			{ name = "width", data_type = { is = "number" } },
			{ name = "height", data_type = { is = "number" } },
			{ name = "seconds", data_type = { is = "number" } },
			{ name = "rate", data_type = { is = "number" } },
			{ name = "scale", data_type = { is = "text", sensitivity = "nothing private" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["sound.spectrograms.Spectrograms"] = { is = "record",
		fields = {},
		functions = {
			{ name = "read_info", side_effects = "reads", destroys = false, response_type = "called", parameter_type = { is = "type", name = "files.file.File" }, result_type = { is = "type", name = "sound.spectrograms.SpectrogramInfo" }, is_optional = false },
			{ name = "read", side_effects = "reads", destroys = false, response_type = "called", parameter_type = { is = "type", name = "files.file.File" }, result_type = { is = "text", sensitivity = "content" }, is_optional = false },
		},
		key = nil, counts_as = {  } },
} --: is(own, described.Types)

return described.merge(own, { file_types })
