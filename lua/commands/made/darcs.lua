-- Made by lua/commands/from_manuals/typed.lua from 64 sources, darcs add.help to darcs whatsnew.help. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfDarcs = { is = "darcs", words = List(String), places = List(Place) }
--: extends(OfDarcs, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcs })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", {  }, list)
	 end
	--: is_function(command.call, { List(OfDarcs) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcs })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcs })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcs })
	M.itself = command
end

--: OfDarcsAdd = { is = "darcs add", words = List(String), places = List(Place) }
--: extends(OfDarcsAdd, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs add", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsAdd })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "add" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsAdd) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsAdd })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsAdd })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsAdd })
	function command.boring() return made({ "--boring" }, {}) end
	--: is_function(command.boring, {  }, { OfDarcsAdd })
	function command.no_boring() return made({ "--no-boring" }, {}) end
	--: is_function(command.no_boring, {  }, { OfDarcsAdd })
	function command.case_ok() return made({ "--case-ok" }, {}) end
	--: is_function(command.case_ok, {  }, { OfDarcsAdd })
	function command.no_case_ok() return made({ "--no-case-ok" }, {}) end
	--: is_function(command.no_case_ok, {  }, { OfDarcsAdd })
	function command.reserved_ok() return made({ "--reserved-ok" }, {}) end
	--: is_function(command.reserved_ok, {  }, { OfDarcsAdd })
	function command.no_reserved_ok() return made({ "--no-reserved-ok" }, {}) end
	--: is_function(command.no_reserved_ok, {  }, { OfDarcsAdd })
	function command.recursive() return made({ "--recursive" }, {}) end
	--: is_function(command.recursive, {  }, { OfDarcsAdd })
	function command.not_recursive() return made({ "--not-recursive" }, {}) end
	--: is_function(command.not_recursive, {  }, { OfDarcsAdd })
	function command.no_recursive() return made({ "--no-recursive" }, {}) end
	--: is_function(command.no_recursive, {  }, { OfDarcsAdd })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsAdd })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfDarcsAdd })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsAdd })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsAdd })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsAdd })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsAdd })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsAdd })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsAdd })
	function command.umask(value) return made({ "--umask=" .. words.text(value) }, {  }) end
	--: is_function(command.umask, { String }, { OfDarcsAdd })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsAdd })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsAdd })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsAdd })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsAdd })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsAdd })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsAdd })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsAdd })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsAdd })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsAdd })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsAdd })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsAdd })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsAdd })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsAdd })
	M.add = command
end

--: OfDarcsAmend = { is = "darcs amend", words = List(String), places = List(Place) }
--: extends(OfDarcsAmend, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs amend", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsAmend })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "amend" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsAmend) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsAmend })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsAmend })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsAmend })
	function command.unrecord() return made({ "--unrecord" }, {}) end
	--: is_function(command.unrecord, {  }, { OfDarcsAmend })
	function command.record() return made({ "--record" }, {}) end
	--: is_function(command.record, {  }, { OfDarcsAmend })
	function command.not_in_remote(value) if value then return made({ "--not-in-remote=" .. words.text(value) }, {  }) end return made({ "--not-in-remote" }, {}) end
	--: is_function(command.not_in_remote, { Optional(String) }, { OfDarcsAmend })
	function command.match(value) return made({ "--match=" .. words.text(value) }, {  }) end
	--: is_function(command.match, { String }, { OfDarcsAmend })
	function command.patch(value) return made({ "--patch=" .. words.text(value) }, {  }) end
	--: is_function(command.patch, { String }, { OfDarcsAmend })
	function command.hash(value) return made({ "--hash=" .. words.text(value) }, {  }) end
	--: is_function(command.hash, { String }, { OfDarcsAmend })
	function command.test() return made({ "--test" }, {}) end
	--: is_function(command.test, {  }, { OfDarcsAmend })
	function command.no_test() return made({ "--no-test" }, {}) end
	--: is_function(command.no_test, {  }, { OfDarcsAmend })
	function command.leave_test_directory() return made({ "--leave-test-directory" }, {}) end
	--: is_function(command.leave_test_directory, {  }, { OfDarcsAmend })
	function command.remove_test_directory() return made({ "--remove-test-directory" }, {}) end
	--: is_function(command.remove_test_directory, {  }, { OfDarcsAmend })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfDarcsAmend })
	function command.no_interactive() return made({ "--no-interactive" }, {}) end
	--: is_function(command.no_interactive, {  }, { OfDarcsAmend })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfDarcsAmend })
	function command.author(value) return made({ "--author=" .. words.text(value) }, {  }) end
	--: is_function(command.author, { String }, { OfDarcsAmend })
	function command.select_author() return made({ "--select-author" }, {}) end
	--: is_function(command.select_author, {  }, { OfDarcsAmend })
	function command.name(value) return made({ "--name=" .. words.text(value) }, {  }) end
	--: is_function(command.name, { String }, { OfDarcsAmend })
	function command.ask_deps() return made({ "--ask-deps" }, {}) end
	--: is_function(command.ask_deps, {  }, { OfDarcsAmend })
	function command.no_ask_deps() return made({ "--no-ask-deps" }, {}) end
	--: is_function(command.no_ask_deps, {  }, { OfDarcsAmend })
	function command.edit_long_comment() return made({ "--edit-long-comment" }, {}) end
	--: is_function(command.edit_long_comment, {  }, { OfDarcsAmend })
	function command.skip_long_comment() return made({ "--skip-long-comment" }, {}) end
	--: is_function(command.skip_long_comment, {  }, { OfDarcsAmend })
	function command.prompt_long_comment() return made({ "--prompt-long-comment" }, {}) end
	--: is_function(command.prompt_long_comment, {  }, { OfDarcsAmend })
	function command.keep_date() return made({ "--keep-date" }, {}) end
	--: is_function(command.keep_date, {  }, { OfDarcsAmend })
	function command.no_keep_date() return made({ "--no-keep-date" }, {}) end
	--: is_function(command.no_keep_date, {  }, { OfDarcsAmend })
	function command.dont_look_for_adds() return made({ "--dont-look-for-adds" }, {}) end
	--: is_function(command.dont_look_for_adds, {  }, { OfDarcsAmend })
	function command.no_look_for_adds() return made({ "--no-look-for-adds" }, {}) end
	--: is_function(command.no_look_for_adds, {  }, { OfDarcsAmend })
	function command.look_for_adds() return made({ "--look-for-adds" }, {}) end
	--: is_function(command.look_for_adds, {  }, { OfDarcsAmend })
	function command.boring() return made({ "--boring" }, {}) end
	--: is_function(command.boring, {  }, { OfDarcsAmend })
	function command.look_for_replaces() return made({ "--look-for-replaces" }, {}) end
	--: is_function(command.look_for_replaces, {  }, { OfDarcsAmend })
	function command.dont_look_for_replaces() return made({ "--dont-look-for-replaces" }, {}) end
	--: is_function(command.dont_look_for_replaces, {  }, { OfDarcsAmend })
	function command.no_look_for_replaces() return made({ "--no-look-for-replaces" }, {}) end
	--: is_function(command.no_look_for_replaces, {  }, { OfDarcsAmend })
	function command.look_for_moves() return made({ "--look-for-moves" }, {}) end
	--: is_function(command.look_for_moves, {  }, { OfDarcsAmend })
	function command.dont_look_for_moves() return made({ "--dont-look-for-moves" }, {}) end
	--: is_function(command.dont_look_for_moves, {  }, { OfDarcsAmend })
	function command.no_look_for_moves() return made({ "--no-look-for-moves" }, {}) end
	--: is_function(command.no_look_for_moves, {  }, { OfDarcsAmend })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsAmend })
	function command.myers() return made({ "--myers" }, {}) end
	--: is_function(command.myers, {  }, { OfDarcsAmend })
	function command.patience() return made({ "--patience" }, {}) end
	--: is_function(command.patience, {  }, { OfDarcsAmend })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsAmend })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsAmend })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsAmend })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsAmend })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsAmend })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsAmend })
	function command.umask(value) return made({ "--umask=" .. words.text(value) }, {  }) end
	--: is_function(command.umask, { String }, { OfDarcsAmend })
	function command.set_scripts_executable() return made({ "--set-scripts-executable" }, {}) end
	--: is_function(command.set_scripts_executable, {  }, { OfDarcsAmend })
	function command.dont_set_scripts_executable() return made({ "--dont-set-scripts-executable" }, {}) end
	--: is_function(command.dont_set_scripts_executable, {  }, { OfDarcsAmend })
	function command.no_set_scripts_executable() return made({ "--no-set-scripts-executable" }, {}) end
	--: is_function(command.no_set_scripts_executable, {  }, { OfDarcsAmend })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsAmend })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsAmend })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsAmend })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsAmend })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsAmend })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsAmend })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsAmend })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsAmend })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsAmend })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsAmend })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsAmend })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsAmend })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsAmend })
	M.amend = command
end

--: OfDarcsAnnotate = { is = "darcs annotate", words = List(String), places = List(Place) }
--: extends(OfDarcsAnnotate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs annotate", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsAnnotate })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "annotate" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsAnnotate) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsAnnotate })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsAnnotate })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsAnnotate })
	function command.human_readable() return made({ "--human-readable" }, {}) end
	--: is_function(command.human_readable, {  }, { OfDarcsAnnotate })
	function command.machine_readable() return made({ "--machine-readable" }, {}) end
	--: is_function(command.machine_readable, {  }, { OfDarcsAnnotate })
	function command.match(value) return made({ "--match=" .. words.text(value) }, {  }) end
	--: is_function(command.match, { String }, { OfDarcsAnnotate })
	function command.patch(value) return made({ "--patch=" .. words.text(value) }, {  }) end
	--: is_function(command.patch, { String }, { OfDarcsAnnotate })
	function command.hash(value) return made({ "--hash=" .. words.text(value) }, {  }) end
	--: is_function(command.hash, { String }, { OfDarcsAnnotate })
	function command.tag(value) return made({ "--tag=" .. words.text(value) }, {  }) end
	--: is_function(command.tag, { String }, { OfDarcsAnnotate })
	function command.index(value) return made({ "--index=" .. words.number(value) }, {  }) end
	--: is_function(command.index, { Number }, { OfDarcsAnnotate })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsAnnotate })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsAnnotate })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsAnnotate })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsAnnotate })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsAnnotate })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsAnnotate })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsAnnotate })
	function command.with_patch_index() return made({ "--with-patch-index" }, {}) end
	--: is_function(command.with_patch_index, {  }, { OfDarcsAnnotate })
	function command.no_patch_index() return made({ "--no-patch-index" }, {}) end
	--: is_function(command.no_patch_index, {  }, { OfDarcsAnnotate })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsAnnotate })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsAnnotate })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsAnnotate })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsAnnotate })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsAnnotate })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsAnnotate })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsAnnotate })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsAnnotate })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsAnnotate })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsAnnotate })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsAnnotate })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsAnnotate })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsAnnotate })
	M.annotate = command
end

--: OfDarcsApply = { is = "darcs apply", words = List(String), places = List(Place) }
--: extends(OfDarcsApply, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs apply", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsApply })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "apply" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsApply) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsApply })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsApply })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsApply })
	function command.verify(value) return made({ "--verify=" .. words.text(value) }, {  }) end
	--: is_function(command.verify, { String }, { OfDarcsApply })
	function command.verify_ssl(value) return made({ "--verify-ssl=" .. words.text(value) }, {  }) end
	--: is_function(command.verify_ssl, { String }, { OfDarcsApply })
	function command.no_verify() return made({ "--no-verify" }, {}) end
	--: is_function(command.no_verify, {  }, { OfDarcsApply })
	function command.reorder_patches() return made({ "--reorder-patches" }, {}) end
	--: is_function(command.reorder_patches, {  }, { OfDarcsApply })
	function command.no_reorder_patches() return made({ "--no-reorder-patches" }, {}) end
	--: is_function(command.no_reorder_patches, {  }, { OfDarcsApply })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfDarcsApply })
	function command.no_interactive() return made({ "--no-interactive" }, {}) end
	--: is_function(command.no_interactive, {  }, { OfDarcsApply })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfDarcsApply })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfDarcsApply })
	function command.xml_output() return made({ "--xml-output" }, {}) end
	--: is_function(command.xml_output, {  }, { OfDarcsApply })
	function command.matches(value) return made({ "--matches=" .. words.text(value) }, {  }) end
	--: is_function(command.matches, { String }, { OfDarcsApply })
	function command.patches(value) return made({ "--patches=" .. words.text(value) }, {  }) end
	--: is_function(command.patches, { String }, { OfDarcsApply })
	function command.tags(value) return made({ "--tags=" .. words.text(value) }, {  }) end
	--: is_function(command.tags, { String }, { OfDarcsApply })
	function command.hash(value) return made({ "--hash=" .. words.text(value) }, {  }) end
	--: is_function(command.hash, { String }, { OfDarcsApply })
	function command.mark_conflicts() return made({ "--mark-conflicts" }, {}) end
	--: is_function(command.mark_conflicts, {  }, { OfDarcsApply })
	function command.allow_conflicts() return made({ "--allow-conflicts" }, {}) end
	--: is_function(command.allow_conflicts, {  }, { OfDarcsApply })
	function command.external_merge(value) return made({ "--external-merge=" .. words.text(value) }, {  }) end
	--: is_function(command.external_merge, { String }, { OfDarcsApply })
	function command.dont_allow_conflicts() return made({ "--dont-allow-conflicts" }, {}) end
	--: is_function(command.dont_allow_conflicts, {  }, { OfDarcsApply })
	function command.no_allow_conflicts() return made({ "--no-allow-conflicts" }, {}) end
	--: is_function(command.no_allow_conflicts, {  }, { OfDarcsApply })
	function command.no_resolve_conflicts() return made({ "--no-resolve-conflicts" }, {}) end
	--: is_function(command.no_resolve_conflicts, {  }, { OfDarcsApply })
	function command.skip_conflicts() return made({ "--skip-conflicts" }, {}) end
	--: is_function(command.skip_conflicts, {  }, { OfDarcsApply })
	function command.test() return made({ "--test" }, {}) end
	--: is_function(command.test, {  }, { OfDarcsApply })
	function command.no_test() return made({ "--no-test" }, {}) end
	--: is_function(command.no_test, {  }, { OfDarcsApply })
	function command.leave_test_directory() return made({ "--leave-test-directory" }, {}) end
	--: is_function(command.leave_test_directory, {  }, { OfDarcsApply })
	function command.remove_test_directory() return made({ "--remove-test-directory" }, {}) end
	--: is_function(command.remove_test_directory, {  }, { OfDarcsApply })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsApply })
	function command.myers() return made({ "--myers" }, {}) end
	--: is_function(command.myers, {  }, { OfDarcsApply })
	function command.patience() return made({ "--patience" }, {}) end
	--: is_function(command.patience, {  }, { OfDarcsApply })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsApply })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsApply })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsApply })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsApply })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsApply })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsApply })
	function command.set_scripts_executable() return made({ "--set-scripts-executable" }, {}) end
	--: is_function(command.set_scripts_executable, {  }, { OfDarcsApply })
	function command.dont_set_scripts_executable() return made({ "--dont-set-scripts-executable" }, {}) end
	--: is_function(command.dont_set_scripts_executable, {  }, { OfDarcsApply })
	function command.no_set_scripts_executable() return made({ "--no-set-scripts-executable" }, {}) end
	--: is_function(command.no_set_scripts_executable, {  }, { OfDarcsApply })
	function command.umask(value) return made({ "--umask=" .. words.text(value) }, {  }) end
	--: is_function(command.umask, { String }, { OfDarcsApply })
	function command.reverse() return made({ "--reverse" }, {}) end
	--: is_function(command.reverse, {  }, { OfDarcsApply })
	function command.no_reverse() return made({ "--no-reverse" }, {}) end
	--: is_function(command.no_reverse, {  }, { OfDarcsApply })
	function command.pause_for_gui() return made({ "--pause-for-gui" }, {}) end
	--: is_function(command.pause_for_gui, {  }, { OfDarcsApply })
	function command.no_pause_for_gui() return made({ "--no-pause-for-gui" }, {}) end
	--: is_function(command.no_pause_for_gui, {  }, { OfDarcsApply })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsApply })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsApply })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsApply })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsApply })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsApply })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsApply })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsApply })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsApply })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsApply })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsApply })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsApply })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsApply })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsApply })
	M.apply = command
end

--: OfDarcsClean = { is = "darcs clean", words = List(String), places = List(Place) }
--: extends(OfDarcsClean, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs clean", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsClean })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "clean" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsClean) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsClean })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsClean })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsClean })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfDarcsClean })
	function command.no_interactive() return made({ "--no-interactive" }, {}) end
	--: is_function(command.no_interactive, {  }, { OfDarcsClean })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfDarcsClean })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsClean })
	function command.myers() return made({ "--myers" }, {}) end
	--: is_function(command.myers, {  }, { OfDarcsClean })
	function command.patience() return made({ "--patience" }, {}) end
	--: is_function(command.patience, {  }, { OfDarcsClean })
	function command.dont_look_for_adds() return made({ "--dont-look-for-adds" }, {}) end
	--: is_function(command.dont_look_for_adds, {  }, { OfDarcsClean })
	function command.no_look_for_adds() return made({ "--no-look-for-adds" }, {}) end
	--: is_function(command.no_look_for_adds, {  }, { OfDarcsClean })
	function command.look_for_adds() return made({ "--look-for-adds" }, {}) end
	--: is_function(command.look_for_adds, {  }, { OfDarcsClean })
	function command.boring() return made({ "--boring" }, {}) end
	--: is_function(command.boring, {  }, { OfDarcsClean })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsClean })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsClean })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsClean })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsClean })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsClean })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsClean })
	function command.umask(value) return made({ "--umask=" .. words.text(value) }, {  }) end
	--: is_function(command.umask, { String }, { OfDarcsClean })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsClean })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsClean })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsClean })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsClean })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsClean })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsClean })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsClean })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsClean })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsClean })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsClean })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsClean })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsClean })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsClean })
	M.clean = command
end

--: OfDarcsClone = { is = "darcs clone", words = List(String), places = List(Place) }
--: extends(OfDarcsClone, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs clone", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsClone })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "clone" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsClone) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsClone })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsClone })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsClone })
	function command.repo_name(value) return made({ "--repo-name=" .. value.path }, { value }) end
	--: is_function(command.repo_name, { Place }, { OfDarcsClone })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsClone })
	function command.lazy() return made({ "--lazy" }, {}) end
	--: is_function(command.lazy, {  }, { OfDarcsClone })
	function command.complete() return made({ "--complete" }, {}) end
	--: is_function(command.complete, {  }, { OfDarcsClone })
	function command.to_match(value) return made({ "--to-match=" .. words.text(value) }, {  }) end
	--: is_function(command.to_match, { String }, { OfDarcsClone })
	function command.to_patch(value) return made({ "--to-patch=" .. words.text(value) }, {  }) end
	--: is_function(command.to_patch, { String }, { OfDarcsClone })
	function command.to_hash(value) return made({ "--to-hash=" .. words.text(value) }, {  }) end
	--: is_function(command.to_hash, { String }, { OfDarcsClone })
	function command.tag(value) return made({ "--tag=" .. words.text(value) }, {  }) end
	--: is_function(command.tag, { String }, { OfDarcsClone })
	function command.context(value) return made({ "--context=" .. value.path }, { value }) end
	--: is_function(command.context, { Place }, { OfDarcsClone })
	function command.set_default() return made({ "--set-default" }, {}) end
	--: is_function(command.set_default, {  }, { OfDarcsClone })
	function command.no_set_default() return made({ "--no-set-default" }, {}) end
	--: is_function(command.no_set_default, {  }, { OfDarcsClone })
	function command.inherit_default() return made({ "--inherit-default" }, {}) end
	--: is_function(command.inherit_default, {  }, { OfDarcsClone })
	function command.no_inherit_default() return made({ "--no-inherit-default" }, {}) end
	--: is_function(command.no_inherit_default, {  }, { OfDarcsClone })
	function command.set_scripts_executable() return made({ "--set-scripts-executable" }, {}) end
	--: is_function(command.set_scripts_executable, {  }, { OfDarcsClone })
	function command.dont_set_scripts_executable() return made({ "--dont-set-scripts-executable" }, {}) end
	--: is_function(command.dont_set_scripts_executable, {  }, { OfDarcsClone })
	function command.no_set_scripts_executable() return made({ "--no-set-scripts-executable" }, {}) end
	--: is_function(command.no_set_scripts_executable, {  }, { OfDarcsClone })
	function command.with_working_dir() return made({ "--with-working-dir" }, {}) end
	--: is_function(command.with_working_dir, {  }, { OfDarcsClone })
	function command.no_working_dir() return made({ "--no-working-dir" }, {}) end
	--: is_function(command.no_working_dir, {  }, { OfDarcsClone })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsClone })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsClone })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsClone })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsClone })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsClone })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsClone })
	function command.packs() return made({ "--packs" }, {}) end
	--: is_function(command.packs, {  }, { OfDarcsClone })
	function command.no_packs() return made({ "--no-packs" }, {}) end
	--: is_function(command.no_packs, {  }, { OfDarcsClone })
	function command.with_patch_index() return made({ "--with-patch-index" }, {}) end
	--: is_function(command.with_patch_index, {  }, { OfDarcsClone })
	function command.no_patch_index() return made({ "--no-patch-index" }, {}) end
	--: is_function(command.no_patch_index, {  }, { OfDarcsClone })
	function command.umask(value) return made({ "--umask=" .. words.text(value) }, {  }) end
	--: is_function(command.umask, { String }, { OfDarcsClone })
	function command.remote_darcs(value) return made({ "--remote-darcs=" .. words.text(value) }, {  }) end
	--: is_function(command.remote_darcs, { String }, { OfDarcsClone })
	function command.with_prefs_templates() return made({ "--with-prefs-templates" }, {}) end
	--: is_function(command.with_prefs_templates, {  }, { OfDarcsClone })
	function command.no_prefs_templates() return made({ "--no-prefs-templates" }, {}) end
	--: is_function(command.no_prefs_templates, {  }, { OfDarcsClone })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsClone })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsClone })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsClone })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsClone })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsClone })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsClone })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsClone })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsClone })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsClone })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsClone })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsClone })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsClone })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsClone })
	M.clone = command
end

--: OfDarcsConvert = { is = "darcs convert", words = List(String), places = List(Place) }
--: extends(OfDarcsConvert, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs convert", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsConvert })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "convert" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsConvert) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsConvert })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsConvert })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsConvert })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsConvert })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsConvert })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsConvert })
	M.convert = command
end

--: OfDarcsConvertDarcs2 = { is = "darcs convert darcs-2", words = List(String), places = List(Place) }
--: extends(OfDarcsConvertDarcs2, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs convert darcs-2", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsConvertDarcs2 })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "convert", "darcs-2" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsConvertDarcs2) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsConvertDarcs2 })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsConvertDarcs2 })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsConvertDarcs2 })
	function command.repo_name(value) return made({ "--repo-name=" .. value.path }, { value }) end
	--: is_function(command.repo_name, { Place }, { OfDarcsConvertDarcs2 })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsConvertDarcs2 })
	function command.set_scripts_executable() return made({ "--set-scripts-executable" }, {}) end
	--: is_function(command.set_scripts_executable, {  }, { OfDarcsConvertDarcs2 })
	function command.dont_set_scripts_executable() return made({ "--dont-set-scripts-executable" }, {}) end
	--: is_function(command.dont_set_scripts_executable, {  }, { OfDarcsConvertDarcs2 })
	function command.no_set_scripts_executable() return made({ "--no-set-scripts-executable" }, {}) end
	--: is_function(command.no_set_scripts_executable, {  }, { OfDarcsConvertDarcs2 })
	function command.with_working_dir() return made({ "--with-working-dir" }, {}) end
	--: is_function(command.with_working_dir, {  }, { OfDarcsConvertDarcs2 })
	function command.no_working_dir() return made({ "--no-working-dir" }, {}) end
	--: is_function(command.no_working_dir, {  }, { OfDarcsConvertDarcs2 })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsConvertDarcs2 })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsConvertDarcs2 })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsConvertDarcs2 })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsConvertDarcs2 })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsConvertDarcs2 })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsConvertDarcs2 })
	function command.remote_darcs(value) return made({ "--remote-darcs=" .. words.text(value) }, {  }) end
	--: is_function(command.remote_darcs, { String }, { OfDarcsConvertDarcs2 })
	function command.with_patch_index() return made({ "--with-patch-index" }, {}) end
	--: is_function(command.with_patch_index, {  }, { OfDarcsConvertDarcs2 })
	function command.no_patch_index() return made({ "--no-patch-index" }, {}) end
	--: is_function(command.no_patch_index, {  }, { OfDarcsConvertDarcs2 })
	function command.umask(value) return made({ "--umask=" .. words.text(value) }, {  }) end
	--: is_function(command.umask, { String }, { OfDarcsConvertDarcs2 })
	function command.darcs_3() return made({ "--darcs-3" }, {}) end
	--: is_function(command.darcs_3, {  }, { OfDarcsConvertDarcs2 })
	function command.darcs_2() return made({ "--darcs-2" }, {}) end
	--: is_function(command.darcs_2, {  }, { OfDarcsConvertDarcs2 })
	function command.darcs_1() return made({ "--darcs-1" }, {}) end
	--: is_function(command.darcs_1, {  }, { OfDarcsConvertDarcs2 })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsConvertDarcs2 })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsConvertDarcs2 })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsConvertDarcs2 })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsConvertDarcs2 })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsConvertDarcs2 })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsConvertDarcs2 })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsConvertDarcs2 })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsConvertDarcs2 })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsConvertDarcs2 })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsConvertDarcs2 })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsConvertDarcs2 })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsConvertDarcs2 })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsConvertDarcs2 })
	M.convert_darcs_2 = command
end

--: OfDarcsConvertExport = { is = "darcs convert export", words = List(String), places = List(Place) }
--: extends(OfDarcsConvertExport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs convert export", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsConvertExport })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "convert", "export" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsConvertExport) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsConvertExport })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsConvertExport })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsConvertExport })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsConvertExport })
	function command.read_marks(value) return made({ "--read-marks=" .. value.path }, { value }) end
	--: is_function(command.read_marks, { Place }, { OfDarcsConvertExport })
	function command.write_marks(value) return made({ "--write-marks=" .. value.path }, { value }) end
	--: is_function(command.write_marks, { Place }, { OfDarcsConvertExport })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsConvertExport })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsConvertExport })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsConvertExport })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsConvertExport })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsConvertExport })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsConvertExport })
	function command.remote_darcs(value) return made({ "--remote-darcs=" .. words.text(value) }, {  }) end
	--: is_function(command.remote_darcs, { String }, { OfDarcsConvertExport })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsConvertExport })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsConvertExport })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsConvertExport })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsConvertExport })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsConvertExport })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsConvertExport })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsConvertExport })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsConvertExport })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsConvertExport })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsConvertExport })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsConvertExport })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsConvertExport })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsConvertExport })
	M.convert_export = command
end

--: OfDarcsConvertImport = { is = "darcs convert import", words = List(String), places = List(Place) }
--: extends(OfDarcsConvertImport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs convert import", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsConvertImport })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "convert", "import" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsConvertImport) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsConvertImport })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsConvertImport })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsConvertImport })
	function command.repo_name(value) return made({ "--repo-name=" .. value.path }, { value }) end
	--: is_function(command.repo_name, { Place }, { OfDarcsConvertImport })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsConvertImport })
	function command.set_scripts_executable() return made({ "--set-scripts-executable" }, {}) end
	--: is_function(command.set_scripts_executable, {  }, { OfDarcsConvertImport })
	function command.dont_set_scripts_executable() return made({ "--dont-set-scripts-executable" }, {}) end
	--: is_function(command.dont_set_scripts_executable, {  }, { OfDarcsConvertImport })
	function command.no_set_scripts_executable() return made({ "--no-set-scripts-executable" }, {}) end
	--: is_function(command.no_set_scripts_executable, {  }, { OfDarcsConvertImport })
	function command.darcs_3() return made({ "--darcs-3" }, {}) end
	--: is_function(command.darcs_3, {  }, { OfDarcsConvertImport })
	function command.darcs_2() return made({ "--darcs-2" }, {}) end
	--: is_function(command.darcs_2, {  }, { OfDarcsConvertImport })
	function command.darcs_1() return made({ "--darcs-1" }, {}) end
	--: is_function(command.darcs_1, {  }, { OfDarcsConvertImport })
	function command.with_working_dir() return made({ "--with-working-dir" }, {}) end
	--: is_function(command.with_working_dir, {  }, { OfDarcsConvertImport })
	function command.no_working_dir() return made({ "--no-working-dir" }, {}) end
	--: is_function(command.no_working_dir, {  }, { OfDarcsConvertImport })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsConvertImport })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsConvertImport })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsConvertImport })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsConvertImport })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsConvertImport })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsConvertImport })
	function command.myers() return made({ "--myers" }, {}) end
	--: is_function(command.myers, {  }, { OfDarcsConvertImport })
	function command.patience() return made({ "--patience" }, {}) end
	--: is_function(command.patience, {  }, { OfDarcsConvertImport })
	function command.with_patch_index() return made({ "--with-patch-index" }, {}) end
	--: is_function(command.with_patch_index, {  }, { OfDarcsConvertImport })
	function command.no_patch_index() return made({ "--no-patch-index" }, {}) end
	--: is_function(command.no_patch_index, {  }, { OfDarcsConvertImport })
	function command.umask(value) return made({ "--umask=" .. words.text(value) }, {  }) end
	--: is_function(command.umask, { String }, { OfDarcsConvertImport })
	function command.with_prefs_templates() return made({ "--with-prefs-templates" }, {}) end
	--: is_function(command.with_prefs_templates, {  }, { OfDarcsConvertImport })
	function command.no_prefs_templates() return made({ "--no-prefs-templates" }, {}) end
	--: is_function(command.no_prefs_templates, {  }, { OfDarcsConvertImport })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsConvertImport })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsConvertImport })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsConvertImport })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsConvertImport })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsConvertImport })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsConvertImport })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsConvertImport })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsConvertImport })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsConvertImport })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsConvertImport })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsConvertImport })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsConvertImport })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsConvertImport })
	M.convert_import = command
end

--: OfDarcsDiff = { is = "darcs diff", words = List(String), places = List(Place) }
--: extends(OfDarcsDiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs diff", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsDiff })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "diff" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsDiff) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsDiff })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsDiff })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsDiff })
	function command.match(value) return made({ "--match=" .. words.text(value) }, {  }) end
	--: is_function(command.match, { String }, { OfDarcsDiff })
	function command.patch(value) return made({ "--patch=" .. words.text(value) }, {  }) end
	--: is_function(command.patch, { String }, { OfDarcsDiff })
	function command.hash(value) return made({ "--hash=" .. words.text(value) }, {  }) end
	--: is_function(command.hash, { String }, { OfDarcsDiff })
	function command.to_match(value) return made({ "--to-match=" .. words.text(value) }, {  }) end
	--: is_function(command.to_match, { String }, { OfDarcsDiff })
	function command.to_patch(value) return made({ "--to-patch=" .. words.text(value) }, {  }) end
	--: is_function(command.to_patch, { String }, { OfDarcsDiff })
	function command.to_hash(value) return made({ "--to-hash=" .. words.text(value) }, {  }) end
	--: is_function(command.to_hash, { String }, { OfDarcsDiff })
	function command.to_tag(value) return made({ "--to-tag=" .. words.text(value) }, {  }) end
	--: is_function(command.to_tag, { String }, { OfDarcsDiff })
	function command.from_match(value) return made({ "--from-match=" .. words.text(value) }, {  }) end
	--: is_function(command.from_match, { String }, { OfDarcsDiff })
	function command.from_patch(value) return made({ "--from-patch=" .. words.text(value) }, {  }) end
	--: is_function(command.from_patch, { String }, { OfDarcsDiff })
	function command.from_hash(value) return made({ "--from-hash=" .. words.text(value) }, {  }) end
	--: is_function(command.from_hash, { String }, { OfDarcsDiff })
	function command.from_tag(value) return made({ "--from-tag=" .. words.text(value) }, {  }) end
	--: is_function(command.from_tag, { String }, { OfDarcsDiff })
	function command.last(value) return made({ "--last=" .. words.number(value) }, {  }) end
	--: is_function(command.last, { Number }, { OfDarcsDiff })
	function command.index(value) return made({ "--index=" .. words.text(value) }, {  }) end
	--: is_function(command.index, { String }, { OfDarcsDiff })
	function command.diff_command(value) return made({ "--diff-command=" .. words.text(value) }, {  }) end
	--: is_function(command.diff_command, { String }, { OfDarcsDiff })
	function command.diff_opts(value) return made({ "--diff-opts=" .. words.text(value) }, {  }) end
	--: is_function(command.diff_opts, { String }, { OfDarcsDiff })
	function command.unified() return made({ "--unified" }, {}) end
	--: is_function(command.unified, {  }, { OfDarcsDiff })
	function command.no_unified() return made({ "--no-unified" }, {}) end
	--: is_function(command.no_unified, {  }, { OfDarcsDiff })
	function command.dont_look_for_adds() return made({ "--dont-look-for-adds" }, {}) end
	--: is_function(command.dont_look_for_adds, {  }, { OfDarcsDiff })
	function command.no_look_for_adds() return made({ "--no-look-for-adds" }, {}) end
	--: is_function(command.no_look_for_adds, {  }, { OfDarcsDiff })
	function command.look_for_adds() return made({ "--look-for-adds" }, {}) end
	--: is_function(command.look_for_adds, {  }, { OfDarcsDiff })
	function command.boring() return made({ "--boring" }, {}) end
	--: is_function(command.boring, {  }, { OfDarcsDiff })
	function command.look_for_moves() return made({ "--look-for-moves" }, {}) end
	--: is_function(command.look_for_moves, {  }, { OfDarcsDiff })
	function command.dont_look_for_moves() return made({ "--dont-look-for-moves" }, {}) end
	--: is_function(command.dont_look_for_moves, {  }, { OfDarcsDiff })
	function command.no_look_for_moves() return made({ "--no-look-for-moves" }, {}) end
	--: is_function(command.no_look_for_moves, {  }, { OfDarcsDiff })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsDiff })
	function command.store_in_memory() return made({ "--store-in-memory" }, {}) end
	--: is_function(command.store_in_memory, {  }, { OfDarcsDiff })
	function command.no_store_in_memory() return made({ "--no-store-in-memory" }, {}) end
	--: is_function(command.no_store_in_memory, {  }, { OfDarcsDiff })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsDiff })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsDiff })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsDiff })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsDiff })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsDiff })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsDiff })
	function command.pause_for_gui() return made({ "--pause-for-gui" }, {}) end
	--: is_function(command.pause_for_gui, {  }, { OfDarcsDiff })
	function command.no_pause_for_gui() return made({ "--no-pause-for-gui" }, {}) end
	--: is_function(command.no_pause_for_gui, {  }, { OfDarcsDiff })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsDiff })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsDiff })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsDiff })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsDiff })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsDiff })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsDiff })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsDiff })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsDiff })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsDiff })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsDiff })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsDiff })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsDiff })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsDiff })
	M.diff = command
end

--: OfDarcsDist = { is = "darcs dist", words = List(String), places = List(Place) }
--: extends(OfDarcsDist, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs dist", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsDist })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "dist" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsDist) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsDist })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsDist })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsDist })
	function command.dist_name(value) return made({ "--dist-name=" .. words.text(value) }, {  }) end
	--: is_function(command.dist_name, { String }, { OfDarcsDist })
	function command.zip() return made({ "--zip" }, {}) end
	--: is_function(command.zip, {  }, { OfDarcsDist })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsDist })
	function command.match(value) return made({ "--match=" .. words.text(value) }, {  }) end
	--: is_function(command.match, { String }, { OfDarcsDist })
	function command.patch(value) return made({ "--patch=" .. words.text(value) }, {  }) end
	--: is_function(command.patch, { String }, { OfDarcsDist })
	function command.hash(value) return made({ "--hash=" .. words.text(value) }, {  }) end
	--: is_function(command.hash, { String }, { OfDarcsDist })
	function command.tag(value) return made({ "--tag=" .. words.text(value) }, {  }) end
	--: is_function(command.tag, { String }, { OfDarcsDist })
	function command.index(value) return made({ "--index=" .. words.number(value) }, {  }) end
	--: is_function(command.index, { Number }, { OfDarcsDist })
	function command.set_scripts_executable() return made({ "--set-scripts-executable" }, {}) end
	--: is_function(command.set_scripts_executable, {  }, { OfDarcsDist })
	function command.dont_set_scripts_executable() return made({ "--dont-set-scripts-executable" }, {}) end
	--: is_function(command.dont_set_scripts_executable, {  }, { OfDarcsDist })
	function command.no_set_scripts_executable() return made({ "--no-set-scripts-executable" }, {}) end
	--: is_function(command.no_set_scripts_executable, {  }, { OfDarcsDist })
	function command.store_in_memory() return made({ "--store-in-memory" }, {}) end
	--: is_function(command.store_in_memory, {  }, { OfDarcsDist })
	function command.no_store_in_memory() return made({ "--no-store-in-memory" }, {}) end
	--: is_function(command.no_store_in_memory, {  }, { OfDarcsDist })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsDist })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsDist })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsDist })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsDist })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsDist })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsDist })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsDist })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsDist })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsDist })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsDist })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsDist })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsDist })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsDist })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsDist })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsDist })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsDist })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsDist })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsDist })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsDist })
	M.dist = command
end

--: OfDarcsFetch = { is = "darcs fetch", words = List(String), places = List(Place) }
--: extends(OfDarcsFetch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs fetch", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsFetch })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "fetch" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsFetch) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsFetch })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsFetch })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsFetch })
	function command.matches(value) return made({ "--matches=" .. words.text(value) }, {  }) end
	--: is_function(command.matches, { String }, { OfDarcsFetch })
	function command.patches(value) return made({ "--patches=" .. words.text(value) }, {  }) end
	--: is_function(command.patches, { String }, { OfDarcsFetch })
	function command.tags(value) return made({ "--tags=" .. words.text(value) }, {  }) end
	--: is_function(command.tags, { String }, { OfDarcsFetch })
	function command.hash(value) return made({ "--hash=" .. words.text(value) }, {  }) end
	--: is_function(command.hash, { String }, { OfDarcsFetch })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfDarcsFetch })
	function command.no_interactive() return made({ "--no-interactive" }, {}) end
	--: is_function(command.no_interactive, {  }, { OfDarcsFetch })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfDarcsFetch })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfDarcsFetch })
	function command.summary() return made({ "--summary" }, {}) end
	--: is_function(command.summary, {  }, { OfDarcsFetch })
	function command.no_summary() return made({ "--no-summary" }, {}) end
	--: is_function(command.no_summary, {  }, { OfDarcsFetch })
	function command.no_deps() return made({ "--no-deps" }, {}) end
	--: is_function(command.no_deps, {  }, { OfDarcsFetch })
	function command.auto_deps() return made({ "--auto-deps" }, {}) end
	--: is_function(command.auto_deps, {  }, { OfDarcsFetch })
	function command.dont_prompt_for_dependencies() return made({ "--dont-prompt-for-dependencies" }, {}) end
	--: is_function(command.dont_prompt_for_dependencies, {  }, { OfDarcsFetch })
	function command.prompt_deps() return made({ "--prompt-deps" }, {}) end
	--: is_function(command.prompt_deps, {  }, { OfDarcsFetch })
	function command.prompt_for_dependencies() return made({ "--prompt-for-dependencies" }, {}) end
	--: is_function(command.prompt_for_dependencies, {  }, { OfDarcsFetch })
	function command.set_default() return made({ "--set-default" }, {}) end
	--: is_function(command.set_default, {  }, { OfDarcsFetch })
	function command.no_set_default() return made({ "--no-set-default" }, {}) end
	--: is_function(command.no_set_default, {  }, { OfDarcsFetch })
	function command.inherit_default() return made({ "--inherit-default" }, {}) end
	--: is_function(command.inherit_default, {  }, { OfDarcsFetch })
	function command.no_inherit_default() return made({ "--no-inherit-default" }, {}) end
	--: is_function(command.no_inherit_default, {  }, { OfDarcsFetch })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsFetch })
	function command.output(value) return made({ "--output=" .. value.path }, { value }) end
	--: is_function(command.output, { Place }, { OfDarcsFetch })
	function command.output_auto_name(value) if value then return made({ "--output-auto-name=" .. value.path }, { value }) end return made({ "--output-auto-name" }, {}) end
	--: is_function(command.output_auto_name, { Optional(Place) }, { OfDarcsFetch })
	function command.ignore_unrelated_repos() return made({ "--ignore-unrelated-repos" }, {}) end
	--: is_function(command.ignore_unrelated_repos, {  }, { OfDarcsFetch })
	function command.myers() return made({ "--myers" }, {}) end
	--: is_function(command.myers, {  }, { OfDarcsFetch })
	function command.patience() return made({ "--patience" }, {}) end
	--: is_function(command.patience, {  }, { OfDarcsFetch })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsFetch })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsFetch })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsFetch })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsFetch })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsFetch })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsFetch })
	function command.intersection() return made({ "--intersection" }, {}) end
	--: is_function(command.intersection, {  }, { OfDarcsFetch })
	function command.union() return made({ "--union" }, {}) end
	--: is_function(command.union, {  }, { OfDarcsFetch })
	function command.complement() return made({ "--complement" }, {}) end
	--: is_function(command.complement, {  }, { OfDarcsFetch })
	function command.remote_darcs(value) return made({ "--remote-darcs=" .. words.text(value) }, {  }) end
	--: is_function(command.remote_darcs, { String }, { OfDarcsFetch })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsFetch })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsFetch })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsFetch })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsFetch })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsFetch })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsFetch })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsFetch })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsFetch })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsFetch })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsFetch })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsFetch })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsFetch })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsFetch })
	M.fetch = command
end

--: OfDarcsInitialize = { is = "darcs initialize", words = List(String), places = List(Place) }
--: extends(OfDarcsInitialize, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs initialize", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsInitialize })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "initialize" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsInitialize) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsInitialize })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsInitialize })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsInitialize })
	function command.darcs_3() return made({ "--darcs-3" }, {}) end
	--: is_function(command.darcs_3, {  }, { OfDarcsInitialize })
	function command.darcs_2() return made({ "--darcs-2" }, {}) end
	--: is_function(command.darcs_2, {  }, { OfDarcsInitialize })
	function command.darcs_1() return made({ "--darcs-1" }, {}) end
	--: is_function(command.darcs_1, {  }, { OfDarcsInitialize })
	function command.with_working_dir() return made({ "--with-working-dir" }, {}) end
	--: is_function(command.with_working_dir, {  }, { OfDarcsInitialize })
	function command.no_working_dir() return made({ "--no-working-dir" }, {}) end
	--: is_function(command.no_working_dir, {  }, { OfDarcsInitialize })
	function command.repo_name(value) return made({ "--repo-name=" .. value.path }, { value }) end
	--: is_function(command.repo_name, { Place }, { OfDarcsInitialize })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsInitialize })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsInitialize })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsInitialize })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsInitialize })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsInitialize })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsInitialize })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsInitialize })
	function command.with_patch_index() return made({ "--with-patch-index" }, {}) end
	--: is_function(command.with_patch_index, {  }, { OfDarcsInitialize })
	function command.no_patch_index() return made({ "--no-patch-index" }, {}) end
	--: is_function(command.no_patch_index, {  }, { OfDarcsInitialize })
	function command.hashed() return made({ "--hashed" }, {}) end
	--: is_function(command.hashed, {  }, { OfDarcsInitialize })
	function command.umask(value) return made({ "--umask=" .. words.text(value) }, {  }) end
	--: is_function(command.umask, { String }, { OfDarcsInitialize })
	function command.with_prefs_templates() return made({ "--with-prefs-templates" }, {}) end
	--: is_function(command.with_prefs_templates, {  }, { OfDarcsInitialize })
	function command.no_prefs_templates() return made({ "--no-prefs-templates" }, {}) end
	--: is_function(command.no_prefs_templates, {  }, { OfDarcsInitialize })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsInitialize })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsInitialize })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsInitialize })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsInitialize })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsInitialize })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsInitialize })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsInitialize })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsInitialize })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsInitialize })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsInitialize })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsInitialize })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsInitialize })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsInitialize })
	M.initialize = command
end

--: OfDarcsLog = { is = "darcs log", words = List(String), places = List(Place) }
--: extends(OfDarcsLog, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs log", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsLog })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "log" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsLog) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsLog })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsLog })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsLog })
	function command.to_match(value) return made({ "--to-match=" .. words.text(value) }, {  }) end
	--: is_function(command.to_match, { String }, { OfDarcsLog })
	function command.to_patch(value) return made({ "--to-patch=" .. words.text(value) }, {  }) end
	--: is_function(command.to_patch, { String }, { OfDarcsLog })
	function command.to_hash(value) return made({ "--to-hash=" .. words.text(value) }, {  }) end
	--: is_function(command.to_hash, { String }, { OfDarcsLog })
	function command.to_tag(value) return made({ "--to-tag=" .. words.text(value) }, {  }) end
	--: is_function(command.to_tag, { String }, { OfDarcsLog })
	function command.from_match(value) return made({ "--from-match=" .. words.text(value) }, {  }) end
	--: is_function(command.from_match, { String }, { OfDarcsLog })
	function command.from_patch(value) return made({ "--from-patch=" .. words.text(value) }, {  }) end
	--: is_function(command.from_patch, { String }, { OfDarcsLog })
	function command.from_hash(value) return made({ "--from-hash=" .. words.text(value) }, {  }) end
	--: is_function(command.from_hash, { String }, { OfDarcsLog })
	function command.from_tag(value) return made({ "--from-tag=" .. words.text(value) }, {  }) end
	--: is_function(command.from_tag, { String }, { OfDarcsLog })
	function command.last(value) return made({ "--last=" .. words.number(value) }, {  }) end
	--: is_function(command.last, { Number }, { OfDarcsLog })
	function command.index(value) return made({ "--index=" .. words.text(value) }, {  }) end
	--: is_function(command.index, { String }, { OfDarcsLog })
	function command.matches(value) return made({ "--matches=" .. words.text(value) }, {  }) end
	--: is_function(command.matches, { String }, { OfDarcsLog })
	function command.patches(value) return made({ "--patches=" .. words.text(value) }, {  }) end
	--: is_function(command.patches, { String }, { OfDarcsLog })
	function command.tags(value) return made({ "--tags=" .. words.text(value) }, {  }) end
	--: is_function(command.tags, { String }, { OfDarcsLog })
	function command.hash(value) return made({ "--hash=" .. words.text(value) }, {  }) end
	--: is_function(command.hash, { String }, { OfDarcsLog })
	function command.max_count(value) return made({ "--max-count=" .. words.number(value) }, {  }) end
	--: is_function(command.max_count, { Number }, { OfDarcsLog })
	function command.only_to_files() return made({ "--only-to-files" }, {}) end
	--: is_function(command.only_to_files, {  }, { OfDarcsLog })
	function command.no_only_to_files() return made({ "--no-only-to-files" }, {}) end
	--: is_function(command.no_only_to_files, {  }, { OfDarcsLog })
	function command.context() return made({ "--context" }, {}) end
	--: is_function(command.context, {  }, { OfDarcsLog })
	function command.xml_output() return made({ "--xml-output" }, {}) end
	--: is_function(command.xml_output, {  }, { OfDarcsLog })
	function command.human_readable() return made({ "--human-readable" }, {}) end
	--: is_function(command.human_readable, {  }, { OfDarcsLog })
	function command.machine_readable() return made({ "--machine-readable" }, {}) end
	--: is_function(command.machine_readable, {  }, { OfDarcsLog })
	function command.number() return made({ "--number" }, {}) end
	--: is_function(command.number, {  }, { OfDarcsLog })
	function command.count() return made({ "--count" }, {}) end
	--: is_function(command.count, {  }, { OfDarcsLog })
	function command.summary() return made({ "--summary" }, {}) end
	--: is_function(command.summary, {  }, { OfDarcsLog })
	function command.no_summary() return made({ "--no-summary" }, {}) end
	--: is_function(command.no_summary, {  }, { OfDarcsLog })
	function command.reverse() return made({ "--reverse" }, {}) end
	--: is_function(command.reverse, {  }, { OfDarcsLog })
	function command.no_reverse() return made({ "--no-reverse" }, {}) end
	--: is_function(command.no_reverse, {  }, { OfDarcsLog })
	function command.repo(value) return made({ "--repo=" .. words.text(value) }, {  }) end
	--: is_function(command.repo, { String }, { OfDarcsLog })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsLog })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfDarcsLog })
	function command.no_interactive() return made({ "--no-interactive" }, {}) end
	--: is_function(command.no_interactive, {  }, { OfDarcsLog })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfDarcsLog })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsLog })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsLog })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsLog })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsLog })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsLog })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsLog })
	function command.remote_darcs(value) return made({ "--remote-darcs=" .. words.text(value) }, {  }) end
	--: is_function(command.remote_darcs, { String }, { OfDarcsLog })
	function command.with_patch_index() return made({ "--with-patch-index" }, {}) end
	--: is_function(command.with_patch_index, {  }, { OfDarcsLog })
	function command.no_patch_index() return made({ "--no-patch-index" }, {}) end
	--: is_function(command.no_patch_index, {  }, { OfDarcsLog })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsLog })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsLog })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsLog })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsLog })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsLog })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsLog })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsLog })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsLog })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsLog })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsLog })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsLog })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsLog })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsLog })
	M.log = command
end

--: OfDarcsMarkConflicts = { is = "darcs mark-conflicts", words = List(String), places = List(Place) }
--: extends(OfDarcsMarkConflicts, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs mark-conflicts", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsMarkConflicts })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "mark-conflicts" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsMarkConflicts) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsMarkConflicts })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsMarkConflicts })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsMarkConflicts })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsMarkConflicts })
	function command.myers() return made({ "--myers" }, {}) end
	--: is_function(command.myers, {  }, { OfDarcsMarkConflicts })
	function command.patience() return made({ "--patience" }, {}) end
	--: is_function(command.patience, {  }, { OfDarcsMarkConflicts })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfDarcsMarkConflicts })
	function command.xml_output() return made({ "--xml-output" }, {}) end
	--: is_function(command.xml_output, {  }, { OfDarcsMarkConflicts })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsMarkConflicts })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsMarkConflicts })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsMarkConflicts })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsMarkConflicts })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsMarkConflicts })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsMarkConflicts })
	function command.umask(value) return made({ "--umask=" .. words.text(value) }, {  }) end
	--: is_function(command.umask, { String }, { OfDarcsMarkConflicts })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsMarkConflicts })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsMarkConflicts })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsMarkConflicts })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsMarkConflicts })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsMarkConflicts })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsMarkConflicts })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsMarkConflicts })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsMarkConflicts })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsMarkConflicts })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsMarkConflicts })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsMarkConflicts })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsMarkConflicts })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsMarkConflicts })
	M.mark_conflicts = command
end

--: OfDarcsMove = { is = "darcs move", words = List(String), places = List(Place) }
--: extends(OfDarcsMove, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs move", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsMove })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "move" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsMove) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsMove })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsMove })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsMove })
	function command.case_ok() return made({ "--case-ok" }, {}) end
	--: is_function(command.case_ok, {  }, { OfDarcsMove })
	function command.no_case_ok() return made({ "--no-case-ok" }, {}) end
	--: is_function(command.no_case_ok, {  }, { OfDarcsMove })
	function command.reserved_ok() return made({ "--reserved-ok" }, {}) end
	--: is_function(command.reserved_ok, {  }, { OfDarcsMove })
	function command.no_reserved_ok() return made({ "--no-reserved-ok" }, {}) end
	--: is_function(command.no_reserved_ok, {  }, { OfDarcsMove })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsMove })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsMove })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsMove })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsMove })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsMove })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsMove })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsMove })
	function command.umask(value) return made({ "--umask=" .. words.text(value) }, {  }) end
	--: is_function(command.umask, { String }, { OfDarcsMove })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsMove })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsMove })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsMove })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsMove })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsMove })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsMove })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsMove })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsMove })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsMove })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsMove })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsMove })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsMove })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsMove })
	M.move = command
end

--: OfDarcsObliterate = { is = "darcs obliterate", words = List(String), places = List(Place) }
--: extends(OfDarcsObliterate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs obliterate", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsObliterate })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "obliterate" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsObliterate) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsObliterate })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsObliterate })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsObliterate })
	function command.not_in_remote(value) if value then return made({ "--not-in-remote=" .. words.text(value) }, {  }) end return made({ "--not-in-remote" }, {}) end
	--: is_function(command.not_in_remote, { Optional(String) }, { OfDarcsObliterate })
	function command.from_match(value) return made({ "--from-match=" .. words.text(value) }, {  }) end
	--: is_function(command.from_match, { String }, { OfDarcsObliterate })
	function command.from_patch(value) return made({ "--from-patch=" .. words.text(value) }, {  }) end
	--: is_function(command.from_patch, { String }, { OfDarcsObliterate })
	function command.from_hash(value) return made({ "--from-hash=" .. words.text(value) }, {  }) end
	--: is_function(command.from_hash, { String }, { OfDarcsObliterate })
	function command.from_tag(value) return made({ "--from-tag=" .. words.text(value) }, {  }) end
	--: is_function(command.from_tag, { String }, { OfDarcsObliterate })
	function command.last(value) return made({ "--last=" .. words.number(value) }, {  }) end
	--: is_function(command.last, { Number }, { OfDarcsObliterate })
	function command.matches(value) return made({ "--matches=" .. words.text(value) }, {  }) end
	--: is_function(command.matches, { String }, { OfDarcsObliterate })
	function command.patches(value) return made({ "--patches=" .. words.text(value) }, {  }) end
	--: is_function(command.patches, { String }, { OfDarcsObliterate })
	function command.tags(value) return made({ "--tags=" .. words.text(value) }, {  }) end
	--: is_function(command.tags, { String }, { OfDarcsObliterate })
	function command.hash(value) return made({ "--hash=" .. words.text(value) }, {  }) end
	--: is_function(command.hash, { String }, { OfDarcsObliterate })
	function command.no_deps() return made({ "--no-deps" }, {}) end
	--: is_function(command.no_deps, {  }, { OfDarcsObliterate })
	function command.auto_deps() return made({ "--auto-deps" }, {}) end
	--: is_function(command.auto_deps, {  }, { OfDarcsObliterate })
	function command.dont_prompt_for_dependencies() return made({ "--dont-prompt-for-dependencies" }, {}) end
	--: is_function(command.dont_prompt_for_dependencies, {  }, { OfDarcsObliterate })
	function command.prompt_deps() return made({ "--prompt-deps" }, {}) end
	--: is_function(command.prompt_deps, {  }, { OfDarcsObliterate })
	function command.prompt_for_dependencies() return made({ "--prompt-for-dependencies" }, {}) end
	--: is_function(command.prompt_for_dependencies, {  }, { OfDarcsObliterate })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfDarcsObliterate })
	function command.no_interactive() return made({ "--no-interactive" }, {}) end
	--: is_function(command.no_interactive, {  }, { OfDarcsObliterate })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfDarcsObliterate })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsObliterate })
	function command.summary() return made({ "--summary" }, {}) end
	--: is_function(command.summary, {  }, { OfDarcsObliterate })
	function command.no_summary() return made({ "--no-summary" }, {}) end
	--: is_function(command.no_summary, {  }, { OfDarcsObliterate })
	function command.output(value) return made({ "--output=" .. value.path }, { value }) end
	--: is_function(command.output, { Place }, { OfDarcsObliterate })
	function command.output_auto_name(value) if value then return made({ "--output-auto-name=" .. value.path }, { value }) end return made({ "--output-auto-name" }, {}) end
	--: is_function(command.output_auto_name, { Optional(Place) }, { OfDarcsObliterate })
	function command.minimize() return made({ "--minimize" }, {}) end
	--: is_function(command.minimize, {  }, { OfDarcsObliterate })
	function command.no_minimize() return made({ "--no-minimize" }, {}) end
	--: is_function(command.no_minimize, {  }, { OfDarcsObliterate })
	function command.myers() return made({ "--myers" }, {}) end
	--: is_function(command.myers, {  }, { OfDarcsObliterate })
	function command.patience() return made({ "--patience" }, {}) end
	--: is_function(command.patience, {  }, { OfDarcsObliterate })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfDarcsObliterate })
	function command.xml_output() return made({ "--xml-output" }, {}) end
	--: is_function(command.xml_output, {  }, { OfDarcsObliterate })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsObliterate })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsObliterate })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsObliterate })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsObliterate })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsObliterate })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsObliterate })
	function command.umask(value) return made({ "--umask=" .. words.text(value) }, {  }) end
	--: is_function(command.umask, { String }, { OfDarcsObliterate })
	function command.reverse() return made({ "--reverse" }, {}) end
	--: is_function(command.reverse, {  }, { OfDarcsObliterate })
	function command.no_reverse() return made({ "--no-reverse" }, {}) end
	--: is_function(command.no_reverse, {  }, { OfDarcsObliterate })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsObliterate })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsObliterate })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsObliterate })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsObliterate })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsObliterate })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsObliterate })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsObliterate })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsObliterate })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsObliterate })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsObliterate })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsObliterate })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsObliterate })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsObliterate })
	M.obliterate = command
end

--: OfDarcsOptimize = { is = "darcs optimize", words = List(String), places = List(Place) }
--: extends(OfDarcsOptimize, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs optimize", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsOptimize })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "optimize" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsOptimize) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsOptimize })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsOptimize })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsOptimize })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsOptimize })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsOptimize })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsOptimize })
	M.optimize = command
end

--: OfDarcsOptimizeCache = { is = "darcs optimize cache", words = List(String), places = List(Place) }
--: extends(OfDarcsOptimizeCache, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs optimize cache", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsOptimizeCache })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "optimize", "cache" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsOptimizeCache) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsOptimizeCache })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsOptimizeCache })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsOptimizeCache })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsOptimizeCache })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsOptimizeCache })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsOptimizeCache })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsOptimizeCache })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsOptimizeCache })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsOptimizeCache })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsOptimizeCache })
	function command.umask(value) return made({ "--umask=" .. words.text(value) }, {  }) end
	--: is_function(command.umask, { String }, { OfDarcsOptimizeCache })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsOptimizeCache })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsOptimizeCache })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsOptimizeCache })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsOptimizeCache })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsOptimizeCache })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsOptimizeCache })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsOptimizeCache })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsOptimizeCache })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsOptimizeCache })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsOptimizeCache })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsOptimizeCache })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsOptimizeCache })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsOptimizeCache })
	M.optimize_cache = command
end

--: OfDarcsOptimizeClean = { is = "darcs optimize clean", words = List(String), places = List(Place) }
--: extends(OfDarcsOptimizeClean, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs optimize clean", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsOptimizeClean })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "optimize", "clean" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsOptimizeClean) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsOptimizeClean })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsOptimizeClean })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsOptimizeClean })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsOptimizeClean })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsOptimizeClean })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsOptimizeClean })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsOptimizeClean })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsOptimizeClean })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsOptimizeClean })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsOptimizeClean })
	function command.umask(value) return made({ "--umask=" .. words.text(value) }, {  }) end
	--: is_function(command.umask, { String }, { OfDarcsOptimizeClean })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsOptimizeClean })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsOptimizeClean })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsOptimizeClean })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsOptimizeClean })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsOptimizeClean })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsOptimizeClean })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsOptimizeClean })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsOptimizeClean })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsOptimizeClean })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsOptimizeClean })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsOptimizeClean })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsOptimizeClean })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsOptimizeClean })
	M.optimize_clean = command
end

--: OfDarcsOptimizeCompress = { is = "darcs optimize compress", words = List(String), places = List(Place) }
--: extends(OfDarcsOptimizeCompress, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs optimize compress", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsOptimizeCompress })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "optimize", "compress" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsOptimizeCompress) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsOptimizeCompress })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsOptimizeCompress })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsOptimizeCompress })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsOptimizeCompress })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsOptimizeCompress })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsOptimizeCompress })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsOptimizeCompress })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsOptimizeCompress })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsOptimizeCompress })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsOptimizeCompress })
	function command.umask(value) return made({ "--umask=" .. words.text(value) }, {  }) end
	--: is_function(command.umask, { String }, { OfDarcsOptimizeCompress })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsOptimizeCompress })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsOptimizeCompress })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsOptimizeCompress })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsOptimizeCompress })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsOptimizeCompress })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsOptimizeCompress })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsOptimizeCompress })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsOptimizeCompress })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsOptimizeCompress })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsOptimizeCompress })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsOptimizeCompress })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsOptimizeCompress })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsOptimizeCompress })
	M.optimize_compress = command
end

--: OfDarcsOptimizeDisablePatchIndex = { is = "darcs optimize disable-patch-index", words = List(String), places = List(Place) }
--: extends(OfDarcsOptimizeDisablePatchIndex, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs optimize disable-patch-index", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsOptimizeDisablePatchIndex })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "optimize", "disable-patch-index" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsOptimizeDisablePatchIndex) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsOptimizeDisablePatchIndex })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsOptimizeDisablePatchIndex })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsOptimizeDisablePatchIndex })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsOptimizeDisablePatchIndex })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsOptimizeDisablePatchIndex })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsOptimizeDisablePatchIndex })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsOptimizeDisablePatchIndex })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsOptimizeDisablePatchIndex })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsOptimizeDisablePatchIndex })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsOptimizeDisablePatchIndex })
	function command.umask(value) return made({ "--umask=" .. words.text(value) }, {  }) end
	--: is_function(command.umask, { String }, { OfDarcsOptimizeDisablePatchIndex })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsOptimizeDisablePatchIndex })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsOptimizeDisablePatchIndex })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsOptimizeDisablePatchIndex })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsOptimizeDisablePatchIndex })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsOptimizeDisablePatchIndex })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsOptimizeDisablePatchIndex })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsOptimizeDisablePatchIndex })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsOptimizeDisablePatchIndex })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsOptimizeDisablePatchIndex })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsOptimizeDisablePatchIndex })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsOptimizeDisablePatchIndex })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsOptimizeDisablePatchIndex })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsOptimizeDisablePatchIndex })
	M.optimize_disable_patch_index = command
end

--: OfDarcsOptimizeEnablePatchIndex = { is = "darcs optimize enable-patch-index", words = List(String), places = List(Place) }
--: extends(OfDarcsOptimizeEnablePatchIndex, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs optimize enable-patch-index", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsOptimizeEnablePatchIndex })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "optimize", "enable-patch-index" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsOptimizeEnablePatchIndex) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsOptimizeEnablePatchIndex })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsOptimizeEnablePatchIndex })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsOptimizeEnablePatchIndex })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsOptimizeEnablePatchIndex })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsOptimizeEnablePatchIndex })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsOptimizeEnablePatchIndex })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsOptimizeEnablePatchIndex })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsOptimizeEnablePatchIndex })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsOptimizeEnablePatchIndex })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsOptimizeEnablePatchIndex })
	function command.umask(value) return made({ "--umask=" .. words.text(value) }, {  }) end
	--: is_function(command.umask, { String }, { OfDarcsOptimizeEnablePatchIndex })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsOptimizeEnablePatchIndex })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsOptimizeEnablePatchIndex })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsOptimizeEnablePatchIndex })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsOptimizeEnablePatchIndex })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsOptimizeEnablePatchIndex })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsOptimizeEnablePatchIndex })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsOptimizeEnablePatchIndex })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsOptimizeEnablePatchIndex })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsOptimizeEnablePatchIndex })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsOptimizeEnablePatchIndex })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsOptimizeEnablePatchIndex })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsOptimizeEnablePatchIndex })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsOptimizeEnablePatchIndex })
	M.optimize_enable_patch_index = command
end

--: OfDarcsOptimizeHttp = { is = "darcs optimize http", words = List(String), places = List(Place) }
--: extends(OfDarcsOptimizeHttp, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs optimize http", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsOptimizeHttp })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "optimize", "http" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsOptimizeHttp) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsOptimizeHttp })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsOptimizeHttp })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsOptimizeHttp })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsOptimizeHttp })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsOptimizeHttp })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsOptimizeHttp })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsOptimizeHttp })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsOptimizeHttp })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsOptimizeHttp })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsOptimizeHttp })
	function command.umask(value) return made({ "--umask=" .. words.text(value) }, {  }) end
	--: is_function(command.umask, { String }, { OfDarcsOptimizeHttp })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsOptimizeHttp })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsOptimizeHttp })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsOptimizeHttp })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsOptimizeHttp })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsOptimizeHttp })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsOptimizeHttp })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsOptimizeHttp })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsOptimizeHttp })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsOptimizeHttp })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsOptimizeHttp })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsOptimizeHttp })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsOptimizeHttp })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsOptimizeHttp })
	M.optimize_http = command
end

--: OfDarcsOptimizeRelink = { is = "darcs optimize relink", words = List(String), places = List(Place) }
--: extends(OfDarcsOptimizeRelink, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs optimize relink", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsOptimizeRelink })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "optimize", "relink" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsOptimizeRelink) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsOptimizeRelink })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsOptimizeRelink })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsOptimizeRelink })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsOptimizeRelink })
	function command.sibling(value) return made({ "--sibling=" .. value.path }, { value }) end
	--: is_function(command.sibling, { Place }, { OfDarcsOptimizeRelink })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsOptimizeRelink })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsOptimizeRelink })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsOptimizeRelink })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsOptimizeRelink })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsOptimizeRelink })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsOptimizeRelink })
	function command.umask(value) return made({ "--umask=" .. words.text(value) }, {  }) end
	--: is_function(command.umask, { String }, { OfDarcsOptimizeRelink })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsOptimizeRelink })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsOptimizeRelink })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsOptimizeRelink })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsOptimizeRelink })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsOptimizeRelink })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsOptimizeRelink })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsOptimizeRelink })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsOptimizeRelink })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsOptimizeRelink })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsOptimizeRelink })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsOptimizeRelink })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsOptimizeRelink })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsOptimizeRelink })
	M.optimize_relink = command
end

--: OfDarcsOptimizeReorder = { is = "darcs optimize reorder", words = List(String), places = List(Place) }
--: extends(OfDarcsOptimizeReorder, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs optimize reorder", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsOptimizeReorder })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "optimize", "reorder" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsOptimizeReorder) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsOptimizeReorder })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsOptimizeReorder })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsOptimizeReorder })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsOptimizeReorder })
	function command.deep() return made({ "--deep" }, {}) end
	--: is_function(command.deep, {  }, { OfDarcsOptimizeReorder })
	function command.shallow() return made({ "--shallow" }, {}) end
	--: is_function(command.shallow, {  }, { OfDarcsOptimizeReorder })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsOptimizeReorder })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsOptimizeReorder })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsOptimizeReorder })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsOptimizeReorder })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsOptimizeReorder })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsOptimizeReorder })
	function command.umask(value) return made({ "--umask=" .. words.text(value) }, {  }) end
	--: is_function(command.umask, { String }, { OfDarcsOptimizeReorder })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsOptimizeReorder })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsOptimizeReorder })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsOptimizeReorder })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsOptimizeReorder })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsOptimizeReorder })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsOptimizeReorder })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsOptimizeReorder })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsOptimizeReorder })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsOptimizeReorder })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsOptimizeReorder })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsOptimizeReorder })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsOptimizeReorder })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsOptimizeReorder })
	M.optimize_reorder = command
end

--: OfDarcsOptimizeUncompress = { is = "darcs optimize uncompress", words = List(String), places = List(Place) }
--: extends(OfDarcsOptimizeUncompress, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs optimize uncompress", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsOptimizeUncompress })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "optimize", "uncompress" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsOptimizeUncompress) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsOptimizeUncompress })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsOptimizeUncompress })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsOptimizeUncompress })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsOptimizeUncompress })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsOptimizeUncompress })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsOptimizeUncompress })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsOptimizeUncompress })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsOptimizeUncompress })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsOptimizeUncompress })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsOptimizeUncompress })
	function command.umask(value) return made({ "--umask=" .. words.text(value) }, {  }) end
	--: is_function(command.umask, { String }, { OfDarcsOptimizeUncompress })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsOptimizeUncompress })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsOptimizeUncompress })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsOptimizeUncompress })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsOptimizeUncompress })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsOptimizeUncompress })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsOptimizeUncompress })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsOptimizeUncompress })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsOptimizeUncompress })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsOptimizeUncompress })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsOptimizeUncompress })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsOptimizeUncompress })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsOptimizeUncompress })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsOptimizeUncompress })
	M.optimize_uncompress = command
end

--: OfDarcsOptimizeUpgrade = { is = "darcs optimize upgrade", words = List(String), places = List(Place) }
--: extends(OfDarcsOptimizeUpgrade, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs optimize upgrade", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsOptimizeUpgrade })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "optimize", "upgrade" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsOptimizeUpgrade) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsOptimizeUpgrade })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsOptimizeUpgrade })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsOptimizeUpgrade })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsOptimizeUpgrade })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsOptimizeUpgrade })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsOptimizeUpgrade })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsOptimizeUpgrade })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsOptimizeUpgrade })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsOptimizeUpgrade })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsOptimizeUpgrade })
	function command.umask(value) return made({ "--umask=" .. words.text(value) }, {  }) end
	--: is_function(command.umask, { String }, { OfDarcsOptimizeUpgrade })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsOptimizeUpgrade })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsOptimizeUpgrade })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsOptimizeUpgrade })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsOptimizeUpgrade })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsOptimizeUpgrade })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsOptimizeUpgrade })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsOptimizeUpgrade })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsOptimizeUpgrade })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsOptimizeUpgrade })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsOptimizeUpgrade })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsOptimizeUpgrade })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsOptimizeUpgrade })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsOptimizeUpgrade })
	M.optimize_upgrade = command
end

--: OfDarcsPull = { is = "darcs pull", words = List(String), places = List(Place) }
--: extends(OfDarcsPull, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs pull", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsPull })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "pull" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsPull) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsPull })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsPull })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsPull })
	function command.matches(value) return made({ "--matches=" .. words.text(value) }, {  }) end
	--: is_function(command.matches, { String }, { OfDarcsPull })
	function command.patches(value) return made({ "--patches=" .. words.text(value) }, {  }) end
	--: is_function(command.patches, { String }, { OfDarcsPull })
	function command.tags(value) return made({ "--tags=" .. words.text(value) }, {  }) end
	--: is_function(command.tags, { String }, { OfDarcsPull })
	function command.hash(value) return made({ "--hash=" .. words.text(value) }, {  }) end
	--: is_function(command.hash, { String }, { OfDarcsPull })
	function command.reorder_patches() return made({ "--reorder-patches" }, {}) end
	--: is_function(command.reorder_patches, {  }, { OfDarcsPull })
	function command.no_reorder_patches() return made({ "--no-reorder-patches" }, {}) end
	--: is_function(command.no_reorder_patches, {  }, { OfDarcsPull })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfDarcsPull })
	function command.no_interactive() return made({ "--no-interactive" }, {}) end
	--: is_function(command.no_interactive, {  }, { OfDarcsPull })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfDarcsPull })
	function command.mark_conflicts() return made({ "--mark-conflicts" }, {}) end
	--: is_function(command.mark_conflicts, {  }, { OfDarcsPull })
	function command.allow_conflicts() return made({ "--allow-conflicts" }, {}) end
	--: is_function(command.allow_conflicts, {  }, { OfDarcsPull })
	function command.external_merge(value) return made({ "--external-merge=" .. words.text(value) }, {  }) end
	--: is_function(command.external_merge, { String }, { OfDarcsPull })
	function command.dont_allow_conflicts() return made({ "--dont-allow-conflicts" }, {}) end
	--: is_function(command.dont_allow_conflicts, {  }, { OfDarcsPull })
	function command.no_allow_conflicts() return made({ "--no-allow-conflicts" }, {}) end
	--: is_function(command.no_allow_conflicts, {  }, { OfDarcsPull })
	function command.no_resolve_conflicts() return made({ "--no-resolve-conflicts" }, {}) end
	--: is_function(command.no_resolve_conflicts, {  }, { OfDarcsPull })
	function command.skip_conflicts() return made({ "--skip-conflicts" }, {}) end
	--: is_function(command.skip_conflicts, {  }, { OfDarcsPull })
	function command.test() return made({ "--test" }, {}) end
	--: is_function(command.test, {  }, { OfDarcsPull })
	function command.no_test() return made({ "--no-test" }, {}) end
	--: is_function(command.no_test, {  }, { OfDarcsPull })
	function command.leave_test_directory() return made({ "--leave-test-directory" }, {}) end
	--: is_function(command.leave_test_directory, {  }, { OfDarcsPull })
	function command.remove_test_directory() return made({ "--remove-test-directory" }, {}) end
	--: is_function(command.remove_test_directory, {  }, { OfDarcsPull })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfDarcsPull })
	function command.xml_output() return made({ "--xml-output" }, {}) end
	--: is_function(command.xml_output, {  }, { OfDarcsPull })
	function command.summary() return made({ "--summary" }, {}) end
	--: is_function(command.summary, {  }, { OfDarcsPull })
	function command.no_summary() return made({ "--no-summary" }, {}) end
	--: is_function(command.no_summary, {  }, { OfDarcsPull })
	function command.no_deps() return made({ "--no-deps" }, {}) end
	--: is_function(command.no_deps, {  }, { OfDarcsPull })
	function command.auto_deps() return made({ "--auto-deps" }, {}) end
	--: is_function(command.auto_deps, {  }, { OfDarcsPull })
	function command.dont_prompt_for_dependencies() return made({ "--dont-prompt-for-dependencies" }, {}) end
	--: is_function(command.dont_prompt_for_dependencies, {  }, { OfDarcsPull })
	function command.prompt_deps() return made({ "--prompt-deps" }, {}) end
	--: is_function(command.prompt_deps, {  }, { OfDarcsPull })
	function command.prompt_for_dependencies() return made({ "--prompt-for-dependencies" }, {}) end
	--: is_function(command.prompt_for_dependencies, {  }, { OfDarcsPull })
	function command.set_default() return made({ "--set-default" }, {}) end
	--: is_function(command.set_default, {  }, { OfDarcsPull })
	function command.no_set_default() return made({ "--no-set-default" }, {}) end
	--: is_function(command.no_set_default, {  }, { OfDarcsPull })
	function command.inherit_default() return made({ "--inherit-default" }, {}) end
	--: is_function(command.inherit_default, {  }, { OfDarcsPull })
	function command.no_inherit_default() return made({ "--no-inherit-default" }, {}) end
	--: is_function(command.no_inherit_default, {  }, { OfDarcsPull })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsPull })
	function command.ignore_unrelated_repos() return made({ "--ignore-unrelated-repos" }, {}) end
	--: is_function(command.ignore_unrelated_repos, {  }, { OfDarcsPull })
	function command.myers() return made({ "--myers" }, {}) end
	--: is_function(command.myers, {  }, { OfDarcsPull })
	function command.patience() return made({ "--patience" }, {}) end
	--: is_function(command.patience, {  }, { OfDarcsPull })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsPull })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsPull })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsPull })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsPull })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsPull })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsPull })
	function command.intersection() return made({ "--intersection" }, {}) end
	--: is_function(command.intersection, {  }, { OfDarcsPull })
	function command.union() return made({ "--union" }, {}) end
	--: is_function(command.union, {  }, { OfDarcsPull })
	function command.complement() return made({ "--complement" }, {}) end
	--: is_function(command.complement, {  }, { OfDarcsPull })
	function command.set_scripts_executable() return made({ "--set-scripts-executable" }, {}) end
	--: is_function(command.set_scripts_executable, {  }, { OfDarcsPull })
	function command.dont_set_scripts_executable() return made({ "--dont-set-scripts-executable" }, {}) end
	--: is_function(command.dont_set_scripts_executable, {  }, { OfDarcsPull })
	function command.no_set_scripts_executable() return made({ "--no-set-scripts-executable" }, {}) end
	--: is_function(command.no_set_scripts_executable, {  }, { OfDarcsPull })
	function command.umask(value) return made({ "--umask=" .. words.text(value) }, {  }) end
	--: is_function(command.umask, { String }, { OfDarcsPull })
	function command.reverse() return made({ "--reverse" }, {}) end
	--: is_function(command.reverse, {  }, { OfDarcsPull })
	function command.no_reverse() return made({ "--no-reverse" }, {}) end
	--: is_function(command.no_reverse, {  }, { OfDarcsPull })
	function command.pause_for_gui() return made({ "--pause-for-gui" }, {}) end
	--: is_function(command.pause_for_gui, {  }, { OfDarcsPull })
	function command.no_pause_for_gui() return made({ "--no-pause-for-gui" }, {}) end
	--: is_function(command.no_pause_for_gui, {  }, { OfDarcsPull })
	function command.remote_darcs(value) return made({ "--remote-darcs=" .. words.text(value) }, {  }) end
	--: is_function(command.remote_darcs, { String }, { OfDarcsPull })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsPull })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsPull })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsPull })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsPull })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsPull })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsPull })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsPull })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsPull })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsPull })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsPull })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsPull })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsPull })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsPull })
	M.pull = command
end

--: OfDarcsPush = { is = "darcs push", words = List(String), places = List(Place) }
--: extends(OfDarcsPush, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs push", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsPush })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "push" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsPush) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsPush })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsPush })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsPush })
	function command.matches(value) return made({ "--matches=" .. words.text(value) }, {  }) end
	--: is_function(command.matches, { String }, { OfDarcsPush })
	function command.patches(value) return made({ "--patches=" .. words.text(value) }, {  }) end
	--: is_function(command.patches, { String }, { OfDarcsPush })
	function command.tags(value) return made({ "--tags=" .. words.text(value) }, {  }) end
	--: is_function(command.tags, { String }, { OfDarcsPush })
	function command.hash(value) return made({ "--hash=" .. words.text(value) }, {  }) end
	--: is_function(command.hash, { String }, { OfDarcsPush })
	function command.no_deps() return made({ "--no-deps" }, {}) end
	--: is_function(command.no_deps, {  }, { OfDarcsPush })
	function command.auto_deps() return made({ "--auto-deps" }, {}) end
	--: is_function(command.auto_deps, {  }, { OfDarcsPush })
	function command.dont_prompt_for_dependencies() return made({ "--dont-prompt-for-dependencies" }, {}) end
	--: is_function(command.dont_prompt_for_dependencies, {  }, { OfDarcsPush })
	function command.prompt_deps() return made({ "--prompt-deps" }, {}) end
	--: is_function(command.prompt_deps, {  }, { OfDarcsPush })
	function command.prompt_for_dependencies() return made({ "--prompt-for-dependencies" }, {}) end
	--: is_function(command.prompt_for_dependencies, {  }, { OfDarcsPush })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfDarcsPush })
	function command.no_interactive() return made({ "--no-interactive" }, {}) end
	--: is_function(command.no_interactive, {  }, { OfDarcsPush })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfDarcsPush })
	function command.sign() return made({ "--sign" }, {}) end
	--: is_function(command.sign, {  }, { OfDarcsPush })
	function command.sign_as(value) return made({ "--sign-as=" .. words.text(value) }, {  }) end
	--: is_function(command.sign_as, { String }, { OfDarcsPush })
	function command.sign_ssl(value) return made({ "--sign-ssl=" .. words.text(value) }, {  }) end
	--: is_function(command.sign_ssl, { String }, { OfDarcsPush })
	function command.dont_sign() return made({ "--dont-sign" }, {}) end
	--: is_function(command.dont_sign, {  }, { OfDarcsPush })
	function command.no_sign() return made({ "--no-sign" }, {}) end
	--: is_function(command.no_sign, {  }, { OfDarcsPush })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfDarcsPush })
	function command.xml_output() return made({ "--xml-output" }, {}) end
	--: is_function(command.xml_output, {  }, { OfDarcsPush })
	function command.summary() return made({ "--summary" }, {}) end
	--: is_function(command.summary, {  }, { OfDarcsPush })
	function command.no_summary() return made({ "--no-summary" }, {}) end
	--: is_function(command.no_summary, {  }, { OfDarcsPush })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsPush })
	function command.set_default() return made({ "--set-default" }, {}) end
	--: is_function(command.set_default, {  }, { OfDarcsPush })
	function command.no_set_default() return made({ "--no-set-default" }, {}) end
	--: is_function(command.no_set_default, {  }, { OfDarcsPush })
	function command.inherit_default() return made({ "--inherit-default" }, {}) end
	--: is_function(command.inherit_default, {  }, { OfDarcsPush })
	function command.no_inherit_default() return made({ "--no-inherit-default" }, {}) end
	--: is_function(command.no_inherit_default, {  }, { OfDarcsPush })
	function command.ignore_unrelated_repos() return made({ "--ignore-unrelated-repos" }, {}) end
	--: is_function(command.ignore_unrelated_repos, {  }, { OfDarcsPush })
	function command.reorder_patches() return made({ "--reorder-patches" }, {}) end
	--: is_function(command.reorder_patches, {  }, { OfDarcsPush })
	function command.no_reorder_patches() return made({ "--no-reorder-patches" }, {}) end
	--: is_function(command.no_reorder_patches, {  }, { OfDarcsPush })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsPush })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsPush })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsPush })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsPush })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsPush })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsPush })
	function command.apply_as(value) return made({ "--apply-as=" .. words.text(value) }, {  }) end
	--: is_function(command.apply_as, { String }, { OfDarcsPush })
	function command.no_apply_as() return made({ "--no-apply-as" }, {}) end
	--: is_function(command.no_apply_as, {  }, { OfDarcsPush })
	function command.reverse() return made({ "--reverse" }, {}) end
	--: is_function(command.reverse, {  }, { OfDarcsPush })
	function command.no_reverse() return made({ "--no-reverse" }, {}) end
	--: is_function(command.no_reverse, {  }, { OfDarcsPush })
	function command.compress() return made({ "--compress" }, {}) end
	--: is_function(command.compress, {  }, { OfDarcsPush })
	function command.dont_compress() return made({ "--dont-compress" }, {}) end
	--: is_function(command.dont_compress, {  }, { OfDarcsPush })
	function command.no_compress() return made({ "--no-compress" }, {}) end
	--: is_function(command.no_compress, {  }, { OfDarcsPush })
	function command.remote_darcs(value) return made({ "--remote-darcs=" .. words.text(value) }, {  }) end
	--: is_function(command.remote_darcs, { String }, { OfDarcsPush })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsPush })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsPush })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsPush })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsPush })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsPush })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsPush })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsPush })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsPush })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsPush })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsPush })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsPush })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsPush })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsPush })
	M.push = command
end

--: OfDarcsRebase = { is = "darcs rebase", words = List(String), places = List(Place) }
--: extends(OfDarcsRebase, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs rebase", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsRebase })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "rebase" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsRebase) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsRebase })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsRebase })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsRebase })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsRebase })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsRebase })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsRebase })
	M.rebase = command
end

--: OfDarcsRebaseApply = { is = "darcs rebase apply", words = List(String), places = List(Place) }
--: extends(OfDarcsRebaseApply, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs rebase apply", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsRebaseApply })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "rebase", "apply" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsRebaseApply) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsRebaseApply })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsRebaseApply })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsRebaseApply })
	function command.verify(value) return made({ "--verify=" .. words.text(value) }, {  }) end
	--: is_function(command.verify, { String }, { OfDarcsRebaseApply })
	function command.verify_ssl(value) return made({ "--verify-ssl=" .. words.text(value) }, {  }) end
	--: is_function(command.verify_ssl, { String }, { OfDarcsRebaseApply })
	function command.no_verify() return made({ "--no-verify" }, {}) end
	--: is_function(command.no_verify, {  }, { OfDarcsRebaseApply })
	function command.reorder_patches() return made({ "--reorder-patches" }, {}) end
	--: is_function(command.reorder_patches, {  }, { OfDarcsRebaseApply })
	function command.no_reorder_patches() return made({ "--no-reorder-patches" }, {}) end
	--: is_function(command.no_reorder_patches, {  }, { OfDarcsRebaseApply })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfDarcsRebaseApply })
	function command.no_interactive() return made({ "--no-interactive" }, {}) end
	--: is_function(command.no_interactive, {  }, { OfDarcsRebaseApply })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfDarcsRebaseApply })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfDarcsRebaseApply })
	function command.xml_output() return made({ "--xml-output" }, {}) end
	--: is_function(command.xml_output, {  }, { OfDarcsRebaseApply })
	function command.matches(value) return made({ "--matches=" .. words.text(value) }, {  }) end
	--: is_function(command.matches, { String }, { OfDarcsRebaseApply })
	function command.patches(value) return made({ "--patches=" .. words.text(value) }, {  }) end
	--: is_function(command.patches, { String }, { OfDarcsRebaseApply })
	function command.tags(value) return made({ "--tags=" .. words.text(value) }, {  }) end
	--: is_function(command.tags, { String }, { OfDarcsRebaseApply })
	function command.hash(value) return made({ "--hash=" .. words.text(value) }, {  }) end
	--: is_function(command.hash, { String }, { OfDarcsRebaseApply })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsRebaseApply })
	function command.myers() return made({ "--myers" }, {}) end
	--: is_function(command.myers, {  }, { OfDarcsRebaseApply })
	function command.patience() return made({ "--patience" }, {}) end
	--: is_function(command.patience, {  }, { OfDarcsRebaseApply })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsRebaseApply })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsRebaseApply })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsRebaseApply })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsRebaseApply })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsRebaseApply })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsRebaseApply })
	function command.set_scripts_executable() return made({ "--set-scripts-executable" }, {}) end
	--: is_function(command.set_scripts_executable, {  }, { OfDarcsRebaseApply })
	function command.dont_set_scripts_executable() return made({ "--dont-set-scripts-executable" }, {}) end
	--: is_function(command.dont_set_scripts_executable, {  }, { OfDarcsRebaseApply })
	function command.no_set_scripts_executable() return made({ "--no-set-scripts-executable" }, {}) end
	--: is_function(command.no_set_scripts_executable, {  }, { OfDarcsRebaseApply })
	function command.umask(value) return made({ "--umask=" .. words.text(value) }, {  }) end
	--: is_function(command.umask, { String }, { OfDarcsRebaseApply })
	function command.reverse() return made({ "--reverse" }, {}) end
	--: is_function(command.reverse, {  }, { OfDarcsRebaseApply })
	function command.no_reverse() return made({ "--no-reverse" }, {}) end
	--: is_function(command.no_reverse, {  }, { OfDarcsRebaseApply })
	function command.pause_for_gui() return made({ "--pause-for-gui" }, {}) end
	--: is_function(command.pause_for_gui, {  }, { OfDarcsRebaseApply })
	function command.no_pause_for_gui() return made({ "--no-pause-for-gui" }, {}) end
	--: is_function(command.no_pause_for_gui, {  }, { OfDarcsRebaseApply })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsRebaseApply })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsRebaseApply })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsRebaseApply })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsRebaseApply })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsRebaseApply })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsRebaseApply })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsRebaseApply })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsRebaseApply })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsRebaseApply })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsRebaseApply })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsRebaseApply })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsRebaseApply })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsRebaseApply })
	M.rebase_apply = command
end

--: OfDarcsRebaseEdit = { is = "darcs rebase edit", words = List(String), places = List(Place) }
--: extends(OfDarcsRebaseEdit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs rebase edit", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsRebaseEdit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "rebase", "edit" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsRebaseEdit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsRebaseEdit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsRebaseEdit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsRebaseEdit })
	function command.myers() return made({ "--myers" }, {}) end
	--: is_function(command.myers, {  }, { OfDarcsRebaseEdit })
	function command.patience() return made({ "--patience" }, {}) end
	--: is_function(command.patience, {  }, { OfDarcsRebaseEdit })
	function command.summary() return made({ "--summary" }, {}) end
	--: is_function(command.summary, {  }, { OfDarcsRebaseEdit })
	function command.no_summary() return made({ "--no-summary" }, {}) end
	--: is_function(command.no_summary, {  }, { OfDarcsRebaseEdit })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsRebaseEdit })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsRebaseEdit })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsRebaseEdit })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsRebaseEdit })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsRebaseEdit })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsRebaseEdit })
	function command.umask(value) return made({ "--umask=" .. words.text(value) }, {  }) end
	--: is_function(command.umask, { String }, { OfDarcsRebaseEdit })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsRebaseEdit })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsRebaseEdit })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsRebaseEdit })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsRebaseEdit })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsRebaseEdit })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsRebaseEdit })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsRebaseEdit })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsRebaseEdit })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsRebaseEdit })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsRebaseEdit })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsRebaseEdit })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsRebaseEdit })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsRebaseEdit })
	M.rebase_edit = command
end

--: OfDarcsRebaseLog = { is = "darcs rebase log", words = List(String), places = List(Place) }
--: extends(OfDarcsRebaseLog, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs rebase log", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsRebaseLog })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "rebase", "log" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsRebaseLog) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsRebaseLog })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsRebaseLog })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsRebaseLog })
	function command.summary() return made({ "--summary" }, {}) end
	--: is_function(command.summary, {  }, { OfDarcsRebaseLog })
	function command.no_summary() return made({ "--no-summary" }, {}) end
	--: is_function(command.no_summary, {  }, { OfDarcsRebaseLog })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfDarcsRebaseLog })
	function command.no_interactive() return made({ "--no-interactive" }, {}) end
	--: is_function(command.no_interactive, {  }, { OfDarcsRebaseLog })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfDarcsRebaseLog })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsRebaseLog })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsRebaseLog })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsRebaseLog })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsRebaseLog })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsRebaseLog })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsRebaseLog })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsRebaseLog })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsRebaseLog })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsRebaseLog })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsRebaseLog })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsRebaseLog })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsRebaseLog })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsRebaseLog })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsRebaseLog })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsRebaseLog })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsRebaseLog })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsRebaseLog })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsRebaseLog })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsRebaseLog })
	M.rebase_log = command
end

--: OfDarcsRebaseObliterate = { is = "darcs rebase obliterate", words = List(String), places = List(Place) }
--: extends(OfDarcsRebaseObliterate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs rebase obliterate", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsRebaseObliterate })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "rebase", "obliterate" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsRebaseObliterate) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsRebaseObliterate })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsRebaseObliterate })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsRebaseObliterate })
	function command.myers() return made({ "--myers" }, {}) end
	--: is_function(command.myers, {  }, { OfDarcsRebaseObliterate })
	function command.patience() return made({ "--patience" }, {}) end
	--: is_function(command.patience, {  }, { OfDarcsRebaseObliterate })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsRebaseObliterate })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsRebaseObliterate })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsRebaseObliterate })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsRebaseObliterate })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsRebaseObliterate })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsRebaseObliterate })
	function command.umask(value) return made({ "--umask=" .. words.text(value) }, {  }) end
	--: is_function(command.umask, { String }, { OfDarcsRebaseObliterate })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsRebaseObliterate })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsRebaseObliterate })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsRebaseObliterate })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsRebaseObliterate })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsRebaseObliterate })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsRebaseObliterate })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsRebaseObliterate })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsRebaseObliterate })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsRebaseObliterate })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsRebaseObliterate })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsRebaseObliterate })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsRebaseObliterate })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsRebaseObliterate })
	M.rebase_obliterate = command
end

--: OfDarcsRebasePull = { is = "darcs rebase pull", words = List(String), places = List(Place) }
--: extends(OfDarcsRebasePull, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs rebase pull", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsRebasePull })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "rebase", "pull" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsRebasePull) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsRebasePull })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsRebasePull })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsRebasePull })
	function command.matches(value) return made({ "--matches=" .. words.text(value) }, {  }) end
	--: is_function(command.matches, { String }, { OfDarcsRebasePull })
	function command.patches(value) return made({ "--patches=" .. words.text(value) }, {  }) end
	--: is_function(command.patches, { String }, { OfDarcsRebasePull })
	function command.tags(value) return made({ "--tags=" .. words.text(value) }, {  }) end
	--: is_function(command.tags, { String }, { OfDarcsRebasePull })
	function command.hash(value) return made({ "--hash=" .. words.text(value) }, {  }) end
	--: is_function(command.hash, { String }, { OfDarcsRebasePull })
	function command.reorder_patches() return made({ "--reorder-patches" }, {}) end
	--: is_function(command.reorder_patches, {  }, { OfDarcsRebasePull })
	function command.no_reorder_patches() return made({ "--no-reorder-patches" }, {}) end
	--: is_function(command.no_reorder_patches, {  }, { OfDarcsRebasePull })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfDarcsRebasePull })
	function command.no_interactive() return made({ "--no-interactive" }, {}) end
	--: is_function(command.no_interactive, {  }, { OfDarcsRebasePull })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfDarcsRebasePull })
	function command.mark_conflicts() return made({ "--mark-conflicts" }, {}) end
	--: is_function(command.mark_conflicts, {  }, { OfDarcsRebasePull })
	function command.allow_conflicts() return made({ "--allow-conflicts" }, {}) end
	--: is_function(command.allow_conflicts, {  }, { OfDarcsRebasePull })
	function command.external_merge(value) return made({ "--external-merge=" .. words.text(value) }, {  }) end
	--: is_function(command.external_merge, { String }, { OfDarcsRebasePull })
	function command.dont_allow_conflicts() return made({ "--dont-allow-conflicts" }, {}) end
	--: is_function(command.dont_allow_conflicts, {  }, { OfDarcsRebasePull })
	function command.no_allow_conflicts() return made({ "--no-allow-conflicts" }, {}) end
	--: is_function(command.no_allow_conflicts, {  }, { OfDarcsRebasePull })
	function command.no_resolve_conflicts() return made({ "--no-resolve-conflicts" }, {}) end
	--: is_function(command.no_resolve_conflicts, {  }, { OfDarcsRebasePull })
	function command.skip_conflicts() return made({ "--skip-conflicts" }, {}) end
	--: is_function(command.skip_conflicts, {  }, { OfDarcsRebasePull })
	function command.test() return made({ "--test" }, {}) end
	--: is_function(command.test, {  }, { OfDarcsRebasePull })
	function command.no_test() return made({ "--no-test" }, {}) end
	--: is_function(command.no_test, {  }, { OfDarcsRebasePull })
	function command.leave_test_directory() return made({ "--leave-test-directory" }, {}) end
	--: is_function(command.leave_test_directory, {  }, { OfDarcsRebasePull })
	function command.remove_test_directory() return made({ "--remove-test-directory" }, {}) end
	--: is_function(command.remove_test_directory, {  }, { OfDarcsRebasePull })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfDarcsRebasePull })
	function command.xml_output() return made({ "--xml-output" }, {}) end
	--: is_function(command.xml_output, {  }, { OfDarcsRebasePull })
	function command.summary() return made({ "--summary" }, {}) end
	--: is_function(command.summary, {  }, { OfDarcsRebasePull })
	function command.no_summary() return made({ "--no-summary" }, {}) end
	--: is_function(command.no_summary, {  }, { OfDarcsRebasePull })
	function command.no_deps() return made({ "--no-deps" }, {}) end
	--: is_function(command.no_deps, {  }, { OfDarcsRebasePull })
	function command.auto_deps() return made({ "--auto-deps" }, {}) end
	--: is_function(command.auto_deps, {  }, { OfDarcsRebasePull })
	function command.dont_prompt_for_dependencies() return made({ "--dont-prompt-for-dependencies" }, {}) end
	--: is_function(command.dont_prompt_for_dependencies, {  }, { OfDarcsRebasePull })
	function command.prompt_deps() return made({ "--prompt-deps" }, {}) end
	--: is_function(command.prompt_deps, {  }, { OfDarcsRebasePull })
	function command.prompt_for_dependencies() return made({ "--prompt-for-dependencies" }, {}) end
	--: is_function(command.prompt_for_dependencies, {  }, { OfDarcsRebasePull })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsRebasePull })
	function command.ignore_unrelated_repos() return made({ "--ignore-unrelated-repos" }, {}) end
	--: is_function(command.ignore_unrelated_repos, {  }, { OfDarcsRebasePull })
	function command.myers() return made({ "--myers" }, {}) end
	--: is_function(command.myers, {  }, { OfDarcsRebasePull })
	function command.patience() return made({ "--patience" }, {}) end
	--: is_function(command.patience, {  }, { OfDarcsRebasePull })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsRebasePull })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsRebasePull })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsRebasePull })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsRebasePull })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsRebasePull })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsRebasePull })
	function command.intersection() return made({ "--intersection" }, {}) end
	--: is_function(command.intersection, {  }, { OfDarcsRebasePull })
	function command.union() return made({ "--union" }, {}) end
	--: is_function(command.union, {  }, { OfDarcsRebasePull })
	function command.complement() return made({ "--complement" }, {}) end
	--: is_function(command.complement, {  }, { OfDarcsRebasePull })
	function command.set_scripts_executable() return made({ "--set-scripts-executable" }, {}) end
	--: is_function(command.set_scripts_executable, {  }, { OfDarcsRebasePull })
	function command.dont_set_scripts_executable() return made({ "--dont-set-scripts-executable" }, {}) end
	--: is_function(command.dont_set_scripts_executable, {  }, { OfDarcsRebasePull })
	function command.no_set_scripts_executable() return made({ "--no-set-scripts-executable" }, {}) end
	--: is_function(command.no_set_scripts_executable, {  }, { OfDarcsRebasePull })
	function command.umask(value) return made({ "--umask=" .. words.text(value) }, {  }) end
	--: is_function(command.umask, { String }, { OfDarcsRebasePull })
	function command.reverse() return made({ "--reverse" }, {}) end
	--: is_function(command.reverse, {  }, { OfDarcsRebasePull })
	function command.no_reverse() return made({ "--no-reverse" }, {}) end
	--: is_function(command.no_reverse, {  }, { OfDarcsRebasePull })
	function command.remote_darcs(value) return made({ "--remote-darcs=" .. words.text(value) }, {  }) end
	--: is_function(command.remote_darcs, { String }, { OfDarcsRebasePull })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsRebasePull })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsRebasePull })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsRebasePull })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsRebasePull })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsRebasePull })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsRebasePull })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsRebasePull })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsRebasePull })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsRebasePull })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsRebasePull })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsRebasePull })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsRebasePull })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsRebasePull })
	M.rebase_pull = command
end

--: OfDarcsRebaseSuspend = { is = "darcs rebase suspend", words = List(String), places = List(Place) }
--: extends(OfDarcsRebaseSuspend, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs rebase suspend", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsRebaseSuspend })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "rebase", "suspend" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsRebaseSuspend) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsRebaseSuspend })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsRebaseSuspend })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsRebaseSuspend })
	function command.not_in_remote(value) if value then return made({ "--not-in-remote=" .. words.text(value) }, {  }) end return made({ "--not-in-remote" }, {}) end
	--: is_function(command.not_in_remote, { Optional(String) }, { OfDarcsRebaseSuspend })
	function command.from_match(value) return made({ "--from-match=" .. words.text(value) }, {  }) end
	--: is_function(command.from_match, { String }, { OfDarcsRebaseSuspend })
	function command.from_patch(value) return made({ "--from-patch=" .. words.text(value) }, {  }) end
	--: is_function(command.from_patch, { String }, { OfDarcsRebaseSuspend })
	function command.from_hash(value) return made({ "--from-hash=" .. words.text(value) }, {  }) end
	--: is_function(command.from_hash, { String }, { OfDarcsRebaseSuspend })
	function command.from_tag(value) return made({ "--from-tag=" .. words.text(value) }, {  }) end
	--: is_function(command.from_tag, { String }, { OfDarcsRebaseSuspend })
	function command.last(value) return made({ "--last=" .. words.number(value) }, {  }) end
	--: is_function(command.last, { Number }, { OfDarcsRebaseSuspend })
	function command.matches(value) return made({ "--matches=" .. words.text(value) }, {  }) end
	--: is_function(command.matches, { String }, { OfDarcsRebaseSuspend })
	function command.patches(value) return made({ "--patches=" .. words.text(value) }, {  }) end
	--: is_function(command.patches, { String }, { OfDarcsRebaseSuspend })
	function command.tags(value) return made({ "--tags=" .. words.text(value) }, {  }) end
	--: is_function(command.tags, { String }, { OfDarcsRebaseSuspend })
	function command.hash(value) return made({ "--hash=" .. words.text(value) }, {  }) end
	--: is_function(command.hash, { String }, { OfDarcsRebaseSuspend })
	function command.no_deps() return made({ "--no-deps" }, {}) end
	--: is_function(command.no_deps, {  }, { OfDarcsRebaseSuspend })
	function command.auto_deps() return made({ "--auto-deps" }, {}) end
	--: is_function(command.auto_deps, {  }, { OfDarcsRebaseSuspend })
	function command.dont_prompt_for_dependencies() return made({ "--dont-prompt-for-dependencies" }, {}) end
	--: is_function(command.dont_prompt_for_dependencies, {  }, { OfDarcsRebaseSuspend })
	function command.prompt_deps() return made({ "--prompt-deps" }, {}) end
	--: is_function(command.prompt_deps, {  }, { OfDarcsRebaseSuspend })
	function command.prompt_for_dependencies() return made({ "--prompt-for-dependencies" }, {}) end
	--: is_function(command.prompt_for_dependencies, {  }, { OfDarcsRebaseSuspend })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfDarcsRebaseSuspend })
	function command.no_interactive() return made({ "--no-interactive" }, {}) end
	--: is_function(command.no_interactive, {  }, { OfDarcsRebaseSuspend })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfDarcsRebaseSuspend })
	function command.summary() return made({ "--summary" }, {}) end
	--: is_function(command.summary, {  }, { OfDarcsRebaseSuspend })
	function command.no_summary() return made({ "--no-summary" }, {}) end
	--: is_function(command.no_summary, {  }, { OfDarcsRebaseSuspend })
	function command.myers() return made({ "--myers" }, {}) end
	--: is_function(command.myers, {  }, { OfDarcsRebaseSuspend })
	function command.patience() return made({ "--patience" }, {}) end
	--: is_function(command.patience, {  }, { OfDarcsRebaseSuspend })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsRebaseSuspend })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsRebaseSuspend })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsRebaseSuspend })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsRebaseSuspend })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsRebaseSuspend })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsRebaseSuspend })
	function command.reverse() return made({ "--reverse" }, {}) end
	--: is_function(command.reverse, {  }, { OfDarcsRebaseSuspend })
	function command.no_reverse() return made({ "--no-reverse" }, {}) end
	--: is_function(command.no_reverse, {  }, { OfDarcsRebaseSuspend })
	function command.umask(value) return made({ "--umask=" .. words.text(value) }, {  }) end
	--: is_function(command.umask, { String }, { OfDarcsRebaseSuspend })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsRebaseSuspend })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsRebaseSuspend })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsRebaseSuspend })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsRebaseSuspend })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsRebaseSuspend })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsRebaseSuspend })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsRebaseSuspend })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsRebaseSuspend })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsRebaseSuspend })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsRebaseSuspend })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsRebaseSuspend })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsRebaseSuspend })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsRebaseSuspend })
	M.rebase_suspend = command
end

--: OfDarcsRebaseUnsuspend = { is = "darcs rebase unsuspend", words = List(String), places = List(Place) }
--: extends(OfDarcsRebaseUnsuspend, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs rebase unsuspend", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsRebaseUnsuspend })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "rebase", "unsuspend" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsRebaseUnsuspend) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsRebaseUnsuspend })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsRebaseUnsuspend })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsRebaseUnsuspend })
	function command.mark_conflicts() return made({ "--mark-conflicts" }, {}) end
	--: is_function(command.mark_conflicts, {  }, { OfDarcsRebaseUnsuspend })
	function command.allow_conflicts() return made({ "--allow-conflicts" }, {}) end
	--: is_function(command.allow_conflicts, {  }, { OfDarcsRebaseUnsuspend })
	function command.external_merge(value) return made({ "--external-merge=" .. words.text(value) }, {  }) end
	--: is_function(command.external_merge, { String }, { OfDarcsRebaseUnsuspend })
	function command.dont_allow_conflicts() return made({ "--dont-allow-conflicts" }, {}) end
	--: is_function(command.dont_allow_conflicts, {  }, { OfDarcsRebaseUnsuspend })
	function command.no_allow_conflicts() return made({ "--no-allow-conflicts" }, {}) end
	--: is_function(command.no_allow_conflicts, {  }, { OfDarcsRebaseUnsuspend })
	function command.no_resolve_conflicts() return made({ "--no-resolve-conflicts" }, {}) end
	--: is_function(command.no_resolve_conflicts, {  }, { OfDarcsRebaseUnsuspend })
	function command.skip_conflicts() return made({ "--skip-conflicts" }, {}) end
	--: is_function(command.skip_conflicts, {  }, { OfDarcsRebaseUnsuspend })
	function command.to_match(value) return made({ "--to-match=" .. words.text(value) }, {  }) end
	--: is_function(command.to_match, { String }, { OfDarcsRebaseUnsuspend })
	function command.to_patch(value) return made({ "--to-patch=" .. words.text(value) }, {  }) end
	--: is_function(command.to_patch, { String }, { OfDarcsRebaseUnsuspend })
	function command.to_hash(value) return made({ "--to-hash=" .. words.text(value) }, {  }) end
	--: is_function(command.to_hash, { String }, { OfDarcsRebaseUnsuspend })
	function command.to_tag(value) return made({ "--to-tag=" .. words.text(value) }, {  }) end
	--: is_function(command.to_tag, { String }, { OfDarcsRebaseUnsuspend })
	function command.last(value) return made({ "--last=" .. words.number(value) }, {  }) end
	--: is_function(command.last, { Number }, { OfDarcsRebaseUnsuspend })
	function command.matches(value) return made({ "--matches=" .. words.text(value) }, {  }) end
	--: is_function(command.matches, { String }, { OfDarcsRebaseUnsuspend })
	function command.patches(value) return made({ "--patches=" .. words.text(value) }, {  }) end
	--: is_function(command.patches, { String }, { OfDarcsRebaseUnsuspend })
	function command.tags(value) return made({ "--tags=" .. words.text(value) }, {  }) end
	--: is_function(command.tags, { String }, { OfDarcsRebaseUnsuspend })
	function command.hash(value) return made({ "--hash=" .. words.text(value) }, {  }) end
	--: is_function(command.hash, { String }, { OfDarcsRebaseUnsuspend })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfDarcsRebaseUnsuspend })
	function command.no_interactive() return made({ "--no-interactive" }, {}) end
	--: is_function(command.no_interactive, {  }, { OfDarcsRebaseUnsuspend })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfDarcsRebaseUnsuspend })
	function command.summary() return made({ "--summary" }, {}) end
	--: is_function(command.summary, {  }, { OfDarcsRebaseUnsuspend })
	function command.no_summary() return made({ "--no-summary" }, {}) end
	--: is_function(command.no_summary, {  }, { OfDarcsRebaseUnsuspend })
	function command.author(value) return made({ "--author=" .. words.text(value) }, {  }) end
	--: is_function(command.author, { String }, { OfDarcsRebaseUnsuspend })
	function command.select_author() return made({ "--select-author" }, {}) end
	--: is_function(command.select_author, {  }, { OfDarcsRebaseUnsuspend })
	function command.name(value) return made({ "--name=" .. words.text(value) }, {  }) end
	--: is_function(command.name, { String }, { OfDarcsRebaseUnsuspend })
	function command.ask_deps() return made({ "--ask-deps" }, {}) end
	--: is_function(command.ask_deps, {  }, { OfDarcsRebaseUnsuspend })
	function command.no_ask_deps() return made({ "--no-ask-deps" }, {}) end
	--: is_function(command.no_ask_deps, {  }, { OfDarcsRebaseUnsuspend })
	function command.edit_long_comment() return made({ "--edit-long-comment" }, {}) end
	--: is_function(command.edit_long_comment, {  }, { OfDarcsRebaseUnsuspend })
	function command.skip_long_comment() return made({ "--skip-long-comment" }, {}) end
	--: is_function(command.skip_long_comment, {  }, { OfDarcsRebaseUnsuspend })
	function command.prompt_long_comment() return made({ "--prompt-long-comment" }, {}) end
	--: is_function(command.prompt_long_comment, {  }, { OfDarcsRebaseUnsuspend })
	function command.keep_date() return made({ "--keep-date" }, {}) end
	--: is_function(command.keep_date, {  }, { OfDarcsRebaseUnsuspend })
	function command.no_keep_date() return made({ "--no-keep-date" }, {}) end
	--: is_function(command.no_keep_date, {  }, { OfDarcsRebaseUnsuspend })
	function command.myers() return made({ "--myers" }, {}) end
	--: is_function(command.myers, {  }, { OfDarcsRebaseUnsuspend })
	function command.patience() return made({ "--patience" }, {}) end
	--: is_function(command.patience, {  }, { OfDarcsRebaseUnsuspend })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsRebaseUnsuspend })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsRebaseUnsuspend })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsRebaseUnsuspend })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsRebaseUnsuspend })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsRebaseUnsuspend })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsRebaseUnsuspend })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsRebaseUnsuspend })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsRebaseUnsuspend })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsRebaseUnsuspend })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsRebaseUnsuspend })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsRebaseUnsuspend })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsRebaseUnsuspend })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsRebaseUnsuspend })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsRebaseUnsuspend })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsRebaseUnsuspend })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsRebaseUnsuspend })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsRebaseUnsuspend })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsRebaseUnsuspend })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsRebaseUnsuspend })
	M.rebase_unsuspend = command
end

--: OfDarcsRebaseUpgrade = { is = "darcs rebase upgrade", words = List(String), places = List(Place) }
--: extends(OfDarcsRebaseUpgrade, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs rebase upgrade", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsRebaseUpgrade })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "rebase", "upgrade" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsRebaseUpgrade) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsRebaseUpgrade })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsRebaseUpgrade })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsRebaseUpgrade })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsRebaseUpgrade })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsRebaseUpgrade })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsRebaseUpgrade })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsRebaseUpgrade })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsRebaseUpgrade })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsRebaseUpgrade })
	function command.umask(value) return made({ "--umask=" .. words.text(value) }, {  }) end
	--: is_function(command.umask, { String }, { OfDarcsRebaseUpgrade })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsRebaseUpgrade })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsRebaseUpgrade })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsRebaseUpgrade })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsRebaseUpgrade })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsRebaseUpgrade })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsRebaseUpgrade })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsRebaseUpgrade })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsRebaseUpgrade })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsRebaseUpgrade })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsRebaseUpgrade })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsRebaseUpgrade })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsRebaseUpgrade })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsRebaseUpgrade })
	M.rebase_upgrade = command
end

--: OfDarcsRecord = { is = "darcs record", words = List(String), places = List(Place) }
--: extends(OfDarcsRecord, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs record", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsRecord })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "record" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsRecord) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsRecord })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsRecord })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsRecord })
	function command.name(value) return made({ "--name=" .. words.text(value) }, {  }) end
	--: is_function(command.name, { String }, { OfDarcsRecord })
	function command.author(value) return made({ "--author=" .. words.text(value) }, {  }) end
	--: is_function(command.author, { String }, { OfDarcsRecord })
	function command.test() return made({ "--test" }, {}) end
	--: is_function(command.test, {  }, { OfDarcsRecord })
	function command.no_test() return made({ "--no-test" }, {}) end
	--: is_function(command.no_test, {  }, { OfDarcsRecord })
	function command.leave_test_directory() return made({ "--leave-test-directory" }, {}) end
	--: is_function(command.leave_test_directory, {  }, { OfDarcsRecord })
	function command.remove_test_directory() return made({ "--remove-test-directory" }, {}) end
	--: is_function(command.remove_test_directory, {  }, { OfDarcsRecord })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfDarcsRecord })
	function command.no_interactive() return made({ "--no-interactive" }, {}) end
	--: is_function(command.no_interactive, {  }, { OfDarcsRecord })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfDarcsRecord })
	function command.pipe() return made({ "--pipe" }, {}) end
	--: is_function(command.pipe, {  }, { OfDarcsRecord })
	function command.ask_deps() return made({ "--ask-deps" }, {}) end
	--: is_function(command.ask_deps, {  }, { OfDarcsRecord })
	function command.no_ask_deps() return made({ "--no-ask-deps" }, {}) end
	--: is_function(command.no_ask_deps, {  }, { OfDarcsRecord })
	function command.edit_long_comment() return made({ "--edit-long-comment" }, {}) end
	--: is_function(command.edit_long_comment, {  }, { OfDarcsRecord })
	function command.skip_long_comment() return made({ "--skip-long-comment" }, {}) end
	--: is_function(command.skip_long_comment, {  }, { OfDarcsRecord })
	function command.prompt_long_comment() return made({ "--prompt-long-comment" }, {}) end
	--: is_function(command.prompt_long_comment, {  }, { OfDarcsRecord })
	function command.dont_look_for_adds() return made({ "--dont-look-for-adds" }, {}) end
	--: is_function(command.dont_look_for_adds, {  }, { OfDarcsRecord })
	function command.no_look_for_adds() return made({ "--no-look-for-adds" }, {}) end
	--: is_function(command.no_look_for_adds, {  }, { OfDarcsRecord })
	function command.look_for_adds() return made({ "--look-for-adds" }, {}) end
	--: is_function(command.look_for_adds, {  }, { OfDarcsRecord })
	function command.boring() return made({ "--boring" }, {}) end
	--: is_function(command.boring, {  }, { OfDarcsRecord })
	function command.look_for_replaces() return made({ "--look-for-replaces" }, {}) end
	--: is_function(command.look_for_replaces, {  }, { OfDarcsRecord })
	function command.dont_look_for_replaces() return made({ "--dont-look-for-replaces" }, {}) end
	--: is_function(command.dont_look_for_replaces, {  }, { OfDarcsRecord })
	function command.no_look_for_replaces() return made({ "--no-look-for-replaces" }, {}) end
	--: is_function(command.no_look_for_replaces, {  }, { OfDarcsRecord })
	function command.look_for_moves() return made({ "--look-for-moves" }, {}) end
	--: is_function(command.look_for_moves, {  }, { OfDarcsRecord })
	function command.dont_look_for_moves() return made({ "--dont-look-for-moves" }, {}) end
	--: is_function(command.dont_look_for_moves, {  }, { OfDarcsRecord })
	function command.no_look_for_moves() return made({ "--no-look-for-moves" }, {}) end
	--: is_function(command.no_look_for_moves, {  }, { OfDarcsRecord })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsRecord })
	function command.myers() return made({ "--myers" }, {}) end
	--: is_function(command.myers, {  }, { OfDarcsRecord })
	function command.patience() return made({ "--patience" }, {}) end
	--: is_function(command.patience, {  }, { OfDarcsRecord })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsRecord })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsRecord })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsRecord })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsRecord })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsRecord })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsRecord })
	function command.logfile(value) return made({ "--logfile=" .. value.path }, { value }) end
	--: is_function(command.logfile, { Place }, { OfDarcsRecord })
	function command.delete_logfile() return made({ "--delete-logfile" }, {}) end
	--: is_function(command.delete_logfile, {  }, { OfDarcsRecord })
	function command.no_delete_logfile() return made({ "--no-delete-logfile" }, {}) end
	--: is_function(command.no_delete_logfile, {  }, { OfDarcsRecord })
	function command.umask(value) return made({ "--umask=" .. words.text(value) }, {  }) end
	--: is_function(command.umask, { String }, { OfDarcsRecord })
	function command.set_scripts_executable() return made({ "--set-scripts-executable" }, {}) end
	--: is_function(command.set_scripts_executable, {  }, { OfDarcsRecord })
	function command.dont_set_scripts_executable() return made({ "--dont-set-scripts-executable" }, {}) end
	--: is_function(command.dont_set_scripts_executable, {  }, { OfDarcsRecord })
	function command.no_set_scripts_executable() return made({ "--no-set-scripts-executable" }, {}) end
	--: is_function(command.no_set_scripts_executable, {  }, { OfDarcsRecord })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsRecord })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsRecord })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsRecord })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsRecord })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsRecord })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsRecord })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsRecord })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsRecord })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsRecord })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsRecord })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsRecord })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsRecord })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsRecord })
	M.record = command
end

--: OfDarcsRemove = { is = "darcs remove", words = List(String), places = List(Place) }
--: extends(OfDarcsRemove, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs remove", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsRemove })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "remove" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsRemove) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsRemove })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsRemove })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsRemove })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsRemove })
	function command.recursive() return made({ "--recursive" }, {}) end
	--: is_function(command.recursive, {  }, { OfDarcsRemove })
	function command.not_recursive() return made({ "--not-recursive" }, {}) end
	--: is_function(command.not_recursive, {  }, { OfDarcsRemove })
	function command.no_recursive() return made({ "--no-recursive" }, {}) end
	--: is_function(command.no_recursive, {  }, { OfDarcsRemove })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsRemove })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsRemove })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsRemove })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsRemove })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsRemove })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsRemove })
	function command.umask(value) return made({ "--umask=" .. words.text(value) }, {  }) end
	--: is_function(command.umask, { String }, { OfDarcsRemove })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsRemove })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsRemove })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsRemove })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsRemove })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsRemove })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsRemove })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsRemove })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsRemove })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsRemove })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsRemove })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsRemove })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsRemove })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsRemove })
	M.remove = command
end

--: OfDarcsRepair = { is = "darcs repair", words = List(String), places = List(Place) }
--: extends(OfDarcsRepair, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs repair", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsRepair })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "repair" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsRepair) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsRepair })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsRepair })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsRepair })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsRepair })
	function command.myers() return made({ "--myers" }, {}) end
	--: is_function(command.myers, {  }, { OfDarcsRepair })
	function command.patience() return made({ "--patience" }, {}) end
	--: is_function(command.patience, {  }, { OfDarcsRepair })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfDarcsRepair })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsRepair })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsRepair })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsRepair })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsRepair })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsRepair })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsRepair })
	function command.umask(value) return made({ "--umask=" .. words.text(value) }, {  }) end
	--: is_function(command.umask, { String }, { OfDarcsRepair })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsRepair })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsRepair })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsRepair })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsRepair })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsRepair })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsRepair })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsRepair })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsRepair })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsRepair })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsRepair })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsRepair })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsRepair })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsRepair })
	M.repair = command
end

--: OfDarcsReplace = { is = "darcs replace", words = List(String), places = List(Place) }
--: extends(OfDarcsReplace, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs replace", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsReplace })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "replace" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsReplace) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsReplace })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsReplace })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsReplace })
	function command.token_chars(value) return made({ "--token-chars=" .. words.text(value) }, {  }) end
	--: is_function(command.token_chars, { String }, { OfDarcsReplace })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfDarcsReplace })
	function command.no_force() return made({ "--no-force" }, {}) end
	--: is_function(command.no_force, {  }, { OfDarcsReplace })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsReplace })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsReplace })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsReplace })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsReplace })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsReplace })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsReplace })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsReplace })
	function command.umask(value) return made({ "--umask=" .. words.text(value) }, {  }) end
	--: is_function(command.umask, { String }, { OfDarcsReplace })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsReplace })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsReplace })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsReplace })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsReplace })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsReplace })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsReplace })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsReplace })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsReplace })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsReplace })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsReplace })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsReplace })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsReplace })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsReplace })
	M.replace = command
end

--: OfDarcsRevert = { is = "darcs revert", words = List(String), places = List(Place) }
--: extends(OfDarcsRevert, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs revert", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsRevert })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "revert" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsRevert) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsRevert })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsRevert })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsRevert })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfDarcsRevert })
	function command.no_interactive() return made({ "--no-interactive" }, {}) end
	--: is_function(command.no_interactive, {  }, { OfDarcsRevert })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfDarcsRevert })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsRevert })
	function command.myers() return made({ "--myers" }, {}) end
	--: is_function(command.myers, {  }, { OfDarcsRevert })
	function command.patience() return made({ "--patience" }, {}) end
	--: is_function(command.patience, {  }, { OfDarcsRevert })
	function command.dont_look_for_adds() return made({ "--dont-look-for-adds" }, {}) end
	--: is_function(command.dont_look_for_adds, {  }, { OfDarcsRevert })
	function command.no_look_for_adds() return made({ "--no-look-for-adds" }, {}) end
	--: is_function(command.no_look_for_adds, {  }, { OfDarcsRevert })
	function command.look_for_adds() return made({ "--look-for-adds" }, {}) end
	--: is_function(command.look_for_adds, {  }, { OfDarcsRevert })
	function command.boring() return made({ "--boring" }, {}) end
	--: is_function(command.boring, {  }, { OfDarcsRevert })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsRevert })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsRevert })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsRevert })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsRevert })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsRevert })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsRevert })
	function command.umask(value) return made({ "--umask=" .. words.text(value) }, {  }) end
	--: is_function(command.umask, { String }, { OfDarcsRevert })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsRevert })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsRevert })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsRevert })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsRevert })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsRevert })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsRevert })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsRevert })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsRevert })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsRevert })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsRevert })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsRevert })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsRevert })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsRevert })
	M.revert = command
end

--: OfDarcsRollback = { is = "darcs rollback", words = List(String), places = List(Place) }
--: extends(OfDarcsRollback, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs rollback", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsRollback })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "rollback" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsRollback) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsRollback })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsRollback })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsRollback })
	function command.from_match(value) return made({ "--from-match=" .. words.text(value) }, {  }) end
	--: is_function(command.from_match, { String }, { OfDarcsRollback })
	function command.from_patch(value) return made({ "--from-patch=" .. words.text(value) }, {  }) end
	--: is_function(command.from_patch, { String }, { OfDarcsRollback })
	function command.from_hash(value) return made({ "--from-hash=" .. words.text(value) }, {  }) end
	--: is_function(command.from_hash, { String }, { OfDarcsRollback })
	function command.from_tag(value) return made({ "--from-tag=" .. words.text(value) }, {  }) end
	--: is_function(command.from_tag, { String }, { OfDarcsRollback })
	function command.last(value) return made({ "--last=" .. words.number(value) }, {  }) end
	--: is_function(command.last, { Number }, { OfDarcsRollback })
	function command.matches(value) return made({ "--matches=" .. words.text(value) }, {  }) end
	--: is_function(command.matches, { String }, { OfDarcsRollback })
	function command.patches(value) return made({ "--patches=" .. words.text(value) }, {  }) end
	--: is_function(command.patches, { String }, { OfDarcsRollback })
	function command.tags(value) return made({ "--tags=" .. words.text(value) }, {  }) end
	--: is_function(command.tags, { String }, { OfDarcsRollback })
	function command.hash(value) return made({ "--hash=" .. words.text(value) }, {  }) end
	--: is_function(command.hash, { String }, { OfDarcsRollback })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfDarcsRollback })
	function command.no_interactive() return made({ "--no-interactive" }, {}) end
	--: is_function(command.no_interactive, {  }, { OfDarcsRollback })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfDarcsRollback })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsRollback })
	function command.myers() return made({ "--myers" }, {}) end
	--: is_function(command.myers, {  }, { OfDarcsRollback })
	function command.patience() return made({ "--patience" }, {}) end
	--: is_function(command.patience, {  }, { OfDarcsRollback })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsRollback })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsRollback })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsRollback })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsRollback })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsRollback })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsRollback })
	function command.umask(value) return made({ "--umask=" .. words.text(value) }, {  }) end
	--: is_function(command.umask, { String }, { OfDarcsRollback })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsRollback })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsRollback })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsRollback })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsRollback })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsRollback })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsRollback })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsRollback })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsRollback })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsRollback })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsRollback })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsRollback })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsRollback })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsRollback })
	M.rollback = command
end

--: OfDarcsSend = { is = "darcs send", words = List(String), places = List(Place) }
--: extends(OfDarcsSend, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs send", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsSend })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "send" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsSend) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsSend })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsSend })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsSend })
	function command.matches(value) return made({ "--matches=" .. words.text(value) }, {  }) end
	--: is_function(command.matches, { String }, { OfDarcsSend })
	function command.patches(value) return made({ "--patches=" .. words.text(value) }, {  }) end
	--: is_function(command.patches, { String }, { OfDarcsSend })
	function command.tags(value) return made({ "--tags=" .. words.text(value) }, {  }) end
	--: is_function(command.tags, { String }, { OfDarcsSend })
	function command.hash(value) return made({ "--hash=" .. words.text(value) }, {  }) end
	--: is_function(command.hash, { String }, { OfDarcsSend })
	function command.no_deps() return made({ "--no-deps" }, {}) end
	--: is_function(command.no_deps, {  }, { OfDarcsSend })
	function command.auto_deps() return made({ "--auto-deps" }, {}) end
	--: is_function(command.auto_deps, {  }, { OfDarcsSend })
	function command.dont_prompt_for_dependencies() return made({ "--dont-prompt-for-dependencies" }, {}) end
	--: is_function(command.dont_prompt_for_dependencies, {  }, { OfDarcsSend })
	function command.prompt_deps() return made({ "--prompt-deps" }, {}) end
	--: is_function(command.prompt_deps, {  }, { OfDarcsSend })
	function command.prompt_for_dependencies() return made({ "--prompt-for-dependencies" }, {}) end
	--: is_function(command.prompt_for_dependencies, {  }, { OfDarcsSend })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfDarcsSend })
	function command.no_interactive() return made({ "--no-interactive" }, {}) end
	--: is_function(command.no_interactive, {  }, { OfDarcsSend })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfDarcsSend })
	function command.to(value) return made({ "--to=" .. words.text(value) }, {  }) end
	--: is_function(command.to, { String }, { OfDarcsSend })
	function command.cc(value) return made({ "--cc=" .. words.text(value) }, {  }) end
	--: is_function(command.cc, { String }, { OfDarcsSend })
	function command.from(value) return made({ "--from=" .. words.text(value) }, {  }) end
	--: is_function(command.from, { String }, { OfDarcsSend })
	function command.subject(value) return made({ "--subject=" .. words.text(value) }, {  }) end
	--: is_function(command.subject, { String }, { OfDarcsSend })
	function command.in_reply_to(value) return made({ "--in-reply-to=" .. words.text(value) }, {  }) end
	--: is_function(command.in_reply_to, { String }, { OfDarcsSend })
	function command.author(value) return made({ "--author=" .. words.text(value) }, {  }) end
	--: is_function(command.author, { String }, { OfDarcsSend })
	function command.charset(value) return made({ "--charset=" .. words.text(value) }, {  }) end
	--: is_function(command.charset, { String }, { OfDarcsSend })
	function command.mail() return made({ "--mail" }, {}) end
	--: is_function(command.mail, {  }, { OfDarcsSend })
	function command.sendmail_command(value) return made({ "--sendmail-command=" .. words.text(value) }, {  }) end
	--: is_function(command.sendmail_command, { String }, { OfDarcsSend })
	function command.output(value) return made({ "--output=" .. value.path }, { value }) end
	--: is_function(command.output, { Place }, { OfDarcsSend })
	function command.output_auto_name(value) if value then return made({ "--output-auto-name=" .. value.path }, { value }) end return made({ "--output-auto-name" }, {}) end
	--: is_function(command.output_auto_name, { Optional(Place) }, { OfDarcsSend })
	function command.sign() return made({ "--sign" }, {}) end
	--: is_function(command.sign, {  }, { OfDarcsSend })
	function command.sign_as(value) return made({ "--sign-as=" .. words.text(value) }, {  }) end
	--: is_function(command.sign_as, { String }, { OfDarcsSend })
	function command.sign_ssl(value) return made({ "--sign-ssl=" .. words.text(value) }, {  }) end
	--: is_function(command.sign_ssl, { String }, { OfDarcsSend })
	function command.dont_sign() return made({ "--dont-sign" }, {}) end
	--: is_function(command.dont_sign, {  }, { OfDarcsSend })
	function command.no_sign() return made({ "--no-sign" }, {}) end
	--: is_function(command.no_sign, {  }, { OfDarcsSend })
	function command.dry_run() return made({ "--dry-run" }, {}) end
	--: is_function(command.dry_run, {  }, { OfDarcsSend })
	function command.xml_output() return made({ "--xml-output" }, {}) end
	--: is_function(command.xml_output, {  }, { OfDarcsSend })
	function command.summary() return made({ "--summary" }, {}) end
	--: is_function(command.summary, {  }, { OfDarcsSend })
	function command.no_summary() return made({ "--no-summary" }, {}) end
	--: is_function(command.no_summary, {  }, { OfDarcsSend })
	function command.edit_description() return made({ "--edit-description" }, {}) end
	--: is_function(command.edit_description, {  }, { OfDarcsSend })
	function command.dont_edit_description() return made({ "--dont-edit-description" }, {}) end
	--: is_function(command.dont_edit_description, {  }, { OfDarcsSend })
	function command.no_edit_description() return made({ "--no-edit-description" }, {}) end
	--: is_function(command.no_edit_description, {  }, { OfDarcsSend })
	function command.set_default() return made({ "--set-default" }, {}) end
	--: is_function(command.set_default, {  }, { OfDarcsSend })
	function command.no_set_default() return made({ "--no-set-default" }, {}) end
	--: is_function(command.no_set_default, {  }, { OfDarcsSend })
	function command.inherit_default() return made({ "--inherit-default" }, {}) end
	--: is_function(command.inherit_default, {  }, { OfDarcsSend })
	function command.no_inherit_default() return made({ "--no-inherit-default" }, {}) end
	--: is_function(command.no_inherit_default, {  }, { OfDarcsSend })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsSend })
	function command.minimize() return made({ "--minimize" }, {}) end
	--: is_function(command.minimize, {  }, { OfDarcsSend })
	function command.no_minimize() return made({ "--no-minimize" }, {}) end
	--: is_function(command.no_minimize, {  }, { OfDarcsSend })
	function command.ignore_unrelated_repos() return made({ "--ignore-unrelated-repos" }, {}) end
	--: is_function(command.ignore_unrelated_repos, {  }, { OfDarcsSend })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsSend })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsSend })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsSend })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsSend })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsSend })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsSend })
	function command.logfile(value) return made({ "--logfile=" .. value.path }, { value }) end
	--: is_function(command.logfile, { Place }, { OfDarcsSend })
	function command.delete_logfile() return made({ "--delete-logfile" }, {}) end
	--: is_function(command.delete_logfile, {  }, { OfDarcsSend })
	function command.no_delete_logfile() return made({ "--no-delete-logfile" }, {}) end
	--: is_function(command.no_delete_logfile, {  }, { OfDarcsSend })
	function command.context(value) return made({ "--context=" .. value.path }, { value }) end
	--: is_function(command.context, { Place }, { OfDarcsSend })
	function command.reverse() return made({ "--reverse" }, {}) end
	--: is_function(command.reverse, {  }, { OfDarcsSend })
	function command.no_reverse() return made({ "--no-reverse" }, {}) end
	--: is_function(command.no_reverse, {  }, { OfDarcsSend })
	function command.remote_darcs(value) return made({ "--remote-darcs=" .. words.text(value) }, {  }) end
	--: is_function(command.remote_darcs, { String }, { OfDarcsSend })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsSend })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsSend })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsSend })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsSend })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsSend })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsSend })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsSend })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsSend })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsSend })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsSend })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsSend })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsSend })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsSend })
	M.send = command
end

--: OfDarcsSetpref = { is = "darcs setpref", words = List(String), places = List(Place) }
--: extends(OfDarcsSetpref, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs setpref", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsSetpref })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "setpref" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsSetpref) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsSetpref })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsSetpref })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsSetpref })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsSetpref })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsSetpref })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsSetpref })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsSetpref })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsSetpref })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsSetpref })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsSetpref })
	function command.umask(value) return made({ "--umask=" .. words.text(value) }, {  }) end
	--: is_function(command.umask, { String }, { OfDarcsSetpref })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsSetpref })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsSetpref })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsSetpref })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsSetpref })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsSetpref })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsSetpref })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsSetpref })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsSetpref })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsSetpref })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsSetpref })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsSetpref })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsSetpref })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsSetpref })
	M.setpref = command
end

--: OfDarcsShow = { is = "darcs show", words = List(String), places = List(Place) }
--: extends(OfDarcsShow, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs show", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsShow })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "show" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsShow) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsShow })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsShow })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsShow })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsShow })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsShow })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsShow })
	M.show = command
end

--: OfDarcsShowAuthors = { is = "darcs show authors", words = List(String), places = List(Place) }
--: extends(OfDarcsShowAuthors, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs show authors", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsShowAuthors })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "show", "authors" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsShowAuthors) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsShowAuthors })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsShowAuthors })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsShowAuthors })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsShowAuthors })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsShowAuthors })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsShowAuthors })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsShowAuthors })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsShowAuthors })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsShowAuthors })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsShowAuthors })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsShowAuthors })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsShowAuthors })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsShowAuthors })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsShowAuthors })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsShowAuthors })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsShowAuthors })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsShowAuthors })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsShowAuthors })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsShowAuthors })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsShowAuthors })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsShowAuthors })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsShowAuthors })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsShowAuthors })
	M.show_authors = command
end

--: OfDarcsShowContents = { is = "darcs show contents", words = List(String), places = List(Place) }
--: extends(OfDarcsShowContents, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs show contents", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsShowContents })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "show", "contents" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsShowContents) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsShowContents })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsShowContents })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsShowContents })
	function command.match(value) return made({ "--match=" .. words.text(value) }, {  }) end
	--: is_function(command.match, { String }, { OfDarcsShowContents })
	function command.patch(value) return made({ "--patch=" .. words.text(value) }, {  }) end
	--: is_function(command.patch, { String }, { OfDarcsShowContents })
	function command.hash(value) return made({ "--hash=" .. words.text(value) }, {  }) end
	--: is_function(command.hash, { String }, { OfDarcsShowContents })
	function command.tag(value) return made({ "--tag=" .. words.text(value) }, {  }) end
	--: is_function(command.tag, { String }, { OfDarcsShowContents })
	function command.index(value) return made({ "--index=" .. words.number(value) }, {  }) end
	--: is_function(command.index, { Number }, { OfDarcsShowContents })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsShowContents })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsShowContents })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsShowContents })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsShowContents })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsShowContents })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsShowContents })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsShowContents })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsShowContents })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsShowContents })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsShowContents })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsShowContents })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsShowContents })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsShowContents })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsShowContents })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsShowContents })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsShowContents })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsShowContents })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsShowContents })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsShowContents })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsShowContents })
	M.show_contents = command
end

--: OfDarcsShowDependencies = { is = "darcs show dependencies", words = List(String), places = List(Place) }
--: extends(OfDarcsShowDependencies, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs show dependencies", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsShowDependencies })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "show", "dependencies" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsShowDependencies) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsShowDependencies })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsShowDependencies })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsShowDependencies })
	function command.to_match(value) return made({ "--to-match=" .. words.text(value) }, {  }) end
	--: is_function(command.to_match, { String }, { OfDarcsShowDependencies })
	function command.to_patch(value) return made({ "--to-patch=" .. words.text(value) }, {  }) end
	--: is_function(command.to_patch, { String }, { OfDarcsShowDependencies })
	function command.to_hash(value) return made({ "--to-hash=" .. words.text(value) }, {  }) end
	--: is_function(command.to_hash, { String }, { OfDarcsShowDependencies })
	function command.to_tag(value) return made({ "--to-tag=" .. words.text(value) }, {  }) end
	--: is_function(command.to_tag, { String }, { OfDarcsShowDependencies })
	function command.from_match(value) return made({ "--from-match=" .. words.text(value) }, {  }) end
	--: is_function(command.from_match, { String }, { OfDarcsShowDependencies })
	function command.from_patch(value) return made({ "--from-patch=" .. words.text(value) }, {  }) end
	--: is_function(command.from_patch, { String }, { OfDarcsShowDependencies })
	function command.from_hash(value) return made({ "--from-hash=" .. words.text(value) }, {  }) end
	--: is_function(command.from_hash, { String }, { OfDarcsShowDependencies })
	function command.from_tag(value) return made({ "--from-tag=" .. words.text(value) }, {  }) end
	--: is_function(command.from_tag, { String }, { OfDarcsShowDependencies })
	function command.last(value) return made({ "--last=" .. words.number(value) }, {  }) end
	--: is_function(command.last, { Number }, { OfDarcsShowDependencies })
	function command.index(value) return made({ "--index=" .. words.text(value) }, {  }) end
	--: is_function(command.index, { String }, { OfDarcsShowDependencies })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsShowDependencies })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsShowDependencies })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsShowDependencies })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsShowDependencies })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsShowDependencies })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsShowDependencies })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsShowDependencies })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsShowDependencies })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsShowDependencies })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsShowDependencies })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsShowDependencies })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsShowDependencies })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsShowDependencies })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsShowDependencies })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsShowDependencies })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsShowDependencies })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsShowDependencies })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsShowDependencies })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsShowDependencies })
	M.show_dependencies = command
end

--: OfDarcsShowFiles = { is = "darcs show files", words = List(String), places = List(Place) }
--: extends(OfDarcsShowFiles, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs show files", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsShowFiles })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "show", "files" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsShowFiles) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsShowFiles })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsShowFiles })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsShowFiles })
	function command.files() return made({ "--files" }, {}) end
	--: is_function(command.files, {  }, { OfDarcsShowFiles })
	function command.no_files() return made({ "--no-files" }, {}) end
	--: is_function(command.no_files, {  }, { OfDarcsShowFiles })
	function command.directories() return made({ "--directories" }, {}) end
	--: is_function(command.directories, {  }, { OfDarcsShowFiles })
	function command.no_directories() return made({ "--no-directories" }, {}) end
	--: is_function(command.no_directories, {  }, { OfDarcsShowFiles })
	function command.pending() return made({ "--pending" }, {}) end
	--: is_function(command.pending, {  }, { OfDarcsShowFiles })
	function command.no_pending() return made({ "--no-pending" }, {}) end
	--: is_function(command.no_pending, {  }, { OfDarcsShowFiles })
	function command.null() return made({ "--null" }, {}) end
	--: is_function(command.null, {  }, { OfDarcsShowFiles })
	function command.match(value) return made({ "--match=" .. words.text(value) }, {  }) end
	--: is_function(command.match, { String }, { OfDarcsShowFiles })
	function command.patch(value) return made({ "--patch=" .. words.text(value) }, {  }) end
	--: is_function(command.patch, { String }, { OfDarcsShowFiles })
	function command.hash(value) return made({ "--hash=" .. words.text(value) }, {  }) end
	--: is_function(command.hash, { String }, { OfDarcsShowFiles })
	function command.tag(value) return made({ "--tag=" .. words.text(value) }, {  }) end
	--: is_function(command.tag, { String }, { OfDarcsShowFiles })
	function command.index(value) return made({ "--index=" .. words.number(value) }, {  }) end
	--: is_function(command.index, { Number }, { OfDarcsShowFiles })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsShowFiles })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsShowFiles })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsShowFiles })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsShowFiles })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsShowFiles })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsShowFiles })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsShowFiles })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsShowFiles })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsShowFiles })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsShowFiles })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsShowFiles })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsShowFiles })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsShowFiles })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsShowFiles })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsShowFiles })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsShowFiles })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsShowFiles })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsShowFiles })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsShowFiles })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsShowFiles })
	M.show_files = command
end

--: OfDarcsShowIndex = { is = "darcs show index", words = List(String), places = List(Place) }
--: extends(OfDarcsShowIndex, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs show index", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsShowIndex })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "show", "index" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsShowIndex) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsShowIndex })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsShowIndex })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsShowIndex })
	function command.null() return made({ "--null" }, {}) end
	--: is_function(command.null, {  }, { OfDarcsShowIndex })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsShowIndex })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsShowIndex })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsShowIndex })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsShowIndex })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsShowIndex })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsShowIndex })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsShowIndex })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsShowIndex })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsShowIndex })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsShowIndex })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsShowIndex })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsShowIndex })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsShowIndex })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsShowIndex })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsShowIndex })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsShowIndex })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsShowIndex })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsShowIndex })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsShowIndex })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsShowIndex })
	M.show_index = command
end

--: OfDarcsShowPatchIndex = { is = "darcs show patch-index", words = List(String), places = List(Place) }
--: extends(OfDarcsShowPatchIndex, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs show patch-index", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsShowPatchIndex })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "show", "patch-index" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsShowPatchIndex) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsShowPatchIndex })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsShowPatchIndex })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsShowPatchIndex })
	function command.null() return made({ "--null" }, {}) end
	--: is_function(command.null, {  }, { OfDarcsShowPatchIndex })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsShowPatchIndex })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsShowPatchIndex })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsShowPatchIndex })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsShowPatchIndex })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsShowPatchIndex })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsShowPatchIndex })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsShowPatchIndex })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsShowPatchIndex })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsShowPatchIndex })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsShowPatchIndex })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsShowPatchIndex })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsShowPatchIndex })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsShowPatchIndex })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsShowPatchIndex })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsShowPatchIndex })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsShowPatchIndex })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsShowPatchIndex })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsShowPatchIndex })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsShowPatchIndex })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsShowPatchIndex })
	M.show_patch_index = command
end

--: OfDarcsShowPristine = { is = "darcs show pristine", words = List(String), places = List(Place) }
--: extends(OfDarcsShowPristine, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs show pristine", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsShowPristine })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "show", "pristine" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsShowPristine) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsShowPristine })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsShowPristine })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsShowPristine })
	function command.null() return made({ "--null" }, {}) end
	--: is_function(command.null, {  }, { OfDarcsShowPristine })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsShowPristine })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsShowPristine })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsShowPristine })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsShowPristine })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsShowPristine })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsShowPristine })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsShowPristine })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsShowPristine })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsShowPristine })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsShowPristine })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsShowPristine })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsShowPristine })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsShowPristine })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsShowPristine })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsShowPristine })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsShowPristine })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsShowPristine })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsShowPristine })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsShowPristine })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsShowPristine })
	M.show_pristine = command
end

--: OfDarcsShowRepo = { is = "darcs show repo", words = List(String), places = List(Place) }
--: extends(OfDarcsShowRepo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs show repo", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsShowRepo })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "show", "repo" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsShowRepo) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsShowRepo })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsShowRepo })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsShowRepo })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsShowRepo })
	function command.xml_output() return made({ "--xml-output" }, {}) end
	--: is_function(command.xml_output, {  }, { OfDarcsShowRepo })
	function command.enum_patches() return made({ "--enum-patches" }, {}) end
	--: is_function(command.enum_patches, {  }, { OfDarcsShowRepo })
	function command.no_enum_patches() return made({ "--no-enum-patches" }, {}) end
	--: is_function(command.no_enum_patches, {  }, { OfDarcsShowRepo })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsShowRepo })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsShowRepo })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsShowRepo })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsShowRepo })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsShowRepo })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsShowRepo })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsShowRepo })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsShowRepo })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsShowRepo })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsShowRepo })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsShowRepo })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsShowRepo })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsShowRepo })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsShowRepo })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsShowRepo })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsShowRepo })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsShowRepo })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsShowRepo })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsShowRepo })
	M.show_repo = command
end

--: OfDarcsShowTags = { is = "darcs show tags", words = List(String), places = List(Place) }
--: extends(OfDarcsShowTags, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs show tags", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsShowTags })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "show", "tags" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsShowTags) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsShowTags })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsShowTags })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsShowTags })
	function command.repo(value) return made({ "--repo=" .. words.text(value) }, {  }) end
	--: is_function(command.repo, { String }, { OfDarcsShowTags })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsShowTags })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsShowTags })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsShowTags })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsShowTags })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsShowTags })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsShowTags })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsShowTags })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsShowTags })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsShowTags })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsShowTags })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsShowTags })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsShowTags })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsShowTags })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsShowTags })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsShowTags })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsShowTags })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsShowTags })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsShowTags })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsShowTags })
	M.show_tags = command
end

--: OfDarcsTag = { is = "darcs tag", words = List(String), places = List(Place) }
--: extends(OfDarcsTag, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs tag", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsTag })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "tag" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsTag) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsTag })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsTag })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsTag })
	function command.name(value) return made({ "--name=" .. words.text(value) }, {  }) end
	--: is_function(command.name, { String }, { OfDarcsTag })
	function command.author(value) return made({ "--author=" .. words.text(value) }, {  }) end
	--: is_function(command.author, { String }, { OfDarcsTag })
	function command.pipe() return made({ "--pipe" }, {}) end
	--: is_function(command.pipe, {  }, { OfDarcsTag })
	function command.edit_long_comment() return made({ "--edit-long-comment" }, {}) end
	--: is_function(command.edit_long_comment, {  }, { OfDarcsTag })
	function command.skip_long_comment() return made({ "--skip-long-comment" }, {}) end
	--: is_function(command.skip_long_comment, {  }, { OfDarcsTag })
	function command.prompt_long_comment() return made({ "--prompt-long-comment" }, {}) end
	--: is_function(command.prompt_long_comment, {  }, { OfDarcsTag })
	function command.ask_deps() return made({ "--ask-deps" }, {}) end
	--: is_function(command.ask_deps, {  }, { OfDarcsTag })
	function command.no_ask_deps() return made({ "--no-ask-deps" }, {}) end
	--: is_function(command.no_ask_deps, {  }, { OfDarcsTag })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsTag })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsTag })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsTag })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsTag })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsTag })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsTag })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsTag })
	function command.umask(value) return made({ "--umask=" .. words.text(value) }, {  }) end
	--: is_function(command.umask, { String }, { OfDarcsTag })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsTag })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsTag })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsTag })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsTag })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsTag })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsTag })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsTag })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsTag })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsTag })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsTag })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsTag })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsTag })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsTag })
	M.tag = command
end

--: OfDarcsTest = { is = "darcs test", words = List(String), places = List(Place) }
--: extends(OfDarcsTest, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs test", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsTest })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "test" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsTest) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsTest })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsTest })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsTest })
	function command.once() return made({ "--once" }, {}) end
	--: is_function(command.once, {  }, { OfDarcsTest })
	function command.linear() return made({ "--linear" }, {}) end
	--: is_function(command.linear, {  }, { OfDarcsTest })
	function command.backoff() return made({ "--backoff" }, {}) end
	--: is_function(command.backoff, {  }, { OfDarcsTest })
	function command.bisect() return made({ "--bisect" }, {}) end
	--: is_function(command.bisect, {  }, { OfDarcsTest })
	function command.leave_test_directory() return made({ "--leave-test-directory" }, {}) end
	--: is_function(command.leave_test_directory, {  }, { OfDarcsTest })
	function command.remove_test_directory() return made({ "--remove-test-directory" }, {}) end
	--: is_function(command.remove_test_directory, {  }, { OfDarcsTest })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsTest })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsTest })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsTest })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsTest })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsTest })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsTest })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsTest })
	function command.set_scripts_executable() return made({ "--set-scripts-executable" }, {}) end
	--: is_function(command.set_scripts_executable, {  }, { OfDarcsTest })
	function command.dont_set_scripts_executable() return made({ "--dont-set-scripts-executable" }, {}) end
	--: is_function(command.dont_set_scripts_executable, {  }, { OfDarcsTest })
	function command.no_set_scripts_executable() return made({ "--no-set-scripts-executable" }, {}) end
	--: is_function(command.no_set_scripts_executable, {  }, { OfDarcsTest })
	function command.shrink_failure() return made({ "--shrink-failure" }, {}) end
	--: is_function(command.shrink_failure, {  }, { OfDarcsTest })
	function command.no_shrink_failure() return made({ "--no-shrink-failure" }, {}) end
	--: is_function(command.no_shrink_failure, {  }, { OfDarcsTest })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsTest })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsTest })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsTest })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsTest })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsTest })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsTest })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsTest })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsTest })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsTest })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsTest })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsTest })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsTest })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsTest })
	M.test = command
end

--: OfDarcsUnrecord = { is = "darcs unrecord", words = List(String), places = List(Place) }
--: extends(OfDarcsUnrecord, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs unrecord", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsUnrecord })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "unrecord" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsUnrecord) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsUnrecord })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsUnrecord })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsUnrecord })
	function command.not_in_remote(value) if value then return made({ "--not-in-remote=" .. words.text(value) }, {  }) end return made({ "--not-in-remote" }, {}) end
	--: is_function(command.not_in_remote, { Optional(String) }, { OfDarcsUnrecord })
	function command.from_match(value) return made({ "--from-match=" .. words.text(value) }, {  }) end
	--: is_function(command.from_match, { String }, { OfDarcsUnrecord })
	function command.from_patch(value) return made({ "--from-patch=" .. words.text(value) }, {  }) end
	--: is_function(command.from_patch, { String }, { OfDarcsUnrecord })
	function command.from_hash(value) return made({ "--from-hash=" .. words.text(value) }, {  }) end
	--: is_function(command.from_hash, { String }, { OfDarcsUnrecord })
	function command.from_tag(value) return made({ "--from-tag=" .. words.text(value) }, {  }) end
	--: is_function(command.from_tag, { String }, { OfDarcsUnrecord })
	function command.last(value) return made({ "--last=" .. words.number(value) }, {  }) end
	--: is_function(command.last, { Number }, { OfDarcsUnrecord })
	function command.matches(value) return made({ "--matches=" .. words.text(value) }, {  }) end
	--: is_function(command.matches, { String }, { OfDarcsUnrecord })
	function command.patches(value) return made({ "--patches=" .. words.text(value) }, {  }) end
	--: is_function(command.patches, { String }, { OfDarcsUnrecord })
	function command.tags(value) return made({ "--tags=" .. words.text(value) }, {  }) end
	--: is_function(command.tags, { String }, { OfDarcsUnrecord })
	function command.hash(value) return made({ "--hash=" .. words.text(value) }, {  }) end
	--: is_function(command.hash, { String }, { OfDarcsUnrecord })
	function command.no_deps() return made({ "--no-deps" }, {}) end
	--: is_function(command.no_deps, {  }, { OfDarcsUnrecord })
	function command.auto_deps() return made({ "--auto-deps" }, {}) end
	--: is_function(command.auto_deps, {  }, { OfDarcsUnrecord })
	function command.dont_prompt_for_dependencies() return made({ "--dont-prompt-for-dependencies" }, {}) end
	--: is_function(command.dont_prompt_for_dependencies, {  }, { OfDarcsUnrecord })
	function command.prompt_deps() return made({ "--prompt-deps" }, {}) end
	--: is_function(command.prompt_deps, {  }, { OfDarcsUnrecord })
	function command.prompt_for_dependencies() return made({ "--prompt-for-dependencies" }, {}) end
	--: is_function(command.prompt_for_dependencies, {  }, { OfDarcsUnrecord })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfDarcsUnrecord })
	function command.no_interactive() return made({ "--no-interactive" }, {}) end
	--: is_function(command.no_interactive, {  }, { OfDarcsUnrecord })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfDarcsUnrecord })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsUnrecord })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsUnrecord })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsUnrecord })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsUnrecord })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsUnrecord })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsUnrecord })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsUnrecord })
	function command.umask(value) return made({ "--umask=" .. words.text(value) }, {  }) end
	--: is_function(command.umask, { String }, { OfDarcsUnrecord })
	function command.reverse() return made({ "--reverse" }, {}) end
	--: is_function(command.reverse, {  }, { OfDarcsUnrecord })
	function command.no_reverse() return made({ "--no-reverse" }, {}) end
	--: is_function(command.no_reverse, {  }, { OfDarcsUnrecord })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsUnrecord })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsUnrecord })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsUnrecord })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsUnrecord })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsUnrecord })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsUnrecord })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsUnrecord })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsUnrecord })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsUnrecord })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsUnrecord })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsUnrecord })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsUnrecord })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsUnrecord })
	M.unrecord = command
end

--: OfDarcsUnrevert = { is = "darcs unrevert", words = List(String), places = List(Place) }
--: extends(OfDarcsUnrevert, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs unrevert", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsUnrevert })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "unrevert" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsUnrevert) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsUnrevert })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsUnrevert })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsUnrevert })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfDarcsUnrevert })
	function command.no_interactive() return made({ "--no-interactive" }, {}) end
	--: is_function(command.no_interactive, {  }, { OfDarcsUnrevert })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfDarcsUnrevert })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsUnrevert })
	function command.myers() return made({ "--myers" }, {}) end
	--: is_function(command.myers, {  }, { OfDarcsUnrevert })
	function command.patience() return made({ "--patience" }, {}) end
	--: is_function(command.patience, {  }, { OfDarcsUnrevert })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsUnrevert })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsUnrevert })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsUnrevert })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsUnrevert })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsUnrevert })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsUnrevert })
	function command.umask(value) return made({ "--umask=" .. words.text(value) }, {  }) end
	--: is_function(command.umask, { String }, { OfDarcsUnrevert })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsUnrevert })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsUnrevert })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsUnrevert })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsUnrevert })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsUnrevert })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsUnrevert })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsUnrevert })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsUnrevert })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsUnrevert })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsUnrevert })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsUnrevert })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsUnrevert })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsUnrevert })
	M.unrevert = command
end

--: OfDarcsWhatsnew = { is = "darcs whatsnew", words = List(String), places = List(Place) }
--: extends(OfDarcsWhatsnew, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "darcs whatsnew", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfDarcsWhatsnew })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("darcs", { "whatsnew" }, list)
	 end
	--: is_function(command.call, { List(OfDarcsWhatsnew) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfDarcsWhatsnew })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfDarcsWhatsnew })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfDarcsWhatsnew })
	function command.summary() return made({ "--summary" }, {}) end
	--: is_function(command.summary, {  }, { OfDarcsWhatsnew })
	function command.no_summary() return made({ "--no-summary" }, {}) end
	--: is_function(command.no_summary, {  }, { OfDarcsWhatsnew })
	function command.unified() return made({ "--unified" }, {}) end
	--: is_function(command.unified, {  }, { OfDarcsWhatsnew })
	function command.no_unified() return made({ "--no-unified" }, {}) end
	--: is_function(command.no_unified, {  }, { OfDarcsWhatsnew })
	function command.human_readable() return made({ "--human-readable" }, {}) end
	--: is_function(command.human_readable, {  }, { OfDarcsWhatsnew })
	function command.machine_readable() return made({ "--machine-readable" }, {}) end
	--: is_function(command.machine_readable, {  }, { OfDarcsWhatsnew })
	function command.dont_look_for_adds() return made({ "--dont-look-for-adds" }, {}) end
	--: is_function(command.dont_look_for_adds, {  }, { OfDarcsWhatsnew })
	function command.no_look_for_adds() return made({ "--no-look-for-adds" }, {}) end
	--: is_function(command.no_look_for_adds, {  }, { OfDarcsWhatsnew })
	function command.look_for_adds() return made({ "--look-for-adds" }, {}) end
	--: is_function(command.look_for_adds, {  }, { OfDarcsWhatsnew })
	function command.boring() return made({ "--boring" }, {}) end
	--: is_function(command.boring, {  }, { OfDarcsWhatsnew })
	function command.look_for_replaces() return made({ "--look-for-replaces" }, {}) end
	--: is_function(command.look_for_replaces, {  }, { OfDarcsWhatsnew })
	function command.dont_look_for_replaces() return made({ "--dont-look-for-replaces" }, {}) end
	--: is_function(command.dont_look_for_replaces, {  }, { OfDarcsWhatsnew })
	function command.no_look_for_replaces() return made({ "--no-look-for-replaces" }, {}) end
	--: is_function(command.no_look_for_replaces, {  }, { OfDarcsWhatsnew })
	function command.look_for_moves() return made({ "--look-for-moves" }, {}) end
	--: is_function(command.look_for_moves, {  }, { OfDarcsWhatsnew })
	function command.dont_look_for_moves() return made({ "--dont-look-for-moves" }, {}) end
	--: is_function(command.dont_look_for_moves, {  }, { OfDarcsWhatsnew })
	function command.no_look_for_moves() return made({ "--no-look-for-moves" }, {}) end
	--: is_function(command.no_look_for_moves, {  }, { OfDarcsWhatsnew })
	function command.myers() return made({ "--myers" }, {}) end
	--: is_function(command.myers, {  }, { OfDarcsWhatsnew })
	function command.patience() return made({ "--patience" }, {}) end
	--: is_function(command.patience, {  }, { OfDarcsWhatsnew })
	function command.repodir(value) return made({ "--repodir=" .. value.path }, { value }) end
	--: is_function(command.repodir, { Place }, { OfDarcsWhatsnew })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfDarcsWhatsnew })
	function command.no_interactive() return made({ "--no-interactive" }, {}) end
	--: is_function(command.no_interactive, {  }, { OfDarcsWhatsnew })
	function command.interactive() return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfDarcsWhatsnew })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfDarcsWhatsnew })
	function command.list_options() return made({ "--list-options" }, {}) end
	--: is_function(command.list_options, {  }, { OfDarcsWhatsnew })
	function command.disable() return made({ "--disable" }, {}) end
	--: is_function(command.disable, {  }, { OfDarcsWhatsnew })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfDarcsWhatsnew })
	function command.standard_verbosity() return made({ "--standard-verbosity" }, {}) end
	--: is_function(command.standard_verbosity, {  }, { OfDarcsWhatsnew })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfDarcsWhatsnew })
	function command.no_cache() return made({ "--no-cache" }, {}) end
	--: is_function(command.no_cache, {  }, { OfDarcsWhatsnew })
	function command.ignore_times() return made({ "--ignore-times" }, {}) end
	--: is_function(command.ignore_times, {  }, { OfDarcsWhatsnew })
	function command.no_ignore_times() return made({ "--no-ignore-times" }, {}) end
	--: is_function(command.no_ignore_times, {  }, { OfDarcsWhatsnew })
	function command.prehook(value) return made({ "--prehook=" .. words.text(value) }, {  }) end
	--: is_function(command.prehook, { String }, { OfDarcsWhatsnew })
	function command.no_prehook() return made({ "--no-prehook" }, {}) end
	--: is_function(command.no_prehook, {  }, { OfDarcsWhatsnew })
	function command.prompt_prehook() return made({ "--prompt-prehook" }, {}) end
	--: is_function(command.prompt_prehook, {  }, { OfDarcsWhatsnew })
	function command.run_prehook() return made({ "--run-prehook" }, {}) end
	--: is_function(command.run_prehook, {  }, { OfDarcsWhatsnew })
	function command.posthook(value) return made({ "--posthook=" .. words.text(value) }, {  }) end
	--: is_function(command.posthook, { String }, { OfDarcsWhatsnew })
	function command.no_posthook() return made({ "--no-posthook" }, {}) end
	--: is_function(command.no_posthook, {  }, { OfDarcsWhatsnew })
	function command.prompt_posthook() return made({ "--prompt-posthook" }, {}) end
	--: is_function(command.prompt_posthook, {  }, { OfDarcsWhatsnew })
	function command.run_posthook() return made({ "--run-posthook" }, {}) end
	--: is_function(command.run_posthook, {  }, { OfDarcsWhatsnew })
	function command.debug() return made({ "--debug" }, {}) end
	--: is_function(command.debug, {  }, { OfDarcsWhatsnew })
	function command.timings() return made({ "--timings" }, {}) end
	--: is_function(command.timings, {  }, { OfDarcsWhatsnew })
	M.whatsnew = command
end

return M
