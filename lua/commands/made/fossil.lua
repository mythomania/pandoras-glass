-- Made by lua/commands/from_manuals/write_lua.lua from 123 sources, fossil 3-way-merge.help to fossil zip.help. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfFossil = { is = "fossil", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossil, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossil)
		return { is = "fossil", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossil))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossil)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossil)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossil)
		return made({ words.checked_text(value) }, {})
	end
	M.itself = command
end

--: OfFossil3WayMerge = { is = "fossil 3-way-merge", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossil3WayMerge, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossil3WayMerge)
		return { is = "fossil 3-way-merge", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossil3WayMerge))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "3-way-merge" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossil3WayMerge)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossil3WayMerge)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossil3WayMerge)
		return made({ words.checked_text(value) }, {})
	end
	M._3_way_merge = command
end

--: OfFossilAdd = { is = "fossil add", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilAdd, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilAdd)
		return { is = "fossil add", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilAdd))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "add" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilAdd)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilAdd)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilAdd)
		return made({ words.checked_text(value) }, {})
	end
	function command.case_sensitive(value)
		--: is(value, String)
		--: returns(OfFossilAdd)
		return made({ "--case-sensitive", words.checked_text(value) }, {  })
	end
	function command.dotfiles()
		--: returns(OfFossilAdd)
		return made({ "--dotfiles" }, {})
	end
	function command.force()
		--: returns(OfFossilAdd)
		return made({ "--force" }, {})
	end
	function command.ignore(value)
		--: is(value, String)
		--: returns(OfFossilAdd)
		return made({ "--ignore", words.checked_text(value) }, {  })
	end
	function command.clean(value)
		--: is(value, String)
		--: returns(OfFossilAdd)
		return made({ "--clean", words.checked_text(value) }, {  })
	end
	function command.reset()
		--: returns(OfFossilAdd)
		return made({ "--reset" }, {})
	end
	function command.allow_reserved()
		--: returns(OfFossilAdd)
		return made({ "--allow-reserved" }, {})
	end
	function command.verbose()
		--: returns(OfFossilAdd)
		return made({ "--verbose" }, {})
	end
	function command.dry_run()
		--: returns(OfFossilAdd)
		return made({ "--dry-run" }, {})
	end
	M.add = command
end

--: OfFossilAddremove = { is = "fossil addremove", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilAddremove, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilAddremove)
		return { is = "fossil addremove", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilAddremove))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "addremove" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilAddremove)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilAddremove)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilAddremove)
		return made({ words.checked_text(value) }, {})
	end
	function command.case_sensitive(value)
		--: is(value, String)
		--: returns(OfFossilAddremove)
		return made({ "--case-sensitive", words.checked_text(value) }, {  })
	end
	function command.dotfiles()
		--: returns(OfFossilAddremove)
		return made({ "--dotfiles" }, {})
	end
	function command.ignore(value)
		--: is(value, String)
		--: returns(OfFossilAddremove)
		return made({ "--ignore", words.checked_text(value) }, {  })
	end
	function command.clean(value)
		--: is(value, String)
		--: returns(OfFossilAddremove)
		return made({ "--clean", words.checked_text(value) }, {  })
	end
	function command.dry_run()
		--: returns(OfFossilAddremove)
		return made({ "--dry-run" }, {})
	end
	function command.reset()
		--: returns(OfFossilAddremove)
		return made({ "--reset" }, {})
	end
	function command.verbose()
		--: returns(OfFossilAddremove)
		return made({ "--verbose" }, {})
	end
	M.addremove = command
end

--: OfFossilAlerts = { is = "fossil alerts", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilAlerts, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilAlerts)
		return { is = "fossil alerts", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilAlerts))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "alerts" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilAlerts)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilAlerts)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilAlerts)
		return made({ words.checked_text(value) }, {})
	end
	function command.digest()
		--: returns(OfFossilAlerts)
		return made({ "--digest" }, {})
	end
	function command.renewal()
		--: returns(OfFossilAlerts)
		return made({ "--renewal" }, {})
	end
	function command.test()
		--: returns(OfFossilAlerts)
		return made({ "--test" }, {})
	end
	M.alerts = command
end

--: OfFossilAlertsSend = { is = "fossil alerts send", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilAlertsSend, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilAlertsSend)
		return { is = "fossil alerts send", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilAlertsSend))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "alerts", "send" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilAlertsSend)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilAlertsSend)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilAlertsSend)
		return made({ words.checked_text(value) }, {})
	end
	function command.digest()
		--: returns(OfFossilAlertsSend)
		return made({ "--digest" }, {})
	end
	function command.renewal()
		--: returns(OfFossilAlertsSend)
		return made({ "--renewal" }, {})
	end
	function command.test()
		--: returns(OfFossilAlertsSend)
		return made({ "--test" }, {})
	end
	M.alerts_send = command
end

--: OfFossilAlertsSettings = { is = "fossil alerts settings", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilAlertsSettings, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilAlertsSettings)
		return { is = "fossil alerts settings", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilAlertsSettings))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "alerts", "settings" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilAlertsSettings)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilAlertsSettings)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilAlertsSettings)
		return made({ words.checked_text(value) }, {})
	end
	M.alerts_settings = command
end

--: OfFossilAlertsSubscribers = { is = "fossil alerts subscribers", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilAlertsSubscribers, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilAlertsSubscribers)
		return { is = "fossil alerts subscribers", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilAlertsSubscribers))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "alerts", "subscribers" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilAlertsSubscribers)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilAlertsSubscribers)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilAlertsSubscribers)
		return made({ words.checked_text(value) }, {})
	end
	M.alerts_subscribers = command
end

--: OfFossilAlertsTestMessage = { is = "fossil alerts test-message", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilAlertsTestMessage, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilAlertsTestMessage)
		return { is = "fossil alerts test-message", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilAlertsTestMessage))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "alerts", "test-message" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilAlertsTestMessage)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilAlertsTestMessage)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilAlertsTestMessage)
		return made({ words.checked_text(value) }, {})
	end
	function command.body(value)
		--: is(value, Place)
		--: returns(OfFossilAlertsTestMessage)
		return made({ "--body", value.path }, { value })
	end
	function command.smtp_trace()
		--: returns(OfFossilAlertsTestMessage)
		return made({ "--smtp-trace" }, {})
	end
	function command.stdout()
		--: returns(OfFossilAlertsTestMessage)
		return made({ "--stdout" }, {})
	end
	function command.subject(value)
		--: is(value, String)
		--: returns(OfFossilAlertsTestMessage)
		return made({ "--subject", words.checked_text(value) }, {  })
	end
	M.alerts_test_message = command
end

--: OfFossilAlertsUnsubscribe = { is = "fossil alerts unsubscribe", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilAlertsUnsubscribe, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilAlertsUnsubscribe)
		return { is = "fossil alerts unsubscribe", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilAlertsUnsubscribe))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "alerts", "unsubscribe" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilAlertsUnsubscribe)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilAlertsUnsubscribe)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilAlertsUnsubscribe)
		return made({ words.checked_text(value) }, {})
	end
	M.alerts_unsubscribe = command
end

--: OfFossilAll = { is = "fossil all", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilAll, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilAll)
		return { is = "fossil all", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilAll))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "all" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilAll)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilAll)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilAll)
		return made({ words.checked_text(value) }, {})
	end
	function command.dry_run()
		--: returns(OfFossilAll)
		return made({ "--dry-run" }, {})
	end
	function command.showfile()
		--: returns(OfFossilAll)
		return made({ "--showfile" }, {})
	end
	function command.stop_on_error()
		--: returns(OfFossilAll)
		return made({ "--stop-on-error" }, {})
	end
	function command.stop()
		--: returns(OfFossilAll)
		return made({ "--stop" }, {})
	end
	M.all = command
end

--: OfFossilAllGit = { is = "fossil all git", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilAllGit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilAllGit)
		return { is = "fossil all git", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilAllGit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "all", "git" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilAllGit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilAllGit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilAllGit)
		return made({ words.checked_text(value) }, {})
	end
	M.all_git = command
end

--: OfFossilAllPull = { is = "fossil all pull", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilAllPull, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilAllPull)
		return { is = "fossil all pull", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilAllPull))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "all", "pull" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilAllPull)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilAllPull)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilAllPull)
		return made({ words.checked_text(value) }, {})
	end
	M.all_pull = command
end

--: OfFossilAmend = { is = "fossil amend", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilAmend, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilAmend)
		return { is = "fossil amend", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilAmend))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "amend" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilAmend)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilAmend)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilAmend)
		return made({ words.checked_text(value) }, {})
	end
	function command.author(value)
		--: is(value, String)
		--: returns(OfFossilAmend)
		return made({ "--author", words.checked_text(value) }, {  })
	end
	function command.bgcolor(value)
		--: is(value, String)
		--: returns(OfFossilAmend)
		return made({ "--bgcolor", words.checked_text(value) }, {  })
	end
	function command.branch(value)
		--: is(value, String)
		--: returns(OfFossilAmend)
		return made({ "--branch", words.checked_text(value) }, {  })
	end
	function command.branchcolor(value)
		--: is(value, String)
		--: returns(OfFossilAmend)
		return made({ "--branchcolor", words.checked_text(value) }, {  })
	end
	function command.cancel(value)
		--: is(value, String)
		--: returns(OfFossilAmend)
		return made({ "--cancel", words.checked_text(value) }, {  })
	end
	function command.close()
		--: returns(OfFossilAmend)
		return made({ "--close" }, {})
	end
	function command.date(value)
		--: is(value, String)
		--: returns(OfFossilAmend)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.date_override(value)
		--: is(value, String)
		--: returns(OfFossilAmend)
		return made({ "--date-override", words.checked_text(value) }, {  })
	end
	function command.edit_comment()
		--: returns(OfFossilAmend)
		return made({ "--edit-comment" }, {})
	end
	function command.editor(value)
		--: is(value, String)
		--: returns(OfFossilAmend)
		return made({ "--editor", words.checked_text(value) }, {  })
	end
	function command.hide()
		--: returns(OfFossilAmend)
		return made({ "--hide" }, {})
	end
	function command.comment(value)
		--: is(value, String)
		--: returns(OfFossilAmend)
		return made({ "--comment", words.checked_text(value) }, {  })
	end
	function command.message_file(value)
		--: is(value, Place)
		--: returns(OfFossilAmend)
		return made({ "--message-file", value.path }, { value })
	end
	function command.dry_run()
		--: returns(OfFossilAmend)
		return made({ "--dry-run" }, {})
	end
	function command.no_verify_comment()
		--: returns(OfFossilAmend)
		return made({ "--no-verify-comment" }, {})
	end
	function command.tag(value)
		--: is(value, String)
		--: returns(OfFossilAmend)
		return made({ "--tag", words.checked_text(value) }, {  })
	end
	function command.user_override(value)
		--: is(value, String)
		--: returns(OfFossilAmend)
		return made({ "--user-override", words.checked_text(value) }, {  })
	end
	M.amend = command
end

--: OfFossilAnnotate = { is = "fossil annotate", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilAnnotate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilAnnotate)
		return { is = "fossil annotate", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilAnnotate))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "annotate" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilAnnotate)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilAnnotate)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilAnnotate)
		return made({ words.checked_text(value) }, {})
	end
	function command.filevers()
		--: returns(OfFossilAnnotate)
		return made({ "--filevers" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfFossilAnnotate)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.log()
		--: returns(OfFossilAnnotate)
		return made({ "--log" }, {})
	end
	function command.limit(value)
		--: is(value, String)
		--: returns(OfFossilAnnotate)
		return made({ "--limit", words.checked_text(value) }, {  })
	end
	function command.origin(value)
		--: is(value, String)
		--: returns(OfFossilAnnotate)
		return made({ "--origin", words.checked_text(value) }, {  })
	end
	function command.t()
		--: returns(OfFossilAnnotate)
		return made({ "-t" }, {})
	end
	function command.T()
		--: returns(OfFossilAnnotate)
		return made({ "-T" }, {})
	end
	function command.ignore_all_space()
		--: returns(OfFossilAnnotate)
		return made({ "--ignore-all-space" }, {})
	end
	function command.ignore_trailing_space()
		--: returns(OfFossilAnnotate)
		return made({ "--ignore-trailing-space" }, {})
	end
	M.annotate = command
end

--: OfFossilArtifact = { is = "fossil artifact", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilArtifact, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilArtifact)
		return { is = "fossil artifact", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilArtifact))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "artifact" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilArtifact)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilArtifact)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilArtifact)
		return made({ words.checked_text(value) }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfFossilArtifact)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	M.artifact = command
end

--: OfFossilAttachment = { is = "fossil attachment", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilAttachment, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilAttachment)
		return { is = "fossil attachment", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilAttachment))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "attachment" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilAttachment)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilAttachment)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilAttachment)
		return made({ words.checked_text(value) }, {})
	end
	function command.technote(value)
		--: is(value, String)
		--: returns(OfFossilAttachment)
		return made({ "--technote", words.checked_text(value) }, {  })
	end
	M.attachment = command
end

--: OfFossilBackoffice = { is = "fossil backoffice", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilBackoffice, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilBackoffice)
		return { is = "fossil backoffice", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilBackoffice))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "backoffice" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilBackoffice)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilBackoffice)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilBackoffice)
		return made({ words.checked_text(value) }, {})
	end
	function command.debug()
		--: returns(OfFossilBackoffice)
		return made({ "--debug" }, {})
	end
	function command.logfile(value)
		--: is(value, Place)
		--: returns(OfFossilBackoffice)
		return made({ "--logfile", value.path }, { value })
	end
	function command.min(value)
		--: is(value, Number)
		--: returns(OfFossilBackoffice)
		return made({ "--min", words.text_from_number(value) }, {  })
	end
	function command.poll(value)
		--: is(value, Number)
		--: returns(OfFossilBackoffice)
		return made({ "--poll", words.text_from_number(value) }, {  })
	end
	function command.trace()
		--: returns(OfFossilBackoffice)
		return made({ "--trace" }, {})
	end
	function command.nodelay()
		--: returns(OfFossilBackoffice)
		return made({ "--nodelay" }, {})
	end
	function command.nolease()
		--: returns(OfFossilBackoffice)
		return made({ "--nolease" }, {})
	end
	M.backoffice = command
end

--: OfFossilBackup = { is = "fossil backup", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilBackup, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilBackup)
		return { is = "fossil backup", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilBackup))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "backup" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilBackup)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilBackup)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilBackup)
		return made({ words.checked_text(value) }, {})
	end
	function command.overwrite()
		--: returns(OfFossilBackup)
		return made({ "--overwrite" }, {})
	end
	function command.R(value)
		--: is(value, String)
		--: returns(OfFossilBackup)
		return made({ "-R", words.checked_text(value) }, {  })
	end
	M.backup = command
end

--: OfFossilBisect = { is = "fossil bisect", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilBisect, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilBisect)
		return { is = "fossil bisect", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilBisect))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "bisect" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilBisect)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilBisect)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilBisect)
		return made({ words.checked_text(value) }, {})
	end
	M.bisect = command
end

--: OfFossilBisectBisect = { is = "fossil bisect bisect", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilBisectBisect, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilBisectBisect)
		return { is = "fossil bisect bisect", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilBisectBisect))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "bisect", "bisect" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilBisectBisect)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilBisectBisect)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilBisectBisect)
		return made({ words.checked_text(value) }, {})
	end
	function command.interactive()
		--: returns(OfFossilBisectBisect)
		return made({ "--interactive" }, {})
	end
	M.bisect_bisect = command
end

--: OfFossilBlame = { is = "fossil blame", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilBlame, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilBlame)
		return { is = "fossil blame", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilBlame))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "blame" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilBlame)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilBlame)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilBlame)
		return made({ words.checked_text(value) }, {})
	end
	function command.filevers()
		--: returns(OfFossilBlame)
		return made({ "--filevers" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfFossilBlame)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.log()
		--: returns(OfFossilBlame)
		return made({ "--log" }, {})
	end
	function command.limit(value)
		--: is(value, String)
		--: returns(OfFossilBlame)
		return made({ "--limit", words.checked_text(value) }, {  })
	end
	function command.origin(value)
		--: is(value, String)
		--: returns(OfFossilBlame)
		return made({ "--origin", words.checked_text(value) }, {  })
	end
	function command.t()
		--: returns(OfFossilBlame)
		return made({ "-t" }, {})
	end
	function command.T()
		--: returns(OfFossilBlame)
		return made({ "-T" }, {})
	end
	function command.ignore_all_space()
		--: returns(OfFossilBlame)
		return made({ "--ignore-all-space" }, {})
	end
	function command.ignore_trailing_space()
		--: returns(OfFossilBlame)
		return made({ "--ignore-trailing-space" }, {})
	end
	M.blame = command
end

--: OfFossilBranch = { is = "fossil branch", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilBranch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilBranch)
		return { is = "fossil branch", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilBranch))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "branch" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilBranch)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilBranch)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilBranch)
		return made({ words.checked_text(value) }, {})
	end
	function command.dry_run()
		--: returns(OfFossilBranch)
		return made({ "--dry-run" }, {})
	end
	function command.verbose()
		--: returns(OfFossilBranch)
		return made({ "--verbose" }, {})
	end
	function command.date_override(value)
		--: is(value, String)
		--: returns(OfFossilBranch)
		return made({ "--date-override", words.checked_text(value) }, {  })
	end
	function command.user_override(value)
		--: is(value, String)
		--: returns(OfFossilBranch)
		return made({ "--user-override", words.checked_text(value) }, {  })
	end
	function command.all()
		--: returns(OfFossilBranch)
		return made({ "--all" }, {})
	end
	function command.closed()
		--: returns(OfFossilBranch)
		return made({ "--closed" }, {})
	end
	function command.merged()
		--: returns(OfFossilBranch)
		return made({ "--merged" }, {})
	end
	function command.unmerged()
		--: returns(OfFossilBranch)
		return made({ "--unmerged" }, {})
	end
	function command.p()
		--: returns(OfFossilBranch)
		return made({ "-p" }, {})
	end
	function command.r()
		--: returns(OfFossilBranch)
		return made({ "-r" }, {})
	end
	function command.t()
		--: returns(OfFossilBranch)
		return made({ "-t" }, {})
	end
	function command.self()
		--: returns(OfFossilBranch)
		return made({ "--self" }, {})
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfFossilBranch)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.users(value)
		--: is(value, Number)
		--: returns(OfFossilBranch)
		return made({ "--users", words.text_from_number(value) }, {  })
	end
	function command.private()
		--: returns(OfFossilBranch)
		return made({ "--private" }, {})
	end
	function command.bgcolor(value)
		--: is(value, String)
		--: returns(OfFossilBranch)
		return made({ "--bgcolor", words.checked_text(value) }, {  })
	end
	function command.nosign()
		--: returns(OfFossilBranch)
		return made({ "--nosign" }, {})
	end
	function command.nosync()
		--: returns(OfFossilBranch)
		return made({ "--nosync" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfFossilBranch)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	M.branch = command
end

--: OfFossilBundle = { is = "fossil bundle", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilBundle, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilBundle)
		return { is = "fossil bundle", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilBundle))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "bundle" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilBundle)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilBundle)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilBundle)
		return made({ words.checked_text(value) }, {})
	end
	function command.branch(value)
		--: is(value, String)
		--: returns(OfFossilBundle)
		return made({ "--branch", words.checked_text(value) }, {  })
	end
	function command.checkin(value)
		--: is(value, String)
		--: returns(OfFossilBundle)
		return made({ "--checkin", words.checked_text(value) }, {  })
	end
	function command.standalone()
		--: returns(OfFossilBundle)
		return made({ "--standalone" }, {})
	end
	M.bundle = command
end

--: OfFossilCache = { is = "fossil cache", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilCache, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilCache)
		return { is = "fossil cache", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilCache))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "cache" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilCache)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilCache)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilCache)
		return made({ words.checked_text(value) }, {})
	end
	M.cache = command
end

--: OfFossilCat = { is = "fossil cat", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilCat, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilCat)
		return { is = "fossil cat", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilCat))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "cat" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilCat)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilCat)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilCat)
		return made({ words.checked_text(value) }, {})
	end
	function command.out(value)
		--: is(value, Place)
		--: returns(OfFossilCat)
		return made({ "--out", value.path }, { value })
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfFossilCat)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.r(value)
		--: is(value, String)
		--: returns(OfFossilCat)
		return made({ "-r", words.checked_text(value) }, {  })
	end
	M.cat = command
end

--: OfFossilCgi = { is = "fossil cgi", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilCgi, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilCgi)
		return { is = "fossil cgi", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilCgi))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "cgi" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilCgi)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilCgi)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilCgi)
		return made({ words.checked_text(value) }, {})
	end
	M.cgi = command
end

--: OfFossilChanges = { is = "fossil changes", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilChanges, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilChanges)
		return { is = "fossil changes", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilChanges))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "changes" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilChanges)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilChanges)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilChanges)
		return made({ words.checked_text(value) }, {})
	end
	function command.no_classify(value)
		--: is(value, String)
		--: returns(OfFossilChanges)
		return made({ "--no-classify", words.checked_text(value) }, {  })
	end
	function command.updated()
		--: returns(OfFossilChanges)
		return made({ "--updated" }, {})
	end
	function command.abs_paths()
		--: returns(OfFossilChanges)
		return made({ "--abs-paths" }, {})
	end
	function command.brief()
		--: returns(OfFossilChanges)
		return made({ "--brief" }, {})
	end
	function command.rel_paths()
		--: returns(OfFossilChanges)
		return made({ "--rel-paths" }, {})
	end
	function command.hash()
		--: returns(OfFossilChanges)
		return made({ "--hash" }, {})
	end
	function command.case_sensitive(value)
		--: is(value, String)
		--: returns(OfFossilChanges)
		return made({ "--case-sensitive", words.checked_text(value) }, {  })
	end
	function command.dotfiles()
		--: returns(OfFossilChanges)
		return made({ "--dotfiles" }, {})
	end
	function command.ignore(value)
		--: is(value, String)
		--: returns(OfFossilChanges)
		return made({ "--ignore", words.checked_text(value) }, {  })
	end
	function command.header()
		--: returns(OfFossilChanges)
		return made({ "--header" }, {})
	end
	function command.verbose()
		--: returns(OfFossilChanges)
		return made({ "--verbose" }, {})
	end
	function command.classify()
		--: returns(OfFossilChanges)
		return made({ "--classify" }, {})
	end
	function command.no_classify_()
		--: returns(OfFossilChanges)
		return made({ "--no-classify" }, {})
	end
	function command.edited()
		--: returns(OfFossilChanges)
		return made({ "--edited" }, {})
	end
	function command.changed()
		--: returns(OfFossilChanges)
		return made({ "--changed" }, {})
	end
	function command.missing()
		--: returns(OfFossilChanges)
		return made({ "--missing" }, {})
	end
	function command.added()
		--: returns(OfFossilChanges)
		return made({ "--added" }, {})
	end
	function command.deleted()
		--: returns(OfFossilChanges)
		return made({ "--deleted" }, {})
	end
	function command.renamed()
		--: returns(OfFossilChanges)
		return made({ "--renamed" }, {})
	end
	function command.conflict()
		--: returns(OfFossilChanges)
		return made({ "--conflict" }, {})
	end
	function command.meta()
		--: returns(OfFossilChanges)
		return made({ "--meta" }, {})
	end
	function command.unchanged()
		--: returns(OfFossilChanges)
		return made({ "--unchanged" }, {})
	end
	function command.all()
		--: returns(OfFossilChanges)
		return made({ "--all" }, {})
	end
	function command.extra()
		--: returns(OfFossilChanges)
		return made({ "--extra" }, {})
	end
	function command.differ()
		--: returns(OfFossilChanges)
		return made({ "--differ" }, {})
	end
	function command.merge()
		--: returns(OfFossilChanges)
		return made({ "--merge" }, {})
	end
	function command.no_merge()
		--: returns(OfFossilChanges)
		return made({ "--no-merge" }, {})
	end
	M.changes = command
end

--: OfFossilChat = { is = "fossil chat", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilChat, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilChat)
		return { is = "fossil chat", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilChat))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "chat" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilChat)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilChat)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilChat)
		return made({ words.checked_text(value) }, {})
	end
	function command.remote(value)
		--: is(value, String)
		--: returns(OfFossilChat)
		return made({ "--remote", words.checked_text(value) }, {  })
	end
	function command.all()
		--: returns(OfFossilChat)
		return made({ "--all" }, {})
	end
	function command.debug()
		--: returns(OfFossilChat)
		return made({ "--debug" }, {})
	end
	function command.out(value)
		--: is(value, String)
		--: returns(OfFossilChat)
		return made({ "--out", words.checked_text(value) }, {  })
	end
	function command.unsafe()
		--: returns(OfFossilChat)
		return made({ "--unsafe" }, {})
	end
	M.chat = command
end

--: OfFossilChatChat = { is = "fossil chat chat", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilChatChat, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilChatChat)
		return { is = "fossil chat chat", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilChatChat))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "chat", "chat" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilChatChat)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilChatChat)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilChatChat)
		return made({ words.checked_text(value) }, {})
	end
	function command.file(value)
		--: is(value, Place)
		--: returns(OfFossilChatChat)
		return made({ "--file", value.path }, { value })
	end
	function command.as(value)
		--: is(value, String)
		--: returns(OfFossilChatChat)
		return made({ "--as", words.checked_text(value) }, {  })
	end
	function command.message(value)
		--: is(value, String)
		--: returns(OfFossilChatChat)
		return made({ "--message", words.checked_text(value) }, {  })
	end
	function command.remote(value)
		--: is(value, String)
		--: returns(OfFossilChatChat)
		return made({ "--remote", words.checked_text(value) }, {  })
	end
	function command.unsafe()
		--: returns(OfFossilChatChat)
		return made({ "--unsafe" }, {})
	end
	M.chat_chat = command
end

--: OfFossilCheckout = { is = "fossil checkout", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilCheckout, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilCheckout)
		return { is = "fossil checkout", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilCheckout))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "checkout" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilCheckout)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilCheckout)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilCheckout)
		return made({ words.checked_text(value) }, {})
	end
	function command.latest()
		--: returns(OfFossilCheckout)
		return made({ "--latest" }, {})
	end
	function command.force()
		--: returns(OfFossilCheckout)
		return made({ "--force" }, {})
	end
	function command.keep()
		--: returns(OfFossilCheckout)
		return made({ "--keep" }, {})
	end
	function command.force_missing()
		--: returns(OfFossilCheckout)
		return made({ "--force-missing" }, {})
	end
	function command.prompt()
		--: returns(OfFossilCheckout)
		return made({ "--prompt" }, {})
	end
	function command.setmtime()
		--: returns(OfFossilCheckout)
		return made({ "--setmtime" }, {})
	end
	M.checkout = command
end

--: OfFossilCherrypick = { is = "fossil cherrypick", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilCherrypick, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilCherrypick)
		return { is = "fossil cherrypick", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilCherrypick))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "cherrypick" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilCherrypick)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilCherrypick)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilCherrypick)
		return made({ words.checked_text(value) }, {})
	end
	function command.backout()
		--: returns(OfFossilCherrypick)
		return made({ "--backout" }, {})
	end
	function command.baseline(value)
		--: is(value, String)
		--: returns(OfFossilCherrypick)
		return made({ "--baseline", words.checked_text(value) }, {  })
	end
	function command.binary(value)
		--: is(value, String)
		--: returns(OfFossilCherrypick)
		return made({ "--binary", words.checked_text(value) }, {  })
	end
	function command.cherrypick()
		--: returns(OfFossilCherrypick)
		return made({ "--cherrypick" }, {})
	end
	function command.force()
		--: returns(OfFossilCherrypick)
		return made({ "--force" }, {})
	end
	function command.force_missing()
		--: returns(OfFossilCherrypick)
		return made({ "--force-missing" }, {})
	end
	function command.integrate()
		--: returns(OfFossilCherrypick)
		return made({ "--integrate" }, {})
	end
	function command.keep_merge_files()
		--: returns(OfFossilCherrypick)
		return made({ "--keep-merge-files" }, {})
	end
	function command.dry_run()
		--: returns(OfFossilCherrypick)
		return made({ "--dry-run" }, {})
	end
	function command.nosync()
		--: returns(OfFossilCherrypick)
		return made({ "--nosync" }, {})
	end
	function command.noundo()
		--: returns(OfFossilCherrypick)
		return made({ "--noundo" }, {})
	end
	function command.verbose()
		--: returns(OfFossilCherrypick)
		return made({ "--verbose" }, {})
	end
	M.cherrypick = command
end

--: OfFossilClean = { is = "fossil clean", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilClean, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilClean)
		return { is = "fossil clean", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilClean))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "clean" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilClean)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilClean)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilClean)
		return made({ words.checked_text(value) }, {})
	end
	function command.allckouts()
		--: returns(OfFossilClean)
		return made({ "--allckouts" }, {})
	end
	function command.case_sensitive(value)
		--: is(value, String)
		--: returns(OfFossilClean)
		return made({ "--case-sensitive", words.checked_text(value) }, {  })
	end
	function command.dirsonly()
		--: returns(OfFossilClean)
		return made({ "--dirsonly" }, {})
	end
	function command.disable_undo()
		--: returns(OfFossilClean)
		return made({ "--disable-undo" }, {})
	end
	function command.dotfiles()
		--: returns(OfFossilClean)
		return made({ "--dotfiles" }, {})
	end
	function command.emptydirs()
		--: returns(OfFossilClean)
		return made({ "--emptydirs" }, {})
	end
	function command.force()
		--: returns(OfFossilClean)
		return made({ "--force" }, {})
	end
	function command.prompt()
		--: returns(OfFossilClean)
		return made({ "--prompt" }, {})
	end
	function command.verily()
		--: returns(OfFossilClean)
		return made({ "--verily" }, {})
	end
	function command.clean(value)
		--: is(value, String)
		--: returns(OfFossilClean)
		return made({ "--clean", words.checked_text(value) }, {  })
	end
	function command.ignore(value)
		--: is(value, String)
		--: returns(OfFossilClean)
		return made({ "--ignore", words.checked_text(value) }, {  })
	end
	function command.keep(value)
		--: is(value, String)
		--: returns(OfFossilClean)
		return made({ "--keep", words.checked_text(value) }, {  })
	end
	function command.dry_run()
		--: returns(OfFossilClean)
		return made({ "--dry-run" }, {})
	end
	function command.no_prompt()
		--: returns(OfFossilClean)
		return made({ "--no-prompt" }, {})
	end
	function command.temp()
		--: returns(OfFossilClean)
		return made({ "--temp" }, {})
	end
	function command.verbose()
		--: returns(OfFossilClean)
		return made({ "--verbose" }, {})
	end
	M.clean = command
end

--: OfFossilClone = { is = "fossil clone", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilClone, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilClone)
		return { is = "fossil clone", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilClone))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "clone" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilClone)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilClone)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilClone)
		return made({ words.checked_text(value) }, {})
	end
	function command.admin_user(value)
		--: is(value, String)
		--: returns(OfFossilClone)
		return made({ "--admin-user", words.checked_text(value) }, {  })
	end
	function command.httpauth(value)
		--: is(value, String)
		--: returns(OfFossilClone)
		return made({ "--httpauth", words.checked_text(value) }, {  })
	end
	function command.nested()
		--: returns(OfFossilClone)
		return made({ "--nested" }, {})
	end
	function command.nocompress()
		--: returns(OfFossilClone)
		return made({ "--nocompress" }, {})
	end
	function command.no_open()
		--: returns(OfFossilClone)
		return made({ "--no-open" }, {})
	end
	function command.once()
		--: returns(OfFossilClone)
		return made({ "--once" }, {})
	end
	function command.private()
		--: returns(OfFossilClone)
		return made({ "--private" }, {})
	end
	function command.proxy(value)
		--: is(value, String)
		--: returns(OfFossilClone)
		return made({ "--proxy", words.checked_text(value) }, {  })
	end
	function command.save_http_password()
		--: returns(OfFossilClone)
		return made({ "--save-http-password" }, {})
	end
	function command.ssh_command(value)
		--: is(value, String)
		--: returns(OfFossilClone)
		return made({ "--ssh-command", words.checked_text(value) }, {  })
	end
	function command.ssl_identity(value)
		--: is(value, Place)
		--: returns(OfFossilClone)
		return made({ "--ssl-identity", value.path }, { value })
	end
	function command.transport_command(value)
		--: is(value, String)
		--: returns(OfFossilClone)
		return made({ "--transport-command", words.checked_text(value) }, {  })
	end
	function command.unversioned()
		--: returns(OfFossilClone)
		return made({ "--unversioned" }, {})
	end
	function command.verbose()
		--: returns(OfFossilClone)
		return made({ "--verbose" }, {})
	end
	function command.workdir(value)
		--: is(value, Place)
		--: returns(OfFossilClone)
		return made({ "--workdir", value.path }, { value })
	end
	function command.xverbose()
		--: returns(OfFossilClone)
		return made({ "--xverbose" }, {})
	end
	M.clone = command
end

--: OfFossilClose = { is = "fossil close", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilClose, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilClose)
		return { is = "fossil close", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilClose))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "close" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilClose)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilClose)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilClose)
		return made({ words.checked_text(value) }, {})
	end
	function command.force()
		--: returns(OfFossilClose)
		return made({ "--force" }, {})
	end
	M.close = command
end

--: OfFossilCommit = { is = "fossil commit", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilCommit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilCommit)
		return { is = "fossil commit", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilCommit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "commit" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilCommit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilCommit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilCommit)
		return made({ words.checked_text(value) }, {})
	end
	function command.allow_conflict()
		--: returns(OfFossilCommit)
		return made({ "--allow-conflict" }, {})
	end
	function command.allow_empty()
		--: returns(OfFossilCommit)
		return made({ "--allow-empty" }, {})
	end
	function command.allow_fork()
		--: returns(OfFossilCommit)
		return made({ "--allow-fork" }, {})
	end
	function command.allow_older()
		--: returns(OfFossilCommit)
		return made({ "--allow-older" }, {})
	end
	function command.baseline()
		--: returns(OfFossilCommit)
		return made({ "--baseline" }, {})
	end
	function command.bgcolor(value)
		--: is(value, String)
		--: returns(OfFossilCommit)
		return made({ "--bgcolor", words.checked_text(value) }, {  })
	end
	function command.branch(value)
		--: is(value, String)
		--: returns(OfFossilCommit)
		return made({ "--branch", words.checked_text(value) }, {  })
	end
	function command.branchcolor(value)
		--: is(value, String)
		--: returns(OfFossilCommit)
		return made({ "--branchcolor", words.checked_text(value) }, {  })
	end
	function command.close()
		--: returns(OfFossilCommit)
		return made({ "--close" }, {})
	end
	function command.date_override(value)
		--: is(value, String)
		--: returns(OfFossilCommit)
		return made({ "--date-override", words.checked_text(value) }, {  })
	end
	function command.delta()
		--: returns(OfFossilCommit)
		return made({ "--delta" }, {})
	end
	function command.editor(value)
		--: is(value, String)
		--: returns(OfFossilCommit)
		return made({ "--editor", words.checked_text(value) }, {  })
	end
	function command.hash()
		--: returns(OfFossilCommit)
		return made({ "--hash" }, {})
	end
	function command.if_changes()
		--: returns(OfFossilCommit)
		return made({ "--if-changes" }, {})
	end
	function command.ignore_clock_skew()
		--: returns(OfFossilCommit)
		return made({ "--ignore-clock-skew" }, {})
	end
	function command.ignore_oversize()
		--: returns(OfFossilCommit)
		return made({ "--ignore-oversize" }, {})
	end
	function command.integrate()
		--: returns(OfFossilCommit)
		return made({ "--integrate" }, {})
	end
	function command.comment(value)
		--: is(value, String)
		--: returns(OfFossilCommit)
		return made({ "--comment", words.checked_text(value) }, {  })
	end
	function command.message_file(value)
		--: is(value, Place)
		--: returns(OfFossilCommit)
		return made({ "--message-file", value.path }, { value })
	end
	function command.dry_run()
		--: returns(OfFossilCommit)
		return made({ "--dry-run" }, {})
	end
	function command.verbose()
		--: returns(OfFossilCommit)
		return made({ "--verbose" }, {})
	end
	function command.no_prompt()
		--: returns(OfFossilCommit)
		return made({ "--no-prompt" }, {})
	end
	function command.no_warnings()
		--: returns(OfFossilCommit)
		return made({ "--no-warnings" }, {})
	end
	function command.no_verify()
		--: returns(OfFossilCommit)
		return made({ "--no-verify" }, {})
	end
	function command.no_verify_comment()
		--: returns(OfFossilCommit)
		return made({ "--no-verify-comment" }, {})
	end
	function command.nosign()
		--: returns(OfFossilCommit)
		return made({ "--nosign" }, {})
	end
	function command.nosync()
		--: returns(OfFossilCommit)
		return made({ "--nosync" }, {})
	end
	function command.override_lock()
		--: returns(OfFossilCommit)
		return made({ "--override-lock" }, {})
	end
	function command.private()
		--: returns(OfFossilCommit)
		return made({ "--private" }, {})
	end
	function command.proxy(value)
		--: is(value, String)
		--: returns(OfFossilCommit)
		return made({ "--proxy", words.checked_text(value) }, {  })
	end
	function command.tag(value)
		--: is(value, String)
		--: returns(OfFossilCommit)
		return made({ "--tag", words.checked_text(value) }, {  })
	end
	function command.trace()
		--: returns(OfFossilCommit)
		return made({ "--trace" }, {})
	end
	function command.user_override(value)
		--: is(value, String)
		--: returns(OfFossilCommit)
		return made({ "--user-override", words.checked_text(value) }, {  })
	end
	M.commit = command
end

--: OfFossilConfiguration = { is = "fossil configuration", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilConfiguration, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilConfiguration)
		return { is = "fossil configuration", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilConfiguration))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "configuration" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilConfiguration)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilConfiguration)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilConfiguration)
		return made({ words.checked_text(value) }, {})
	end
	function command.proxy(value)
		--: is(value, String)
		--: returns(OfFossilConfiguration)
		return made({ "--proxy", words.checked_text(value) }, {  })
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfFossilConfiguration)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	M.configuration = command
end

--: OfFossilDbstat = { is = "fossil dbstat", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilDbstat, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilDbstat)
		return { is = "fossil dbstat", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilDbstat))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "dbstat" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilDbstat)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilDbstat)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilDbstat)
		return made({ words.checked_text(value) }, {})
	end
	function command.brief()
		--: returns(OfFossilDbstat)
		return made({ "--brief" }, {})
	end
	function command.db_check()
		--: returns(OfFossilDbstat)
		return made({ "--db-check" }, {})
	end
	function command.db_verify()
		--: returns(OfFossilDbstat)
		return made({ "--db-verify" }, {})
	end
	function command.omit_version_info()
		--: returns(OfFossilDbstat)
		return made({ "--omit-version-info" }, {})
	end
	M.dbstat = command
end

--: OfFossilDeconstruct = { is = "fossil deconstruct", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilDeconstruct, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilDeconstruct)
		return { is = "fossil deconstruct", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilDeconstruct))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "deconstruct" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilDeconstruct)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilDeconstruct)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilDeconstruct)
		return made({ words.checked_text(value) }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfFossilDeconstruct)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.keep_rid1()
		--: returns(OfFossilDeconstruct)
		return made({ "--keep-rid1" }, {})
	end
	function command.prefixlength(value)
		--: is(value, Number)
		--: returns(OfFossilDeconstruct)
		return made({ "--prefixlength", words.text_from_number(value) }, {  })
	end
	function command.private()
		--: returns(OfFossilDeconstruct)
		return made({ "--private" }, {})
	end
	function command.keep_private()
		--: returns(OfFossilDeconstruct)
		return made({ "--keep-private" }, {})
	end
	M.deconstruct = command
end

--: OfFossilDelete = { is = "fossil delete", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilDelete, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilDelete)
		return { is = "fossil delete", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilDelete))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "delete" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilDelete)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilDelete)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilDelete)
		return made({ words.checked_text(value) }, {})
	end
	function command.soft()
		--: returns(OfFossilDelete)
		return made({ "--soft" }, {})
	end
	function command.hard()
		--: returns(OfFossilDelete)
		return made({ "--hard" }, {})
	end
	function command.case_sensitive(value)
		--: is(value, String)
		--: returns(OfFossilDelete)
		return made({ "--case-sensitive", words.checked_text(value) }, {  })
	end
	function command.dry_run()
		--: returns(OfFossilDelete)
		return made({ "--dry-run" }, {})
	end
	function command.reset()
		--: returns(OfFossilDelete)
		return made({ "--reset" }, {})
	end
	function command.verbose()
		--: returns(OfFossilDelete)
		return made({ "--verbose" }, {})
	end
	M.delete = command
end

--: OfFossilDescendants = { is = "fossil descendants", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilDescendants, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilDescendants)
		return { is = "fossil descendants", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilDescendants))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "descendants" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilDescendants)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilDescendants)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilDescendants)
		return made({ words.checked_text(value) }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfFossilDescendants)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.width(value)
		--: is(value, Number)
		--: returns(OfFossilDescendants)
		return made({ "--width", words.text_from_number(value) }, {  })
	end
	M.descendants = command
end

--: OfFossilDescribe = { is = "fossil describe", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilDescribe, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilDescribe)
		return { is = "fossil describe", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilDescribe))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "describe" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilDescribe)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilDescribe)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilDescribe)
		return made({ words.checked_text(value) }, {})
	end
	function command.digits()
		--: returns(OfFossilDescribe)
		return made({ "--digits" }, {})
	end
	function command.dirty()
		--: returns(OfFossilDescribe)
		return made({ "--dirty" }, {})
	end
	function command.long()
		--: returns(OfFossilDescribe)
		return made({ "--long" }, {})
	end
	function command.match(value)
		--: is(value, String)
		--: returns(OfFossilDescribe)
		return made({ "--match", words.checked_text(value) }, {  })
	end
	M.describe = command
end

--: OfFossilDetach = { is = "fossil detach", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilDetach, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilDetach)
		return { is = "fossil detach", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilDetach))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "detach" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilDetach)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilDetach)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilDetach)
		return made({ words.checked_text(value) }, {})
	end
	M.detach = command
end

--: OfFossilDiff = { is = "fossil diff", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilDiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilDiff)
		return { is = "fossil diff", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilDiff))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "diff" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilDiff)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilDiff)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilDiff)
		return made({ words.checked_text(value) }, {})
	end
	function command.tk()
		--: returns(OfFossilDiff)
		return made({ "--tk" }, {})
	end
	function command.by()
		--: returns(OfFossilDiff)
		return made({ "--by" }, {})
	end
	function command.b()
		--: returns(OfFossilDiff)
		return made({ "-b" }, {})
	end
	function command.y()
		--: returns(OfFossilDiff)
		return made({ "-y" }, {})
	end
	function command.webpage()
		--: returns(OfFossilDiff)
		return made({ "--webpage" }, {})
	end
	function command.webpage_()
		--: returns(OfFossilDiff)
		return made({ "--webpage" }, {})
	end
	function command.binary(value)
		--: is(value, String)
		--: returns(OfFossilDiff)
		return made({ "--binary", words.checked_text(value) }, {  })
	end
	function command.branch(value)
		--: is(value, String)
		--: returns(OfFossilDiff)
		return made({ "--branch", words.checked_text(value) }, {  })
	end
	function command.brief()
		--: returns(OfFossilDiff)
		return made({ "--brief" }, {})
	end
	function command.browser()
		--: returns(OfFossilDiff)
		return made({ "--browser" }, {})
	end
	function command.ci(value)
		--: is(value, String)
		--: returns(OfFossilDiff)
		return made({ "-ci", words.checked_text(value) }, {  })
	end
	function command.checkin(value)
		--: is(value, String)
		--: returns(OfFossilDiff)
		return made({ "--checkin", words.checked_text(value) }, {  })
	end
	function command.command(value)
		--: is(value, String)
		--: returns(OfFossilDiff)
		return made({ "--command", words.checked_text(value) }, {  })
	end
	function command.context(value)
		--: is(value, Number)
		--: returns(OfFossilDiff)
		return made({ "--context", words.text_from_number(value) }, {  })
	end
	function command.dark()
		--: returns(OfFossilDiff)
		return made({ "--dark" }, {})
	end
	function command.diff_binary(value)
		--: is(value, String)
		--: returns(OfFossilDiff)
		return made({ "--diff-binary", words.checked_text(value) }, {  })
	end
	function command.exec_abs_paths()
		--: returns(OfFossilDiff)
		return made({ "--exec-abs-paths" }, {})
	end
	function command.exec_rel_paths()
		--: returns(OfFossilDiff)
		return made({ "--exec-rel-paths" }, {})
	end
	function command.from(value)
		--: is(value, String)
		--: returns(OfFossilDiff)
		return made({ "--from", words.checked_text(value) }, {  })
	end
	function command.ignore_all_space()
		--: returns(OfFossilDiff)
		return made({ "--ignore-all-space" }, {})
	end
	function command.internal()
		--: returns(OfFossilDiff)
		return made({ "--internal" }, {})
	end
	function command.invert()
		--: returns(OfFossilDiff)
		return made({ "--invert" }, {})
	end
	function command.json()
		--: returns(OfFossilDiff)
		return made({ "--json" }, {})
	end
	function command.linenum()
		--: returns(OfFossilDiff)
		return made({ "--linenum" }, {})
	end
	function command.new_file()
		--: returns(OfFossilDiff)
		return made({ "--new-file" }, {})
	end
	function command.numstat()
		--: returns(OfFossilDiff)
		return made({ "--numstat" }, {})
	end
	function command.side_by_side()
		--: returns(OfFossilDiff)
		return made({ "--side-by-side" }, {})
	end
	function command.strip_trailing_cr()
		--: returns(OfFossilDiff)
		return made({ "--strip-trailing-cr" }, {})
	end
	function command.tcl()
		--: returns(OfFossilDiff)
		return made({ "--tcl" }, {})
	end
	function command.tclsh(value)
		--: is(value, Place)
		--: returns(OfFossilDiff)
		return made({ "--tclsh", value.path }, { value })
	end
	function command.to(value)
		--: is(value, String)
		--: returns(OfFossilDiff)
		return made({ "--to", words.checked_text(value) }, {  })
	end
	function command.undo()
		--: returns(OfFossilDiff)
		return made({ "--undo" }, {})
	end
	function command.unified()
		--: returns(OfFossilDiff)
		return made({ "--unified" }, {})
	end
	function command.verbose()
		--: returns(OfFossilDiff)
		return made({ "--verbose" }, {})
	end
	function command.versions()
		--: returns(OfFossilDiff)
		return made({ "--versions" }, {})
	end
	function command.width(value)
		--: is(value, Number)
		--: returns(OfFossilDiff)
		return made({ "--width", words.text_from_number(value) }, {  })
	end
	function command.ignore_trailing_space()
		--: returns(OfFossilDiff)
		return made({ "--ignore-trailing-space" }, {})
	end
	M.diff = command
end

--: OfFossilExport = { is = "fossil export", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilExport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilExport)
		return { is = "fossil export", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilExport))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "export" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilExport)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilExport)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilExport)
		return made({ words.checked_text(value) }, {})
	end
	function command.git()
		--: returns(OfFossilExport)
		return made({ "--git" }, {})
	end
	M.export = command
end

--: OfFossilExtras = { is = "fossil extras", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilExtras, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilExtras)
		return { is = "fossil extras", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilExtras))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "extras" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilExtras)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilExtras)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilExtras)
		return made({ words.checked_text(value) }, {})
	end
	function command.abs_paths()
		--: returns(OfFossilExtras)
		return made({ "--abs-paths" }, {})
	end
	function command.case_sensitive(value)
		--: is(value, String)
		--: returns(OfFossilExtras)
		return made({ "--case-sensitive", words.checked_text(value) }, {  })
	end
	function command.dotfiles()
		--: returns(OfFossilExtras)
		return made({ "--dotfiles" }, {})
	end
	function command.header()
		--: returns(OfFossilExtras)
		return made({ "--header" }, {})
	end
	function command.ignore(value)
		--: is(value, String)
		--: returns(OfFossilExtras)
		return made({ "--ignore", words.checked_text(value) }, {  })
	end
	function command.rel_paths()
		--: returns(OfFossilExtras)
		return made({ "--rel-paths" }, {})
	end
	function command.tree()
		--: returns(OfFossilExtras)
		return made({ "--tree" }, {})
	end
	M.extras = command
end

--: OfFossilFdiff = { is = "fossil fdiff", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilFdiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilFdiff)
		return { is = "fossil fdiff", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilFdiff))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "fdiff" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilFdiff)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilFdiff)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilFdiff)
		return made({ words.checked_text(value) }, {})
	end
	M.fdiff = command
end

--: OfFossilFinfo = { is = "fossil finfo", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilFinfo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilFinfo)
		return { is = "fossil finfo", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilFinfo))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "finfo" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilFinfo)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilFinfo)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilFinfo)
		return made({ words.checked_text(value) }, {})
	end
	function command.brief()
		--: returns(OfFossilFinfo)
		return made({ "--brief" }, {})
	end
	function command.case_sensitive(value)
		--: is(value, String)
		--: returns(OfFossilFinfo)
		return made({ "--case-sensitive", words.checked_text(value) }, {  })
	end
	function command.id()
		--: returns(OfFossilFinfo)
		return made({ "--id" }, {})
	end
	function command.log()
		--: returns(OfFossilFinfo)
		return made({ "--log" }, {})
	end
	function command.limit(value)
		--: is(value, Number)
		--: returns(OfFossilFinfo)
		return made({ "--limit", words.text_from_number(value) }, {  })
	end
	function command.offset(value)
		--: is(value, String)
		--: returns(OfFossilFinfo)
		return made({ "--offset", words.checked_text(value) }, {  })
	end
	function command.print()
		--: returns(OfFossilFinfo)
		return made({ "--print" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfFossilFinfo)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.status()
		--: returns(OfFossilFinfo)
		return made({ "--status" }, {})
	end
	function command.verbose()
		--: returns(OfFossilFinfo)
		return made({ "--verbose" }, {})
	end
	function command.width(value)
		--: is(value, Number)
		--: returns(OfFossilFinfo)
		return made({ "--width", words.text_from_number(value) }, {  })
	end
	M.finfo = command
end

--: OfFossilForget = { is = "fossil forget", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilForget, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilForget)
		return { is = "fossil forget", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilForget))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "forget" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilForget)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilForget)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilForget)
		return made({ words.checked_text(value) }, {})
	end
	function command.soft()
		--: returns(OfFossilForget)
		return made({ "--soft" }, {})
	end
	function command.hard()
		--: returns(OfFossilForget)
		return made({ "--hard" }, {})
	end
	function command.case_sensitive(value)
		--: is(value, String)
		--: returns(OfFossilForget)
		return made({ "--case-sensitive", words.checked_text(value) }, {  })
	end
	function command.dry_run()
		--: returns(OfFossilForget)
		return made({ "--dry-run" }, {})
	end
	function command.reset()
		--: returns(OfFossilForget)
		return made({ "--reset" }, {})
	end
	function command.verbose()
		--: returns(OfFossilForget)
		return made({ "--verbose" }, {})
	end
	M.forget = command
end

--: OfFossilFtsConfig = { is = "fossil fts-config", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilFtsConfig, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilFtsConfig)
		return { is = "fossil fts-config", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilFtsConfig))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "fts-config" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilFtsConfig)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilFtsConfig)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilFtsConfig)
		return made({ words.checked_text(value) }, {})
	end
	M.fts_config = command
end

--: OfFossilFtsConfigDisable = { is = "fossil fts-config disable", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilFtsConfigDisable, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilFtsConfigDisable)
		return { is = "fossil fts-config disable", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilFtsConfigDisable))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "fts-config", "disable" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilFtsConfigDisable)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilFtsConfigDisable)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilFtsConfigDisable)
		return made({ words.checked_text(value) }, {})
	end
	M.fts_config_disable = command
end

--: OfFossilFtsConfigEnable = { is = "fossil fts-config enable", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilFtsConfigEnable, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilFtsConfigEnable)
		return { is = "fossil fts-config enable", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilFtsConfigEnable))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "fts-config", "enable" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilFtsConfigEnable)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilFtsConfigEnable)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilFtsConfigEnable)
		return made({ words.checked_text(value) }, {})
	end
	M.fts_config_enable = command
end

--: OfFossilFtsConfigTokenizer = { is = "fossil fts-config tokenizer", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilFtsConfigTokenizer, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilFtsConfigTokenizer)
		return { is = "fossil fts-config tokenizer", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilFtsConfigTokenizer))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "fts-config", "tokenizer" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilFtsConfigTokenizer)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilFtsConfigTokenizer)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilFtsConfigTokenizer)
		return made({ words.checked_text(value) }, {})
	end
	M.fts_config_tokenizer = command
end

--: OfFossilFusefs = { is = "fossil fusefs", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilFusefs, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilFusefs)
		return { is = "fossil fusefs", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilFusefs))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "fusefs" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilFusefs)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilFusefs)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilFusefs)
		return made({ words.checked_text(value) }, {})
	end
	function command.debug()
		--: returns(OfFossilFusefs)
		return made({ "--debug" }, {})
	end
	M.fusefs = command
end

--: OfFossilGdiff = { is = "fossil gdiff", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilGdiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilGdiff)
		return { is = "fossil gdiff", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilGdiff))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "gdiff" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilGdiff)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilGdiff)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilGdiff)
		return made({ words.checked_text(value) }, {})
	end
	function command.tk()
		--: returns(OfFossilGdiff)
		return made({ "--tk" }, {})
	end
	function command.by()
		--: returns(OfFossilGdiff)
		return made({ "--by" }, {})
	end
	function command.b()
		--: returns(OfFossilGdiff)
		return made({ "-b" }, {})
	end
	function command.y()
		--: returns(OfFossilGdiff)
		return made({ "-y" }, {})
	end
	function command.webpage()
		--: returns(OfFossilGdiff)
		return made({ "--webpage" }, {})
	end
	function command.webpage_()
		--: returns(OfFossilGdiff)
		return made({ "--webpage" }, {})
	end
	function command.binary(value)
		--: is(value, String)
		--: returns(OfFossilGdiff)
		return made({ "--binary", words.checked_text(value) }, {  })
	end
	function command.branch(value)
		--: is(value, String)
		--: returns(OfFossilGdiff)
		return made({ "--branch", words.checked_text(value) }, {  })
	end
	function command.brief()
		--: returns(OfFossilGdiff)
		return made({ "--brief" }, {})
	end
	function command.browser()
		--: returns(OfFossilGdiff)
		return made({ "--browser" }, {})
	end
	function command.ci(value)
		--: is(value, String)
		--: returns(OfFossilGdiff)
		return made({ "-ci", words.checked_text(value) }, {  })
	end
	function command.checkin(value)
		--: is(value, String)
		--: returns(OfFossilGdiff)
		return made({ "--checkin", words.checked_text(value) }, {  })
	end
	function command.command(value)
		--: is(value, String)
		--: returns(OfFossilGdiff)
		return made({ "--command", words.checked_text(value) }, {  })
	end
	function command.context(value)
		--: is(value, Number)
		--: returns(OfFossilGdiff)
		return made({ "--context", words.text_from_number(value) }, {  })
	end
	function command.dark()
		--: returns(OfFossilGdiff)
		return made({ "--dark" }, {})
	end
	function command.diff_binary(value)
		--: is(value, String)
		--: returns(OfFossilGdiff)
		return made({ "--diff-binary", words.checked_text(value) }, {  })
	end
	function command.exec_abs_paths()
		--: returns(OfFossilGdiff)
		return made({ "--exec-abs-paths" }, {})
	end
	function command.exec_rel_paths()
		--: returns(OfFossilGdiff)
		return made({ "--exec-rel-paths" }, {})
	end
	function command.from(value)
		--: is(value, String)
		--: returns(OfFossilGdiff)
		return made({ "--from", words.checked_text(value) }, {  })
	end
	function command.ignore_all_space()
		--: returns(OfFossilGdiff)
		return made({ "--ignore-all-space" }, {})
	end
	function command.internal()
		--: returns(OfFossilGdiff)
		return made({ "--internal" }, {})
	end
	function command.invert()
		--: returns(OfFossilGdiff)
		return made({ "--invert" }, {})
	end
	function command.json()
		--: returns(OfFossilGdiff)
		return made({ "--json" }, {})
	end
	function command.linenum()
		--: returns(OfFossilGdiff)
		return made({ "--linenum" }, {})
	end
	function command.new_file()
		--: returns(OfFossilGdiff)
		return made({ "--new-file" }, {})
	end
	function command.numstat()
		--: returns(OfFossilGdiff)
		return made({ "--numstat" }, {})
	end
	function command.side_by_side()
		--: returns(OfFossilGdiff)
		return made({ "--side-by-side" }, {})
	end
	function command.strip_trailing_cr()
		--: returns(OfFossilGdiff)
		return made({ "--strip-trailing-cr" }, {})
	end
	function command.tcl()
		--: returns(OfFossilGdiff)
		return made({ "--tcl" }, {})
	end
	function command.tclsh(value)
		--: is(value, Place)
		--: returns(OfFossilGdiff)
		return made({ "--tclsh", value.path }, { value })
	end
	function command.to(value)
		--: is(value, String)
		--: returns(OfFossilGdiff)
		return made({ "--to", words.checked_text(value) }, {  })
	end
	function command.undo()
		--: returns(OfFossilGdiff)
		return made({ "--undo" }, {})
	end
	function command.unified()
		--: returns(OfFossilGdiff)
		return made({ "--unified" }, {})
	end
	function command.verbose()
		--: returns(OfFossilGdiff)
		return made({ "--verbose" }, {})
	end
	function command.versions()
		--: returns(OfFossilGdiff)
		return made({ "--versions" }, {})
	end
	function command.width(value)
		--: is(value, Number)
		--: returns(OfFossilGdiff)
		return made({ "--width", words.text_from_number(value) }, {  })
	end
	function command.ignore_trailing_space()
		--: returns(OfFossilGdiff)
		return made({ "--ignore-trailing-space" }, {})
	end
	M.gdiff = command
end

--: OfFossilGet = { is = "fossil get", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilGet, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilGet)
		return { is = "fossil get", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilGet))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "get" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilGet)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilGet)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilGet)
		return made({ words.checked_text(value) }, {})
	end
	function command.dest(value)
		--: is(value, Place)
		--: returns(OfFossilGet)
		return made({ "--dest", value.path }, { value })
	end
	function command.force()
		--: returns(OfFossilGet)
		return made({ "--force" }, {})
	end
	function command.list()
		--: returns(OfFossilGet)
		return made({ "--list" }, {})
	end
	function command.sqlar(value)
		--: is(value, String)
		--: returns(OfFossilGet)
		return made({ "--sqlar", words.checked_text(value) }, {  })
	end
	function command.verbose()
		--: returns(OfFossilGet)
		return made({ "--verbose" }, {})
	end
	M.get = command
end

--: OfFossilGit = { is = "fossil git", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilGit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilGit)
		return { is = "fossil git", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilGit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "git" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilGit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilGit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilGit)
		return made({ words.checked_text(value) }, {})
	end
	function command.quiet()
		--: returns(OfFossilGit)
		return made({ "--quiet" }, {})
	end
	M.git = command
end

--: OfFossilGitGit = { is = "fossil git git", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilGitGit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilGitGit)
		return { is = "fossil git git", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilGitGit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "git", "git" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilGitGit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilGitGit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilGitGit)
		return made({ words.checked_text(value) }, {})
	end
	function command.autopush(value)
		--: is(value, String)
		--: returns(OfFossilGitGit)
		return made({ "--autopush", words.checked_text(value) }, {  })
	end
	function command.debug(value)
		--: is(value, Place)
		--: returns(OfFossilGitGit)
		return made({ "--debug", value.path }, { value })
	end
	function command.force()
		--: returns(OfFossilGitGit)
		return made({ "--force" }, {})
	end
	function command.if_mirrored()
		--: returns(OfFossilGitGit)
		return made({ "--if-mirrored" }, {})
	end
	function command.limit(value)
		--: is(value, Number)
		--: returns(OfFossilGitGit)
		return made({ "--limit", words.text_from_number(value) }, {  })
	end
	function command.mainbranch(value)
		--: is(value, String)
		--: returns(OfFossilGitGit)
		return made({ "--mainbranch", words.checked_text(value) }, {  })
	end
	function command.quiet()
		--: returns(OfFossilGitGit)
		return made({ "--quiet" }, {})
	end
	function command.verbose()
		--: returns(OfFossilGitGit)
		return made({ "--verbose" }, {})
	end
	M.git_git = command
end

--: OfFossilGrep = { is = "fossil grep", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilGrep, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilGrep)
		return { is = "fossil grep", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilGrep))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "grep" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilGrep)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilGrep)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilGrep)
		return made({ words.checked_text(value) }, {})
	end
	function command.count()
		--: returns(OfFossilGrep)
		return made({ "--count" }, {})
	end
	function command.ignore_case()
		--: returns(OfFossilGrep)
		return made({ "--ignore-case" }, {})
	end
	function command.files_with_matches()
		--: returns(OfFossilGrep)
		return made({ "--files-with-matches" }, {})
	end
	function command.once()
		--: returns(OfFossilGrep)
		return made({ "--once" }, {})
	end
	function command.no_messages()
		--: returns(OfFossilGrep)
		return made({ "--no-messages" }, {})
	end
	function command.invert_match()
		--: returns(OfFossilGrep)
		return made({ "--invert-match" }, {})
	end
	function command.verbose()
		--: returns(OfFossilGrep)
		return made({ "--verbose" }, {})
	end
	M.grep = command
end

--: OfFossilHashPolicy = { is = "fossil hash-policy", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilHashPolicy, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilHashPolicy)
		return { is = "fossil hash-policy", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilHashPolicy))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "hash-policy" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilHashPolicy)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilHashPolicy)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilHashPolicy)
		return made({ words.checked_text(value) }, {})
	end
	M.hash_policy = command
end

--: OfFossilHook = { is = "fossil hook", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilHook, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilHook)
		return { is = "fossil hook", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilHook))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "hook" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilHook)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilHook)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilHook)
		return made({ words.checked_text(value) }, {})
	end
	function command.sequence()
		--: returns(OfFossilHook)
		return made({ "--sequence" }, {})
	end
	M.hook = command
end

--: OfFossilHookHook = { is = "fossil hook hook", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilHookHook, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilHookHook)
		return { is = "fossil hook hook", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilHookHook))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "hook", "hook" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilHookHook)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilHookHook)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilHookHook)
		return made({ words.checked_text(value) }, {})
	end
	function command.dry_run()
		--: returns(OfFossilHookHook)
		return made({ "--dry-run" }, {})
	end
	function command.base_rcvid(value)
		--: is(value, Number)
		--: returns(OfFossilHookHook)
		return made({ "--base-rcvid", words.text_from_number(value) }, {  })
	end
	function command.new_rcvid(value)
		--: is(value, String)
		--: returns(OfFossilHookHook)
		return made({ "--new-rcvid", words.checked_text(value) }, {  })
	end
	function command.aux_file(value)
		--: is(value, String)
		--: returns(OfFossilHookHook)
		return made({ "--aux-file", words.checked_text(value) }, {  })
	end
	M.hook_hook = command
end

--: OfFossilHttp = { is = "fossil http", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilHttp, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilHttp)
		return { is = "fossil http", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilHttp))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "http" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilHttp)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilHttp)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilHttp)
		return made({ words.checked_text(value) }, {})
	end
	function command.acme()
		--: returns(OfFossilHttp)
		return made({ "--acme" }, {})
	end
	function command.baseurl(value)
		--: is(value, String)
		--: returns(OfFossilHttp)
		return made({ "--baseurl", words.checked_text(value) }, {  })
	end
	function command.cert(value)
		--: is(value, Place)
		--: returns(OfFossilHttp)
		return made({ "--cert", value.path }, { value })
	end
	function command.chroot(value)
		--: is(value, Place)
		--: returns(OfFossilHttp)
		return made({ "--chroot", value.path }, { value })
	end
	function command.ckout_alias(value)
		--: is(value, Number)
		--: returns(OfFossilHttp)
		return made({ "--ckout-alias", words.text_from_number(value) }, {  })
	end
	function command.extroot(value)
		--: is(value, Place)
		--: returns(OfFossilHttp)
		return made({ "--extroot", value.path }, { value })
	end
	function command.files(value)
		--: is(value, String)
		--: returns(OfFossilHttp)
		return made({ "--files", words.checked_text(value) }, {  })
	end
	function command.host(value)
		--: is(value, String)
		--: returns(OfFossilHttp)
		return made({ "--host", words.checked_text(value) }, {  })
	end
	function command.https()
		--: returns(OfFossilHttp)
		return made({ "--https" }, {})
	end
	function command.in_(value)
		--: is(value, Place)
		--: returns(OfFossilHttp)
		return made({ "--in", value.path }, { value })
	end
	function command.ipaddr(value)
		--: is(value, String)
		--: returns(OfFossilHttp)
		return made({ "--ipaddr", words.checked_text(value) }, {  })
	end
	function command.jsmode(value)
		--: is(value, String)
		--: returns(OfFossilHttp)
		return made({ "--jsmode", words.checked_text(value) }, {  })
	end
	function command.localauth()
		--: returns(OfFossilHttp)
		return made({ "--localauth" }, {})
	end
	function command.mainmenu(value)
		--: is(value, Place)
		--: returns(OfFossilHttp)
		return made({ "--mainmenu", value.path }, { value })
	end
	function command.nocompress()
		--: returns(OfFossilHttp)
		return made({ "--nocompress" }, {})
	end
	function command.nodelay()
		--: returns(OfFossilHttp)
		return made({ "--nodelay" }, {})
	end
	function command.nojail()
		--: returns(OfFossilHttp)
		return made({ "--nojail" }, {})
	end
	function command.nossl()
		--: returns(OfFossilHttp)
		return made({ "--nossl" }, {})
	end
	function command.notfound(value)
		--: is(value, String)
		--: returns(OfFossilHttp)
		return made({ "--notfound", words.checked_text(value) }, {  })
	end
	function command.out(value)
		--: is(value, Place)
		--: returns(OfFossilHttp)
		return made({ "--out", value.path }, { value })
	end
	function command.pkey(value)
		--: is(value, Place)
		--: returns(OfFossilHttp)
		return made({ "--pkey", value.path }, { value })
	end
	function command.repolist()
		--: returns(OfFossilHttp)
		return made({ "--repolist" }, {})
	end
	function command.scgi()
		--: returns(OfFossilHttp)
		return made({ "--scgi" }, {})
	end
	function command.skin(value)
		--: is(value, String)
		--: returns(OfFossilHttp)
		return made({ "--skin", words.checked_text(value) }, {  })
	end
	function command.th_trace()
		--: returns(OfFossilHttp)
		return made({ "--th-trace" }, {})
	end
	function command.usepidkey()
		--: returns(OfFossilHttp)
		return made({ "--usepidkey" }, {})
	end
	M.http = command
end

--: OfFossilImport = { is = "fossil import", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilImport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilImport)
		return { is = "fossil import", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilImport))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "import" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilImport)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilImport)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilImport)
		return made({ words.checked_text(value) }, {})
	end
	function command.git()
		--: returns(OfFossilImport)
		return made({ "--git" }, {})
	end
	function command.import_marks(value)
		--: is(value, Place)
		--: returns(OfFossilImport)
		return made({ "--import-marks", value.path }, { value })
	end
	function command.export_marks()
		--: returns(OfFossilImport)
		return made({ "--export-marks" }, {})
	end
	function command.rename_master(value)
		--: is(value, String)
		--: returns(OfFossilImport)
		return made({ "--rename-master", words.checked_text(value) }, {  })
	end
	function command.use_author()
		--: returns(OfFossilImport)
		return made({ "--use-author" }, {})
	end
	function command.attribute()
		--: returns(OfFossilImport)
		return made({ "--attribute" }, {})
	end
	function command.svn()
		--: returns(OfFossilImport)
		return made({ "--svn" }, {})
	end
	function command.trunk(value)
		--: is(value, Place)
		--: returns(OfFossilImport)
		return made({ "--trunk", value.path }, { value })
	end
	function command.branches(value)
		--: is(value, Place)
		--: returns(OfFossilImport)
		return made({ "--branches", value.path }, { value })
	end
	function command.tags(value)
		--: is(value, Place)
		--: returns(OfFossilImport)
		return made({ "--tags", value.path }, { value })
	end
	function command.base(value)
		--: is(value, Place)
		--: returns(OfFossilImport)
		return made({ "--base", value.path }, { value })
	end
	function command.flat()
		--: returns(OfFossilImport)
		return made({ "--flat" }, {})
	end
	function command.rev_tags()
		--: returns(OfFossilImport)
		return made({ "--rev-tags" }, {})
	end
	function command.no_rev_tags()
		--: returns(OfFossilImport)
		return made({ "--no-rev-tags" }, {})
	end
	function command.rename_rev(value)
		--: is(value, String)
		--: returns(OfFossilImport)
		return made({ "--rename-rev", words.checked_text(value) }, {  })
	end
	function command.ignore_tree(value)
		--: is(value, Place)
		--: returns(OfFossilImport)
		return made({ "--ignore-tree", value.path }, { value })
	end
	function command.incremental()
		--: returns(OfFossilImport)
		return made({ "--incremental" }, {})
	end
	function command.force()
		--: returns(OfFossilImport)
		return made({ "--force" }, {})
	end
	function command.quiet()
		--: returns(OfFossilImport)
		return made({ "--quiet" }, {})
	end
	function command.no_rebuild()
		--: returns(OfFossilImport)
		return made({ "--no-rebuild" }, {})
	end
	function command.no_vacuum()
		--: returns(OfFossilImport)
		return made({ "--no-vacuum" }, {})
	end
	function command.rename_trunk(value)
		--: is(value, String)
		--: returns(OfFossilImport)
		return made({ "--rename-trunk", words.checked_text(value) }, {  })
	end
	function command.rename_branch(value)
		--: is(value, String)
		--: returns(OfFossilImport)
		return made({ "--rename-branch", words.checked_text(value) }, {  })
	end
	function command.rename_tag(value)
		--: is(value, String)
		--: returns(OfFossilImport)
		return made({ "--rename-tag", words.checked_text(value) }, {  })
	end
	function command.admin_user(value)
		--: is(value, String)
		--: returns(OfFossilImport)
		return made({ "--admin-user", words.checked_text(value) }, {  })
	end
	M.import = command
end

--: OfFossilInfo = { is = "fossil info", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilInfo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilInfo)
		return { is = "fossil info", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilInfo))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "info" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilInfo)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilInfo)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilInfo)
		return made({ words.checked_text(value) }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfFossilInfo)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.verbose()
		--: returns(OfFossilInfo)
		return made({ "--verbose" }, {})
	end
	M.info = command
end

--: OfFossilInit = { is = "fossil init", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilInit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilInit)
		return { is = "fossil init", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilInit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "init" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilInit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilInit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilInit)
		return made({ words.checked_text(value) }, {})
	end
	function command.template()
		--: returns(OfFossilInit)
		return made({ "--template" }, {})
	end
	function command.admin_user(value)
		--: is(value, String)
		--: returns(OfFossilInit)
		return made({ "--admin-user", words.checked_text(value) }, {  })
	end
	function command.date_override(value)
		--: is(value, String)
		--: returns(OfFossilInit)
		return made({ "--date-override", words.checked_text(value) }, {  })
	end
	function command.sha1()
		--: returns(OfFossilInit)
		return made({ "--sha1" }, {})
	end
	function command.project_name()
		--: returns(OfFossilInit)
		return made({ "--project-name" }, {})
	end
	function command.project_desc()
		--: returns(OfFossilInit)
		return made({ "--project-desc" }, {})
	end
	M.init = command
end

--: OfFossilInterwiki = { is = "fossil interwiki", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilInterwiki, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilInterwiki)
		return { is = "fossil interwiki", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilInterwiki))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "interwiki" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilInterwiki)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilInterwiki)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilInterwiki)
		return made({ words.checked_text(value) }, {})
	end
	M.interwiki = command
end

--: OfFossilJson = { is = "fossil json", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilJson, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilJson)
		return { is = "fossil json", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilJson))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "json" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilJson)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilJson)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilJson)
		return made({ words.checked_text(value) }, {})
	end
	M.json = command
end

--: OfFossilLeaves = { is = "fossil leaves", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilLeaves, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilLeaves)
		return { is = "fossil leaves", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilLeaves))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "leaves" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilLeaves)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilLeaves)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilLeaves)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfFossilLeaves)
		return made({ "--all" }, {})
	end
	function command.bybranch()
		--: returns(OfFossilLeaves)
		return made({ "--bybranch" }, {})
	end
	function command.closed()
		--: returns(OfFossilLeaves)
		return made({ "--closed" }, {})
	end
	function command.multiple()
		--: returns(OfFossilLeaves)
		return made({ "--multiple" }, {})
	end
	function command.recompute()
		--: returns(OfFossilLeaves)
		return made({ "--recompute" }, {})
	end
	function command.width(value)
		--: is(value, Number)
		--: returns(OfFossilLeaves)
		return made({ "--width", words.text_from_number(value) }, {  })
	end
	M.leaves = command
end

--: OfFossilLoginGroup = { is = "fossil login-group", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilLoginGroup, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilLoginGroup)
		return { is = "fossil login-group", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilLoginGroup))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "login-group" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilLoginGroup)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilLoginGroup)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilLoginGroup)
		return made({ words.checked_text(value) }, {})
	end
	M.login_group = command
end

--: OfFossilLs = { is = "fossil ls", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilLs, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilLs)
		return { is = "fossil ls", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilLs))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "ls" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilLs)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilLs)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilLs)
		return made({ words.checked_text(value) }, {})
	end
	function command.age()
		--: returns(OfFossilLs)
		return made({ "--age" }, {})
	end
	function command.h()
		--: returns(OfFossilLs)
		return made({ "-h" }, {})
	end
	function command.H()
		--: returns(OfFossilLs)
		return made({ "-H" }, {})
	end
	function command.hash()
		--: returns(OfFossilLs)
		return made({ "--hash" }, {})
	end
	function command.r(value)
		--: is(value, String)
		--: returns(OfFossilLs)
		return made({ "-r", words.checked_text(value) }, {  })
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfFossilLs)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.t()
		--: returns(OfFossilLs)
		return made({ "-t" }, {})
	end
	function command.tree()
		--: returns(OfFossilLs)
		return made({ "--tree" }, {})
	end
	function command.verbose()
		--: returns(OfFossilLs)
		return made({ "--verbose" }, {})
	end
	M.ls = command
end

--: OfFossilMd5sum = { is = "fossil md5sum", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilMd5sum, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilMd5sum)
		return { is = "fossil md5sum", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilMd5sum))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "md5sum" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilMd5sum)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilMd5sum)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilMd5sum)
		return made({ words.checked_text(value) }, {})
	end
	M.md5sum = command
end

--: OfFossilMerge = { is = "fossil merge", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilMerge, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilMerge)
		return { is = "fossil merge", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilMerge))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "merge" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilMerge)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilMerge)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilMerge)
		return made({ words.checked_text(value) }, {})
	end
	function command.backout()
		--: returns(OfFossilMerge)
		return made({ "--backout" }, {})
	end
	function command.baseline(value)
		--: is(value, String)
		--: returns(OfFossilMerge)
		return made({ "--baseline", words.checked_text(value) }, {  })
	end
	function command.binary(value)
		--: is(value, String)
		--: returns(OfFossilMerge)
		return made({ "--binary", words.checked_text(value) }, {  })
	end
	function command.cherrypick()
		--: returns(OfFossilMerge)
		return made({ "--cherrypick" }, {})
	end
	function command.force()
		--: returns(OfFossilMerge)
		return made({ "--force" }, {})
	end
	function command.force_missing()
		--: returns(OfFossilMerge)
		return made({ "--force-missing" }, {})
	end
	function command.integrate()
		--: returns(OfFossilMerge)
		return made({ "--integrate" }, {})
	end
	function command.keep_merge_files()
		--: returns(OfFossilMerge)
		return made({ "--keep-merge-files" }, {})
	end
	function command.dry_run()
		--: returns(OfFossilMerge)
		return made({ "--dry-run" }, {})
	end
	function command.nosync()
		--: returns(OfFossilMerge)
		return made({ "--nosync" }, {})
	end
	function command.noundo()
		--: returns(OfFossilMerge)
		return made({ "--noundo" }, {})
	end
	function command.verbose()
		--: returns(OfFossilMerge)
		return made({ "--verbose" }, {})
	end
	M.merge = command
end

--: OfFossilMergeBase = { is = "fossil merge-base", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilMergeBase, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilMergeBase)
		return { is = "fossil merge-base", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilMergeBase))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "merge-base" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilMergeBase)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilMergeBase)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilMergeBase)
		return made({ words.checked_text(value) }, {})
	end
	function command.ignore_merges()
		--: returns(OfFossilMergeBase)
		return made({ "--ignore-merges" }, {})
	end
	M.merge_base = command
end

--: OfFossilMergeInfo = { is = "fossil merge-info", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilMergeInfo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilMergeInfo)
		return { is = "fossil merge-info", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilMergeInfo))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "merge-info" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilMergeInfo)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilMergeInfo)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilMergeInfo)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfFossilMergeInfo)
		return made({ "--all" }, {})
	end
	function command.context(value)
		--: is(value, Number)
		--: returns(OfFossilMergeInfo)
		return made({ "--context", words.text_from_number(value) }, {  })
	end
	function command.dark()
		--: returns(OfFossilMergeInfo)
		return made({ "--dark" }, {})
	end
	function command.tk()
		--: returns(OfFossilMergeInfo)
		return made({ "--tk" }, {})
	end
	function command.diff12(value)
		--: is(value, Place)
		--: returns(OfFossilMergeInfo)
		return made({ "--diff12", value.path }, { value })
	end
	function command.diff13(value)
		--: is(value, Place)
		--: returns(OfFossilMergeInfo)
		return made({ "--diff13", value.path }, { value })
	end
	function command.diff23(value)
		--: is(value, Place)
		--: returns(OfFossilMergeInfo)
		return made({ "--diff23", value.path }, { value })
	end
	function command.tcl(value)
		--: is(value, Place)
		--: returns(OfFossilMergeInfo)
		return made({ "--tcl", value.path }, { value })
	end
	function command.tkdebug()
		--: returns(OfFossilMergeInfo)
		return made({ "--tkdebug" }, {})
	end
	function command.script(value)
		--: is(value, Place)
		--: returns(OfFossilMergeInfo)
		return made({ "--script", value.path }, { value })
	end
	M.merge_info = command
end

--: OfFossilMv = { is = "fossil mv", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilMv, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilMv)
		return { is = "fossil mv", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilMv))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "mv" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilMv)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilMv)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilMv)
		return made({ words.checked_text(value) }, {})
	end
	function command.soft()
		--: returns(OfFossilMv)
		return made({ "--soft" }, {})
	end
	function command.hard()
		--: returns(OfFossilMv)
		return made({ "--hard" }, {})
	end
	function command.case_sensitive(value)
		--: is(value, String)
		--: returns(OfFossilMv)
		return made({ "--case-sensitive", words.checked_text(value) }, {  })
	end
	function command.dry_run()
		--: returns(OfFossilMv)
		return made({ "--dry-run" }, {})
	end
	M.mv = command
end

--: OfFossilOpen = { is = "fossil open", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilOpen, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilOpen)
		return { is = "fossil open", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilOpen))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "open" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilOpen)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilOpen)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilOpen)
		return made({ words.checked_text(value) }, {})
	end
	function command.empty()
		--: returns(OfFossilOpen)
		return made({ "--empty" }, {})
	end
	function command.force()
		--: returns(OfFossilOpen)
		return made({ "--force" }, {})
	end
	function command.force_missing()
		--: returns(OfFossilOpen)
		return made({ "--force-missing" }, {})
	end
	function command.keep()
		--: returns(OfFossilOpen)
		return made({ "--keep" }, {})
	end
	function command.nested()
		--: returns(OfFossilOpen)
		return made({ "--nested" }, {})
	end
	function command.nosync()
		--: returns(OfFossilOpen)
		return made({ "--nosync" }, {})
	end
	function command.proxy(value)
		--: is(value, String)
		--: returns(OfFossilOpen)
		return made({ "--proxy", words.checked_text(value) }, {  })
	end
	function command.reopen(value)
		--: is(value, String)
		--: returns(OfFossilOpen)
		return made({ "--reopen", words.checked_text(value) }, {  })
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfFossilOpen)
		return made({ "--repodir", value.path }, { value })
	end
	function command.setmtime()
		--: returns(OfFossilOpen)
		return made({ "--setmtime" }, {})
	end
	function command.verbose()
		--: returns(OfFossilOpen)
		return made({ "--verbose" }, {})
	end
	function command.workdir(value)
		--: is(value, Place)
		--: returns(OfFossilOpen)
		return made({ "--workdir", value.path }, { value })
	end
	M.open = command
end

--: OfFossilPatch = { is = "fossil patch", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilPatch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilPatch)
		return { is = "fossil patch", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilPatch))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "patch" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilPatch)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilPatch)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilPatch)
		return made({ words.checked_text(value) }, {})
	end
	function command.force()
		--: returns(OfFossilPatch)
		return made({ "--force" }, {})
	end
	function command.fossilcmd(value)
		--: is(value, String)
		--: returns(OfFossilPatch)
		return made({ "--fossilcmd", words.checked_text(value) }, {  })
	end
	function command.dry_run()
		--: returns(OfFossilPatch)
		return made({ "--dry-run" }, {})
	end
	function command.verbose()
		--: returns(OfFossilPatch)
		return made({ "--verbose" }, {})
	end
	M.patch = command
end

--: OfFossilPatchPatch = { is = "fossil patch patch", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilPatchPatch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilPatchPatch)
		return { is = "fossil patch patch", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilPatchPatch))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "patch", "patch" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilPatchPatch)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilPatchPatch)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilPatchPatch)
		return made({ words.checked_text(value) }, {})
	end
	function command.force()
		--: returns(OfFossilPatchPatch)
		return made({ "--force" }, {})
	end
	function command.dry_run()
		--: returns(OfFossilPatchPatch)
		return made({ "--dry-run" }, {})
	end
	function command.verbose()
		--: returns(OfFossilPatchPatch)
		return made({ "--verbose" }, {})
	end
	M.patch_patch = command
end

--: OfFossilPikchr = { is = "fossil pikchr", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilPikchr, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilPikchr)
		return { is = "fossil pikchr", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilPikchr))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "pikchr" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilPikchr)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilPikchr)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilPikchr)
		return made({ words.checked_text(value) }, {})
	end
	function command.div()
		--: returns(OfFossilPikchr)
		return made({ "-div" }, {})
	end
	function command.div_indent()
		--: returns(OfFossilPikchr)
		return made({ "-div-indent" }, {})
	end
	function command.div_center()
		--: returns(OfFossilPikchr)
		return made({ "-div-center" }, {})
	end
	function command.div_left()
		--: returns(OfFossilPikchr)
		return made({ "-div-left" }, {})
	end
	function command.div_right()
		--: returns(OfFossilPikchr)
		return made({ "-div-right" }, {})
	end
	function command.div_toggle()
		--: returns(OfFossilPikchr)
		return made({ "-div-toggle" }, {})
	end
	function command.div_source()
		--: returns(OfFossilPikchr)
		return made({ "-div-source" }, {})
	end
	function command.src()
		--: returns(OfFossilPikchr)
		return made({ "-src" }, {})
	end
	function command.dark()
		--: returns(OfFossilPikchr)
		return made({ "-dark" }, {})
	end
	M.pikchr = command
end

--: OfFossilPraise = { is = "fossil praise", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilPraise, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilPraise)
		return { is = "fossil praise", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilPraise))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "praise" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilPraise)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilPraise)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilPraise)
		return made({ words.checked_text(value) }, {})
	end
	function command.filevers()
		--: returns(OfFossilPraise)
		return made({ "--filevers" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfFossilPraise)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	function command.log()
		--: returns(OfFossilPraise)
		return made({ "--log" }, {})
	end
	function command.limit(value)
		--: is(value, String)
		--: returns(OfFossilPraise)
		return made({ "--limit", words.checked_text(value) }, {  })
	end
	function command.origin(value)
		--: is(value, String)
		--: returns(OfFossilPraise)
		return made({ "--origin", words.checked_text(value) }, {  })
	end
	function command.t()
		--: returns(OfFossilPraise)
		return made({ "-t" }, {})
	end
	function command.T()
		--: returns(OfFossilPraise)
		return made({ "-T" }, {})
	end
	function command.ignore_all_space()
		--: returns(OfFossilPraise)
		return made({ "--ignore-all-space" }, {})
	end
	function command.ignore_trailing_space()
		--: returns(OfFossilPraise)
		return made({ "--ignore-trailing-space" }, {})
	end
	M.praise = command
end

--: OfFossilPublish = { is = "fossil publish", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilPublish, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilPublish)
		return { is = "fossil publish", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilPublish))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "publish" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilPublish)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilPublish)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilPublish)
		return made({ words.checked_text(value) }, {})
	end
	function command.only()
		--: returns(OfFossilPublish)
		return made({ "--only" }, {})
	end
	M.publish = command
end

--: OfFossilPull = { is = "fossil pull", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilPull, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilPull)
		return { is = "fossil pull", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilPull))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "pull" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilPull)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilPull)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilPull)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfFossilPull)
		return made({ "--all" }, {})
	end
	function command.httpauth(value)
		--: is(value, String)
		--: returns(OfFossilPull)
		return made({ "--httpauth", words.checked_text(value) }, {  })
	end
	function command.from_parent_project()
		--: returns(OfFossilPull)
		return made({ "--from-parent-project" }, {})
	end
	function command.ipv4()
		--: returns(OfFossilPull)
		return made({ "--ipv4" }, {})
	end
	function command.no_http_compression()
		--: returns(OfFossilPull)
		return made({ "--no-http-compression" }, {})
	end
	function command.once()
		--: returns(OfFossilPull)
		return made({ "--once" }, {})
	end
	function command.private()
		--: returns(OfFossilPull)
		return made({ "--private" }, {})
	end
	function command.project_code(value)
		--: is(value, String)
		--: returns(OfFossilPull)
		return made({ "--project-code", words.checked_text(value) }, {  })
	end
	function command.proxy(value)
		--: is(value, String)
		--: returns(OfFossilPull)
		return made({ "--proxy", words.checked_text(value) }, {  })
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfFossilPull)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ssl_identity(value)
		--: is(value, Place)
		--: returns(OfFossilPull)
		return made({ "--ssl-identity", value.path }, { value })
	end
	function command.ssh_command(value)
		--: is(value, String)
		--: returns(OfFossilPull)
		return made({ "--ssh-command", words.checked_text(value) }, {  })
	end
	function command.transport_command(value)
		--: is(value, String)
		--: returns(OfFossilPull)
		return made({ "--transport-command", words.checked_text(value) }, {  })
	end
	function command.verbose()
		--: returns(OfFossilPull)
		return made({ "--verbose" }, {})
	end
	function command.verily()
		--: returns(OfFossilPull)
		return made({ "--verily" }, {})
	end
	M.pull = command
end

--: OfFossilPurge = { is = "fossil purge", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilPurge, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilPurge)
		return { is = "fossil purge", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilPurge))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "purge" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilPurge)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilPurge)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilPurge)
		return made({ words.checked_text(value) }, {})
	end
	function command.explain()
		--: returns(OfFossilPurge)
		return made({ "--explain" }, {})
	end
	function command.dry_run()
		--: returns(OfFossilPurge)
		return made({ "--dry-run" }, {})
	end
	M.purge = command
end

--: OfFossilPush = { is = "fossil push", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilPush, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilPush)
		return { is = "fossil push", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilPush))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "push" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilPush)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilPush)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilPush)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfFossilPush)
		return made({ "--all" }, {})
	end
	function command.httpauth(value)
		--: is(value, String)
		--: returns(OfFossilPush)
		return made({ "--httpauth", words.checked_text(value) }, {  })
	end
	function command.ipv4()
		--: returns(OfFossilPush)
		return made({ "--ipv4" }, {})
	end
	function command.no_http_compression()
		--: returns(OfFossilPush)
		return made({ "--no-http-compression" }, {})
	end
	function command.once()
		--: returns(OfFossilPush)
		return made({ "--once" }, {})
	end
	function command.proxy(value)
		--: is(value, String)
		--: returns(OfFossilPush)
		return made({ "--proxy", words.checked_text(value) }, {  })
	end
	function command.private()
		--: returns(OfFossilPush)
		return made({ "--private" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfFossilPush)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ssl_identity(value)
		--: is(value, Place)
		--: returns(OfFossilPush)
		return made({ "--ssl-identity", value.path }, { value })
	end
	function command.ssh_command(value)
		--: is(value, String)
		--: returns(OfFossilPush)
		return made({ "--ssh-command", words.checked_text(value) }, {  })
	end
	function command.transport_command(value)
		--: is(value, String)
		--: returns(OfFossilPush)
		return made({ "--transport-command", words.checked_text(value) }, {  })
	end
	function command.verbose()
		--: returns(OfFossilPush)
		return made({ "--verbose" }, {})
	end
	function command.verily()
		--: returns(OfFossilPush)
		return made({ "--verily" }, {})
	end
	M.push = command
end

--: OfFossilRebuild = { is = "fossil rebuild", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilRebuild, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilRebuild)
		return { is = "fossil rebuild", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilRebuild))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "rebuild" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilRebuild)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilRebuild)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilRebuild)
		return made({ words.checked_text(value) }, {})
	end
	function command.analyze()
		--: returns(OfFossilRebuild)
		return made({ "--analyze" }, {})
	end
	function command.cluster()
		--: returns(OfFossilRebuild)
		return made({ "--cluster" }, {})
	end
	function command.compress()
		--: returns(OfFossilRebuild)
		return made({ "--compress" }, {})
	end
	function command.compress_only()
		--: returns(OfFossilRebuild)
		return made({ "--compress-only" }, {})
	end
	function command.force()
		--: returns(OfFossilRebuild)
		return made({ "--force" }, {})
	end
	function command.ifneeded()
		--: returns(OfFossilRebuild)
		return made({ "--ifneeded" }, {})
	end
	function command.index()
		--: returns(OfFossilRebuild)
		return made({ "--index" }, {})
	end
	function command.noverify()
		--: returns(OfFossilRebuild)
		return made({ "--noverify" }, {})
	end
	function command.noindex()
		--: returns(OfFossilRebuild)
		return made({ "--noindex" }, {})
	end
	function command.pagesize(value)
		--: is(value, Number)
		--: returns(OfFossilRebuild)
		return made({ "--pagesize", words.text_from_number(value) }, {  })
	end
	function command.quiet()
		--: returns(OfFossilRebuild)
		return made({ "--quiet" }, {})
	end
	function command.stats()
		--: returns(OfFossilRebuild)
		return made({ "--stats" }, {})
	end
	function command.vacuum()
		--: returns(OfFossilRebuild)
		return made({ "--vacuum" }, {})
	end
	function command.wal()
		--: returns(OfFossilRebuild)
		return made({ "--wal" }, {})
	end
	M.rebuild = command
end

--: OfFossilReconstruct = { is = "fossil reconstruct", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilReconstruct, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilReconstruct)
		return { is = "fossil reconstruct", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilReconstruct))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "reconstruct" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilReconstruct)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilReconstruct)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilReconstruct)
		return made({ words.checked_text(value) }, {})
	end
	function command.keep_rid1()
		--: returns(OfFossilReconstruct)
		return made({ "--keep-rid1" }, {})
	end
	function command.keep_private()
		--: returns(OfFossilReconstruct)
		return made({ "--keep-private" }, {})
	end
	M.reconstruct = command
end

--: OfFossilRedo = { is = "fossil redo", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilRedo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilRedo)
		return { is = "fossil redo", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilRedo))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "redo" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilRedo)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilRedo)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilRedo)
		return made({ words.checked_text(value) }, {})
	end
	function command.dry_run()
		--: returns(OfFossilRedo)
		return made({ "--dry-run" }, {})
	end
	M.redo = command
end

--: OfFossilRemote = { is = "fossil remote", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilRemote, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilRemote)
		return { is = "fossil remote", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilRemote))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "remote" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilRemote)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilRemote)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilRemote)
		return made({ words.checked_text(value) }, {})
	end
	M.remote = command
end

--: OfFossilRemoteRemote = { is = "fossil remote remote", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilRemoteRemote, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilRemoteRemote)
		return { is = "fossil remote remote", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilRemoteRemote))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "remote", "remote" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilRemoteRemote)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilRemoteRemote)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilRemoteRemote)
		return made({ words.checked_text(value) }, {})
	end
	M.remote_remote = command
end

--: OfFossilRemoteUrl = { is = "fossil remote-url", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilRemoteUrl, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilRemoteUrl)
		return { is = "fossil remote-url", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilRemoteUrl))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "remote-url" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilRemoteUrl)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilRemoteUrl)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilRemoteUrl)
		return made({ words.checked_text(value) }, {})
	end
	M.remote_url = command
end

--: OfFossilRemoteUrlRemote = { is = "fossil remote-url remote", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilRemoteUrlRemote, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilRemoteUrlRemote)
		return { is = "fossil remote-url remote", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilRemoteUrlRemote))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "remote-url", "remote" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilRemoteUrlRemote)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilRemoteUrlRemote)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilRemoteUrlRemote)
		return made({ words.checked_text(value) }, {})
	end
	M.remote_url_remote = command
end

--: OfFossilRename = { is = "fossil rename", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilRename, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilRename)
		return { is = "fossil rename", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilRename))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "rename" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilRename)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilRename)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilRename)
		return made({ words.checked_text(value) }, {})
	end
	function command.soft()
		--: returns(OfFossilRename)
		return made({ "--soft" }, {})
	end
	function command.hard()
		--: returns(OfFossilRename)
		return made({ "--hard" }, {})
	end
	function command.case_sensitive(value)
		--: is(value, String)
		--: returns(OfFossilRename)
		return made({ "--case-sensitive", words.checked_text(value) }, {  })
	end
	function command.dry_run()
		--: returns(OfFossilRename)
		return made({ "--dry-run" }, {})
	end
	M.rename = command
end

--: OfFossilRepack = { is = "fossil repack", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilRepack, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilRepack)
		return { is = "fossil repack", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilRepack))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "repack" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilRepack)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilRepack)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilRepack)
		return made({ words.checked_text(value) }, {})
	end
	M.repack = command
end

--: OfFossilReparent = { is = "fossil reparent", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilReparent, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilReparent)
		return { is = "fossil reparent", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilReparent))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "reparent" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilReparent)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilReparent)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilReparent)
		return made({ words.checked_text(value) }, {})
	end
	function command.test()
		--: returns(OfFossilReparent)
		return made({ "--test" }, {})
	end
	function command.dry_run()
		--: returns(OfFossilReparent)
		return made({ "--dry-run" }, {})
	end
	function command.date_override(value)
		--: is(value, String)
		--: returns(OfFossilReparent)
		return made({ "--date-override", words.checked_text(value) }, {  })
	end
	function command.user_override(value)
		--: is(value, String)
		--: returns(OfFossilReparent)
		return made({ "--user-override", words.checked_text(value) }, {  })
	end
	M.reparent = command
end

--: OfFossilRevert = { is = "fossil revert", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilRevert, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilRevert)
		return { is = "fossil revert", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilRevert))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "revert" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilRevert)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilRevert)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilRevert)
		return made({ words.checked_text(value) }, {})
	end
	function command.noundo()
		--: returns(OfFossilRevert)
		return made({ "--noundo" }, {})
	end
	function command.revision(value)
		--: is(value, String)
		--: returns(OfFossilRevert)
		return made({ "--revision", words.checked_text(value) }, {  })
	end
	M.revert = command
end

--: OfFossilRm = { is = "fossil rm", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilRm, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilRm)
		return { is = "fossil rm", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilRm))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "rm" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilRm)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilRm)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilRm)
		return made({ words.checked_text(value) }, {})
	end
	function command.soft()
		--: returns(OfFossilRm)
		return made({ "--soft" }, {})
	end
	function command.hard()
		--: returns(OfFossilRm)
		return made({ "--hard" }, {})
	end
	function command.case_sensitive(value)
		--: is(value, String)
		--: returns(OfFossilRm)
		return made({ "--case-sensitive", words.checked_text(value) }, {  })
	end
	function command.dry_run()
		--: returns(OfFossilRm)
		return made({ "--dry-run" }, {})
	end
	function command.reset()
		--: returns(OfFossilRm)
		return made({ "--reset" }, {})
	end
	function command.verbose()
		--: returns(OfFossilRm)
		return made({ "--verbose" }, {})
	end
	M.rm = command
end

--: OfFossilRss = { is = "fossil rss", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilRss, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilRss)
		return { is = "fossil rss", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilRss))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "rss" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilRss)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilRss)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilRss)
		return made({ words.checked_text(value) }, {})
	end
	function command.type(value)
		--: is(value, String)
		--: returns(OfFossilRss)
		return made({ "-type" .. words.checked_text(value) }, {  })
	end
	function command.limit(value)
		--: is(value, String)
		--: returns(OfFossilRss)
		return made({ "-limit" .. words.checked_text(value) }, {  })
	end
	function command.tkt(value)
		--: is(value, String)
		--: returns(OfFossilRss)
		return made({ "-tkt", words.checked_text(value) }, {  })
	end
	function command.tag(value)
		--: is(value, String)
		--: returns(OfFossilRss)
		return made({ "-tag", words.checked_text(value) }, {  })
	end
	function command.wiki(value)
		--: is(value, String)
		--: returns(OfFossilRss)
		return made({ "-wiki", words.checked_text(value) }, {  })
	end
	function command.name(value)
		--: is(value, Place)
		--: returns(OfFossilRss)
		return made({ "-name", value.path }, { value })
	end
	function command.url(value)
		--: is(value, String)
		--: returns(OfFossilRss)
		return made({ "-url", words.checked_text(value) }, {  })
	end
	M.rss = command
end

--: OfFossilScrub = { is = "fossil scrub", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilScrub, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilScrub)
		return { is = "fossil scrub", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilScrub))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "scrub" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilScrub)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilScrub)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilScrub)
		return made({ words.checked_text(value) }, {})
	end
	function command.force()
		--: returns(OfFossilScrub)
		return made({ "--force" }, {})
	end
	function command.private()
		--: returns(OfFossilScrub)
		return made({ "--private" }, {})
	end
	function command.verily()
		--: returns(OfFossilScrub)
		return made({ "--verily" }, {})
	end
	M.scrub = command
end

--: OfFossilSearch = { is = "fossil search", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilSearch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilSearch)
		return { is = "fossil search", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilSearch))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "search" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilSearch)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilSearch)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilSearch)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfFossilSearch)
		return made({ "--all" }, {})
	end
	function command.checkins()
		--: returns(OfFossilSearch)
		return made({ "--checkins" }, {})
	end
	function command.docs()
		--: returns(OfFossilSearch)
		return made({ "--docs" }, {})
	end
	function command.forum()
		--: returns(OfFossilSearch)
		return made({ "--forum" }, {})
	end
	function command.bi_help()
		--: returns(OfFossilSearch)
		return made({ "--bi-help" }, {})
	end
	function command.highlight(value)
		--: is(value, Number)
		--: returns(OfFossilSearch)
		return made({ "--highlight", words.text_from_number(value) }, {  })
	end
	function command.limit(value)
		--: is(value, Number)
		--: returns(OfFossilSearch)
		return made({ "--limit", words.text_from_number(value) }, {  })
	end
	function command.technotes()
		--: returns(OfFossilSearch)
		return made({ "--technotes" }, {})
	end
	function command.tickets()
		--: returns(OfFossilSearch)
		return made({ "--tickets" }, {})
	end
	function command.width(value)
		--: is(value, String)
		--: returns(OfFossilSearch)
		return made({ "--width", words.checked_text(value) }, {  })
	end
	function command.wiki()
		--: returns(OfFossilSearch)
		return made({ "--wiki" }, {})
	end
	M.search = command
end

--: OfFossilServer = { is = "fossil server", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilServer, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilServer)
		return { is = "fossil server", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilServer))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "server" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilServer)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilServer)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilServer)
		return made({ words.checked_text(value) }, {})
	end
	function command.port(value)
		--: is(value, String)
		--: returns(OfFossilServer)
		return made({ "--port", words.checked_text(value) }, {  })
	end
	function command.acme()
		--: returns(OfFossilServer)
		return made({ "--acme" }, {})
	end
	function command.baseurl(value)
		--: is(value, String)
		--: returns(OfFossilServer)
		return made({ "--baseurl", words.checked_text(value) }, {  })
	end
	function command.cert(value)
		--: is(value, Place)
		--: returns(OfFossilServer)
		return made({ "--cert", value.path }, { value })
	end
	function command.chroot(value)
		--: is(value, Place)
		--: returns(OfFossilServer)
		return made({ "--chroot", value.path }, { value })
	end
	function command.ckout_alias(value)
		--: is(value, String)
		--: returns(OfFossilServer)
		return made({ "--ckout-alias", words.checked_text(value) }, {  })
	end
	function command.create()
		--: returns(OfFossilServer)
		return made({ "--create" }, {})
	end
	function command.errorlog(value)
		--: is(value, Place)
		--: returns(OfFossilServer)
		return made({ "--errorlog", value.path }, { value })
	end
	function command.extpage(value)
		--: is(value, Place)
		--: returns(OfFossilServer)
		return made({ "--extpage", value.path }, { value })
	end
	function command.extroot(value)
		--: is(value, Place)
		--: returns(OfFossilServer)
		return made({ "--extroot", value.path }, { value })
	end
	function command.files(value)
		--: is(value, String)
		--: returns(OfFossilServer)
		return made({ "--files", words.checked_text(value) }, {  })
	end
	function command.fossilcmd(value)
		--: is(value, Place)
		--: returns(OfFossilServer)
		return made({ "--fossilcmd", value.path }, { value })
	end
	function command.from(value)
		--: is(value, Place)
		--: returns(OfFossilServer)
		return made({ "--from", value.path }, { value })
	end
	function command.localauth()
		--: returns(OfFossilServer)
		return made({ "--localauth" }, {})
	end
	function command.localhost()
		--: returns(OfFossilServer)
		return made({ "--localhost" }, {})
	end
	function command.https()
		--: returns(OfFossilServer)
		return made({ "--https" }, {})
	end
	function command.jsmode(value)
		--: is(value, String)
		--: returns(OfFossilServer)
		return made({ "--jsmode", words.checked_text(value) }, {  })
	end
	function command.mainmenu(value)
		--: is(value, Place)
		--: returns(OfFossilServer)
		return made({ "--mainmenu", value.path }, { value })
	end
	function command.max_latency(value)
		--: is(value, Number)
		--: returns(OfFossilServer)
		return made({ "--max-latency", words.text_from_number(value) }, {  })
	end
	function command.nobrowser()
		--: returns(OfFossilServer)
		return made({ "--nobrowser" }, {})
	end
	function command.nocompress()
		--: returns(OfFossilServer)
		return made({ "--nocompress" }, {})
	end
	function command.nojail()
		--: returns(OfFossilServer)
		return made({ "--nojail" }, {})
	end
	function command.nossl()
		--: returns(OfFossilServer)
		return made({ "--nossl" }, {})
	end
	function command.notfound(value)
		--: is(value, String)
		--: returns(OfFossilServer)
		return made({ "--notfound", words.checked_text(value) }, {  })
	end
	function command.page(value)
		--: is(value, String)
		--: returns(OfFossilServer)
		return made({ "--page", words.checked_text(value) }, {  })
	end
	function command.pkey(value)
		--: is(value, Place)
		--: returns(OfFossilServer)
		return made({ "--pkey", value.path }, { value })
	end
	function command.port_(value)
		--: is(value, String)
		--: returns(OfFossilServer)
		return made({ "--port", words.checked_text(value) }, {  })
	end
	function command.repolist()
		--: returns(OfFossilServer)
		return made({ "--repolist" }, {})
	end
	function command.scgi()
		--: returns(OfFossilServer)
		return made({ "--scgi" }, {})
	end
	function command.skin(value)
		--: is(value, String)
		--: returns(OfFossilServer)
		return made({ "--skin", words.checked_text(value) }, {  })
	end
	function command.socket_mode(value)
		--: is(value, String)
		--: returns(OfFossilServer)
		return made({ "--socket-mode", words.checked_text(value) }, {  })
	end
	function command.socket_name(value)
		--: is(value, String)
		--: returns(OfFossilServer)
		return made({ "--socket-name", words.checked_text(value) }, {  })
	end
	function command.socket_owner(value)
		--: is(value, String)
		--: returns(OfFossilServer)
		return made({ "--socket-owner", words.checked_text(value) }, {  })
	end
	function command.th_trace()
		--: returns(OfFossilServer)
		return made({ "--th-trace" }, {})
	end
	function command.usepidkey()
		--: returns(OfFossilServer)
		return made({ "--usepidkey" }, {})
	end
	M.server = command
end

--: OfFossilSettings = { is = "fossil settings", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilSettings, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilSettings)
		return { is = "fossil settings", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilSettings))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "settings" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilSettings)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilSettings)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilSettings)
		return made({ words.checked_text(value) }, {})
	end
	function command.changed()
		--: returns(OfFossilSettings)
		return made({ "--changed" }, {})
	end
	function command.exact()
		--: returns(OfFossilSettings)
		return made({ "--exact" }, {})
	end
	function command.global()
		--: returns(OfFossilSettings)
		return made({ "--global" }, {})
	end
	function command.value()
		--: returns(OfFossilSettings)
		return made({ "--value" }, {})
	end
	M.settings = command
end

--: OfFossilSha1sum = { is = "fossil sha1sum", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilSha1sum, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilSha1sum)
		return { is = "fossil sha1sum", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilSha1sum))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "sha1sum" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilSha1sum)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilSha1sum)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilSha1sum)
		return made({ words.checked_text(value) }, {})
	end
	function command.dereference()
		--: returns(OfFossilSha1sum)
		return made({ "--dereference" }, {})
	end
	M.sha1sum = command
end

--: OfFossilSha3sum = { is = "fossil sha3sum", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilSha3sum, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilSha3sum)
		return { is = "fossil sha3sum", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilSha3sum))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "sha3sum" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilSha3sum)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilSha3sum)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilSha3sum)
		return made({ words.checked_text(value) }, {})
	end
	function command._224()
		--: returns(OfFossilSha3sum)
		return made({ "--224" }, {})
	end
	function command._256()
		--: returns(OfFossilSha3sum)
		return made({ "--256" }, {})
	end
	function command._384()
		--: returns(OfFossilSha3sum)
		return made({ "--384" }, {})
	end
	function command._512()
		--: returns(OfFossilSha3sum)
		return made({ "--512" }, {})
	end
	function command.size(value)
		--: is(value, Number)
		--: returns(OfFossilSha3sum)
		return made({ "--size", words.text_from_number(value) }, {  })
	end
	function command.dereference()
		--: returns(OfFossilSha3sum)
		return made({ "--dereference" }, {})
	end
	M.sha3sum = command
end

--: OfFossilShell = { is = "fossil shell", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilShell, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilShell)
		return { is = "fossil shell", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilShell))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "shell" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilShell)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilShell)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilShell)
		return made({ words.checked_text(value) }, {})
	end
	M.shell = command
end

--: OfFossilSql = { is = "fossil sql", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilSql, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilSql)
		return { is = "fossil sql", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilSql))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "sql" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilSql)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilSql)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilSql)
		return made({ words.checked_text(value) }, {})
	end
	function command.no_repository()
		--: returns(OfFossilSql)
		return made({ "--no-repository" }, {})
	end
	function command.readonly()
		--: returns(OfFossilSql)
		return made({ "--readonly" }, {})
	end
	function command.R(value)
		--: is(value, String)
		--: returns(OfFossilSql)
		return made({ "-R", words.checked_text(value) }, {  })
	end
	function command.test()
		--: returns(OfFossilSql)
		return made({ "--test" }, {})
	end
	M.sql = command
end

--: OfFossilSqlar = { is = "fossil sqlar", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilSqlar, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilSqlar)
		return { is = "fossil sqlar", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilSqlar))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "sqlar" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilSqlar)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilSqlar)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilSqlar)
		return made({ words.checked_text(value) }, {})
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfFossilSqlar)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfFossilSqlar)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.list()
		--: returns(OfFossilSqlar)
		return made({ "--list" }, {})
	end
	function command.name(value)
		--: is(value, String)
		--: returns(OfFossilSqlar)
		return made({ "--name", words.checked_text(value) }, {  })
	end
	function command.R(value)
		--: is(value, String)
		--: returns(OfFossilSqlar)
		return made({ "-R", words.checked_text(value) }, {  })
	end
	M.sqlar = command
end

--: OfFossilSqlite3 = { is = "fossil sqlite3", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilSqlite3, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilSqlite3)
		return { is = "fossil sqlite3", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilSqlite3))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "sqlite3" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilSqlite3)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilSqlite3)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilSqlite3)
		return made({ words.checked_text(value) }, {})
	end
	function command.no_repository()
		--: returns(OfFossilSqlite3)
		return made({ "--no-repository" }, {})
	end
	function command.readonly()
		--: returns(OfFossilSqlite3)
		return made({ "--readonly" }, {})
	end
	function command.R(value)
		--: is(value, String)
		--: returns(OfFossilSqlite3)
		return made({ "-R", words.checked_text(value) }, {  })
	end
	function command.test()
		--: returns(OfFossilSqlite3)
		return made({ "--test" }, {})
	end
	M.sqlite3 = command
end

--: OfFossilSslConfig = { is = "fossil ssl-config", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilSslConfig, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilSslConfig)
		return { is = "fossil ssl-config", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilSslConfig))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "ssl-config" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilSslConfig)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilSslConfig)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilSslConfig)
		return made({ words.checked_text(value) }, {})
	end
	M.ssl_config = command
end

--: OfFossilSslConfigRemoveException = { is = "fossil ssl-config remove-exception", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilSslConfigRemoveException, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilSslConfigRemoveException)
		return { is = "fossil ssl-config remove-exception", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilSslConfigRemoveException))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "ssl-config", "remove-exception" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilSslConfigRemoveException)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilSslConfigRemoveException)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilSslConfigRemoveException)
		return made({ words.checked_text(value) }, {})
	end
	M.ssl_config_remove_exception = command
end

--: OfFossilStash = { is = "fossil stash", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilStash, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilStash)
		return { is = "fossil stash", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilStash))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "stash" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilStash)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilStash)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilStash)
		return made({ words.checked_text(value) }, {})
	end
	function command.editor(value)
		--: is(value, String)
		--: returns(OfFossilStash)
		return made({ "--editor", words.checked_text(value) }, {  })
	end
	function command.comment(value)
		--: is(value, String)
		--: returns(OfFossilStash)
		return made({ "--comment", words.checked_text(value) }, {  })
	end
	M.stash = command
end

--: OfFossilStatus = { is = "fossil status", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilStatus, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilStatus)
		return { is = "fossil status", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilStatus))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "status" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilStatus)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilStatus)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilStatus)
		return made({ words.checked_text(value) }, {})
	end
	function command.no_classify(value)
		--: is(value, String)
		--: returns(OfFossilStatus)
		return made({ "--no-classify", words.checked_text(value) }, {  })
	end
	function command.updated()
		--: returns(OfFossilStatus)
		return made({ "--updated" }, {})
	end
	function command.abs_paths()
		--: returns(OfFossilStatus)
		return made({ "--abs-paths" }, {})
	end
	function command.brief()
		--: returns(OfFossilStatus)
		return made({ "--brief" }, {})
	end
	function command.rel_paths()
		--: returns(OfFossilStatus)
		return made({ "--rel-paths" }, {})
	end
	function command.hash()
		--: returns(OfFossilStatus)
		return made({ "--hash" }, {})
	end
	function command.case_sensitive(value)
		--: is(value, String)
		--: returns(OfFossilStatus)
		return made({ "--case-sensitive", words.checked_text(value) }, {  })
	end
	function command.dotfiles()
		--: returns(OfFossilStatus)
		return made({ "--dotfiles" }, {})
	end
	function command.ignore(value)
		--: is(value, String)
		--: returns(OfFossilStatus)
		return made({ "--ignore", words.checked_text(value) }, {  })
	end
	function command.header()
		--: returns(OfFossilStatus)
		return made({ "--header" }, {})
	end
	function command.verbose()
		--: returns(OfFossilStatus)
		return made({ "--verbose" }, {})
	end
	function command.classify()
		--: returns(OfFossilStatus)
		return made({ "--classify" }, {})
	end
	function command.no_classify_()
		--: returns(OfFossilStatus)
		return made({ "--no-classify" }, {})
	end
	function command.edited()
		--: returns(OfFossilStatus)
		return made({ "--edited" }, {})
	end
	function command.changed()
		--: returns(OfFossilStatus)
		return made({ "--changed" }, {})
	end
	function command.missing()
		--: returns(OfFossilStatus)
		return made({ "--missing" }, {})
	end
	function command.added()
		--: returns(OfFossilStatus)
		return made({ "--added" }, {})
	end
	function command.deleted()
		--: returns(OfFossilStatus)
		return made({ "--deleted" }, {})
	end
	function command.renamed()
		--: returns(OfFossilStatus)
		return made({ "--renamed" }, {})
	end
	function command.conflict()
		--: returns(OfFossilStatus)
		return made({ "--conflict" }, {})
	end
	function command.meta()
		--: returns(OfFossilStatus)
		return made({ "--meta" }, {})
	end
	function command.unchanged()
		--: returns(OfFossilStatus)
		return made({ "--unchanged" }, {})
	end
	function command.all()
		--: returns(OfFossilStatus)
		return made({ "--all" }, {})
	end
	function command.extra()
		--: returns(OfFossilStatus)
		return made({ "--extra" }, {})
	end
	function command.differ()
		--: returns(OfFossilStatus)
		return made({ "--differ" }, {})
	end
	function command.merge()
		--: returns(OfFossilStatus)
		return made({ "--merge" }, {})
	end
	function command.no_merge()
		--: returns(OfFossilStatus)
		return made({ "--no-merge" }, {})
	end
	M.status = command
end

--: OfFossilSync = { is = "fossil sync", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilSync, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilSync)
		return { is = "fossil sync", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilSync))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "sync" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilSync)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilSync)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilSync)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfFossilSync)
		return made({ "--all" }, {})
	end
	function command.httpauth(value)
		--: is(value, String)
		--: returns(OfFossilSync)
		return made({ "--httpauth", words.checked_text(value) }, {  })
	end
	function command.ipv4()
		--: returns(OfFossilSync)
		return made({ "--ipv4" }, {})
	end
	function command.no_http_compression()
		--: returns(OfFossilSync)
		return made({ "--no-http-compression" }, {})
	end
	function command.once()
		--: returns(OfFossilSync)
		return made({ "--once" }, {})
	end
	function command.ping()
		--: returns(OfFossilSync)
		return made({ "--ping" }, {})
	end
	function command.proxy(value)
		--: is(value, String)
		--: returns(OfFossilSync)
		return made({ "--proxy", words.checked_text(value) }, {  })
	end
	function command.private()
		--: returns(OfFossilSync)
		return made({ "--private" }, {})
	end
	function command.quiet()
		--: returns(OfFossilSync)
		return made({ "--quiet" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfFossilSync)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.ssl_identity(value)
		--: is(value, Place)
		--: returns(OfFossilSync)
		return made({ "--ssl-identity", value.path }, { value })
	end
	function command.ssh_command(value)
		--: is(value, String)
		--: returns(OfFossilSync)
		return made({ "--ssh-command", words.checked_text(value) }, {  })
	end
	function command.transport_command(value)
		--: is(value, String)
		--: returns(OfFossilSync)
		return made({ "--transport-command", words.checked_text(value) }, {  })
	end
	function command.unversioned()
		--: returns(OfFossilSync)
		return made({ "--unversioned" }, {})
	end
	function command.verbose()
		--: returns(OfFossilSync)
		return made({ "--verbose" }, {})
	end
	function command.verily()
		--: returns(OfFossilSync)
		return made({ "--verily" }, {})
	end
	M.sync = command
end

--: OfFossilSystem = { is = "fossil system", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilSystem, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilSystem)
		return { is = "fossil system", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilSystem))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "system" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilSystem)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilSystem)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilSystem)
		return made({ words.checked_text(value) }, {})
	end
	M.system = command
end

--: OfFossilTag = { is = "fossil tag", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilTag, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilTag)
		return { is = "fossil tag", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilTag))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "tag" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilTag)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilTag)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilTag)
		return made({ words.checked_text(value) }, {})
	end
	function command.date_override(value)
		--: is(value, String)
		--: returns(OfFossilTag)
		return made({ "--date-override", words.checked_text(value) }, {  })
	end
	function command.dry_run()
		--: returns(OfFossilTag)
		return made({ "--dry-run" }, {})
	end
	function command.propagate()
		--: returns(OfFossilTag)
		return made({ "--propagate" }, {})
	end
	function command.raw_()
		--: returns(OfFossilTag)
		return made({ "--raw" }, {})
	end
	function command.user_override(value)
		--: is(value, String)
		--: returns(OfFossilTag)
		return made({ "--user-override", words.checked_text(value) }, {  })
	end
	function command.limit(value)
		--: is(value, Number)
		--: returns(OfFossilTag)
		return made({ "--limit", words.text_from_number(value) }, {  })
	end
	function command.type(value)
		--: is(value, String)
		--: returns(OfFossilTag)
		return made({ "--type", words.checked_text(value) }, {  })
	end
	function command.inverse()
		--: returns(OfFossilTag)
		return made({ "--inverse" }, {})
	end
	function command.prefix()
		--: returns(OfFossilTag)
		return made({ "--prefix" }, {})
	end
	function command.sep(value)
		--: is(value, String)
		--: returns(OfFossilTag)
		return made({ "--sep", words.checked_text(value) }, {  })
	end
	function command.tagtype(value)
		--: is(value, String)
		--: returns(OfFossilTag)
		return made({ "--tagtype", words.checked_text(value) }, {  })
	end
	function command.values()
		--: returns(OfFossilTag)
		return made({ "--values" }, {})
	end
	M.tag = command
end

--: OfFossilTarball = { is = "fossil tarball", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilTarball, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilTarball)
		return { is = "fossil tarball", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilTarball))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "tarball" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilTarball)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilTarball)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilTarball)
		return made({ words.checked_text(value) }, {})
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfFossilTarball)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfFossilTarball)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.list()
		--: returns(OfFossilTarball)
		return made({ "--list" }, {})
	end
	function command.name(value)
		--: is(value, String)
		--: returns(OfFossilTarball)
		return made({ "--name", words.checked_text(value) }, {  })
	end
	function command.R(value)
		--: is(value, String)
		--: returns(OfFossilTarball)
		return made({ "-R", words.checked_text(value) }, {  })
	end
	M.tarball = command
end

--: OfFossilTicket = { is = "fossil ticket", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilTicket, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilTicket)
		return { is = "fossil ticket", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilTicket))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "ticket" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilTicket)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilTicket)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilTicket)
		return made({ words.checked_text(value) }, {})
	end
	function command.limit(value)
		--: is(value, String)
		--: returns(OfFossilTicket)
		return made({ "--limit", words.checked_text(value) }, {  })
	end
	function command.quote()
		--: returns(OfFossilTicket)
		return made({ "--quote" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfFossilTicket)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	M.ticket = command
end

--: OfFossilTimeline = { is = "fossil timeline", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilTimeline, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilTimeline)
		return { is = "fossil timeline", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilTimeline))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "timeline" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilTimeline)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilTimeline)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilTimeline)
		return made({ words.checked_text(value) }, {})
	end
	function command.format(value)
		--: is(value, String)
		--: returns(OfFossilTimeline)
		return made({ "--format", words.checked_text(value) }, {  })
	end
	function command.branch(value)
		--: is(value, String)
		--: returns(OfFossilTimeline)
		return made({ "--branch", words.checked_text(value) }, {  })
	end
	function command.current_branch()
		--: returns(OfFossilTimeline)
		return made({ "--current-branch" }, {})
	end
	function command.oneline()
		--: returns(OfFossilTimeline)
		return made({ "--oneline" }, {})
	end
	function command.medium()
		--: returns(OfFossilTimeline)
		return made({ "--medium" }, {})
	end
	function command.full()
		--: returns(OfFossilTimeline)
		return made({ "--full" }, {})
	end
	function command.limit(value)
		--: is(value, Number)
		--: returns(OfFossilTimeline)
		return made({ "--limit", words.text_from_number(value) }, {  })
	end
	function command.offset(value)
		--: is(value, String)
		--: returns(OfFossilTimeline)
		return made({ "--offset", words.checked_text(value) }, {  })
	end
	function command.path_(value)
		--: is(value, Place)
		--: returns(OfFossilTimeline)
		return made({ "--path", value.path }, { value })
	end
	function command.quiet()
		--: returns(OfFossilTimeline)
		return made({ "--quiet" }, {})
	end
	function command.reverse()
		--: returns(OfFossilTimeline)
		return made({ "--reverse" }, {})
	end
	function command.R(value)
		--: is(value, Place)
		--: returns(OfFossilTimeline)
		return made({ "-R", value.path }, { value })
	end
	function command.sql()
		--: returns(OfFossilTimeline)
		return made({ "--sql" }, {})
	end
	function command.type(value)
		--: is(value, String)
		--: returns(OfFossilTimeline)
		return made({ "--type", words.checked_text(value) }, {  })
	end
	function command.for_user(value)
		--: is(value, String)
		--: returns(OfFossilTimeline)
		return made({ "--for-user", words.checked_text(value) }, {  })
	end
	function command.verbose()
		--: returns(OfFossilTimeline)
		return made({ "--verbose" }, {})
	end
	function command.width(value)
		--: is(value, Number)
		--: returns(OfFossilTimeline)
		return made({ "--width", words.text_from_number(value) }, {  })
	end
	M.timeline = command
end

--: OfFossilTlsConfig = { is = "fossil tls-config", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilTlsConfig, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilTlsConfig)
		return { is = "fossil tls-config", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilTlsConfig))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "tls-config" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilTlsConfig)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilTlsConfig)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilTlsConfig)
		return made({ words.checked_text(value) }, {})
	end
	M.tls_config = command
end

--: OfFossilTlsConfigRemoveException = { is = "fossil tls-config remove-exception", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilTlsConfigRemoveException, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilTlsConfigRemoveException)
		return { is = "fossil tls-config remove-exception", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilTlsConfigRemoveException))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "tls-config", "remove-exception" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilTlsConfigRemoveException)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilTlsConfigRemoveException)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilTlsConfigRemoveException)
		return made({ words.checked_text(value) }, {})
	end
	M.tls_config_remove_exception = command
end

--: OfFossilTouch = { is = "fossil touch", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilTouch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilTouch)
		return { is = "fossil touch", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilTouch))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "touch" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilTouch)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilTouch)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilTouch)
		return made({ words.checked_text(value) }, {})
	end
	function command.now()
		--: returns(OfFossilTouch)
		return made({ "--now" }, {})
	end
	function command.checkin()
		--: returns(OfFossilTouch)
		return made({ "--checkin" }, {})
	end
	function command.checkout()
		--: returns(OfFossilTouch)
		return made({ "--checkout" }, {})
	end
	function command.g(value)
		--: is(value, String)
		--: returns(OfFossilTouch)
		return made({ "-g", words.checked_text(value) }, {  })
	end
	function command.G(value)
		--: is(value, String)
		--: returns(OfFossilTouch)
		return made({ "-G", words.checked_text(value) }, {  })
	end
	function command.verbose()
		--: returns(OfFossilTouch)
		return made({ "--verbose" }, {})
	end
	function command.dry_run()
		--: returns(OfFossilTouch)
		return made({ "--dry-run" }, {})
	end
	function command.quiet()
		--: returns(OfFossilTouch)
		return made({ "--quiet" }, {})
	end
	M.touch = command
end

--: OfFossilTree = { is = "fossil tree", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilTree, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilTree)
		return { is = "fossil tree", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilTree))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "tree" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilTree)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilTree)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilTree)
		return made({ words.checked_text(value) }, {})
	end
	function command.r(value)
		--: is(value, String)
		--: returns(OfFossilTree)
		return made({ "-r", words.checked_text(value) }, {  })
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfFossilTree)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	M.tree = command
end

--: OfFossilUi = { is = "fossil ui", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilUi, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilUi)
		return { is = "fossil ui", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilUi))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "ui" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilUi)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilUi)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilUi)
		return made({ words.checked_text(value) }, {})
	end
	function command.port(value)
		--: is(value, String)
		--: returns(OfFossilUi)
		return made({ "--port", words.checked_text(value) }, {  })
	end
	function command.acme()
		--: returns(OfFossilUi)
		return made({ "--acme" }, {})
	end
	function command.baseurl(value)
		--: is(value, String)
		--: returns(OfFossilUi)
		return made({ "--baseurl", words.checked_text(value) }, {  })
	end
	function command.cert(value)
		--: is(value, Place)
		--: returns(OfFossilUi)
		return made({ "--cert", value.path }, { value })
	end
	function command.chroot(value)
		--: is(value, Place)
		--: returns(OfFossilUi)
		return made({ "--chroot", value.path }, { value })
	end
	function command.ckout_alias(value)
		--: is(value, String)
		--: returns(OfFossilUi)
		return made({ "--ckout-alias", words.checked_text(value) }, {  })
	end
	function command.create()
		--: returns(OfFossilUi)
		return made({ "--create" }, {})
	end
	function command.errorlog(value)
		--: is(value, Place)
		--: returns(OfFossilUi)
		return made({ "--errorlog", value.path }, { value })
	end
	function command.extpage(value)
		--: is(value, Place)
		--: returns(OfFossilUi)
		return made({ "--extpage", value.path }, { value })
	end
	function command.extroot(value)
		--: is(value, Place)
		--: returns(OfFossilUi)
		return made({ "--extroot", value.path }, { value })
	end
	function command.files(value)
		--: is(value, String)
		--: returns(OfFossilUi)
		return made({ "--files", words.checked_text(value) }, {  })
	end
	function command.fossilcmd(value)
		--: is(value, Place)
		--: returns(OfFossilUi)
		return made({ "--fossilcmd", value.path }, { value })
	end
	function command.from(value)
		--: is(value, Place)
		--: returns(OfFossilUi)
		return made({ "--from", value.path }, { value })
	end
	function command.localauth()
		--: returns(OfFossilUi)
		return made({ "--localauth" }, {})
	end
	function command.localhost()
		--: returns(OfFossilUi)
		return made({ "--localhost" }, {})
	end
	function command.https()
		--: returns(OfFossilUi)
		return made({ "--https" }, {})
	end
	function command.jsmode(value)
		--: is(value, String)
		--: returns(OfFossilUi)
		return made({ "--jsmode", words.checked_text(value) }, {  })
	end
	function command.mainmenu(value)
		--: is(value, Place)
		--: returns(OfFossilUi)
		return made({ "--mainmenu", value.path }, { value })
	end
	function command.max_latency(value)
		--: is(value, Number)
		--: returns(OfFossilUi)
		return made({ "--max-latency", words.text_from_number(value) }, {  })
	end
	function command.nobrowser()
		--: returns(OfFossilUi)
		return made({ "--nobrowser" }, {})
	end
	function command.nocompress()
		--: returns(OfFossilUi)
		return made({ "--nocompress" }, {})
	end
	function command.nojail()
		--: returns(OfFossilUi)
		return made({ "--nojail" }, {})
	end
	function command.nossl()
		--: returns(OfFossilUi)
		return made({ "--nossl" }, {})
	end
	function command.notfound(value)
		--: is(value, String)
		--: returns(OfFossilUi)
		return made({ "--notfound", words.checked_text(value) }, {  })
	end
	function command.page(value)
		--: is(value, String)
		--: returns(OfFossilUi)
		return made({ "--page", words.checked_text(value) }, {  })
	end
	function command.pkey(value)
		--: is(value, Place)
		--: returns(OfFossilUi)
		return made({ "--pkey", value.path }, { value })
	end
	function command.port_(value)
		--: is(value, String)
		--: returns(OfFossilUi)
		return made({ "--port", words.checked_text(value) }, {  })
	end
	function command.repolist()
		--: returns(OfFossilUi)
		return made({ "--repolist" }, {})
	end
	function command.scgi()
		--: returns(OfFossilUi)
		return made({ "--scgi" }, {})
	end
	function command.skin(value)
		--: is(value, String)
		--: returns(OfFossilUi)
		return made({ "--skin", words.checked_text(value) }, {  })
	end
	function command.socket_mode(value)
		--: is(value, String)
		--: returns(OfFossilUi)
		return made({ "--socket-mode", words.checked_text(value) }, {  })
	end
	function command.socket_name(value)
		--: is(value, String)
		--: returns(OfFossilUi)
		return made({ "--socket-name", words.checked_text(value) }, {  })
	end
	function command.socket_owner(value)
		--: is(value, String)
		--: returns(OfFossilUi)
		return made({ "--socket-owner", words.checked_text(value) }, {  })
	end
	function command.th_trace()
		--: returns(OfFossilUi)
		return made({ "--th-trace" }, {})
	end
	function command.usepidkey()
		--: returns(OfFossilUi)
		return made({ "--usepidkey" }, {})
	end
	M.ui = command
end

--: OfFossilUndo = { is = "fossil undo", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilUndo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilUndo)
		return { is = "fossil undo", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilUndo))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "undo" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilUndo)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilUndo)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilUndo)
		return made({ words.checked_text(value) }, {})
	end
	function command.dry_run()
		--: returns(OfFossilUndo)
		return made({ "--dry-run" }, {})
	end
	M.undo = command
end

--: OfFossilUnpublished = { is = "fossil unpublished", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilUnpublished, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilUnpublished)
		return { is = "fossil unpublished", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilUnpublished))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "unpublished" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilUnpublished)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilUnpublished)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilUnpublished)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfFossilUnpublished)
		return made({ "--all" }, {})
	end
	M.unpublished = command
end

--: OfFossilUnset = { is = "fossil unset", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilUnset, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilUnset)
		return { is = "fossil unset", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilUnset))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "unset" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilUnset)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilUnset)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilUnset)
		return made({ words.checked_text(value) }, {})
	end
	function command.changed()
		--: returns(OfFossilUnset)
		return made({ "--changed" }, {})
	end
	function command.exact()
		--: returns(OfFossilUnset)
		return made({ "--exact" }, {})
	end
	function command.global()
		--: returns(OfFossilUnset)
		return made({ "--global" }, {})
	end
	function command.value()
		--: returns(OfFossilUnset)
		return made({ "--value" }, {})
	end
	M.unset = command
end

--: OfFossilUnversioned = { is = "fossil unversioned", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilUnversioned, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilUnversioned)
		return { is = "fossil unversioned", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilUnversioned))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "unversioned" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilUnversioned)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilUnversioned)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilUnversioned)
		return made({ words.checked_text(value) }, {})
	end
	function command.glob(value)
		--: is(value, String)
		--: returns(OfFossilUnversioned)
		return made({ "--glob", words.checked_text(value) }, {  })
	end
	function command.like(value)
		--: is(value, String)
		--: returns(OfFossilUnversioned)
		return made({ "--like", words.checked_text(value) }, {  })
	end
	function command.l()
		--: returns(OfFossilUnversioned)
		return made({ "-l" }, {})
	end
	function command.verbose()
		--: returns(OfFossilUnversioned)
		return made({ "--verbose" }, {})
	end
	function command.dry_run()
		--: returns(OfFossilUnversioned)
		return made({ "--dry-run" }, {})
	end
	function command.proxy(value)
		--: is(value, String)
		--: returns(OfFossilUnversioned)
		return made({ "--proxy", words.checked_text(value) }, {  })
	end
	function command.mtime(value)
		--: is(value, String)
		--: returns(OfFossilUnversioned)
		return made({ "--mtime", words.checked_text(value) }, {  })
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfFossilUnversioned)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	M.unversioned = command
end

--: OfFossilUnversionedAdd = { is = "fossil unversioned add", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilUnversionedAdd, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilUnversionedAdd)
		return { is = "fossil unversioned add", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilUnversionedAdd))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "unversioned", "add" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilUnversionedAdd)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilUnversionedAdd)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilUnversionedAdd)
		return made({ words.checked_text(value) }, {})
	end
	function command.as()
		--: returns(OfFossilUnversionedAdd)
		return made({ "--as" }, {})
	end
	M.unversioned_add = command
end

--: OfFossilUnversionedCat = { is = "fossil unversioned cat", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilUnversionedCat, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilUnversionedCat)
		return { is = "fossil unversioned cat", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilUnversionedCat))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "unversioned", "cat" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilUnversionedCat)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilUnversionedCat)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilUnversionedCat)
		return made({ words.checked_text(value) }, {})
	end
	M.unversioned_cat = command
end

--: OfFossilUnversionedEdit = { is = "fossil unversioned edit", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilUnversionedEdit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilUnversionedEdit)
		return { is = "fossil unversioned edit", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilUnversionedEdit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "unversioned", "edit" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilUnversionedEdit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilUnversionedEdit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilUnversionedEdit)
		return made({ words.checked_text(value) }, {})
	end
	function command.editor(value)
		--: is(value, String)
		--: returns(OfFossilUnversionedEdit)
		return made({ "--editor", words.checked_text(value) }, {  })
	end
	M.unversioned_edit = command
end

--: OfFossilUnversionedExport = { is = "fossil unversioned export", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilUnversionedExport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilUnversionedExport)
		return { is = "fossil unversioned export", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilUnversionedExport))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "unversioned", "export" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilUnversionedExport)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilUnversionedExport)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilUnversionedExport)
		return made({ words.checked_text(value) }, {})
	end
	M.unversioned_export = command
end

--: OfFossilUnversionedList = { is = "fossil unversioned list", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilUnversionedList, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilUnversionedList)
		return { is = "fossil unversioned list", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilUnversionedList))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "unversioned", "list" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilUnversionedList)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilUnversionedList)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilUnversionedList)
		return made({ words.checked_text(value) }, {})
	end
	function command.glob(value)
		--: is(value, String)
		--: returns(OfFossilUnversionedList)
		return made({ "--glob", words.checked_text(value) }, {  })
	end
	function command.like(value)
		--: is(value, String)
		--: returns(OfFossilUnversionedList)
		return made({ "--like", words.checked_text(value) }, {  })
	end
	function command.l()
		--: returns(OfFossilUnversionedList)
		return made({ "-l" }, {})
	end
	M.unversioned_list = command
end

--: OfFossilUnversionedOf = { is = "fossil unversioned of", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilUnversionedOf, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilUnversionedOf)
		return { is = "fossil unversioned of", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilUnversionedOf))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "unversioned", "of" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilUnversionedOf)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilUnversionedOf)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilUnversionedOf)
		return made({ words.checked_text(value) }, {})
	end
	function command.verbose()
		--: returns(OfFossilUnversionedOf)
		return made({ "--verbose" }, {})
	end
	function command.dry_run()
		--: returns(OfFossilUnversionedOf)
		return made({ "--dry-run" }, {})
	end
	function command.proxy(value)
		--: is(value, String)
		--: returns(OfFossilUnversionedOf)
		return made({ "--proxy", words.checked_text(value) }, {  })
	end
	M.unversioned_of = command
end

--: OfFossilUnversionedRevert = { is = "fossil unversioned revert", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilUnversionedRevert, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilUnversionedRevert)
		return { is = "fossil unversioned revert", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilUnversionedRevert))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "unversioned", "revert" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilUnversionedRevert)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilUnversionedRevert)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilUnversionedRevert)
		return made({ words.checked_text(value) }, {})
	end
	function command.verbose()
		--: returns(OfFossilUnversionedRevert)
		return made({ "--verbose" }, {})
	end
	function command.dry_run()
		--: returns(OfFossilUnversionedRevert)
		return made({ "--dry-run" }, {})
	end
	function command.proxy(value)
		--: is(value, String)
		--: returns(OfFossilUnversionedRevert)
		return made({ "--proxy", words.checked_text(value) }, {  })
	end
	M.unversioned_revert = command
end

--: OfFossilUnversionedSync = { is = "fossil unversioned sync", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilUnversionedSync, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilUnversionedSync)
		return { is = "fossil unversioned sync", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilUnversionedSync))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "unversioned", "sync" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilUnversionedSync)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilUnversionedSync)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilUnversionedSync)
		return made({ words.checked_text(value) }, {})
	end
	function command.verbose()
		--: returns(OfFossilUnversionedSync)
		return made({ "--verbose" }, {})
	end
	function command.dry_run()
		--: returns(OfFossilUnversionedSync)
		return made({ "--dry-run" }, {})
	end
	function command.proxy(value)
		--: is(value, String)
		--: returns(OfFossilUnversionedSync)
		return made({ "--proxy", words.checked_text(value) }, {  })
	end
	M.unversioned_sync = command
end

--: OfFossilUnversionedTouch = { is = "fossil unversioned touch", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilUnversionedTouch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilUnversionedTouch)
		return { is = "fossil unversioned touch", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilUnversionedTouch))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "unversioned", "touch" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilUnversionedTouch)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilUnversionedTouch)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilUnversionedTouch)
		return made({ words.checked_text(value) }, {})
	end
	M.unversioned_touch = command
end

--: OfFossilUpdate = { is = "fossil update", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilUpdate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilUpdate)
		return { is = "fossil update", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilUpdate))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "update" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilUpdate)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilUpdate)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilUpdate)
		return made({ words.checked_text(value) }, {})
	end
	function command.case_sensitive(value)
		--: is(value, String)
		--: returns(OfFossilUpdate)
		return made({ "--case-sensitive", words.checked_text(value) }, {  })
	end
	function command.debug()
		--: returns(OfFossilUpdate)
		return made({ "--debug" }, {})
	end
	function command.dry_run()
		--: returns(OfFossilUpdate)
		return made({ "--dry-run" }, {})
	end
	function command.force_missing()
		--: returns(OfFossilUpdate)
		return made({ "--force-missing" }, {})
	end
	function command.keep_merge_files()
		--: returns(OfFossilUpdate)
		return made({ "--keep-merge-files" }, {})
	end
	function command.latest()
		--: returns(OfFossilUpdate)
		return made({ "--latest" }, {})
	end
	function command.nosync()
		--: returns(OfFossilUpdate)
		return made({ "--nosync" }, {})
	end
	function command.proxy(value)
		--: is(value, String)
		--: returns(OfFossilUpdate)
		return made({ "--proxy", words.checked_text(value) }, {  })
	end
	function command.setmtime()
		--: returns(OfFossilUpdate)
		return made({ "--setmtime" }, {})
	end
	function command.verbose()
		--: returns(OfFossilUpdate)
		return made({ "--verbose" }, {})
	end
	function command.width(value)
		--: is(value, String)
		--: returns(OfFossilUpdate)
		return made({ "--width", words.checked_text(value) }, {  })
	end
	M.update = command
end

--: OfFossilUser = { is = "fossil user", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilUser, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilUser)
		return { is = "fossil user", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilUser))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "user" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilUser)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilUser)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilUser)
		return made({ words.checked_text(value) }, {})
	end
	function command.R()
		--: returns(OfFossilUser)
		return made({ "-R" }, {})
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfFossilUser)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.verbose()
		--: returns(OfFossilUser)
		return made({ "--verbose" }, {})
	end
	M.user = command
end

--: OfFossilVersion = { is = "fossil version", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilVersion, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilVersion)
		return { is = "fossil version", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilVersion))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "version" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilVersion)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilVersion)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilVersion)
		return made({ words.checked_text(value) }, {})
	end
	function command.v()
		--: returns(OfFossilVersion)
		return made({ "-v" }, {})
	end
	function command.verbose()
		--: returns(OfFossilVersion)
		return made({ "--verbose" }, {})
	end
	M.version = command
end

--: OfFossilWhatis = { is = "fossil whatis", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilWhatis, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilWhatis)
		return { is = "fossil whatis", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilWhatis))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "whatis" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilWhatis)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilWhatis)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilWhatis)
		return made({ words.checked_text(value) }, {})
	end
	function command.file()
		--: returns(OfFossilWhatis)
		return made({ "--file" }, {})
	end
	function command.hash()
		--: returns(OfFossilWhatis)
		return made({ "--hash" }, {})
	end
	function command.quiet()
		--: returns(OfFossilWhatis)
		return made({ "--quiet" }, {})
	end
	function command.R(value)
		--: is(value, Place)
		--: returns(OfFossilWhatis)
		return made({ "-R", value.path }, { value })
	end
	function command.type(value)
		--: is(value, String)
		--: returns(OfFossilWhatis)
		return made({ "--type", words.checked_text(value) }, {  })
	end
	function command.verbose()
		--: returns(OfFossilWhatis)
		return made({ "--verbose" }, {})
	end
	M.whatis = command
end

--: OfFossilWiki = { is = "fossil wiki", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilWiki, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilWiki)
		return { is = "fossil wiki", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilWiki))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "wiki" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilWiki)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilWiki)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilWiki)
		return made({ words.checked_text(value) }, {})
	end
	function command.technote(value)
		--: is(value, String)
		--: returns(OfFossilWiki)
		return made({ "--technote", words.checked_text(value) }, {  })
	end
	function command.html()
		--: returns(OfFossilWiki)
		return made({ "--html" }, {})
	end
	function command.HTML()
		--: returns(OfFossilWiki)
		return made({ "--HTML" }, {})
	end
	function command.pre()
		--: returns(OfFossilWiki)
		return made({ "--pre" }, {})
	end
	function command.mimetype(value)
		--: is(value, String)
		--: returns(OfFossilWiki)
		return made({ "--mimetype", words.checked_text(value) }, {  })
	end
	function command.technote_tags(value)
		--: is(value, String)
		--: returns(OfFossilWiki)
		return made({ "--technote-tags", words.checked_text(value) }, {  })
	end
	function command.technote_bgcolor(value)
		--: is(value, String)
		--: returns(OfFossilWiki)
		return made({ "--technote-bgcolor", words.checked_text(value) }, {  })
	end
	function command.all()
		--: returns(OfFossilWiki)
		return made({ "--all" }, {})
	end
	function command.show_associated()
		--: returns(OfFossilWiki)
		return made({ "--show-associated" }, {})
	end
	function command.show_technote_ids()
		--: returns(OfFossilWiki)
		return made({ "--show-technote-ids" }, {})
	end
	M.wiki = command
end

--: OfFossilXdiff = { is = "fossil xdiff", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilXdiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilXdiff)
		return { is = "fossil xdiff", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilXdiff))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "xdiff" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilXdiff)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilXdiff)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilXdiff)
		return made({ words.checked_text(value) }, {})
	end
	M.xdiff = command
end

--: OfFossilZip = { is = "fossil zip", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFossilZip, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFossilZip)
		return { is = "fossil zip", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFossilZip))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("fossil", { "zip" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFossilZip)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFossilZip)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFossilZip)
		return made({ words.checked_text(value) }, {})
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfFossilZip)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	function command.include(value)
		--: is(value, String)
		--: returns(OfFossilZip)
		return made({ "--include", words.checked_text(value) }, {  })
	end
	function command.list()
		--: returns(OfFossilZip)
		return made({ "--list" }, {})
	end
	function command.name(value)
		--: is(value, String)
		--: returns(OfFossilZip)
		return made({ "--name", words.checked_text(value) }, {  })
	end
	function command.R(value)
		--: is(value, String)
		--: returns(OfFossilZip)
		return made({ "-R", words.checked_text(value) }, {  })
	end
	M.zip = command
end

return M
