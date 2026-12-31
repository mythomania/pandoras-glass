-- From lua/pdog/remote_image_edits.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local type_descriptions = require("web.type_descriptions")
local board_types = require("boards.board_types")
local file_types = require("files.file_types")
local folder_types = require("folders.folder_types")

local own_types = {
	["pdog.remote_image_edits.Area"] = { discriminator = "record",
		fields = {
			{ name = "x", data_type = { discriminator = "number" } },
			{ name = "y", data_type = { discriminator = "number" } },
			{ name = "width", data_type = { discriminator = "number" } },
			{ name = "height", data_type = { discriminator = "number" } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.remote_image_edits.Jpeg"] = { discriminator = "record",
		fields = {
			{ name = "exif_orientation", data_type = { discriminator = "number" } },
			{ name = "width", data_type = { discriminator = "number" } },
			{ name = "height", data_type = { discriminator = "number" } },
			{ name = "step_x", data_type = { discriminator = "number" } },
			{ name = "step_y", data_type = { discriminator = "number" } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.remote_image_edits.ImageFormatInfo"] = { discriminator = "record",
		fields = {
			{ name = "is_png", data_type = { discriminator = "yes or no" } },
			{ name = "is_jpeg", data_type = { discriminator = "yes or no" } },
			{ name = "formats", data_type = { discriminator = "optional", value_type = { discriminator = "list", element_type = { discriminator = "text", sensitivity = "nothing private" } } } },
			{ name = "jpeg", data_type = { discriminator = "optional", value_type = { discriminator = "type", name = "pdog.remote_image_edits.Jpeg" } } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.remote_image_edits.Wanted"] = { discriminator = "record",
		fields = {
			{ name = "file", data_type = { discriminator = "type", name = "files.file.File" } },
			{ name = "crop_rectangle", data_type = { discriminator = "optional", value_type = { discriminator = "type", name = "pdog.remote_image_edits.Area" } } },
			{ name = "should_remove_metadata", data_type = { discriminator = "yes or no" } },
			{ name = "is_png", data_type = { discriminator = "yes or no" } },
			{ name = "is_jpeg", data_type = { discriminator = "optional", value_type = { discriminator = "yes or no" } } },
			{ name = "format", data_type = { discriminator = "optional", value_type = { discriminator = "text", sensitivity = "nothing private" } } },
			{ name = "quality_preset", data_type = { discriminator = "optional", value_type = { discriminator = "text", sensitivity = "nothing private" } } },
			{ name = "most_bytes", data_type = { discriminator = "optional", value_type = { discriminator = "number" } } },
			{ name = "number", data_type = { discriminator = "optional", value_type = { discriminator = "number" } } },
			{ name = "enlarged_by", data_type = { discriminator = "optional", value_type = { discriminator = "number" } } },
			{ name = "shapes", data_type = { discriminator = "optional", value_type = { discriminator = "list", element_type = { discriminator = "type", name = "boards.board.Item" } } } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.remote_image_edits.Made"] = { discriminator = "record",
		fields = {
			{ name = "id", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "is_png", data_type = { discriminator = "yes or no" } },
			{ name = "format", data_type = { discriminator = "optional", value_type = { discriminator = "text", sensitivity = "nothing private" } } },
			{ name = "message", data_type = { discriminator = "optional", value_type = { discriminator = "text", sensitivity = "nothing private" } } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.remote_image_edits.ToAdd"] = { discriminator = "record",
		fields = {
			{ name = "id", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "folder", data_type = { discriminator = "type", name = "folders.folder.Folder" } },
			{ name = "name", data_type = { discriminator = "text", sensitivity = "nothing private" } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.remote_image_edits.ToReplace"] = { discriminator = "record",
		fields = {
			{ name = "id", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "file", data_type = { discriminator = "type", name = "files.file.File" } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.remote_image_edits.Before"] = { discriminator = "record",
		fields = {
			{ name = "id", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "is_in_trash", data_type = { discriminator = "yes or no" } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["pdog.remote_image_edits.PictureEdits"] = { discriminator = "record",
		fields = {},
		functions = {
			{ name = "read_format_info", side_effects = "reads", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "files.file.File" }, result_type = { discriminator = "type", name = "pdog.remote_image_edits.ImageFormatInfo" }, is_optional = false },
			{ name = "create_edited_image", side_effects = "changes", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "pdog.remote_image_edits.Wanted" }, result_type = { discriminator = "type", name = "pdog.remote_image_edits.Made" }, is_optional = false },
			{ name = "read", side_effects = "reads", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "text", sensitivity = "nothing private" }, result_type = { discriminator = "text", sensitivity = "content" }, is_optional = false },
			{ name = "save_as_new_file", side_effects = "changes", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "pdog.remote_image_edits.ToAdd" }, result_type = { discriminator = "nothing" }, is_optional = false },
			{ name = "replace", side_effects = "changes", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "pdog.remote_image_edits.ToReplace" }, result_type = { discriminator = "type", name = "pdog.remote_image_edits.Before" }, is_optional = false },
		},
		key_field_name = nil, extended_type_names = {  } },
} --: is(own_types, type_descriptions.TypeDescriptions)

return type_descriptions.merge(own_types, { board_types, file_types, folder_types })
