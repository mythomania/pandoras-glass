-- An action with preset arguments, as text. The settings bind keys and pointer inputs to it, so that they run the action without asking.
--
--   set_property name=rating value=5
--   set_property name="to read" value=""
--
-- The action's id is followed by the arguments. A value is a word, or a text in double quotes that contains no double quote.
local actions = require("actions.action")

local M = {}

--: BoundAction = { action_id = String, preset_arguments = actions.ActionArguments }

-- Returns the action, and whether the text has any arguments. Returns nil if the syntax is invalid. All values are strings.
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
	local bound_action = { action_id = id, preset_arguments = arguments } --: is(bound_action, BoundAction)
	return bound_action, has_arguments
end

return M
