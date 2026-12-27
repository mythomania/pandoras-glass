-- An action with arguments given beforehand, as one text: what the settings bind a key or a pointer input to, so that it runs the action with them and doesn't ask.
--
--   set_property name=rating value=5
--   set_property name="to read" value=""
--
-- The action's id, then each argument as its name, "=" and its value: a word, or a text in double quotes, which can't contain one. Values are texts.
--
--   given.read(text) -> the id and the arguments; nil: it isn't written so. A text that is only an id has no arguments
local invoking = require("actions.invoking")

local M = {}

--: Given = { id = String, args = invoking.Args }

function M.read(text)
	--: is(text, String)
	local id, at = text:match("^(%S+)()")
	local args, has = {}, false --: is(args, invoking.Args)
	if type(id) ~= "string" or type(at) ~= "number" then return nil end
	while at <= #text do
		local name, from = text:match("^%s+([%a_][%w_]*)=()", at)
		if type(name) ~= "string" or type(from) ~= "number" then return nil end
		local value, stop = text:match('^"([^"]*)"()', from)
		if type(value) ~= "string" then value, stop = text:match("^([^%s\"]*)()", from) end
		if type(value) ~= "string" or type(stop) ~= "number" then return nil end
		args[name], has, at = value, true, stop
	end
	local own = { id = id, args = args } --: is(own, Given)
	return own, has
end
--: is_function(M.read, { String }, { Optional(Given), Optional(Boolean) })

return M
