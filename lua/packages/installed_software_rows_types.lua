-- From lua/packages/installed_software_rows.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local type_descriptions = require("web.type_descriptions")
local property_types = require("search.property_types")

local own_types = {
	["packages.installed_software_rows.SoftwareReference"] = { discriminator = "record",
		fields = {
			{ name = "software_row_key", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "software_name", data_type = { discriminator = "text", sensitivity = "nothing private" } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["packages.installed_software_rows.RunningProcessReference"] = { discriminator = "record",
		fields = {
			{ name = "process_row_key", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "running_process_name", data_type = { discriminator = "text", sensitivity = "nothing private" } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["packages.installed_software_rows.ChangeRequirement"] = { discriminator = "record",
		fields = {
			{ name = "needs_administrator_rights", data_type = { discriminator = "yes or no" } },
			{ name = "edited_declaration_name", data_type = { discriminator = "optional", value_type = { discriminator = "text", sensitivity = "nothing private" } } },
			{ name = "needed_restart", data_type = { discriminator = "optional", value_type = { discriminator = "text", sensitivity = "nothing private" } } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["packages.installed_software_rows.SoftwareChangeRequirements"] = { discriminator = "record",
		fields = {
			{ name = "installation_requirement", data_type = { discriminator = "optional", value_type = { discriminator = "type", name = "packages.installed_software_rows.ChangeRequirement" } } },
			{ name = "removal_requirement", data_type = { discriminator = "optional", value_type = { discriminator = "type", name = "packages.installed_software_rows.ChangeRequirement" } } },
			{ name = "update_requirement", data_type = { discriminator = "optional", value_type = { discriminator = "type", name = "packages.installed_software_rows.ChangeRequirement" } } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["packages.installed_software_rows.InstalledSoftwareRow"] = { discriminator = "record",
		fields = {
			{ name = "key", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "name", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "properties", data_type = { discriminator = "list", element_type = { discriminator = "type", name = "search.property.Property" } } },
			{ name = "installed_file_paths", data_type = { discriminator = "list", element_type = { discriminator = "text", sensitivity = "nothing private" } } },
			{ name = "required_software", data_type = { discriminator = "list", element_type = { discriminator = "type", name = "packages.installed_software_rows.SoftwareReference" } } },
			{ name = "dependent_software", data_type = { discriminator = "list", element_type = { discriminator = "type", name = "packages.installed_software_rows.SoftwareReference" } } },
			{ name = "running_processes", data_type = { discriminator = "list", element_type = { discriminator = "type", name = "packages.installed_software_rows.RunningProcessReference" } } },
			{ name = "software_change_requirements", data_type = { discriminator = "optional", value_type = { discriminator = "type", name = "packages.installed_software_rows.SoftwareChangeRequirements" } } },
		},
		functions = {},
		key_field_name = "key", extended_type_names = {  } },
	["packages.installed_software_rows.InstalledSoftwareChanges"] = { discriminator = "record",
		fields = {
			{ name = "changed_rows", data_type = { discriminator = "list", element_type = { discriminator = "type", name = "packages.installed_software_rows.InstalledSoftwareRow" } } },
			{ name = "removed_keys", data_type = { discriminator = "list", element_type = { discriminator = "text", sensitivity = "nothing private" } } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["packages.installed_software_rows.InstalledSoftwareListing"] = { discriminator = "record",
		fields = {},
		functions = {
			{ name = "list", side_effects = "reads", can_destroy_data = false, response_type = "listed", parameter_type = nil, result_type = { discriminator = "part", element_type = { discriminator = "type", name = "packages.installed_software_rows.InstalledSoftwareRow" } }, is_optional = false },
			{ name = "find_row_by_key", side_effects = "reads", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "text", sensitivity = "nothing private" }, result_type = { discriminator = "optional", value_type = { discriminator = "type", name = "packages.installed_software_rows.InstalledSoftwareRow" } }, is_optional = false },
			{ name = "subscribe_to_changes", side_effects = "reads", can_destroy_data = false, response_type = "followed", parameter_type = nil, result_type = { discriminator = "type", name = "packages.installed_software_rows.InstalledSoftwareChanges" }, is_optional = true },
		},
		key_field_name = nil, extended_type_names = {  } },
	["packages.installed_software_rows.InstalledSoftwareListingDependency"] = { discriminator = "record",
		fields = {
			{ name = "installed_software_listing", data_type = { discriminator = "type", name = "packages.installed_software_rows.InstalledSoftwareListing" } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
} --: is(own_types, type_descriptions.TypeDescriptions)

return type_descriptions.merge(own_types, { property_types })
