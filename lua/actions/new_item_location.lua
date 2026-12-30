-- A place for something new: a folder and a name in it. It's what an action asks for with a Param that wants "place" (actions.action), such as "Save as…" (docs/capture.md).
-- Whoever answers shows folders and a field for the name; the same question is what a program gets answered that asks the desktop where to save.
--
--   places.value(folder, name) -> what the action gets. folder: the address of the folder
--   places.param(begins) -> the Param of an action that asks for one, called `to`. begins(given): the name that it proposes
--   places.read(value) -> folder, name; nil if it isn't one. A name is never empty and has no "/"
local actions = require("actions.action")
local json = require("web.json")
local argument_validation = require("web.argument_validation")

local M = {}

M.VALUE_TYPE = "place"

function M.json_from_location(folder_address, name)
	--: is(folder_address, String); is(name, String)
	--: returns(json.Json)
	return { discriminator = "object", fields = { folder = folder_address, name = name } }
end

function M.create_parameter(get_initial_name)
	--: is(get_initial_name, Function({ actions.ActionArguments }, { String }))
	--: returns(actions.ActionParameter)
	return { name = "to", value_type = M.VALUE_TYPE, label = "Save as", get_initial_text = get_initial_name }
end

function M.location_from_json(value)
	--: is(value, Optional(json.Json))
	--: returns(Optional(String), Optional(String))
	local fields = argument_validation.expect_fields(value)
	local folder_address, name = fields.folder, fields.name
	if type(folder_address) ~= "string" or type(name) ~= "string" or name == "" or name:find("/", 1, true) then return nil, nil end
	return folder_address, name
end

return M
