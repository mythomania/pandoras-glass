-- From lua/pdog/search.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local type_descriptions = require("web.type_descriptions")

local own_types = {
	["pdog.search.Match"] = { discriminator = "record",
		fields = {
			{ name = "address", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "name", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "is_folder", data_type = { discriminator = "yes or no" } },
			{ name = "parent_folder_names", data_type = { discriminator = "list", element_type = { discriminator = "text", sensitivity = "nothing private" } } },
			{ name = "line", data_type = { discriminator = "optional", value_type = { discriminator = "text", sensitivity = "nothing private" } } },
			{ name = "rank", data_type = { discriminator = "number" } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.search.Wanted"] = { discriminator = "record",
		fields = {
			{ name = "query", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "content_search_mode", data_type = { discriminator = "text", sensitivity = "nothing private" } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.search.Asked"] = { discriminator = "record",
		fields = {
			{ name = "source", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "query", data_type = { discriminator = "text", sensitivity = "nothing private" } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.search.Row"] = { discriminator = "record",
		fields = {
			{ name = "key", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "label", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "secondary_text", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "is_first", data_type = { discriminator = "yes or no" } },
			{ name = "fit", data_type = { discriminator = "optional", value_type = { discriminator = "number" } } },
			{ name = "address_to_open", data_type = { discriminator = "optional", value_type = { discriminator = "text", sensitivity = "nothing private" } } },
			{ name = "copies", data_type = { discriminator = "optional", value_type = { discriminator = "text", sensitivity = "nothing private" } } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.search.Search"] = { discriminator = "record",
		fields = {
			{ name = "sources", data_type = { discriminator = "list", element_type = { discriminator = "text", sensitivity = "nothing private" } } },
		},
		functions = {
			{ name = "ask", side_effects = "reads", can_destroy_data = false, response_type = "listed", parameter_type = { discriminator = "type", name = "pdog.search.Asked" }, result_type = { discriminator = "part", element_type = { discriminator = "type", name = "pdog.search.Row" } }, is_optional = false },
			{ name = "search_files", side_effects = "reads", can_destroy_data = false, response_type = "listed", parameter_type = { discriminator = "type", name = "pdog.search.Wanted" }, result_type = { discriminator = "part", element_type = { discriminator = "type", name = "pdog.search.Match" } }, is_optional = false },
		},
		key_field_name = nil, extended_type_names = {  } },
} --: is(own_types, type_descriptions.TypeDescriptions)

return type_descriptions.merge(own_types, {  })
