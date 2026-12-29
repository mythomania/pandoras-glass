-- From lua/sound/waveforms.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local described = require("web.described")
local file_types = require("files.file_types")

local own = {
	["sound.waveforms.Waveform"] = { is = "record",
		fields = {
			{ name = "levels", kind = { is = "list", of = { is = "number" } } },
			{ name = "seconds", kind = { is = "number" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["sound.waveforms.Waveforms"] = { is = "record",
		fields = {},
		functions = {
			{ name = "read", does = "reads", destroys = false, way = "called", takes = { is = "type", name = "files.file.File" }, gives = { is = "type", name = "sound.waveforms.Waveform" }, is_optional = false },
		},
		key = nil, counts_as = {  } },
} --: is(own, described.Types)

return described.with(own, { file_types })
