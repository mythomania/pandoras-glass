-- From lua/pdog/text_helping.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local described = require("web.described")

local own = {
	["pdog.text_helping.Kind"] = { is = "choice", allowed_values = { "mistake", "doubt", "hint" } },
	["pdog.text_helping.NewText"] = { is = "record",
		fields = {
			{ name = "name", data_type = { is = "text", sensitivity = "nothing private" } },
			{ name = "text", data_type = { is = "text", sensitivity = "content" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.text_helping.Place"] = { is = "record",
		fields = {
			{ name = "name", data_type = { is = "text", sensitivity = "nothing private" } },
			{ name = "text", data_type = { is = "text", sensitivity = "content" } },
			{ name = "at_byte", data_type = { is = "number" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.text_helping.Change"] = { is = "record",
		fields = {
			{ name = "from_byte", data_type = { is = "number" } },
			{ name = "to_byte", data_type = { is = "number" } },
			{ name = "text", data_type = { is = "text", sensitivity = "content" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.text_helping.Run"] = { is = "record",
		fields = {
			{ name = "text", data_type = { is = "text", sensitivity = "content" } },
			{ name = "how", data_type = { is = "text", sensitivity = "nothing private" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.text_helping.Part"] = { is = "record",
		fields = {
			{ name = "kind", data_type = { is = "text", sensitivity = "nothing private" } },
			{ name = "depth", data_type = { is = "number" } },
			{ name = "sign", data_type = { is = "text", sensitivity = "content" } },
			{ name = "runs", data_type = { is = "list", element_type = { is = "type", name = "pdog.text_helping.Run" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.text_helping.Choice"] = { is = "record",
		fields = {
			{ name = "label", data_type = { is = "text", sensitivity = "content" } },
			{ name = "about", data_type = { is = "list", element_type = { is = "type", name = "pdog.text_helping.Part" } } },
			{ name = "changes", data_type = { is = "list", element_type = { is = "type", name = "pdog.text_helping.Change" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.text_helping.Problem"] = { is = "record",
		fields = {
			{ name = "from_byte", data_type = { is = "number" } },
			{ name = "to_byte", data_type = { is = "number" } },
			{ name = "kind", data_type = { is = "type", name = "pdog.text_helping.Kind" } },
			{ name = "message", data_type = { is = "text", sensitivity = "content" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.text_helping.Problems"] = { is = "record",
		fields = {
			{ name = "problems", data_type = { is = "list", element_type = { is = "type", name = "pdog.text_helping.Problem" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.text_helping.Choices"] = { is = "record",
		fields = {
			{ name = "choices", data_type = { is = "list", element_type = { is = "type", name = "pdog.text_helping.Choice" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.text_helping.Explanation"] = { is = "record",
		fields = {
			{ name = "about", data_type = { is = "list", element_type = { is = "type", name = "pdog.text_helping.Part" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.text_helping.TextHelping"] = { is = "record",
		fields = {},
		functions = {
			{ name = "list_problems", side_effects = "reads", destroys = false, response_type = "called", parameter_type = { is = "type", name = "pdog.text_helping.NewText" }, result_type = { is = "type", name = "pdog.text_helping.Problems" }, is_optional = false },
			{ name = "list_fixes", side_effects = "reads", destroys = false, response_type = "called", parameter_type = { is = "type", name = "pdog.text_helping.Place" }, result_type = { is = "type", name = "pdog.text_helping.Choices" }, is_optional = false },
			{ name = "complete", side_effects = "reads", destroys = false, response_type = "called", parameter_type = { is = "type", name = "pdog.text_helping.Place" }, result_type = { is = "type", name = "pdog.text_helping.Choices" }, is_optional = false },
			{ name = "explain", side_effects = "reads", destroys = false, response_type = "called", parameter_type = { is = "type", name = "pdog.text_helping.Place" }, result_type = { is = "type", name = "pdog.text_helping.Explanation" }, is_optional = false },
		},
		key = nil, counts_as = {  } },
} --: is(own, described.Types)

return described.merge(own, {  })
