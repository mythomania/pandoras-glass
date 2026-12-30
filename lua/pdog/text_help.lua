-- The help for the text of an open file (ui.field_help), with the settings and messages of its window. Not for pages, whose text fields are the browser's.
--
--   text_help(around, tools, field, type) -> the field's help; the one that it has, if there is one. type: the id of the Way whose settings hold for it. field:help_with(nil) closes it
local field_help = require("ui.field_help")
local fields = require("ui.text_field")
local jumps = require("pdog.text_navigation")
local results = require("results")
local way = require("pdog.viewer")

return function(around, tools, field, type_name)
	--: is(around, way.ViewerContext); is(tools, results.EventLoop); is(field, fields.Field); is(type_name, String)
	local known = field.help
	if known then return known end
	local help = field_help.new({ edited_text = field.edited_text, event_loop = tools, name = around.resource.name, show_message = around.show_message, on_help_changed = function() field:touched() end, review_multi_file_changes = nil, visit = function(spots, title) jumps.visit(field, around, spots, title) end, get_help_settings = function()
		local own = around.get_theme(type_name, around.resource).help
		return { problems = own.problems, completion = own.completion, explanations = own.explanations }
	end })
	field:help_with(help)
	return help
end
