-- Made by lua/commands/from_manuals/write_lua.lua from nix3-build.1, nix3-path-info.1, nix3-search.1. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfNixBuild = { is = "nix build", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfNixBuild, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfNixBuild)
		return { is = "nix build", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfNixBuild))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("nix", { "build" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfNixBuild)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfNixBuild)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfNixBuild)
		return made({ words.checked_text(value) }, {})
	end
	function command.dry_run()
		--: returns(OfNixBuild)
		return made({ "--dry-run" }, {})
	end
	function command.json()
		--: returns(OfNixBuild)
		return made({ "--json" }, {})
	end
	function command.no_link()
		--: returns(OfNixBuild)
		return made({ "--no-link" }, {})
	end
	function command.no_pretty()
		--: returns(OfNixBuild)
		return made({ "--no-pretty" }, {})
	end
	function command.out_link(value)
		--: is(value, Place)
		--: returns(OfNixBuild)
		return made({ "--out-link", value.path }, { value })
	end
	function command.pretty()
		--: returns(OfNixBuild)
		return made({ "--pretty" }, {})
	end
	function command.print_out_paths()
		--: returns(OfNixBuild)
		return made({ "--print-out-paths" }, {})
	end
	function command.profile(value)
		--: is(value, Place)
		--: returns(OfNixBuild)
		return made({ "--profile", value.path }, { value })
	end
	function command.rebuild()
		--: returns(OfNixBuild)
		return made({ "--rebuild" }, {})
	end
	function command.stdin()
		--: returns(OfNixBuild)
		return made({ "--stdin" }, {})
	end
	function command.arg(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfNixBuild)
		return made({ "--arg", words.checked_text(value), words.checked_text(value_2) }, {  })
	end
	function command.arg_from_file(value, value_2)
		--: is(value, String); is(value_2, Place)
		--: returns(OfNixBuild)
		return made({ "--arg-from-file", words.checked_text(value), value_2.path }, { value_2 })
	end
	function command.arg_from_stdin(value)
		--: is(value, String)
		--: returns(OfNixBuild)
		return made({ "--arg-from-stdin", words.checked_text(value) }, {  })
	end
	function command.argstr(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfNixBuild)
		return made({ "--argstr", words.checked_text(value), words.checked_text(value_2) }, {  })
	end
	function command.debugger()
		--: returns(OfNixBuild)
		return made({ "--debugger" }, {})
	end
	function command.eval_store(value)
		--: is(value, String)
		--: returns(OfNixBuild)
		return made({ "--eval-store", words.checked_text(value) }, {  })
	end
	function command.impure()
		--: returns(OfNixBuild)
		return made({ "--impure" }, {})
	end
	function command.include(value)
		--: is(value, Place)
		--: returns(OfNixBuild)
		return made({ "--include", value.path }, { value })
	end
	function command.override_flake(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfNixBuild)
		return made({ "--override-flake", words.checked_text(value), words.checked_text(value_2) }, {  })
	end
	function command.commit_lock_file()
		--: returns(OfNixBuild)
		return made({ "--commit-lock-file" }, {})
	end
	function command.inputs_from(value)
		--: is(value, String)
		--: returns(OfNixBuild)
		return made({ "--inputs-from", words.checked_text(value) }, {  })
	end
	function command.no_registries()
		--: returns(OfNixBuild)
		return made({ "--no-registries" }, {})
	end
	function command.no_update_lock_file()
		--: returns(OfNixBuild)
		return made({ "--no-update-lock-file" }, {})
	end
	function command.no_write_lock_file()
		--: returns(OfNixBuild)
		return made({ "--no-write-lock-file" }, {})
	end
	function command.output_lock_file(value)
		--: is(value, Place)
		--: returns(OfNixBuild)
		return made({ "--output-lock-file", value.path }, { value })
	end
	function command.override_input(value, value_2)
		--: is(value, Place); is(value_2, String)
		--: returns(OfNixBuild)
		return made({ "--override-input", value.path, words.checked_text(value_2) }, { value })
	end
	function command.recreate_lock_file()
		--: returns(OfNixBuild)
		return made({ "--recreate-lock-file" }, {})
	end
	function command.reference_lock_file(value)
		--: is(value, Place)
		--: returns(OfNixBuild)
		return made({ "--reference-lock-file", value.path }, { value })
	end
	function command.update_input(value)
		--: is(value, Place)
		--: returns(OfNixBuild)
		return made({ "--update-input", value.path }, { value })
	end
	function command.debug()
		--: returns(OfNixBuild)
		return made({ "--debug" }, {})
	end
	function command.log_format(value)
		--: is(value, String)
		--: returns(OfNixBuild)
		return made({ "--log-format", words.checked_text(value) }, {  })
	end
	function command.print_build_logs()
		--: returns(OfNixBuild)
		return made({ "--print-build-logs" }, {})
	end
	function command.quiet()
		--: returns(OfNixBuild)
		return made({ "--quiet" }, {})
	end
	function command.verbose()
		--: returns(OfNixBuild)
		return made({ "--verbose" }, {})
	end
	function command.help()
		--: returns(OfNixBuild)
		return made({ "--help" }, {})
	end
	function command.offline()
		--: returns(OfNixBuild)
		return made({ "--offline" }, {})
	end
	function command.option(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfNixBuild)
		return made({ "--option", words.checked_text(value), words.checked_text(value_2) }, {  })
	end
	function command.refresh()
		--: returns(OfNixBuild)
		return made({ "--refresh" }, {})
	end
	function command.repair()
		--: returns(OfNixBuild)
		return made({ "--repair" }, {})
	end
	function command.version()
		--: returns(OfNixBuild)
		return made({ "--version" }, {})
	end
	function command.expr(value)
		--: is(value, String)
		--: returns(OfNixBuild)
		return made({ "--expr", words.checked_text(value) }, {  })
	end
	function command.file(value)
		--: is(value, Place)
		--: returns(OfNixBuild)
		return made({ "--file", value.path }, { value })
	end
	M.build = command
end

--: OfNixPathInfo = { is = "nix path-info", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfNixPathInfo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfNixPathInfo)
		return { is = "nix path-info", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfNixPathInfo))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("nix", { "path-info" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfNixPathInfo)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfNixPathInfo)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfNixPathInfo)
		return made({ words.checked_text(value) }, {})
	end
	function command.closure_size()
		--: returns(OfNixPathInfo)
		return made({ "--closure-size" }, {})
	end
	function command.human_readable()
		--: returns(OfNixPathInfo)
		return made({ "--human-readable" }, {})
	end
	function command.json()
		--: returns(OfNixPathInfo)
		return made({ "--json" }, {})
	end
	function command.json_format(value)
		--: is(value, String)
		--: returns(OfNixPathInfo)
		return made({ "--json-format", words.checked_text(value) }, {  })
	end
	function command.no_pretty()
		--: returns(OfNixPathInfo)
		return made({ "--no-pretty" }, {})
	end
	function command.pretty()
		--: returns(OfNixPathInfo)
		return made({ "--pretty" }, {})
	end
	function command.sigs()
		--: returns(OfNixPathInfo)
		return made({ "--sigs" }, {})
	end
	function command.size()
		--: returns(OfNixPathInfo)
		return made({ "--size" }, {})
	end
	function command.stdin()
		--: returns(OfNixPathInfo)
		return made({ "--stdin" }, {})
	end
	function command.arg(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfNixPathInfo)
		return made({ "--arg", words.checked_text(value), words.checked_text(value_2) }, {  })
	end
	function command.arg_from_file(value, value_2)
		--: is(value, String); is(value_2, Place)
		--: returns(OfNixPathInfo)
		return made({ "--arg-from-file", words.checked_text(value), value_2.path }, { value_2 })
	end
	function command.arg_from_stdin(value)
		--: is(value, String)
		--: returns(OfNixPathInfo)
		return made({ "--arg-from-stdin", words.checked_text(value) }, {  })
	end
	function command.argstr(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfNixPathInfo)
		return made({ "--argstr", words.checked_text(value), words.checked_text(value_2) }, {  })
	end
	function command.debugger()
		--: returns(OfNixPathInfo)
		return made({ "--debugger" }, {})
	end
	function command.eval_store(value)
		--: is(value, String)
		--: returns(OfNixPathInfo)
		return made({ "--eval-store", words.checked_text(value) }, {  })
	end
	function command.impure()
		--: returns(OfNixPathInfo)
		return made({ "--impure" }, {})
	end
	function command.include(value)
		--: is(value, Place)
		--: returns(OfNixPathInfo)
		return made({ "--include", value.path }, { value })
	end
	function command.override_flake(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfNixPathInfo)
		return made({ "--override-flake", words.checked_text(value), words.checked_text(value_2) }, {  })
	end
	function command.commit_lock_file()
		--: returns(OfNixPathInfo)
		return made({ "--commit-lock-file" }, {})
	end
	function command.inputs_from(value)
		--: is(value, String)
		--: returns(OfNixPathInfo)
		return made({ "--inputs-from", words.checked_text(value) }, {  })
	end
	function command.no_registries()
		--: returns(OfNixPathInfo)
		return made({ "--no-registries" }, {})
	end
	function command.no_update_lock_file()
		--: returns(OfNixPathInfo)
		return made({ "--no-update-lock-file" }, {})
	end
	function command.no_write_lock_file()
		--: returns(OfNixPathInfo)
		return made({ "--no-write-lock-file" }, {})
	end
	function command.output_lock_file(value)
		--: is(value, Place)
		--: returns(OfNixPathInfo)
		return made({ "--output-lock-file", value.path }, { value })
	end
	function command.override_input(value, value_2)
		--: is(value, Place); is(value_2, String)
		--: returns(OfNixPathInfo)
		return made({ "--override-input", value.path, words.checked_text(value_2) }, { value })
	end
	function command.recreate_lock_file()
		--: returns(OfNixPathInfo)
		return made({ "--recreate-lock-file" }, {})
	end
	function command.reference_lock_file(value)
		--: is(value, Place)
		--: returns(OfNixPathInfo)
		return made({ "--reference-lock-file", value.path }, { value })
	end
	function command.update_input(value)
		--: is(value, Place)
		--: returns(OfNixPathInfo)
		return made({ "--update-input", value.path }, { value })
	end
	function command.debug()
		--: returns(OfNixPathInfo)
		return made({ "--debug" }, {})
	end
	function command.log_format(value)
		--: is(value, String)
		--: returns(OfNixPathInfo)
		return made({ "--log-format", words.checked_text(value) }, {  })
	end
	function command.print_build_logs()
		--: returns(OfNixPathInfo)
		return made({ "--print-build-logs" }, {})
	end
	function command.quiet()
		--: returns(OfNixPathInfo)
		return made({ "--quiet" }, {})
	end
	function command.verbose()
		--: returns(OfNixPathInfo)
		return made({ "--verbose" }, {})
	end
	function command.help()
		--: returns(OfNixPathInfo)
		return made({ "--help" }, {})
	end
	function command.offline()
		--: returns(OfNixPathInfo)
		return made({ "--offline" }, {})
	end
	function command.option(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfNixPathInfo)
		return made({ "--option", words.checked_text(value), words.checked_text(value_2) }, {  })
	end
	function command.refresh()
		--: returns(OfNixPathInfo)
		return made({ "--refresh" }, {})
	end
	function command.repair()
		--: returns(OfNixPathInfo)
		return made({ "--repair" }, {})
	end
	function command.version()
		--: returns(OfNixPathInfo)
		return made({ "--version" }, {})
	end
	function command.all()
		--: returns(OfNixPathInfo)
		return made({ "--all" }, {})
	end
	function command.derivation()
		--: returns(OfNixPathInfo)
		return made({ "--derivation" }, {})
	end
	function command.expr(value)
		--: is(value, String)
		--: returns(OfNixPathInfo)
		return made({ "--expr", words.checked_text(value) }, {  })
	end
	function command.file(value)
		--: is(value, Place)
		--: returns(OfNixPathInfo)
		return made({ "--file", value.path }, { value })
	end
	function command.recursive()
		--: returns(OfNixPathInfo)
		return made({ "--recursive" }, {})
	end
	M.path_info = command
end

--: OfNixProfileAdd = { is = "nix profile add", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfNixProfileAdd, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfNixProfileAdd)
		return { is = "nix profile add", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfNixProfileAdd))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("nix", { "profile", "add" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfNixProfileAdd)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfNixProfileAdd)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfNixProfileAdd)
		return made({ words.checked_text(value) }, {})
	end
	function command.profile(value)
		--: is(value, Place)
		--: returns(OfNixProfileAdd)
		return made({ "--profile", value.path }, { value })
	end
	M.profile_add = command
end

--: OfNixProfileHistory = { is = "nix profile history", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfNixProfileHistory, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfNixProfileHistory)
		return { is = "nix profile history", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfNixProfileHistory))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("nix", { "profile", "history" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfNixProfileHistory)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfNixProfileHistory)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfNixProfileHistory)
		return made({ words.checked_text(value) }, {})
	end
	function command.profile(value)
		--: is(value, Place)
		--: returns(OfNixProfileHistory)
		return made({ "--profile", value.path }, { value })
	end
	M.profile_history = command
end

--: OfNixProfileList = { is = "nix profile list", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfNixProfileList, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfNixProfileList)
		return { is = "nix profile list", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfNixProfileList))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("nix", { "profile", "list" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfNixProfileList)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfNixProfileList)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfNixProfileList)
		return made({ words.checked_text(value) }, {})
	end
	function command.profile(value)
		--: is(value, Place)
		--: returns(OfNixProfileList)
		return made({ "--profile", value.path }, { value })
	end
	function command.json()
		--: returns(OfNixProfileList)
		return made({ "--json" }, {})
	end
	M.profile_list = command
end

--: OfNixProfileRemove = { is = "nix profile remove", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfNixProfileRemove, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfNixProfileRemove)
		return { is = "nix profile remove", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfNixProfileRemove))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("nix", { "profile", "remove" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfNixProfileRemove)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfNixProfileRemove)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfNixProfileRemove)
		return made({ words.checked_text(value) }, {})
	end
	function command.profile(value)
		--: is(value, Place)
		--: returns(OfNixProfileRemove)
		return made({ "--profile", value.path }, { value })
	end
	M.profile_remove = command
end

--: OfNixProfileRollback = { is = "nix profile rollback", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfNixProfileRollback, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfNixProfileRollback)
		return { is = "nix profile rollback", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfNixProfileRollback))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("nix", { "profile", "rollback" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfNixProfileRollback)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfNixProfileRollback)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfNixProfileRollback)
		return made({ words.checked_text(value) }, {})
	end
	function command.profile(value)
		--: is(value, Place)
		--: returns(OfNixProfileRollback)
		return made({ "--profile", value.path }, { value })
	end
	function command.to(value)
		--: is(value, Number)
		--: returns(OfNixProfileRollback)
		return made({ "--to", words.text_from_number(value) }, {  })
	end
	M.profile_rollback = command
end

--: OfNixProfileUpgrade = { is = "nix profile upgrade", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfNixProfileUpgrade, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfNixProfileUpgrade)
		return { is = "nix profile upgrade", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfNixProfileUpgrade))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("nix", { "profile", "upgrade" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfNixProfileUpgrade)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfNixProfileUpgrade)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfNixProfileUpgrade)
		return made({ words.checked_text(value) }, {})
	end
	function command.profile(value)
		--: is(value, Place)
		--: returns(OfNixProfileUpgrade)
		return made({ "--profile", value.path }, { value })
	end
	function command.all()
		--: returns(OfNixProfileUpgrade)
		return made({ "--all" }, {})
	end
	M.profile_upgrade = command
end

--: OfNixSearch = { is = "nix search", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfNixSearch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfNixSearch)
		return { is = "nix search", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfNixSearch))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("nix", { "search" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfNixSearch)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfNixSearch)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfNixSearch)
		return made({ words.checked_text(value) }, {})
	end
	function command.exclude(value)
		--: is(value, String)
		--: returns(OfNixSearch)
		return made({ "--exclude", words.checked_text(value) }, {  })
	end
	function command.json()
		--: returns(OfNixSearch)
		return made({ "--json" }, {})
	end
	function command.no_pretty()
		--: returns(OfNixSearch)
		return made({ "--no-pretty" }, {})
	end
	function command.pretty()
		--: returns(OfNixSearch)
		return made({ "--pretty" }, {})
	end
	function command.arg(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfNixSearch)
		return made({ "--arg", words.checked_text(value), words.checked_text(value_2) }, {  })
	end
	function command.arg_from_file(value, value_2)
		--: is(value, String); is(value_2, Place)
		--: returns(OfNixSearch)
		return made({ "--arg-from-file", words.checked_text(value), value_2.path }, { value_2 })
	end
	function command.arg_from_stdin(value)
		--: is(value, String)
		--: returns(OfNixSearch)
		return made({ "--arg-from-stdin", words.checked_text(value) }, {  })
	end
	function command.argstr(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfNixSearch)
		return made({ "--argstr", words.checked_text(value), words.checked_text(value_2) }, {  })
	end
	function command.debugger()
		--: returns(OfNixSearch)
		return made({ "--debugger" }, {})
	end
	function command.eval_store(value)
		--: is(value, String)
		--: returns(OfNixSearch)
		return made({ "--eval-store", words.checked_text(value) }, {  })
	end
	function command.impure()
		--: returns(OfNixSearch)
		return made({ "--impure" }, {})
	end
	function command.include(value)
		--: is(value, Place)
		--: returns(OfNixSearch)
		return made({ "--include", value.path }, { value })
	end
	function command.override_flake(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfNixSearch)
		return made({ "--override-flake", words.checked_text(value), words.checked_text(value_2) }, {  })
	end
	function command.commit_lock_file()
		--: returns(OfNixSearch)
		return made({ "--commit-lock-file" }, {})
	end
	function command.inputs_from(value)
		--: is(value, String)
		--: returns(OfNixSearch)
		return made({ "--inputs-from", words.checked_text(value) }, {  })
	end
	function command.no_registries()
		--: returns(OfNixSearch)
		return made({ "--no-registries" }, {})
	end
	function command.no_update_lock_file()
		--: returns(OfNixSearch)
		return made({ "--no-update-lock-file" }, {})
	end
	function command.no_write_lock_file()
		--: returns(OfNixSearch)
		return made({ "--no-write-lock-file" }, {})
	end
	function command.output_lock_file(value)
		--: is(value, Place)
		--: returns(OfNixSearch)
		return made({ "--output-lock-file", value.path }, { value })
	end
	function command.override_input(value, value_2)
		--: is(value, Place); is(value_2, String)
		--: returns(OfNixSearch)
		return made({ "--override-input", value.path, words.checked_text(value_2) }, { value })
	end
	function command.recreate_lock_file()
		--: returns(OfNixSearch)
		return made({ "--recreate-lock-file" }, {})
	end
	function command.reference_lock_file(value)
		--: is(value, Place)
		--: returns(OfNixSearch)
		return made({ "--reference-lock-file", value.path }, { value })
	end
	function command.update_input(value)
		--: is(value, Place)
		--: returns(OfNixSearch)
		return made({ "--update-input", value.path }, { value })
	end
	function command.debug()
		--: returns(OfNixSearch)
		return made({ "--debug" }, {})
	end
	function command.log_format(value)
		--: is(value, String)
		--: returns(OfNixSearch)
		return made({ "--log-format", words.checked_text(value) }, {  })
	end
	function command.print_build_logs()
		--: returns(OfNixSearch)
		return made({ "--print-build-logs" }, {})
	end
	function command.quiet()
		--: returns(OfNixSearch)
		return made({ "--quiet" }, {})
	end
	function command.verbose()
		--: returns(OfNixSearch)
		return made({ "--verbose" }, {})
	end
	function command.help()
		--: returns(OfNixSearch)
		return made({ "--help" }, {})
	end
	function command.offline()
		--: returns(OfNixSearch)
		return made({ "--offline" }, {})
	end
	function command.option(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfNixSearch)
		return made({ "--option", words.checked_text(value), words.checked_text(value_2) }, {  })
	end
	function command.refresh()
		--: returns(OfNixSearch)
		return made({ "--refresh" }, {})
	end
	function command.repair()
		--: returns(OfNixSearch)
		return made({ "--repair" }, {})
	end
	function command.version()
		--: returns(OfNixSearch)
		return made({ "--version" }, {})
	end
	function command.expr(value)
		--: is(value, String)
		--: returns(OfNixSearch)
		return made({ "--expr", words.checked_text(value) }, {  })
	end
	function command.file(value)
		--: is(value, Place)
		--: returns(OfNixSearch)
		return made({ "--file", value.path }, { value })
	end
	M.search = command
end

--: OfNixStoreCat = { is = "nix store cat", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfNixStoreCat, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfNixStoreCat)
		return { is = "nix store cat", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfNixStoreCat))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("nix", { "store", "cat" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfNixStoreCat)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfNixStoreCat)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfNixStoreCat)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfNixStoreCat)
		return made({ "--help" }, {})
	end
	M.store_cat = command
end

--: OfNixStoreDiffClosures = { is = "nix store diff-closures", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfNixStoreDiffClosures, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfNixStoreDiffClosures)
		return { is = "nix store diff-closures", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfNixStoreDiffClosures))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("nix", { "store", "diff-closures" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfNixStoreDiffClosures)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfNixStoreDiffClosures)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfNixStoreDiffClosures)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfNixStoreDiffClosures)
		return made({ "--help" }, {})
	end
	M.store_diff_closures = command
end

return M
