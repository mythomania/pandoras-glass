-- All that helps with the text of an open file: the checkers (pdog.startup.text_checkers) and what knows its language (pdog.startup.code_help).
--
--   text_helps(sys, settings, shipped, path_of, folder_at) -> help(around, field), for pdog.viewers.text; nil on a system that has neither. What it's given is as in code_help
local abilities = require("computer.platform_interface")
local checkers = require("pdog.startup.text_checkers")
local code_help = require("pdog.startup.code_help")
local fields = require("ui.text_field")
local languages = require("writing.languages")
local left_out = require("folders.ignore_rules")
local own_settings = require("pdog.settings")
local way = require("pdog.viewer")

return function(sys, settings, shipped, path_of, folder_at)
	--: is(sys, abilities.Computer); is(settings, own_settings.Settings); is(shipped, List(languages.Language)); is(path_of, Function({ String }, { Optional(String) })); is(folder_at, left_out.GetFolder)
	local check, help = checkers({ sys = sys, settings = settings, languages = shipped, path_of = path_of }), code_help(sys, settings, shipped, path_of, folder_at)
	if not check and not help then return nil end
	return function(around, field)
		--: is(around, way.ViewerContext); is(field, fields.Field)
		if check then check(around, field) end
		if help then help(around, field) end
	end
end
