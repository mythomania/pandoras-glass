-- Made by lua/commands/from_manuals/typed.lua from nix3-build.1, nix3-path-info.1, nix3-search.1. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfNixBuild = { is = "nix build", words = List(String), places = List(Place) }
--: extends(OfNixBuild, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "nix build", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfNixBuild })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("nix", { "build" }, list)
	 end
	--: is_function(command.call, { List(OfNixBuild) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfNixBuild })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfNixBuild })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfNixBuild })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfNixBuild })
	function command.json() return made({ "--json" }, {}) end
	--: is_function(command.json, {  }, { OfNixBuild })
	function command.no_link() return made({ "--no-link" }, {}) end
	--: is_function(command.no_link, {  }, { OfNixBuild })
	function command.no_pretty() return made({ "--no-pretty" }, {}) end
	--: is_function(command.no_pretty, {  }, { OfNixBuild })
	function command.out_link(value) return made({ "--out-link", value.path }, { value }) end
	--: is_function(command.out_link, { Place }, { OfNixBuild })
	function command.pretty() return made({ "--pretty" }, {}) end
	--: is_function(command.pretty, {  }, { OfNixBuild })
	function command.print_out_paths() return made({ "--print-out-paths" }, {}) end
	--: is_function(command.print_out_paths, {  }, { OfNixBuild })
	function command.profile(value) return made({ "--profile", value.path }, { value }) end
	--: is_function(command.profile, { Place }, { OfNixBuild })
	function command.rebuild() return made({ "--rebuild" }, {}) end
	--: is_function(command.rebuild, {  }, { OfNixBuild })
	function command.stdin() return made({ "--stdin" }, {}) end
	--: is_function(command.stdin, {  }, { OfNixBuild })
	function command.arg(value, value_2) return made({ "--arg", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.arg, { String, String }, { OfNixBuild })
	function command.arg_from_file(value, value_2) return made({ "--arg-from-file", words.text(value), value_2.path }, { value_2 }) end
	--: is_function(command.arg_from_file, { String, Place }, { OfNixBuild })
	function command.arg_from_stdin(value) return made({ "--arg-from-stdin", words.text(value) }, {  }) end
	--: is_function(command.arg_from_stdin, { String }, { OfNixBuild })
	function command.argstr(value, value_2) return made({ "--argstr", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.argstr, { String, String }, { OfNixBuild })
	function command.debugger() return made({ "--debugger" }, {}) end
	--: is_function(command.debugger, {  }, { OfNixBuild })
	function command.eval_store(value) return made({ "--eval-store", words.text(value) }, {  }) end
	--: is_function(command.eval_store, { String }, { OfNixBuild })
	function command.impure() return made({ "--impure" }, {}) end
	--: is_function(command.impure, {  }, { OfNixBuild })
	function command.include(value) return made({ "--include", value.path }, { value }) end
	--: is_function(command.include, { Place }, { OfNixBuild })
	function command.override_flake(value, value_2) return made({ "--override-flake", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.override_flake, { String, String }, { OfNixBuild })
	function command.commit_lock_file() return made({ "--commit-lock-file" }, {}) end
	--: is_function(command.commit_lock_file, {  }, { OfNixBuild })
	function command.inputs_from(value) return made({ "--inputs-from", words.text(value) }, {  }) end
	--: is_function(command.inputs_from, { String }, { OfNixBuild })
	function command.no_registries() return made({ "--no-registries" }, {}) end
	--: is_function(command.no_registries, {  }, { OfNixBuild })
	function command.no_update_lock_file() return made({ "--no-update-lock-file" }, {}) end
	--: is_function(command.no_update_lock_file, {  }, { OfNixBuild })
	function command.no_write_lock_file() return made({ "--no-write-lock-file" }, {}) end
	--: is_function(command.no_write_lock_file, {  }, { OfNixBuild })
	function command.output_lock_file(value) return made({ "--output-lock-file", value.path }, { value }) end
	--: is_function(command.output_lock_file, { Place }, { OfNixBuild })
	function command.override_input(value, value_2) return made({ "--override-input", value.path, words.text(value_2) }, { value }) end
	--: is_function(command.override_input, { Place, String }, { OfNixBuild })
	function command.recreate_lock_file() return made({ "--recreate-lock-file" }, {}) end
	--: is_function(command.recreate_lock_file, {  }, { OfNixBuild })
	function command.reference_lock_file(value) return made({ "--reference-lock-file", value.path }, { value }) end
	--: is_function(command.reference_lock_file, { Place }, { OfNixBuild })
	function command.update_input(value) return made({ "--update-input", value.path }, { value }) end
	--: is_function(command.update_input, { Place }, { OfNixBuild })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfNixBuild })
	function command.log_format(value) return made({ "--log-format", words.text(value) }, {  }) end
	--: is_function(command.log_format, { String }, { OfNixBuild })
	function command.print_build_logs() return made({ "--print-build-logs" }, {}) end
	--: is_function(command.print_build_logs, {  }, { OfNixBuild })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfNixBuild })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfNixBuild })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfNixBuild })
	function command.offline() return made({ "--offline" }, {}) end
	--: is_function(command.offline, {  }, { OfNixBuild })
	function command.option(value, value_2) return made({ "--option", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.option, { String, String }, { OfNixBuild })
	function command.refresh() return made({ "--refresh" }, {}) end
	--: is_function(command.refresh, {  }, { OfNixBuild })
	function command.repair() return made({ "--repair" }, {}) end
	--: is_function(command.repair, {  }, { OfNixBuild })
	function command.version() return made({ "--version" }, {}) end
	--: is_function(command.version, {  }, { OfNixBuild })
	function command.expr(value) return made({ "--expr", words.text(value) }, {  }) end
	--: is_function(command.expr, { String }, { OfNixBuild })
	function command.file(value) return made({ "--file", value.path }, { value }) end
	--: is_function(command.file, { Place }, { OfNixBuild })
	M.build = command
end

--: OfNixPathInfo = { is = "nix path-info", words = List(String), places = List(Place) }
--: extends(OfNixPathInfo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "nix path-info", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfNixPathInfo })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("nix", { "path-info" }, list)
	 end
	--: is_function(command.call, { List(OfNixPathInfo) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfNixPathInfo })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfNixPathInfo })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfNixPathInfo })
	function command.closure_size() return made({ "--closure-size" }, {}) end
	--: is_function(command.closure_size, {  }, { OfNixPathInfo })
	function command.human_readable() return made({ "--human-readable" }, {}) end
	--: is_function(command.human_readable, {  }, { OfNixPathInfo })
	function command.json() return made({ "--json" }, {}) end
	--: is_function(command.json, {  }, { OfNixPathInfo })
	function command.json_format(value) return made({ "--json-format", words.text(value) }, {  }) end
	--: is_function(command.json_format, { String }, { OfNixPathInfo })
	function command.no_pretty() return made({ "--no-pretty" }, {}) end
	--: is_function(command.no_pretty, {  }, { OfNixPathInfo })
	function command.pretty() return made({ "--pretty" }, {}) end
	--: is_function(command.pretty, {  }, { OfNixPathInfo })
	function command.sigs() return made({ "--sigs" }, {}) end
	--: is_function(command.sigs, {  }, { OfNixPathInfo })
	function command.size() return made({ "--size" }, {}) end
	--: is_function(command.size, {  }, { OfNixPathInfo })
	function command.stdin() return made({ "--stdin" }, {}) end
	--: is_function(command.stdin, {  }, { OfNixPathInfo })
	function command.arg(value, value_2) return made({ "--arg", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.arg, { String, String }, { OfNixPathInfo })
	function command.arg_from_file(value, value_2) return made({ "--arg-from-file", words.text(value), value_2.path }, { value_2 }) end
	--: is_function(command.arg_from_file, { String, Place }, { OfNixPathInfo })
	function command.arg_from_stdin(value) return made({ "--arg-from-stdin", words.text(value) }, {  }) end
	--: is_function(command.arg_from_stdin, { String }, { OfNixPathInfo })
	function command.argstr(value, value_2) return made({ "--argstr", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.argstr, { String, String }, { OfNixPathInfo })
	function command.debugger() return made({ "--debugger" }, {}) end
	--: is_function(command.debugger, {  }, { OfNixPathInfo })
	function command.eval_store(value) return made({ "--eval-store", words.text(value) }, {  }) end
	--: is_function(command.eval_store, { String }, { OfNixPathInfo })
	function command.impure() return made({ "--impure" }, {}) end
	--: is_function(command.impure, {  }, { OfNixPathInfo })
	function command.include(value) return made({ "--include", value.path }, { value }) end
	--: is_function(command.include, { Place }, { OfNixPathInfo })
	function command.override_flake(value, value_2) return made({ "--override-flake", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.override_flake, { String, String }, { OfNixPathInfo })
	function command.commit_lock_file() return made({ "--commit-lock-file" }, {}) end
	--: is_function(command.commit_lock_file, {  }, { OfNixPathInfo })
	function command.inputs_from(value) return made({ "--inputs-from", words.text(value) }, {  }) end
	--: is_function(command.inputs_from, { String }, { OfNixPathInfo })
	function command.no_registries() return made({ "--no-registries" }, {}) end
	--: is_function(command.no_registries, {  }, { OfNixPathInfo })
	function command.no_update_lock_file() return made({ "--no-update-lock-file" }, {}) end
	--: is_function(command.no_update_lock_file, {  }, { OfNixPathInfo })
	function command.no_write_lock_file() return made({ "--no-write-lock-file" }, {}) end
	--: is_function(command.no_write_lock_file, {  }, { OfNixPathInfo })
	function command.output_lock_file(value) return made({ "--output-lock-file", value.path }, { value }) end
	--: is_function(command.output_lock_file, { Place }, { OfNixPathInfo })
	function command.override_input(value, value_2) return made({ "--override-input", value.path, words.text(value_2) }, { value }) end
	--: is_function(command.override_input, { Place, String }, { OfNixPathInfo })
	function command.recreate_lock_file() return made({ "--recreate-lock-file" }, {}) end
	--: is_function(command.recreate_lock_file, {  }, { OfNixPathInfo })
	function command.reference_lock_file(value) return made({ "--reference-lock-file", value.path }, { value }) end
	--: is_function(command.reference_lock_file, { Place }, { OfNixPathInfo })
	function command.update_input(value) return made({ "--update-input", value.path }, { value }) end
	--: is_function(command.update_input, { Place }, { OfNixPathInfo })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfNixPathInfo })
	function command.log_format(value) return made({ "--log-format", words.text(value) }, {  }) end
	--: is_function(command.log_format, { String }, { OfNixPathInfo })
	function command.print_build_logs() return made({ "--print-build-logs" }, {}) end
	--: is_function(command.print_build_logs, {  }, { OfNixPathInfo })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfNixPathInfo })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfNixPathInfo })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfNixPathInfo })
	function command.offline() return made({ "--offline" }, {}) end
	--: is_function(command.offline, {  }, { OfNixPathInfo })
	function command.option(value, value_2) return made({ "--option", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.option, { String, String }, { OfNixPathInfo })
	function command.refresh() return made({ "--refresh" }, {}) end
	--: is_function(command.refresh, {  }, { OfNixPathInfo })
	function command.repair() return made({ "--repair" }, {}) end
	--: is_function(command.repair, {  }, { OfNixPathInfo })
	function command.version() return made({ "--version" }, {}) end
	--: is_function(command.version, {  }, { OfNixPathInfo })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfNixPathInfo })
	function command.derivation() return made({ "--derivation" }, {}) end
	--: is_function(command.derivation, {  }, { OfNixPathInfo })
	function command.expr(value) return made({ "--expr", words.text(value) }, {  }) end
	--: is_function(command.expr, { String }, { OfNixPathInfo })
	function command.file(value) return made({ "--file", value.path }, { value }) end
	--: is_function(command.file, { Place }, { OfNixPathInfo })
	function command.recursive() return made({ "--recursive" }, {}) end
	--: is_function(command.recursive, {  }, { OfNixPathInfo })
	M.path_info = command
end

--: OfNixProfileAdd = { is = "nix profile add", words = List(String), places = List(Place) }
--: extends(OfNixProfileAdd, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "nix profile add", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfNixProfileAdd })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("nix", { "profile", "add" }, list)
	 end
	--: is_function(command.call, { List(OfNixProfileAdd) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfNixProfileAdd })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfNixProfileAdd })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfNixProfileAdd })
	function command.profile(value) return made({ "--profile", value.path }, { value }) end
	--: is_function(command.profile, { Place }, { OfNixProfileAdd })
	M.profile_add = command
end

--: OfNixProfileHistory = { is = "nix profile history", words = List(String), places = List(Place) }
--: extends(OfNixProfileHistory, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "nix profile history", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfNixProfileHistory })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("nix", { "profile", "history" }, list)
	 end
	--: is_function(command.call, { List(OfNixProfileHistory) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfNixProfileHistory })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfNixProfileHistory })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfNixProfileHistory })
	function command.profile(value) return made({ "--profile", value.path }, { value }) end
	--: is_function(command.profile, { Place }, { OfNixProfileHistory })
	M.profile_history = command
end

--: OfNixProfileList = { is = "nix profile list", words = List(String), places = List(Place) }
--: extends(OfNixProfileList, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "nix profile list", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfNixProfileList })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("nix", { "profile", "list" }, list)
	 end
	--: is_function(command.call, { List(OfNixProfileList) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfNixProfileList })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfNixProfileList })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfNixProfileList })
	function command.profile(value) return made({ "--profile", value.path }, { value }) end
	--: is_function(command.profile, { Place }, { OfNixProfileList })
	function command.json() return made({ "--json" }, {}) end
	--: is_function(command.json, {  }, { OfNixProfileList })
	M.profile_list = command
end

--: OfNixProfileRemove = { is = "nix profile remove", words = List(String), places = List(Place) }
--: extends(OfNixProfileRemove, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "nix profile remove", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfNixProfileRemove })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("nix", { "profile", "remove" }, list)
	 end
	--: is_function(command.call, { List(OfNixProfileRemove) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfNixProfileRemove })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfNixProfileRemove })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfNixProfileRemove })
	function command.profile(value) return made({ "--profile", value.path }, { value }) end
	--: is_function(command.profile, { Place }, { OfNixProfileRemove })
	M.profile_remove = command
end

--: OfNixProfileRollback = { is = "nix profile rollback", words = List(String), places = List(Place) }
--: extends(OfNixProfileRollback, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "nix profile rollback", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfNixProfileRollback })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("nix", { "profile", "rollback" }, list)
	 end
	--: is_function(command.call, { List(OfNixProfileRollback) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfNixProfileRollback })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfNixProfileRollback })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfNixProfileRollback })
	function command.profile(value) return made({ "--profile", value.path }, { value }) end
	--: is_function(command.profile, { Place }, { OfNixProfileRollback })
	function command.to(value) return made({ "--to", words.number(value) }, {  }) end
	--: is_function(command.to, { Number }, { OfNixProfileRollback })
	M.profile_rollback = command
end

--: OfNixProfileUpgrade = { is = "nix profile upgrade", words = List(String), places = List(Place) }
--: extends(OfNixProfileUpgrade, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "nix profile upgrade", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfNixProfileUpgrade })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("nix", { "profile", "upgrade" }, list)
	 end
	--: is_function(command.call, { List(OfNixProfileUpgrade) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfNixProfileUpgrade })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfNixProfileUpgrade })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfNixProfileUpgrade })
	function command.profile(value) return made({ "--profile", value.path }, { value }) end
	--: is_function(command.profile, { Place }, { OfNixProfileUpgrade })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfNixProfileUpgrade })
	M.profile_upgrade = command
end

--: OfNixSearch = { is = "nix search", words = List(String), places = List(Place) }
--: extends(OfNixSearch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "nix search", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfNixSearch })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("nix", { "search" }, list)
	 end
	--: is_function(command.call, { List(OfNixSearch) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfNixSearch })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfNixSearch })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfNixSearch })
	function command.exclude(value) return made({ "--exclude", words.text(value) }, {  }) end
	--: is_function(command.exclude, { String }, { OfNixSearch })
	function command.json() return made({ "--json" }, {}) end
	--: is_function(command.json, {  }, { OfNixSearch })
	function command.no_pretty() return made({ "--no-pretty" }, {}) end
	--: is_function(command.no_pretty, {  }, { OfNixSearch })
	function command.pretty() return made({ "--pretty" }, {}) end
	--: is_function(command.pretty, {  }, { OfNixSearch })
	function command.arg(value, value_2) return made({ "--arg", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.arg, { String, String }, { OfNixSearch })
	function command.arg_from_file(value, value_2) return made({ "--arg-from-file", words.text(value), value_2.path }, { value_2 }) end
	--: is_function(command.arg_from_file, { String, Place }, { OfNixSearch })
	function command.arg_from_stdin(value) return made({ "--arg-from-stdin", words.text(value) }, {  }) end
	--: is_function(command.arg_from_stdin, { String }, { OfNixSearch })
	function command.argstr(value, value_2) return made({ "--argstr", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.argstr, { String, String }, { OfNixSearch })
	function command.debugger() return made({ "--debugger" }, {}) end
	--: is_function(command.debugger, {  }, { OfNixSearch })
	function command.eval_store(value) return made({ "--eval-store", words.text(value) }, {  }) end
	--: is_function(command.eval_store, { String }, { OfNixSearch })
	function command.impure() return made({ "--impure" }, {}) end
	--: is_function(command.impure, {  }, { OfNixSearch })
	function command.include(value) return made({ "--include", value.path }, { value }) end
	--: is_function(command.include, { Place }, { OfNixSearch })
	function command.override_flake(value, value_2) return made({ "--override-flake", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.override_flake, { String, String }, { OfNixSearch })
	function command.commit_lock_file() return made({ "--commit-lock-file" }, {}) end
	--: is_function(command.commit_lock_file, {  }, { OfNixSearch })
	function command.inputs_from(value) return made({ "--inputs-from", words.text(value) }, {  }) end
	--: is_function(command.inputs_from, { String }, { OfNixSearch })
	function command.no_registries() return made({ "--no-registries" }, {}) end
	--: is_function(command.no_registries, {  }, { OfNixSearch })
	function command.no_update_lock_file() return made({ "--no-update-lock-file" }, {}) end
	--: is_function(command.no_update_lock_file, {  }, { OfNixSearch })
	function command.no_write_lock_file() return made({ "--no-write-lock-file" }, {}) end
	--: is_function(command.no_write_lock_file, {  }, { OfNixSearch })
	function command.output_lock_file(value) return made({ "--output-lock-file", value.path }, { value }) end
	--: is_function(command.output_lock_file, { Place }, { OfNixSearch })
	function command.override_input(value, value_2) return made({ "--override-input", value.path, words.text(value_2) }, { value }) end
	--: is_function(command.override_input, { Place, String }, { OfNixSearch })
	function command.recreate_lock_file() return made({ "--recreate-lock-file" }, {}) end
	--: is_function(command.recreate_lock_file, {  }, { OfNixSearch })
	function command.reference_lock_file(value) return made({ "--reference-lock-file", value.path }, { value }) end
	--: is_function(command.reference_lock_file, { Place }, { OfNixSearch })
	function command.update_input(value) return made({ "--update-input", value.path }, { value }) end
	--: is_function(command.update_input, { Place }, { OfNixSearch })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfNixSearch })
	function command.log_format(value) return made({ "--log-format", words.text(value) }, {  }) end
	--: is_function(command.log_format, { String }, { OfNixSearch })
	function command.print_build_logs() return made({ "--print-build-logs" }, {}) end
	--: is_function(command.print_build_logs, {  }, { OfNixSearch })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfNixSearch })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfNixSearch })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfNixSearch })
	function command.offline() return made({ "--offline" }, {}) end
	--: is_function(command.offline, {  }, { OfNixSearch })
	function command.option(value, value_2) return made({ "--option", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.option, { String, String }, { OfNixSearch })
	function command.refresh() return made({ "--refresh" }, {}) end
	--: is_function(command.refresh, {  }, { OfNixSearch })
	function command.repair() return made({ "--repair" }, {}) end
	--: is_function(command.repair, {  }, { OfNixSearch })
	function command.version() return made({ "--version" }, {}) end
	--: is_function(command.version, {  }, { OfNixSearch })
	function command.expr(value) return made({ "--expr", words.text(value) }, {  }) end
	--: is_function(command.expr, { String }, { OfNixSearch })
	function command.file(value) return made({ "--file", value.path }, { value }) end
	--: is_function(command.file, { Place }, { OfNixSearch })
	M.search = command
end

--: OfNixStoreCat = { is = "nix store cat", words = List(String), places = List(Place) }
--: extends(OfNixStoreCat, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "nix store cat", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfNixStoreCat })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("nix", { "store", "cat" }, list)
	 end
	--: is_function(command.call, { List(OfNixStoreCat) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfNixStoreCat })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfNixStoreCat })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfNixStoreCat })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfNixStoreCat })
	M.store_cat = command
end

--: OfNixStoreDiffClosures = { is = "nix store diff-closures", words = List(String), places = List(Place) }
--: extends(OfNixStoreDiffClosures, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "nix store diff-closures", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfNixStoreDiffClosures })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("nix", { "store", "diff-closures" }, list)
	 end
	--: is_function(command.call, { List(OfNixStoreDiffClosures) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfNixStoreDiffClosures })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfNixStoreDiffClosures })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfNixStoreDiffClosures })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfNixStoreDiffClosures })
	M.store_diff_closures = command
end

return M
