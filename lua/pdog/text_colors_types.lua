-- From lua/pdog/text_colors.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local described = require("web.described")

local own = {
	["pdog.text_colors.TextAnalysisRequest"] = { is = "record",
		fields = {
			{ name = "language", data_type = { is = "text", sensitivity = "nothing private" } },
			{ name = "host_language", data_type = { is = "optional", value_type = { is = "text", sensitivity = "nothing private" } } },
			{ name = "text", data_type = { is = "text", sensitivity = "content" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.text_colors.Colors"] = { is = "record",
		fields = {
			{ name = "names", data_type = { is = "list", element_type = { is = "text", sensitivity = "nothing private" } } },
			{ name = "token_ranges", data_type = { is = "list", element_type = { is = "number" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.text_colors.TextColors"] = { is = "record",
		fields = {},
		functions = {
			{ name = "read", side_effects = "reads", destroys = false, response_type = "called", parameter_type = { is = "type", name = "pdog.text_colors.TextAnalysisRequest" }, result_type = { is = "type", name = "pdog.text_colors.Colors" }, is_optional = false },
			{ name = "outline", side_effects = "reads", destroys = false, response_type = "called", parameter_type = { is = "type", name = "pdog.text_colors.TextAnalysisRequest" }, result_type = { is = "type", name = "pdog.text_colors.Colors" }, is_optional = false },
		},
		key = nil, counts_as = {  } },
} --: is(own, described.Types)

return described.merge(own, {  })
