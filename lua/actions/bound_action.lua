-- An action with arguments given beforehand, as one text: what the settings bind a key or a pointer input to, so that it runs the action with them and doesn't ask.
--
--   set_property name=rating value=5
--   set_property name="to read" value=""
--
-- The action's id, then each argument as its name, "=" and its value: a word, or a text in double quotes, which can't contain one. Values are texts.
--
--   given.read(text) -> the id and the arguments; nil: it isn't written so. A text that is only an id has no arguments
local actions = require("actions.action")

local M = {}

--: BoundAction = { id = String, preset_arguments = actions.ActionArguments }

function M.parse(text)
	--: is(text, String)
	--: returns(Optional(BoundAction), Optional(Boolean))
	local id, position = text:match("^(%S+)()")
	local arguments, has_arguments = {}, false --: is(arguments, actions.ActionArguments)
	if type(id) ~= "string" or type(position) ~= "number" then return nil end
	while position <= #text do
		local name, value_position = text:match("^%s+([%a_][%w_]*)=()", position)
		if type(name) ~= "string" or type(value_position) ~= "number" then return nil end
		local value, next_position = text:match('^"([^"]*)"()', value_position)
		if type(value) ~= "string" then value, next_position = text:match("^([^%s\"]*)()", value_position) end
		if type(value) ~= "string" or type(next_position) ~= "number" then return nil end
		arguments[name], has_arguments, position = value, true, next_position
	end
	local bound_action = { id = id, preset_arguments = arguments } --: is(bound_action, BoundAction)
	return bound_action, has_arguments
end

return M
