-- From lua/pdog/text_helping.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local type_descriptions = require("web.type_descriptions")

local own_types = {
	["pdog.text_helping.Kind"] = { discriminator = "choice", allowed_values = { "mistake", "doubt", "hint" } },
	["pdog.text_helping.NewText"] = { discriminator = "record",
		fields = {
			{ name = "name", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "text", data_type = { discriminator = "text", sensitivity = "content" } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.text_helping.Place"] = { discriminator = "record",
		fields = {
			{ name = "name", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "text", data_type = { discriminator = "text", sensitivity = "content" } },
			{ name = "at_byte", data_type = { discriminator = "number" } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.text_helping.Change"] = { discriminator = "record",
		fields = {
			{ name = "from_byte", data_type = { discriminator = "number" } },
			{ name = "to_byte", data_type = { discriminator = "number" } },
			{ name = "text", data_type = { discriminator = "text", sensitivity = "content" } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.text_helping.Run"] = { discriminator = "record",
		fields = {
			{ name = "text", data_type = { discriminator = "text", sensitivity = "content" } },
			{ name = "how", data_type = { discriminator = "text", sensitivity = "nothing private" } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.text_helping.Part"] = { discriminator = "record",
		fields = {
			{ name = "kind", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "depth", data_type = { discriminator = "number" } },
			{ name = "sign", data_type = { discriminator = "text", sensitivity = "content" } },
			{ name = "runs", data_type = { discriminator = "list", element_type = { discriminator = "type", name = "pdog.text_helping.Run" } } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.text_helping.Choice"] = { discriminator = "record",
		fields = {
			{ name = "label", data_type = { discriminator = "text", sensitivity = "content" } },
			{ name = "about", data_type = { discriminator = "list", element_type = { discriminator = "type", name = "pdog.text_helping.Part" } } },
			{ name = "changes", data_type = { discriminator = "list", element_type = { discriminator = "type", name = "pdog.text_helping.Change" } } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.text_helping.Problem"] = { discriminator = "record",
		fields = {
			{ name = "from_byte", data_type = { discriminator = "number" } },
			{ name = "to_byte", data_type = { discriminator = "number" } },
			{ name = "kind", data_type = { discriminator = "type", name = "pdog.text_helping.Kind" } },
			{ name = "message", data_type = { discriminator = "text", sensitivity = "content" } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.text_helping.Problems"] = { discriminator = "record",
		fields = {
			{ name = "problems", data_type = { discriminator = "list", element_type = { discriminator = "type", name = "pdog.text_helping.Problem" } } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.text_helping.Choices"] = { discriminator = "record",
		fields = {
			{ name = "choices", data_type = { discriminator = "list", element_type = { discriminator = "type", name = "pdog.text_helping.Choice" } } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.text_helping.Explanation"] = { discriminator = "record",
		fields = {
			{ name = "about", data_type = { discriminator = "list", element_type = { discriminator = "type", name = "pdog.text_helping.Part" } } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.text_helping.TextHelping"] = { discriminator = "record",
		fields = {},
		functions = {
			{ name = "list_problems", side_effects = "reads", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "pdog.text_helping.NewText" }, result_type = { discriminator = "type", name = "pdog.text_helping.Problems" }, is_optional = false },
			{ name = "list_fixes", side_effects = "reads", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "pdog.text_helping.Place" }, result_type = { discriminator = "type", name = "pdog.text_helping.Choices" }, is_optional = false },
			{ name = "complete", side_effects = "reads", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "pdog.text_helping.Place" }, result_type = { discriminator = "type", name = "pdog.text_helping.Choices" }, is_optional = false },
			{ name = "explain", side_effects = "reads", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "pdog.text_helping.Place" }, result_type = { discriminator = "type", name = "pdog.text_helping.Explanation" }, is_optional = false },
		},
		key_field_name = nil, extended_type_names = {  } },
} --: is(own_types, type_descriptions.TypeDescriptions)

return type_descriptions.merge(own_types, {  })
