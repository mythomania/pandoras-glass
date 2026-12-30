-- A place for something new: a folder and a name in it. It's what an action asks for with a Param that wants "place" (actions.action), such as "Save as…" (docs/capture.md).
-- Whoever answers shows folders and a field for the name; the same question is what a program gets answered that asks the desktop where to save.
--
--   places.value(folder, name) -> what the action gets. folder: the address of the folder
--   places.param(begins) -> the Param of an action that asks for one, called `to`. begins(given): the name that it proposes
--   places.read(value) -> folder, name; nil if it isn't one. A name is never empty and has no "/"
local invoking = require("actions.action")
local json = require("web.json")
local values = require("web.argument_validation")

local M = {}

M.WANTS = "place"

function M.value(folder, name)
	--: is(folder, String); is(name, String)
	--: returns(json.Json)
	return { discriminator = "object", fields = { folder = folder, name = name } }
end

function M.param(begins)
	--: is(begins, Function({ invoking.Args }, { String }))
	--: returns(invoking.Param)
	return { name = "to", value_type = M.WANTS, label = "Save as", get_initial_text = begins }
end

function M.read(value)
	--: is(value, Optional(json.Json))
	--: returns(Optional(String), Optional(String))
	local f = values.fields(value)
	local folder, name = f.folder, f.name
	if type(folder) ~= "string" or type(name) ~= "string" or name == "" or name:find("/", 1, true) then return nil, nil end
	return folder, name
end

return M
