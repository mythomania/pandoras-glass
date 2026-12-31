-- From lua/audio_analysis/waveforms.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local type_descriptions = require("web.type_descriptions")
local file_types = require("files.file_types")

local own_types = {
	["audio_analysis.waveforms.Waveform"] = { discriminator = "record",
		fields = {
			{ name = "sample_ranges", data_type = { discriminator = "list", element_type = { discriminator = "number" } } },
			{ name = "duration_seconds", data_type = { discriminator = "number" } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["audio_analysis.waveforms.Waveforms"] = { discriminator = "record",
		fields = {},
		functions = {
			{ name = "read_waveform", side_effects = "reads", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "files.file.File" }, result_type = { discriminator = "type", name = "audio_analysis.waveforms.Waveform" }, is_optional = false },
		},
		key_field_name = nil, extended_type_names = {  } },
} --: is(own_types, type_descriptions.TypeDescriptions)

return type_descriptions.merge(own_types, { file_types })
