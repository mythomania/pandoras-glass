-- From lua/schedules/service_rows.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local type_descriptions = require("web.type_descriptions")
local property_types = require("search.property_types")

local own_types = {
	["schedules.service_rows.Row"] = { discriminator = "record",
		fields = {
			{ name = "key", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "name", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "properties", data_type = { discriminator = "list", element_type = { discriminator = "type", name = "search.property.Property" } } },
		},
		functions = {
			{ name = "start_service", side_effects = "can repeat", can_destroy_data = false, response_type = "called", parameter_type = nil, result_type = { discriminator = "nothing" }, is_optional = true },
			{ name = "stop_service", side_effects = "can repeat", can_destroy_data = false, response_type = "called", parameter_type = nil, result_type = { discriminator = "nothing" }, is_optional = true },
			{ name = "restart_service", side_effects = "changes", can_destroy_data = false, response_type = "called", parameter_type = nil, result_type = { discriminator = "nothing" }, is_optional = true },
			{ name = "enable_service", side_effects = "can repeat", can_destroy_data = false, response_type = "called", parameter_type = nil, result_type = { discriminator = "nothing" }, is_optional = true },
			{ name = "disable_service", side_effects = "can repeat", can_destroy_data = false, response_type = "called", parameter_type = nil, result_type = { discriminator = "nothing" }, is_optional = true },
		},
		key_field_name = "key", extended_type_names = {  } },
	["schedules.service_rows.Changes"] = { discriminator = "record",
		fields = {
			{ name = "changed_rows", data_type = { discriminator = "list", element_type = { discriminator = "type", name = "schedules.service_rows.Row" } } },
			{ name = "removed_keys", data_type = { discriminator = "list", element_type = { discriminator = "text", sensitivity = "nothing private" } } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["schedules.service_rows.Listing"] = { discriminator = "record",
		fields = {},
		functions = {
			{ name = "list", side_effects = "reads", can_destroy_data = false, response_type = "listed", parameter_type = nil, result_type = { discriminator = "part", element_type = { discriminator = "type", name = "schedules.service_rows.Row" } }, is_optional = false },
			{ name = "find_row_by_key", side_effects = "reads", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "text", sensitivity = "nothing private" }, result_type = { discriminator = "optional", value_type = { discriminator = "type", name = "schedules.service_rows.Row" } }, is_optional = false },
			{ name = "subscribe_to_changes", side_effects = "reads", can_destroy_data = false, response_type = "followed", parameter_type = nil, result_type = { discriminator = "type", name = "schedules.service_rows.Changes" }, is_optional = true },
		},
		key_field_name = nil, extended_type_names = {  } },
} --: is(own_types, type_descriptions.TypeDescriptions)

return type_descriptions.merge(own_types, { property_types })
