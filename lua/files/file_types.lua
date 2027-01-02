-- From lua/files/file.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local type_descriptions = require("web.type_descriptions")
local property_types = require("search.property_types")

local own_types = {
	["files.file.ExpectedContentSize"] = { discriminator = "record",
		fields = {
			{ name = "size_bytes", data_type = { discriminator = "optional", value_type = { discriminator = "number" } } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["files.file.Range"] = { discriminator = "record",
		fields = {
			{ name = "from_byte", data_type = { discriminator = "number" } },
			{ name = "byte_count", data_type = { discriminator = "number" } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["files.file.FileContentWriter"] = { discriminator = "record",
		fields = {},
		functions = {
			{ name = "write", side_effects = "changes", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "text", sensitivity = "content" }, result_type = { discriminator = "nothing" }, is_optional = false },
			{ name = "finish", side_effects = "changes", can_destroy_data = false, response_type = "called", parameter_type = nil, result_type = { discriminator = "type", name = "files.file.File" }, is_optional = false },
			{ name = "cancel", side_effects = "changes", can_destroy_data = false, response_type = "called", parameter_type = nil, result_type = { discriminator = "nothing" }, is_optional = false },
		},
		key_field_name = nil, extended_type_names = {  } },
	["files.file.File"] = { discriminator = "record",
		fields = {
			{ name = "size_bytes", data_type = { discriminator = "optional", value_type = { discriminator = "number" } } },
			{ name = "changed_at_unix_seconds", data_type = { discriminator = "optional", value_type = { discriminator = "number" } } },
			{ name = "version", data_type = { discriminator = "optional", value_type = { discriminator = "text", sensitivity = "nothing private" } } },
			{ name = "is_program", data_type = { discriminator = "optional", value_type = { discriminator = "yes or no" } } },
			{ name = "unpacked_bytes_before_start", data_type = { discriminator = "optional", value_type = { discriminator = "number" } } },
			{ name = "data_losses_on_change", data_type = { discriminator = "list", element_type = { discriminator = "loss" } } },
			{ name = "is_size_needed_first", data_type = { discriminator = "optional", value_type = { discriminator = "yes or no" } } },
		},
		functions = {
			{ name = "read", side_effects = "reads", can_destroy_data = false, response_type = "called", parameter_type = nil, result_type = { discriminator = "text", sensitivity = "content" }, is_optional = false },
			{ name = "read_part", side_effects = "reads", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "files.file.Range" }, result_type = { discriminator = "text", sensitivity = "content" }, is_optional = false },
			{ name = "replace", side_effects = "can repeat", can_destroy_data = true, response_type = "called", parameter_type = { discriminator = "text", sensitivity = "content" }, result_type = { discriminator = "type", name = "files.file.File" }, is_optional = true },
			{ name = "replace_in_chunks", side_effects = "changes", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "files.file.ExpectedContentSize" }, result_type = { discriminator = "type", name = "files.file.FileContentWriter" }, is_optional = true },
			{ name = "set_is_program", side_effects = "can repeat", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "yes or no" }, result_type = { discriminator = "type", name = "files.file.File" }, is_optional = true },
			{ name = "set_changed_at", side_effects = "can repeat", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "number" }, result_type = { discriminator = "type", name = "files.file.File" }, is_optional = true },
			{ name = "delete_everywhere", side_effects = "can repeat", can_destroy_data = true, response_type = "called", parameter_type = nil, result_type = { discriminator = "nothing" }, is_optional = true },
			{ name = "list_properties", side_effects = "reads", can_destroy_data = false, response_type = "called", parameter_type = nil, result_type = { discriminator = "list", element_type = { discriminator = "type", name = "search.property.Property" } }, is_optional = true },
			{ name = "list_conversion_data_losses", side_effects = "reads", can_destroy_data = false, response_type = "called", parameter_type = nil, result_type = { discriminator = "list", element_type = { discriminator = "loss" } }, is_optional = true },
			{ name = "set_property", side_effects = "can repeat", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "search.property.Property" }, result_type = { discriminator = "nothing" }, is_optional = true },
			{ name = "add_another_property", side_effects = "can repeat", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "search.property.Property" }, result_type = { discriminator = "nothing" }, is_optional = true },
			{ name = "remove_property", side_effects = "can repeat", can_destroy_data = true, response_type = "called", parameter_type = { discriminator = "type", name = "search.property.Property" }, result_type = { discriminator = "nothing" }, is_optional = true },
		},
		key_field_name = nil, extended_type_names = {  } },
} --: is(own_types, type_descriptions.TypeDescriptions)

return type_descriptions.merge(own_types, { property_types })
