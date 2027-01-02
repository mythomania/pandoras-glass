-- The location for a new item: a folder and a name in it. Actions such as "Save as…" have a parameter of this type (docs/capture.md).
-- Whatever handles the request shows folders and a field, into which a name or a path can be typed. Save dialogs that other programs
-- request from the desktop are to use it too.
local actions = require("actions.action")
local json = require("web.json")
local argument_validation = require("web.json_validation")

local M = {}

M.VALUE_TYPE = "place"

-- new_item_typed_path, new_item_typed_in_folder_address: what a person typed, and the folder that was shown, so that it can be corrected there.
-- replaced_file_address: the person agreed that this file goes to the trash and that the new item gets its name. nil: nothing is replaced.
--: NewItemLocation = { new_item_folder_address = String, new_item_file_name = String, new_item_typed_path = Optional(String), new_item_typed_in_folder_address = Optional(String), replaced_file_address = Optional(String) }
--: is_data_type(NewItemLocation)

-- Returns the argument for the action.
function M.json_from_location(location)
	--: is(location, NewItemLocation)
	--: returns(json.Json)
	local fields = { folder = location.new_item_folder_address, name = location.new_item_file_name } --: is(fields, Map(String, json.Json))
	local typed_path, typed_in_folder_address, replaced_file_address = location.new_item_typed_path, location.new_item_typed_in_folder_address, location.replaced_file_address
	if typed_path then fields.typed = typed_path end
	if typed_in_folder_address then fields.typed_in = typed_in_folder_address end
	if replaced_file_address then fields.replaced = replaced_file_address end
	return { discriminator = "object", fields = fields }
end

-- Returns the action parameter `to`. get_initial_name(arguments): Returns the name to propose. complete_typed_name(name, arguments):
-- as ActionParameter's complete_typed_text.
function M.create_parameter(get_initial_name, complete_typed_name)
	--: is(get_initial_name, Function({ actions.ActionArguments }, { String }))
	--: is(complete_typed_name, Optional(Function({ String, actions.ActionArguments }, { String })))
	--: returns(actions.ActionParameter)
	return { name = "to", value_type = M.VALUE_TYPE, label = "Save as", get_initial_text = get_initial_name, complete_typed_text = complete_typed_name }
end

-- Returns the location, or nil and why the value isn't valid. The file name is never empty and contains no "/".
function M.location_from_json(value)
	--: is(value, Optional(json.Json))
	--: returns(NewItemLocation, Nil)
	--: returns(Nil, String)
	local is_object, fields = pcall(function() return argument_validation.expect_fields(value) end)
	if not is_object or type(fields) ~= "table" then return nil, "The location isn't a folder and a name." end
	local location_fields = fields --: is(location_fields, Map(String, json.Json))
	local folder_address, name, typed_path, typed_in_folder_address, replaced_file_address = location_fields.folder, location_fields.name, location_fields.typed, location_fields.typed_in, location_fields.replaced
	if type(folder_address) ~= "string" then return nil, "The location has no folder." end
	if type(name) ~= "string" or name == "" then return nil, "The location has no file name." end
	if name:find("/", 1, true) then return nil, "The file name “" .. name .. "” contains “/”." end
	return { new_item_folder_address = folder_address, new_item_file_name = name, new_item_typed_path = type(typed_path) == "string" and typed_path or nil, new_item_typed_in_folder_address = type(typed_in_folder_address) == "string" and typed_in_folder_address or nil,
		replaced_file_address = type(replaced_file_address) == "string" and replaced_file_address or nil }, nil
end

return M
