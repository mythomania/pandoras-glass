-- Takes apart a path that was typed into a save prompt (docs/capture.md). It only looks at the text.
--
-- A typed path is absolute, starts with "~/" for the home folder, or else is relative to the folder that the prompt is shown in.
-- "." is left out, and ".." takes away the name before it; a ".." that has none before it stays.

local text_operations = require("unicode.text_operations")

local M = {}

-- path_start_folder: what folder_names start at.
--: ParsedSavePath = { path_start_folder = OneOf("home folder", "root folder", "shown folder"), typed_folder_names = List(String), typed_file_name = String }
--: is_data_type(ParsedSavePath)

-- Returns the parts, or nil and why it names no file.
function M.parse_typed_save_path(typed_path)
	--: is(typed_path, String)
	--: returns(Optional(ParsedSavePath), String)
	local path = typed_path:match("^%s*(.-)%s*$") or ""
	if path == "" then return nil, "Type a file name." end
	local folder_part, name = path:match("^(.*/)([^/]*)$")
	if not folder_part or not name then folder_part, name = "", path end
	if name == "" or name == "." or name == ".." or path == "~" then return nil, "“" .. path .. "” is a folder. Add a file name after it." end
	local path_start_folder = "shown folder" --: is(path_start_folder, OneOf("home folder", "root folder", "shown folder"))
	local below_home_folder = text_operations.strip_prefix(folder_part, "~/")
	if below_home_folder then path_start_folder, folder_part = "home folder", below_home_folder
	elseif text_operations.starts_with(folder_part, "/") then path_start_folder = "root folder" end
	local folder_names = {} --: is(folder_names, List(String))
	for folder_name in folder_part:gmatch("[^/]+") do
		if folder_name == ".." and #folder_names > 0 and folder_names[#folder_names] ~= ".." then folder_names[#folder_names] = nil
		elseif folder_name ~= "." then folder_names[#folder_names + 1] = folder_name end
	end
	return { path_start_folder = path_start_folder, typed_folder_names = folder_names, typed_file_name = name }, ""
end

return M
