-- Made by lua/commands/from_manuals/typed.lua from 123 sources, fossil 3-way-merge.help to fossil zip.help. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfFossil = { is = "fossil", words = List(String), places = List(Place) }
--: extends(OfFossil, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossil })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", {  }, list)
	 end
	--: is_function(command.call, { List(OfFossil) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossil })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossil })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossil })
	M.itself = command
end

--: OfFossil3WayMerge = { is = "fossil 3-way-merge", words = List(String), places = List(Place) }
--: extends(OfFossil3WayMerge, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil 3-way-merge", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossil3WayMerge })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "3-way-merge" }, list)
	 end
	--: is_function(command.call, { List(OfFossil3WayMerge) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossil3WayMerge })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossil3WayMerge })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossil3WayMerge })
	M._3_way_merge = command
end

--: OfFossilAdd = { is = "fossil add", words = List(String), places = List(Place) }
--: extends(OfFossilAdd, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil add", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilAdd })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "add" }, list)
	 end
	--: is_function(command.call, { List(OfFossilAdd) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilAdd })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilAdd })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilAdd })
	function command.case_sensitive(value) return made({ "--case-sensitive", words.text(value) }, {  }) end
	--: is_function(command.case_sensitive, { String }, { OfFossilAdd })
	function command.dotfiles() return made({ "--dotfiles" }, {}) end
	--: is_function(command.dotfiles, {  }, { OfFossilAdd })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfFossilAdd })
	function command.ignore(value) return made({ "--ignore", words.text(value) }, {  }) end
	--: is_function(command.ignore, { String }, { OfFossilAdd })
	function command.clean(value) return made({ "--clean", words.text(value) }, {  }) end
	--: is_function(command.clean, { String }, { OfFossilAdd })
	function command.reset() return made({ "--reset" }, {}) end
	--: is_function(command.reset, {  }, { OfFossilAdd })
	function command.allow_reserved() return made({ "--allow-reserved" }, {}) end
	--: is_function(command.allow_reserved, {  }, { OfFossilAdd })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfFossilAdd })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfFossilAdd })
	M.add = command
end

--: OfFossilAddremove = { is = "fossil addremove", words = List(String), places = List(Place) }
--: extends(OfFossilAddremove, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil addremove", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilAddremove })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "addremove" }, list)
	 end
	--: is_function(command.call, { List(OfFossilAddremove) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilAddremove })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilAddremove })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilAddremove })
	function command.case_sensitive(value) return made({ "--case-sensitive", words.text(value) }, {  }) end
	--: is_function(command.case_sensitive, { String }, { OfFossilAddremove })
	function command.dotfiles() return made({ "--dotfiles" }, {}) end
	--: is_function(command.dotfiles, {  }, { OfFossilAddremove })
	function command.ignore(value) return made({ "--ignore", words.text(value) }, {  }) end
	--: is_function(command.ignore, { String }, { OfFossilAddremove })
	function command.clean(value) return made({ "--clean", words.text(value) }, {  }) end
	--: is_function(command.clean, { String }, { OfFossilAddremove })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfFossilAddremove })
	function command.reset() return made({ "--reset" }, {}) end
	--: is_function(command.reset, {  }, { OfFossilAddremove })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfFossilAddremove })
	M.addremove = command
end

--: OfFossilAlerts = { is = "fossil alerts", words = List(String), places = List(Place) }
--: extends(OfFossilAlerts, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil alerts", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilAlerts })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "alerts" }, list)
	 end
	--: is_function(command.call, { List(OfFossilAlerts) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilAlerts })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilAlerts })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilAlerts })
	function command.digest() return made({ "--digest" }, {}) end
	--: is_function(command.digest, {  }, { OfFossilAlerts })
	function command.renewal() return made({ "--renewal" }, {}) end
	--: is_function(command.renewal, {  }, { OfFossilAlerts })
	function command.test() return made({ "--test" }, {}) end
	--: is_function(command.test, {  }, { OfFossilAlerts })
	M.alerts = command
end

--: OfFossilAlertsSend = { is = "fossil alerts send", words = List(String), places = List(Place) }
--: extends(OfFossilAlertsSend, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil alerts send", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilAlertsSend })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "alerts", "send" }, list)
	 end
	--: is_function(command.call, { List(OfFossilAlertsSend) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilAlertsSend })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilAlertsSend })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilAlertsSend })
	function command.digest() return made({ "--digest" }, {}) end
	--: is_function(command.digest, {  }, { OfFossilAlertsSend })
	function command.renewal() return made({ "--renewal" }, {}) end
	--: is_function(command.renewal, {  }, { OfFossilAlertsSend })
	function command.test() return made({ "--test" }, {}) end
	--: is_function(command.test, {  }, { OfFossilAlertsSend })
	M.alerts_send = command
end

--: OfFossilAlertsSettings = { is = "fossil alerts settings", words = List(String), places = List(Place) }
--: extends(OfFossilAlertsSettings, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil alerts settings", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilAlertsSettings })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "alerts", "settings" }, list)
	 end
	--: is_function(command.call, { List(OfFossilAlertsSettings) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilAlertsSettings })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilAlertsSettings })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilAlertsSettings })
	M.alerts_settings = command
end

--: OfFossilAlertsSubscribers = { is = "fossil alerts subscribers", words = List(String), places = List(Place) }
--: extends(OfFossilAlertsSubscribers, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil alerts subscribers", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilAlertsSubscribers })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "alerts", "subscribers" }, list)
	 end
	--: is_function(command.call, { List(OfFossilAlertsSubscribers) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilAlertsSubscribers })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilAlertsSubscribers })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilAlertsSubscribers })
	M.alerts_subscribers = command
end

--: OfFossilAlertsTestMessage = { is = "fossil alerts test-message", words = List(String), places = List(Place) }
--: extends(OfFossilAlertsTestMessage, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil alerts test-message", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilAlertsTestMessage })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "alerts", "test-message" }, list)
	 end
	--: is_function(command.call, { List(OfFossilAlertsTestMessage) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilAlertsTestMessage })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilAlertsTestMessage })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilAlertsTestMessage })
	function command.body(value) return made({ "--body", value.path }, { value }) end
	--: is_function(command.body, { Place }, { OfFossilAlertsTestMessage })
	function command.smtp_trace() return made({ "--smtp-trace" }, {}) end
	--: is_function(command.smtp_trace, {  }, { OfFossilAlertsTestMessage })
	function command.stdout() return made({ "--stdout" }, {}) end
	--: is_function(command.stdout, {  }, { OfFossilAlertsTestMessage })
	function command.subject(value) return made({ "--subject", words.text(value) }, {  }) end
	--: is_function(command.subject, { String }, { OfFossilAlertsTestMessage })
	M.alerts_test_message = command
end

--: OfFossilAlertsUnsubscribe = { is = "fossil alerts unsubscribe", words = List(String), places = List(Place) }
--: extends(OfFossilAlertsUnsubscribe, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil alerts unsubscribe", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilAlertsUnsubscribe })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "alerts", "unsubscribe" }, list)
	 end
	--: is_function(command.call, { List(OfFossilAlertsUnsubscribe) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilAlertsUnsubscribe })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilAlertsUnsubscribe })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilAlertsUnsubscribe })
	M.alerts_unsubscribe = command
end

--: OfFossilAll = { is = "fossil all", words = List(String), places = List(Place) }
--: extends(OfFossilAll, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil all", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilAll })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "all" }, list)
	 end
	--: is_function(command.call, { List(OfFossilAll) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilAll })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilAll })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilAll })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfFossilAll })
	function command.showfile() return made({ "--showfile" }, {}) end
	--: is_function(command.showfile, {  }, { OfFossilAll })
	function command.stop_on_error() return made({ "--stop-on-error" }, {}) end
	--: is_function(command.stop_on_error, {  }, { OfFossilAll })
	function command.stop() return made({ "--stop" }, {}) end
	--: is_function(command.stop, {  }, { OfFossilAll })
	M.all = command
end

--: OfFossilAllGit = { is = "fossil all git", words = List(String), places = List(Place) }
--: extends(OfFossilAllGit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil all git", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilAllGit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "all", "git" }, list)
	 end
	--: is_function(command.call, { List(OfFossilAllGit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilAllGit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilAllGit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilAllGit })
	M.all_git = command
end

--: OfFossilAllPull = { is = "fossil all pull", words = List(String), places = List(Place) }
--: extends(OfFossilAllPull, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil all pull", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilAllPull })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "all", "pull" }, list)
	 end
	--: is_function(command.call, { List(OfFossilAllPull) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilAllPull })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilAllPull })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilAllPull })
	M.all_pull = command
end

--: OfFossilAmend = { is = "fossil amend", words = List(String), places = List(Place) }
--: extends(OfFossilAmend, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil amend", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilAmend })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "amend" }, list)
	 end
	--: is_function(command.call, { List(OfFossilAmend) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilAmend })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilAmend })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilAmend })
	function command.author(value) return made({ "--author", words.text(value) }, {  }) end
	--: is_function(command.author, { String }, { OfFossilAmend })
	function command.bgcolor(value) return made({ "--bgcolor", words.text(value) }, {  }) end
	--: is_function(command.bgcolor, { String }, { OfFossilAmend })
	function command.branch(value) return made({ "--branch", words.text(value) }, {  }) end
	--: is_function(command.branch, { String }, { OfFossilAmend })
	function command.branchcolor(value) return made({ "--branchcolor", words.text(value) }, {  }) end
	--: is_function(command.branchcolor, { String }, { OfFossilAmend })
	function command.cancel(value) return made({ "--cancel", words.text(value) }, {  }) end
	--: is_function(command.cancel, { String }, { OfFossilAmend })
	function command.close() return made({ "--close" }, {}) end
	--: is_function(command.close, {  }, { OfFossilAmend })
	function command.date(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date, { String }, { OfFossilAmend })
	function command.date_override(value) return made({ "--date-override", words.text(value) }, {  }) end
	--: is_function(command.date_override, { String }, { OfFossilAmend })
	function command.edit_comment() return made({ "--edit-comment" }, {}) end
	--: is_function(command.edit_comment, {  }, { OfFossilAmend })
	function command.editor(value) return made({ "--editor", words.text(value) }, {  }) end
	--: is_function(command.editor, { String }, { OfFossilAmend })
	function command.hide() return made({ "--hide" }, {}) end
	--: is_function(command.hide, {  }, { OfFossilAmend })
	function command.comment(value) return made({ "--comment", words.text(value) }, {  }) end
	--: is_function(command.comment, { String }, { OfFossilAmend })
	function command.message_file(value) return made({ "--message-file", value.path }, { value }) end
	--: is_function(command.message_file, { Place }, { OfFossilAmend })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfFossilAmend })
	function command.no_verify_comment() return made({ "--no-verify-comment" }, {}) end
	--: is_function(command.no_verify_comment, {  }, { OfFossilAmend })
	function command.tag(value) return made({ "--tag", words.text(value) }, {  }) end
	--: is_function(command.tag, { String }, { OfFossilAmend })
	function command.user_override(value) return made({ "--user-override", words.text(value) }, {  }) end
	--: is_function(command.user_override, { String }, { OfFossilAmend })
	M.amend = command
end

--: OfFossilAnnotate = { is = "fossil annotate", words = List(String), places = List(Place) }
--: extends(OfFossilAnnotate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil annotate", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilAnnotate })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "annotate" }, list)
	 end
	--: is_function(command.call, { List(OfFossilAnnotate) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilAnnotate })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilAnnotate })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilAnnotate })
	function command.filevers() return made({ "--filevers" }, {}) end
	--: is_function(command.filevers, {  }, { OfFossilAnnotate })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfFossilAnnotate })
	function command.log() return made({ "--log" }, {}) end
	--: is_function(command.log, {  }, { OfFossilAnnotate })
	function command.limit(value) return made({ "--limit", words.text(value) }, {  }) end
	--: is_function(command.limit, { String }, { OfFossilAnnotate })
	function command.origin(value) return made({ "--origin", words.text(value) }, {  }) end
	--: is_function(command.origin, { String }, { OfFossilAnnotate })
	function command.t() return made({ "-t" }, {}) end
	--: is_function(command.t, {  }, { OfFossilAnnotate })
	function command.T() return made({ "-T" }, {}) end
	--: is_function(command.T, {  }, { OfFossilAnnotate })
	function command.ignore_all_space() return made({ "--ignore-all-space" }, {}) end
	--: is_function(command.ignore_all_space, {  }, { OfFossilAnnotate })
	function command.ignore_trailing_space() return made({ "--ignore-trailing-space" }, {}) end
	--: is_function(command.ignore_trailing_space, {  }, { OfFossilAnnotate })
	M.annotate = command
end

--: OfFossilArtifact = { is = "fossil artifact", words = List(String), places = List(Place) }
--: extends(OfFossilArtifact, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil artifact", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilArtifact })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "artifact" }, list)
	 end
	--: is_function(command.call, { List(OfFossilArtifact) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilArtifact })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilArtifact })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilArtifact })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfFossilArtifact })
	M.artifact = command
end

--: OfFossilAttachment = { is = "fossil attachment", words = List(String), places = List(Place) }
--: extends(OfFossilAttachment, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil attachment", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilAttachment })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "attachment" }, list)
	 end
	--: is_function(command.call, { List(OfFossilAttachment) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilAttachment })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilAttachment })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilAttachment })
	function command.technote(value) return made({ "--technote", words.text(value) }, {  }) end
	--: is_function(command.technote, { String }, { OfFossilAttachment })
	M.attachment = command
end

--: OfFossilBackoffice = { is = "fossil backoffice", words = List(String), places = List(Place) }
--: extends(OfFossilBackoffice, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil backoffice", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilBackoffice })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "backoffice" }, list)
	 end
	--: is_function(command.call, { List(OfFossilBackoffice) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilBackoffice })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilBackoffice })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilBackoffice })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfFossilBackoffice })
	function command.logfile(value) return made({ "--logfile", value.path }, { value }) end
	--: is_function(command.logfile, { Place }, { OfFossilBackoffice })
	function command.min(value) return made({ "--min", words.number(value) }, {  }) end
	--: is_function(command.min, { Number }, { OfFossilBackoffice })
	function command.poll(value) return made({ "--poll", words.number(value) }, {  }) end
	--: is_function(command.poll, { Number }, { OfFossilBackoffice })
	function command.trace() return made({ "--trace" }, {}) end
	--: is_function(command.trace, {  }, { OfFossilBackoffice })
	function command.nodelay() return made({ "--nodelay" }, {}) end
	--: is_function(command.nodelay, {  }, { OfFossilBackoffice })
	function command.nolease() return made({ "--nolease" }, {}) end
	--: is_function(command.nolease, {  }, { OfFossilBackoffice })
	M.backoffice = command
end

--: OfFossilBackup = { is = "fossil backup", words = List(String), places = List(Place) }
--: extends(OfFossilBackup, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil backup", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilBackup })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "backup" }, list)
	 end
	--: is_function(command.call, { List(OfFossilBackup) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilBackup })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilBackup })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilBackup })
	function command.overwrite() return made({ "--overwrite" }, {}) end
	--: is_function(command.overwrite, {  }, { OfFossilBackup })
	function command.R(value) return made({ "-R", words.text(value) }, {  }) end
	--: is_function(command.R, { String }, { OfFossilBackup })
	M.backup = command
end

--: OfFossilBisect = { is = "fossil bisect", words = List(String), places = List(Place) }
--: extends(OfFossilBisect, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil bisect", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilBisect })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "bisect" }, list)
	 end
	--: is_function(command.call, { List(OfFossilBisect) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilBisect })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilBisect })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilBisect })
	M.bisect = command
end

--: OfFossilBisectBisect = { is = "fossil bisect bisect", words = List(String), places = List(Place) }
--: extends(OfFossilBisectBisect, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil bisect bisect", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilBisectBisect })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "bisect", "bisect" }, list)
	 end
	--: is_function(command.call, { List(OfFossilBisectBisect) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilBisectBisect })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilBisectBisect })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilBisectBisect })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfFossilBisectBisect })
	M.bisect_bisect = command
end

--: OfFossilBlame = { is = "fossil blame", words = List(String), places = List(Place) }
--: extends(OfFossilBlame, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil blame", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilBlame })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "blame" }, list)
	 end
	--: is_function(command.call, { List(OfFossilBlame) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilBlame })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilBlame })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilBlame })
	function command.filevers() return made({ "--filevers" }, {}) end
	--: is_function(command.filevers, {  }, { OfFossilBlame })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfFossilBlame })
	function command.log() return made({ "--log" }, {}) end
	--: is_function(command.log, {  }, { OfFossilBlame })
	function command.limit(value) return made({ "--limit", words.text(value) }, {  }) end
	--: is_function(command.limit, { String }, { OfFossilBlame })
	function command.origin(value) return made({ "--origin", words.text(value) }, {  }) end
	--: is_function(command.origin, { String }, { OfFossilBlame })
	function command.t() return made({ "-t" }, {}) end
	--: is_function(command.t, {  }, { OfFossilBlame })
	function command.T() return made({ "-T" }, {}) end
	--: is_function(command.T, {  }, { OfFossilBlame })
	function command.ignore_all_space() return made({ "--ignore-all-space" }, {}) end
	--: is_function(command.ignore_all_space, {  }, { OfFossilBlame })
	function command.ignore_trailing_space() return made({ "--ignore-trailing-space" }, {}) end
	--: is_function(command.ignore_trailing_space, {  }, { OfFossilBlame })
	M.blame = command
end

--: OfFossilBranch = { is = "fossil branch", words = List(String), places = List(Place) }
--: extends(OfFossilBranch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil branch", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilBranch })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "branch" }, list)
	 end
	--: is_function(command.call, { List(OfFossilBranch) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilBranch })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilBranch })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilBranch })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfFossilBranch })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfFossilBranch })
	function command.date_override(value) return made({ "--date-override", words.text(value) }, {  }) end
	--: is_function(command.date_override, { String }, { OfFossilBranch })
	function command.user_override(value) return made({ "--user-override", words.text(value) }, {  }) end
	--: is_function(command.user_override, { String }, { OfFossilBranch })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfFossilBranch })
	function command.closed() return made({ "--closed" }, {}) end
	--: is_function(command.closed, {  }, { OfFossilBranch })
	function command.merged() return made({ "--merged" }, {}) end
	--: is_function(command.merged, {  }, { OfFossilBranch })
	function command.unmerged() return made({ "--unmerged" }, {}) end
	--: is_function(command.unmerged, {  }, { OfFossilBranch })
	function command.p() return made({ "-p" }, {}) end
	--: is_function(command.p, {  }, { OfFossilBranch })
	function command.r() return made({ "-r" }, {}) end
	--: is_function(command.r, {  }, { OfFossilBranch })
	function command.t() return made({ "-t" }, {}) end
	--: is_function(command.t, {  }, { OfFossilBranch })
	function command.self() return made({ "--self" }, {}) end
	--: is_function(command.self, {  }, { OfFossilBranch })
	function command.username(value) return made({ "--username", words.text(value) }, {  }) end
	--: is_function(command.username, { String }, { OfFossilBranch })
	function command.users(value) return made({ "--users", words.number(value) }, {  }) end
	--: is_function(command.users, { Number }, { OfFossilBranch })
	function command.private() return made({ "--private" }, {}) end
	--: is_function(command.private, {  }, { OfFossilBranch })
	function command.bgcolor(value) return made({ "--bgcolor", words.text(value) }, {  }) end
	--: is_function(command.bgcolor, { String }, { OfFossilBranch })
	function command.nosign() return made({ "--nosign" }, {}) end
	--: is_function(command.nosign, {  }, { OfFossilBranch })
	function command.nosync() return made({ "--nosync" }, {}) end
	--: is_function(command.nosync, {  }, { OfFossilBranch })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfFossilBranch })
	M.branch = command
end

--: OfFossilBundle = { is = "fossil bundle", words = List(String), places = List(Place) }
--: extends(OfFossilBundle, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil bundle", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilBundle })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "bundle" }, list)
	 end
	--: is_function(command.call, { List(OfFossilBundle) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilBundle })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilBundle })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilBundle })
	function command.branch(value) return made({ "--branch", words.text(value) }, {  }) end
	--: is_function(command.branch, { String }, { OfFossilBundle })
	function command.checkin(value) return made({ "--checkin", words.text(value) }, {  }) end
	--: is_function(command.checkin, { String }, { OfFossilBundle })
	function command.standalone() return made({ "--standalone" }, {}) end
	--: is_function(command.standalone, {  }, { OfFossilBundle })
	M.bundle = command
end

--: OfFossilCache = { is = "fossil cache", words = List(String), places = List(Place) }
--: extends(OfFossilCache, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil cache", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilCache })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "cache" }, list)
	 end
	--: is_function(command.call, { List(OfFossilCache) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilCache })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilCache })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilCache })
	M.cache = command
end

--: OfFossilCat = { is = "fossil cat", words = List(String), places = List(Place) }
--: extends(OfFossilCat, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil cat", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilCat })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "cat" }, list)
	 end
	--: is_function(command.call, { List(OfFossilCat) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilCat })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilCat })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilCat })
	function command.out(value) return made({ "--out", value.path }, { value }) end
	--: is_function(command.out, { Place }, { OfFossilCat })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfFossilCat })
	function command.r(value) return made({ "-r", words.text(value) }, {  }) end
	--: is_function(command.r, { String }, { OfFossilCat })
	M.cat = command
end

--: OfFossilCgi = { is = "fossil cgi", words = List(String), places = List(Place) }
--: extends(OfFossilCgi, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil cgi", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilCgi })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "cgi" }, list)
	 end
	--: is_function(command.call, { List(OfFossilCgi) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilCgi })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilCgi })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilCgi })
	M.cgi = command
end

--: OfFossilChanges = { is = "fossil changes", words = List(String), places = List(Place) }
--: extends(OfFossilChanges, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil changes", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilChanges })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "changes" }, list)
	 end
	--: is_function(command.call, { List(OfFossilChanges) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilChanges })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilChanges })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilChanges })
	function command.no_classify(value) return made({ "--no-classify", words.text(value) }, {  }) end
	--: is_function(command.no_classify, { String }, { OfFossilChanges })
	function command.updated() return made({ "--updated" }, {}) end
	--: is_function(command.updated, {  }, { OfFossilChanges })
	function command.abs_paths() return made({ "--abs-paths" }, {}) end
	--: is_function(command.abs_paths, {  }, { OfFossilChanges })
	function command.brief() return made({ "--brief" }, {}) end
	--: is_function(command.brief, {  }, { OfFossilChanges })
	function command.rel_paths() return made({ "--rel-paths" }, {}) end
	--: is_function(command.rel_paths, {  }, { OfFossilChanges })
	function command.hash() return made({ "--hash" }, {}) end
	--: is_function(command.hash, {  }, { OfFossilChanges })
	function command.case_sensitive(value) return made({ "--case-sensitive", words.text(value) }, {  }) end
	--: is_function(command.case_sensitive, { String }, { OfFossilChanges })
	function command.dotfiles() return made({ "--dotfiles" }, {}) end
	--: is_function(command.dotfiles, {  }, { OfFossilChanges })
	function command.ignore(value) return made({ "--ignore", words.text(value) }, {  }) end
	--: is_function(command.ignore, { String }, { OfFossilChanges })
	function command.header() return made({ "--header" }, {}) end
	--: is_function(command.header, {  }, { OfFossilChanges })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfFossilChanges })
	function command.classify() return made({ "--classify" }, {}) end
	--: is_function(command.classify, {  }, { OfFossilChanges })
	function command.no_classify_() return made({ "--no-classify" }, {}) end
	--: is_function(command.no_classify_, {  }, { OfFossilChanges })
	function command.edited() return made({ "--edited" }, {}) end
	--: is_function(command.edited, {  }, { OfFossilChanges })
	function command.changed() return made({ "--changed" }, {}) end
	--: is_function(command.changed, {  }, { OfFossilChanges })
	function command.missing() return made({ "--missing" }, {}) end
	--: is_function(command.missing, {  }, { OfFossilChanges })
	function command.added() return made({ "--added" }, {}) end
	--: is_function(command.added, {  }, { OfFossilChanges })
	function command.deleted() return made({ "--deleted" }, {}) end
	--: is_function(command.deleted, {  }, { OfFossilChanges })
	function command.renamed() return made({ "--renamed" }, {}) end
	--: is_function(command.renamed, {  }, { OfFossilChanges })
	function command.conflict() return made({ "--conflict" }, {}) end
	--: is_function(command.conflict, {  }, { OfFossilChanges })
	function command.meta() return made({ "--meta" }, {}) end
	--: is_function(command.meta, {  }, { OfFossilChanges })
	function command.unchanged() return made({ "--unchanged" }, {}) end
	--: is_function(command.unchanged, {  }, { OfFossilChanges })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfFossilChanges })
	function command.extra() return made({ "--extra" }, {}) end
	--: is_function(command.extra, {  }, { OfFossilChanges })
	function command.differ() return made({ "--differ" }, {}) end
	--: is_function(command.differ, {  }, { OfFossilChanges })
	function command.merge() return made({ "--merge" }, {}) end
	--: is_function(command.merge, {  }, { OfFossilChanges })
	function command.no_merge() return made({ "--no-merge" }, {}) end
	--: is_function(command.no_merge, {  }, { OfFossilChanges })
	M.changes = command
end

--: OfFossilChat = { is = "fossil chat", words = List(String), places = List(Place) }
--: extends(OfFossilChat, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil chat", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilChat })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "chat" }, list)
	 end
	--: is_function(command.call, { List(OfFossilChat) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilChat })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilChat })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilChat })
	function command.remote(value) return made({ "--remote", words.text(value) }, {  }) end
	--: is_function(command.remote, { String }, { OfFossilChat })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfFossilChat })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfFossilChat })
	function command.out(value) return made({ "--out", words.text(value) }, {  }) end
	--: is_function(command.out, { String }, { OfFossilChat })
	function command.unsafe() return made({ "--unsafe" }, {}) end
	--: is_function(command.unsafe, {  }, { OfFossilChat })
	M.chat = command
end

--: OfFossilChatChat = { is = "fossil chat chat", words = List(String), places = List(Place) }
--: extends(OfFossilChatChat, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil chat chat", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilChatChat })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "chat", "chat" }, list)
	 end
	--: is_function(command.call, { List(OfFossilChatChat) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilChatChat })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilChatChat })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilChatChat })
	function command.file(value) return made({ "--file", value.path }, { value }) end
	--: is_function(command.file, { Place }, { OfFossilChatChat })
	function command.as(value) return made({ "--as", words.text(value) }, {  }) end
	--: is_function(command.as, { String }, { OfFossilChatChat })
	function command.message(value) return made({ "--message", words.text(value) }, {  }) end
	--: is_function(command.message, { String }, { OfFossilChatChat })
	function command.remote(value) return made({ "--remote", words.text(value) }, {  }) end
	--: is_function(command.remote, { String }, { OfFossilChatChat })
	function command.unsafe() return made({ "--unsafe" }, {}) end
	--: is_function(command.unsafe, {  }, { OfFossilChatChat })
	M.chat_chat = command
end

--: OfFossilCheckout = { is = "fossil checkout", words = List(String), places = List(Place) }
--: extends(OfFossilCheckout, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil checkout", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilCheckout })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "checkout" }, list)
	 end
	--: is_function(command.call, { List(OfFossilCheckout) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilCheckout })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilCheckout })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilCheckout })
	function command.latest() return made({ "--latest" }, {}) end
	--: is_function(command.latest, {  }, { OfFossilCheckout })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfFossilCheckout })
	function command.keep() return made({ "--keep" }, {}) end
	--: is_function(command.keep, {  }, { OfFossilCheckout })
	function command.force_missing() return made({ "--force-missing" }, {}) end
	--: is_function(command.force_missing, {  }, { OfFossilCheckout })
	function command.prompt() return made({ "--prompt" }, {}) end
	--: is_function(command.prompt, {  }, { OfFossilCheckout })
	function command.setmtime() return made({ "--setmtime" }, {}) end
	--: is_function(command.setmtime, {  }, { OfFossilCheckout })
	M.checkout = command
end

--: OfFossilCherrypick = { is = "fossil cherrypick", words = List(String), places = List(Place) }
--: extends(OfFossilCherrypick, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil cherrypick", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilCherrypick })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "cherrypick" }, list)
	 end
	--: is_function(command.call, { List(OfFossilCherrypick) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilCherrypick })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilCherrypick })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilCherrypick })
	function command.backout() return made({ "--backout" }, {}) end
	--: is_function(command.backout, {  }, { OfFossilCherrypick })
	function command.baseline(value) return made({ "--baseline", words.text(value) }, {  }) end
	--: is_function(command.baseline, { String }, { OfFossilCherrypick })
	function command.binary(value) return made({ "--binary", words.text(value) }, {  }) end
	--: is_function(command.binary, { String }, { OfFossilCherrypick })
	function command.cherrypick() return made({ "--cherrypick" }, {}) end
	--: is_function(command.cherrypick, {  }, { OfFossilCherrypick })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfFossilCherrypick })
	function command.force_missing() return made({ "--force-missing" }, {}) end
	--: is_function(command.force_missing, {  }, { OfFossilCherrypick })
	function command.integrate() return made({ "--integrate" }, {}) end
	--: is_function(command.integrate, {  }, { OfFossilCherrypick })
	function command.keep_merge_files() return made({ "--keep-merge-files" }, {}) end
	--: is_function(command.keep_merge_files, {  }, { OfFossilCherrypick })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfFossilCherrypick })
	function command.nosync() return made({ "--nosync" }, {}) end
	--: is_function(command.nosync, {  }, { OfFossilCherrypick })
	function command.noundo() return made({ "--noundo" }, {}) end
	--: is_function(command.noundo, {  }, { OfFossilCherrypick })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfFossilCherrypick })
	M.cherrypick = command
end

--: OfFossilClean = { is = "fossil clean", words = List(String), places = List(Place) }
--: extends(OfFossilClean, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil clean", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilClean })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "clean" }, list)
	 end
	--: is_function(command.call, { List(OfFossilClean) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilClean })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilClean })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilClean })
	function command.allckouts() return made({ "--allckouts" }, {}) end
	--: is_function(command.allckouts, {  }, { OfFossilClean })
	function command.case_sensitive(value) return made({ "--case-sensitive", words.text(value) }, {  }) end
	--: is_function(command.case_sensitive, { String }, { OfFossilClean })
	function command.dirsonly() return made({ "--dirsonly" }, {}) end
	--: is_function(command.dirsonly, {  }, { OfFossilClean })
	function command.disable_undo() return made({ "--disable-undo" }, {}) end
	--: is_function(command.disable_undo, {  }, { OfFossilClean })
	function command.dotfiles() return made({ "--dotfiles" }, {}) end
	--: is_function(command.dotfiles, {  }, { OfFossilClean })
	function command.emptydirs() return made({ "--emptydirs" }, {}) end
	--: is_function(command.emptydirs, {  }, { OfFossilClean })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfFossilClean })
	function command.prompt() return made({ "--prompt" }, {}) end
	--: is_function(command.prompt, {  }, { OfFossilClean })
	function command.verily() return made({ "--verily" }, {}) end
	--: is_function(command.verily, {  }, { OfFossilClean })
	function command.clean(value) return made({ "--clean", words.text(value) }, {  }) end
	--: is_function(command.clean, { String }, { OfFossilClean })
	function command.ignore(value) return made({ "--ignore", words.text(value) }, {  }) end
	--: is_function(command.ignore, { String }, { OfFossilClean })
	function command.keep(value) return made({ "--keep", words.text(value) }, {  }) end
	--: is_function(command.keep, { String }, { OfFossilClean })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfFossilClean })
	function command.no_prompt() return made({ "--no-prompt" }, {}) end
	--: is_function(command.no_prompt, {  }, { OfFossilClean })
	function command.temp() return made({ "--temp" }, {}) end
	--: is_function(command.temp, {  }, { OfFossilClean })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfFossilClean })
	M.clean = command
end

--: OfFossilClone = { is = "fossil clone", words = List(String), places = List(Place) }
--: extends(OfFossilClone, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil clone", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilClone })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "clone" }, list)
	 end
	--: is_function(command.call, { List(OfFossilClone) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilClone })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilClone })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilClone })
	function command.admin_user(value) return made({ "--admin-user", words.text(value) }, {  }) end
	--: is_function(command.admin_user, { String }, { OfFossilClone })
	function command.httpauth(value) return made({ "--httpauth", words.text(value) }, {  }) end
	--: is_function(command.httpauth, { String }, { OfFossilClone })
	function command.nested() return made({ "--nested" }, {}) end
	--: is_function(command.nested, {  }, { OfFossilClone })
	function command.nocompress() return made({ "--nocompress" }, {}) end
	--: is_function(command.nocompress, {  }, { OfFossilClone })
	function command.no_open() return made({ "--no-open" }, {}) end
	--: is_function(command.no_open, {  }, { OfFossilClone })
	function command.once() return made({ "--once" }, {}) end
	--: is_function(command.once, {  }, { OfFossilClone })
	function command.private() return made({ "--private" }, {}) end
	--: is_function(command.private, {  }, { OfFossilClone })
	function command.proxy(value) return made({ "--proxy", words.text(value) }, {  }) end
	--: is_function(command.proxy, { String }, { OfFossilClone })
	function command.save_http_password() return made({ "--save-http-password" }, {}) end
	--: is_function(command.save_http_password, {  }, { OfFossilClone })
	function command.ssh_command(value) return made({ "--ssh-command", words.text(value) }, {  }) end
	--: is_function(command.ssh_command, { String }, { OfFossilClone })
	function command.ssl_identity(value) return made({ "--ssl-identity", value.path }, { value }) end
	--: is_function(command.ssl_identity, { Place }, { OfFossilClone })
	function command.transport_command(value) return made({ "--transport-command", words.text(value) }, {  }) end
	--: is_function(command.transport_command, { String }, { OfFossilClone })
	function command.unversioned() return made({ "--unversioned" }, {}) end
	--: is_function(command.unversioned, {  }, { OfFossilClone })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfFossilClone })
	function command.workdir(value) return made({ "--workdir", value.path }, { value }) end
	--: is_function(command.workdir, { Place }, { OfFossilClone })
	function command.xverbose() return made({ "--xverbose" }, {}) end
	--: is_function(command.xverbose, {  }, { OfFossilClone })
	M.clone = command
end

--: OfFossilClose = { is = "fossil close", words = List(String), places = List(Place) }
--: extends(OfFossilClose, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil close", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilClose })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "close" }, list)
	 end
	--: is_function(command.call, { List(OfFossilClose) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilClose })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilClose })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilClose })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfFossilClose })
	M.close = command
end

--: OfFossilCommit = { is = "fossil commit", words = List(String), places = List(Place) }
--: extends(OfFossilCommit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil commit", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilCommit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "commit" }, list)
	 end
	--: is_function(command.call, { List(OfFossilCommit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilCommit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilCommit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilCommit })
	function command.allow_conflict() return made({ "--allow-conflict" }, {}) end
	--: is_function(command.allow_conflict, {  }, { OfFossilCommit })
	function command.allow_empty() return made({ "--allow-empty" }, {}) end
	--: is_function(command.allow_empty, {  }, { OfFossilCommit })
	function command.allow_fork() return made({ "--allow-fork" }, {}) end
	--: is_function(command.allow_fork, {  }, { OfFossilCommit })
	function command.allow_older() return made({ "--allow-older" }, {}) end
	--: is_function(command.allow_older, {  }, { OfFossilCommit })
	function command.baseline() return made({ "--baseline" }, {}) end
	--: is_function(command.baseline, {  }, { OfFossilCommit })
	function command.bgcolor(value) return made({ "--bgcolor", words.text(value) }, {  }) end
	--: is_function(command.bgcolor, { String }, { OfFossilCommit })
	function command.branch(value) return made({ "--branch", words.text(value) }, {  }) end
	--: is_function(command.branch, { String }, { OfFossilCommit })
	function command.branchcolor(value) return made({ "--branchcolor", words.text(value) }, {  }) end
	--: is_function(command.branchcolor, { String }, { OfFossilCommit })
	function command.close() return made({ "--close" }, {}) end
	--: is_function(command.close, {  }, { OfFossilCommit })
	function command.date_override(value) return made({ "--date-override", words.text(value) }, {  }) end
	--: is_function(command.date_override, { String }, { OfFossilCommit })
	function command.delta() return made({ "--delta" }, {}) end
	--: is_function(command.delta, {  }, { OfFossilCommit })
	function command.editor(value) return made({ "--editor", words.text(value) }, {  }) end
	--: is_function(command.editor, { String }, { OfFossilCommit })
	function command.hash() return made({ "--hash" }, {}) end
	--: is_function(command.hash, {  }, { OfFossilCommit })
	function command.if_changes() return made({ "--if-changes" }, {}) end
	--: is_function(command.if_changes, {  }, { OfFossilCommit })
	function command.ignore_clock_skew() return made({ "--ignore-clock-skew" }, {}) end
	--: is_function(command.ignore_clock_skew, {  }, { OfFossilCommit })
	function command.ignore_oversize() return made({ "--ignore-oversize" }, {}) end
	--: is_function(command.ignore_oversize, {  }, { OfFossilCommit })
	function command.integrate() return made({ "--integrate" }, {}) end
	--: is_function(command.integrate, {  }, { OfFossilCommit })
	function command.comment(value) return made({ "--comment", words.text(value) }, {  }) end
	--: is_function(command.comment, { String }, { OfFossilCommit })
	function command.message_file(value) return made({ "--message-file", value.path }, { value }) end
	--: is_function(command.message_file, { Place }, { OfFossilCommit })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfFossilCommit })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfFossilCommit })
	function command.no_prompt() return made({ "--no-prompt" }, {}) end
	--: is_function(command.no_prompt, {  }, { OfFossilCommit })
	function command.no_warnings() return made({ "--no-warnings" }, {}) end
	--: is_function(command.no_warnings, {  }, { OfFossilCommit })
	function command.no_verify() return made({ "--no-verify" }, {}) end
	--: is_function(command.no_verify, {  }, { OfFossilCommit })
	function command.no_verify_comment() return made({ "--no-verify-comment" }, {}) end
	--: is_function(command.no_verify_comment, {  }, { OfFossilCommit })
	function command.nosign() return made({ "--nosign" }, {}) end
	--: is_function(command.nosign, {  }, { OfFossilCommit })
	function command.nosync() return made({ "--nosync" }, {}) end
	--: is_function(command.nosync, {  }, { OfFossilCommit })
	function command.override_lock() return made({ "--override-lock" }, {}) end
	--: is_function(command.override_lock, {  }, { OfFossilCommit })
	function command.private() return made({ "--private" }, {}) end
	--: is_function(command.private, {  }, { OfFossilCommit })
	function command.proxy(value) return made({ "--proxy", words.text(value) }, {  }) end
	--: is_function(command.proxy, { String }, { OfFossilCommit })
	function command.tag(value) return made({ "--tag", words.text(value) }, {  }) end
	--: is_function(command.tag, { String }, { OfFossilCommit })
	function command.trace() return made({ "--trace" }, {}) end
	--: is_function(command.trace, {  }, { OfFossilCommit })
	function command.user_override(value) return made({ "--user-override", words.text(value) }, {  }) end
	--: is_function(command.user_override, { String }, { OfFossilCommit })
	M.commit = command
end

--: OfFossilConfiguration = { is = "fossil configuration", words = List(String), places = List(Place) }
--: extends(OfFossilConfiguration, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil configuration", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilConfiguration })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "configuration" }, list)
	 end
	--: is_function(command.call, { List(OfFossilConfiguration) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilConfiguration })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilConfiguration })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilConfiguration })
	function command.proxy(value) return made({ "--proxy", words.text(value) }, {  }) end
	--: is_function(command.proxy, { String }, { OfFossilConfiguration })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfFossilConfiguration })
	M.configuration = command
end

--: OfFossilDbstat = { is = "fossil dbstat", words = List(String), places = List(Place) }
--: extends(OfFossilDbstat, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil dbstat", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilDbstat })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "dbstat" }, list)
	 end
	--: is_function(command.call, { List(OfFossilDbstat) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilDbstat })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilDbstat })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilDbstat })
	function command.brief() return made({ "--brief" }, {}) end
	--: is_function(command.brief, {  }, { OfFossilDbstat })
	function command.db_check() return made({ "--db-check" }, {}) end
	--: is_function(command.db_check, {  }, { OfFossilDbstat })
	function command.db_verify() return made({ "--db-verify" }, {}) end
	--: is_function(command.db_verify, {  }, { OfFossilDbstat })
	function command.omit_version_info() return made({ "--omit-version-info" }, {}) end
	--: is_function(command.omit_version_info, {  }, { OfFossilDbstat })
	M.dbstat = command
end

--: OfFossilDeconstruct = { is = "fossil deconstruct", words = List(String), places = List(Place) }
--: extends(OfFossilDeconstruct, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil deconstruct", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilDeconstruct })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "deconstruct" }, list)
	 end
	--: is_function(command.call, { List(OfFossilDeconstruct) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilDeconstruct })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilDeconstruct })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilDeconstruct })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfFossilDeconstruct })
	function command.keep_rid1() return made({ "--keep-rid1" }, {}) end
	--: is_function(command.keep_rid1, {  }, { OfFossilDeconstruct })
	function command.prefixlength(value) return made({ "--prefixlength", words.number(value) }, {  }) end
	--: is_function(command.prefixlength, { Number }, { OfFossilDeconstruct })
	function command.private() return made({ "--private" }, {}) end
	--: is_function(command.private, {  }, { OfFossilDeconstruct })
	function command.keep_private() return made({ "--keep-private" }, {}) end
	--: is_function(command.keep_private, {  }, { OfFossilDeconstruct })
	M.deconstruct = command
end

--: OfFossilDelete = { is = "fossil delete", words = List(String), places = List(Place) }
--: extends(OfFossilDelete, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil delete", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilDelete })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "delete" }, list)
	 end
	--: is_function(command.call, { List(OfFossilDelete) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilDelete })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilDelete })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilDelete })
	function command.soft() return made({ "--soft" }, {}) end
	--: is_function(command.soft, {  }, { OfFossilDelete })
	function command.hard() return made({ "--hard" }, {}) end
	--: is_function(command.hard, {  }, { OfFossilDelete })
	function command.case_sensitive(value) return made({ "--case-sensitive", words.text(value) }, {  }) end
	--: is_function(command.case_sensitive, { String }, { OfFossilDelete })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfFossilDelete })
	function command.reset() return made({ "--reset" }, {}) end
	--: is_function(command.reset, {  }, { OfFossilDelete })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfFossilDelete })
	M.delete = command
end

--: OfFossilDescendants = { is = "fossil descendants", words = List(String), places = List(Place) }
--: extends(OfFossilDescendants, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil descendants", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilDescendants })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "descendants" }, list)
	 end
	--: is_function(command.call, { List(OfFossilDescendants) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilDescendants })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilDescendants })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilDescendants })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfFossilDescendants })
	function command.width(value) return made({ "--width", words.number(value) }, {  }) end
	--: is_function(command.width, { Number }, { OfFossilDescendants })
	M.descendants = command
end

--: OfFossilDescribe = { is = "fossil describe", words = List(String), places = List(Place) }
--: extends(OfFossilDescribe, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil describe", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilDescribe })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "describe" }, list)
	 end
	--: is_function(command.call, { List(OfFossilDescribe) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilDescribe })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilDescribe })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilDescribe })
	function command.digits() return made({ "--digits" }, {}) end
	--: is_function(command.digits, {  }, { OfFossilDescribe })
	function command.dirty() return made({ "--dirty" }, {}) end
	--: is_function(command.dirty, {  }, { OfFossilDescribe })
	function command.long() return made({ "--long" }, {}) end
	--: is_function(command.long, {  }, { OfFossilDescribe })
	function command.match(value) return made({ "--match", words.text(value) }, {  }) end
	--: is_function(command.match, { String }, { OfFossilDescribe })
	M.describe = command
end

--: OfFossilDetach = { is = "fossil detach", words = List(String), places = List(Place) }
--: extends(OfFossilDetach, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil detach", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilDetach })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "detach" }, list)
	 end
	--: is_function(command.call, { List(OfFossilDetach) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilDetach })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilDetach })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilDetach })
	M.detach = command
end

--: OfFossilDiff = { is = "fossil diff", words = List(String), places = List(Place) }
--: extends(OfFossilDiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil diff", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilDiff })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "diff" }, list)
	 end
	--: is_function(command.call, { List(OfFossilDiff) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilDiff })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilDiff })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilDiff })
	function command.tk() return made({ "--tk" }, {}) end
	--: is_function(command.tk, {  }, { OfFossilDiff })
	function command.by() return made({ "--by" }, {}) end
	--: is_function(command.by, {  }, { OfFossilDiff })
	function command.b() return made({ "-b" }, {}) end
	--: is_function(command.b, {  }, { OfFossilDiff })
	function command.y() return made({ "-y" }, {}) end
	--: is_function(command.y, {  }, { OfFossilDiff })
	function command.webpage() return made({ "--webpage" }, {}) end
	--: is_function(command.webpage, {  }, { OfFossilDiff })
	function command.webpage_() return made({ "--webpage" }, {}) end
	--: is_function(command.webpage_, {  }, { OfFossilDiff })
	function command.binary(value) return made({ "--binary", words.text(value) }, {  }) end
	--: is_function(command.binary, { String }, { OfFossilDiff })
	function command.branch(value) return made({ "--branch", words.text(value) }, {  }) end
	--: is_function(command.branch, { String }, { OfFossilDiff })
	function command.brief() return made({ "--brief" }, {}) end
	--: is_function(command.brief, {  }, { OfFossilDiff })
	function command.browser() return made({ "--browser" }, {}) end
	--: is_function(command.browser, {  }, { OfFossilDiff })
	function command.ci(value) return made({ "-ci", words.text(value) }, {  }) end
	--: is_function(command.ci, { String }, { OfFossilDiff })
	function command.checkin(value) return made({ "--checkin", words.text(value) }, {  }) end
	--: is_function(command.checkin, { String }, { OfFossilDiff })
	function command.command(value) return made({ "--command", words.text(value) }, {  }) end
	--: is_function(command.command, { String }, { OfFossilDiff })
	function command.context(value) return made({ "--context", words.number(value) }, {  }) end
	--: is_function(command.context, { Number }, { OfFossilDiff })
	function command.dark() return made({ "--dark" }, {}) end
	--: is_function(command.dark, {  }, { OfFossilDiff })
	function command.diff_binary(value) return made({ "--diff-binary", words.text(value) }, {  }) end
	--: is_function(command.diff_binary, { String }, { OfFossilDiff })
	function command.exec_abs_paths() return made({ "--exec-abs-paths" }, {}) end
	--: is_function(command.exec_abs_paths, {  }, { OfFossilDiff })
	function command.exec_rel_paths() return made({ "--exec-rel-paths" }, {}) end
	--: is_function(command.exec_rel_paths, {  }, { OfFossilDiff })
	function command.from(value) return made({ "--from", words.text(value) }, {  }) end
	--: is_function(command.from, { String }, { OfFossilDiff })
	function command.ignore_all_space() return made({ "--ignore-all-space" }, {}) end
	--: is_function(command.ignore_all_space, {  }, { OfFossilDiff })
	function command.internal() return made({ "--internal" }, {}) end
	--: is_function(command.internal, {  }, { OfFossilDiff })
	function command.invert() return made({ "--invert" }, {}) end
	--: is_function(command.invert, {  }, { OfFossilDiff })
	function command.json() return made({ "--json" }, {}) end
	--: is_function(command.json, {  }, { OfFossilDiff })
	function command.linenum() return made({ "--linenum" }, {}) end
	--: is_function(command.linenum, {  }, { OfFossilDiff })
	function command.new_file() return made({ "--new-file" }, {}) end
	--: is_function(command.new_file, {  }, { OfFossilDiff })
	function command.numstat() return made({ "--numstat" }, {}) end
	--: is_function(command.numstat, {  }, { OfFossilDiff })
	function command.side_by_side() return made({ "--side-by-side" }, {}) end
	--: is_function(command.side_by_side, {  }, { OfFossilDiff })
	function command.strip_trailing_cr() return made({ "--strip-trailing-cr" }, {}) end
	--: is_function(command.strip_trailing_cr, {  }, { OfFossilDiff })
	function command.tcl() return made({ "--tcl" }, {}) end
	--: is_function(command.tcl, {  }, { OfFossilDiff })
	function command.tclsh(value) return made({ "--tclsh", value.path }, { value }) end
	--: is_function(command.tclsh, { Place }, { OfFossilDiff })
	function command.to(value) return made({ "--to", words.text(value) }, {  }) end
	--: is_function(command.to, { String }, { OfFossilDiff })
	function command.undo() return made({ "--undo" }, {}) end
	--: is_function(command.undo, {  }, { OfFossilDiff })
	function command.unified() return made({ "--unified" }, {}) end
	--: is_function(command.unified, {  }, { OfFossilDiff })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfFossilDiff })
	function command.versions() return made({ "--versions" }, {}) end
	--: is_function(command.versions, {  }, { OfFossilDiff })
	function command.width(value) return made({ "--width", words.number(value) }, {  }) end
	--: is_function(command.width, { Number }, { OfFossilDiff })
	function command.ignore_trailing_space() return made({ "--ignore-trailing-space" }, {}) end
	--: is_function(command.ignore_trailing_space, {  }, { OfFossilDiff })
	M.diff = command
end

--: OfFossilExport = { is = "fossil export", words = List(String), places = List(Place) }
--: extends(OfFossilExport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil export", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilExport })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "export" }, list)
	 end
	--: is_function(command.call, { List(OfFossilExport) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilExport })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilExport })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilExport })
	function command.git() return made({ "--git" }, {}) end
	--: is_function(command.git, {  }, { OfFossilExport })
	M.export = command
end

--: OfFossilExtras = { is = "fossil extras", words = List(String), places = List(Place) }
--: extends(OfFossilExtras, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil extras", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilExtras })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "extras" }, list)
	 end
	--: is_function(command.call, { List(OfFossilExtras) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilExtras })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilExtras })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilExtras })
	function command.abs_paths() return made({ "--abs-paths" }, {}) end
	--: is_function(command.abs_paths, {  }, { OfFossilExtras })
	function command.case_sensitive(value) return made({ "--case-sensitive", words.text(value) }, {  }) end
	--: is_function(command.case_sensitive, { String }, { OfFossilExtras })
	function command.dotfiles() return made({ "--dotfiles" }, {}) end
	--: is_function(command.dotfiles, {  }, { OfFossilExtras })
	function command.header() return made({ "--header" }, {}) end
	--: is_function(command.header, {  }, { OfFossilExtras })
	function command.ignore(value) return made({ "--ignore", words.text(value) }, {  }) end
	--: is_function(command.ignore, { String }, { OfFossilExtras })
	function command.rel_paths() return made({ "--rel-paths" }, {}) end
	--: is_function(command.rel_paths, {  }, { OfFossilExtras })
	function command.tree() return made({ "--tree" }, {}) end
	--: is_function(command.tree, {  }, { OfFossilExtras })
	M.extras = command
end

--: OfFossilFdiff = { is = "fossil fdiff", words = List(String), places = List(Place) }
--: extends(OfFossilFdiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil fdiff", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilFdiff })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "fdiff" }, list)
	 end
	--: is_function(command.call, { List(OfFossilFdiff) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilFdiff })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilFdiff })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilFdiff })
	M.fdiff = command
end

--: OfFossilFinfo = { is = "fossil finfo", words = List(String), places = List(Place) }
--: extends(OfFossilFinfo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil finfo", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilFinfo })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "finfo" }, list)
	 end
	--: is_function(command.call, { List(OfFossilFinfo) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilFinfo })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilFinfo })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilFinfo })
	function command.brief() return made({ "--brief" }, {}) end
	--: is_function(command.brief, {  }, { OfFossilFinfo })
	function command.case_sensitive(value) return made({ "--case-sensitive", words.text(value) }, {  }) end
	--: is_function(command.case_sensitive, { String }, { OfFossilFinfo })
	function command.id() return made({ "--id" }, {}) end
	--: is_function(command.id, {  }, { OfFossilFinfo })
	function command.log() return made({ "--log" }, {}) end
	--: is_function(command.log, {  }, { OfFossilFinfo })
	function command.limit(value) return made({ "--limit", words.number(value) }, {  }) end
	--: is_function(command.limit, { Number }, { OfFossilFinfo })
	function command.offset(value) return made({ "--offset", words.text(value) }, {  }) end
	--: is_function(command.offset, { String }, { OfFossilFinfo })
	function command.print() return made({ "--print" }, {}) end
	--: is_function(command.print, {  }, { OfFossilFinfo })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfFossilFinfo })
	function command.status() return made({ "--status" }, {}) end
	--: is_function(command.status, {  }, { OfFossilFinfo })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfFossilFinfo })
	function command.width(value) return made({ "--width", words.number(value) }, {  }) end
	--: is_function(command.width, { Number }, { OfFossilFinfo })
	M.finfo = command
end

--: OfFossilForget = { is = "fossil forget", words = List(String), places = List(Place) }
--: extends(OfFossilForget, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil forget", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilForget })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "forget" }, list)
	 end
	--: is_function(command.call, { List(OfFossilForget) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilForget })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilForget })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilForget })
	function command.soft() return made({ "--soft" }, {}) end
	--: is_function(command.soft, {  }, { OfFossilForget })
	function command.hard() return made({ "--hard" }, {}) end
	--: is_function(command.hard, {  }, { OfFossilForget })
	function command.case_sensitive(value) return made({ "--case-sensitive", words.text(value) }, {  }) end
	--: is_function(command.case_sensitive, { String }, { OfFossilForget })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfFossilForget })
	function command.reset() return made({ "--reset" }, {}) end
	--: is_function(command.reset, {  }, { OfFossilForget })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfFossilForget })
	M.forget = command
end

--: OfFossilFtsConfig = { is = "fossil fts-config", words = List(String), places = List(Place) }
--: extends(OfFossilFtsConfig, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil fts-config", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilFtsConfig })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "fts-config" }, list)
	 end
	--: is_function(command.call, { List(OfFossilFtsConfig) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilFtsConfig })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilFtsConfig })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilFtsConfig })
	M.fts_config = command
end

--: OfFossilFtsConfigDisable = { is = "fossil fts-config disable", words = List(String), places = List(Place) }
--: extends(OfFossilFtsConfigDisable, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil fts-config disable", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilFtsConfigDisable })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "fts-config", "disable" }, list)
	 end
	--: is_function(command.call, { List(OfFossilFtsConfigDisable) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilFtsConfigDisable })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilFtsConfigDisable })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilFtsConfigDisable })
	M.fts_config_disable = command
end

--: OfFossilFtsConfigEnable = { is = "fossil fts-config enable", words = List(String), places = List(Place) }
--: extends(OfFossilFtsConfigEnable, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil fts-config enable", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilFtsConfigEnable })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "fts-config", "enable" }, list)
	 end
	--: is_function(command.call, { List(OfFossilFtsConfigEnable) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilFtsConfigEnable })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilFtsConfigEnable })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilFtsConfigEnable })
	M.fts_config_enable = command
end

--: OfFossilFtsConfigTokenizer = { is = "fossil fts-config tokenizer", words = List(String), places = List(Place) }
--: extends(OfFossilFtsConfigTokenizer, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil fts-config tokenizer", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilFtsConfigTokenizer })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "fts-config", "tokenizer" }, list)
	 end
	--: is_function(command.call, { List(OfFossilFtsConfigTokenizer) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilFtsConfigTokenizer })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilFtsConfigTokenizer })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilFtsConfigTokenizer })
	M.fts_config_tokenizer = command
end

--: OfFossilFusefs = { is = "fossil fusefs", words = List(String), places = List(Place) }
--: extends(OfFossilFusefs, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil fusefs", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilFusefs })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "fusefs" }, list)
	 end
	--: is_function(command.call, { List(OfFossilFusefs) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilFusefs })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilFusefs })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilFusefs })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfFossilFusefs })
	M.fusefs = command
end

--: OfFossilGdiff = { is = "fossil gdiff", words = List(String), places = List(Place) }
--: extends(OfFossilGdiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil gdiff", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilGdiff })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "gdiff" }, list)
	 end
	--: is_function(command.call, { List(OfFossilGdiff) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilGdiff })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilGdiff })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilGdiff })
	function command.tk() return made({ "--tk" }, {}) end
	--: is_function(command.tk, {  }, { OfFossilGdiff })
	function command.by() return made({ "--by" }, {}) end
	--: is_function(command.by, {  }, { OfFossilGdiff })
	function command.b() return made({ "-b" }, {}) end
	--: is_function(command.b, {  }, { OfFossilGdiff })
	function command.y() return made({ "-y" }, {}) end
	--: is_function(command.y, {  }, { OfFossilGdiff })
	function command.webpage() return made({ "--webpage" }, {}) end
	--: is_function(command.webpage, {  }, { OfFossilGdiff })
	function command.webpage_() return made({ "--webpage" }, {}) end
	--: is_function(command.webpage_, {  }, { OfFossilGdiff })
	function command.binary(value) return made({ "--binary", words.text(value) }, {  }) end
	--: is_function(command.binary, { String }, { OfFossilGdiff })
	function command.branch(value) return made({ "--branch", words.text(value) }, {  }) end
	--: is_function(command.branch, { String }, { OfFossilGdiff })
	function command.brief() return made({ "--brief" }, {}) end
	--: is_function(command.brief, {  }, { OfFossilGdiff })
	function command.browser() return made({ "--browser" }, {}) end
	--: is_function(command.browser, {  }, { OfFossilGdiff })
	function command.ci(value) return made({ "-ci", words.text(value) }, {  }) end
	--: is_function(command.ci, { String }, { OfFossilGdiff })
	function command.checkin(value) return made({ "--checkin", words.text(value) }, {  }) end
	--: is_function(command.checkin, { String }, { OfFossilGdiff })
	function command.command(value) return made({ "--command", words.text(value) }, {  }) end
	--: is_function(command.command, { String }, { OfFossilGdiff })
	function command.context(value) return made({ "--context", words.number(value) }, {  }) end
	--: is_function(command.context, { Number }, { OfFossilGdiff })
	function command.dark() return made({ "--dark" }, {}) end
	--: is_function(command.dark, {  }, { OfFossilGdiff })
	function command.diff_binary(value) return made({ "--diff-binary", words.text(value) }, {  }) end
	--: is_function(command.diff_binary, { String }, { OfFossilGdiff })
	function command.exec_abs_paths() return made({ "--exec-abs-paths" }, {}) end
	--: is_function(command.exec_abs_paths, {  }, { OfFossilGdiff })
	function command.exec_rel_paths() return made({ "--exec-rel-paths" }, {}) end
	--: is_function(command.exec_rel_paths, {  }, { OfFossilGdiff })
	function command.from(value) return made({ "--from", words.text(value) }, {  }) end
	--: is_function(command.from, { String }, { OfFossilGdiff })
	function command.ignore_all_space() return made({ "--ignore-all-space" }, {}) end
	--: is_function(command.ignore_all_space, {  }, { OfFossilGdiff })
	function command.internal() return made({ "--internal" }, {}) end
	--: is_function(command.internal, {  }, { OfFossilGdiff })
	function command.invert() return made({ "--invert" }, {}) end
	--: is_function(command.invert, {  }, { OfFossilGdiff })
	function command.json() return made({ "--json" }, {}) end
	--: is_function(command.json, {  }, { OfFossilGdiff })
	function command.linenum() return made({ "--linenum" }, {}) end
	--: is_function(command.linenum, {  }, { OfFossilGdiff })
	function command.new_file() return made({ "--new-file" }, {}) end
	--: is_function(command.new_file, {  }, { OfFossilGdiff })
	function command.numstat() return made({ "--numstat" }, {}) end
	--: is_function(command.numstat, {  }, { OfFossilGdiff })
	function command.side_by_side() return made({ "--side-by-side" }, {}) end
	--: is_function(command.side_by_side, {  }, { OfFossilGdiff })
	function command.strip_trailing_cr() return made({ "--strip-trailing-cr" }, {}) end
	--: is_function(command.strip_trailing_cr, {  }, { OfFossilGdiff })
	function command.tcl() return made({ "--tcl" }, {}) end
	--: is_function(command.tcl, {  }, { OfFossilGdiff })
	function command.tclsh(value) return made({ "--tclsh", value.path }, { value }) end
	--: is_function(command.tclsh, { Place }, { OfFossilGdiff })
	function command.to(value) return made({ "--to", words.text(value) }, {  }) end
	--: is_function(command.to, { String }, { OfFossilGdiff })
	function command.undo() return made({ "--undo" }, {}) end
	--: is_function(command.undo, {  }, { OfFossilGdiff })
	function command.unified() return made({ "--unified" }, {}) end
	--: is_function(command.unified, {  }, { OfFossilGdiff })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfFossilGdiff })
	function command.versions() return made({ "--versions" }, {}) end
	--: is_function(command.versions, {  }, { OfFossilGdiff })
	function command.width(value) return made({ "--width", words.number(value) }, {  }) end
	--: is_function(command.width, { Number }, { OfFossilGdiff })
	function command.ignore_trailing_space() return made({ "--ignore-trailing-space" }, {}) end
	--: is_function(command.ignore_trailing_space, {  }, { OfFossilGdiff })
	M.gdiff = command
end

--: OfFossilGet = { is = "fossil get", words = List(String), places = List(Place) }
--: extends(OfFossilGet, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil get", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilGet })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "get" }, list)
	 end
	--: is_function(command.call, { List(OfFossilGet) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilGet })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilGet })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilGet })
	function command.dest(value) return made({ "--dest", value.path }, { value }) end
	--: is_function(command.dest, { Place }, { OfFossilGet })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfFossilGet })
	function command.list() return made({ "--list" }, {}) end
	--: is_function(command.list, {  }, { OfFossilGet })
	function command.sqlar(value) return made({ "--sqlar", words.text(value) }, {  }) end
	--: is_function(command.sqlar, { String }, { OfFossilGet })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfFossilGet })
	M.get = command
end

--: OfFossilGit = { is = "fossil git", words = List(String), places = List(Place) }
--: extends(OfFossilGit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil git", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilGit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "git" }, list)
	 end
	--: is_function(command.call, { List(OfFossilGit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilGit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilGit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilGit })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfFossilGit })
	M.git = command
end

--: OfFossilGitGit = { is = "fossil git git", words = List(String), places = List(Place) }
--: extends(OfFossilGitGit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil git git", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilGitGit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "git", "git" }, list)
	 end
	--: is_function(command.call, { List(OfFossilGitGit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilGitGit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilGitGit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilGitGit })
	function command.autopush(value) return made({ "--autopush", words.text(value) }, {  }) end
	--: is_function(command.autopush, { String }, { OfFossilGitGit })
	function command.debug(value) return made({ "--debug", value.path }, { value }) end
	--: is_function(command.debug, { Place }, { OfFossilGitGit })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfFossilGitGit })
	function command.if_mirrored() return made({ "--if-mirrored" }, {}) end
	--: is_function(command.if_mirrored, {  }, { OfFossilGitGit })
	function command.limit(value) return made({ "--limit", words.number(value) }, {  }) end
	--: is_function(command.limit, { Number }, { OfFossilGitGit })
	function command.mainbranch(value) return made({ "--mainbranch", words.text(value) }, {  }) end
	--: is_function(command.mainbranch, { String }, { OfFossilGitGit })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfFossilGitGit })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfFossilGitGit })
	M.git_git = command
end

--: OfFossilGrep = { is = "fossil grep", words = List(String), places = List(Place) }
--: extends(OfFossilGrep, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil grep", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilGrep })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "grep" }, list)
	 end
	--: is_function(command.call, { List(OfFossilGrep) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilGrep })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilGrep })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilGrep })
	function command.count() return made({ "--count" }, {}) end
	--: is_function(command.count, {  }, { OfFossilGrep })
	function command.ignore_case() return made({ "--ignore-case" }, {}) end
	--: is_function(command.ignore_case, {  }, { OfFossilGrep })
	function command.files_with_matches() return made({ "--files-with-matches" }, {}) end
	--: is_function(command.files_with_matches, {  }, { OfFossilGrep })
	function command.once() return made({ "--once" }, {}) end
	--: is_function(command.once, {  }, { OfFossilGrep })
	function command.no_messages() return made({ "--no-messages" }, {}) end
	--: is_function(command.no_messages, {  }, { OfFossilGrep })
	function command.invert_match() return made({ "--invert-match" }, {}) end
	--: is_function(command.invert_match, {  }, { OfFossilGrep })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfFossilGrep })
	M.grep = command
end

--: OfFossilHashPolicy = { is = "fossil hash-policy", words = List(String), places = List(Place) }
--: extends(OfFossilHashPolicy, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil hash-policy", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilHashPolicy })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "hash-policy" }, list)
	 end
	--: is_function(command.call, { List(OfFossilHashPolicy) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilHashPolicy })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilHashPolicy })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilHashPolicy })
	M.hash_policy = command
end

--: OfFossilHook = { is = "fossil hook", words = List(String), places = List(Place) }
--: extends(OfFossilHook, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil hook", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilHook })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "hook" }, list)
	 end
	--: is_function(command.call, { List(OfFossilHook) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilHook })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilHook })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilHook })
	function command.sequence() return made({ "--sequence" }, {}) end
	--: is_function(command.sequence, {  }, { OfFossilHook })
	M.hook = command
end

--: OfFossilHookHook = { is = "fossil hook hook", words = List(String), places = List(Place) }
--: extends(OfFossilHookHook, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil hook hook", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilHookHook })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "hook", "hook" }, list)
	 end
	--: is_function(command.call, { List(OfFossilHookHook) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilHookHook })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilHookHook })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilHookHook })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfFossilHookHook })
	function command.base_rcvid(value) return made({ "--base-rcvid", words.number(value) }, {  }) end
	--: is_function(command.base_rcvid, { Number }, { OfFossilHookHook })
	function command.new_rcvid(value) return made({ "--new-rcvid", words.text(value) }, {  }) end
	--: is_function(command.new_rcvid, { String }, { OfFossilHookHook })
	function command.aux_file(value) return made({ "--aux-file", words.text(value) }, {  }) end
	--: is_function(command.aux_file, { String }, { OfFossilHookHook })
	M.hook_hook = command
end

--: OfFossilHttp = { is = "fossil http", words = List(String), places = List(Place) }
--: extends(OfFossilHttp, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil http", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilHttp })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "http" }, list)
	 end
	--: is_function(command.call, { List(OfFossilHttp) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilHttp })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilHttp })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilHttp })
	function command.acme() return made({ "--acme" }, {}) end
	--: is_function(command.acme, {  }, { OfFossilHttp })
	function command.baseurl(value) return made({ "--baseurl", words.text(value) }, {  }) end
	--: is_function(command.baseurl, { String }, { OfFossilHttp })
	function command.cert(value) return made({ "--cert", value.path }, { value }) end
	--: is_function(command.cert, { Place }, { OfFossilHttp })
	function command.chroot(value) return made({ "--chroot", value.path }, { value }) end
	--: is_function(command.chroot, { Place }, { OfFossilHttp })
	function command.ckout_alias(value) return made({ "--ckout-alias", words.number(value) }, {  }) end
	--: is_function(command.ckout_alias, { Number }, { OfFossilHttp })
	function command.extroot(value) return made({ "--extroot", value.path }, { value }) end
	--: is_function(command.extroot, { Place }, { OfFossilHttp })
	function command.files(value) return made({ "--files", words.text(value) }, {  }) end
	--: is_function(command.files, { String }, { OfFossilHttp })
	function command.host(value) return made({ "--host", words.text(value) }, {  }) end
	--: is_function(command.host, { String }, { OfFossilHttp })
	function command.https() return made({ "--https" }, {}) end
	--: is_function(command.https, {  }, { OfFossilHttp })
	function command.in_(value) return made({ "--in", value.path }, { value }) end
	--: is_function(command.in_, { Place }, { OfFossilHttp })
	function command.ipaddr(value) return made({ "--ipaddr", words.text(value) }, {  }) end
	--: is_function(command.ipaddr, { String }, { OfFossilHttp })
	function command.jsmode(value) return made({ "--jsmode", words.text(value) }, {  }) end
	--: is_function(command.jsmode, { String }, { OfFossilHttp })
	function command.localauth() return made({ "--localauth" }, {}) end
	--: is_function(command.localauth, {  }, { OfFossilHttp })
	function command.mainmenu(value) return made({ "--mainmenu", value.path }, { value }) end
	--: is_function(command.mainmenu, { Place }, { OfFossilHttp })
	function command.nocompress() return made({ "--nocompress" }, {}) end
	--: is_function(command.nocompress, {  }, { OfFossilHttp })
	function command.nodelay() return made({ "--nodelay" }, {}) end
	--: is_function(command.nodelay, {  }, { OfFossilHttp })
	function command.nojail() return made({ "--nojail" }, {}) end
	--: is_function(command.nojail, {  }, { OfFossilHttp })
	function command.nossl() return made({ "--nossl" }, {}) end
	--: is_function(command.nossl, {  }, { OfFossilHttp })
	function command.notfound(value) return made({ "--notfound", words.text(value) }, {  }) end
	--: is_function(command.notfound, { String }, { OfFossilHttp })
	function command.out(value) return made({ "--out", value.path }, { value }) end
	--: is_function(command.out, { Place }, { OfFossilHttp })
	function command.pkey(value) return made({ "--pkey", value.path }, { value }) end
	--: is_function(command.pkey, { Place }, { OfFossilHttp })
	function command.repolist() return made({ "--repolist" }, {}) end
	--: is_function(command.repolist, {  }, { OfFossilHttp })
	function command.scgi() return made({ "--scgi" }, {}) end
	--: is_function(command.scgi, {  }, { OfFossilHttp })
	function command.skin(value) return made({ "--skin", words.text(value) }, {  }) end
	--: is_function(command.skin, { String }, { OfFossilHttp })
	function command.th_trace() return made({ "--th-trace" }, {}) end
	--: is_function(command.th_trace, {  }, { OfFossilHttp })
	function command.usepidkey() return made({ "--usepidkey" }, {}) end
	--: is_function(command.usepidkey, {  }, { OfFossilHttp })
	M.http = command
end

--: OfFossilImport = { is = "fossil import", words = List(String), places = List(Place) }
--: extends(OfFossilImport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil import", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilImport })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "import" }, list)
	 end
	--: is_function(command.call, { List(OfFossilImport) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilImport })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilImport })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilImport })
	function command.git() return made({ "--git" }, {}) end
	--: is_function(command.git, {  }, { OfFossilImport })
	function command.import_marks(value) return made({ "--import-marks", value.path }, { value }) end
	--: is_function(command.import_marks, { Place }, { OfFossilImport })
	function command.export_marks() return made({ "--export-marks" }, {}) end
	--: is_function(command.export_marks, {  }, { OfFossilImport })
	function command.rename_master(value) return made({ "--rename-master", words.text(value) }, {  }) end
	--: is_function(command.rename_master, { String }, { OfFossilImport })
	function command.use_author() return made({ "--use-author" }, {}) end
	--: is_function(command.use_author, {  }, { OfFossilImport })
	function command.attribute() return made({ "--attribute" }, {}) end
	--: is_function(command.attribute, {  }, { OfFossilImport })
	function command.svn() return made({ "--svn" }, {}) end
	--: is_function(command.svn, {  }, { OfFossilImport })
	function command.trunk(value) return made({ "--trunk", value.path }, { value }) end
	--: is_function(command.trunk, { Place }, { OfFossilImport })
	function command.branches(value) return made({ "--branches", value.path }, { value }) end
	--: is_function(command.branches, { Place }, { OfFossilImport })
	function command.tags(value) return made({ "--tags", value.path }, { value }) end
	--: is_function(command.tags, { Place }, { OfFossilImport })
	function command.base(value) return made({ "--base", value.path }, { value }) end
	--: is_function(command.base, { Place }, { OfFossilImport })
	function command.flat() return made({ "--flat" }, {}) end
	--: is_function(command.flat, {  }, { OfFossilImport })
	function command.rev_tags() return made({ "--rev-tags" }, {}) end
	--: is_function(command.rev_tags, {  }, { OfFossilImport })
	function command.no_rev_tags() return made({ "--no-rev-tags" }, {}) end
	--: is_function(command.no_rev_tags, {  }, { OfFossilImport })
	function command.rename_rev(value) return made({ "--rename-rev", words.text(value) }, {  }) end
	--: is_function(command.rename_rev, { String }, { OfFossilImport })
	function command.ignore_tree(value) return made({ "--ignore-tree", value.path }, { value }) end
	--: is_function(command.ignore_tree, { Place }, { OfFossilImport })
	function command.incremental() return made({ "--incremental" }, {}) end
	--: is_function(command.incremental, {  }, { OfFossilImport })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfFossilImport })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfFossilImport })
	function command.no_rebuild() return made({ "--no-rebuild" }, {}) end
	--: is_function(command.no_rebuild, {  }, { OfFossilImport })
	function command.no_vacuum() return made({ "--no-vacuum" }, {}) end
	--: is_function(command.no_vacuum, {  }, { OfFossilImport })
	function command.rename_trunk(value) return made({ "--rename-trunk", words.text(value) }, {  }) end
	--: is_function(command.rename_trunk, { String }, { OfFossilImport })
	function command.rename_branch(value) return made({ "--rename-branch", words.text(value) }, {  }) end
	--: is_function(command.rename_branch, { String }, { OfFossilImport })
	function command.rename_tag(value) return made({ "--rename-tag", words.text(value) }, {  }) end
	--: is_function(command.rename_tag, { String }, { OfFossilImport })
	function command.admin_user(value) return made({ "--admin-user", words.text(value) }, {  }) end
	--: is_function(command.admin_user, { String }, { OfFossilImport })
	M.import = command
end

--: OfFossilInfo = { is = "fossil info", words = List(String), places = List(Place) }
--: extends(OfFossilInfo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil info", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilInfo })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "info" }, list)
	 end
	--: is_function(command.call, { List(OfFossilInfo) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilInfo })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilInfo })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilInfo })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfFossilInfo })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfFossilInfo })
	M.info = command
end

--: OfFossilInit = { is = "fossil init", words = List(String), places = List(Place) }
--: extends(OfFossilInit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil init", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilInit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "init" }, list)
	 end
	--: is_function(command.call, { List(OfFossilInit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilInit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilInit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilInit })
	function command.template() return made({ "--template" }, {}) end
	--: is_function(command.template, {  }, { OfFossilInit })
	function command.admin_user(value) return made({ "--admin-user", words.text(value) }, {  }) end
	--: is_function(command.admin_user, { String }, { OfFossilInit })
	function command.date_override(value) return made({ "--date-override", words.text(value) }, {  }) end
	--: is_function(command.date_override, { String }, { OfFossilInit })
	function command.sha1() return made({ "--sha1" }, {}) end
	--: is_function(command.sha1, {  }, { OfFossilInit })
	function command.project_name() return made({ "--project-name" }, {}) end
	--: is_function(command.project_name, {  }, { OfFossilInit })
	function command.project_desc() return made({ "--project-desc" }, {}) end
	--: is_function(command.project_desc, {  }, { OfFossilInit })
	M.init = command
end

--: OfFossilInterwiki = { is = "fossil interwiki", words = List(String), places = List(Place) }
--: extends(OfFossilInterwiki, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil interwiki", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilInterwiki })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "interwiki" }, list)
	 end
	--: is_function(command.call, { List(OfFossilInterwiki) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilInterwiki })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilInterwiki })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilInterwiki })
	M.interwiki = command
end

--: OfFossilJson = { is = "fossil json", words = List(String), places = List(Place) }
--: extends(OfFossilJson, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil json", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilJson })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "json" }, list)
	 end
	--: is_function(command.call, { List(OfFossilJson) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilJson })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilJson })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilJson })
	M.json = command
end

--: OfFossilLeaves = { is = "fossil leaves", words = List(String), places = List(Place) }
--: extends(OfFossilLeaves, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil leaves", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilLeaves })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "leaves" }, list)
	 end
	--: is_function(command.call, { List(OfFossilLeaves) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilLeaves })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilLeaves })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilLeaves })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfFossilLeaves })
	function command.bybranch() return made({ "--bybranch" }, {}) end
	--: is_function(command.bybranch, {  }, { OfFossilLeaves })
	function command.closed() return made({ "--closed" }, {}) end
	--: is_function(command.closed, {  }, { OfFossilLeaves })
	function command.multiple() return made({ "--multiple" }, {}) end
	--: is_function(command.multiple, {  }, { OfFossilLeaves })
	function command.recompute() return made({ "--recompute" }, {}) end
	--: is_function(command.recompute, {  }, { OfFossilLeaves })
	function command.width(value) return made({ "--width", words.number(value) }, {  }) end
	--: is_function(command.width, { Number }, { OfFossilLeaves })
	M.leaves = command
end

--: OfFossilLoginGroup = { is = "fossil login-group", words = List(String), places = List(Place) }
--: extends(OfFossilLoginGroup, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil login-group", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilLoginGroup })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "login-group" }, list)
	 end
	--: is_function(command.call, { List(OfFossilLoginGroup) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilLoginGroup })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilLoginGroup })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilLoginGroup })
	M.login_group = command
end

--: OfFossilLs = { is = "fossil ls", words = List(String), places = List(Place) }
--: extends(OfFossilLs, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil ls", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilLs })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "ls" }, list)
	 end
	--: is_function(command.call, { List(OfFossilLs) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilLs })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilLs })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilLs })
	function command.age() return made({ "--age" }, {}) end
	--: is_function(command.age, {  }, { OfFossilLs })
	function command.h() return made({ "-h" }, {}) end
	--: is_function(command.h, {  }, { OfFossilLs })
	function command.H() return made({ "-H" }, {}) end
	--: is_function(command.H, {  }, { OfFossilLs })
	function command.hash() return made({ "--hash" }, {}) end
	--: is_function(command.hash, {  }, { OfFossilLs })
	function command.r(value) return made({ "-r", words.text(value) }, {  }) end
	--: is_function(command.r, { String }, { OfFossilLs })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfFossilLs })
	function command.t() return made({ "-t" }, {}) end
	--: is_function(command.t, {  }, { OfFossilLs })
	function command.tree() return made({ "--tree" }, {}) end
	--: is_function(command.tree, {  }, { OfFossilLs })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfFossilLs })
	M.ls = command
end

--: OfFossilMd5sum = { is = "fossil md5sum", words = List(String), places = List(Place) }
--: extends(OfFossilMd5sum, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil md5sum", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilMd5sum })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "md5sum" }, list)
	 end
	--: is_function(command.call, { List(OfFossilMd5sum) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilMd5sum })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilMd5sum })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilMd5sum })
	M.md5sum = command
end

--: OfFossilMerge = { is = "fossil merge", words = List(String), places = List(Place) }
--: extends(OfFossilMerge, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil merge", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilMerge })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "merge" }, list)
	 end
	--: is_function(command.call, { List(OfFossilMerge) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilMerge })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilMerge })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilMerge })
	function command.backout() return made({ "--backout" }, {}) end
	--: is_function(command.backout, {  }, { OfFossilMerge })
	function command.baseline(value) return made({ "--baseline", words.text(value) }, {  }) end
	--: is_function(command.baseline, { String }, { OfFossilMerge })
	function command.binary(value) return made({ "--binary", words.text(value) }, {  }) end
	--: is_function(command.binary, { String }, { OfFossilMerge })
	function command.cherrypick() return made({ "--cherrypick" }, {}) end
	--: is_function(command.cherrypick, {  }, { OfFossilMerge })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfFossilMerge })
	function command.force_missing() return made({ "--force-missing" }, {}) end
	--: is_function(command.force_missing, {  }, { OfFossilMerge })
	function command.integrate() return made({ "--integrate" }, {}) end
	--: is_function(command.integrate, {  }, { OfFossilMerge })
	function command.keep_merge_files() return made({ "--keep-merge-files" }, {}) end
	--: is_function(command.keep_merge_files, {  }, { OfFossilMerge })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfFossilMerge })
	function command.nosync() return made({ "--nosync" }, {}) end
	--: is_function(command.nosync, {  }, { OfFossilMerge })
	function command.noundo() return made({ "--noundo" }, {}) end
	--: is_function(command.noundo, {  }, { OfFossilMerge })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfFossilMerge })
	M.merge = command
end

--: OfFossilMergeBase = { is = "fossil merge-base", words = List(String), places = List(Place) }
--: extends(OfFossilMergeBase, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil merge-base", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilMergeBase })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "merge-base" }, list)
	 end
	--: is_function(command.call, { List(OfFossilMergeBase) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilMergeBase })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilMergeBase })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilMergeBase })
	function command.ignore_merges() return made({ "--ignore-merges" }, {}) end
	--: is_function(command.ignore_merges, {  }, { OfFossilMergeBase })
	M.merge_base = command
end

--: OfFossilMergeInfo = { is = "fossil merge-info", words = List(String), places = List(Place) }
--: extends(OfFossilMergeInfo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil merge-info", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilMergeInfo })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "merge-info" }, list)
	 end
	--: is_function(command.call, { List(OfFossilMergeInfo) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilMergeInfo })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilMergeInfo })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilMergeInfo })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfFossilMergeInfo })
	function command.context(value) return made({ "--context", words.number(value) }, {  }) end
	--: is_function(command.context, { Number }, { OfFossilMergeInfo })
	function command.dark() return made({ "--dark" }, {}) end
	--: is_function(command.dark, {  }, { OfFossilMergeInfo })
	function command.tk() return made({ "--tk" }, {}) end
	--: is_function(command.tk, {  }, { OfFossilMergeInfo })
	function command.diff12(value) return made({ "--diff12", value.path }, { value }) end
	--: is_function(command.diff12, { Place }, { OfFossilMergeInfo })
	function command.diff13(value) return made({ "--diff13", value.path }, { value }) end
	--: is_function(command.diff13, { Place }, { OfFossilMergeInfo })
	function command.diff23(value) return made({ "--diff23", value.path }, { value }) end
	--: is_function(command.diff23, { Place }, { OfFossilMergeInfo })
	function command.tcl(value) return made({ "--tcl", value.path }, { value }) end
	--: is_function(command.tcl, { Place }, { OfFossilMergeInfo })
	function command.tkdebug() return made({ "--tkdebug" }, {}) end
	--: is_function(command.tkdebug, {  }, { OfFossilMergeInfo })
	function command.script(value) return made({ "--script", value.path }, { value }) end
	--: is_function(command.script, { Place }, { OfFossilMergeInfo })
	M.merge_info = command
end

--: OfFossilMv = { is = "fossil mv", words = List(String), places = List(Place) }
--: extends(OfFossilMv, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil mv", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilMv })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "mv" }, list)
	 end
	--: is_function(command.call, { List(OfFossilMv) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilMv })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilMv })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilMv })
	function command.soft() return made({ "--soft" }, {}) end
	--: is_function(command.soft, {  }, { OfFossilMv })
	function command.hard() return made({ "--hard" }, {}) end
	--: is_function(command.hard, {  }, { OfFossilMv })
	function command.case_sensitive(value) return made({ "--case-sensitive", words.text(value) }, {  }) end
	--: is_function(command.case_sensitive, { String }, { OfFossilMv })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfFossilMv })
	M.mv = command
end

--: OfFossilOpen = { is = "fossil open", words = List(String), places = List(Place) }
--: extends(OfFossilOpen, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil open", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilOpen })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "open" }, list)
	 end
	--: is_function(command.call, { List(OfFossilOpen) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilOpen })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilOpen })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilOpen })
	function command.empty() return made({ "--empty" }, {}) end
	--: is_function(command.empty, {  }, { OfFossilOpen })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfFossilOpen })
	function command.force_missing() return made({ "--force-missing" }, {}) end
	--: is_function(command.force_missing, {  }, { OfFossilOpen })
	function command.keep() return made({ "--keep" }, {}) end
	--: is_function(command.keep, {  }, { OfFossilOpen })
	function command.nested() return made({ "--nested" }, {}) end
	--: is_function(command.nested, {  }, { OfFossilOpen })
	function command.nosync() return made({ "--nosync" }, {}) end
	--: is_function(command.nosync, {  }, { OfFossilOpen })
	function command.proxy(value) return made({ "--proxy", words.text(value) }, {  }) end
	--: is_function(command.proxy, { String }, { OfFossilOpen })
	function command.reopen(value) return made({ "--reopen", words.text(value) }, {  }) end
	--: is_function(command.reopen, { String }, { OfFossilOpen })
	function command.repodir(value) return made({ "--repodir", value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfFossilOpen })
	function command.setmtime() return made({ "--setmtime" }, {}) end
	--: is_function(command.setmtime, {  }, { OfFossilOpen })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfFossilOpen })
	function command.workdir(value) return made({ "--workdir", value.path }, { value }) end
	--: is_function(command.workdir, { Place }, { OfFossilOpen })
	M.open = command
end

--: OfFossilPatch = { is = "fossil patch", words = List(String), places = List(Place) }
--: extends(OfFossilPatch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil patch", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilPatch })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "patch" }, list)
	 end
	--: is_function(command.call, { List(OfFossilPatch) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilPatch })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilPatch })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilPatch })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfFossilPatch })
	function command.fossilcmd(value) return made({ "--fossilcmd", words.text(value) }, {  }) end
	--: is_function(command.fossilcmd, { String }, { OfFossilPatch })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfFossilPatch })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfFossilPatch })
	M.patch = command
end

--: OfFossilPatchPatch = { is = "fossil patch patch", words = List(String), places = List(Place) }
--: extends(OfFossilPatchPatch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil patch patch", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilPatchPatch })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "patch", "patch" }, list)
	 end
	--: is_function(command.call, { List(OfFossilPatchPatch) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilPatchPatch })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilPatchPatch })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilPatchPatch })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfFossilPatchPatch })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfFossilPatchPatch })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfFossilPatchPatch })
	M.patch_patch = command
end

--: OfFossilPikchr = { is = "fossil pikchr", words = List(String), places = List(Place) }
--: extends(OfFossilPikchr, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil pikchr", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilPikchr })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "pikchr" }, list)
	 end
	--: is_function(command.call, { List(OfFossilPikchr) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilPikchr })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilPikchr })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilPikchr })
	function command.div() return made({ "-div" }, {}) end
	--: is_function(command.div, {  }, { OfFossilPikchr })
	function command.div_indent() return made({ "-div-indent" }, {}) end
	--: is_function(command.div_indent, {  }, { OfFossilPikchr })
	function command.div_center() return made({ "-div-center" }, {}) end
	--: is_function(command.div_center, {  }, { OfFossilPikchr })
	function command.div_left() return made({ "-div-left" }, {}) end
	--: is_function(command.div_left, {  }, { OfFossilPikchr })
	function command.div_right() return made({ "-div-right" }, {}) end
	--: is_function(command.div_right, {  }, { OfFossilPikchr })
	function command.div_toggle() return made({ "-div-toggle" }, {}) end
	--: is_function(command.div_toggle, {  }, { OfFossilPikchr })
	function command.div_source() return made({ "-div-source" }, {}) end
	--: is_function(command.div_source, {  }, { OfFossilPikchr })
	function command.src() return made({ "-src" }, {}) end
	--: is_function(command.src, {  }, { OfFossilPikchr })
	function command.dark() return made({ "-dark" }, {}) end
	--: is_function(command.dark, {  }, { OfFossilPikchr })
	M.pikchr = command
end

--: OfFossilPraise = { is = "fossil praise", words = List(String), places = List(Place) }
--: extends(OfFossilPraise, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil praise", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilPraise })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "praise" }, list)
	 end
	--: is_function(command.call, { List(OfFossilPraise) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilPraise })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilPraise })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilPraise })
	function command.filevers() return made({ "--filevers" }, {}) end
	--: is_function(command.filevers, {  }, { OfFossilPraise })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfFossilPraise })
	function command.log() return made({ "--log" }, {}) end
	--: is_function(command.log, {  }, { OfFossilPraise })
	function command.limit(value) return made({ "--limit", words.text(value) }, {  }) end
	--: is_function(command.limit, { String }, { OfFossilPraise })
	function command.origin(value) return made({ "--origin", words.text(value) }, {  }) end
	--: is_function(command.origin, { String }, { OfFossilPraise })
	function command.t() return made({ "-t" }, {}) end
	--: is_function(command.t, {  }, { OfFossilPraise })
	function command.T() return made({ "-T" }, {}) end
	--: is_function(command.T, {  }, { OfFossilPraise })
	function command.ignore_all_space() return made({ "--ignore-all-space" }, {}) end
	--: is_function(command.ignore_all_space, {  }, { OfFossilPraise })
	function command.ignore_trailing_space() return made({ "--ignore-trailing-space" }, {}) end
	--: is_function(command.ignore_trailing_space, {  }, { OfFossilPraise })
	M.praise = command
end

--: OfFossilPublish = { is = "fossil publish", words = List(String), places = List(Place) }
--: extends(OfFossilPublish, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil publish", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilPublish })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "publish" }, list)
	 end
	--: is_function(command.call, { List(OfFossilPublish) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilPublish })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilPublish })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilPublish })
	function command.only() return made({ "--only" }, {}) end
	--: is_function(command.only, {  }, { OfFossilPublish })
	M.publish = command
end

--: OfFossilPull = { is = "fossil pull", words = List(String), places = List(Place) }
--: extends(OfFossilPull, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil pull", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilPull })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "pull" }, list)
	 end
	--: is_function(command.call, { List(OfFossilPull) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilPull })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilPull })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilPull })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfFossilPull })
	function command.httpauth(value) return made({ "--httpauth", words.text(value) }, {  }) end
	--: is_function(command.httpauth, { String }, { OfFossilPull })
	function command.from_parent_project() return made({ "--from-parent-project" }, {}) end
	--: is_function(command.from_parent_project, {  }, { OfFossilPull })
	function command.ipv4() return made({ "--ipv4" }, {}) end
	--: is_function(command.ipv4, {  }, { OfFossilPull })
	function command.no_http_compression() return made({ "--no-http-compression" }, {}) end
	--: is_function(command.no_http_compression, {  }, { OfFossilPull })
	function command.once() return made({ "--once" }, {}) end
	--: is_function(command.once, {  }, { OfFossilPull })
	function command.private() return made({ "--private" }, {}) end
	--: is_function(command.private, {  }, { OfFossilPull })
	function command.project_code(value) return made({ "--project-code", words.text(value) }, {  }) end
	--: is_function(command.project_code, { String }, { OfFossilPull })
	function command.proxy(value) return made({ "--proxy", words.text(value) }, {  }) end
	--: is_function(command.proxy, { String }, { OfFossilPull })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfFossilPull })
	function command.ssl_identity(value) return made({ "--ssl-identity", value.path }, { value }) end
	--: is_function(command.ssl_identity, { Place }, { OfFossilPull })
	function command.ssh_command(value) return made({ "--ssh-command", words.text(value) }, {  }) end
	--: is_function(command.ssh_command, { String }, { OfFossilPull })
	function command.transport_command(value) return made({ "--transport-command", words.text(value) }, {  }) end
	--: is_function(command.transport_command, { String }, { OfFossilPull })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfFossilPull })
	function command.verily() return made({ "--verily" }, {}) end
	--: is_function(command.verily, {  }, { OfFossilPull })
	M.pull = command
end

--: OfFossilPurge = { is = "fossil purge", words = List(String), places = List(Place) }
--: extends(OfFossilPurge, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil purge", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilPurge })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "purge" }, list)
	 end
	--: is_function(command.call, { List(OfFossilPurge) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilPurge })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilPurge })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilPurge })
	function command.explain() return made({ "--explain" }, {}) end
	--: is_function(command.explain, {  }, { OfFossilPurge })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfFossilPurge })
	M.purge = command
end

--: OfFossilPush = { is = "fossil push", words = List(String), places = List(Place) }
--: extends(OfFossilPush, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil push", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilPush })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "push" }, list)
	 end
	--: is_function(command.call, { List(OfFossilPush) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilPush })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilPush })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilPush })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfFossilPush })
	function command.httpauth(value) return made({ "--httpauth", words.text(value) }, {  }) end
	--: is_function(command.httpauth, { String }, { OfFossilPush })
	function command.ipv4() return made({ "--ipv4" }, {}) end
	--: is_function(command.ipv4, {  }, { OfFossilPush })
	function command.no_http_compression() return made({ "--no-http-compression" }, {}) end
	--: is_function(command.no_http_compression, {  }, { OfFossilPush })
	function command.once() return made({ "--once" }, {}) end
	--: is_function(command.once, {  }, { OfFossilPush })
	function command.proxy(value) return made({ "--proxy", words.text(value) }, {  }) end
	--: is_function(command.proxy, { String }, { OfFossilPush })
	function command.private() return made({ "--private" }, {}) end
	--: is_function(command.private, {  }, { OfFossilPush })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfFossilPush })
	function command.ssl_identity(value) return made({ "--ssl-identity", value.path }, { value }) end
	--: is_function(command.ssl_identity, { Place }, { OfFossilPush })
	function command.ssh_command(value) return made({ "--ssh-command", words.text(value) }, {  }) end
	--: is_function(command.ssh_command, { String }, { OfFossilPush })
	function command.transport_command(value) return made({ "--transport-command", words.text(value) }, {  }) end
	--: is_function(command.transport_command, { String }, { OfFossilPush })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfFossilPush })
	function command.verily() return made({ "--verily" }, {}) end
	--: is_function(command.verily, {  }, { OfFossilPush })
	M.push = command
end

--: OfFossilRebuild = { is = "fossil rebuild", words = List(String), places = List(Place) }
--: extends(OfFossilRebuild, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil rebuild", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilRebuild })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "rebuild" }, list)
	 end
	--: is_function(command.call, { List(OfFossilRebuild) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilRebuild })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilRebuild })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilRebuild })
	function command.analyze() return made({ "--analyze" }, {}) end
	--: is_function(command.analyze, {  }, { OfFossilRebuild })
	function command.cluster() return made({ "--cluster" }, {}) end
	--: is_function(command.cluster, {  }, { OfFossilRebuild })
	function command.compress() return made({ "--compress" }, {}) end
	--: is_function(command.compress, {  }, { OfFossilRebuild })
	function command.compress_only() return made({ "--compress-only" }, {}) end
	--: is_function(command.compress_only, {  }, { OfFossilRebuild })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfFossilRebuild })
	function command.ifneeded() return made({ "--ifneeded" }, {}) end
	--: is_function(command.ifneeded, {  }, { OfFossilRebuild })
	function command.index() return made({ "--index" }, {}) end
	--: is_function(command.index, {  }, { OfFossilRebuild })
	function command.noverify() return made({ "--noverify" }, {}) end
	--: is_function(command.noverify, {  }, { OfFossilRebuild })
	function command.noindex() return made({ "--noindex" }, {}) end
	--: is_function(command.noindex, {  }, { OfFossilRebuild })
	function command.pagesize(value) return made({ "--pagesize", words.number(value) }, {  }) end
	--: is_function(command.pagesize, { Number }, { OfFossilRebuild })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfFossilRebuild })
	function command.stats() return made({ "--stats" }, {}) end
	--: is_function(command.stats, {  }, { OfFossilRebuild })
	function command.vacuum() return made({ "--vacuum" }, {}) end
	--: is_function(command.vacuum, {  }, { OfFossilRebuild })
	function command.wal() return made({ "--wal" }, {}) end
	--: is_function(command.wal, {  }, { OfFossilRebuild })
	M.rebuild = command
end

--: OfFossilReconstruct = { is = "fossil reconstruct", words = List(String), places = List(Place) }
--: extends(OfFossilReconstruct, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil reconstruct", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilReconstruct })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "reconstruct" }, list)
	 end
	--: is_function(command.call, { List(OfFossilReconstruct) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilReconstruct })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilReconstruct })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilReconstruct })
	function command.keep_rid1() return made({ "--keep-rid1" }, {}) end
	--: is_function(command.keep_rid1, {  }, { OfFossilReconstruct })
	function command.keep_private() return made({ "--keep-private" }, {}) end
	--: is_function(command.keep_private, {  }, { OfFossilReconstruct })
	M.reconstruct = command
end

--: OfFossilRedo = { is = "fossil redo", words = List(String), places = List(Place) }
--: extends(OfFossilRedo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil redo", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilRedo })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "redo" }, list)
	 end
	--: is_function(command.call, { List(OfFossilRedo) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilRedo })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilRedo })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilRedo })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfFossilRedo })
	M.redo = command
end

--: OfFossilRemote = { is = "fossil remote", words = List(String), places = List(Place) }
--: extends(OfFossilRemote, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil remote", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilRemote })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "remote" }, list)
	 end
	--: is_function(command.call, { List(OfFossilRemote) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilRemote })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilRemote })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilRemote })
	M.remote = command
end

--: OfFossilRemoteRemote = { is = "fossil remote remote", words = List(String), places = List(Place) }
--: extends(OfFossilRemoteRemote, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil remote remote", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilRemoteRemote })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "remote", "remote" }, list)
	 end
	--: is_function(command.call, { List(OfFossilRemoteRemote) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilRemoteRemote })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilRemoteRemote })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilRemoteRemote })
	M.remote_remote = command
end

--: OfFossilRemoteUrl = { is = "fossil remote-url", words = List(String), places = List(Place) }
--: extends(OfFossilRemoteUrl, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil remote-url", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilRemoteUrl })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "remote-url" }, list)
	 end
	--: is_function(command.call, { List(OfFossilRemoteUrl) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilRemoteUrl })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilRemoteUrl })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilRemoteUrl })
	M.remote_url = command
end

--: OfFossilRemoteUrlRemote = { is = "fossil remote-url remote", words = List(String), places = List(Place) }
--: extends(OfFossilRemoteUrlRemote, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil remote-url remote", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilRemoteUrlRemote })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "remote-url", "remote" }, list)
	 end
	--: is_function(command.call, { List(OfFossilRemoteUrlRemote) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilRemoteUrlRemote })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilRemoteUrlRemote })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilRemoteUrlRemote })
	M.remote_url_remote = command
end

--: OfFossilRename = { is = "fossil rename", words = List(String), places = List(Place) }
--: extends(OfFossilRename, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil rename", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilRename })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "rename" }, list)
	 end
	--: is_function(command.call, { List(OfFossilRename) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilRename })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilRename })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilRename })
	function command.soft() return made({ "--soft" }, {}) end
	--: is_function(command.soft, {  }, { OfFossilRename })
	function command.hard() return made({ "--hard" }, {}) end
	--: is_function(command.hard, {  }, { OfFossilRename })
	function command.case_sensitive(value) return made({ "--case-sensitive", words.text(value) }, {  }) end
	--: is_function(command.case_sensitive, { String }, { OfFossilRename })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfFossilRename })
	M.rename = command
end

--: OfFossilRepack = { is = "fossil repack", words = List(String), places = List(Place) }
--: extends(OfFossilRepack, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil repack", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilRepack })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "repack" }, list)
	 end
	--: is_function(command.call, { List(OfFossilRepack) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilRepack })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilRepack })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilRepack })
	M.repack = command
end

--: OfFossilReparent = { is = "fossil reparent", words = List(String), places = List(Place) }
--: extends(OfFossilReparent, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil reparent", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilReparent })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "reparent" }, list)
	 end
	--: is_function(command.call, { List(OfFossilReparent) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilReparent })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilReparent })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilReparent })
	function command.test() return made({ "--test" }, {}) end
	--: is_function(command.test, {  }, { OfFossilReparent })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfFossilReparent })
	function command.date_override(value) return made({ "--date-override", words.text(value) }, {  }) end
	--: is_function(command.date_override, { String }, { OfFossilReparent })
	function command.user_override(value) return made({ "--user-override", words.text(value) }, {  }) end
	--: is_function(command.user_override, { String }, { OfFossilReparent })
	M.reparent = command
end

--: OfFossilRevert = { is = "fossil revert", words = List(String), places = List(Place) }
--: extends(OfFossilRevert, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil revert", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilRevert })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "revert" }, list)
	 end
	--: is_function(command.call, { List(OfFossilRevert) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilRevert })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilRevert })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilRevert })
	function command.noundo() return made({ "--noundo" }, {}) end
	--: is_function(command.noundo, {  }, { OfFossilRevert })
	function command.revision(value) return made({ "--revision", words.text(value) }, {  }) end
	--: is_function(command.revision, { String }, { OfFossilRevert })
	M.revert = command
end

--: OfFossilRm = { is = "fossil rm", words = List(String), places = List(Place) }
--: extends(OfFossilRm, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil rm", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilRm })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "rm" }, list)
	 end
	--: is_function(command.call, { List(OfFossilRm) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilRm })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilRm })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilRm })
	function command.soft() return made({ "--soft" }, {}) end
	--: is_function(command.soft, {  }, { OfFossilRm })
	function command.hard() return made({ "--hard" }, {}) end
	--: is_function(command.hard, {  }, { OfFossilRm })
	function command.case_sensitive(value) return made({ "--case-sensitive", words.text(value) }, {  }) end
	--: is_function(command.case_sensitive, { String }, { OfFossilRm })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfFossilRm })
	function command.reset() return made({ "--reset" }, {}) end
	--: is_function(command.reset, {  }, { OfFossilRm })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfFossilRm })
	M.rm = command
end

--: OfFossilRss = { is = "fossil rss", words = List(String), places = List(Place) }
--: extends(OfFossilRss, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil rss", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilRss })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "rss" }, list)
	 end
	--: is_function(command.call, { List(OfFossilRss) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilRss })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilRss })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilRss })
	function command.type(value) return made({ "-type" .. words.text(value) }, {  }) end
	--: is_function(command.type, { String }, { OfFossilRss })
	function command.limit(value) return made({ "-limit" .. words.text(value) }, {  }) end
	--: is_function(command.limit, { String }, { OfFossilRss })
	function command.tkt(value) return made({ "-tkt", words.text(value) }, {  }) end
	--: is_function(command.tkt, { String }, { OfFossilRss })
	function command.tag(value) return made({ "-tag", words.text(value) }, {  }) end
	--: is_function(command.tag, { String }, { OfFossilRss })
	function command.wiki(value) return made({ "-wiki", words.text(value) }, {  }) end
	--: is_function(command.wiki, { String }, { OfFossilRss })
	function command.name(value) return made({ "-name", value.path }, { value }) end
	--: is_function(command.name, { Place }, { OfFossilRss })
	function command.url(value) return made({ "-url", words.text(value) }, {  }) end
	--: is_function(command.url, { String }, { OfFossilRss })
	M.rss = command
end

--: OfFossilScrub = { is = "fossil scrub", words = List(String), places = List(Place) }
--: extends(OfFossilScrub, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil scrub", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilScrub })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "scrub" }, list)
	 end
	--: is_function(command.call, { List(OfFossilScrub) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilScrub })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilScrub })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilScrub })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfFossilScrub })
	function command.private() return made({ "--private" }, {}) end
	--: is_function(command.private, {  }, { OfFossilScrub })
	function command.verily() return made({ "--verily" }, {}) end
	--: is_function(command.verily, {  }, { OfFossilScrub })
	M.scrub = command
end

--: OfFossilSearch = { is = "fossil search", words = List(String), places = List(Place) }
--: extends(OfFossilSearch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil search", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilSearch })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "search" }, list)
	 end
	--: is_function(command.call, { List(OfFossilSearch) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilSearch })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilSearch })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilSearch })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfFossilSearch })
	function command.checkins() return made({ "--checkins" }, {}) end
	--: is_function(command.checkins, {  }, { OfFossilSearch })
	function command.docs() return made({ "--docs" }, {}) end
	--: is_function(command.docs, {  }, { OfFossilSearch })
	function command.forum() return made({ "--forum" }, {}) end
	--: is_function(command.forum, {  }, { OfFossilSearch })
	function command.bi_help() return made({ "--bi-help" }, {}) end
	--: is_function(command.bi_help, {  }, { OfFossilSearch })
	function command.highlight(value) return made({ "--highlight", words.number(value) }, {  }) end
	--: is_function(command.highlight, { Number }, { OfFossilSearch })
	function command.limit(value) return made({ "--limit", words.number(value) }, {  }) end
	--: is_function(command.limit, { Number }, { OfFossilSearch })
	function command.technotes() return made({ "--technotes" }, {}) end
	--: is_function(command.technotes, {  }, { OfFossilSearch })
	function command.tickets() return made({ "--tickets" }, {}) end
	--: is_function(command.tickets, {  }, { OfFossilSearch })
	function command.width(value) return made({ "--width", words.text(value) }, {  }) end
	--: is_function(command.width, { String }, { OfFossilSearch })
	function command.wiki() return made({ "--wiki" }, {}) end
	--: is_function(command.wiki, {  }, { OfFossilSearch })
	M.search = command
end

--: OfFossilServer = { is = "fossil server", words = List(String), places = List(Place) }
--: extends(OfFossilServer, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil server", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilServer })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "server" }, list)
	 end
	--: is_function(command.call, { List(OfFossilServer) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilServer })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilServer })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilServer })
	function command.port(value) return made({ "--port", words.text(value) }, {  }) end
	--: is_function(command.port, { String }, { OfFossilServer })
	function command.acme() return made({ "--acme" }, {}) end
	--: is_function(command.acme, {  }, { OfFossilServer })
	function command.baseurl(value) return made({ "--baseurl", words.text(value) }, {  }) end
	--: is_function(command.baseurl, { String }, { OfFossilServer })
	function command.cert(value) return made({ "--cert", value.path }, { value }) end
	--: is_function(command.cert, { Place }, { OfFossilServer })
	function command.chroot(value) return made({ "--chroot", value.path }, { value }) end
	--: is_function(command.chroot, { Place }, { OfFossilServer })
	function command.ckout_alias(value) return made({ "--ckout-alias", words.text(value) }, {  }) end
	--: is_function(command.ckout_alias, { String }, { OfFossilServer })
	function command.create() return made({ "--create" }, {}) end
	--: is_function(command.create, {  }, { OfFossilServer })
	function command.errorlog(value) return made({ "--errorlog", value.path }, { value }) end
	--: is_function(command.errorlog, { Place }, { OfFossilServer })
	function command.extpage(value) return made({ "--extpage", value.path }, { value }) end
	--: is_function(command.extpage, { Place }, { OfFossilServer })
	function command.extroot(value) return made({ "--extroot", value.path }, { value }) end
	--: is_function(command.extroot, { Place }, { OfFossilServer })
	function command.files(value) return made({ "--files", words.text(value) }, {  }) end
	--: is_function(command.files, { String }, { OfFossilServer })
	function command.fossilcmd(value) return made({ "--fossilcmd", value.path }, { value }) end
	--: is_function(command.fossilcmd, { Place }, { OfFossilServer })
	function command.from(value) return made({ "--from", value.path }, { value }) end
	--: is_function(command.from, { Place }, { OfFossilServer })
	function command.localauth() return made({ "--localauth" }, {}) end
	--: is_function(command.localauth, {  }, { OfFossilServer })
	function command.localhost() return made({ "--localhost" }, {}) end
	--: is_function(command.localhost, {  }, { OfFossilServer })
	function command.https() return made({ "--https" }, {}) end
	--: is_function(command.https, {  }, { OfFossilServer })
	function command.jsmode(value) return made({ "--jsmode", words.text(value) }, {  }) end
	--: is_function(command.jsmode, { String }, { OfFossilServer })
	function command.mainmenu(value) return made({ "--mainmenu", value.path }, { value }) end
	--: is_function(command.mainmenu, { Place }, { OfFossilServer })
	function command.max_latency(value) return made({ "--max-latency", words.number(value) }, {  }) end
	--: is_function(command.max_latency, { Number }, { OfFossilServer })
	function command.nobrowser() return made({ "--nobrowser" }, {}) end
	--: is_function(command.nobrowser, {  }, { OfFossilServer })
	function command.nocompress() return made({ "--nocompress" }, {}) end
	--: is_function(command.nocompress, {  }, { OfFossilServer })
	function command.nojail() return made({ "--nojail" }, {}) end
	--: is_function(command.nojail, {  }, { OfFossilServer })
	function command.nossl() return made({ "--nossl" }, {}) end
	--: is_function(command.nossl, {  }, { OfFossilServer })
	function command.notfound(value) return made({ "--notfound", words.text(value) }, {  }) end
	--: is_function(command.notfound, { String }, { OfFossilServer })
	function command.page(value) return made({ "--page", words.text(value) }, {  }) end
	--: is_function(command.page, { String }, { OfFossilServer })
	function command.pkey(value) return made({ "--pkey", value.path }, { value }) end
	--: is_function(command.pkey, { Place }, { OfFossilServer })
	function command.port_(value) return made({ "--port", words.text(value) }, {  }) end
	--: is_function(command.port_, { String }, { OfFossilServer })
	function command.repolist() return made({ "--repolist" }, {}) end
	--: is_function(command.repolist, {  }, { OfFossilServer })
	function command.scgi() return made({ "--scgi" }, {}) end
	--: is_function(command.scgi, {  }, { OfFossilServer })
	function command.skin(value) return made({ "--skin", words.text(value) }, {  }) end
	--: is_function(command.skin, { String }, { OfFossilServer })
	function command.socket_mode(value) return made({ "--socket-mode", words.text(value) }, {  }) end
	--: is_function(command.socket_mode, { String }, { OfFossilServer })
	function command.socket_name(value) return made({ "--socket-name", words.text(value) }, {  }) end
	--: is_function(command.socket_name, { String }, { OfFossilServer })
	function command.socket_owner(value) return made({ "--socket-owner", words.text(value) }, {  }) end
	--: is_function(command.socket_owner, { String }, { OfFossilServer })
	function command.th_trace() return made({ "--th-trace" }, {}) end
	--: is_function(command.th_trace, {  }, { OfFossilServer })
	function command.usepidkey() return made({ "--usepidkey" }, {}) end
	--: is_function(command.usepidkey, {  }, { OfFossilServer })
	M.server = command
end

--: OfFossilSettings = { is = "fossil settings", words = List(String), places = List(Place) }
--: extends(OfFossilSettings, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil settings", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilSettings })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "settings" }, list)
	 end
	--: is_function(command.call, { List(OfFossilSettings) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilSettings })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilSettings })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilSettings })
	function command.changed() return made({ "--changed" }, {}) end
	--: is_function(command.changed, {  }, { OfFossilSettings })
	function command.exact() return made({ "--exact" }, {}) end
	--: is_function(command.exact, {  }, { OfFossilSettings })
	function command.global() return made({ "--global" }, {}) end
	--: is_function(command.global, {  }, { OfFossilSettings })
	function command.value() return made({ "--value" }, {}) end
	--: is_function(command.value, {  }, { OfFossilSettings })
	M.settings = command
end

--: OfFossilSha1sum = { is = "fossil sha1sum", words = List(String), places = List(Place) }
--: extends(OfFossilSha1sum, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil sha1sum", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilSha1sum })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "sha1sum" }, list)
	 end
	--: is_function(command.call, { List(OfFossilSha1sum) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilSha1sum })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilSha1sum })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilSha1sum })
	function command.dereference() return made({ "--dereference" }, {}) end
	--: is_function(command.dereference, {  }, { OfFossilSha1sum })
	M.sha1sum = command
end

--: OfFossilSha3sum = { is = "fossil sha3sum", words = List(String), places = List(Place) }
--: extends(OfFossilSha3sum, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil sha3sum", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilSha3sum })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "sha3sum" }, list)
	 end
	--: is_function(command.call, { List(OfFossilSha3sum) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilSha3sum })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilSha3sum })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilSha3sum })
	function command._224() return made({ "--224" }, {}) end
	--: is_function(command._224, {  }, { OfFossilSha3sum })
	function command._256() return made({ "--256" }, {}) end
	--: is_function(command._256, {  }, { OfFossilSha3sum })
	function command._384() return made({ "--384" }, {}) end
	--: is_function(command._384, {  }, { OfFossilSha3sum })
	function command._512() return made({ "--512" }, {}) end
	--: is_function(command._512, {  }, { OfFossilSha3sum })
	function command.size(value) return made({ "--size", words.number(value) }, {  }) end
	--: is_function(command.size, { Number }, { OfFossilSha3sum })
	function command.dereference() return made({ "--dereference" }, {}) end
	--: is_function(command.dereference, {  }, { OfFossilSha3sum })
	M.sha3sum = command
end

--: OfFossilShell = { is = "fossil shell", words = List(String), places = List(Place) }
--: extends(OfFossilShell, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil shell", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilShell })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "shell" }, list)
	 end
	--: is_function(command.call, { List(OfFossilShell) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilShell })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilShell })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilShell })
	M.shell = command
end

--: OfFossilSql = { is = "fossil sql", words = List(String), places = List(Place) }
--: extends(OfFossilSql, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil sql", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilSql })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "sql" }, list)
	 end
	--: is_function(command.call, { List(OfFossilSql) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilSql })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilSql })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilSql })
	function command.no_repository() return made({ "--no-repository" }, {}) end
	--: is_function(command.no_repository, {  }, { OfFossilSql })
	function command.readonly() return made({ "--readonly" }, {}) end
	--: is_function(command.readonly, {  }, { OfFossilSql })
	function command.R(value) return made({ "-R", words.text(value) }, {  }) end
	--: is_function(command.R, { String }, { OfFossilSql })
	function command.test() return made({ "--test" }, {}) end
	--: is_function(command.test, {  }, { OfFossilSql })
	M.sql = command
end

--: OfFossilSqlar = { is = "fossil sqlar", words = List(String), places = List(Place) }
--: extends(OfFossilSqlar, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil sqlar", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilSqlar })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "sqlar" }, list)
	 end
	--: is_function(command.call, { List(OfFossilSqlar) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilSqlar })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilSqlar })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilSqlar })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfFossilSqlar })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfFossilSqlar })
	function command.list() return made({ "--list" }, {}) end
	--: is_function(command.list, {  }, { OfFossilSqlar })
	function command.name(value) return made({ "--name", words.text(value) }, {  }) end
	--: is_function(command.name, { String }, { OfFossilSqlar })
	function command.R(value) return made({ "-R", words.text(value) }, {  }) end
	--: is_function(command.R, { String }, { OfFossilSqlar })
	M.sqlar = command
end

--: OfFossilSqlite3 = { is = "fossil sqlite3", words = List(String), places = List(Place) }
--: extends(OfFossilSqlite3, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil sqlite3", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilSqlite3 })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "sqlite3" }, list)
	 end
	--: is_function(command.call, { List(OfFossilSqlite3) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilSqlite3 })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilSqlite3 })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilSqlite3 })
	function command.no_repository() return made({ "--no-repository" }, {}) end
	--: is_function(command.no_repository, {  }, { OfFossilSqlite3 })
	function command.readonly() return made({ "--readonly" }, {}) end
	--: is_function(command.readonly, {  }, { OfFossilSqlite3 })
	function command.R(value) return made({ "-R", words.text(value) }, {  }) end
	--: is_function(command.R, { String }, { OfFossilSqlite3 })
	function command.test() return made({ "--test" }, {}) end
	--: is_function(command.test, {  }, { OfFossilSqlite3 })
	M.sqlite3 = command
end

--: OfFossilSslConfig = { is = "fossil ssl-config", words = List(String), places = List(Place) }
--: extends(OfFossilSslConfig, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil ssl-config", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilSslConfig })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "ssl-config" }, list)
	 end
	--: is_function(command.call, { List(OfFossilSslConfig) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilSslConfig })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilSslConfig })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilSslConfig })
	M.ssl_config = command
end

--: OfFossilSslConfigRemoveException = { is = "fossil ssl-config remove-exception", words = List(String), places = List(Place) }
--: extends(OfFossilSslConfigRemoveException, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil ssl-config remove-exception", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilSslConfigRemoveException })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "ssl-config", "remove-exception" }, list)
	 end
	--: is_function(command.call, { List(OfFossilSslConfigRemoveException) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilSslConfigRemoveException })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilSslConfigRemoveException })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilSslConfigRemoveException })
	M.ssl_config_remove_exception = command
end

--: OfFossilStash = { is = "fossil stash", words = List(String), places = List(Place) }
--: extends(OfFossilStash, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil stash", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilStash })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "stash" }, list)
	 end
	--: is_function(command.call, { List(OfFossilStash) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilStash })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilStash })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilStash })
	function command.editor(value) return made({ "--editor", words.text(value) }, {  }) end
	--: is_function(command.editor, { String }, { OfFossilStash })
	function command.comment(value) return made({ "--comment", words.text(value) }, {  }) end
	--: is_function(command.comment, { String }, { OfFossilStash })
	M.stash = command
end

--: OfFossilStatus = { is = "fossil status", words = List(String), places = List(Place) }
--: extends(OfFossilStatus, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil status", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilStatus })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "status" }, list)
	 end
	--: is_function(command.call, { List(OfFossilStatus) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilStatus })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilStatus })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilStatus })
	function command.no_classify(value) return made({ "--no-classify", words.text(value) }, {  }) end
	--: is_function(command.no_classify, { String }, { OfFossilStatus })
	function command.updated() return made({ "--updated" }, {}) end
	--: is_function(command.updated, {  }, { OfFossilStatus })
	function command.abs_paths() return made({ "--abs-paths" }, {}) end
	--: is_function(command.abs_paths, {  }, { OfFossilStatus })
	function command.brief() return made({ "--brief" }, {}) end
	--: is_function(command.brief, {  }, { OfFossilStatus })
	function command.rel_paths() return made({ "--rel-paths" }, {}) end
	--: is_function(command.rel_paths, {  }, { OfFossilStatus })
	function command.hash() return made({ "--hash" }, {}) end
	--: is_function(command.hash, {  }, { OfFossilStatus })
	function command.case_sensitive(value) return made({ "--case-sensitive", words.text(value) }, {  }) end
	--: is_function(command.case_sensitive, { String }, { OfFossilStatus })
	function command.dotfiles() return made({ "--dotfiles" }, {}) end
	--: is_function(command.dotfiles, {  }, { OfFossilStatus })
	function command.ignore(value) return made({ "--ignore", words.text(value) }, {  }) end
	--: is_function(command.ignore, { String }, { OfFossilStatus })
	function command.header() return made({ "--header" }, {}) end
	--: is_function(command.header, {  }, { OfFossilStatus })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfFossilStatus })
	function command.classify() return made({ "--classify" }, {}) end
	--: is_function(command.classify, {  }, { OfFossilStatus })
	function command.no_classify_() return made({ "--no-classify" }, {}) end
	--: is_function(command.no_classify_, {  }, { OfFossilStatus })
	function command.edited() return made({ "--edited" }, {}) end
	--: is_function(command.edited, {  }, { OfFossilStatus })
	function command.changed() return made({ "--changed" }, {}) end
	--: is_function(command.changed, {  }, { OfFossilStatus })
	function command.missing() return made({ "--missing" }, {}) end
	--: is_function(command.missing, {  }, { OfFossilStatus })
	function command.added() return made({ "--added" }, {}) end
	--: is_function(command.added, {  }, { OfFossilStatus })
	function command.deleted() return made({ "--deleted" }, {}) end
	--: is_function(command.deleted, {  }, { OfFossilStatus })
	function command.renamed() return made({ "--renamed" }, {}) end
	--: is_function(command.renamed, {  }, { OfFossilStatus })
	function command.conflict() return made({ "--conflict" }, {}) end
	--: is_function(command.conflict, {  }, { OfFossilStatus })
	function command.meta() return made({ "--meta" }, {}) end
	--: is_function(command.meta, {  }, { OfFossilStatus })
	function command.unchanged() return made({ "--unchanged" }, {}) end
	--: is_function(command.unchanged, {  }, { OfFossilStatus })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfFossilStatus })
	function command.extra() return made({ "--extra" }, {}) end
	--: is_function(command.extra, {  }, { OfFossilStatus })
	function command.differ() return made({ "--differ" }, {}) end
	--: is_function(command.differ, {  }, { OfFossilStatus })
	function command.merge() return made({ "--merge" }, {}) end
	--: is_function(command.merge, {  }, { OfFossilStatus })
	function command.no_merge() return made({ "--no-merge" }, {}) end
	--: is_function(command.no_merge, {  }, { OfFossilStatus })
	M.status = command
end

--: OfFossilSync = { is = "fossil sync", words = List(String), places = List(Place) }
--: extends(OfFossilSync, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil sync", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilSync })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "sync" }, list)
	 end
	--: is_function(command.call, { List(OfFossilSync) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilSync })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilSync })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilSync })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfFossilSync })
	function command.httpauth(value) return made({ "--httpauth", words.text(value) }, {  }) end
	--: is_function(command.httpauth, { String }, { OfFossilSync })
	function command.ipv4() return made({ "--ipv4" }, {}) end
	--: is_function(command.ipv4, {  }, { OfFossilSync })
	function command.no_http_compression() return made({ "--no-http-compression" }, {}) end
	--: is_function(command.no_http_compression, {  }, { OfFossilSync })
	function command.once() return made({ "--once" }, {}) end
	--: is_function(command.once, {  }, { OfFossilSync })
	function command.ping() return made({ "--ping" }, {}) end
	--: is_function(command.ping, {  }, { OfFossilSync })
	function command.proxy(value) return made({ "--proxy", words.text(value) }, {  }) end
	--: is_function(command.proxy, { String }, { OfFossilSync })
	function command.private() return made({ "--private" }, {}) end
	--: is_function(command.private, {  }, { OfFossilSync })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfFossilSync })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfFossilSync })
	function command.ssl_identity(value) return made({ "--ssl-identity", value.path }, { value }) end
	--: is_function(command.ssl_identity, { Place }, { OfFossilSync })
	function command.ssh_command(value) return made({ "--ssh-command", words.text(value) }, {  }) end
	--: is_function(command.ssh_command, { String }, { OfFossilSync })
	function command.transport_command(value) return made({ "--transport-command", words.text(value) }, {  }) end
	--: is_function(command.transport_command, { String }, { OfFossilSync })
	function command.unversioned() return made({ "--unversioned" }, {}) end
	--: is_function(command.unversioned, {  }, { OfFossilSync })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfFossilSync })
	function command.verily() return made({ "--verily" }, {}) end
	--: is_function(command.verily, {  }, { OfFossilSync })
	M.sync = command
end

--: OfFossilSystem = { is = "fossil system", words = List(String), places = List(Place) }
--: extends(OfFossilSystem, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil system", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilSystem })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "system" }, list)
	 end
	--: is_function(command.call, { List(OfFossilSystem) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilSystem })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilSystem })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilSystem })
	M.system = command
end

--: OfFossilTag = { is = "fossil tag", words = List(String), places = List(Place) }
--: extends(OfFossilTag, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil tag", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilTag })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "tag" }, list)
	 end
	--: is_function(command.call, { List(OfFossilTag) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilTag })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilTag })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilTag })
	function command.date_override(value) return made({ "--date-override", words.text(value) }, {  }) end
	--: is_function(command.date_override, { String }, { OfFossilTag })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfFossilTag })
	function command.propagate() return made({ "--propagate" }, {}) end
	--: is_function(command.propagate, {  }, { OfFossilTag })
	function command.raw_() return made({ "--raw" }, {}) end
	--: is_function(command.raw_, {  }, { OfFossilTag })
	function command.user_override(value) return made({ "--user-override", words.text(value) }, {  }) end
	--: is_function(command.user_override, { String }, { OfFossilTag })
	function command.limit(value) return made({ "--limit", words.number(value) }, {  }) end
	--: is_function(command.limit, { Number }, { OfFossilTag })
	function command.type(value) return made({ "--type", words.text(value) }, {  }) end
	--: is_function(command.type, { String }, { OfFossilTag })
	function command.inverse() return made({ "--inverse" }, {}) end
	--: is_function(command.inverse, {  }, { OfFossilTag })
	function command.prefix() return made({ "--prefix" }, {}) end
	--: is_function(command.prefix, {  }, { OfFossilTag })
	function command.sep(value) return made({ "--sep", words.text(value) }, {  }) end
	--: is_function(command.sep, { String }, { OfFossilTag })
	function command.tagtype(value) return made({ "--tagtype", words.text(value) }, {  }) end
	--: is_function(command.tagtype, { String }, { OfFossilTag })
	function command.values() return made({ "--values" }, {}) end
	--: is_function(command.values, {  }, { OfFossilTag })
	M.tag = command
end

--: OfFossilTarball = { is = "fossil tarball", words = List(String), places = List(Place) }
--: extends(OfFossilTarball, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil tarball", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilTarball })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "tarball" }, list)
	 end
	--: is_function(command.call, { List(OfFossilTarball) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilTarball })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilTarball })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilTarball })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfFossilTarball })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfFossilTarball })
	function command.list() return made({ "--list" }, {}) end
	--: is_function(command.list, {  }, { OfFossilTarball })
	function command.name(value) return made({ "--name", words.text(value) }, {  }) end
	--: is_function(command.name, { String }, { OfFossilTarball })
	function command.R(value) return made({ "-R", words.text(value) }, {  }) end
	--: is_function(command.R, { String }, { OfFossilTarball })
	M.tarball = command
end

--: OfFossilTicket = { is = "fossil ticket", words = List(String), places = List(Place) }
--: extends(OfFossilTicket, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil ticket", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilTicket })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "ticket" }, list)
	 end
	--: is_function(command.call, { List(OfFossilTicket) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilTicket })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilTicket })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilTicket })
	function command.limit(value) return made({ "--limit", words.text(value) }, {  }) end
	--: is_function(command.limit, { String }, { OfFossilTicket })
	function command.quote() return made({ "--quote" }, {}) end
	--: is_function(command.quote, {  }, { OfFossilTicket })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfFossilTicket })
	M.ticket = command
end

--: OfFossilTimeline = { is = "fossil timeline", words = List(String), places = List(Place) }
--: extends(OfFossilTimeline, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil timeline", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilTimeline })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "timeline" }, list)
	 end
	--: is_function(command.call, { List(OfFossilTimeline) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilTimeline })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilTimeline })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilTimeline })
	function command.format(value) return made({ "--format", words.text(value) }, {  }) end
	--: is_function(command.format, { String }, { OfFossilTimeline })
	function command.branch(value) return made({ "--branch", words.text(value) }, {  }) end
	--: is_function(command.branch, { String }, { OfFossilTimeline })
	function command.current_branch() return made({ "--current-branch" }, {}) end
	--: is_function(command.current_branch, {  }, { OfFossilTimeline })
	function command.oneline() return made({ "--oneline" }, {}) end
	--: is_function(command.oneline, {  }, { OfFossilTimeline })
	function command.medium() return made({ "--medium" }, {}) end
	--: is_function(command.medium, {  }, { OfFossilTimeline })
	function command.full() return made({ "--full" }, {}) end
	--: is_function(command.full, {  }, { OfFossilTimeline })
	function command.limit(value) return made({ "--limit", words.number(value) }, {  }) end
	--: is_function(command.limit, { Number }, { OfFossilTimeline })
	function command.offset(value) return made({ "--offset", words.text(value) }, {  }) end
	--: is_function(command.offset, { String }, { OfFossilTimeline })
	function command.path_(value) return made({ "--path", value.path }, { value }) end
	--: is_function(command.path_, { Place }, { OfFossilTimeline })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfFossilTimeline })
	function command.reverse() return made({ "--reverse" }, {}) end
	--: is_function(command.reverse, {  }, { OfFossilTimeline })
	function command.R(value) return made({ "-R", value.path }, { value }) end
	--: is_function(command.R, { Place }, { OfFossilTimeline })
	function command.sql() return made({ "--sql" }, {}) end
	--: is_function(command.sql, {  }, { OfFossilTimeline })
	function command.type(value) return made({ "--type", words.text(value) }, {  }) end
	--: is_function(command.type, { String }, { OfFossilTimeline })
	function command.for_user(value) return made({ "--for-user", words.text(value) }, {  }) end
	--: is_function(command.for_user, { String }, { OfFossilTimeline })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfFossilTimeline })
	function command.width(value) return made({ "--width", words.number(value) }, {  }) end
	--: is_function(command.width, { Number }, { OfFossilTimeline })
	M.timeline = command
end

--: OfFossilTlsConfig = { is = "fossil tls-config", words = List(String), places = List(Place) }
--: extends(OfFossilTlsConfig, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil tls-config", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilTlsConfig })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "tls-config" }, list)
	 end
	--: is_function(command.call, { List(OfFossilTlsConfig) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilTlsConfig })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilTlsConfig })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilTlsConfig })
	M.tls_config = command
end

--: OfFossilTlsConfigRemoveException = { is = "fossil tls-config remove-exception", words = List(String), places = List(Place) }
--: extends(OfFossilTlsConfigRemoveException, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil tls-config remove-exception", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilTlsConfigRemoveException })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "tls-config", "remove-exception" }, list)
	 end
	--: is_function(command.call, { List(OfFossilTlsConfigRemoveException) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilTlsConfigRemoveException })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilTlsConfigRemoveException })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilTlsConfigRemoveException })
	M.tls_config_remove_exception = command
end

--: OfFossilTouch = { is = "fossil touch", words = List(String), places = List(Place) }
--: extends(OfFossilTouch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil touch", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilTouch })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "touch" }, list)
	 end
	--: is_function(command.call, { List(OfFossilTouch) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilTouch })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilTouch })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilTouch })
	function command.now() return made({ "--now" }, {}) end
	--: is_function(command.now, {  }, { OfFossilTouch })
	function command.checkin() return made({ "--checkin" }, {}) end
	--: is_function(command.checkin, {  }, { OfFossilTouch })
	function command.checkout() return made({ "--checkout" }, {}) end
	--: is_function(command.checkout, {  }, { OfFossilTouch })
	function command.g(value) return made({ "-g", words.text(value) }, {  }) end
	--: is_function(command.g, { String }, { OfFossilTouch })
	function command.G(value) return made({ "-G", words.text(value) }, {  }) end
	--: is_function(command.G, { String }, { OfFossilTouch })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfFossilTouch })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfFossilTouch })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfFossilTouch })
	M.touch = command
end

--: OfFossilTree = { is = "fossil tree", words = List(String), places = List(Place) }
--: extends(OfFossilTree, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil tree", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilTree })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "tree" }, list)
	 end
	--: is_function(command.call, { List(OfFossilTree) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilTree })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilTree })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilTree })
	function command.r(value) return made({ "-r", words.text(value) }, {  }) end
	--: is_function(command.r, { String }, { OfFossilTree })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfFossilTree })
	M.tree = command
end

--: OfFossilUi = { is = "fossil ui", words = List(String), places = List(Place) }
--: extends(OfFossilUi, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil ui", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilUi })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "ui" }, list)
	 end
	--: is_function(command.call, { List(OfFossilUi) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilUi })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilUi })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilUi })
	function command.port(value) return made({ "--port", words.text(value) }, {  }) end
	--: is_function(command.port, { String }, { OfFossilUi })
	function command.acme() return made({ "--acme" }, {}) end
	--: is_function(command.acme, {  }, { OfFossilUi })
	function command.baseurl(value) return made({ "--baseurl", words.text(value) }, {  }) end
	--: is_function(command.baseurl, { String }, { OfFossilUi })
	function command.cert(value) return made({ "--cert", value.path }, { value }) end
	--: is_function(command.cert, { Place }, { OfFossilUi })
	function command.chroot(value) return made({ "--chroot", value.path }, { value }) end
	--: is_function(command.chroot, { Place }, { OfFossilUi })
	function command.ckout_alias(value) return made({ "--ckout-alias", words.text(value) }, {  }) end
	--: is_function(command.ckout_alias, { String }, { OfFossilUi })
	function command.create() return made({ "--create" }, {}) end
	--: is_function(command.create, {  }, { OfFossilUi })
	function command.errorlog(value) return made({ "--errorlog", value.path }, { value }) end
	--: is_function(command.errorlog, { Place }, { OfFossilUi })
	function command.extpage(value) return made({ "--extpage", value.path }, { value }) end
	--: is_function(command.extpage, { Place }, { OfFossilUi })
	function command.extroot(value) return made({ "--extroot", value.path }, { value }) end
	--: is_function(command.extroot, { Place }, { OfFossilUi })
	function command.files(value) return made({ "--files", words.text(value) }, {  }) end
	--: is_function(command.files, { String }, { OfFossilUi })
	function command.fossilcmd(value) return made({ "--fossilcmd", value.path }, { value }) end
	--: is_function(command.fossilcmd, { Place }, { OfFossilUi })
	function command.from(value) return made({ "--from", value.path }, { value }) end
	--: is_function(command.from, { Place }, { OfFossilUi })
	function command.localauth() return made({ "--localauth" }, {}) end
	--: is_function(command.localauth, {  }, { OfFossilUi })
	function command.localhost() return made({ "--localhost" }, {}) end
	--: is_function(command.localhost, {  }, { OfFossilUi })
	function command.https() return made({ "--https" }, {}) end
	--: is_function(command.https, {  }, { OfFossilUi })
	function command.jsmode(value) return made({ "--jsmode", words.text(value) }, {  }) end
	--: is_function(command.jsmode, { String }, { OfFossilUi })
	function command.mainmenu(value) return made({ "--mainmenu", value.path }, { value }) end
	--: is_function(command.mainmenu, { Place }, { OfFossilUi })
	function command.max_latency(value) return made({ "--max-latency", words.number(value) }, {  }) end
	--: is_function(command.max_latency, { Number }, { OfFossilUi })
	function command.nobrowser() return made({ "--nobrowser" }, {}) end
	--: is_function(command.nobrowser, {  }, { OfFossilUi })
	function command.nocompress() return made({ "--nocompress" }, {}) end
	--: is_function(command.nocompress, {  }, { OfFossilUi })
	function command.nojail() return made({ "--nojail" }, {}) end
	--: is_function(command.nojail, {  }, { OfFossilUi })
	function command.nossl() return made({ "--nossl" }, {}) end
	--: is_function(command.nossl, {  }, { OfFossilUi })
	function command.notfound(value) return made({ "--notfound", words.text(value) }, {  }) end
	--: is_function(command.notfound, { String }, { OfFossilUi })
	function command.page(value) return made({ "--page", words.text(value) }, {  }) end
	--: is_function(command.page, { String }, { OfFossilUi })
	function command.pkey(value) return made({ "--pkey", value.path }, { value }) end
	--: is_function(command.pkey, { Place }, { OfFossilUi })
	function command.port_(value) return made({ "--port", words.text(value) }, {  }) end
	--: is_function(command.port_, { String }, { OfFossilUi })
	function command.repolist() return made({ "--repolist" }, {}) end
	--: is_function(command.repolist, {  }, { OfFossilUi })
	function command.scgi() return made({ "--scgi" }, {}) end
	--: is_function(command.scgi, {  }, { OfFossilUi })
	function command.skin(value) return made({ "--skin", words.text(value) }, {  }) end
	--: is_function(command.skin, { String }, { OfFossilUi })
	function command.socket_mode(value) return made({ "--socket-mode", words.text(value) }, {  }) end
	--: is_function(command.socket_mode, { String }, { OfFossilUi })
	function command.socket_name(value) return made({ "--socket-name", words.text(value) }, {  }) end
	--: is_function(command.socket_name, { String }, { OfFossilUi })
	function command.socket_owner(value) return made({ "--socket-owner", words.text(value) }, {  }) end
	--: is_function(command.socket_owner, { String }, { OfFossilUi })
	function command.th_trace() return made({ "--th-trace" }, {}) end
	--: is_function(command.th_trace, {  }, { OfFossilUi })
	function command.usepidkey() return made({ "--usepidkey" }, {}) end
	--: is_function(command.usepidkey, {  }, { OfFossilUi })
	M.ui = command
end

--: OfFossilUndo = { is = "fossil undo", words = List(String), places = List(Place) }
--: extends(OfFossilUndo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil undo", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilUndo })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "undo" }, list)
	 end
	--: is_function(command.call, { List(OfFossilUndo) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilUndo })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilUndo })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilUndo })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfFossilUndo })
	M.undo = command
end

--: OfFossilUnpublished = { is = "fossil unpublished", words = List(String), places = List(Place) }
--: extends(OfFossilUnpublished, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil unpublished", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilUnpublished })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "unpublished" }, list)
	 end
	--: is_function(command.call, { List(OfFossilUnpublished) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilUnpublished })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilUnpublished })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilUnpublished })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfFossilUnpublished })
	M.unpublished = command
end

--: OfFossilUnset = { is = "fossil unset", words = List(String), places = List(Place) }
--: extends(OfFossilUnset, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil unset", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilUnset })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "unset" }, list)
	 end
	--: is_function(command.call, { List(OfFossilUnset) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilUnset })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilUnset })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilUnset })
	function command.changed() return made({ "--changed" }, {}) end
	--: is_function(command.changed, {  }, { OfFossilUnset })
	function command.exact() return made({ "--exact" }, {}) end
	--: is_function(command.exact, {  }, { OfFossilUnset })
	function command.global() return made({ "--global" }, {}) end
	--: is_function(command.global, {  }, { OfFossilUnset })
	function command.value() return made({ "--value" }, {}) end
	--: is_function(command.value, {  }, { OfFossilUnset })
	M.unset = command
end

--: OfFossilUnversioned = { is = "fossil unversioned", words = List(String), places = List(Place) }
--: extends(OfFossilUnversioned, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil unversioned", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilUnversioned })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "unversioned" }, list)
	 end
	--: is_function(command.call, { List(OfFossilUnversioned) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilUnversioned })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilUnversioned })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilUnversioned })
	function command.glob(value) return made({ "--glob", words.text(value) }, {  }) end
	--: is_function(command.glob, { String }, { OfFossilUnversioned })
	function command.like(value) return made({ "--like", words.text(value) }, {  }) end
	--: is_function(command.like, { String }, { OfFossilUnversioned })
	function command.l() return made({ "-l" }, {}) end
	--: is_function(command.l, {  }, { OfFossilUnversioned })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfFossilUnversioned })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfFossilUnversioned })
	function command.proxy(value) return made({ "--proxy", words.text(value) }, {  }) end
	--: is_function(command.proxy, { String }, { OfFossilUnversioned })
	function command.mtime(value) return made({ "--mtime", words.text(value) }, {  }) end
	--: is_function(command.mtime, { String }, { OfFossilUnversioned })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfFossilUnversioned })
	M.unversioned = command
end

--: OfFossilUnversionedAdd = { is = "fossil unversioned add", words = List(String), places = List(Place) }
--: extends(OfFossilUnversionedAdd, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil unversioned add", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilUnversionedAdd })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "unversioned", "add" }, list)
	 end
	--: is_function(command.call, { List(OfFossilUnversionedAdd) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilUnversionedAdd })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilUnversionedAdd })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilUnversionedAdd })
	function command.as() return made({ "--as" }, {}) end
	--: is_function(command.as, {  }, { OfFossilUnversionedAdd })
	M.unversioned_add = command
end

--: OfFossilUnversionedCat = { is = "fossil unversioned cat", words = List(String), places = List(Place) }
--: extends(OfFossilUnversionedCat, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil unversioned cat", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilUnversionedCat })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "unversioned", "cat" }, list)
	 end
	--: is_function(command.call, { List(OfFossilUnversionedCat) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilUnversionedCat })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilUnversionedCat })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilUnversionedCat })
	M.unversioned_cat = command
end

--: OfFossilUnversionedEdit = { is = "fossil unversioned edit", words = List(String), places = List(Place) }
--: extends(OfFossilUnversionedEdit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil unversioned edit", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilUnversionedEdit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "unversioned", "edit" }, list)
	 end
	--: is_function(command.call, { List(OfFossilUnversionedEdit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilUnversionedEdit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilUnversionedEdit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilUnversionedEdit })
	function command.editor(value) return made({ "--editor", words.text(value) }, {  }) end
	--: is_function(command.editor, { String }, { OfFossilUnversionedEdit })
	M.unversioned_edit = command
end

--: OfFossilUnversionedExport = { is = "fossil unversioned export", words = List(String), places = List(Place) }
--: extends(OfFossilUnversionedExport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil unversioned export", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilUnversionedExport })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "unversioned", "export" }, list)
	 end
	--: is_function(command.call, { List(OfFossilUnversionedExport) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilUnversionedExport })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilUnversionedExport })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilUnversionedExport })
	M.unversioned_export = command
end

--: OfFossilUnversionedList = { is = "fossil unversioned list", words = List(String), places = List(Place) }
--: extends(OfFossilUnversionedList, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil unversioned list", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilUnversionedList })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "unversioned", "list" }, list)
	 end
	--: is_function(command.call, { List(OfFossilUnversionedList) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilUnversionedList })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilUnversionedList })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilUnversionedList })
	function command.glob(value) return made({ "--glob", words.text(value) }, {  }) end
	--: is_function(command.glob, { String }, { OfFossilUnversionedList })
	function command.like(value) return made({ "--like", words.text(value) }, {  }) end
	--: is_function(command.like, { String }, { OfFossilUnversionedList })
	function command.l() return made({ "-l" }, {}) end
	--: is_function(command.l, {  }, { OfFossilUnversionedList })
	M.unversioned_list = command
end

--: OfFossilUnversionedOf = { is = "fossil unversioned of", words = List(String), places = List(Place) }
--: extends(OfFossilUnversionedOf, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil unversioned of", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilUnversionedOf })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "unversioned", "of" }, list)
	 end
	--: is_function(command.call, { List(OfFossilUnversionedOf) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilUnversionedOf })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilUnversionedOf })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilUnversionedOf })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfFossilUnversionedOf })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfFossilUnversionedOf })
	function command.proxy(value) return made({ "--proxy", words.text(value) }, {  }) end
	--: is_function(command.proxy, { String }, { OfFossilUnversionedOf })
	M.unversioned_of = command
end

--: OfFossilUnversionedRevert = { is = "fossil unversioned revert", words = List(String), places = List(Place) }
--: extends(OfFossilUnversionedRevert, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil unversioned revert", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilUnversionedRevert })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "unversioned", "revert" }, list)
	 end
	--: is_function(command.call, { List(OfFossilUnversionedRevert) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilUnversionedRevert })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilUnversionedRevert })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilUnversionedRevert })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfFossilUnversionedRevert })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfFossilUnversionedRevert })
	function command.proxy(value) return made({ "--proxy", words.text(value) }, {  }) end
	--: is_function(command.proxy, { String }, { OfFossilUnversionedRevert })
	M.unversioned_revert = command
end

--: OfFossilUnversionedSync = { is = "fossil unversioned sync", words = List(String), places = List(Place) }
--: extends(OfFossilUnversionedSync, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil unversioned sync", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilUnversionedSync })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "unversioned", "sync" }, list)
	 end
	--: is_function(command.call, { List(OfFossilUnversionedSync) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilUnversionedSync })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilUnversionedSync })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilUnversionedSync })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfFossilUnversionedSync })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfFossilUnversionedSync })
	function command.proxy(value) return made({ "--proxy", words.text(value) }, {  }) end
	--: is_function(command.proxy, { String }, { OfFossilUnversionedSync })
	M.unversioned_sync = command
end

--: OfFossilUnversionedTouch = { is = "fossil unversioned touch", words = List(String), places = List(Place) }
--: extends(OfFossilUnversionedTouch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil unversioned touch", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilUnversionedTouch })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "unversioned", "touch" }, list)
	 end
	--: is_function(command.call, { List(OfFossilUnversionedTouch) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilUnversionedTouch })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilUnversionedTouch })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilUnversionedTouch })
	M.unversioned_touch = command
end

--: OfFossilUpdate = { is = "fossil update", words = List(String), places = List(Place) }
--: extends(OfFossilUpdate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil update", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilUpdate })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "update" }, list)
	 end
	--: is_function(command.call, { List(OfFossilUpdate) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilUpdate })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilUpdate })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilUpdate })
	function command.case_sensitive(value) return made({ "--case-sensitive", words.text(value) }, {  }) end
	--: is_function(command.case_sensitive, { String }, { OfFossilUpdate })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfFossilUpdate })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfFossilUpdate })
	function command.force_missing() return made({ "--force-missing" }, {}) end
	--: is_function(command.force_missing, {  }, { OfFossilUpdate })
	function command.keep_merge_files() return made({ "--keep-merge-files" }, {}) end
	--: is_function(command.keep_merge_files, {  }, { OfFossilUpdate })
	function command.latest() return made({ "--latest" }, {}) end
	--: is_function(command.latest, {  }, { OfFossilUpdate })
	function command.nosync() return made({ "--nosync" }, {}) end
	--: is_function(command.nosync, {  }, { OfFossilUpdate })
	function command.proxy(value) return made({ "--proxy", words.text(value) }, {  }) end
	--: is_function(command.proxy, { String }, { OfFossilUpdate })
	function command.setmtime() return made({ "--setmtime" }, {}) end
	--: is_function(command.setmtime, {  }, { OfFossilUpdate })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfFossilUpdate })
	function command.width(value) return made({ "--width", words.text(value) }, {  }) end
	--: is_function(command.width, { String }, { OfFossilUpdate })
	M.update = command
end

--: OfFossilUser = { is = "fossil user", words = List(String), places = List(Place) }
--: extends(OfFossilUser, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil user", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilUser })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "user" }, list)
	 end
	--: is_function(command.call, { List(OfFossilUser) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilUser })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilUser })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilUser })
	function command.R() return made({ "-R" }, {}) end
	--: is_function(command.R, {  }, { OfFossilUser })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfFossilUser })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfFossilUser })
	M.user = command
end

--: OfFossilVersion = { is = "fossil version", words = List(String), places = List(Place) }
--: extends(OfFossilVersion, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil version", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilVersion })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "version" }, list)
	 end
	--: is_function(command.call, { List(OfFossilVersion) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilVersion })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilVersion })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilVersion })
	function command.v() return made({ "-v" }, {}) end
	--: is_function(command.v, {  }, { OfFossilVersion })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfFossilVersion })
	M.version = command
end

--: OfFossilWhatis = { is = "fossil whatis", words = List(String), places = List(Place) }
--: extends(OfFossilWhatis, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil whatis", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilWhatis })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "whatis" }, list)
	 end
	--: is_function(command.call, { List(OfFossilWhatis) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilWhatis })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilWhatis })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilWhatis })
	function command.file() return made({ "--file" }, {}) end
	--: is_function(command.file, {  }, { OfFossilWhatis })
	function command.hash() return made({ "--hash" }, {}) end
	--: is_function(command.hash, {  }, { OfFossilWhatis })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfFossilWhatis })
	function command.R(value) return made({ "-R", value.path }, { value }) end
	--: is_function(command.R, { Place }, { OfFossilWhatis })
	function command.type(value) return made({ "--type", words.text(value) }, {  }) end
	--: is_function(command.type, { String }, { OfFossilWhatis })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfFossilWhatis })
	M.whatis = command
end

--: OfFossilWiki = { is = "fossil wiki", words = List(String), places = List(Place) }
--: extends(OfFossilWiki, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil wiki", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilWiki })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "wiki" }, list)
	 end
	--: is_function(command.call, { List(OfFossilWiki) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilWiki })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilWiki })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilWiki })
	function command.technote(value) return made({ "--technote", words.text(value) }, {  }) end
	--: is_function(command.technote, { String }, { OfFossilWiki })
	function command.html() return made({ "--html" }, {}) end
	--: is_function(command.html, {  }, { OfFossilWiki })
	function command.HTML() return made({ "--HTML" }, {}) end
	--: is_function(command.HTML, {  }, { OfFossilWiki })
	function command.pre() return made({ "--pre" }, {}) end
	--: is_function(command.pre, {  }, { OfFossilWiki })
	function command.mimetype(value) return made({ "--mimetype", words.text(value) }, {  }) end
	--: is_function(command.mimetype, { String }, { OfFossilWiki })
	function command.technote_tags(value) return made({ "--technote-tags", words.text(value) }, {  }) end
	--: is_function(command.technote_tags, { String }, { OfFossilWiki })
	function command.technote_bgcolor(value) return made({ "--technote-bgcolor", words.text(value) }, {  }) end
	--: is_function(command.technote_bgcolor, { String }, { OfFossilWiki })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfFossilWiki })
	function command.show_associated() return made({ "--show-associated" }, {}) end
	--: is_function(command.show_associated, {  }, { OfFossilWiki })
	function command.show_technote_ids() return made({ "--show-technote-ids" }, {}) end
	--: is_function(command.show_technote_ids, {  }, { OfFossilWiki })
	M.wiki = command
end

--: OfFossilXdiff = { is = "fossil xdiff", words = List(String), places = List(Place) }
--: extends(OfFossilXdiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil xdiff", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilXdiff })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "xdiff" }, list)
	 end
	--: is_function(command.call, { List(OfFossilXdiff) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilXdiff })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilXdiff })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilXdiff })
	M.xdiff = command
end

--: OfFossilZip = { is = "fossil zip", words = List(String), places = List(Place) }
--: extends(OfFossilZip, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "fossil zip", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFossilZip })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("fossil", { "zip" }, list)
	 end
	--: is_function(command.call, { List(OfFossilZip) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFossilZip })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFossilZip })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFossilZip })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfFossilZip })
	function command.include(value) return made({ "--include", words.text(value) }, {  }) end
	--: is_function(command.include, { String }, { OfFossilZip })
	function command.list() return made({ "--list" }, {}) end
	--: is_function(command.list, {  }, { OfFossilZip })
	function command.name(value) return made({ "--name", words.text(value) }, {  }) end
	--: is_function(command.name, { String }, { OfFossilZip })
	function command.R(value) return made({ "-R", words.text(value) }, {  }) end
	--: is_function(command.R, { String }, { OfFossilZip })
	M.zip = command
end

return M
