-- From lua/software/software_rows.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local described = require("web.described")
local property_types = require("finding.property_types")

local own = {
	["software.software_rows.Row"] = { is = "record",
		fields = {
			{ name = "key", data_type = { is = "text", sensitivity = "nothing private" } },
			{ name = "name", data_type = { is = "text", sensitivity = "nothing private" } },
			{ name = "properties", data_type = { is = "list", element_type = { is = "type", name = "finding.property.Property" } } },
		},
		functions = {},
		key = "key", counts_as = {  } },
	["software.software_rows.Changes"] = { is = "record",
		fields = {
			{ name = "rows", data_type = { is = "list", element_type = { is = "type", name = "software.software_rows.Row" } } },
			{ name = "gone", data_type = { is = "list", element_type = { is = "text", sensitivity = "nothing private" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["software.software_rows.Listing"] = { is = "record",
		fields = {},
		functions = {
			{ name = "list", side_effects = "reads", destroys = false, response_type = "listed", parameter_type = nil, result_type = { is = "part", element_type = { is = "type", name = "software.software_rows.Row" } }, is_optional = false },
			{ name = "find_one", side_effects = "reads", destroys = false, response_type = "called", parameter_type = { is = "text", sensitivity = "nothing private" }, result_type = { is = "optional", value_type = { is = "type", name = "software.software_rows.Row" } }, is_optional = false },
			{ name = "follow_changes", side_effects = "reads", destroys = false, response_type = "followed", parameter_type = nil, result_type = { is = "type", name = "software.software_rows.Changes" }, is_optional = true },
		},
		key = nil, counts_as = {  } },
} --: is(own, described.Types)

return described.merge(own, { property_types })
