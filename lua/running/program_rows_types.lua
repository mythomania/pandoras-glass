-- From lua/running/program_rows.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local described = require("web.described")
local property_types = require("finding.property_types")

local own = {
	["running.program_rows.Row"] = { is = "record",
		fields = {
			{ name = "key", kind = { is = "text", holds = "nothing private" } },
			{ name = "name", kind = { is = "text", holds = "nothing private" } },
			{ name = "properties", kind = { is = "list", of = { is = "type", name = "finding.property.Property" } } },
		},
		functions = {
			{ name = "pause", does = "can repeat", destroys = false, way = "called", takes = nil, gives = { is = "nothing" }, is_optional = true },
			{ name = "go_on", does = "can repeat", destroys = false, way = "called", takes = nil, gives = { is = "nothing" }, is_optional = true },
			{ name = "ask_to_end", does = "can repeat", destroys = false, way = "called", takes = nil, gives = { is = "nothing" }, is_optional = false },
			{ name = "end_now", does = "can repeat", destroys = true, way = "called", takes = nil, gives = { is = "nothing" }, is_optional = false },
		},
		key = "key", counts_as = {  } },
	["running.program_rows.Changes"] = { is = "record",
		fields = {
			{ name = "rows", kind = { is = "list", of = { is = "type", name = "running.program_rows.Row" } } },
			{ name = "gone", kind = { is = "list", of = { is = "text", holds = "nothing private" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["running.program_rows.Listing"] = { is = "record",
		fields = {},
		functions = {
			{ name = "list", does = "reads", destroys = false, way = "listed", takes = nil, gives = { is = "part", of = { is = "type", name = "running.program_rows.Row" } }, is_optional = false },
			{ name = "find_one", does = "reads", destroys = false, way = "called", takes = { is = "text", holds = "nothing private" }, gives = { is = "optional", of = { is = "type", name = "running.program_rows.Row" } }, is_optional = false },
			{ name = "follow_changes", does = "reads", destroys = false, way = "followed", takes = nil, gives = { is = "type", name = "running.program_rows.Changes" }, is_optional = true },
		},
		key = nil, counts_as = {  } },
} --: is(own, described.Types)

return described.with(own, { property_types })
