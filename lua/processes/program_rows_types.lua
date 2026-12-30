-- From lua/processes/program_rows.lua. Made by lua/web/carried_from_annotations/write_codecs.lua: don't change it here.
local described = require("web.type_descriptions")
local property_types = require("search.property_types")

local own = {
	["processes.program_rows.Row"] = { discriminator = "record",
		fields = {
			{ name = "key", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "name", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "properties", data_type = { discriminator = "list", element_type = { discriminator = "type", name = "search.property.Property" } } },
		},
		functions = {
			{ name = "pause", side_effects = "can repeat", can_destroy_data = false, response_type = "called", parameter_type = nil, result_type = { discriminator = "nothing" }, is_optional = true },
			{ name = "go_on", side_effects = "can repeat", can_destroy_data = false, response_type = "called", parameter_type = nil, result_type = { discriminator = "nothing" }, is_optional = true },
			{ name = "ask_to_end", side_effects = "can repeat", can_destroy_data = false, response_type = "called", parameter_type = nil, result_type = { discriminator = "nothing" }, is_optional = false },
			{ name = "end_now", side_effects = "can repeat", can_destroy_data = true, response_type = "called", parameter_type = nil, result_type = { discriminator = "nothing" }, is_optional = false },
		},
		key = "key", extended_type_names = {  } },
	["processes.program_rows.Changes"] = { discriminator = "record",
		fields = {
			{ name = "rows", data_type = { discriminator = "list", element_type = { discriminator = "type", name = "processes.program_rows.Row" } } },
			{ name = "gone", data_type = { discriminator = "list", element_type = { discriminator = "text", sensitivity = "nothing private" } } },
		},
		functions = {},
		key = nil, extended_type_names = {  } },
	["processes.program_rows.Listing"] = { discriminator = "record",
		fields = {},
		functions = {
			{ name = "list", side_effects = "reads", can_destroy_data = false, response_type = "listed", parameter_type = nil, result_type = { discriminator = "part", element_type = { discriminator = "type", name = "processes.program_rows.Row" } }, is_optional = false },
			{ name = "find_one", side_effects = "reads", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "text", sensitivity = "nothing private" }, result_type = { discriminator = "optional", value_type = { discriminator = "type", name = "processes.program_rows.Row" } }, is_optional = false },
			{ name = "follow_changes", side_effects = "reads", can_destroy_data = false, response_type = "followed", parameter_type = nil, result_type = { discriminator = "type", name = "processes.program_rows.Changes" }, is_optional = true },
		},
		key = nil, extended_type_names = {  } },
} --: is(own, described.TypeDescriptions)

return described.merge(own, { property_types })
