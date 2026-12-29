-- All that helps with the text of an open file: the checkers (everything.starting.checkers) and what knows its language (everything.starting.code_help).
--
--   text_helps(sys, settings, shipped, path_of, folder_at) -> help(around, field), for everything.ways.text; nil on a system that has neither. What it's given is as in code_help
local abilities = require("computer.abilities")
local checkers = require("everything.starting.checkers")
local code_help = require("everything.starting.code_help")
local fields = require("ui.field")
local languages = require("writing.languages")
local left_out = require("folders.left_out")
local own_settings = require("everything.settings")
local way = require("everything.way")

return function(sys, settings, shipped, path_of, folder_at)
	--: is(sys, abilities.Computer); is(settings, own_settings.Settings); is(shipped, List(languages.Language)); is(path_of, Function({ String }, { Optional(String) })); is(folder_at, left_out.FolderAt)
	local check, help = checkers({ sys = sys, settings = settings, languages = shipped, path_of = path_of }), code_help(sys, settings, shipped, path_of, folder_at)
	if not check and not help then return nil end
	return function(around, field)
		--: is(around, way.Around); is(field, fields.Field)
		if check then check(around, field) end
		if help then help(around, field) end
	end
end
