-- Made by lua/commands/from_manuals/write_lua.lua from 64 sources, darcs add.help to darcs whatsnew.help. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfDarcs = { is = "darcs", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcs, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcs)
		return { is = "darcs", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcs))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcs)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcs)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcs)
		return made({ words.checked_text(value) }, {})
	end
	M.itself = command
end

--: OfDarcsAdd = { is = "darcs add", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsAdd, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsAdd)
		return { is = "darcs add", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsAdd))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "add" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsAdd)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsAdd)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsAdd)
		return made({ words.checked_text(value) }, {})
	end
	function command.boring()
		--: returns(OfDarcsAdd)
		return made({ "--boring" }, {})
	end
	function command.no_boring()
		--: returns(OfDarcsAdd)
		return made({ "--no-boring" }, {})
	end
	function command.case_ok()
		--: returns(OfDarcsAdd)
		return made({ "--case-ok" }, {})
	end
	function command.no_case_ok()
		--: returns(OfDarcsAdd)
		return made({ "--no-case-ok" }, {})
	end
	function command.reserved_ok()
		--: returns(OfDarcsAdd)
		return made({ "--reserved-ok" }, {})
	end
	function command.no_reserved_ok()
		--: returns(OfDarcsAdd)
		return made({ "--no-reserved-ok" }, {})
	end
	function command.recursive()
		--: returns(OfDarcsAdd)
		return made({ "--recursive" }, {})
	end
	function command.not_recursive()
		--: returns(OfDarcsAdd)
		return made({ "--not-recursive" }, {})
	end
	function command.no_recursive()
		--: returns(OfDarcsAdd)
		return made({ "--no-recursive" }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsAdd)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.dry_run()
		--: returns(OfDarcsAdd)
		return made({ "--dry-run" }, {})
	end
	function command.help()
		--: returns(OfDarcsAdd)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsAdd)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsAdd)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsAdd)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsAdd)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsAdd)
		return made({ "--verbose" }, {})
	end
	function command.umask(value)
		--: is(value, String)
		--: returns(OfDarcsAdd)
		return made({ "--umask=" .. words.checked_text(value) }, {  })
	end
	function command.no_cache()
		--: returns(OfDarcsAdd)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsAdd)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsAdd)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsAdd)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsAdd)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsAdd)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsAdd)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsAdd)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsAdd)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsAdd)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsAdd)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsAdd)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsAdd)
		return made({ "--timings" }, {})
	end
	M.add = command
end

--: OfDarcsAmend = { is = "darcs amend", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsAmend, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsAmend)
		return { is = "darcs amend", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsAmend))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "amend" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsAmend)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsAmend)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsAmend)
		return made({ words.checked_text(value) }, {})
	end
	function command.unrecord()
		--: returns(OfDarcsAmend)
		return made({ "--unrecord" }, {})
	end
	function command.record()
		--: returns(OfDarcsAmend)
		return made({ "--record" }, {})
	end
	function command.not_in_remote(value)
		--: is(value, Optional(String))
		--: returns(OfDarcsAmend)
		if value then return made({ "--not-in-remote=" .. words.checked_text(value) }, {  }) end return made({ "--not-in-remote" }, {})
	end
	function command.match(value)
		--: is(value, String)
		--: returns(OfDarcsAmend)
		return made({ "--match=" .. words.checked_text(value) }, {  })
	end
	function command.patch(value)
		--: is(value, String)
		--: returns(OfDarcsAmend)
		return made({ "--patch=" .. words.checked_text(value) }, {  })
	end
	function command.hash(value)
		--: is(value, String)
		--: returns(OfDarcsAmend)
		return made({ "--hash=" .. words.checked_text(value) }, {  })
	end
	function command.test()
		--: returns(OfDarcsAmend)
		return made({ "--test" }, {})
	end
	function command.no_test()
		--: returns(OfDarcsAmend)
		return made({ "--no-test" }, {})
	end
	function command.leave_test_directory()
		--: returns(OfDarcsAmend)
		return made({ "--leave-test-directory" }, {})
	end
	function command.remove_test_directory()
		--: returns(OfDarcsAmend)
		return made({ "--remove-test-directory" }, {})
	end
	function command.all()
		--: returns(OfDarcsAmend)
		return made({ "--all" }, {})
	end
	function command.no_interactive()
		--: returns(OfDarcsAmend)
		return made({ "--no-interactive" }, {})
	end
	function command.interactive()
		--: returns(OfDarcsAmend)
		return made({ "--interactive" }, {})
	end
	function command.author(value)
		--: is(value, String)
		--: returns(OfDarcsAmend)
		return made({ "--author=" .. words.checked_text(value) }, {  })
	end
	function command.select_author()
		--: returns(OfDarcsAmend)
		return made({ "--select-author" }, {})
	end
	function command.name(value)
		--: is(value, String)
		--: returns(OfDarcsAmend)
		return made({ "--name=" .. words.checked_text(value) }, {  })
	end
	function command.ask_deps()
		--: returns(OfDarcsAmend)
		return made({ "--ask-deps" }, {})
	end
	function command.no_ask_deps()
		--: returns(OfDarcsAmend)
		return made({ "--no-ask-deps" }, {})
	end
	function command.edit_long_comment()
		--: returns(OfDarcsAmend)
		return made({ "--edit-long-comment" }, {})
	end
	function command.skip_long_comment()
		--: returns(OfDarcsAmend)
		return made({ "--skip-long-comment" }, {})
	end
	function command.prompt_long_comment()
		--: returns(OfDarcsAmend)
		return made({ "--prompt-long-comment" }, {})
	end
	function command.keep_date()
		--: returns(OfDarcsAmend)
		return made({ "--keep-date" }, {})
	end
	function command.no_keep_date()
		--: returns(OfDarcsAmend)
		return made({ "--no-keep-date" }, {})
	end
	function command.dont_look_for_adds()
		--: returns(OfDarcsAmend)
		return made({ "--dont-look-for-adds" }, {})
	end
	function command.no_look_for_adds()
		--: returns(OfDarcsAmend)
		return made({ "--no-look-for-adds" }, {})
	end
	function command.look_for_adds()
		--: returns(OfDarcsAmend)
		return made({ "--look-for-adds" }, {})
	end
	function command.boring()
		--: returns(OfDarcsAmend)
		return made({ "--boring" }, {})
	end
	function command.look_for_replaces()
		--: returns(OfDarcsAmend)
		return made({ "--look-for-replaces" }, {})
	end
	function command.dont_look_for_replaces()
		--: returns(OfDarcsAmend)
		return made({ "--dont-look-for-replaces" }, {})
	end
	function command.no_look_for_replaces()
		--: returns(OfDarcsAmend)
		return made({ "--no-look-for-replaces" }, {})
	end
	function command.look_for_moves()
		--: returns(OfDarcsAmend)
		return made({ "--look-for-moves" }, {})
	end
	function command.dont_look_for_moves()
		--: returns(OfDarcsAmend)
		return made({ "--dont-look-for-moves" }, {})
	end
	function command.no_look_for_moves()
		--: returns(OfDarcsAmend)
		return made({ "--no-look-for-moves" }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsAmend)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.myers()
		--: returns(OfDarcsAmend)
		return made({ "--myers" }, {})
	end
	function command.patience()
		--: returns(OfDarcsAmend)
		return made({ "--patience" }, {})
	end
	function command.help()
		--: returns(OfDarcsAmend)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsAmend)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsAmend)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsAmend)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsAmend)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsAmend)
		return made({ "--verbose" }, {})
	end
	function command.umask(value)
		--: is(value, String)
		--: returns(OfDarcsAmend)
		return made({ "--umask=" .. words.checked_text(value) }, {  })
	end
	function command.set_scripts_executable()
		--: returns(OfDarcsAmend)
		return made({ "--set-scripts-executable" }, {})
	end
	function command.dont_set_scripts_executable()
		--: returns(OfDarcsAmend)
		return made({ "--dont-set-scripts-executable" }, {})
	end
	function command.no_set_scripts_executable()
		--: returns(OfDarcsAmend)
		return made({ "--no-set-scripts-executable" }, {})
	end
	function command.no_cache()
		--: returns(OfDarcsAmend)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsAmend)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsAmend)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsAmend)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsAmend)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsAmend)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsAmend)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsAmend)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsAmend)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsAmend)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsAmend)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsAmend)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsAmend)
		return made({ "--timings" }, {})
	end
	M.amend = command
end

--: OfDarcsAnnotate = { is = "darcs annotate", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsAnnotate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsAnnotate)
		return { is = "darcs annotate", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsAnnotate))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "annotate" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsAnnotate)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsAnnotate)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsAnnotate)
		return made({ words.checked_text(value) }, {})
	end
	function command.human_readable()
		--: returns(OfDarcsAnnotate)
		return made({ "--human-readable" }, {})
	end
	function command.machine_readable()
		--: returns(OfDarcsAnnotate)
		return made({ "--machine-readable" }, {})
	end
	function command.match(value)
		--: is(value, String)
		--: returns(OfDarcsAnnotate)
		return made({ "--match=" .. words.checked_text(value) }, {  })
	end
	function command.patch(value)
		--: is(value, String)
		--: returns(OfDarcsAnnotate)
		return made({ "--patch=" .. words.checked_text(value) }, {  })
	end
	function command.hash(value)
		--: is(value, String)
		--: returns(OfDarcsAnnotate)
		return made({ "--hash=" .. words.checked_text(value) }, {  })
	end
	function command.tag(value)
		--: is(value, String)
		--: returns(OfDarcsAnnotate)
		return made({ "--tag=" .. words.checked_text(value) }, {  })
	end
	function command.index(value)
		--: is(value, Number)
		--: returns(OfDarcsAnnotate)
		return made({ "--index=" .. words.text_from_number(value) }, {  })
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsAnnotate)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.help()
		--: returns(OfDarcsAnnotate)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsAnnotate)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsAnnotate)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsAnnotate)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsAnnotate)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsAnnotate)
		return made({ "--verbose" }, {})
	end
	function command.with_patch_index()
		--: returns(OfDarcsAnnotate)
		return made({ "--with-patch-index" }, {})
	end
	function command.no_patch_index()
		--: returns(OfDarcsAnnotate)
		return made({ "--no-patch-index" }, {})
	end
	function command.no_cache()
		--: returns(OfDarcsAnnotate)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsAnnotate)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsAnnotate)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsAnnotate)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsAnnotate)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsAnnotate)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsAnnotate)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsAnnotate)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsAnnotate)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsAnnotate)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsAnnotate)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsAnnotate)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsAnnotate)
		return made({ "--timings" }, {})
	end
	M.annotate = command
end

--: OfDarcsApply = { is = "darcs apply", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsApply, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsApply)
		return { is = "darcs apply", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsApply))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "apply" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsApply)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsApply)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsApply)
		return made({ words.checked_text(value) }, {})
	end
	function command.verify(value)
		--: is(value, String)
		--: returns(OfDarcsApply)
		return made({ "--verify=" .. words.checked_text(value) }, {  })
	end
	function command.verify_ssl(value)
		--: is(value, String)
		--: returns(OfDarcsApply)
		return made({ "--verify-ssl=" .. words.checked_text(value) }, {  })
	end
	function command.no_verify()
		--: returns(OfDarcsApply)
		return made({ "--no-verify" }, {})
	end
	function command.reorder_patches()
		--: returns(OfDarcsApply)
		return made({ "--reorder-patches" }, {})
	end
	function command.no_reorder_patches()
		--: returns(OfDarcsApply)
		return made({ "--no-reorder-patches" }, {})
	end
	function command.all()
		--: returns(OfDarcsApply)
		return made({ "--all" }, {})
	end
	function command.no_interactive()
		--: returns(OfDarcsApply)
		return made({ "--no-interactive" }, {})
	end
	function command.interactive()
		--: returns(OfDarcsApply)
		return made({ "--interactive" }, {})
	end
	function command.dry_run()
		--: returns(OfDarcsApply)
		return made({ "--dry-run" }, {})
	end
	function command.xml_output()
		--: returns(OfDarcsApply)
		return made({ "--xml-output" }, {})
	end
	function command.matches(value)
		--: is(value, String)
		--: returns(OfDarcsApply)
		return made({ "--matches=" .. words.checked_text(value) }, {  })
	end
	function command.patches(value)
		--: is(value, String)
		--: returns(OfDarcsApply)
		return made({ "--patches=" .. words.checked_text(value) }, {  })
	end
	function command.tags(value)
		--: is(value, String)
		--: returns(OfDarcsApply)
		return made({ "--tags=" .. words.checked_text(value) }, {  })
	end
	function command.hash(value)
		--: is(value, String)
		--: returns(OfDarcsApply)
		return made({ "--hash=" .. words.checked_text(value) }, {  })
	end
	function command.mark_conflicts()
		--: returns(OfDarcsApply)
		return made({ "--mark-conflicts" }, {})
	end
	function command.allow_conflicts()
		--: returns(OfDarcsApply)
		return made({ "--allow-conflicts" }, {})
	end
	function command.external_merge(value)
		--: is(value, String)
		--: returns(OfDarcsApply)
		return made({ "--external-merge=" .. words.checked_text(value) }, {  })
	end
	function command.dont_allow_conflicts()
		--: returns(OfDarcsApply)
		return made({ "--dont-allow-conflicts" }, {})
	end
	function command.no_allow_conflicts()
		--: returns(OfDarcsApply)
		return made({ "--no-allow-conflicts" }, {})
	end
	function command.no_resolve_conflicts()
		--: returns(OfDarcsApply)
		return made({ "--no-resolve-conflicts" }, {})
	end
	function command.skip_conflicts()
		--: returns(OfDarcsApply)
		return made({ "--skip-conflicts" }, {})
	end
	function command.test()
		--: returns(OfDarcsApply)
		return made({ "--test" }, {})
	end
	function command.no_test()
		--: returns(OfDarcsApply)
		return made({ "--no-test" }, {})
	end
	function command.leave_test_directory()
		--: returns(OfDarcsApply)
		return made({ "--leave-test-directory" }, {})
	end
	function command.remove_test_directory()
		--: returns(OfDarcsApply)
		return made({ "--remove-test-directory" }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsApply)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.myers()
		--: returns(OfDarcsApply)
		return made({ "--myers" }, {})
	end
	function command.patience()
		--: returns(OfDarcsApply)
		return made({ "--patience" }, {})
	end
	function command.help()
		--: returns(OfDarcsApply)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsApply)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsApply)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsApply)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsApply)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsApply)
		return made({ "--verbose" }, {})
	end
	function command.set_scripts_executable()
		--: returns(OfDarcsApply)
		return made({ "--set-scripts-executable" }, {})
	end
	function command.dont_set_scripts_executable()
		--: returns(OfDarcsApply)
		return made({ "--dont-set-scripts-executable" }, {})
	end
	function command.no_set_scripts_executable()
		--: returns(OfDarcsApply)
		return made({ "--no-set-scripts-executable" }, {})
	end
	function command.umask(value)
		--: is(value, String)
		--: returns(OfDarcsApply)
		return made({ "--umask=" .. words.checked_text(value) }, {  })
	end
	function command.reverse()
		--: returns(OfDarcsApply)
		return made({ "--reverse" }, {})
	end
	function command.no_reverse()
		--: returns(OfDarcsApply)
		return made({ "--no-reverse" }, {})
	end
	function command.pause_for_gui()
		--: returns(OfDarcsApply)
		return made({ "--pause-for-gui" }, {})
	end
	function command.no_pause_for_gui()
		--: returns(OfDarcsApply)
		return made({ "--no-pause-for-gui" }, {})
	end
	function command.no_cache()
		--: returns(OfDarcsApply)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsApply)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsApply)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsApply)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsApply)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsApply)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsApply)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsApply)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsApply)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsApply)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsApply)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsApply)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsApply)
		return made({ "--timings" }, {})
	end
	M.apply = command
end

--: OfDarcsClean = { is = "darcs clean", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsClean, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsClean)
		return { is = "darcs clean", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsClean))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "clean" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsClean)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsClean)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsClean)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfDarcsClean)
		return made({ "--all" }, {})
	end
	function command.no_interactive()
		--: returns(OfDarcsClean)
		return made({ "--no-interactive" }, {})
	end
	function command.interactive()
		--: returns(OfDarcsClean)
		return made({ "--interactive" }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsClean)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.myers()
		--: returns(OfDarcsClean)
		return made({ "--myers" }, {})
	end
	function command.patience()
		--: returns(OfDarcsClean)
		return made({ "--patience" }, {})
	end
	function command.dont_look_for_adds()
		--: returns(OfDarcsClean)
		return made({ "--dont-look-for-adds" }, {})
	end
	function command.no_look_for_adds()
		--: returns(OfDarcsClean)
		return made({ "--no-look-for-adds" }, {})
	end
	function command.look_for_adds()
		--: returns(OfDarcsClean)
		return made({ "--look-for-adds" }, {})
	end
	function command.boring()
		--: returns(OfDarcsClean)
		return made({ "--boring" }, {})
	end
	function command.help()
		--: returns(OfDarcsClean)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsClean)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsClean)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsClean)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsClean)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsClean)
		return made({ "--verbose" }, {})
	end
	function command.umask(value)
		--: is(value, String)
		--: returns(OfDarcsClean)
		return made({ "--umask=" .. words.checked_text(value) }, {  })
	end
	function command.no_cache()
		--: returns(OfDarcsClean)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsClean)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsClean)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsClean)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsClean)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsClean)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsClean)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsClean)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsClean)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsClean)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsClean)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsClean)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsClean)
		return made({ "--timings" }, {})
	end
	M.clean = command
end

--: OfDarcsClone = { is = "darcs clone", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsClone, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsClone)
		return { is = "darcs clone", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsClone))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "clone" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsClone)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsClone)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsClone)
		return made({ words.checked_text(value) }, {})
	end
	function command.repo_name(value)
		--: is(value, Place)
		--: returns(OfDarcsClone)
		return made({ "--repo-name=" .. value.path }, { value })
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsClone)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.lazy()
		--: returns(OfDarcsClone)
		return made({ "--lazy" }, {})
	end
	function command.complete()
		--: returns(OfDarcsClone)
		return made({ "--complete" }, {})
	end
	function command.to_match(value)
		--: is(value, String)
		--: returns(OfDarcsClone)
		return made({ "--to-match=" .. words.checked_text(value) }, {  })
	end
	function command.to_patch(value)
		--: is(value, String)
		--: returns(OfDarcsClone)
		return made({ "--to-patch=" .. words.checked_text(value) }, {  })
	end
	function command.to_hash(value)
		--: is(value, String)
		--: returns(OfDarcsClone)
		return made({ "--to-hash=" .. words.checked_text(value) }, {  })
	end
	function command.tag(value)
		--: is(value, String)
		--: returns(OfDarcsClone)
		return made({ "--tag=" .. words.checked_text(value) }, {  })
	end
	function command.context(value)
		--: is(value, Place)
		--: returns(OfDarcsClone)
		return made({ "--context=" .. value.path }, { value })
	end
	function command.set_default()
		--: returns(OfDarcsClone)
		return made({ "--set-default" }, {})
	end
	function command.no_set_default()
		--: returns(OfDarcsClone)
		return made({ "--no-set-default" }, {})
	end
	function command.inherit_default()
		--: returns(OfDarcsClone)
		return made({ "--inherit-default" }, {})
	end
	function command.no_inherit_default()
		--: returns(OfDarcsClone)
		return made({ "--no-inherit-default" }, {})
	end
	function command.set_scripts_executable()
		--: returns(OfDarcsClone)
		return made({ "--set-scripts-executable" }, {})
	end
	function command.dont_set_scripts_executable()
		--: returns(OfDarcsClone)
		return made({ "--dont-set-scripts-executable" }, {})
	end
	function command.no_set_scripts_executable()
		--: returns(OfDarcsClone)
		return made({ "--no-set-scripts-executable" }, {})
	end
	function command.with_working_dir()
		--: returns(OfDarcsClone)
		return made({ "--with-working-dir" }, {})
	end
	function command.no_working_dir()
		--: returns(OfDarcsClone)
		return made({ "--no-working-dir" }, {})
	end
	function command.help()
		--: returns(OfDarcsClone)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsClone)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsClone)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsClone)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsClone)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsClone)
		return made({ "--verbose" }, {})
	end
	function command.packs()
		--: returns(OfDarcsClone)
		return made({ "--packs" }, {})
	end
	function command.no_packs()
		--: returns(OfDarcsClone)
		return made({ "--no-packs" }, {})
	end
	function command.with_patch_index()
		--: returns(OfDarcsClone)
		return made({ "--with-patch-index" }, {})
	end
	function command.no_patch_index()
		--: returns(OfDarcsClone)
		return made({ "--no-patch-index" }, {})
	end
	function command.umask(value)
		--: is(value, String)
		--: returns(OfDarcsClone)
		return made({ "--umask=" .. words.checked_text(value) }, {  })
	end
	function command.remote_darcs(value)
		--: is(value, String)
		--: returns(OfDarcsClone)
		return made({ "--remote-darcs=" .. words.checked_text(value) }, {  })
	end
	function command.with_prefs_templates()
		--: returns(OfDarcsClone)
		return made({ "--with-prefs-templates" }, {})
	end
	function command.no_prefs_templates()
		--: returns(OfDarcsClone)
		return made({ "--no-prefs-templates" }, {})
	end
	function command.no_cache()
		--: returns(OfDarcsClone)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsClone)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsClone)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsClone)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsClone)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsClone)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsClone)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsClone)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsClone)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsClone)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsClone)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsClone)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsClone)
		return made({ "--timings" }, {})
	end
	M.clone = command
end

--: OfDarcsConvert = { is = "darcs convert", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsConvert, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsConvert)
		return { is = "darcs convert", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsConvert))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "convert" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsConvert)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsConvert)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsConvert)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfDarcsConvert)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsConvert)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsConvert)
		return made({ "--disable" }, {})
	end
	M.convert = command
end

--: OfDarcsConvertDarcs2 = { is = "darcs convert darcs-2", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsConvertDarcs2, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsConvertDarcs2)
		return { is = "darcs convert darcs-2", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsConvertDarcs2))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "convert", "darcs-2" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsConvertDarcs2)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsConvertDarcs2)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsConvertDarcs2)
		return made({ words.checked_text(value) }, {})
	end
	function command.repo_name(value)
		--: is(value, Place)
		--: returns(OfDarcsConvertDarcs2)
		return made({ "--repo-name=" .. value.path }, { value })
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsConvertDarcs2)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.set_scripts_executable()
		--: returns(OfDarcsConvertDarcs2)
		return made({ "--set-scripts-executable" }, {})
	end
	function command.dont_set_scripts_executable()
		--: returns(OfDarcsConvertDarcs2)
		return made({ "--dont-set-scripts-executable" }, {})
	end
	function command.no_set_scripts_executable()
		--: returns(OfDarcsConvertDarcs2)
		return made({ "--no-set-scripts-executable" }, {})
	end
	function command.with_working_dir()
		--: returns(OfDarcsConvertDarcs2)
		return made({ "--with-working-dir" }, {})
	end
	function command.no_working_dir()
		--: returns(OfDarcsConvertDarcs2)
		return made({ "--no-working-dir" }, {})
	end
	function command.help()
		--: returns(OfDarcsConvertDarcs2)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsConvertDarcs2)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsConvertDarcs2)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsConvertDarcs2)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsConvertDarcs2)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsConvertDarcs2)
		return made({ "--verbose" }, {})
	end
	function command.remote_darcs(value)
		--: is(value, String)
		--: returns(OfDarcsConvertDarcs2)
		return made({ "--remote-darcs=" .. words.checked_text(value) }, {  })
	end
	function command.with_patch_index()
		--: returns(OfDarcsConvertDarcs2)
		return made({ "--with-patch-index" }, {})
	end
	function command.no_patch_index()
		--: returns(OfDarcsConvertDarcs2)
		return made({ "--no-patch-index" }, {})
	end
	function command.umask(value)
		--: is(value, String)
		--: returns(OfDarcsConvertDarcs2)
		return made({ "--umask=" .. words.checked_text(value) }, {  })
	end
	function command.darcs_3()
		--: returns(OfDarcsConvertDarcs2)
		return made({ "--darcs-3" }, {})
	end
	function command.darcs_2()
		--: returns(OfDarcsConvertDarcs2)
		return made({ "--darcs-2" }, {})
	end
	function command.darcs_1()
		--: returns(OfDarcsConvertDarcs2)
		return made({ "--darcs-1" }, {})
	end
	function command.no_cache()
		--: returns(OfDarcsConvertDarcs2)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsConvertDarcs2)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsConvertDarcs2)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsConvertDarcs2)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsConvertDarcs2)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsConvertDarcs2)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsConvertDarcs2)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsConvertDarcs2)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsConvertDarcs2)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsConvertDarcs2)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsConvertDarcs2)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsConvertDarcs2)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsConvertDarcs2)
		return made({ "--timings" }, {})
	end
	M.convert_darcs_2 = command
end

--: OfDarcsConvertExport = { is = "darcs convert export", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsConvertExport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsConvertExport)
		return { is = "darcs convert export", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsConvertExport))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "convert", "export" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsConvertExport)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsConvertExport)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsConvertExport)
		return made({ words.checked_text(value) }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsConvertExport)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.read_marks(value)
		--: is(value, Place)
		--: returns(OfDarcsConvertExport)
		return made({ "--read-marks=" .. value.path }, { value })
	end
	function command.write_marks(value)
		--: is(value, Place)
		--: returns(OfDarcsConvertExport)
		return made({ "--write-marks=" .. value.path }, { value })
	end
	function command.help()
		--: returns(OfDarcsConvertExport)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsConvertExport)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsConvertExport)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsConvertExport)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsConvertExport)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsConvertExport)
		return made({ "--verbose" }, {})
	end
	function command.remote_darcs(value)
		--: is(value, String)
		--: returns(OfDarcsConvertExport)
		return made({ "--remote-darcs=" .. words.checked_text(value) }, {  })
	end
	function command.no_cache()
		--: returns(OfDarcsConvertExport)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsConvertExport)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsConvertExport)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsConvertExport)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsConvertExport)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsConvertExport)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsConvertExport)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsConvertExport)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsConvertExport)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsConvertExport)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsConvertExport)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsConvertExport)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsConvertExport)
		return made({ "--timings" }, {})
	end
	M.convert_export = command
end

--: OfDarcsConvertImport = { is = "darcs convert import", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsConvertImport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsConvertImport)
		return { is = "darcs convert import", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsConvertImport))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "convert", "import" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsConvertImport)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsConvertImport)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsConvertImport)
		return made({ words.checked_text(value) }, {})
	end
	function command.repo_name(value)
		--: is(value, Place)
		--: returns(OfDarcsConvertImport)
		return made({ "--repo-name=" .. value.path }, { value })
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsConvertImport)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.set_scripts_executable()
		--: returns(OfDarcsConvertImport)
		return made({ "--set-scripts-executable" }, {})
	end
	function command.dont_set_scripts_executable()
		--: returns(OfDarcsConvertImport)
		return made({ "--dont-set-scripts-executable" }, {})
	end
	function command.no_set_scripts_executable()
		--: returns(OfDarcsConvertImport)
		return made({ "--no-set-scripts-executable" }, {})
	end
	function command.darcs_3()
		--: returns(OfDarcsConvertImport)
		return made({ "--darcs-3" }, {})
	end
	function command.darcs_2()
		--: returns(OfDarcsConvertImport)
		return made({ "--darcs-2" }, {})
	end
	function command.darcs_1()
		--: returns(OfDarcsConvertImport)
		return made({ "--darcs-1" }, {})
	end
	function command.with_working_dir()
		--: returns(OfDarcsConvertImport)
		return made({ "--with-working-dir" }, {})
	end
	function command.no_working_dir()
		--: returns(OfDarcsConvertImport)
		return made({ "--no-working-dir" }, {})
	end
	function command.help()
		--: returns(OfDarcsConvertImport)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsConvertImport)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsConvertImport)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsConvertImport)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsConvertImport)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsConvertImport)
		return made({ "--verbose" }, {})
	end
	function command.myers()
		--: returns(OfDarcsConvertImport)
		return made({ "--myers" }, {})
	end
	function command.patience()
		--: returns(OfDarcsConvertImport)
		return made({ "--patience" }, {})
	end
	function command.with_patch_index()
		--: returns(OfDarcsConvertImport)
		return made({ "--with-patch-index" }, {})
	end
	function command.no_patch_index()
		--: returns(OfDarcsConvertImport)
		return made({ "--no-patch-index" }, {})
	end
	function command.umask(value)
		--: is(value, String)
		--: returns(OfDarcsConvertImport)
		return made({ "--umask=" .. words.checked_text(value) }, {  })
	end
	function command.with_prefs_templates()
		--: returns(OfDarcsConvertImport)
		return made({ "--with-prefs-templates" }, {})
	end
	function command.no_prefs_templates()
		--: returns(OfDarcsConvertImport)
		return made({ "--no-prefs-templates" }, {})
	end
	function command.no_cache()
		--: returns(OfDarcsConvertImport)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsConvertImport)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsConvertImport)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsConvertImport)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsConvertImport)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsConvertImport)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsConvertImport)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsConvertImport)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsConvertImport)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsConvertImport)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsConvertImport)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsConvertImport)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsConvertImport)
		return made({ "--timings" }, {})
	end
	M.convert_import = command
end

--: OfDarcsDiff = { is = "darcs diff", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsDiff, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsDiff)
		return { is = "darcs diff", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsDiff))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "diff" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsDiff)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsDiff)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsDiff)
		return made({ words.checked_text(value) }, {})
	end
	function command.match(value)
		--: is(value, String)
		--: returns(OfDarcsDiff)
		return made({ "--match=" .. words.checked_text(value) }, {  })
	end
	function command.patch(value)
		--: is(value, String)
		--: returns(OfDarcsDiff)
		return made({ "--patch=" .. words.checked_text(value) }, {  })
	end
	function command.hash(value)
		--: is(value, String)
		--: returns(OfDarcsDiff)
		return made({ "--hash=" .. words.checked_text(value) }, {  })
	end
	function command.to_match(value)
		--: is(value, String)
		--: returns(OfDarcsDiff)
		return made({ "--to-match=" .. words.checked_text(value) }, {  })
	end
	function command.to_patch(value)
		--: is(value, String)
		--: returns(OfDarcsDiff)
		return made({ "--to-patch=" .. words.checked_text(value) }, {  })
	end
	function command.to_hash(value)
		--: is(value, String)
		--: returns(OfDarcsDiff)
		return made({ "--to-hash=" .. words.checked_text(value) }, {  })
	end
	function command.to_tag(value)
		--: is(value, String)
		--: returns(OfDarcsDiff)
		return made({ "--to-tag=" .. words.checked_text(value) }, {  })
	end
	function command.from_match(value)
		--: is(value, String)
		--: returns(OfDarcsDiff)
		return made({ "--from-match=" .. words.checked_text(value) }, {  })
	end
	function command.from_patch(value)
		--: is(value, String)
		--: returns(OfDarcsDiff)
		return made({ "--from-patch=" .. words.checked_text(value) }, {  })
	end
	function command.from_hash(value)
		--: is(value, String)
		--: returns(OfDarcsDiff)
		return made({ "--from-hash=" .. words.checked_text(value) }, {  })
	end
	function command.from_tag(value)
		--: is(value, String)
		--: returns(OfDarcsDiff)
		return made({ "--from-tag=" .. words.checked_text(value) }, {  })
	end
	function command.last(value)
		--: is(value, Number)
		--: returns(OfDarcsDiff)
		return made({ "--last=" .. words.text_from_number(value) }, {  })
	end
	function command.index(value)
		--: is(value, String)
		--: returns(OfDarcsDiff)
		return made({ "--index=" .. words.checked_text(value) }, {  })
	end
	function command.diff_command(value)
		--: is(value, String)
		--: returns(OfDarcsDiff)
		return made({ "--diff-command=" .. words.checked_text(value) }, {  })
	end
	function command.diff_opts(value)
		--: is(value, String)
		--: returns(OfDarcsDiff)
		return made({ "--diff-opts=" .. words.checked_text(value) }, {  })
	end
	function command.unified()
		--: returns(OfDarcsDiff)
		return made({ "--unified" }, {})
	end
	function command.no_unified()
		--: returns(OfDarcsDiff)
		return made({ "--no-unified" }, {})
	end
	function command.dont_look_for_adds()
		--: returns(OfDarcsDiff)
		return made({ "--dont-look-for-adds" }, {})
	end
	function command.no_look_for_adds()
		--: returns(OfDarcsDiff)
		return made({ "--no-look-for-adds" }, {})
	end
	function command.look_for_adds()
		--: returns(OfDarcsDiff)
		return made({ "--look-for-adds" }, {})
	end
	function command.boring()
		--: returns(OfDarcsDiff)
		return made({ "--boring" }, {})
	end
	function command.look_for_moves()
		--: returns(OfDarcsDiff)
		return made({ "--look-for-moves" }, {})
	end
	function command.dont_look_for_moves()
		--: returns(OfDarcsDiff)
		return made({ "--dont-look-for-moves" }, {})
	end
	function command.no_look_for_moves()
		--: returns(OfDarcsDiff)
		return made({ "--no-look-for-moves" }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsDiff)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.store_in_memory()
		--: returns(OfDarcsDiff)
		return made({ "--store-in-memory" }, {})
	end
	function command.no_store_in_memory()
		--: returns(OfDarcsDiff)
		return made({ "--no-store-in-memory" }, {})
	end
	function command.help()
		--: returns(OfDarcsDiff)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsDiff)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsDiff)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsDiff)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsDiff)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsDiff)
		return made({ "--verbose" }, {})
	end
	function command.pause_for_gui()
		--: returns(OfDarcsDiff)
		return made({ "--pause-for-gui" }, {})
	end
	function command.no_pause_for_gui()
		--: returns(OfDarcsDiff)
		return made({ "--no-pause-for-gui" }, {})
	end
	function command.no_cache()
		--: returns(OfDarcsDiff)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsDiff)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsDiff)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsDiff)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsDiff)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsDiff)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsDiff)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsDiff)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsDiff)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsDiff)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsDiff)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsDiff)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsDiff)
		return made({ "--timings" }, {})
	end
	M.diff = command
end

--: OfDarcsDist = { is = "darcs dist", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsDist, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsDist)
		return { is = "darcs dist", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsDist))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "dist" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsDist)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsDist)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsDist)
		return made({ words.checked_text(value) }, {})
	end
	function command.dist_name(value)
		--: is(value, String)
		--: returns(OfDarcsDist)
		return made({ "--dist-name=" .. words.checked_text(value) }, {  })
	end
	function command.zip()
		--: returns(OfDarcsDist)
		return made({ "--zip" }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsDist)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.match(value)
		--: is(value, String)
		--: returns(OfDarcsDist)
		return made({ "--match=" .. words.checked_text(value) }, {  })
	end
	function command.patch(value)
		--: is(value, String)
		--: returns(OfDarcsDist)
		return made({ "--patch=" .. words.checked_text(value) }, {  })
	end
	function command.hash(value)
		--: is(value, String)
		--: returns(OfDarcsDist)
		return made({ "--hash=" .. words.checked_text(value) }, {  })
	end
	function command.tag(value)
		--: is(value, String)
		--: returns(OfDarcsDist)
		return made({ "--tag=" .. words.checked_text(value) }, {  })
	end
	function command.index(value)
		--: is(value, Number)
		--: returns(OfDarcsDist)
		return made({ "--index=" .. words.text_from_number(value) }, {  })
	end
	function command.set_scripts_executable()
		--: returns(OfDarcsDist)
		return made({ "--set-scripts-executable" }, {})
	end
	function command.dont_set_scripts_executable()
		--: returns(OfDarcsDist)
		return made({ "--dont-set-scripts-executable" }, {})
	end
	function command.no_set_scripts_executable()
		--: returns(OfDarcsDist)
		return made({ "--no-set-scripts-executable" }, {})
	end
	function command.store_in_memory()
		--: returns(OfDarcsDist)
		return made({ "--store-in-memory" }, {})
	end
	function command.no_store_in_memory()
		--: returns(OfDarcsDist)
		return made({ "--no-store-in-memory" }, {})
	end
	function command.help()
		--: returns(OfDarcsDist)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsDist)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsDist)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsDist)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsDist)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsDist)
		return made({ "--verbose" }, {})
	end
	function command.no_cache()
		--: returns(OfDarcsDist)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsDist)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsDist)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsDist)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsDist)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsDist)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsDist)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsDist)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsDist)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsDist)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsDist)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsDist)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsDist)
		return made({ "--timings" }, {})
	end
	M.dist = command
end

--: OfDarcsFetch = { is = "darcs fetch", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsFetch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsFetch)
		return { is = "darcs fetch", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsFetch))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "fetch" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsFetch)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsFetch)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsFetch)
		return made({ words.checked_text(value) }, {})
	end
	function command.matches(value)
		--: is(value, String)
		--: returns(OfDarcsFetch)
		return made({ "--matches=" .. words.checked_text(value) }, {  })
	end
	function command.patches(value)
		--: is(value, String)
		--: returns(OfDarcsFetch)
		return made({ "--patches=" .. words.checked_text(value) }, {  })
	end
	function command.tags(value)
		--: is(value, String)
		--: returns(OfDarcsFetch)
		return made({ "--tags=" .. words.checked_text(value) }, {  })
	end
	function command.hash(value)
		--: is(value, String)
		--: returns(OfDarcsFetch)
		return made({ "--hash=" .. words.checked_text(value) }, {  })
	end
	function command.all()
		--: returns(OfDarcsFetch)
		return made({ "--all" }, {})
	end
	function command.no_interactive()
		--: returns(OfDarcsFetch)
		return made({ "--no-interactive" }, {})
	end
	function command.interactive()
		--: returns(OfDarcsFetch)
		return made({ "--interactive" }, {})
	end
	function command.dry_run()
		--: returns(OfDarcsFetch)
		return made({ "--dry-run" }, {})
	end
	function command.summary()
		--: returns(OfDarcsFetch)
		return made({ "--summary" }, {})
	end
	function command.no_summary()
		--: returns(OfDarcsFetch)
		return made({ "--no-summary" }, {})
	end
	function command.no_deps()
		--: returns(OfDarcsFetch)
		return made({ "--no-deps" }, {})
	end
	function command.auto_deps()
		--: returns(OfDarcsFetch)
		return made({ "--auto-deps" }, {})
	end
	function command.dont_prompt_for_dependencies()
		--: returns(OfDarcsFetch)
		return made({ "--dont-prompt-for-dependencies" }, {})
	end
	function command.prompt_deps()
		--: returns(OfDarcsFetch)
		return made({ "--prompt-deps" }, {})
	end
	function command.prompt_for_dependencies()
		--: returns(OfDarcsFetch)
		return made({ "--prompt-for-dependencies" }, {})
	end
	function command.set_default()
		--: returns(OfDarcsFetch)
		return made({ "--set-default" }, {})
	end
	function command.no_set_default()
		--: returns(OfDarcsFetch)
		return made({ "--no-set-default" }, {})
	end
	function command.inherit_default()
		--: returns(OfDarcsFetch)
		return made({ "--inherit-default" }, {})
	end
	function command.no_inherit_default()
		--: returns(OfDarcsFetch)
		return made({ "--no-inherit-default" }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsFetch)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.output(value)
		--: is(value, Place)
		--: returns(OfDarcsFetch)
		return made({ "--output=" .. value.path }, { value })
	end
	function command.output_auto_name(value)
		--: is(value, Optional(Place))
		--: returns(OfDarcsFetch)
		if value then return made({ "--output-auto-name=" .. value.path }, { value }) end return made({ "--output-auto-name" }, {})
	end
	function command.ignore_unrelated_repos()
		--: returns(OfDarcsFetch)
		return made({ "--ignore-unrelated-repos" }, {})
	end
	function command.myers()
		--: returns(OfDarcsFetch)
		return made({ "--myers" }, {})
	end
	function command.patience()
		--: returns(OfDarcsFetch)
		return made({ "--patience" }, {})
	end
	function command.help()
		--: returns(OfDarcsFetch)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsFetch)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsFetch)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsFetch)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsFetch)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsFetch)
		return made({ "--verbose" }, {})
	end
	function command.intersection()
		--: returns(OfDarcsFetch)
		return made({ "--intersection" }, {})
	end
	function command.union()
		--: returns(OfDarcsFetch)
		return made({ "--union" }, {})
	end
	function command.complement()
		--: returns(OfDarcsFetch)
		return made({ "--complement" }, {})
	end
	function command.remote_darcs(value)
		--: is(value, String)
		--: returns(OfDarcsFetch)
		return made({ "--remote-darcs=" .. words.checked_text(value) }, {  })
	end
	function command.no_cache()
		--: returns(OfDarcsFetch)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsFetch)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsFetch)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsFetch)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsFetch)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsFetch)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsFetch)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsFetch)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsFetch)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsFetch)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsFetch)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsFetch)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsFetch)
		return made({ "--timings" }, {})
	end
	M.fetch = command
end

--: OfDarcsInitialize = { is = "darcs initialize", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsInitialize, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsInitialize)
		return { is = "darcs initialize", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsInitialize))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "initialize" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsInitialize)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsInitialize)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsInitialize)
		return made({ words.checked_text(value) }, {})
	end
	function command.darcs_3()
		--: returns(OfDarcsInitialize)
		return made({ "--darcs-3" }, {})
	end
	function command.darcs_2()
		--: returns(OfDarcsInitialize)
		return made({ "--darcs-2" }, {})
	end
	function command.darcs_1()
		--: returns(OfDarcsInitialize)
		return made({ "--darcs-1" }, {})
	end
	function command.with_working_dir()
		--: returns(OfDarcsInitialize)
		return made({ "--with-working-dir" }, {})
	end
	function command.no_working_dir()
		--: returns(OfDarcsInitialize)
		return made({ "--no-working-dir" }, {})
	end
	function command.repo_name(value)
		--: is(value, Place)
		--: returns(OfDarcsInitialize)
		return made({ "--repo-name=" .. value.path }, { value })
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsInitialize)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.help()
		--: returns(OfDarcsInitialize)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsInitialize)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsInitialize)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsInitialize)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsInitialize)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsInitialize)
		return made({ "--verbose" }, {})
	end
	function command.with_patch_index()
		--: returns(OfDarcsInitialize)
		return made({ "--with-patch-index" }, {})
	end
	function command.no_patch_index()
		--: returns(OfDarcsInitialize)
		return made({ "--no-patch-index" }, {})
	end
	function command.hashed()
		--: returns(OfDarcsInitialize)
		return made({ "--hashed" }, {})
	end
	function command.umask(value)
		--: is(value, String)
		--: returns(OfDarcsInitialize)
		return made({ "--umask=" .. words.checked_text(value) }, {  })
	end
	function command.with_prefs_templates()
		--: returns(OfDarcsInitialize)
		return made({ "--with-prefs-templates" }, {})
	end
	function command.no_prefs_templates()
		--: returns(OfDarcsInitialize)
		return made({ "--no-prefs-templates" }, {})
	end
	function command.no_cache()
		--: returns(OfDarcsInitialize)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsInitialize)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsInitialize)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsInitialize)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsInitialize)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsInitialize)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsInitialize)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsInitialize)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsInitialize)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsInitialize)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsInitialize)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsInitialize)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsInitialize)
		return made({ "--timings" }, {})
	end
	M.initialize = command
end

--: OfDarcsLog = { is = "darcs log", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsLog, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsLog)
		return { is = "darcs log", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsLog))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "log" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsLog)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsLog)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsLog)
		return made({ words.checked_text(value) }, {})
	end
	function command.to_match(value)
		--: is(value, String)
		--: returns(OfDarcsLog)
		return made({ "--to-match=" .. words.checked_text(value) }, {  })
	end
	function command.to_patch(value)
		--: is(value, String)
		--: returns(OfDarcsLog)
		return made({ "--to-patch=" .. words.checked_text(value) }, {  })
	end
	function command.to_hash(value)
		--: is(value, String)
		--: returns(OfDarcsLog)
		return made({ "--to-hash=" .. words.checked_text(value) }, {  })
	end
	function command.to_tag(value)
		--: is(value, String)
		--: returns(OfDarcsLog)
		return made({ "--to-tag=" .. words.checked_text(value) }, {  })
	end
	function command.from_match(value)
		--: is(value, String)
		--: returns(OfDarcsLog)
		return made({ "--from-match=" .. words.checked_text(value) }, {  })
	end
	function command.from_patch(value)
		--: is(value, String)
		--: returns(OfDarcsLog)
		return made({ "--from-patch=" .. words.checked_text(value) }, {  })
	end
	function command.from_hash(value)
		--: is(value, String)
		--: returns(OfDarcsLog)
		return made({ "--from-hash=" .. words.checked_text(value) }, {  })
	end
	function command.from_tag(value)
		--: is(value, String)
		--: returns(OfDarcsLog)
		return made({ "--from-tag=" .. words.checked_text(value) }, {  })
	end
	function command.last(value)
		--: is(value, Number)
		--: returns(OfDarcsLog)
		return made({ "--last=" .. words.text_from_number(value) }, {  })
	end
	function command.index(value)
		--: is(value, String)
		--: returns(OfDarcsLog)
		return made({ "--index=" .. words.checked_text(value) }, {  })
	end
	function command.matches(value)
		--: is(value, String)
		--: returns(OfDarcsLog)
		return made({ "--matches=" .. words.checked_text(value) }, {  })
	end
	function command.patches(value)
		--: is(value, String)
		--: returns(OfDarcsLog)
		return made({ "--patches=" .. words.checked_text(value) }, {  })
	end
	function command.tags(value)
		--: is(value, String)
		--: returns(OfDarcsLog)
		return made({ "--tags=" .. words.checked_text(value) }, {  })
	end
	function command.hash(value)
		--: is(value, String)
		--: returns(OfDarcsLog)
		return made({ "--hash=" .. words.checked_text(value) }, {  })
	end
	function command.max_count(value)
		--: is(value, Number)
		--: returns(OfDarcsLog)
		return made({ "--max-count=" .. words.text_from_number(value) }, {  })
	end
	function command.only_to_files()
		--: returns(OfDarcsLog)
		return made({ "--only-to-files" }, {})
	end
	function command.no_only_to_files()
		--: returns(OfDarcsLog)
		return made({ "--no-only-to-files" }, {})
	end
	function command.context()
		--: returns(OfDarcsLog)
		return made({ "--context" }, {})
	end
	function command.xml_output()
		--: returns(OfDarcsLog)
		return made({ "--xml-output" }, {})
	end
	function command.human_readable()
		--: returns(OfDarcsLog)
		return made({ "--human-readable" }, {})
	end
	function command.machine_readable()
		--: returns(OfDarcsLog)
		return made({ "--machine-readable" }, {})
	end
	function command.number()
		--: returns(OfDarcsLog)
		return made({ "--number" }, {})
	end
	function command.count()
		--: returns(OfDarcsLog)
		return made({ "--count" }, {})
	end
	function command.summary()
		--: returns(OfDarcsLog)
		return made({ "--summary" }, {})
	end
	function command.no_summary()
		--: returns(OfDarcsLog)
		return made({ "--no-summary" }, {})
	end
	function command.reverse()
		--: returns(OfDarcsLog)
		return made({ "--reverse" }, {})
	end
	function command.no_reverse()
		--: returns(OfDarcsLog)
		return made({ "--no-reverse" }, {})
	end
	function command.repo(value)
		--: is(value, String)
		--: returns(OfDarcsLog)
		return made({ "--repo=" .. words.checked_text(value) }, {  })
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsLog)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.all()
		--: returns(OfDarcsLog)
		return made({ "--all" }, {})
	end
	function command.no_interactive()
		--: returns(OfDarcsLog)
		return made({ "--no-interactive" }, {})
	end
	function command.interactive()
		--: returns(OfDarcsLog)
		return made({ "--interactive" }, {})
	end
	function command.help()
		--: returns(OfDarcsLog)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsLog)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsLog)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsLog)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsLog)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsLog)
		return made({ "--verbose" }, {})
	end
	function command.remote_darcs(value)
		--: is(value, String)
		--: returns(OfDarcsLog)
		return made({ "--remote-darcs=" .. words.checked_text(value) }, {  })
	end
	function command.with_patch_index()
		--: returns(OfDarcsLog)
		return made({ "--with-patch-index" }, {})
	end
	function command.no_patch_index()
		--: returns(OfDarcsLog)
		return made({ "--no-patch-index" }, {})
	end
	function command.no_cache()
		--: returns(OfDarcsLog)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsLog)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsLog)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsLog)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsLog)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsLog)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsLog)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsLog)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsLog)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsLog)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsLog)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsLog)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsLog)
		return made({ "--timings" }, {})
	end
	M.log = command
end

--: OfDarcsMarkConflicts = { is = "darcs mark-conflicts", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsMarkConflicts, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsMarkConflicts)
		return { is = "darcs mark-conflicts", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsMarkConflicts))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "mark-conflicts" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsMarkConflicts)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsMarkConflicts)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsMarkConflicts)
		return made({ words.checked_text(value) }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsMarkConflicts)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.myers()
		--: returns(OfDarcsMarkConflicts)
		return made({ "--myers" }, {})
	end
	function command.patience()
		--: returns(OfDarcsMarkConflicts)
		return made({ "--patience" }, {})
	end
	function command.dry_run()
		--: returns(OfDarcsMarkConflicts)
		return made({ "--dry-run" }, {})
	end
	function command.xml_output()
		--: returns(OfDarcsMarkConflicts)
		return made({ "--xml-output" }, {})
	end
	function command.help()
		--: returns(OfDarcsMarkConflicts)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsMarkConflicts)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsMarkConflicts)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsMarkConflicts)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsMarkConflicts)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsMarkConflicts)
		return made({ "--verbose" }, {})
	end
	function command.umask(value)
		--: is(value, String)
		--: returns(OfDarcsMarkConflicts)
		return made({ "--umask=" .. words.checked_text(value) }, {  })
	end
	function command.no_cache()
		--: returns(OfDarcsMarkConflicts)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsMarkConflicts)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsMarkConflicts)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsMarkConflicts)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsMarkConflicts)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsMarkConflicts)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsMarkConflicts)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsMarkConflicts)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsMarkConflicts)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsMarkConflicts)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsMarkConflicts)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsMarkConflicts)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsMarkConflicts)
		return made({ "--timings" }, {})
	end
	M.mark_conflicts = command
end

--: OfDarcsMove = { is = "darcs move", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsMove, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsMove)
		return { is = "darcs move", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsMove))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "move" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsMove)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsMove)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsMove)
		return made({ words.checked_text(value) }, {})
	end
	function command.case_ok()
		--: returns(OfDarcsMove)
		return made({ "--case-ok" }, {})
	end
	function command.no_case_ok()
		--: returns(OfDarcsMove)
		return made({ "--no-case-ok" }, {})
	end
	function command.reserved_ok()
		--: returns(OfDarcsMove)
		return made({ "--reserved-ok" }, {})
	end
	function command.no_reserved_ok()
		--: returns(OfDarcsMove)
		return made({ "--no-reserved-ok" }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsMove)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.help()
		--: returns(OfDarcsMove)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsMove)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsMove)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsMove)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsMove)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsMove)
		return made({ "--verbose" }, {})
	end
	function command.umask(value)
		--: is(value, String)
		--: returns(OfDarcsMove)
		return made({ "--umask=" .. words.checked_text(value) }, {  })
	end
	function command.no_cache()
		--: returns(OfDarcsMove)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsMove)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsMove)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsMove)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsMove)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsMove)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsMove)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsMove)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsMove)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsMove)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsMove)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsMove)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsMove)
		return made({ "--timings" }, {})
	end
	M.move = command
end

--: OfDarcsObliterate = { is = "darcs obliterate", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsObliterate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsObliterate)
		return { is = "darcs obliterate", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsObliterate))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "obliterate" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsObliterate)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsObliterate)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsObliterate)
		return made({ words.checked_text(value) }, {})
	end
	function command.not_in_remote(value)
		--: is(value, Optional(String))
		--: returns(OfDarcsObliterate)
		if value then return made({ "--not-in-remote=" .. words.checked_text(value) }, {  }) end return made({ "--not-in-remote" }, {})
	end
	function command.from_match(value)
		--: is(value, String)
		--: returns(OfDarcsObliterate)
		return made({ "--from-match=" .. words.checked_text(value) }, {  })
	end
	function command.from_patch(value)
		--: is(value, String)
		--: returns(OfDarcsObliterate)
		return made({ "--from-patch=" .. words.checked_text(value) }, {  })
	end
	function command.from_hash(value)
		--: is(value, String)
		--: returns(OfDarcsObliterate)
		return made({ "--from-hash=" .. words.checked_text(value) }, {  })
	end
	function command.from_tag(value)
		--: is(value, String)
		--: returns(OfDarcsObliterate)
		return made({ "--from-tag=" .. words.checked_text(value) }, {  })
	end
	function command.last(value)
		--: is(value, Number)
		--: returns(OfDarcsObliterate)
		return made({ "--last=" .. words.text_from_number(value) }, {  })
	end
	function command.matches(value)
		--: is(value, String)
		--: returns(OfDarcsObliterate)
		return made({ "--matches=" .. words.checked_text(value) }, {  })
	end
	function command.patches(value)
		--: is(value, String)
		--: returns(OfDarcsObliterate)
		return made({ "--patches=" .. words.checked_text(value) }, {  })
	end
	function command.tags(value)
		--: is(value, String)
		--: returns(OfDarcsObliterate)
		return made({ "--tags=" .. words.checked_text(value) }, {  })
	end
	function command.hash(value)
		--: is(value, String)
		--: returns(OfDarcsObliterate)
		return made({ "--hash=" .. words.checked_text(value) }, {  })
	end
	function command.no_deps()
		--: returns(OfDarcsObliterate)
		return made({ "--no-deps" }, {})
	end
	function command.auto_deps()
		--: returns(OfDarcsObliterate)
		return made({ "--auto-deps" }, {})
	end
	function command.dont_prompt_for_dependencies()
		--: returns(OfDarcsObliterate)
		return made({ "--dont-prompt-for-dependencies" }, {})
	end
	function command.prompt_deps()
		--: returns(OfDarcsObliterate)
		return made({ "--prompt-deps" }, {})
	end
	function command.prompt_for_dependencies()
		--: returns(OfDarcsObliterate)
		return made({ "--prompt-for-dependencies" }, {})
	end
	function command.all()
		--: returns(OfDarcsObliterate)
		return made({ "--all" }, {})
	end
	function command.no_interactive()
		--: returns(OfDarcsObliterate)
		return made({ "--no-interactive" }, {})
	end
	function command.interactive()
		--: returns(OfDarcsObliterate)
		return made({ "--interactive" }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsObliterate)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.summary()
		--: returns(OfDarcsObliterate)
		return made({ "--summary" }, {})
	end
	function command.no_summary()
		--: returns(OfDarcsObliterate)
		return made({ "--no-summary" }, {})
	end
	function command.output(value)
		--: is(value, Place)
		--: returns(OfDarcsObliterate)
		return made({ "--output=" .. value.path }, { value })
	end
	function command.output_auto_name(value)
		--: is(value, Optional(Place))
		--: returns(OfDarcsObliterate)
		if value then return made({ "--output-auto-name=" .. value.path }, { value }) end return made({ "--output-auto-name" }, {})
	end
	function command.minimize()
		--: returns(OfDarcsObliterate)
		return made({ "--minimize" }, {})
	end
	function command.no_minimize()
		--: returns(OfDarcsObliterate)
		return made({ "--no-minimize" }, {})
	end
	function command.myers()
		--: returns(OfDarcsObliterate)
		return made({ "--myers" }, {})
	end
	function command.patience()
		--: returns(OfDarcsObliterate)
		return made({ "--patience" }, {})
	end
	function command.dry_run()
		--: returns(OfDarcsObliterate)
		return made({ "--dry-run" }, {})
	end
	function command.xml_output()
		--: returns(OfDarcsObliterate)
		return made({ "--xml-output" }, {})
	end
	function command.help()
		--: returns(OfDarcsObliterate)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsObliterate)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsObliterate)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsObliterate)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsObliterate)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsObliterate)
		return made({ "--verbose" }, {})
	end
	function command.umask(value)
		--: is(value, String)
		--: returns(OfDarcsObliterate)
		return made({ "--umask=" .. words.checked_text(value) }, {  })
	end
	function command.reverse()
		--: returns(OfDarcsObliterate)
		return made({ "--reverse" }, {})
	end
	function command.no_reverse()
		--: returns(OfDarcsObliterate)
		return made({ "--no-reverse" }, {})
	end
	function command.no_cache()
		--: returns(OfDarcsObliterate)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsObliterate)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsObliterate)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsObliterate)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsObliterate)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsObliterate)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsObliterate)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsObliterate)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsObliterate)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsObliterate)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsObliterate)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsObliterate)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsObliterate)
		return made({ "--timings" }, {})
	end
	M.obliterate = command
end

--: OfDarcsOptimize = { is = "darcs optimize", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsOptimize, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsOptimize)
		return { is = "darcs optimize", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsOptimize))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "optimize" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsOptimize)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsOptimize)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsOptimize)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfDarcsOptimize)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsOptimize)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsOptimize)
		return made({ "--disable" }, {})
	end
	M.optimize = command
end

--: OfDarcsOptimizeCache = { is = "darcs optimize cache", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsOptimizeCache, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsOptimizeCache)
		return { is = "darcs optimize cache", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsOptimizeCache))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "optimize", "cache" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeCache)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsOptimizeCache)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeCache)
		return made({ words.checked_text(value) }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsOptimizeCache)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.help()
		--: returns(OfDarcsOptimizeCache)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsOptimizeCache)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsOptimizeCache)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsOptimizeCache)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsOptimizeCache)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsOptimizeCache)
		return made({ "--verbose" }, {})
	end
	function command.umask(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeCache)
		return made({ "--umask=" .. words.checked_text(value) }, {  })
	end
	function command.no_cache()
		--: returns(OfDarcsOptimizeCache)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsOptimizeCache)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsOptimizeCache)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeCache)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsOptimizeCache)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsOptimizeCache)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsOptimizeCache)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeCache)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsOptimizeCache)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsOptimizeCache)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsOptimizeCache)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsOptimizeCache)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsOptimizeCache)
		return made({ "--timings" }, {})
	end
	M.optimize_cache = command
end

--: OfDarcsOptimizeClean = { is = "darcs optimize clean", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsOptimizeClean, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsOptimizeClean)
		return { is = "darcs optimize clean", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsOptimizeClean))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "optimize", "clean" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeClean)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsOptimizeClean)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeClean)
		return made({ words.checked_text(value) }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsOptimizeClean)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.help()
		--: returns(OfDarcsOptimizeClean)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsOptimizeClean)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsOptimizeClean)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsOptimizeClean)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsOptimizeClean)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsOptimizeClean)
		return made({ "--verbose" }, {})
	end
	function command.umask(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeClean)
		return made({ "--umask=" .. words.checked_text(value) }, {  })
	end
	function command.no_cache()
		--: returns(OfDarcsOptimizeClean)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsOptimizeClean)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsOptimizeClean)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeClean)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsOptimizeClean)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsOptimizeClean)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsOptimizeClean)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeClean)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsOptimizeClean)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsOptimizeClean)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsOptimizeClean)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsOptimizeClean)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsOptimizeClean)
		return made({ "--timings" }, {})
	end
	M.optimize_clean = command
end

--: OfDarcsOptimizeCompress = { is = "darcs optimize compress", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsOptimizeCompress, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsOptimizeCompress)
		return { is = "darcs optimize compress", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsOptimizeCompress))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "optimize", "compress" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeCompress)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsOptimizeCompress)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeCompress)
		return made({ words.checked_text(value) }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsOptimizeCompress)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.help()
		--: returns(OfDarcsOptimizeCompress)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsOptimizeCompress)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsOptimizeCompress)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsOptimizeCompress)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsOptimizeCompress)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsOptimizeCompress)
		return made({ "--verbose" }, {})
	end
	function command.umask(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeCompress)
		return made({ "--umask=" .. words.checked_text(value) }, {  })
	end
	function command.no_cache()
		--: returns(OfDarcsOptimizeCompress)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsOptimizeCompress)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsOptimizeCompress)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeCompress)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsOptimizeCompress)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsOptimizeCompress)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsOptimizeCompress)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeCompress)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsOptimizeCompress)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsOptimizeCompress)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsOptimizeCompress)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsOptimizeCompress)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsOptimizeCompress)
		return made({ "--timings" }, {})
	end
	M.optimize_compress = command
end

--: OfDarcsOptimizeDisablePatchIndex = { is = "darcs optimize disable-patch-index", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsOptimizeDisablePatchIndex, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsOptimizeDisablePatchIndex)
		return { is = "darcs optimize disable-patch-index", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsOptimizeDisablePatchIndex))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "optimize", "disable-patch-index" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeDisablePatchIndex)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsOptimizeDisablePatchIndex)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeDisablePatchIndex)
		return made({ words.checked_text(value) }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsOptimizeDisablePatchIndex)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.help()
		--: returns(OfDarcsOptimizeDisablePatchIndex)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsOptimizeDisablePatchIndex)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsOptimizeDisablePatchIndex)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsOptimizeDisablePatchIndex)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsOptimizeDisablePatchIndex)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsOptimizeDisablePatchIndex)
		return made({ "--verbose" }, {})
	end
	function command.umask(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeDisablePatchIndex)
		return made({ "--umask=" .. words.checked_text(value) }, {  })
	end
	function command.no_cache()
		--: returns(OfDarcsOptimizeDisablePatchIndex)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsOptimizeDisablePatchIndex)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsOptimizeDisablePatchIndex)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeDisablePatchIndex)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsOptimizeDisablePatchIndex)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsOptimizeDisablePatchIndex)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsOptimizeDisablePatchIndex)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeDisablePatchIndex)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsOptimizeDisablePatchIndex)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsOptimizeDisablePatchIndex)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsOptimizeDisablePatchIndex)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsOptimizeDisablePatchIndex)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsOptimizeDisablePatchIndex)
		return made({ "--timings" }, {})
	end
	M.optimize_disable_patch_index = command
end

--: OfDarcsOptimizeEnablePatchIndex = { is = "darcs optimize enable-patch-index", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsOptimizeEnablePatchIndex, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsOptimizeEnablePatchIndex)
		return { is = "darcs optimize enable-patch-index", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsOptimizeEnablePatchIndex))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "optimize", "enable-patch-index" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeEnablePatchIndex)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsOptimizeEnablePatchIndex)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeEnablePatchIndex)
		return made({ words.checked_text(value) }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsOptimizeEnablePatchIndex)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.help()
		--: returns(OfDarcsOptimizeEnablePatchIndex)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsOptimizeEnablePatchIndex)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsOptimizeEnablePatchIndex)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsOptimizeEnablePatchIndex)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsOptimizeEnablePatchIndex)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsOptimizeEnablePatchIndex)
		return made({ "--verbose" }, {})
	end
	function command.umask(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeEnablePatchIndex)
		return made({ "--umask=" .. words.checked_text(value) }, {  })
	end
	function command.no_cache()
		--: returns(OfDarcsOptimizeEnablePatchIndex)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsOptimizeEnablePatchIndex)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsOptimizeEnablePatchIndex)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeEnablePatchIndex)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsOptimizeEnablePatchIndex)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsOptimizeEnablePatchIndex)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsOptimizeEnablePatchIndex)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeEnablePatchIndex)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsOptimizeEnablePatchIndex)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsOptimizeEnablePatchIndex)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsOptimizeEnablePatchIndex)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsOptimizeEnablePatchIndex)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsOptimizeEnablePatchIndex)
		return made({ "--timings" }, {})
	end
	M.optimize_enable_patch_index = command
end

--: OfDarcsOptimizeHttp = { is = "darcs optimize http", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsOptimizeHttp, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsOptimizeHttp)
		return { is = "darcs optimize http", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsOptimizeHttp))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "optimize", "http" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeHttp)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsOptimizeHttp)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeHttp)
		return made({ words.checked_text(value) }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsOptimizeHttp)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.help()
		--: returns(OfDarcsOptimizeHttp)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsOptimizeHttp)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsOptimizeHttp)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsOptimizeHttp)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsOptimizeHttp)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsOptimizeHttp)
		return made({ "--verbose" }, {})
	end
	function command.umask(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeHttp)
		return made({ "--umask=" .. words.checked_text(value) }, {  })
	end
	function command.no_cache()
		--: returns(OfDarcsOptimizeHttp)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsOptimizeHttp)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsOptimizeHttp)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeHttp)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsOptimizeHttp)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsOptimizeHttp)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsOptimizeHttp)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeHttp)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsOptimizeHttp)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsOptimizeHttp)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsOptimizeHttp)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsOptimizeHttp)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsOptimizeHttp)
		return made({ "--timings" }, {})
	end
	M.optimize_http = command
end

--: OfDarcsOptimizeRelink = { is = "darcs optimize relink", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsOptimizeRelink, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsOptimizeRelink)
		return { is = "darcs optimize relink", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsOptimizeRelink))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "optimize", "relink" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeRelink)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsOptimizeRelink)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeRelink)
		return made({ words.checked_text(value) }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsOptimizeRelink)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.sibling(value)
		--: is(value, Place)
		--: returns(OfDarcsOptimizeRelink)
		return made({ "--sibling=" .. value.path }, { value })
	end
	function command.help()
		--: returns(OfDarcsOptimizeRelink)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsOptimizeRelink)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsOptimizeRelink)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsOptimizeRelink)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsOptimizeRelink)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsOptimizeRelink)
		return made({ "--verbose" }, {})
	end
	function command.umask(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeRelink)
		return made({ "--umask=" .. words.checked_text(value) }, {  })
	end
	function command.no_cache()
		--: returns(OfDarcsOptimizeRelink)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsOptimizeRelink)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsOptimizeRelink)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeRelink)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsOptimizeRelink)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsOptimizeRelink)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsOptimizeRelink)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeRelink)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsOptimizeRelink)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsOptimizeRelink)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsOptimizeRelink)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsOptimizeRelink)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsOptimizeRelink)
		return made({ "--timings" }, {})
	end
	M.optimize_relink = command
end

--: OfDarcsOptimizeReorder = { is = "darcs optimize reorder", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsOptimizeReorder, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsOptimizeReorder)
		return { is = "darcs optimize reorder", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsOptimizeReorder))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "optimize", "reorder" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeReorder)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsOptimizeReorder)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeReorder)
		return made({ words.checked_text(value) }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsOptimizeReorder)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.deep()
		--: returns(OfDarcsOptimizeReorder)
		return made({ "--deep" }, {})
	end
	function command.shallow()
		--: returns(OfDarcsOptimizeReorder)
		return made({ "--shallow" }, {})
	end
	function command.help()
		--: returns(OfDarcsOptimizeReorder)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsOptimizeReorder)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsOptimizeReorder)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsOptimizeReorder)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsOptimizeReorder)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsOptimizeReorder)
		return made({ "--verbose" }, {})
	end
	function command.umask(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeReorder)
		return made({ "--umask=" .. words.checked_text(value) }, {  })
	end
	function command.no_cache()
		--: returns(OfDarcsOptimizeReorder)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsOptimizeReorder)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsOptimizeReorder)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeReorder)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsOptimizeReorder)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsOptimizeReorder)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsOptimizeReorder)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeReorder)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsOptimizeReorder)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsOptimizeReorder)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsOptimizeReorder)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsOptimizeReorder)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsOptimizeReorder)
		return made({ "--timings" }, {})
	end
	M.optimize_reorder = command
end

--: OfDarcsOptimizeUncompress = { is = "darcs optimize uncompress", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsOptimizeUncompress, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsOptimizeUncompress)
		return { is = "darcs optimize uncompress", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsOptimizeUncompress))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "optimize", "uncompress" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeUncompress)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsOptimizeUncompress)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeUncompress)
		return made({ words.checked_text(value) }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsOptimizeUncompress)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.help()
		--: returns(OfDarcsOptimizeUncompress)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsOptimizeUncompress)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsOptimizeUncompress)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsOptimizeUncompress)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsOptimizeUncompress)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsOptimizeUncompress)
		return made({ "--verbose" }, {})
	end
	function command.umask(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeUncompress)
		return made({ "--umask=" .. words.checked_text(value) }, {  })
	end
	function command.no_cache()
		--: returns(OfDarcsOptimizeUncompress)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsOptimizeUncompress)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsOptimizeUncompress)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeUncompress)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsOptimizeUncompress)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsOptimizeUncompress)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsOptimizeUncompress)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeUncompress)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsOptimizeUncompress)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsOptimizeUncompress)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsOptimizeUncompress)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsOptimizeUncompress)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsOptimizeUncompress)
		return made({ "--timings" }, {})
	end
	M.optimize_uncompress = command
end

--: OfDarcsOptimizeUpgrade = { is = "darcs optimize upgrade", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsOptimizeUpgrade, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsOptimizeUpgrade)
		return { is = "darcs optimize upgrade", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsOptimizeUpgrade))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "optimize", "upgrade" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeUpgrade)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsOptimizeUpgrade)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeUpgrade)
		return made({ words.checked_text(value) }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsOptimizeUpgrade)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.help()
		--: returns(OfDarcsOptimizeUpgrade)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsOptimizeUpgrade)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsOptimizeUpgrade)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsOptimizeUpgrade)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsOptimizeUpgrade)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsOptimizeUpgrade)
		return made({ "--verbose" }, {})
	end
	function command.umask(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeUpgrade)
		return made({ "--umask=" .. words.checked_text(value) }, {  })
	end
	function command.no_cache()
		--: returns(OfDarcsOptimizeUpgrade)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsOptimizeUpgrade)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsOptimizeUpgrade)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeUpgrade)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsOptimizeUpgrade)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsOptimizeUpgrade)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsOptimizeUpgrade)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsOptimizeUpgrade)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsOptimizeUpgrade)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsOptimizeUpgrade)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsOptimizeUpgrade)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsOptimizeUpgrade)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsOptimizeUpgrade)
		return made({ "--timings" }, {})
	end
	M.optimize_upgrade = command
end

--: OfDarcsPull = { is = "darcs pull", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsPull, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsPull)
		return { is = "darcs pull", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsPull))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "pull" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsPull)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsPull)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsPull)
		return made({ words.checked_text(value) }, {})
	end
	function command.matches(value)
		--: is(value, String)
		--: returns(OfDarcsPull)
		return made({ "--matches=" .. words.checked_text(value) }, {  })
	end
	function command.patches(value)
		--: is(value, String)
		--: returns(OfDarcsPull)
		return made({ "--patches=" .. words.checked_text(value) }, {  })
	end
	function command.tags(value)
		--: is(value, String)
		--: returns(OfDarcsPull)
		return made({ "--tags=" .. words.checked_text(value) }, {  })
	end
	function command.hash(value)
		--: is(value, String)
		--: returns(OfDarcsPull)
		return made({ "--hash=" .. words.checked_text(value) }, {  })
	end
	function command.reorder_patches()
		--: returns(OfDarcsPull)
		return made({ "--reorder-patches" }, {})
	end
	function command.no_reorder_patches()
		--: returns(OfDarcsPull)
		return made({ "--no-reorder-patches" }, {})
	end
	function command.all()
		--: returns(OfDarcsPull)
		return made({ "--all" }, {})
	end
	function command.no_interactive()
		--: returns(OfDarcsPull)
		return made({ "--no-interactive" }, {})
	end
	function command.interactive()
		--: returns(OfDarcsPull)
		return made({ "--interactive" }, {})
	end
	function command.mark_conflicts()
		--: returns(OfDarcsPull)
		return made({ "--mark-conflicts" }, {})
	end
	function command.allow_conflicts()
		--: returns(OfDarcsPull)
		return made({ "--allow-conflicts" }, {})
	end
	function command.external_merge(value)
		--: is(value, String)
		--: returns(OfDarcsPull)
		return made({ "--external-merge=" .. words.checked_text(value) }, {  })
	end
	function command.dont_allow_conflicts()
		--: returns(OfDarcsPull)
		return made({ "--dont-allow-conflicts" }, {})
	end
	function command.no_allow_conflicts()
		--: returns(OfDarcsPull)
		return made({ "--no-allow-conflicts" }, {})
	end
	function command.no_resolve_conflicts()
		--: returns(OfDarcsPull)
		return made({ "--no-resolve-conflicts" }, {})
	end
	function command.skip_conflicts()
		--: returns(OfDarcsPull)
		return made({ "--skip-conflicts" }, {})
	end
	function command.test()
		--: returns(OfDarcsPull)
		return made({ "--test" }, {})
	end
	function command.no_test()
		--: returns(OfDarcsPull)
		return made({ "--no-test" }, {})
	end
	function command.leave_test_directory()
		--: returns(OfDarcsPull)
		return made({ "--leave-test-directory" }, {})
	end
	function command.remove_test_directory()
		--: returns(OfDarcsPull)
		return made({ "--remove-test-directory" }, {})
	end
	function command.dry_run()
		--: returns(OfDarcsPull)
		return made({ "--dry-run" }, {})
	end
	function command.xml_output()
		--: returns(OfDarcsPull)
		return made({ "--xml-output" }, {})
	end
	function command.summary()
		--: returns(OfDarcsPull)
		return made({ "--summary" }, {})
	end
	function command.no_summary()
		--: returns(OfDarcsPull)
		return made({ "--no-summary" }, {})
	end
	function command.no_deps()
		--: returns(OfDarcsPull)
		return made({ "--no-deps" }, {})
	end
	function command.auto_deps()
		--: returns(OfDarcsPull)
		return made({ "--auto-deps" }, {})
	end
	function command.dont_prompt_for_dependencies()
		--: returns(OfDarcsPull)
		return made({ "--dont-prompt-for-dependencies" }, {})
	end
	function command.prompt_deps()
		--: returns(OfDarcsPull)
		return made({ "--prompt-deps" }, {})
	end
	function command.prompt_for_dependencies()
		--: returns(OfDarcsPull)
		return made({ "--prompt-for-dependencies" }, {})
	end
	function command.set_default()
		--: returns(OfDarcsPull)
		return made({ "--set-default" }, {})
	end
	function command.no_set_default()
		--: returns(OfDarcsPull)
		return made({ "--no-set-default" }, {})
	end
	function command.inherit_default()
		--: returns(OfDarcsPull)
		return made({ "--inherit-default" }, {})
	end
	function command.no_inherit_default()
		--: returns(OfDarcsPull)
		return made({ "--no-inherit-default" }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsPull)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.ignore_unrelated_repos()
		--: returns(OfDarcsPull)
		return made({ "--ignore-unrelated-repos" }, {})
	end
	function command.myers()
		--: returns(OfDarcsPull)
		return made({ "--myers" }, {})
	end
	function command.patience()
		--: returns(OfDarcsPull)
		return made({ "--patience" }, {})
	end
	function command.help()
		--: returns(OfDarcsPull)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsPull)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsPull)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsPull)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsPull)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsPull)
		return made({ "--verbose" }, {})
	end
	function command.intersection()
		--: returns(OfDarcsPull)
		return made({ "--intersection" }, {})
	end
	function command.union()
		--: returns(OfDarcsPull)
		return made({ "--union" }, {})
	end
	function command.complement()
		--: returns(OfDarcsPull)
		return made({ "--complement" }, {})
	end
	function command.set_scripts_executable()
		--: returns(OfDarcsPull)
		return made({ "--set-scripts-executable" }, {})
	end
	function command.dont_set_scripts_executable()
		--: returns(OfDarcsPull)
		return made({ "--dont-set-scripts-executable" }, {})
	end
	function command.no_set_scripts_executable()
		--: returns(OfDarcsPull)
		return made({ "--no-set-scripts-executable" }, {})
	end
	function command.umask(value)
		--: is(value, String)
		--: returns(OfDarcsPull)
		return made({ "--umask=" .. words.checked_text(value) }, {  })
	end
	function command.reverse()
		--: returns(OfDarcsPull)
		return made({ "--reverse" }, {})
	end
	function command.no_reverse()
		--: returns(OfDarcsPull)
		return made({ "--no-reverse" }, {})
	end
	function command.pause_for_gui()
		--: returns(OfDarcsPull)
		return made({ "--pause-for-gui" }, {})
	end
	function command.no_pause_for_gui()
		--: returns(OfDarcsPull)
		return made({ "--no-pause-for-gui" }, {})
	end
	function command.remote_darcs(value)
		--: is(value, String)
		--: returns(OfDarcsPull)
		return made({ "--remote-darcs=" .. words.checked_text(value) }, {  })
	end
	function command.no_cache()
		--: returns(OfDarcsPull)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsPull)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsPull)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsPull)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsPull)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsPull)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsPull)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsPull)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsPull)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsPull)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsPull)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsPull)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsPull)
		return made({ "--timings" }, {})
	end
	M.pull = command
end

--: OfDarcsPush = { is = "darcs push", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsPush, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsPush)
		return { is = "darcs push", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsPush))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "push" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsPush)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsPush)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsPush)
		return made({ words.checked_text(value) }, {})
	end
	function command.matches(value)
		--: is(value, String)
		--: returns(OfDarcsPush)
		return made({ "--matches=" .. words.checked_text(value) }, {  })
	end
	function command.patches(value)
		--: is(value, String)
		--: returns(OfDarcsPush)
		return made({ "--patches=" .. words.checked_text(value) }, {  })
	end
	function command.tags(value)
		--: is(value, String)
		--: returns(OfDarcsPush)
		return made({ "--tags=" .. words.checked_text(value) }, {  })
	end
	function command.hash(value)
		--: is(value, String)
		--: returns(OfDarcsPush)
		return made({ "--hash=" .. words.checked_text(value) }, {  })
	end
	function command.no_deps()
		--: returns(OfDarcsPush)
		return made({ "--no-deps" }, {})
	end
	function command.auto_deps()
		--: returns(OfDarcsPush)
		return made({ "--auto-deps" }, {})
	end
	function command.dont_prompt_for_dependencies()
		--: returns(OfDarcsPush)
		return made({ "--dont-prompt-for-dependencies" }, {})
	end
	function command.prompt_deps()
		--: returns(OfDarcsPush)
		return made({ "--prompt-deps" }, {})
	end
	function command.prompt_for_dependencies()
		--: returns(OfDarcsPush)
		return made({ "--prompt-for-dependencies" }, {})
	end
	function command.all()
		--: returns(OfDarcsPush)
		return made({ "--all" }, {})
	end
	function command.no_interactive()
		--: returns(OfDarcsPush)
		return made({ "--no-interactive" }, {})
	end
	function command.interactive()
		--: returns(OfDarcsPush)
		return made({ "--interactive" }, {})
	end
	function command.sign()
		--: returns(OfDarcsPush)
		return made({ "--sign" }, {})
	end
	function command.sign_as(value)
		--: is(value, String)
		--: returns(OfDarcsPush)
		return made({ "--sign-as=" .. words.checked_text(value) }, {  })
	end
	function command.sign_ssl(value)
		--: is(value, String)
		--: returns(OfDarcsPush)
		return made({ "--sign-ssl=" .. words.checked_text(value) }, {  })
	end
	function command.dont_sign()
		--: returns(OfDarcsPush)
		return made({ "--dont-sign" }, {})
	end
	function command.no_sign()
		--: returns(OfDarcsPush)
		return made({ "--no-sign" }, {})
	end
	function command.dry_run()
		--: returns(OfDarcsPush)
		return made({ "--dry-run" }, {})
	end
	function command.xml_output()
		--: returns(OfDarcsPush)
		return made({ "--xml-output" }, {})
	end
	function command.summary()
		--: returns(OfDarcsPush)
		return made({ "--summary" }, {})
	end
	function command.no_summary()
		--: returns(OfDarcsPush)
		return made({ "--no-summary" }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsPush)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.set_default()
		--: returns(OfDarcsPush)
		return made({ "--set-default" }, {})
	end
	function command.no_set_default()
		--: returns(OfDarcsPush)
		return made({ "--no-set-default" }, {})
	end
	function command.inherit_default()
		--: returns(OfDarcsPush)
		return made({ "--inherit-default" }, {})
	end
	function command.no_inherit_default()
		--: returns(OfDarcsPush)
		return made({ "--no-inherit-default" }, {})
	end
	function command.ignore_unrelated_repos()
		--: returns(OfDarcsPush)
		return made({ "--ignore-unrelated-repos" }, {})
	end
	function command.reorder_patches()
		--: returns(OfDarcsPush)
		return made({ "--reorder-patches" }, {})
	end
	function command.no_reorder_patches()
		--: returns(OfDarcsPush)
		return made({ "--no-reorder-patches" }, {})
	end
	function command.help()
		--: returns(OfDarcsPush)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsPush)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsPush)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsPush)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsPush)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsPush)
		return made({ "--verbose" }, {})
	end
	function command.apply_as(value)
		--: is(value, String)
		--: returns(OfDarcsPush)
		return made({ "--apply-as=" .. words.checked_text(value) }, {  })
	end
	function command.no_apply_as()
		--: returns(OfDarcsPush)
		return made({ "--no-apply-as" }, {})
	end
	function command.reverse()
		--: returns(OfDarcsPush)
		return made({ "--reverse" }, {})
	end
	function command.no_reverse()
		--: returns(OfDarcsPush)
		return made({ "--no-reverse" }, {})
	end
	function command.compress()
		--: returns(OfDarcsPush)
		return made({ "--compress" }, {})
	end
	function command.dont_compress()
		--: returns(OfDarcsPush)
		return made({ "--dont-compress" }, {})
	end
	function command.no_compress()
		--: returns(OfDarcsPush)
		return made({ "--no-compress" }, {})
	end
	function command.remote_darcs(value)
		--: is(value, String)
		--: returns(OfDarcsPush)
		return made({ "--remote-darcs=" .. words.checked_text(value) }, {  })
	end
	function command.no_cache()
		--: returns(OfDarcsPush)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsPush)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsPush)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsPush)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsPush)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsPush)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsPush)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsPush)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsPush)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsPush)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsPush)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsPush)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsPush)
		return made({ "--timings" }, {})
	end
	M.push = command
end

--: OfDarcsRebase = { is = "darcs rebase", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsRebase, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsRebase)
		return { is = "darcs rebase", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsRebase))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "rebase" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsRebase)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsRebase)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsRebase)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfDarcsRebase)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsRebase)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsRebase)
		return made({ "--disable" }, {})
	end
	M.rebase = command
end

--: OfDarcsRebaseApply = { is = "darcs rebase apply", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsRebaseApply, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsRebaseApply)
		return { is = "darcs rebase apply", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsRebaseApply))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "rebase", "apply" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseApply)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsRebaseApply)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseApply)
		return made({ words.checked_text(value) }, {})
	end
	function command.verify(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseApply)
		return made({ "--verify=" .. words.checked_text(value) }, {  })
	end
	function command.verify_ssl(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseApply)
		return made({ "--verify-ssl=" .. words.checked_text(value) }, {  })
	end
	function command.no_verify()
		--: returns(OfDarcsRebaseApply)
		return made({ "--no-verify" }, {})
	end
	function command.reorder_patches()
		--: returns(OfDarcsRebaseApply)
		return made({ "--reorder-patches" }, {})
	end
	function command.no_reorder_patches()
		--: returns(OfDarcsRebaseApply)
		return made({ "--no-reorder-patches" }, {})
	end
	function command.all()
		--: returns(OfDarcsRebaseApply)
		return made({ "--all" }, {})
	end
	function command.no_interactive()
		--: returns(OfDarcsRebaseApply)
		return made({ "--no-interactive" }, {})
	end
	function command.interactive()
		--: returns(OfDarcsRebaseApply)
		return made({ "--interactive" }, {})
	end
	function command.dry_run()
		--: returns(OfDarcsRebaseApply)
		return made({ "--dry-run" }, {})
	end
	function command.xml_output()
		--: returns(OfDarcsRebaseApply)
		return made({ "--xml-output" }, {})
	end
	function command.matches(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseApply)
		return made({ "--matches=" .. words.checked_text(value) }, {  })
	end
	function command.patches(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseApply)
		return made({ "--patches=" .. words.checked_text(value) }, {  })
	end
	function command.tags(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseApply)
		return made({ "--tags=" .. words.checked_text(value) }, {  })
	end
	function command.hash(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseApply)
		return made({ "--hash=" .. words.checked_text(value) }, {  })
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsRebaseApply)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.myers()
		--: returns(OfDarcsRebaseApply)
		return made({ "--myers" }, {})
	end
	function command.patience()
		--: returns(OfDarcsRebaseApply)
		return made({ "--patience" }, {})
	end
	function command.help()
		--: returns(OfDarcsRebaseApply)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsRebaseApply)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsRebaseApply)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsRebaseApply)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsRebaseApply)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsRebaseApply)
		return made({ "--verbose" }, {})
	end
	function command.set_scripts_executable()
		--: returns(OfDarcsRebaseApply)
		return made({ "--set-scripts-executable" }, {})
	end
	function command.dont_set_scripts_executable()
		--: returns(OfDarcsRebaseApply)
		return made({ "--dont-set-scripts-executable" }, {})
	end
	function command.no_set_scripts_executable()
		--: returns(OfDarcsRebaseApply)
		return made({ "--no-set-scripts-executable" }, {})
	end
	function command.umask(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseApply)
		return made({ "--umask=" .. words.checked_text(value) }, {  })
	end
	function command.reverse()
		--: returns(OfDarcsRebaseApply)
		return made({ "--reverse" }, {})
	end
	function command.no_reverse()
		--: returns(OfDarcsRebaseApply)
		return made({ "--no-reverse" }, {})
	end
	function command.pause_for_gui()
		--: returns(OfDarcsRebaseApply)
		return made({ "--pause-for-gui" }, {})
	end
	function command.no_pause_for_gui()
		--: returns(OfDarcsRebaseApply)
		return made({ "--no-pause-for-gui" }, {})
	end
	function command.no_cache()
		--: returns(OfDarcsRebaseApply)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsRebaseApply)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsRebaseApply)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseApply)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsRebaseApply)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsRebaseApply)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsRebaseApply)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseApply)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsRebaseApply)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsRebaseApply)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsRebaseApply)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsRebaseApply)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsRebaseApply)
		return made({ "--timings" }, {})
	end
	M.rebase_apply = command
end

--: OfDarcsRebaseEdit = { is = "darcs rebase edit", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsRebaseEdit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsRebaseEdit)
		return { is = "darcs rebase edit", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsRebaseEdit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "rebase", "edit" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseEdit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsRebaseEdit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseEdit)
		return made({ words.checked_text(value) }, {})
	end
	function command.myers()
		--: returns(OfDarcsRebaseEdit)
		return made({ "--myers" }, {})
	end
	function command.patience()
		--: returns(OfDarcsRebaseEdit)
		return made({ "--patience" }, {})
	end
	function command.summary()
		--: returns(OfDarcsRebaseEdit)
		return made({ "--summary" }, {})
	end
	function command.no_summary()
		--: returns(OfDarcsRebaseEdit)
		return made({ "--no-summary" }, {})
	end
	function command.help()
		--: returns(OfDarcsRebaseEdit)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsRebaseEdit)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsRebaseEdit)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsRebaseEdit)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsRebaseEdit)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsRebaseEdit)
		return made({ "--verbose" }, {})
	end
	function command.umask(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseEdit)
		return made({ "--umask=" .. words.checked_text(value) }, {  })
	end
	function command.no_cache()
		--: returns(OfDarcsRebaseEdit)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsRebaseEdit)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsRebaseEdit)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseEdit)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsRebaseEdit)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsRebaseEdit)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsRebaseEdit)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseEdit)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsRebaseEdit)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsRebaseEdit)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsRebaseEdit)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsRebaseEdit)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsRebaseEdit)
		return made({ "--timings" }, {})
	end
	M.rebase_edit = command
end

--: OfDarcsRebaseLog = { is = "darcs rebase log", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsRebaseLog, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsRebaseLog)
		return { is = "darcs rebase log", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsRebaseLog))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "rebase", "log" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseLog)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsRebaseLog)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseLog)
		return made({ words.checked_text(value) }, {})
	end
	function command.summary()
		--: returns(OfDarcsRebaseLog)
		return made({ "--summary" }, {})
	end
	function command.no_summary()
		--: returns(OfDarcsRebaseLog)
		return made({ "--no-summary" }, {})
	end
	function command.all()
		--: returns(OfDarcsRebaseLog)
		return made({ "--all" }, {})
	end
	function command.no_interactive()
		--: returns(OfDarcsRebaseLog)
		return made({ "--no-interactive" }, {})
	end
	function command.interactive()
		--: returns(OfDarcsRebaseLog)
		return made({ "--interactive" }, {})
	end
	function command.help()
		--: returns(OfDarcsRebaseLog)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsRebaseLog)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsRebaseLog)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsRebaseLog)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsRebaseLog)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsRebaseLog)
		return made({ "--verbose" }, {})
	end
	function command.no_cache()
		--: returns(OfDarcsRebaseLog)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsRebaseLog)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsRebaseLog)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseLog)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsRebaseLog)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsRebaseLog)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsRebaseLog)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseLog)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsRebaseLog)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsRebaseLog)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsRebaseLog)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsRebaseLog)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsRebaseLog)
		return made({ "--timings" }, {})
	end
	M.rebase_log = command
end

--: OfDarcsRebaseObliterate = { is = "darcs rebase obliterate", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsRebaseObliterate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsRebaseObliterate)
		return { is = "darcs rebase obliterate", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsRebaseObliterate))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "rebase", "obliterate" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseObliterate)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsRebaseObliterate)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseObliterate)
		return made({ words.checked_text(value) }, {})
	end
	function command.myers()
		--: returns(OfDarcsRebaseObliterate)
		return made({ "--myers" }, {})
	end
	function command.patience()
		--: returns(OfDarcsRebaseObliterate)
		return made({ "--patience" }, {})
	end
	function command.help()
		--: returns(OfDarcsRebaseObliterate)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsRebaseObliterate)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsRebaseObliterate)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsRebaseObliterate)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsRebaseObliterate)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsRebaseObliterate)
		return made({ "--verbose" }, {})
	end
	function command.umask(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseObliterate)
		return made({ "--umask=" .. words.checked_text(value) }, {  })
	end
	function command.no_cache()
		--: returns(OfDarcsRebaseObliterate)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsRebaseObliterate)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsRebaseObliterate)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseObliterate)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsRebaseObliterate)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsRebaseObliterate)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsRebaseObliterate)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseObliterate)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsRebaseObliterate)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsRebaseObliterate)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsRebaseObliterate)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsRebaseObliterate)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsRebaseObliterate)
		return made({ "--timings" }, {})
	end
	M.rebase_obliterate = command
end

--: OfDarcsRebasePull = { is = "darcs rebase pull", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsRebasePull, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsRebasePull)
		return { is = "darcs rebase pull", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsRebasePull))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "rebase", "pull" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsRebasePull)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsRebasePull)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsRebasePull)
		return made({ words.checked_text(value) }, {})
	end
	function command.matches(value)
		--: is(value, String)
		--: returns(OfDarcsRebasePull)
		return made({ "--matches=" .. words.checked_text(value) }, {  })
	end
	function command.patches(value)
		--: is(value, String)
		--: returns(OfDarcsRebasePull)
		return made({ "--patches=" .. words.checked_text(value) }, {  })
	end
	function command.tags(value)
		--: is(value, String)
		--: returns(OfDarcsRebasePull)
		return made({ "--tags=" .. words.checked_text(value) }, {  })
	end
	function command.hash(value)
		--: is(value, String)
		--: returns(OfDarcsRebasePull)
		return made({ "--hash=" .. words.checked_text(value) }, {  })
	end
	function command.reorder_patches()
		--: returns(OfDarcsRebasePull)
		return made({ "--reorder-patches" }, {})
	end
	function command.no_reorder_patches()
		--: returns(OfDarcsRebasePull)
		return made({ "--no-reorder-patches" }, {})
	end
	function command.all()
		--: returns(OfDarcsRebasePull)
		return made({ "--all" }, {})
	end
	function command.no_interactive()
		--: returns(OfDarcsRebasePull)
		return made({ "--no-interactive" }, {})
	end
	function command.interactive()
		--: returns(OfDarcsRebasePull)
		return made({ "--interactive" }, {})
	end
	function command.mark_conflicts()
		--: returns(OfDarcsRebasePull)
		return made({ "--mark-conflicts" }, {})
	end
	function command.allow_conflicts()
		--: returns(OfDarcsRebasePull)
		return made({ "--allow-conflicts" }, {})
	end
	function command.external_merge(value)
		--: is(value, String)
		--: returns(OfDarcsRebasePull)
		return made({ "--external-merge=" .. words.checked_text(value) }, {  })
	end
	function command.dont_allow_conflicts()
		--: returns(OfDarcsRebasePull)
		return made({ "--dont-allow-conflicts" }, {})
	end
	function command.no_allow_conflicts()
		--: returns(OfDarcsRebasePull)
		return made({ "--no-allow-conflicts" }, {})
	end
	function command.no_resolve_conflicts()
		--: returns(OfDarcsRebasePull)
		return made({ "--no-resolve-conflicts" }, {})
	end
	function command.skip_conflicts()
		--: returns(OfDarcsRebasePull)
		return made({ "--skip-conflicts" }, {})
	end
	function command.test()
		--: returns(OfDarcsRebasePull)
		return made({ "--test" }, {})
	end
	function command.no_test()
		--: returns(OfDarcsRebasePull)
		return made({ "--no-test" }, {})
	end
	function command.leave_test_directory()
		--: returns(OfDarcsRebasePull)
		return made({ "--leave-test-directory" }, {})
	end
	function command.remove_test_directory()
		--: returns(OfDarcsRebasePull)
		return made({ "--remove-test-directory" }, {})
	end
	function command.dry_run()
		--: returns(OfDarcsRebasePull)
		return made({ "--dry-run" }, {})
	end
	function command.xml_output()
		--: returns(OfDarcsRebasePull)
		return made({ "--xml-output" }, {})
	end
	function command.summary()
		--: returns(OfDarcsRebasePull)
		return made({ "--summary" }, {})
	end
	function command.no_summary()
		--: returns(OfDarcsRebasePull)
		return made({ "--no-summary" }, {})
	end
	function command.no_deps()
		--: returns(OfDarcsRebasePull)
		return made({ "--no-deps" }, {})
	end
	function command.auto_deps()
		--: returns(OfDarcsRebasePull)
		return made({ "--auto-deps" }, {})
	end
	function command.dont_prompt_for_dependencies()
		--: returns(OfDarcsRebasePull)
		return made({ "--dont-prompt-for-dependencies" }, {})
	end
	function command.prompt_deps()
		--: returns(OfDarcsRebasePull)
		return made({ "--prompt-deps" }, {})
	end
	function command.prompt_for_dependencies()
		--: returns(OfDarcsRebasePull)
		return made({ "--prompt-for-dependencies" }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsRebasePull)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.ignore_unrelated_repos()
		--: returns(OfDarcsRebasePull)
		return made({ "--ignore-unrelated-repos" }, {})
	end
	function command.myers()
		--: returns(OfDarcsRebasePull)
		return made({ "--myers" }, {})
	end
	function command.patience()
		--: returns(OfDarcsRebasePull)
		return made({ "--patience" }, {})
	end
	function command.help()
		--: returns(OfDarcsRebasePull)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsRebasePull)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsRebasePull)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsRebasePull)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsRebasePull)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsRebasePull)
		return made({ "--verbose" }, {})
	end
	function command.intersection()
		--: returns(OfDarcsRebasePull)
		return made({ "--intersection" }, {})
	end
	function command.union()
		--: returns(OfDarcsRebasePull)
		return made({ "--union" }, {})
	end
	function command.complement()
		--: returns(OfDarcsRebasePull)
		return made({ "--complement" }, {})
	end
	function command.set_scripts_executable()
		--: returns(OfDarcsRebasePull)
		return made({ "--set-scripts-executable" }, {})
	end
	function command.dont_set_scripts_executable()
		--: returns(OfDarcsRebasePull)
		return made({ "--dont-set-scripts-executable" }, {})
	end
	function command.no_set_scripts_executable()
		--: returns(OfDarcsRebasePull)
		return made({ "--no-set-scripts-executable" }, {})
	end
	function command.umask(value)
		--: is(value, String)
		--: returns(OfDarcsRebasePull)
		return made({ "--umask=" .. words.checked_text(value) }, {  })
	end
	function command.reverse()
		--: returns(OfDarcsRebasePull)
		return made({ "--reverse" }, {})
	end
	function command.no_reverse()
		--: returns(OfDarcsRebasePull)
		return made({ "--no-reverse" }, {})
	end
	function command.remote_darcs(value)
		--: is(value, String)
		--: returns(OfDarcsRebasePull)
		return made({ "--remote-darcs=" .. words.checked_text(value) }, {  })
	end
	function command.no_cache()
		--: returns(OfDarcsRebasePull)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsRebasePull)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsRebasePull)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsRebasePull)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsRebasePull)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsRebasePull)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsRebasePull)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsRebasePull)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsRebasePull)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsRebasePull)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsRebasePull)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsRebasePull)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsRebasePull)
		return made({ "--timings" }, {})
	end
	M.rebase_pull = command
end

--: OfDarcsRebaseSuspend = { is = "darcs rebase suspend", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsRebaseSuspend, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsRebaseSuspend)
		return { is = "darcs rebase suspend", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsRebaseSuspend))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "rebase", "suspend" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseSuspend)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsRebaseSuspend)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseSuspend)
		return made({ words.checked_text(value) }, {})
	end
	function command.not_in_remote(value)
		--: is(value, Optional(String))
		--: returns(OfDarcsRebaseSuspend)
		if value then return made({ "--not-in-remote=" .. words.checked_text(value) }, {  }) end return made({ "--not-in-remote" }, {})
	end
	function command.from_match(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--from-match=" .. words.checked_text(value) }, {  })
	end
	function command.from_patch(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--from-patch=" .. words.checked_text(value) }, {  })
	end
	function command.from_hash(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--from-hash=" .. words.checked_text(value) }, {  })
	end
	function command.from_tag(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--from-tag=" .. words.checked_text(value) }, {  })
	end
	function command.last(value)
		--: is(value, Number)
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--last=" .. words.text_from_number(value) }, {  })
	end
	function command.matches(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--matches=" .. words.checked_text(value) }, {  })
	end
	function command.patches(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--patches=" .. words.checked_text(value) }, {  })
	end
	function command.tags(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--tags=" .. words.checked_text(value) }, {  })
	end
	function command.hash(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--hash=" .. words.checked_text(value) }, {  })
	end
	function command.no_deps()
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--no-deps" }, {})
	end
	function command.auto_deps()
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--auto-deps" }, {})
	end
	function command.dont_prompt_for_dependencies()
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--dont-prompt-for-dependencies" }, {})
	end
	function command.prompt_deps()
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--prompt-deps" }, {})
	end
	function command.prompt_for_dependencies()
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--prompt-for-dependencies" }, {})
	end
	function command.all()
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--all" }, {})
	end
	function command.no_interactive()
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--no-interactive" }, {})
	end
	function command.interactive()
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--interactive" }, {})
	end
	function command.summary()
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--summary" }, {})
	end
	function command.no_summary()
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--no-summary" }, {})
	end
	function command.myers()
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--myers" }, {})
	end
	function command.patience()
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--patience" }, {})
	end
	function command.help()
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--verbose" }, {})
	end
	function command.reverse()
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--reverse" }, {})
	end
	function command.no_reverse()
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--no-reverse" }, {})
	end
	function command.umask(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--umask=" .. words.checked_text(value) }, {  })
	end
	function command.no_cache()
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsRebaseSuspend)
		return made({ "--timings" }, {})
	end
	M.rebase_suspend = command
end

--: OfDarcsRebaseUnsuspend = { is = "darcs rebase unsuspend", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsRebaseUnsuspend, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsRebaseUnsuspend)
		return { is = "darcs rebase unsuspend", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsRebaseUnsuspend))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "rebase", "unsuspend" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ words.checked_text(value) }, {})
	end
	function command.mark_conflicts()
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--mark-conflicts" }, {})
	end
	function command.allow_conflicts()
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--allow-conflicts" }, {})
	end
	function command.external_merge(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--external-merge=" .. words.checked_text(value) }, {  })
	end
	function command.dont_allow_conflicts()
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--dont-allow-conflicts" }, {})
	end
	function command.no_allow_conflicts()
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--no-allow-conflicts" }, {})
	end
	function command.no_resolve_conflicts()
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--no-resolve-conflicts" }, {})
	end
	function command.skip_conflicts()
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--skip-conflicts" }, {})
	end
	function command.to_match(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--to-match=" .. words.checked_text(value) }, {  })
	end
	function command.to_patch(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--to-patch=" .. words.checked_text(value) }, {  })
	end
	function command.to_hash(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--to-hash=" .. words.checked_text(value) }, {  })
	end
	function command.to_tag(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--to-tag=" .. words.checked_text(value) }, {  })
	end
	function command.last(value)
		--: is(value, Number)
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--last=" .. words.text_from_number(value) }, {  })
	end
	function command.matches(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--matches=" .. words.checked_text(value) }, {  })
	end
	function command.patches(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--patches=" .. words.checked_text(value) }, {  })
	end
	function command.tags(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--tags=" .. words.checked_text(value) }, {  })
	end
	function command.hash(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--hash=" .. words.checked_text(value) }, {  })
	end
	function command.all()
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--all" }, {})
	end
	function command.no_interactive()
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--no-interactive" }, {})
	end
	function command.interactive()
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--interactive" }, {})
	end
	function command.summary()
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--summary" }, {})
	end
	function command.no_summary()
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--no-summary" }, {})
	end
	function command.author(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--author=" .. words.checked_text(value) }, {  })
	end
	function command.select_author()
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--select-author" }, {})
	end
	function command.name(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--name=" .. words.checked_text(value) }, {  })
	end
	function command.ask_deps()
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--ask-deps" }, {})
	end
	function command.no_ask_deps()
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--no-ask-deps" }, {})
	end
	function command.edit_long_comment()
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--edit-long-comment" }, {})
	end
	function command.skip_long_comment()
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--skip-long-comment" }, {})
	end
	function command.prompt_long_comment()
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--prompt-long-comment" }, {})
	end
	function command.keep_date()
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--keep-date" }, {})
	end
	function command.no_keep_date()
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--no-keep-date" }, {})
	end
	function command.myers()
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--myers" }, {})
	end
	function command.patience()
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--patience" }, {})
	end
	function command.help()
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--verbose" }, {})
	end
	function command.no_cache()
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsRebaseUnsuspend)
		return made({ "--timings" }, {})
	end
	M.rebase_unsuspend = command
end

--: OfDarcsRebaseUpgrade = { is = "darcs rebase upgrade", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsRebaseUpgrade, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsRebaseUpgrade)
		return { is = "darcs rebase upgrade", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsRebaseUpgrade))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "rebase", "upgrade" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseUpgrade)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsRebaseUpgrade)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseUpgrade)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfDarcsRebaseUpgrade)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsRebaseUpgrade)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsRebaseUpgrade)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsRebaseUpgrade)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsRebaseUpgrade)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsRebaseUpgrade)
		return made({ "--verbose" }, {})
	end
	function command.umask(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseUpgrade)
		return made({ "--umask=" .. words.checked_text(value) }, {  })
	end
	function command.no_cache()
		--: returns(OfDarcsRebaseUpgrade)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsRebaseUpgrade)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsRebaseUpgrade)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseUpgrade)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsRebaseUpgrade)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsRebaseUpgrade)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsRebaseUpgrade)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsRebaseUpgrade)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsRebaseUpgrade)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsRebaseUpgrade)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsRebaseUpgrade)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsRebaseUpgrade)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsRebaseUpgrade)
		return made({ "--timings" }, {})
	end
	M.rebase_upgrade = command
end

--: OfDarcsRecord = { is = "darcs record", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsRecord, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsRecord)
		return { is = "darcs record", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsRecord))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "record" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsRecord)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsRecord)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsRecord)
		return made({ words.checked_text(value) }, {})
	end
	function command.name(value)
		--: is(value, String)
		--: returns(OfDarcsRecord)
		return made({ "--name=" .. words.checked_text(value) }, {  })
	end
	function command.author(value)
		--: is(value, String)
		--: returns(OfDarcsRecord)
		return made({ "--author=" .. words.checked_text(value) }, {  })
	end
	function command.test()
		--: returns(OfDarcsRecord)
		return made({ "--test" }, {})
	end
	function command.no_test()
		--: returns(OfDarcsRecord)
		return made({ "--no-test" }, {})
	end
	function command.leave_test_directory()
		--: returns(OfDarcsRecord)
		return made({ "--leave-test-directory" }, {})
	end
	function command.remove_test_directory()
		--: returns(OfDarcsRecord)
		return made({ "--remove-test-directory" }, {})
	end
	function command.all()
		--: returns(OfDarcsRecord)
		return made({ "--all" }, {})
	end
	function command.no_interactive()
		--: returns(OfDarcsRecord)
		return made({ "--no-interactive" }, {})
	end
	function command.interactive()
		--: returns(OfDarcsRecord)
		return made({ "--interactive" }, {})
	end
	function command.pipe()
		--: returns(OfDarcsRecord)
		return made({ "--pipe" }, {})
	end
	function command.ask_deps()
		--: returns(OfDarcsRecord)
		return made({ "--ask-deps" }, {})
	end
	function command.no_ask_deps()
		--: returns(OfDarcsRecord)
		return made({ "--no-ask-deps" }, {})
	end
	function command.edit_long_comment()
		--: returns(OfDarcsRecord)
		return made({ "--edit-long-comment" }, {})
	end
	function command.skip_long_comment()
		--: returns(OfDarcsRecord)
		return made({ "--skip-long-comment" }, {})
	end
	function command.prompt_long_comment()
		--: returns(OfDarcsRecord)
		return made({ "--prompt-long-comment" }, {})
	end
	function command.dont_look_for_adds()
		--: returns(OfDarcsRecord)
		return made({ "--dont-look-for-adds" }, {})
	end
	function command.no_look_for_adds()
		--: returns(OfDarcsRecord)
		return made({ "--no-look-for-adds" }, {})
	end
	function command.look_for_adds()
		--: returns(OfDarcsRecord)
		return made({ "--look-for-adds" }, {})
	end
	function command.boring()
		--: returns(OfDarcsRecord)
		return made({ "--boring" }, {})
	end
	function command.look_for_replaces()
		--: returns(OfDarcsRecord)
		return made({ "--look-for-replaces" }, {})
	end
	function command.dont_look_for_replaces()
		--: returns(OfDarcsRecord)
		return made({ "--dont-look-for-replaces" }, {})
	end
	function command.no_look_for_replaces()
		--: returns(OfDarcsRecord)
		return made({ "--no-look-for-replaces" }, {})
	end
	function command.look_for_moves()
		--: returns(OfDarcsRecord)
		return made({ "--look-for-moves" }, {})
	end
	function command.dont_look_for_moves()
		--: returns(OfDarcsRecord)
		return made({ "--dont-look-for-moves" }, {})
	end
	function command.no_look_for_moves()
		--: returns(OfDarcsRecord)
		return made({ "--no-look-for-moves" }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsRecord)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.myers()
		--: returns(OfDarcsRecord)
		return made({ "--myers" }, {})
	end
	function command.patience()
		--: returns(OfDarcsRecord)
		return made({ "--patience" }, {})
	end
	function command.help()
		--: returns(OfDarcsRecord)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsRecord)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsRecord)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsRecord)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsRecord)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsRecord)
		return made({ "--verbose" }, {})
	end
	function command.logfile(value)
		--: is(value, Place)
		--: returns(OfDarcsRecord)
		return made({ "--logfile=" .. value.path }, { value })
	end
	function command.delete_logfile()
		--: returns(OfDarcsRecord)
		return made({ "--delete-logfile" }, {})
	end
	function command.no_delete_logfile()
		--: returns(OfDarcsRecord)
		return made({ "--no-delete-logfile" }, {})
	end
	function command.umask(value)
		--: is(value, String)
		--: returns(OfDarcsRecord)
		return made({ "--umask=" .. words.checked_text(value) }, {  })
	end
	function command.set_scripts_executable()
		--: returns(OfDarcsRecord)
		return made({ "--set-scripts-executable" }, {})
	end
	function command.dont_set_scripts_executable()
		--: returns(OfDarcsRecord)
		return made({ "--dont-set-scripts-executable" }, {})
	end
	function command.no_set_scripts_executable()
		--: returns(OfDarcsRecord)
		return made({ "--no-set-scripts-executable" }, {})
	end
	function command.no_cache()
		--: returns(OfDarcsRecord)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsRecord)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsRecord)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsRecord)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsRecord)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsRecord)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsRecord)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsRecord)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsRecord)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsRecord)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsRecord)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsRecord)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsRecord)
		return made({ "--timings" }, {})
	end
	M.record = command
end

--: OfDarcsRemove = { is = "darcs remove", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsRemove, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsRemove)
		return { is = "darcs remove", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsRemove))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "remove" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsRemove)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsRemove)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsRemove)
		return made({ words.checked_text(value) }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsRemove)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.recursive()
		--: returns(OfDarcsRemove)
		return made({ "--recursive" }, {})
	end
	function command.not_recursive()
		--: returns(OfDarcsRemove)
		return made({ "--not-recursive" }, {})
	end
	function command.no_recursive()
		--: returns(OfDarcsRemove)
		return made({ "--no-recursive" }, {})
	end
	function command.help()
		--: returns(OfDarcsRemove)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsRemove)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsRemove)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsRemove)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsRemove)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsRemove)
		return made({ "--verbose" }, {})
	end
	function command.umask(value)
		--: is(value, String)
		--: returns(OfDarcsRemove)
		return made({ "--umask=" .. words.checked_text(value) }, {  })
	end
	function command.no_cache()
		--: returns(OfDarcsRemove)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsRemove)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsRemove)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsRemove)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsRemove)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsRemove)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsRemove)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsRemove)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsRemove)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsRemove)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsRemove)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsRemove)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsRemove)
		return made({ "--timings" }, {})
	end
	M.remove = command
end

--: OfDarcsRepair = { is = "darcs repair", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsRepair, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsRepair)
		return { is = "darcs repair", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsRepair))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "repair" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsRepair)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsRepair)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsRepair)
		return made({ words.checked_text(value) }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsRepair)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.myers()
		--: returns(OfDarcsRepair)
		return made({ "--myers" }, {})
	end
	function command.patience()
		--: returns(OfDarcsRepair)
		return made({ "--patience" }, {})
	end
	function command.dry_run()
		--: returns(OfDarcsRepair)
		return made({ "--dry-run" }, {})
	end
	function command.help()
		--: returns(OfDarcsRepair)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsRepair)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsRepair)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsRepair)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsRepair)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsRepair)
		return made({ "--verbose" }, {})
	end
	function command.umask(value)
		--: is(value, String)
		--: returns(OfDarcsRepair)
		return made({ "--umask=" .. words.checked_text(value) }, {  })
	end
	function command.no_cache()
		--: returns(OfDarcsRepair)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsRepair)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsRepair)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsRepair)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsRepair)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsRepair)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsRepair)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsRepair)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsRepair)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsRepair)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsRepair)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsRepair)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsRepair)
		return made({ "--timings" }, {})
	end
	M.repair = command
end

--: OfDarcsReplace = { is = "darcs replace", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsReplace, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsReplace)
		return { is = "darcs replace", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsReplace))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "replace" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsReplace)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsReplace)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsReplace)
		return made({ words.checked_text(value) }, {})
	end
	function command.token_chars(value)
		--: is(value, String)
		--: returns(OfDarcsReplace)
		return made({ "--token-chars=" .. words.checked_text(value) }, {  })
	end
	function command.force()
		--: returns(OfDarcsReplace)
		return made({ "--force" }, {})
	end
	function command.no_force()
		--: returns(OfDarcsReplace)
		return made({ "--no-force" }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsReplace)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.help()
		--: returns(OfDarcsReplace)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsReplace)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsReplace)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsReplace)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsReplace)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsReplace)
		return made({ "--verbose" }, {})
	end
	function command.umask(value)
		--: is(value, String)
		--: returns(OfDarcsReplace)
		return made({ "--umask=" .. words.checked_text(value) }, {  })
	end
	function command.no_cache()
		--: returns(OfDarcsReplace)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsReplace)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsReplace)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsReplace)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsReplace)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsReplace)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsReplace)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsReplace)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsReplace)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsReplace)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsReplace)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsReplace)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsReplace)
		return made({ "--timings" }, {})
	end
	M.replace = command
end

--: OfDarcsRevert = { is = "darcs revert", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsRevert, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsRevert)
		return { is = "darcs revert", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsRevert))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "revert" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsRevert)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsRevert)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsRevert)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfDarcsRevert)
		return made({ "--all" }, {})
	end
	function command.no_interactive()
		--: returns(OfDarcsRevert)
		return made({ "--no-interactive" }, {})
	end
	function command.interactive()
		--: returns(OfDarcsRevert)
		return made({ "--interactive" }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsRevert)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.myers()
		--: returns(OfDarcsRevert)
		return made({ "--myers" }, {})
	end
	function command.patience()
		--: returns(OfDarcsRevert)
		return made({ "--patience" }, {})
	end
	function command.dont_look_for_adds()
		--: returns(OfDarcsRevert)
		return made({ "--dont-look-for-adds" }, {})
	end
	function command.no_look_for_adds()
		--: returns(OfDarcsRevert)
		return made({ "--no-look-for-adds" }, {})
	end
	function command.look_for_adds()
		--: returns(OfDarcsRevert)
		return made({ "--look-for-adds" }, {})
	end
	function command.boring()
		--: returns(OfDarcsRevert)
		return made({ "--boring" }, {})
	end
	function command.help()
		--: returns(OfDarcsRevert)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsRevert)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsRevert)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsRevert)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsRevert)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsRevert)
		return made({ "--verbose" }, {})
	end
	function command.umask(value)
		--: is(value, String)
		--: returns(OfDarcsRevert)
		return made({ "--umask=" .. words.checked_text(value) }, {  })
	end
	function command.no_cache()
		--: returns(OfDarcsRevert)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsRevert)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsRevert)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsRevert)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsRevert)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsRevert)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsRevert)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsRevert)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsRevert)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsRevert)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsRevert)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsRevert)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsRevert)
		return made({ "--timings" }, {})
	end
	M.revert = command
end

--: OfDarcsRollback = { is = "darcs rollback", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsRollback, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsRollback)
		return { is = "darcs rollback", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsRollback))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "rollback" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsRollback)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsRollback)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsRollback)
		return made({ words.checked_text(value) }, {})
	end
	function command.from_match(value)
		--: is(value, String)
		--: returns(OfDarcsRollback)
		return made({ "--from-match=" .. words.checked_text(value) }, {  })
	end
	function command.from_patch(value)
		--: is(value, String)
		--: returns(OfDarcsRollback)
		return made({ "--from-patch=" .. words.checked_text(value) }, {  })
	end
	function command.from_hash(value)
		--: is(value, String)
		--: returns(OfDarcsRollback)
		return made({ "--from-hash=" .. words.checked_text(value) }, {  })
	end
	function command.from_tag(value)
		--: is(value, String)
		--: returns(OfDarcsRollback)
		return made({ "--from-tag=" .. words.checked_text(value) }, {  })
	end
	function command.last(value)
		--: is(value, Number)
		--: returns(OfDarcsRollback)
		return made({ "--last=" .. words.text_from_number(value) }, {  })
	end
	function command.matches(value)
		--: is(value, String)
		--: returns(OfDarcsRollback)
		return made({ "--matches=" .. words.checked_text(value) }, {  })
	end
	function command.patches(value)
		--: is(value, String)
		--: returns(OfDarcsRollback)
		return made({ "--patches=" .. words.checked_text(value) }, {  })
	end
	function command.tags(value)
		--: is(value, String)
		--: returns(OfDarcsRollback)
		return made({ "--tags=" .. words.checked_text(value) }, {  })
	end
	function command.hash(value)
		--: is(value, String)
		--: returns(OfDarcsRollback)
		return made({ "--hash=" .. words.checked_text(value) }, {  })
	end
	function command.all()
		--: returns(OfDarcsRollback)
		return made({ "--all" }, {})
	end
	function command.no_interactive()
		--: returns(OfDarcsRollback)
		return made({ "--no-interactive" }, {})
	end
	function command.interactive()
		--: returns(OfDarcsRollback)
		return made({ "--interactive" }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsRollback)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.myers()
		--: returns(OfDarcsRollback)
		return made({ "--myers" }, {})
	end
	function command.patience()
		--: returns(OfDarcsRollback)
		return made({ "--patience" }, {})
	end
	function command.help()
		--: returns(OfDarcsRollback)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsRollback)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsRollback)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsRollback)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsRollback)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsRollback)
		return made({ "--verbose" }, {})
	end
	function command.umask(value)
		--: is(value, String)
		--: returns(OfDarcsRollback)
		return made({ "--umask=" .. words.checked_text(value) }, {  })
	end
	function command.no_cache()
		--: returns(OfDarcsRollback)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsRollback)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsRollback)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsRollback)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsRollback)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsRollback)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsRollback)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsRollback)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsRollback)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsRollback)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsRollback)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsRollback)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsRollback)
		return made({ "--timings" }, {})
	end
	M.rollback = command
end

--: OfDarcsSend = { is = "darcs send", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsSend, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsSend)
		return { is = "darcs send", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsSend))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "send" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsSend)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsSend)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsSend)
		return made({ words.checked_text(value) }, {})
	end
	function command.matches(value)
		--: is(value, String)
		--: returns(OfDarcsSend)
		return made({ "--matches=" .. words.checked_text(value) }, {  })
	end
	function command.patches(value)
		--: is(value, String)
		--: returns(OfDarcsSend)
		return made({ "--patches=" .. words.checked_text(value) }, {  })
	end
	function command.tags(value)
		--: is(value, String)
		--: returns(OfDarcsSend)
		return made({ "--tags=" .. words.checked_text(value) }, {  })
	end
	function command.hash(value)
		--: is(value, String)
		--: returns(OfDarcsSend)
		return made({ "--hash=" .. words.checked_text(value) }, {  })
	end
	function command.no_deps()
		--: returns(OfDarcsSend)
		return made({ "--no-deps" }, {})
	end
	function command.auto_deps()
		--: returns(OfDarcsSend)
		return made({ "--auto-deps" }, {})
	end
	function command.dont_prompt_for_dependencies()
		--: returns(OfDarcsSend)
		return made({ "--dont-prompt-for-dependencies" }, {})
	end
	function command.prompt_deps()
		--: returns(OfDarcsSend)
		return made({ "--prompt-deps" }, {})
	end
	function command.prompt_for_dependencies()
		--: returns(OfDarcsSend)
		return made({ "--prompt-for-dependencies" }, {})
	end
	function command.all()
		--: returns(OfDarcsSend)
		return made({ "--all" }, {})
	end
	function command.no_interactive()
		--: returns(OfDarcsSend)
		return made({ "--no-interactive" }, {})
	end
	function command.interactive()
		--: returns(OfDarcsSend)
		return made({ "--interactive" }, {})
	end
	function command.to(value)
		--: is(value, String)
		--: returns(OfDarcsSend)
		return made({ "--to=" .. words.checked_text(value) }, {  })
	end
	function command.cc(value)
		--: is(value, String)
		--: returns(OfDarcsSend)
		return made({ "--cc=" .. words.checked_text(value) }, {  })
	end
	function command.from(value)
		--: is(value, String)
		--: returns(OfDarcsSend)
		return made({ "--from=" .. words.checked_text(value) }, {  })
	end
	function command.subject(value)
		--: is(value, String)
		--: returns(OfDarcsSend)
		return made({ "--subject=" .. words.checked_text(value) }, {  })
	end
	function command.in_reply_to(value)
		--: is(value, String)
		--: returns(OfDarcsSend)
		return made({ "--in-reply-to=" .. words.checked_text(value) }, {  })
	end
	function command.author(value)
		--: is(value, String)
		--: returns(OfDarcsSend)
		return made({ "--author=" .. words.checked_text(value) }, {  })
	end
	function command.charset(value)
		--: is(value, String)
		--: returns(OfDarcsSend)
		return made({ "--charset=" .. words.checked_text(value) }, {  })
	end
	function command.mail()
		--: returns(OfDarcsSend)
		return made({ "--mail" }, {})
	end
	function command.sendmail_command(value)
		--: is(value, String)
		--: returns(OfDarcsSend)
		return made({ "--sendmail-command=" .. words.checked_text(value) }, {  })
	end
	function command.output(value)
		--: is(value, Place)
		--: returns(OfDarcsSend)
		return made({ "--output=" .. value.path }, { value })
	end
	function command.output_auto_name(value)
		--: is(value, Optional(Place))
		--: returns(OfDarcsSend)
		if value then return made({ "--output-auto-name=" .. value.path }, { value }) end return made({ "--output-auto-name" }, {})
	end
	function command.sign()
		--: returns(OfDarcsSend)
		return made({ "--sign" }, {})
	end
	function command.sign_as(value)
		--: is(value, String)
		--: returns(OfDarcsSend)
		return made({ "--sign-as=" .. words.checked_text(value) }, {  })
	end
	function command.sign_ssl(value)
		--: is(value, String)
		--: returns(OfDarcsSend)
		return made({ "--sign-ssl=" .. words.checked_text(value) }, {  })
	end
	function command.dont_sign()
		--: returns(OfDarcsSend)
		return made({ "--dont-sign" }, {})
	end
	function command.no_sign()
		--: returns(OfDarcsSend)
		return made({ "--no-sign" }, {})
	end
	function command.dry_run()
		--: returns(OfDarcsSend)
		return made({ "--dry-run" }, {})
	end
	function command.xml_output()
		--: returns(OfDarcsSend)
		return made({ "--xml-output" }, {})
	end
	function command.summary()
		--: returns(OfDarcsSend)
		return made({ "--summary" }, {})
	end
	function command.no_summary()
		--: returns(OfDarcsSend)
		return made({ "--no-summary" }, {})
	end
	function command.edit_description()
		--: returns(OfDarcsSend)
		return made({ "--edit-description" }, {})
	end
	function command.dont_edit_description()
		--: returns(OfDarcsSend)
		return made({ "--dont-edit-description" }, {})
	end
	function command.no_edit_description()
		--: returns(OfDarcsSend)
		return made({ "--no-edit-description" }, {})
	end
	function command.set_default()
		--: returns(OfDarcsSend)
		return made({ "--set-default" }, {})
	end
	function command.no_set_default()
		--: returns(OfDarcsSend)
		return made({ "--no-set-default" }, {})
	end
	function command.inherit_default()
		--: returns(OfDarcsSend)
		return made({ "--inherit-default" }, {})
	end
	function command.no_inherit_default()
		--: returns(OfDarcsSend)
		return made({ "--no-inherit-default" }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsSend)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.minimize()
		--: returns(OfDarcsSend)
		return made({ "--minimize" }, {})
	end
	function command.no_minimize()
		--: returns(OfDarcsSend)
		return made({ "--no-minimize" }, {})
	end
	function command.ignore_unrelated_repos()
		--: returns(OfDarcsSend)
		return made({ "--ignore-unrelated-repos" }, {})
	end
	function command.help()
		--: returns(OfDarcsSend)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsSend)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsSend)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsSend)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsSend)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsSend)
		return made({ "--verbose" }, {})
	end
	function command.logfile(value)
		--: is(value, Place)
		--: returns(OfDarcsSend)
		return made({ "--logfile=" .. value.path }, { value })
	end
	function command.delete_logfile()
		--: returns(OfDarcsSend)
		return made({ "--delete-logfile" }, {})
	end
	function command.no_delete_logfile()
		--: returns(OfDarcsSend)
		return made({ "--no-delete-logfile" }, {})
	end
	function command.context(value)
		--: is(value, Place)
		--: returns(OfDarcsSend)
		return made({ "--context=" .. value.path }, { value })
	end
	function command.reverse()
		--: returns(OfDarcsSend)
		return made({ "--reverse" }, {})
	end
	function command.no_reverse()
		--: returns(OfDarcsSend)
		return made({ "--no-reverse" }, {})
	end
	function command.remote_darcs(value)
		--: is(value, String)
		--: returns(OfDarcsSend)
		return made({ "--remote-darcs=" .. words.checked_text(value) }, {  })
	end
	function command.no_cache()
		--: returns(OfDarcsSend)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsSend)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsSend)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsSend)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsSend)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsSend)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsSend)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsSend)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsSend)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsSend)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsSend)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsSend)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsSend)
		return made({ "--timings" }, {})
	end
	M.send = command
end

--: OfDarcsSetpref = { is = "darcs setpref", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsSetpref, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsSetpref)
		return { is = "darcs setpref", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsSetpref))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "setpref" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsSetpref)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsSetpref)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsSetpref)
		return made({ words.checked_text(value) }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsSetpref)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.help()
		--: returns(OfDarcsSetpref)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsSetpref)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsSetpref)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsSetpref)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsSetpref)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsSetpref)
		return made({ "--verbose" }, {})
	end
	function command.umask(value)
		--: is(value, String)
		--: returns(OfDarcsSetpref)
		return made({ "--umask=" .. words.checked_text(value) }, {  })
	end
	function command.no_cache()
		--: returns(OfDarcsSetpref)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsSetpref)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsSetpref)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsSetpref)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsSetpref)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsSetpref)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsSetpref)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsSetpref)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsSetpref)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsSetpref)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsSetpref)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsSetpref)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsSetpref)
		return made({ "--timings" }, {})
	end
	M.setpref = command
end

--: OfDarcsShow = { is = "darcs show", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsShow, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsShow)
		return { is = "darcs show", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsShow))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "show" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsShow)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsShow)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsShow)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfDarcsShow)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsShow)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsShow)
		return made({ "--disable" }, {})
	end
	M.show = command
end

--: OfDarcsShowAuthors = { is = "darcs show authors", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsShowAuthors, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsShowAuthors)
		return { is = "darcs show authors", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsShowAuthors))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "show", "authors" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsShowAuthors)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsShowAuthors)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsShowAuthors)
		return made({ words.checked_text(value) }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsShowAuthors)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.help()
		--: returns(OfDarcsShowAuthors)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsShowAuthors)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsShowAuthors)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsShowAuthors)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsShowAuthors)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsShowAuthors)
		return made({ "--verbose" }, {})
	end
	function command.no_cache()
		--: returns(OfDarcsShowAuthors)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsShowAuthors)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsShowAuthors)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsShowAuthors)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsShowAuthors)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsShowAuthors)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsShowAuthors)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsShowAuthors)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsShowAuthors)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsShowAuthors)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsShowAuthors)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsShowAuthors)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsShowAuthors)
		return made({ "--timings" }, {})
	end
	M.show_authors = command
end

--: OfDarcsShowContents = { is = "darcs show contents", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsShowContents, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsShowContents)
		return { is = "darcs show contents", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsShowContents))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "show", "contents" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsShowContents)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsShowContents)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsShowContents)
		return made({ words.checked_text(value) }, {})
	end
	function command.match(value)
		--: is(value, String)
		--: returns(OfDarcsShowContents)
		return made({ "--match=" .. words.checked_text(value) }, {  })
	end
	function command.patch(value)
		--: is(value, String)
		--: returns(OfDarcsShowContents)
		return made({ "--patch=" .. words.checked_text(value) }, {  })
	end
	function command.hash(value)
		--: is(value, String)
		--: returns(OfDarcsShowContents)
		return made({ "--hash=" .. words.checked_text(value) }, {  })
	end
	function command.tag(value)
		--: is(value, String)
		--: returns(OfDarcsShowContents)
		return made({ "--tag=" .. words.checked_text(value) }, {  })
	end
	function command.index(value)
		--: is(value, Number)
		--: returns(OfDarcsShowContents)
		return made({ "--index=" .. words.text_from_number(value) }, {  })
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsShowContents)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.help()
		--: returns(OfDarcsShowContents)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsShowContents)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsShowContents)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsShowContents)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsShowContents)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsShowContents)
		return made({ "--verbose" }, {})
	end
	function command.no_cache()
		--: returns(OfDarcsShowContents)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsShowContents)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsShowContents)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsShowContents)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsShowContents)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsShowContents)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsShowContents)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsShowContents)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsShowContents)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsShowContents)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsShowContents)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsShowContents)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsShowContents)
		return made({ "--timings" }, {})
	end
	M.show_contents = command
end

--: OfDarcsShowDependencies = { is = "darcs show dependencies", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsShowDependencies, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsShowDependencies)
		return { is = "darcs show dependencies", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsShowDependencies))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "show", "dependencies" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsShowDependencies)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsShowDependencies)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsShowDependencies)
		return made({ words.checked_text(value) }, {})
	end
	function command.to_match(value)
		--: is(value, String)
		--: returns(OfDarcsShowDependencies)
		return made({ "--to-match=" .. words.checked_text(value) }, {  })
	end
	function command.to_patch(value)
		--: is(value, String)
		--: returns(OfDarcsShowDependencies)
		return made({ "--to-patch=" .. words.checked_text(value) }, {  })
	end
	function command.to_hash(value)
		--: is(value, String)
		--: returns(OfDarcsShowDependencies)
		return made({ "--to-hash=" .. words.checked_text(value) }, {  })
	end
	function command.to_tag(value)
		--: is(value, String)
		--: returns(OfDarcsShowDependencies)
		return made({ "--to-tag=" .. words.checked_text(value) }, {  })
	end
	function command.from_match(value)
		--: is(value, String)
		--: returns(OfDarcsShowDependencies)
		return made({ "--from-match=" .. words.checked_text(value) }, {  })
	end
	function command.from_patch(value)
		--: is(value, String)
		--: returns(OfDarcsShowDependencies)
		return made({ "--from-patch=" .. words.checked_text(value) }, {  })
	end
	function command.from_hash(value)
		--: is(value, String)
		--: returns(OfDarcsShowDependencies)
		return made({ "--from-hash=" .. words.checked_text(value) }, {  })
	end
	function command.from_tag(value)
		--: is(value, String)
		--: returns(OfDarcsShowDependencies)
		return made({ "--from-tag=" .. words.checked_text(value) }, {  })
	end
	function command.last(value)
		--: is(value, Number)
		--: returns(OfDarcsShowDependencies)
		return made({ "--last=" .. words.text_from_number(value) }, {  })
	end
	function command.index(value)
		--: is(value, String)
		--: returns(OfDarcsShowDependencies)
		return made({ "--index=" .. words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfDarcsShowDependencies)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsShowDependencies)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsShowDependencies)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsShowDependencies)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsShowDependencies)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsShowDependencies)
		return made({ "--verbose" }, {})
	end
	function command.no_cache()
		--: returns(OfDarcsShowDependencies)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsShowDependencies)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsShowDependencies)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsShowDependencies)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsShowDependencies)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsShowDependencies)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsShowDependencies)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsShowDependencies)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsShowDependencies)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsShowDependencies)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsShowDependencies)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsShowDependencies)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsShowDependencies)
		return made({ "--timings" }, {})
	end
	M.show_dependencies = command
end

--: OfDarcsShowFiles = { is = "darcs show files", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsShowFiles, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsShowFiles)
		return { is = "darcs show files", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsShowFiles))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "show", "files" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsShowFiles)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsShowFiles)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsShowFiles)
		return made({ words.checked_text(value) }, {})
	end
	function command.files()
		--: returns(OfDarcsShowFiles)
		return made({ "--files" }, {})
	end
	function command.no_files()
		--: returns(OfDarcsShowFiles)
		return made({ "--no-files" }, {})
	end
	function command.directories()
		--: returns(OfDarcsShowFiles)
		return made({ "--directories" }, {})
	end
	function command.no_directories()
		--: returns(OfDarcsShowFiles)
		return made({ "--no-directories" }, {})
	end
	function command.pending()
		--: returns(OfDarcsShowFiles)
		return made({ "--pending" }, {})
	end
	function command.no_pending()
		--: returns(OfDarcsShowFiles)
		return made({ "--no-pending" }, {})
	end
	function command.null()
		--: returns(OfDarcsShowFiles)
		return made({ "--null" }, {})
	end
	function command.match(value)
		--: is(value, String)
		--: returns(OfDarcsShowFiles)
		return made({ "--match=" .. words.checked_text(value) }, {  })
	end
	function command.patch(value)
		--: is(value, String)
		--: returns(OfDarcsShowFiles)
		return made({ "--patch=" .. words.checked_text(value) }, {  })
	end
	function command.hash(value)
		--: is(value, String)
		--: returns(OfDarcsShowFiles)
		return made({ "--hash=" .. words.checked_text(value) }, {  })
	end
	function command.tag(value)
		--: is(value, String)
		--: returns(OfDarcsShowFiles)
		return made({ "--tag=" .. words.checked_text(value) }, {  })
	end
	function command.index(value)
		--: is(value, Number)
		--: returns(OfDarcsShowFiles)
		return made({ "--index=" .. words.text_from_number(value) }, {  })
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsShowFiles)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.help()
		--: returns(OfDarcsShowFiles)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsShowFiles)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsShowFiles)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsShowFiles)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsShowFiles)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsShowFiles)
		return made({ "--verbose" }, {})
	end
	function command.no_cache()
		--: returns(OfDarcsShowFiles)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsShowFiles)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsShowFiles)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsShowFiles)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsShowFiles)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsShowFiles)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsShowFiles)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsShowFiles)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsShowFiles)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsShowFiles)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsShowFiles)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsShowFiles)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsShowFiles)
		return made({ "--timings" }, {})
	end
	M.show_files = command
end

--: OfDarcsShowIndex = { is = "darcs show index", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsShowIndex, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsShowIndex)
		return { is = "darcs show index", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsShowIndex))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "show", "index" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsShowIndex)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsShowIndex)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsShowIndex)
		return made({ words.checked_text(value) }, {})
	end
	function command.null()
		--: returns(OfDarcsShowIndex)
		return made({ "--null" }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsShowIndex)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.help()
		--: returns(OfDarcsShowIndex)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsShowIndex)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsShowIndex)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsShowIndex)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsShowIndex)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsShowIndex)
		return made({ "--verbose" }, {})
	end
	function command.no_cache()
		--: returns(OfDarcsShowIndex)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsShowIndex)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsShowIndex)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsShowIndex)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsShowIndex)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsShowIndex)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsShowIndex)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsShowIndex)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsShowIndex)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsShowIndex)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsShowIndex)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsShowIndex)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsShowIndex)
		return made({ "--timings" }, {})
	end
	M.show_index = command
end

--: OfDarcsShowPatchIndex = { is = "darcs show patch-index", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsShowPatchIndex, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsShowPatchIndex)
		return { is = "darcs show patch-index", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsShowPatchIndex))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "show", "patch-index" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsShowPatchIndex)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsShowPatchIndex)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsShowPatchIndex)
		return made({ words.checked_text(value) }, {})
	end
	function command.null()
		--: returns(OfDarcsShowPatchIndex)
		return made({ "--null" }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsShowPatchIndex)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.help()
		--: returns(OfDarcsShowPatchIndex)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsShowPatchIndex)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsShowPatchIndex)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsShowPatchIndex)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsShowPatchIndex)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsShowPatchIndex)
		return made({ "--verbose" }, {})
	end
	function command.no_cache()
		--: returns(OfDarcsShowPatchIndex)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsShowPatchIndex)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsShowPatchIndex)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsShowPatchIndex)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsShowPatchIndex)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsShowPatchIndex)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsShowPatchIndex)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsShowPatchIndex)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsShowPatchIndex)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsShowPatchIndex)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsShowPatchIndex)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsShowPatchIndex)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsShowPatchIndex)
		return made({ "--timings" }, {})
	end
	M.show_patch_index = command
end

--: OfDarcsShowPristine = { is = "darcs show pristine", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsShowPristine, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsShowPristine)
		return { is = "darcs show pristine", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsShowPristine))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "show", "pristine" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsShowPristine)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsShowPristine)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsShowPristine)
		return made({ words.checked_text(value) }, {})
	end
	function command.null()
		--: returns(OfDarcsShowPristine)
		return made({ "--null" }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsShowPristine)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.help()
		--: returns(OfDarcsShowPristine)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsShowPristine)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsShowPristine)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsShowPristine)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsShowPristine)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsShowPristine)
		return made({ "--verbose" }, {})
	end
	function command.no_cache()
		--: returns(OfDarcsShowPristine)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsShowPristine)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsShowPristine)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsShowPristine)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsShowPristine)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsShowPristine)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsShowPristine)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsShowPristine)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsShowPristine)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsShowPristine)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsShowPristine)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsShowPristine)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsShowPristine)
		return made({ "--timings" }, {})
	end
	M.show_pristine = command
end

--: OfDarcsShowRepo = { is = "darcs show repo", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsShowRepo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsShowRepo)
		return { is = "darcs show repo", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsShowRepo))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "show", "repo" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsShowRepo)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsShowRepo)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsShowRepo)
		return made({ words.checked_text(value) }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsShowRepo)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.xml_output()
		--: returns(OfDarcsShowRepo)
		return made({ "--xml-output" }, {})
	end
	function command.enum_patches()
		--: returns(OfDarcsShowRepo)
		return made({ "--enum-patches" }, {})
	end
	function command.no_enum_patches()
		--: returns(OfDarcsShowRepo)
		return made({ "--no-enum-patches" }, {})
	end
	function command.help()
		--: returns(OfDarcsShowRepo)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsShowRepo)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsShowRepo)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsShowRepo)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsShowRepo)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsShowRepo)
		return made({ "--verbose" }, {})
	end
	function command.no_cache()
		--: returns(OfDarcsShowRepo)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsShowRepo)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsShowRepo)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsShowRepo)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsShowRepo)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsShowRepo)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsShowRepo)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsShowRepo)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsShowRepo)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsShowRepo)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsShowRepo)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsShowRepo)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsShowRepo)
		return made({ "--timings" }, {})
	end
	M.show_repo = command
end

--: OfDarcsShowTags = { is = "darcs show tags", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsShowTags, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsShowTags)
		return { is = "darcs show tags", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsShowTags))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "show", "tags" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsShowTags)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsShowTags)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsShowTags)
		return made({ words.checked_text(value) }, {})
	end
	function command.repo(value)
		--: is(value, String)
		--: returns(OfDarcsShowTags)
		return made({ "--repo=" .. words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfDarcsShowTags)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsShowTags)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsShowTags)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsShowTags)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsShowTags)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsShowTags)
		return made({ "--verbose" }, {})
	end
	function command.no_cache()
		--: returns(OfDarcsShowTags)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsShowTags)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsShowTags)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsShowTags)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsShowTags)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsShowTags)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsShowTags)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsShowTags)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsShowTags)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsShowTags)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsShowTags)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsShowTags)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsShowTags)
		return made({ "--timings" }, {})
	end
	M.show_tags = command
end

--: OfDarcsTag = { is = "darcs tag", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsTag, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsTag)
		return { is = "darcs tag", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsTag))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "tag" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsTag)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsTag)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsTag)
		return made({ words.checked_text(value) }, {})
	end
	function command.name(value)
		--: is(value, String)
		--: returns(OfDarcsTag)
		return made({ "--name=" .. words.checked_text(value) }, {  })
	end
	function command.author(value)
		--: is(value, String)
		--: returns(OfDarcsTag)
		return made({ "--author=" .. words.checked_text(value) }, {  })
	end
	function command.pipe()
		--: returns(OfDarcsTag)
		return made({ "--pipe" }, {})
	end
	function command.edit_long_comment()
		--: returns(OfDarcsTag)
		return made({ "--edit-long-comment" }, {})
	end
	function command.skip_long_comment()
		--: returns(OfDarcsTag)
		return made({ "--skip-long-comment" }, {})
	end
	function command.prompt_long_comment()
		--: returns(OfDarcsTag)
		return made({ "--prompt-long-comment" }, {})
	end
	function command.ask_deps()
		--: returns(OfDarcsTag)
		return made({ "--ask-deps" }, {})
	end
	function command.no_ask_deps()
		--: returns(OfDarcsTag)
		return made({ "--no-ask-deps" }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsTag)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.help()
		--: returns(OfDarcsTag)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsTag)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsTag)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsTag)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsTag)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsTag)
		return made({ "--verbose" }, {})
	end
	function command.umask(value)
		--: is(value, String)
		--: returns(OfDarcsTag)
		return made({ "--umask=" .. words.checked_text(value) }, {  })
	end
	function command.no_cache()
		--: returns(OfDarcsTag)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsTag)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsTag)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsTag)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsTag)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsTag)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsTag)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsTag)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsTag)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsTag)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsTag)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsTag)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsTag)
		return made({ "--timings" }, {})
	end
	M.tag = command
end

--: OfDarcsTest = { is = "darcs test", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsTest, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsTest)
		return { is = "darcs test", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsTest))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "test" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsTest)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsTest)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsTest)
		return made({ words.checked_text(value) }, {})
	end
	function command.once()
		--: returns(OfDarcsTest)
		return made({ "--once" }, {})
	end
	function command.linear()
		--: returns(OfDarcsTest)
		return made({ "--linear" }, {})
	end
	function command.backoff()
		--: returns(OfDarcsTest)
		return made({ "--backoff" }, {})
	end
	function command.bisect()
		--: returns(OfDarcsTest)
		return made({ "--bisect" }, {})
	end
	function command.leave_test_directory()
		--: returns(OfDarcsTest)
		return made({ "--leave-test-directory" }, {})
	end
	function command.remove_test_directory()
		--: returns(OfDarcsTest)
		return made({ "--remove-test-directory" }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsTest)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.help()
		--: returns(OfDarcsTest)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsTest)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsTest)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsTest)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsTest)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsTest)
		return made({ "--verbose" }, {})
	end
	function command.set_scripts_executable()
		--: returns(OfDarcsTest)
		return made({ "--set-scripts-executable" }, {})
	end
	function command.dont_set_scripts_executable()
		--: returns(OfDarcsTest)
		return made({ "--dont-set-scripts-executable" }, {})
	end
	function command.no_set_scripts_executable()
		--: returns(OfDarcsTest)
		return made({ "--no-set-scripts-executable" }, {})
	end
	function command.shrink_failure()
		--: returns(OfDarcsTest)
		return made({ "--shrink-failure" }, {})
	end
	function command.no_shrink_failure()
		--: returns(OfDarcsTest)
		return made({ "--no-shrink-failure" }, {})
	end
	function command.no_cache()
		--: returns(OfDarcsTest)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsTest)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsTest)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsTest)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsTest)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsTest)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsTest)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsTest)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsTest)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsTest)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsTest)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsTest)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsTest)
		return made({ "--timings" }, {})
	end
	M.test = command
end

--: OfDarcsUnrecord = { is = "darcs unrecord", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsUnrecord, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsUnrecord)
		return { is = "darcs unrecord", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsUnrecord))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "unrecord" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsUnrecord)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsUnrecord)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsUnrecord)
		return made({ words.checked_text(value) }, {})
	end
	function command.not_in_remote(value)
		--: is(value, Optional(String))
		--: returns(OfDarcsUnrecord)
		if value then return made({ "--not-in-remote=" .. words.checked_text(value) }, {  }) end return made({ "--not-in-remote" }, {})
	end
	function command.from_match(value)
		--: is(value, String)
		--: returns(OfDarcsUnrecord)
		return made({ "--from-match=" .. words.checked_text(value) }, {  })
	end
	function command.from_patch(value)
		--: is(value, String)
		--: returns(OfDarcsUnrecord)
		return made({ "--from-patch=" .. words.checked_text(value) }, {  })
	end
	function command.from_hash(value)
		--: is(value, String)
		--: returns(OfDarcsUnrecord)
		return made({ "--from-hash=" .. words.checked_text(value) }, {  })
	end
	function command.from_tag(value)
		--: is(value, String)
		--: returns(OfDarcsUnrecord)
		return made({ "--from-tag=" .. words.checked_text(value) }, {  })
	end
	function command.last(value)
		--: is(value, Number)
		--: returns(OfDarcsUnrecord)
		return made({ "--last=" .. words.text_from_number(value) }, {  })
	end
	function command.matches(value)
		--: is(value, String)
		--: returns(OfDarcsUnrecord)
		return made({ "--matches=" .. words.checked_text(value) }, {  })
	end
	function command.patches(value)
		--: is(value, String)
		--: returns(OfDarcsUnrecord)
		return made({ "--patches=" .. words.checked_text(value) }, {  })
	end
	function command.tags(value)
		--: is(value, String)
		--: returns(OfDarcsUnrecord)
		return made({ "--tags=" .. words.checked_text(value) }, {  })
	end
	function command.hash(value)
		--: is(value, String)
		--: returns(OfDarcsUnrecord)
		return made({ "--hash=" .. words.checked_text(value) }, {  })
	end
	function command.no_deps()
		--: returns(OfDarcsUnrecord)
		return made({ "--no-deps" }, {})
	end
	function command.auto_deps()
		--: returns(OfDarcsUnrecord)
		return made({ "--auto-deps" }, {})
	end
	function command.dont_prompt_for_dependencies()
		--: returns(OfDarcsUnrecord)
		return made({ "--dont-prompt-for-dependencies" }, {})
	end
	function command.prompt_deps()
		--: returns(OfDarcsUnrecord)
		return made({ "--prompt-deps" }, {})
	end
	function command.prompt_for_dependencies()
		--: returns(OfDarcsUnrecord)
		return made({ "--prompt-for-dependencies" }, {})
	end
	function command.all()
		--: returns(OfDarcsUnrecord)
		return made({ "--all" }, {})
	end
	function command.no_interactive()
		--: returns(OfDarcsUnrecord)
		return made({ "--no-interactive" }, {})
	end
	function command.interactive()
		--: returns(OfDarcsUnrecord)
		return made({ "--interactive" }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsUnrecord)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.help()
		--: returns(OfDarcsUnrecord)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsUnrecord)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsUnrecord)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsUnrecord)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsUnrecord)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsUnrecord)
		return made({ "--verbose" }, {})
	end
	function command.umask(value)
		--: is(value, String)
		--: returns(OfDarcsUnrecord)
		return made({ "--umask=" .. words.checked_text(value) }, {  })
	end
	function command.reverse()
		--: returns(OfDarcsUnrecord)
		return made({ "--reverse" }, {})
	end
	function command.no_reverse()
		--: returns(OfDarcsUnrecord)
		return made({ "--no-reverse" }, {})
	end
	function command.no_cache()
		--: returns(OfDarcsUnrecord)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsUnrecord)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsUnrecord)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsUnrecord)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsUnrecord)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsUnrecord)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsUnrecord)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsUnrecord)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsUnrecord)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsUnrecord)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsUnrecord)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsUnrecord)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsUnrecord)
		return made({ "--timings" }, {})
	end
	M.unrecord = command
end

--: OfDarcsUnrevert = { is = "darcs unrevert", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsUnrevert, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsUnrevert)
		return { is = "darcs unrevert", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsUnrevert))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "unrevert" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsUnrevert)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsUnrevert)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsUnrevert)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfDarcsUnrevert)
		return made({ "--all" }, {})
	end
	function command.no_interactive()
		--: returns(OfDarcsUnrevert)
		return made({ "--no-interactive" }, {})
	end
	function command.interactive()
		--: returns(OfDarcsUnrevert)
		return made({ "--interactive" }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsUnrevert)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.myers()
		--: returns(OfDarcsUnrevert)
		return made({ "--myers" }, {})
	end
	function command.patience()
		--: returns(OfDarcsUnrevert)
		return made({ "--patience" }, {})
	end
	function command.help()
		--: returns(OfDarcsUnrevert)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsUnrevert)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsUnrevert)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsUnrevert)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsUnrevert)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsUnrevert)
		return made({ "--verbose" }, {})
	end
	function command.umask(value)
		--: is(value, String)
		--: returns(OfDarcsUnrevert)
		return made({ "--umask=" .. words.checked_text(value) }, {  })
	end
	function command.no_cache()
		--: returns(OfDarcsUnrevert)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsUnrevert)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsUnrevert)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsUnrevert)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsUnrevert)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsUnrevert)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsUnrevert)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsUnrevert)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsUnrevert)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsUnrevert)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsUnrevert)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsUnrevert)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsUnrevert)
		return made({ "--timings" }, {})
	end
	M.unrevert = command
end

--: OfDarcsWhatsnew = { is = "darcs whatsnew", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfDarcsWhatsnew, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfDarcsWhatsnew)
		return { is = "darcs whatsnew", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfDarcsWhatsnew))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("darcs", { "whatsnew" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfDarcsWhatsnew)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfDarcsWhatsnew)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfDarcsWhatsnew)
		return made({ words.checked_text(value) }, {})
	end
	function command.summary()
		--: returns(OfDarcsWhatsnew)
		return made({ "--summary" }, {})
	end
	function command.no_summary()
		--: returns(OfDarcsWhatsnew)
		return made({ "--no-summary" }, {})
	end
	function command.unified()
		--: returns(OfDarcsWhatsnew)
		return made({ "--unified" }, {})
	end
	function command.no_unified()
		--: returns(OfDarcsWhatsnew)
		return made({ "--no-unified" }, {})
	end
	function command.human_readable()
		--: returns(OfDarcsWhatsnew)
		return made({ "--human-readable" }, {})
	end
	function command.machine_readable()
		--: returns(OfDarcsWhatsnew)
		return made({ "--machine-readable" }, {})
	end
	function command.dont_look_for_adds()
		--: returns(OfDarcsWhatsnew)
		return made({ "--dont-look-for-adds" }, {})
	end
	function command.no_look_for_adds()
		--: returns(OfDarcsWhatsnew)
		return made({ "--no-look-for-adds" }, {})
	end
	function command.look_for_adds()
		--: returns(OfDarcsWhatsnew)
		return made({ "--look-for-adds" }, {})
	end
	function command.boring()
		--: returns(OfDarcsWhatsnew)
		return made({ "--boring" }, {})
	end
	function command.look_for_replaces()
		--: returns(OfDarcsWhatsnew)
		return made({ "--look-for-replaces" }, {})
	end
	function command.dont_look_for_replaces()
		--: returns(OfDarcsWhatsnew)
		return made({ "--dont-look-for-replaces" }, {})
	end
	function command.no_look_for_replaces()
		--: returns(OfDarcsWhatsnew)
		return made({ "--no-look-for-replaces" }, {})
	end
	function command.look_for_moves()
		--: returns(OfDarcsWhatsnew)
		return made({ "--look-for-moves" }, {})
	end
	function command.dont_look_for_moves()
		--: returns(OfDarcsWhatsnew)
		return made({ "--dont-look-for-moves" }, {})
	end
	function command.no_look_for_moves()
		--: returns(OfDarcsWhatsnew)
		return made({ "--no-look-for-moves" }, {})
	end
	function command.myers()
		--: returns(OfDarcsWhatsnew)
		return made({ "--myers" }, {})
	end
	function command.patience()
		--: returns(OfDarcsWhatsnew)
		return made({ "--patience" }, {})
	end
	function command.repodir(value)
		--: is(value, Place)
		--: returns(OfDarcsWhatsnew)
		return made({ "--repodir=" .. value.path }, { value })
	end
	function command.all()
		--: returns(OfDarcsWhatsnew)
		return made({ "--all" }, {})
	end
	function command.no_interactive()
		--: returns(OfDarcsWhatsnew)
		return made({ "--no-interactive" }, {})
	end
	function command.interactive()
		--: returns(OfDarcsWhatsnew)
		return made({ "--interactive" }, {})
	end
	function command.help()
		--: returns(OfDarcsWhatsnew)
		return made({ "--help" }, {})
	end
	function command.list_options()
		--: returns(OfDarcsWhatsnew)
		return made({ "--list-options" }, {})
	end
	function command.disable()
		--: returns(OfDarcsWhatsnew)
		return made({ "--disable" }, {})
	end
	function command.quiet()
		--: returns(OfDarcsWhatsnew)
		return made({ "--quiet" }, {})
	end
	function command.standard_verbosity()
		--: returns(OfDarcsWhatsnew)
		return made({ "--standard-verbosity" }, {})
	end
	function command.verbose()
		--: returns(OfDarcsWhatsnew)
		return made({ "--verbose" }, {})
	end
	function command.no_cache()
		--: returns(OfDarcsWhatsnew)
		return made({ "--no-cache" }, {})
	end
	function command.ignore_times()
		--: returns(OfDarcsWhatsnew)
		return made({ "--ignore-times" }, {})
	end
	function command.no_ignore_times()
		--: returns(OfDarcsWhatsnew)
		return made({ "--no-ignore-times" }, {})
	end
	function command.prehook(value)
		--: is(value, String)
		--: returns(OfDarcsWhatsnew)
		return made({ "--prehook=" .. words.checked_text(value) }, {  })
	end
	function command.no_prehook()
		--: returns(OfDarcsWhatsnew)
		return made({ "--no-prehook" }, {})
	end
	function command.prompt_prehook()
		--: returns(OfDarcsWhatsnew)
		return made({ "--prompt-prehook" }, {})
	end
	function command.run_prehook()
		--: returns(OfDarcsWhatsnew)
		return made({ "--run-prehook" }, {})
	end
	function command.posthook(value)
		--: is(value, String)
		--: returns(OfDarcsWhatsnew)
		return made({ "--posthook=" .. words.checked_text(value) }, {  })
	end
	function command.no_posthook()
		--: returns(OfDarcsWhatsnew)
		return made({ "--no-posthook" }, {})
	end
	function command.prompt_posthook()
		--: returns(OfDarcsWhatsnew)
		return made({ "--prompt-posthook" }, {})
	end
	function command.run_posthook()
		--: returns(OfDarcsWhatsnew)
		return made({ "--run-posthook" }, {})
	end
	function command.debug()
		--: returns(OfDarcsWhatsnew)
		return made({ "--debug" }, {})
	end
	function command.timings()
		--: returns(OfDarcsWhatsnew)
		return made({ "--timings" }, {})
	end
	M.whatsnew = command
end

return M
