-- From lua/schedules/service_rows.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local described = require("web.described")
local property_types = require("finding.property_types")

local own = {
	["schedules.service_rows.Row"] = { is = "record",
		fields = {
			{ name = "key", data_type = { is = "text", sensitivity = "nothing private" } },
			{ name = "name", data_type = { is = "text", sensitivity = "nothing private" } },
			{ name = "properties", data_type = { is = "list", element_type = { is = "type", name = "finding.property.Property" } } },
		},
		functions = {
			{ name = "start_service", side_effects = "can repeat", destroys = false, response_type = "called", parameter_type = nil, result_type = { is = "nothing" }, is_optional = true },
			{ name = "stop_service", side_effects = "can repeat", destroys = false, response_type = "called", parameter_type = nil, result_type = { is = "nothing" }, is_optional = true },
			{ name = "restart_service", side_effects = "changes", destroys = false, response_type = "called", parameter_type = nil, result_type = { is = "nothing" }, is_optional = true },
			{ name = "enable_service", side_effects = "can repeat", destroys = false, response_type = "called", parameter_type = nil, result_type = { is = "nothing" }, is_optional = true },
			{ name = "disable_service", side_effects = "can repeat", destroys = false, response_type = "called", parameter_type = nil, result_type = { is = "nothing" }, is_optional = true },
		},
		key = "key", counts_as = {  } },
	["schedules.service_rows.Changes"] = { is = "record",
		fields = {
			{ name = "rows", data_type = { is = "list", element_type = { is = "type", name = "schedules.service_rows.Row" } } },
			{ name = "gone", data_type = { is = "list", element_type = { is = "text", sensitivity = "nothing private" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["schedules.service_rows.Listing"] = { is = "record",
		fields = {},
		functions = {
			{ name = "list", side_effects = "reads", destroys = false, response_type = "listed", parameter_type = nil, result_type = { is = "part", element_type = { is = "type", name = "schedules.service_rows.Row" } }, is_optional = false },
			{ name = "find_one", side_effects = "reads", destroys = false, response_type = "called", parameter_type = { is = "text", sensitivity = "nothing private" }, result_type = { is = "optional", value_type = { is = "type", name = "schedules.service_rows.Row" } }, is_optional = false },
			{ name = "follow_changes", side_effects = "reads", destroys = false, response_type = "followed", parameter_type = nil, result_type = { is = "type", name = "schedules.service_rows.Changes" }, is_optional = true },
		},
		key = nil, counts_as = {  } },
} --: is(own, described.Types)

return described.merge(own, { property_types })
