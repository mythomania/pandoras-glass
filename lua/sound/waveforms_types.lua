-- From lua/sound/waveforms.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local described = require("web.described")
local file_types = require("files.file_types")

local own = {
	["sound.waveforms.Waveform"] = { is = "record",
		fields = {
			{ name = "levels", data_type = { is = "list", element_type = { is = "number" } } },
			{ name = "seconds", data_type = { is = "number" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["sound.waveforms.Waveforms"] = { is = "record",
		fields = {},
		functions = {
			{ name = "read", side_effects = "reads", destroys = false, response_type = "called", parameter_type = { is = "type", name = "files.file.File" }, result_type = { is = "type", name = "sound.waveforms.Waveform" }, is_optional = false },
		},
		key = nil, counts_as = {  } },
} --: is(own, described.Types)

return described.merge(own, { file_types })
