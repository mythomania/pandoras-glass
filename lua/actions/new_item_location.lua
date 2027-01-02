-- The location for a new item: a folder and a name in it. Actions such as "Save as…" have a parameter of this type (docs/capture.md).
-- Whatever handles the request shows folders and a field, into which a name or a path can be typed. Save dialogs that other programs
-- request from the desktop are to use it too.
local actions = require("actions.action")
local json = require("web.json")
local argument_validation = require("web.json_validation")

local M = {}

M.VALUE_TYPE = "place"

-- Returns the argument for the action. folder_address: The address of the folder.
function M.json_from_location(folder_address, name)
	--: is(folder_address, String); is(name, String)
	--: returns(json.Json)
	return { discriminator = "object", fields = { folder = folder_address, name = name } }
end

-- Returns the action parameter `to`. get_initial_name(arguments): Returns the name to propose. add_missing_file_extension(name,
-- arguments): Returns the name that the action saves a typed name as, so that the person sees it before confirming; nil: the typed name.
function M.create_parameter(get_initial_name, add_missing_file_extension)
	--: is(get_initial_name, Function({ actions.ActionArguments }, { String }))
	--: is(add_missing_file_extension, Optional(Function({ String, actions.ActionArguments }, { String })))
	--: returns(actions.ActionParameter)
	return { name = "to", value_type = M.VALUE_TYPE, label = "Save as", get_initial_text = get_initial_name, add_missing_file_extension = add_missing_file_extension }
end

-- Returns the folder's address and the name, or why the value isn't valid. The name is never empty and contains no "/".
function M.location_from_json(value)
	--: is(value, Optional(json.Json))
	--: returns(String, String, Nil)
	--: returns(Nil, Nil, String)
	local is_object, fields = pcall(function() return argument_validation.expect_fields(value) end)
	if not is_object then return nil, nil, "The location isn't a folder and a name." end
	local folder_address, name = fields.folder, fields.name
	if type(folder_address) ~= "string" then return nil, nil, "The location has no folder." end
	if type(name) ~= "string" or name == "" then return nil, nil, "The location has no file name." end
	if name:find("/", 1, true) then return nil, nil, "The file name “" .. name .. "” contains “/”." end
	return folder_address, name, nil
end

return M
