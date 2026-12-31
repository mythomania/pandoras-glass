-- From lua/pdog/board_views.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local type_descriptions = require("web.type_descriptions")
local board_types = require("boards.board_types")
local file_types = require("files.file_types")

local own_types = {
	["pdog.board_views.What"] = { discriminator = "record",
		fields = {
			{ name = "file", data_type = { discriminator = "type", name = "files.file.File" } },
			{ name = "text", data_type = { discriminator = "optional", value_type = { discriminator = "text", sensitivity = "content" } } },
			{ name = "format", data_type = { discriminator = "text", sensitivity = "nothing private" } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.board_views.ToChange"] = { discriminator = "record",
		fields = {
			{ name = "file", data_type = { discriminator = "type", name = "files.file.File" } },
			{ name = "format", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "edits", data_type = { discriminator = "list", element_type = { discriminator = "type", name = "boards.board.Edit" } } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.board_views.Changed"] = { discriminator = "record",
		fields = {
			{ name = "content", data_type = { discriminator = "text", sensitivity = "content" } },
			{ name = "unfit", data_type = { discriminator = "list", element_type = { discriminator = "type", name = "boards.board.Edit" } } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.board_views.BoardViews"] = { discriminator = "record",
		fields = {},
		functions = {
			{ name = "change", side_effects = "reads", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "pdog.board_views.ToChange" }, result_type = { discriminator = "type", name = "pdog.board_views.Changed" }, is_optional = false },
			{ name = "read", side_effects = "reads", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "pdog.board_views.What" }, result_type = { discriminator = "text", sensitivity = "content" }, is_optional = false },
		},
		key_field_name = nil, extended_type_names = {  } },
} --: is(own_types, type_descriptions.TypeDescriptions)

return type_descriptions.merge(own_types, { board_types, file_types })
