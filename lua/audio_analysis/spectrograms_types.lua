-- From lua/audio_analysis/spectrograms.lua. Made by lua/web/carried_from_annotations/write_codecs.lua: don't change it here.
local described = require("web.type_descriptions")
local file_types = require("files.file_types")

local own = {
	["audio_analysis.spectrograms.SpectrogramInfo"] = { discriminator = "record",
		fields = {
			{ name = "width", data_type = { discriminator = "number" } },
			{ name = "height", data_type = { discriminator = "number" } },
			{ name = "seconds", data_type = { discriminator = "number" } },
			{ name = "rate", data_type = { discriminator = "number" } },
			{ name = "scale", data_type = { discriminator = "text", sensitivity = "nothing private" } },
		},
		functions = {},
		key = nil, extended_type_names = {  } },
	["audio_analysis.spectrograms.Spectrograms"] = { discriminator = "record",
		fields = {},
		functions = {
			{ name = "read_info", side_effects = "reads", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "files.file.File" }, result_type = { discriminator = "type", name = "audio_analysis.spectrograms.SpectrogramInfo" }, is_optional = false },
			{ name = "read", side_effects = "reads", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "files.file.File" }, result_type = { discriminator = "text", sensitivity = "content" }, is_optional = false },
		},
		key = nil, extended_type_names = {  } },
} --: is(own, described.TypeDescriptions)

return described.merge(own, { file_types })
