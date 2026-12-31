-- The location for a new item: a folder and a name in it. Actions such as "Save as…" have a parameter of this type (docs/capture.md).
-- Whatever handles the request shows folders and a field for the name. Save dialogs that other programs request from the desktop use it
-- too.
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

-- Returns the action parameter `to`. get_initial_name(arguments): Returns the name to propose.
function M.create_parameter(get_initial_name)
	--: is(get_initial_name, Function({ actions.ActionArguments }, { String }))
	--: returns(actions.ActionParameter)
	return { name = "to", value_type = M.VALUE_TYPE, label = "Save as", get_initial_text = get_initial_name }
end

-- Returns the folder's address and the name, or nil if the value isn't valid. The name is never empty and contains no "/".
function M.location_from_json(value)
	--: is(value, Optional(json.Json))
	--: returns(Optional(String), Optional(String))
	local fields = argument_validation.expect_fields(value)
	local folder_address, name = fields.folder, fields.name
	if type(folder_address) ~= "string" or type(name) ~= "string" or name == "" or name:find("/", 1, true) then return nil, nil end
	return folder_address, name
end

return M
