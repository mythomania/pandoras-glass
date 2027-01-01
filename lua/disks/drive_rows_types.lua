-- From lua/disks/drive_rows.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local type_descriptions = require("web.type_descriptions")
local property_types = require("search.property_types")

local own_types = {
	["disks.drive_rows.Row"] = { discriminator = "record",
		fields = {
			{ name = "key", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "name", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "properties", data_type = { discriminator = "list", element_type = { discriminator = "type", name = "search.property.Property" } } },
		},
		functions = {
			{ name = "open_place", side_effects = "changes", can_destroy_data = false, response_type = "called", parameter_type = nil, result_type = { discriminator = "text", sensitivity = "nothing private" }, is_optional = true },
			{ name = "unlock_place", side_effects = "changes", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "text", sensitivity = "a password" }, result_type = { discriminator = "nothing" }, is_optional = true },
			{ name = "mount_drive", side_effects = "can repeat", can_destroy_data = false, response_type = "called", parameter_type = nil, result_type = { discriminator = "nothing" }, is_optional = true },
			{ name = "unmount_drive", side_effects = "can repeat", can_destroy_data = false, response_type = "called", parameter_type = nil, result_type = { discriminator = "nothing" }, is_optional = true },
			{ name = "eject_drive", side_effects = "can repeat", can_destroy_data = false, response_type = "called", parameter_type = nil, result_type = { discriminator = "nothing" }, is_optional = true },
		},
		key_field_name = "key", extended_type_names = {  } },
	["disks.drive_rows.ListChanges"] = { discriminator = "record",
		fields = {
			{ name = "changed_rows", data_type = { discriminator = "list", element_type = { discriminator = "type", name = "disks.drive_rows.Row" } } },
			{ name = "removed_keys", data_type = { discriminator = "list", element_type = { discriminator = "text", sensitivity = "nothing private" } } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["disks.drive_rows.Listing"] = { discriminator = "record",
		fields = {},
		functions = {
			{ name = "list", side_effects = "reads", can_destroy_data = false, response_type = "listed", parameter_type = nil, result_type = { discriminator = "part", element_type = { discriminator = "type", name = "disks.drive_rows.Row" } }, is_optional = false },
			{ name = "find_row_by_key", side_effects = "reads", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "text", sensitivity = "nothing private" }, result_type = { discriminator = "optional", value_type = { discriminator = "type", name = "disks.drive_rows.Row" } }, is_optional = false },
			{ name = "subscribe_to_changes", side_effects = "reads", can_destroy_data = false, response_type = "followed", parameter_type = nil, result_type = { discriminator = "type", name = "disks.drive_rows.ListChanges" }, is_optional = true },
		},
		key_field_name = nil, extended_type_names = {  } },
} --: is(own_types, type_descriptions.TypeDescriptions)

return type_descriptions.merge(own_types, { property_types })
