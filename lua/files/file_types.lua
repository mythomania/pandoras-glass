-- From lua/files/file.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local described = require("web.described")
local property_types = require("finding.property_types")

local own = {
	["files.file.ExpectedContentSize"] = { is = "record",
		fields = {
			{ name = "size_bytes", data_type = { is = "optional", value_type = { is = "number" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["files.file.Range"] = { is = "record",
		fields = {
			{ name = "from_byte", data_type = { is = "number" } },
			{ name = "count_bytes", data_type = { is = "number" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["files.file.Writing"] = { is = "record",
		fields = {},
		functions = {
			{ name = "write", side_effects = "changes", destroys = false, response_type = "called", parameter_type = { is = "text", sensitivity = "content" }, result_type = { is = "nothing" }, is_optional = false },
			{ name = "finish", side_effects = "changes", destroys = false, response_type = "called", parameter_type = nil, result_type = { is = "type", name = "files.file.File" }, is_optional = false },
			{ name = "cancel", side_effects = "changes", destroys = false, response_type = "called", parameter_type = nil, result_type = { is = "nothing" }, is_optional = false },
		},
		key = nil, counts_as = {  } },
	["files.file.File"] = { is = "record",
		fields = {
			{ name = "size_bytes", data_type = { is = "optional", value_type = { is = "number" } } },
			{ name = "changed_at_unix_seconds", data_type = { is = "optional", value_type = { is = "number" } } },
			{ name = "version", data_type = { is = "optional", value_type = { is = "text", sensitivity = "nothing private" } } },
			{ name = "is_program", data_type = { is = "optional", value_type = { is = "yes or no" } } },
			{ name = "unpacks_before_bytes", data_type = { is = "optional", value_type = { is = "number" } } },
			{ name = "data_losses_on_change", data_type = { is = "list", element_type = { is = "loss" } } },
			{ name = "is_size_needed_first", data_type = { is = "optional", value_type = { is = "yes or no" } } },
		},
		functions = {
			{ name = "read", side_effects = "reads", destroys = false, response_type = "called", parameter_type = nil, result_type = { is = "text", sensitivity = "content" }, is_optional = false },
			{ name = "read_part", side_effects = "reads", destroys = false, response_type = "called", parameter_type = { is = "type", name = "files.file.Range" }, result_type = { is = "text", sensitivity = "content" }, is_optional = false },
			{ name = "replace", side_effects = "can repeat", destroys = true, response_type = "called", parameter_type = { is = "text", sensitivity = "content" }, result_type = { is = "type", name = "files.file.File" }, is_optional = true },
			{ name = "replace_in_pieces", side_effects = "changes", destroys = false, response_type = "called", parameter_type = { is = "type", name = "files.file.ExpectedContentSize" }, result_type = { is = "type", name = "files.file.Writing" }, is_optional = true },
			{ name = "set_is_program", side_effects = "can repeat", destroys = false, response_type = "called", parameter_type = { is = "yes or no" }, result_type = { is = "type", name = "files.file.File" }, is_optional = true },
			{ name = "set_changed_at", side_effects = "can repeat", destroys = false, response_type = "called", parameter_type = { is = "number" }, result_type = { is = "type", name = "files.file.File" }, is_optional = true },
			{ name = "delete_everywhere", side_effects = "can repeat", destroys = true, response_type = "called", parameter_type = nil, result_type = { is = "nothing" }, is_optional = true },
			{ name = "list_properties", side_effects = "reads", destroys = false, response_type = "called", parameter_type = nil, result_type = { is = "list", element_type = { is = "type", name = "finding.property.Property" } }, is_optional = true },
			{ name = "set_property", side_effects = "can repeat", destroys = false, response_type = "called", parameter_type = { is = "type", name = "finding.property.Property" }, result_type = { is = "nothing" }, is_optional = true },
			{ name = "add_another_property", side_effects = "can repeat", destroys = false, response_type = "called", parameter_type = { is = "type", name = "finding.property.Property" }, result_type = { is = "nothing" }, is_optional = true },
			{ name = "remove_property", side_effects = "can repeat", destroys = true, response_type = "called", parameter_type = { is = "type", name = "finding.property.Property" }, result_type = { is = "nothing" }, is_optional = true },
		},
		key = nil, counts_as = {  } },
} --: is(own, described.Types)

return described.merge(own, { property_types })
