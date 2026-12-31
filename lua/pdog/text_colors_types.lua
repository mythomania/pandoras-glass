-- From lua/pdog/text_colors.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local type_descriptions = require("web.type_descriptions")

local own_types = {
	["pdog.text_colors.TextAnalysisRequest"] = { discriminator = "record",
		fields = {
			{ name = "language", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "host_language", data_type = { discriminator = "optional", value_type = { discriminator = "text", sensitivity = "nothing private" } } },
			{ name = "text", data_type = { discriminator = "text", sensitivity = "content" } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.text_colors.Colors"] = { discriminator = "record",
		fields = {
			{ name = "names", data_type = { discriminator = "list", element_type = { discriminator = "text", sensitivity = "nothing private" } } },
			{ name = "token_ranges", data_type = { discriminator = "list", element_type = { discriminator = "number" } } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.text_colors.TextColors"] = { discriminator = "record",
		fields = {},
		functions = {
			{ name = "read", side_effects = "reads", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "pdog.text_colors.TextAnalysisRequest" }, result_type = { discriminator = "type", name = "pdog.text_colors.Colors" }, is_optional = false },
			{ name = "outline", side_effects = "reads", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "pdog.text_colors.TextAnalysisRequest" }, result_type = { discriminator = "type", name = "pdog.text_colors.Colors" }, is_optional = false },
		},
		key_field_name = nil, extended_type_names = {  } },
} --: is(own_types, type_descriptions.TypeDescriptions)

return type_descriptions.merge(own_types, {  })
