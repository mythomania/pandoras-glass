-- From lua/image/tiles.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local type_descriptions = require("web.type_descriptions")
local file_types = require("files.file_types")

local own_types = {
	["image.tiles.TiledImageInfo"] = { discriminator = "record",
		fields = {
			{ name = "width", data_type = { discriminator = "number" } },
			{ name = "height", data_type = { discriminator = "number" } },
			{ name = "frame_count", data_type = { discriminator = "number" } },
			{ name = "has_alpha", data_type = { discriminator = "yes or no" } },
			{ name = "should_display_file", data_type = { discriminator = "yes or no" } },
			{ name = "media_type", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "finest_mipmap_level", data_type = { discriminator = "number" } },
			{ name = "display_warning", data_type = { discriminator = "optional", value_type = { discriminator = "text", sensitivity = "nothing private" } } },
			{ name = "shows_preview", data_type = { discriminator = "yes or no" } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["image.tiles.Tile"] = { discriminator = "record",
		fields = {
			{ name = "mipmap_level", data_type = { discriminator = "number" } },
			{ name = "column", data_type = { discriminator = "number" } },
			{ name = "row", data_type = { discriminator = "number" } },
			{ name = "frame_number", data_type = { discriminator = "number" } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["image.tiles.TileRequest"] = { discriminator = "record",
		fields = {
			{ name = "file", data_type = { discriminator = "type", name = "files.file.File" } },
			{ name = "tile", data_type = { discriminator = "type", name = "image.tiles.Tile" } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["image.tiles.ImageTileReader"] = { discriminator = "record",
		fields = {},
		functions = {
			{ name = "read_info", side_effects = "reads", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "files.file.File" }, result_type = { discriminator = "type", name = "image.tiles.TiledImageInfo" }, is_optional = false },
			{ name = "read_small", side_effects = "reads", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "files.file.File" }, result_type = { discriminator = "text", sensitivity = "content" }, is_optional = false },
			{ name = "read_tile", side_effects = "reads", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "image.tiles.TileRequest" }, result_type = { discriminator = "text", sensitivity = "content" }, is_optional = false },
		},
		key_field_name = nil, extended_type_names = {  } },
} --: is(own_types, type_descriptions.TypeDescriptions)

return type_descriptions.merge(own_types, { file_types })
