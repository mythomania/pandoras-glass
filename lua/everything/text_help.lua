-- The help for the text of an open file (ui.field_help), with the settings and messages of its window. Not for pages, whose text fields are the browser's.
--
--   text_help(around, tools, field, type) -> the field's help; the one that it has, if there is one. type: the id of the Way whose settings hold for it. field:help_with(nil) closes it
local field_help = require("ui.field_help")
local fields = require("ui.field")
local jumps = require("everything.jumps")
local results = require("results")
local way = require("everything.way")

return function(around, tools, field, type_name)
	--: is(around, way.Around); is(tools, results.Tools); is(field, fields.Field); is(type_name, String)
	local known = field.help
	if known then return known end
	local help = field_help.new({ on = field.on, tools = tools, name = around.thing.name, say = around.say, told = function() field:touched() end, elsewhere = nil, visit = function(spots, title) jumps.visit(field, around, spots, title) end, wants = function()
		local own = around.seen(type_name, around.thing).help
		return { problems = own.problems, completion = own.completion, explanations = own.explanations }
	end })
	field:help_with(help)
	return help
end
