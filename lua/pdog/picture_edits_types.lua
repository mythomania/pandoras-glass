-- From lua/pdog/picture_edits.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local described = require("web.described")
local board_types = require("boards.board_types")
local file_types = require("files.file_types")
local folder_types = require("folders.folder_types")

local own = {
	["pdog.picture_edits.Area"] = { is = "record",
		fields = {
			{ name = "x", data_type = { is = "number" } },
			{ name = "y", data_type = { is = "number" } },
			{ name = "width", data_type = { is = "number" } },
			{ name = "height", data_type = { is = "number" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.picture_edits.Jpeg"] = { is = "record",
		fields = {
			{ name = "exif_orientation", data_type = { is = "number" } },
			{ name = "width", data_type = { is = "number" } },
			{ name = "height", data_type = { is = "number" } },
			{ name = "step_x", data_type = { is = "number" } },
			{ name = "step_y", data_type = { is = "number" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.picture_edits.ImageFormatInfo"] = { is = "record",
		fields = {
			{ name = "is_png", data_type = { is = "yes or no" } },
			{ name = "is_jpeg", data_type = { is = "yes or no" } },
			{ name = "formats", data_type = { is = "optional", value_type = { is = "list", element_type = { is = "text", sensitivity = "nothing private" } } } },
			{ name = "jpeg", data_type = { is = "optional", value_type = { is = "type", name = "pdog.picture_edits.Jpeg" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.picture_edits.Wanted"] = { is = "record",
		fields = {
			{ name = "file", data_type = { is = "type", name = "files.file.File" } },
			{ name = "crop_rectangle", data_type = { is = "optional", value_type = { is = "type", name = "pdog.picture_edits.Area" } } },
			{ name = "should_remove_metadata", data_type = { is = "yes or no" } },
			{ name = "is_png", data_type = { is = "yes or no" } },
			{ name = "is_jpeg", data_type = { is = "optional", value_type = { is = "yes or no" } } },
			{ name = "format", data_type = { is = "optional", value_type = { is = "text", sensitivity = "nothing private" } } },
			{ name = "quality_preset", data_type = { is = "optional", value_type = { is = "text", sensitivity = "nothing private" } } },
			{ name = "most_bytes", data_type = { is = "optional", value_type = { is = "number" } } },
			{ name = "number", data_type = { is = "optional", value_type = { is = "number" } } },
			{ name = "enlarged_by", data_type = { is = "optional", value_type = { is = "number" } } },
			{ name = "shapes", data_type = { is = "optional", value_type = { is = "list", element_type = { is = "type", name = "boards.board.Item" } } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.picture_edits.Made"] = { is = "record",
		fields = {
			{ name = "id", data_type = { is = "text", sensitivity = "nothing private" } },
			{ name = "is_png", data_type = { is = "yes or no" } },
			{ name = "format", data_type = { is = "optional", value_type = { is = "text", sensitivity = "nothing private" } } },
			{ name = "message", data_type = { is = "optional", value_type = { is = "text", sensitivity = "nothing private" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.picture_edits.ToAdd"] = { is = "record",
		fields = {
			{ name = "id", data_type = { is = "text", sensitivity = "nothing private" } },
			{ name = "folder", data_type = { is = "type", name = "folders.folder.Folder" } },
			{ name = "name", data_type = { is = "text", sensitivity = "nothing private" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.picture_edits.ToReplace"] = { is = "record",
		fields = {
			{ name = "id", data_type = { is = "text", sensitivity = "nothing private" } },
			{ name = "file", data_type = { is = "type", name = "files.file.File" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.picture_edits.Before"] = { is = "record",
		fields = {
			{ name = "id", data_type = { is = "text", sensitivity = "nothing private" } },
			{ name = "is_in_trash", data_type = { is = "yes or no" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.picture_edits.PictureEdits"] = { is = "record",
		fields = {},
		functions = {
			{ name = "read_format_info", side_effects = "reads", destroys = false, response_type = "called", parameter_type = { is = "type", name = "files.file.File" }, result_type = { is = "type", name = "pdog.picture_edits.ImageFormatInfo" }, is_optional = false },
			{ name = "create_edited_image", side_effects = "changes", destroys = false, response_type = "called", parameter_type = { is = "type", name = "pdog.picture_edits.Wanted" }, result_type = { is = "type", name = "pdog.picture_edits.Made" }, is_optional = false },
			{ name = "read", side_effects = "reads", destroys = false, response_type = "called", parameter_type = { is = "text", sensitivity = "nothing private" }, result_type = { is = "text", sensitivity = "content" }, is_optional = false },
			{ name = "save_as_new_file", side_effects = "changes", destroys = false, response_type = "called", parameter_type = { is = "type", name = "pdog.picture_edits.ToAdd" }, result_type = { is = "nothing" }, is_optional = false },
			{ name = "replace", side_effects = "changes", destroys = false, response_type = "called", parameter_type = { is = "type", name = "pdog.picture_edits.ToReplace" }, result_type = { is = "type", name = "pdog.picture_edits.Before" }, is_optional = false },
		},
		key = nil, counts_as = {  } },
} --: is(own, described.Types)

return described.merge(own, { board_types, file_types, folder_types })
