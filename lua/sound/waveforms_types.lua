-- From lua/sound/waveforms.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local described = require("web.described")
local file_types = require("files.file_types")

local own = {
	["sound.waveforms.Waveform"] = { discriminator = "record",
		fields = {
			{ name = "levels", data_type = { discriminator = "list", element_type = { discriminator = "number" } } },
			{ name = "seconds", data_type = { discriminator = "number" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["sound.waveforms.Waveforms"] = { discriminator = "record",
		fields = {},
		functions = {
			{ name = "read", side_effects = "reads", destroys = false, response_type = "called", parameter_type = { discriminator = "type", name = "files.file.File" }, result_type = { discriminator = "type", name = "sound.waveforms.Waveform" }, is_optional = false },
		},
		key = nil, counts_as = {  } },
} --: is(own, described.Types)

return described.merge(own, { file_types })
