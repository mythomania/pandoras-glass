-- From lua/files/file.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local described = require("web.described")
local property_types = require("finding.property_types")

local own = {
	["files.file.Coming"] = { is = "record",
		fields = {
			{ name = "size_bytes", kind = { is = "optional", of = { is = "number" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["files.file.Range"] = { is = "record",
		fields = {
			{ name = "from_byte", kind = { is = "number" } },
			{ name = "count_bytes", kind = { is = "number" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["files.file.Writing"] = { is = "record",
		fields = {},
		functions = {
			{ name = "write", does = "changes", destroys = false, way = "called", takes = { is = "text", holds = "content" }, gives = { is = "nothing" }, is_optional = false },
			{ name = "finish", does = "changes", destroys = false, way = "called", takes = nil, gives = { is = "type", name = "files.file.File" }, is_optional = false },
			{ name = "give_up", does = "changes", destroys = false, way = "called", takes = nil, gives = { is = "nothing" }, is_optional = false },
		},
		key = nil, counts_as = {  } },
	["files.file.File"] = { is = "record",
		fields = {
			{ name = "size_bytes", kind = { is = "optional", of = { is = "number" } } },
			{ name = "changed_at_unix_seconds", kind = { is = "optional", of = { is = "number" } } },
			{ name = "version", kind = { is = "optional", of = { is = "text", holds = "nothing private" } } },
			{ name = "is_program", kind = { is = "optional", of = { is = "yes or no" } } },
			{ name = "unpacks_before_bytes", kind = { is = "optional", of = { is = "number" } } },
			{ name = "loses_if_changed", kind = { is = "list", of = { is = "loss" } } },
			{ name = "is_size_needed_first", kind = { is = "optional", of = { is = "yes or no" } } },
		},
		functions = {
			{ name = "read", does = "reads", destroys = false, way = "called", takes = nil, gives = { is = "text", holds = "content" }, is_optional = false },
			{ name = "read_part", does = "reads", destroys = false, way = "called", takes = { is = "type", name = "files.file.Range" }, gives = { is = "text", holds = "content" }, is_optional = false },
			{ name = "replace", does = "can repeat", destroys = true, way = "called", takes = { is = "text", holds = "content" }, gives = { is = "type", name = "files.file.File" }, is_optional = true },
			{ name = "replace_in_pieces", does = "changes", destroys = false, way = "called", takes = { is = "type", name = "files.file.Coming" }, gives = { is = "type", name = "files.file.Writing" }, is_optional = true },
			{ name = "set_is_program", does = "can repeat", destroys = false, way = "called", takes = { is = "yes or no" }, gives = { is = "type", name = "files.file.File" }, is_optional = true },
			{ name = "set_changed_at", does = "can repeat", destroys = false, way = "called", takes = { is = "number" }, gives = { is = "type", name = "files.file.File" }, is_optional = true },
			{ name = "delete_everywhere", does = "can repeat", destroys = true, way = "called", takes = nil, gives = { is = "nothing" }, is_optional = true },
			{ name = "list_properties", does = "reads", destroys = false, way = "called", takes = nil, gives = { is = "list", of = { is = "type", name = "finding.property.Property" } }, is_optional = true },
			{ name = "set_property", does = "can repeat", destroys = false, way = "called", takes = { is = "type", name = "finding.property.Property" }, gives = { is = "nothing" }, is_optional = true },
			{ name = "add_another_property", does = "can repeat", destroys = false, way = "called", takes = { is = "type", name = "finding.property.Property" }, gives = { is = "nothing" }, is_optional = true },
			{ name = "remove_property", does = "can repeat", destroys = true, way = "called", takes = { is = "type", name = "finding.property.Property" }, gives = { is = "nothing" }, is_optional = true },
		},
		key = nil, counts_as = {  } },
} --: is(own, described.Types)

return described.with(own, { property_types })
